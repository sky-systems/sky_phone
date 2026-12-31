SkyPhoneBattery = {}

local equipped = {}
local devices = {}
local enabled = false
local drain_seconds, charge_seconds
local reset = { enabled = false, level = 100, charging = false }
local update_sql = [[
    UPDATE `sky_phone_devices` SET `battery_level` = ?, `updated_at` = `updated_at` WHERE `imei` = ?
]]

-- Keep one writer per IMEI, including during handover. Battery checkpoints must
-- not reorder the account's recently updated devices.
local function save(state)
    if state.writing then
        state.pending = true
        return
    end
    if state.level == state.saved then
        if not state.source then devices[state.imei] = nil end
        return
    end
    state.writing = true
    CreateThread(function()
        repeat
            state.pending = false
            local level = state.level
            local ok, err = pcall(Bridge.Database.Update, update_sql, { level, state.imei })
            if ok then
                state.saved = level
            else
                Bridge.Debug("error", "[sky_phone] Battery checkpoint failed: %s", tostring(err))
            end
        until not state.pending or state.saved == state.level
        state.writing = false
        if not state.source then devices[state.imei] = nil end
    end)
end

local function advance(state, verified_powerbank)
    -- Reads and disconnects cannot grant charge for an item that has been removed.
    if state.charger == "powerbank" and not verified_powerbank then return end
    local now = os.time()
    local elapsed = math.max(0, now - state.updated)
    if elapsed == 0 then return end
    state.updated = now
    if state.charger then
        state.level = math.min(100, state.level + elapsed * 100 / charge_seconds)
        if state.level >= 99.999999 then
            state.level, state.charger = 100, nil
            return "Full"
        end
    else
        state.level = math.max(0, state.level - elapsed * 100 / drain_seconds)
        if state.level < 0.000001 then state.level = 0 end
    end
end

local function percentage(state)
    if state.level == 0 then return 0 end
    if state.level == 100 then return 100 end
    return math.max(1, math.min(99, math.floor(state.level + 0.5)))
end

local function publish(state, message, force)
    local level = percentage(state)
    local charging = state.charger ~= nil
    if not force and level == state.sent and charging == state.charging and not message then return end
    local previous = state.sent
    state.sent, state.charging = level, charging
    local source = state.source
    TriggerClientEvent("sky_phone:client:battery", source, {
        enabled = true, imei = state.imei, level = level, charging = charging, message = message,
    })
    if level == 0 and previous ~= 0 then
        TriggerEvent("sky_phone:player:restricted", source, "battery_empty")
        if previous then TriggerClientEvent("sky_phone:device:error", source, "battery_empty") end
    end
end

local function detach(source, notify)
    local state = equipped[source]
    if not state then return end
    advance(state)
    equipped[source] = nil
    state.source, state.charger, state.timer = nil, nil, nil
    if notify then TriggerClientEvent("sky_phone:client:battery", source, reset) end
    save(state)
end

-- Sleep until the next visible percentage or an inventory recheck. A changed
-- mode invalidates the old callback without retaining a permanent player loop.
local function schedule(state)
    local source = state.source
    local timer = {}
    state.timer = timer
    local seconds = 60
    local level = percentage(state)
    if state.charger then
        local next_level = level == 99 and 100 or level + 0.5
        seconds = math.min(state.charger == "powerbank" and 5 or 60,
            (next_level - state.level) * charge_seconds / 100)
        if level == 0 then seconds = 1 end
    elseif state.level > 0 then
        local next_level = level == 1 and 0 or level - 0.5
        seconds = math.min(seconds, (state.level - next_level) * drain_seconds / 100)
    end
    SetTimeout(math.max(1, math.ceil(seconds)) * 1000, function()
        if state.timer ~= timer then return end
        local owned = SkyPhone.FindDeviceSlots(source, state.imei)[1]
        if state.timer ~= timer then return end
        if not owned then
            detach(source, true)
            return
        end
        local unplugged = state.charger == "powerbank" and not SkyPhoneBattery.HasPowerbank(source)
        if state.timer ~= timer then return end
        if unplugged then
            -- Do not credit the unverified interval after losing the item.
            state.charger, state.updated = nil, os.time()
        end
        local message = advance(state, true)
        publish(state, unplugged and "Stopped" or message)
        if state.timer ~= timer then return end
        if math.abs(state.saved - state.level) >= 1 or message or unplugged or state.level == 0 then save(state) end
        schedule(state)
    end)
end

local function equip(source, imei, opening)
    local old = equipped[source]
    if old and old.imei == imei then
        local message = advance(old)
        publish(old, message, opening)
        return old
    end
    local state = devices[imei]
    if not state then
        local row = Bridge.Database.Single("SELECT `battery_level` FROM `sky_phone_devices` WHERE `imei` = ?", { imei })
        if not row or not enabled or not SkyPhone.FindDeviceSlots(source, imei)[1] then return end
        if equipped[source] ~= old then
            local current = equipped[source]
            return current and current.imei == imei and current or nil
        end
        local level = tonumber(row.battery_level)
        state = devices[imei] or { imei = imei, level = level, saved = level }
    end
    if old then detach(source, false) end
    if state.source then detach(state.source, true) end
    devices[imei], equipped[source] = state, state
    state.source, state.updated, state.sent = source, os.time(), nil
    publish(state)
    schedule(state)
    return state
end

-- Session callers have already verified the inventory slot. Incoming calls
-- and notifications can check their existing device row without equipping it.
function SkyPhoneBattery.CanUse(source, imei, opening)
    local state = equip(source, imei, opening)
    return state and state.level > 0
end

function SkyPhoneBattery.IsEmpty(device)
    if not enabled then return false end
    local state = devices[device.imei]
    return (state and state.level or tonumber(device.battery_level)) == 0
end

local function current(source, slots)
    if not enabled or type(source) ~= "number" or source <= 0 or source % 1 ~= 0 then return end
    local imei = SkyPhone.GetEquippedImei(source, slots)
    if not imei then
        detach(source, true)
        return
    end
    return equip(source, imei)
end

function SkyPhoneBattery.IsPhoneDead(source, slots)
    local state = current(source, slots)
    return state ~= nil and state.level == 0
end

local function charge(state, charger)
    if charger and state.level == 100 then
        publish(state, "Full")
        return false
    end
    if state.charger ~= charger then
        state.updated = os.time()
        state.charger = charger
        publish(state, charger and "Charging" or "Stopped")
        schedule(state)
        save(state)
    end
    return true
end

function SkyPhoneBattery.UsePowerbank(source)
    local state = current(source)
    if not state then
        TriggerClientEvent("sky_phone:device:error", source, "phone_required")
        return
    end
    if not SkyPhoneBattery.HasPowerbank(source) or state.source ~= source then return end
    if state.charger == "powerbank" and advance(state, true) then
        publish(state, "Full")
        schedule(state)
        save(state)
        return
    end
    if state.charger then
        charge(state, nil)
    else
        charge(state, "powerbank")
    end
end

function SkyPhoneBattery.ToggleCharging(source, charging)
    if type(charging) ~= "boolean" then return false end
    local state = current(source)
    if not state then return false end
    return charge(state, charging and "external" or nil)
end

function SkyPhoneBattery.SetBattery(source, level)
    if type(level) ~= "number" or level % 1 ~= 0 or level < 0 or level > 100 then return false end
    local state = current(source)
    if not state then return false end
    state.level, state.updated = level, os.time()
    if level == 100 then state.charger = nil end
    publish(state)
    schedule(state)
    save(state)
    return true
end

function SkyPhoneBattery.GetBattery(source)
    if not enabled then return 100 end
    local state = current(source)
    return state and percentage(state)
end

function SkyPhoneBattery.IsCharging(source)
    local state = current(source)
    return state ~= nil and state.charger ~= nil
end

local function sync_players()
    for _, player in ipairs(Bridge.Framework.GetPlayers()) do
        current(tonumber(player))
    end
end

function SkyPhoneBattery.Start()
    enabled = Config.Battery.Enabled
    drain_seconds = Config.Battery.DrainMinutes * 60
    charge_seconds = Config.Battery.ChargeMinutes * 60
    Bridge.Framework.RegisterJobEvents(function(player, unloaded)
        if not enabled then return end
        local source = tonumber(player)
        if unloaded then
            detach(source, true)
        elseif not equipped[source] then
            current(source)
        end
    end)
    if enabled then CreateThread(sync_players) end
    AddEventHandler("playerDropped", function()
        detach(source, false)
    end)
    AddEventHandler("onResourceStop", function(resource)
        if resource ~= GetCurrentResourceName() or not next(equipped) then return end
        local queries = {}
        for _, state in pairs(equipped) do
            advance(state)
            queries[#queries + 1] = { query = update_sql, params = { state.level, state.imei } }
        end
        Bridge.Database.Transaction(queries)
    end)
    AddEventHandler("sky_phone:configurator:serverUpdated", function()
        local config = Config.Battery
        if enabled == config.Enabled and drain_seconds == config.DrainMinutes * 60
            and charge_seconds == config.ChargeMinutes * 60 then return end
        local was_enabled = enabled
        for source, state in pairs(equipped) do
            if config.Enabled then
                local message = advance(state)
                state.updated = os.time()
                publish(state, message)
            else
                detach(source, true)
            end
        end
        enabled = config.Enabled
        drain_seconds, charge_seconds = config.DrainMinutes * 60, config.ChargeMinutes * 60
        if enabled and not was_enabled then
            sync_players()
        else
            for _, state in pairs(equipped) do schedule(state) end
        end
    end)
end
