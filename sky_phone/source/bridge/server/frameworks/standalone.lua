-- Standalone framework adapter: used when no ESX, QBCore or Qbox resource is running
-- (Config.Bridge.Framework = "standalone", or "auto" with none of them started).
-- Players are identified by their Rockstar license and named by their FiveM name.
-- Cash and bank balances are owned by sky_phone in `sky_phone_standalone_wallets`.
--
-- Server convars:
--   sky_phone_start_cash  starting cash of a new wallet (default 1000)
--   sky_phone_start_bank  starting bank balance of a new wallet (default 10000)
-- Command: phonemoney <player id> <cash|bank> <amount>; a negative amount removes money.
-- Players need Config.CommandPermissions.phonemoney; the server console is always allowed.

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

local function license_of(source)
    source = valid_source(source)
    if not source then
        return nil
    end
    local identifier = GetPlayerIdentifierByType(tostring(source), "license")
    if type(identifier) ~= "string" or identifier == "" or #identifier > 80 then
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

local function load_wallet(identifier)
    local wallet = wallets[identifier]
    if wallet then
        return wallet
    end
    local pending = loading[identifier]
    if pending then
        return Citizen.Await(pending)
    end

    pending = promise.new()
    loading[identifier] = pending
    local success, result = pcall(function()
        Citizen.Await(migration_ready)
        Bridge.Database.Query(
            "INSERT IGNORE INTO `sky_phone_standalone_wallets` (`owner_identifier`, `cash`, `bank`) VALUES (?, ?, ?)",
            { identifier, START_CASH, START_BANK }
        )
        local rows = Bridge.Database.Query(
            "SELECT `cash`, `bank` FROM `sky_phone_standalone_wallets` WHERE `owner_identifier` = ? LIMIT 1",
            { identifier }
        )
        local row = rows and rows[1]
        if not row then
            return nil
        end
        return { cash = tonumber(row.cash) or 0, bank = tonumber(row.bank) or 0 }
    end)
    if not success then
        Bridge.Debug("error", "[sky_phone] Could not load a standalone wallet: %s", tostring(result))
        result = nil
    end
    -- A concurrent load may not overwrite a wallet that changed meanwhile.
    if result and not wallets[identifier] then
        wallets[identifier] = result
    end
    loading[identifier] = nil
    pending:resolve(wallets[identifier])
    return wallets[identifier]
end

local function wallet_of(source)
    local identifier = license_of(source)
    if not identifier then
        return nil
    end
    return load_wallet(identifier), identifier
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
    if not amount or amount ~= amount or amount == math.huge or amount == -math.huge or amount < 0 then
        return nil
    end
    return math.floor(amount + 0.5)
end

-- Balances change in memory synchronously, like a framework account, and the
-- database receives the same change as a relative update, so writes that
-- complete out of order still add up to the same balance.
local function persist(identifier, key, delta)
    if delta == 0 then
        return
    end
    CreateThread(function()
        local success, result = pcall(
            Bridge.Database.Query,
            ("UPDATE `sky_phone_standalone_wallets` SET `%s` = `%s` + ? WHERE `owner_identifier` = ?"):format(key, key),
            { delta, identifier }
        )
        local affected = success and (type(result) == "number" and result
            or type(result) == "table" and tonumber(result.affectedRows)) or 0
        if affected ~= 1 then
            Bridge.Debug("error", "[sky_phone] A standalone wallet change of %d %s was not saved: %s",
                delta, key, success and "no wallet row" or tostring(result))
        end
    end)
end

local function change_money(source, account, delta)
    local key = account_key(account)
    if not key then
        return false
    end
    local wallet, identifier = wallet_of(source)
    if not wallet then
        return false
    end
    if wallet[key] + delta < 0 then
        return false
    end
    wallet[key] = wallet[key] + delta
    persist(identifier, key, delta)
    return true
end

function Bridge.Framework.GetStatusData()
    return {}
end

function Bridge.Framework.GetPlayers()
    local players = {}
    for _, handle in ipairs(GetPlayers()) do
        local player_source = tonumber(handle)
        if player_source and license_of(player_source) then
            players[#players + 1] = player_source
        end
    end
    return players
end

function Bridge.Framework.GetIdentifier(source)
    return license_of(source)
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

-- Load wallets ahead of time so the first banking screen does not wait on the database.
AddEventHandler("playerJoining", function()
    local player_source = source
    CreateThread(function()
        wallet_of(player_source)
    end)
end)

CreateThread(function()
    for _, player_source in ipairs(Bridge.Framework.GetPlayers()) do
        wallet_of(player_source)
    end
end)

RegisterCommand("phonemoney", function(caller, arguments)
    local command_locale = locale_section("StandaloneMoneyCommand")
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

    if caller ~= 0 and not Bridge.Framework.HasPermission(caller, "phonemoney") then
        send_command_feedback(command_locale.noPermission, "error")
        Bridge.Debug("warn", "[sky_phone] Player %d attempted to use phonemoney without permission.", caller)
        return
    end
    local target = valid_source(arguments[1])
    local key = account_key(arguments[2])
    local amount = tonumber(arguments[3])
    if not target or not key or not amount or amount ~= amount or amount % 1 ~= 0 then
        send_command_feedback(command_message(command_locale.usage, { command = "phonemoney" }), "error")
        return
    end
    if not license_of(target) then
        send_command_feedback(command_message(command_locale.notFound, { id = target }), "error")
        return
    end
    if not change_money(target, key, amount) then
        send_command_feedback(command_locale.negative, "error")
        return
    end
    send_command_feedback(command_message(command_locale.updated, {
        name = display_name(target),
        amount = Bridge.Framework.GetMoney(target, key),
        account = command_locale[key] or key,
    }), "success")
end, false)
