Citizen.Await(SkyPhoneConfigurator.Ready)

-- Standalone framework adapter: used when no ESX, QBCore or Qbox resource is running
-- (Config.Bridge.Framework = "standalone", or "auto" with none of them started).
-- Players are identified by their Rockstar license and named by their FiveM name.
-- Cash and bank balances are owned by sky_phone in `sky_phone_standalone_wallets`.
--
-- Server convars:
--   sky_phone_start_cash  starting cash of a new wallet (default 1000)
--   sky_phone_start_bank  starting bank balance of a new wallet (default 10000)
-- Command: phonemoney <player id> <cash|bank> <amount>; a negative amount removes money.
-- Players need the sky_phone.phonemoney ACE. The server console is always allowed.

if Bridge.Framework.Name ~= "standalone" then
    return
end

local START_CASH = math.max(0, GetConvarInt("sky_phone_start_cash", 1000))
local START_BANK = math.max(0, GetConvarInt("sky_phone_start_bank", 10000))
local NAME_MAX_BYTES = 60

local wallets = {} -- identifier -> { cash = number, bank = number } once loaded
local loading = {} -- identifier -> promise while the first load runs
local migration_ready = promise.new()

Bridge.Database.AfterMigration("sky_phone", function()
    migration_ready:resolve(true)
end)

local function locale_section(name)
    local locale = SkyPhoneLocales.Resolve(Config.Bridge.Locale)
    return type(locale) == "table" and type(locale[name]) == "table" and locale[name] or {}
end

local function valid_source(source)
    source = tonumber(source)
    if not source or source <= 0 or source % 1 ~= 0 then
        return nil
    end
    return source
end

function Bridge.Framework.GetIdentifier(source)
    source = valid_source(source)
    if not source then
        return nil
    end
    local identifier = GetPlayerIdentifierByType(tostring(source), "license")
    if type(identifier) ~= "string" or not identifier:match("^license:") or #identifier > 80 then
        return nil
    end
    return identifier
end

-- Cut a string to at most max_bytes without splitting a UTF-8 character.
local function utf8_cut(value, max_bytes)
    if #value <= max_bytes then
        return value
    end
    local cut = max_bytes
    while cut > 0 do
        local byte = value:byte(cut + 1)
        if not byte or byte < 0x80 or byte >= 0xC0 then
            break
        end
        cut = cut - 1
    end
    return value:sub(1, cut)
end

local function display_name(source)
    local raw = GetPlayerName(tostring(source))
    if type(raw) ~= "string" then
        return nil
    end
    local name = raw:gsub("%^%d", ""):gsub("[%z\1-\31\127]", ""):gsub("%s+", " ")
    name = name:match("^%s*(.-)%s*$") or ""
    name = utf8_cut(name, NAME_MAX_BYTES)
    return name ~= "" and name or ("Player %s"):format(source)
end

local MAX_BALANCE = 9007199254740991 -- Exact integers across the Lua, oxmysql and NUI boundary.
local wallet_sql = "SELECT cash, bank FROM sky_phone_standalone_wallets WHERE owner_identifier = ?"
local owners = {}

AddEventHandler("playerDropped", function()
    local id = tonumber(source)
    local identifier = owners[id]
    if identifier then
        owners[id] = nil
        wallets[identifier] = nil
    end
end)

local function read_wallet(identifier)
    Citizen.Await(migration_ready)
    local row = Bridge.Database.Query(wallet_sql, { identifier })[1]
    if not row then
        Bridge.Database.Query(
            "INSERT IGNORE INTO sky_phone_standalone_wallets (owner_identifier, cash, bank) VALUES (?, ?, ?)",
            { identifier, START_CASH, START_BANK }
        )
        row = Bridge.Database.Query(wallet_sql, { identifier })[1]
    end
    local cash, bank = row and tonumber(row.cash), row and tonumber(row.bank)
    if not cash or not bank or cash < 0 or bank < 0 or cash > MAX_BALANCE or bank > MAX_BALANCE then
        error("[sky_phone] Invalid standalone wallet balances after load.")
    end
    return { cash = cash, bank = bank }
end

local function wallet_of(source)
    local identifier = Bridge.Framework.GetIdentifier(source)
    if not identifier then return nil end
    local wallet = wallets[identifier]
    if not wallet then
        local pending = loading[identifier]
        if pending then
            wallet = Citizen.Await(pending)
        else
            pending = promise.new()
            loading[identifier] = pending
            local ok, result = pcall(read_wallet, identifier)
            if ok then
                wallet = result
            else
                Bridge.Debug("error", "[sky_phone] Could not load standalone wallet: %s", tostring(result))
            end
            loading[identifier] = nil
            pending:resolve(wallet)
        end
        if not wallet or Bridge.Framework.GetIdentifier(source) ~= identifier then return nil end
        wallets[identifier] = wallet
    end
    owners[tonumber(source)] = identifier
    return wallet, identifier
end

local function account_key(account)
    if account == "cash" or account == "money" then
        return "cash"
    end
    if account == "bank" then
        return "bank"
    end
    return nil
end

local function whole_amount(amount)
    amount = tonumber(amount)
    if not amount or amount ~= amount or amount > MAX_BALANCE or amount < 0 then
        return nil
    end
    return math.tointeger(amount) or math.floor(amount + 0.5)
end

-- Changes commit in SQL before a cached balance or a caller sees success.
local function commit_wallet_update(sql, parameters, expected)
    local ok, result = pcall(Bridge.Database.Query, sql, parameters)
    if not ok then
        Bridge.Debug("error", "[sky_phone] Standalone wallet update failed: %s", tostring(result))
        return false, "transfer_failed"
    end
    local affected = type(result) == "table" and result.affectedRows or result
    if affected ~= expected then
        Bridge.Debug("error", "[sky_phone] Standalone wallet update affected %s of %d rows.", tostring(affected), expected)
        return false, "transfer_failed"
    end
    return true
end

local function change_money(source, account, delta, caller, actor)
    local key = account_key(account)
    if not key then return false, "transfer_failed" end
    local wallet, identifier = wallet_of(source)
    if not wallet then return false, "transfer_failed" end
    if caller and caller ~= 0 and (Bridge.Framework.GetIdentifier(caller) ~= actor
        or not IsPlayerAceAllowed(tostring(caller), "sky_phone.phonemoney")) then
        return false, "noPermission"
    end
    if wallet[key] + delta < 0 then return false, "insufficient_funds" end
    if wallet[key] + delta > MAX_BALANCE then return false, "transfer_failed" end
    if delta == 0 then return true end
    local ok, reason = commit_wallet_update(([[
        UPDATE sky_phone_standalone_wallets SET %s = %s + ?
        WHERE owner_identifier = ? AND %s + ? BETWEEN 0 AND ?
    ]]):format(key, key, key), { delta, identifier, delta, MAX_BALANCE }, 1)
    if not ok then
        wallets[identifier] = nil
        return false, reason
    end
    if wallets[identifier] ~= wallet then wallets[identifier] = nil end
    wallet[key] = wallet[key] + delta
    return true
end

function Bridge.Framework.TransferBank(source, transfer)
    local sender, from = wallet_of(source)
    local recipient, to = wallet_of(transfer.target)
    local amount = transfer.amount
    if not sender or not recipient or from ~= transfer.senderIdentifier or to ~= transfer.targetIdentifier
        or Bridge.Framework.GetIdentifier(source) ~= from or from == to then
        return false, "target_not_found"
    end
    if sender.bank < amount then return false, "insufficient_funds" end
    if recipient.bank + amount > MAX_BALANCE then return false, "transfer_failed" end

    -- One InnoDB statement debits and credits together, including on disconnect or restart.
    local ok, reason = commit_wallet_update([[
        UPDATE sky_phone_standalone_wallets AS sender
        JOIN sky_phone_standalone_wallets AS recipient ON recipient.owner_identifier = ?
        SET sender.bank = sender.bank - ?, recipient.bank = recipient.bank + ?
        WHERE sender.owner_identifier = ? AND sender.bank >= ? AND recipient.bank <= ?
    ]], { to, amount, amount, from, amount, MAX_BALANCE - amount }, 2)
    if not ok then
        wallets[from], wallets[to] = nil, nil
        return false, reason
    end
    if wallets[from] ~= sender then wallets[from] = nil end
    if wallets[to] ~= recipient then wallets[to] = nil end
    sender.bank = sender.bank - amount
    recipient.bank = recipient.bank + amount
    return true
end

function Bridge.Framework.GetStatusData()
    return {}
end

function Bridge.Framework.GetPlayers()
    local players = {}
    for _, handle in ipairs(GetPlayers()) do
        local player_source = tonumber(handle)
        if player_source and Bridge.Framework.GetIdentifier(player_source) then
            players[#players + 1] = player_source
        end
    end
    return players
end

function Bridge.Framework.GetMoney(source, account)
    local key = account_key(account)
    local wallet = key and wallet_of(source)
    return wallet and wallet[key] or nil
end

function Bridge.Framework.AddMoney(source, account, amount)
    amount = whole_amount(amount)
    if not amount then
        return false
    end
    return change_money(source, account, amount)
end

function Bridge.Framework.RemoveMoney(source, account, amount)
    amount = whole_amount(amount)
    if not amount then
        return false
    end
    return change_money(source, account, -amount)
end

function Bridge.Framework.GetFirstname(source)
    source = valid_source(source)
    return source and display_name(source) or nil
end

function Bridge.Framework.GetLastname(source)
    return valid_source(source) and "" or nil
end

function Bridge.Framework.GetCharacterName(source)
    source = valid_source(source)
    if not source then
        return nil, nil
    end
    return display_name(source), ""
end

function Bridge.Framework.GetBirthdate()
    return nil
end

-- There are no framework jobs. Every player has the job "player"; holders of the
-- phonepanel permission have "staff", which job lists in the config can reference.
function Bridge.Framework.GetJob(source)
    local labels = locale_section("StandaloneFramework")
    if valid_source(source) and Bridge.Framework.HasPermission(source, "phonepanel") then
        local label = labels.staffJob or "Staff"
        return { name = "staff", label = label, grade = 0, gradeLabel = label, onDuty = true, isBoss = false }
    end
    return { name = "player", label = labels.playerJob or "Player", grade = 0, gradeLabel = "", onDuty = true, isBoss = false }
end

function Bridge.Framework.RegisterUsableItem()
    return true
end

RegisterCommand("phonemoney", function(caller, arguments)
    local command_locale = locale_section("StandaloneMoneyCommand")
    local actor = caller ~= 0 and Bridge.Framework.GetIdentifier(caller)
    local function command_message(template, values)
        return (tostring(template or ""):gsub("{(%w+)}", function(key) return tostring(values[key] or "") end))
    end
    local function send_command_feedback(message, notification_type)
        if caller == 0 then
            Bridge.Debug(notification_type == "error" and "error" or "info", "[sky_phone] %s", message, { notice = true })
            return
        end
        TriggerClientEvent("sky_phone:standalone:command-feedback", caller, {
            title = command_locale.title,
            message = message,
            notificationType = notification_type,
        })
    end

    if caller ~= 0 and (not actor or not IsPlayerAceAllowed(tostring(caller), "sky_phone.phonemoney")) then
        send_command_feedback(command_locale.noPermission, "error")
        Bridge.Debug("warn", "[sky_phone] Player %d attempted to use phonemoney without permission.", caller)
        return
    end
    local target = valid_source(arguments[1])
    local key = account_key(arguments[2])
    local amount = tonumber(arguments[3])
    if not target or not key or not amount or amount % 1 ~= 0 or amount < -MAX_BALANCE or amount > MAX_BALANCE then
        send_command_feedback(command_message(command_locale.usage, { command = "phonemoney" }), "error")
        return
    end
    local owner = Bridge.Framework.GetIdentifier(target)
    if not owner then
        send_command_feedback(command_message(command_locale.notFound, { id = target }), "error")
        return
    end
    local ok, reason = change_money(target, key, amount, caller, actor)
    if caller ~= 0 and Bridge.Framework.GetIdentifier(caller) ~= actor then return end
    if not ok or Bridge.Framework.GetIdentifier(target) ~= owner then
        local message = reason == "insufficient_funds" and command_locale.negative
            or reason == "noPermission" and command_locale.noPermission or command_locale.failed
        send_command_feedback(message, "error")
        return
    end
    send_command_feedback(command_message(command_locale.updated, {
        name = display_name(target),
        amount = Bridge.Framework.GetMoney(target, key),
        account = command_locale[key] or key,
    }), "success")
end, false)
