local current_volume = math.max(0, math.min(100, tonumber(Config.Radio.DefaultVolume) or 50))
local current_primary = 0
local current_secondary = 0
local connection_version = 0
local radio_settings = {
    autoRejoin = Config.Radio.AutoRejoin,
    notifications = Config.Radio.Notifications,
}
local auto_rejoin_pending = false
local hud_members = { [1] = {}, [2] = {} }
local hud_talking = {}
-- Member snapshots can arrive while a join callback is still assigning the frequency.
local pending_members = {}

local function hud_color(value, fallback)
    if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then
        return value
    end
    return fallback
end

local function get_hud_config()
    local hud = type(Config.Radio.Hud) == "table" and Config.Radio.Hud or {}
    local position = type(hud.Position) == "table" and hud.Position or {}
    return {
        enabled = hud.Enabled == true,
        alwaysShowMembers = hud.AlwaysShowMembers == true,
        horizontal = position.Horizontal == "left" and "left" or "right",
        vertical = position.Vertical == "bottom" and "bottom" or "top",
        horizontalOffset = math.max(0.0, math.min(100.0, tonumber(position.HorizontalOffset) or 2.0)),
        verticalOffset = math.max(0.0, math.min(100.0, tonumber(position.VerticalOffset) or 30.0)),
        primaryTalkColor = hud_color(hud.PrimaryTalkColor, "#4ade80"),
        secondaryTalkColor = hud_color(hud.SecondaryTalkColor, "#facc15"),
        speakerPersistMilliseconds = math.max(
            0,
            math.min(10000, math.floor(tonumber(hud.SpeakerPersistMilliseconds) or 3000))
        ),
    }
end

local function send_hud_config()
    SendNUIMessage({ type = "radio:hud-config", data = get_hud_config() })
end

local function send_hud_members()
    local combined = {}
    for channel_id = 1, 2 do
        for player_id, member in pairs(hud_members[channel_id]) do
            if not combined[player_id] then
                local talking = hud_talking[player_id]
                combined[player_id] = {
                    id = player_id,
                    name = member.name,
                    badge = member.badge,
                    talking = talking and talking.state or false,
                    channel = talking and talking.channel or channel_id,
                }
            end
        end
    end

    local members = {}
    for _, member in pairs(combined) do
        members[#members + 1] = member
    end
    table.sort(members, function(left, right)
        return left.name:lower() < right.name:lower()
    end)
    SendNUIMessage({ type = "radio:hud-update", data = { members = members } })
end

local function clear_hud_members()
    hud_members = { [1] = {}, [2] = {} }
    hud_talking = {}
    send_hud_members()
end

local function set_hud_members(channel_id, members)
    local channel_members = {}
    if type(members) == "table" then
        for _, member in ipairs(members) do
            local player_id = tonumber(member.id)
            if player_id then
                channel_members[player_id] = {
                    name = tostring(member.name or ("ID " .. player_id)),
                    badge = tostring(member.badge or ""),
                }
            end
        end
    end
    hud_members[channel_id] = channel_members
    send_hud_members()
end

local function set_hud_talking(player_id, state, channel_id)
    player_id = tonumber(player_id)
    if not player_id then
        return
    end
    hud_talking[player_id] = state and { state = true, channel = channel_id == 2 and 2 or 1 } or nil
    send_hud_members()
end

-- SaltyChat writes the current transmitters to GlobalState, keyed by channel name.
-- The value replaces the previous sender list; it does not depend on the radio key.
local salty_sender_cookies = {}
local salty_talking = { [1] = {}, [2] = {} }

local function salty_sender_key(frequency)
    return ("SaltyChat_RadioChannelSender:%s"):format(frequency)
end

local function remove_salty_sender_watches()
    for _, cookie in pairs(salty_sender_cookies) do
        if cookie then
            RemoveStateBagChangeHandler(cookie)
        end
    end
    salty_sender_cookies = {}
    salty_talking = { [1] = {}, [2] = {} }
end

local function apply_salty_senders(channel_id, value)
    if Bridge.Radio.GetProvider() ~= "saltychat" or current_primary <= 0 then
        return
    end
    local active = {}
    if type(value) == "table" then
        for _, sender in pairs(value) do
            if type(sender) == "table" then
                local sender_id = tonumber(sender.ServerId)
                if sender_id and sender_id > 0 then
                    active[sender_id] = true
                end
            end
        end
    end
    local other_channel = channel_id == 1 and 2 or 1
    for player_id in pairs(salty_talking[channel_id]) do
        if not active[player_id] then
            if salty_talking[other_channel][player_id] then
                set_hud_talking(player_id, true, other_channel)
            else
                set_hud_talking(player_id, false, channel_id)
            end
        end
    end
    for player_id in pairs(active) do
        set_hud_talking(player_id, true, channel_id)
    end
    salty_talking[channel_id] = active
end

local function watch_salty_sender(channel_id, frequency)
    local key = salty_sender_key(frequency)
    salty_sender_cookies[channel_id] = AddStateBagChangeHandler(key, "global", function(_, changed_key, value)
        if changed_key ~= key then
            return
        end
        apply_salty_senders(channel_id, value)
    end)
    apply_salty_senders(channel_id, GlobalState[key])
end

local function refresh_salty_sender_watches()
    local previous = { salty_talking[1], salty_talking[2] }
    remove_salty_sender_watches()
    if Bridge.Radio.GetProvider() ~= "saltychat" or current_primary <= 0 then
        for channel_id = 1, 2 do
            for player_id in pairs(previous[channel_id]) do
                set_hud_talking(player_id, false, channel_id)
            end
        end
        return
    end
    hud_talking = {}
    watch_salty_sender(1, current_primary)
    if current_secondary > 0 and current_secondary ~= current_primary then
        watch_salty_sender(2, current_secondary)
    end
    send_hud_members()
end

local function request(name, data)
    local result = Bridge.Callbacks.Trigger("sky_phone:radio:" .. name, data or {})
    if type(result) ~= "table" then
        return { success = false, error = "request_failed" }
    end
    return result
end

local function flush_pending_members()
    local pending = pending_members
    pending_members = {}
    for frequency, members in pairs(pending) do
        local channel_id = frequency == current_primary and 1 or frequency == current_secondary and 2 or nil
        if channel_id then
            set_hud_members(channel_id, members)
        end
    end
end

AddEventHandler("sky_phone:configurator:updated", function()
    send_hud_config()
    if current_primary > 0 then
        local version, primary, secondary = connection_version, current_primary, current_secondary
        local result = request("get")
        if version ~= connection_version or primary ~= current_primary or secondary ~= current_secondary then
            return
        end
        if result.success and type(result.data) == "table" then
            if type(result.data.members) == "table" then
                set_hud_members(1, result.data.members)
            end
            if current_secondary > 0 and type(result.data.secondaryMembers) == "table" then
                set_hud_members(2, result.data.secondaryMembers)
            end
            return
        end
    end
    send_hud_members()
end)

local function apply_server_state(data)
    if type(data) ~= "table" then
        return
    end
    current_primary = tonumber(data.frequency) or current_primary
    current_secondary = tonumber(data.secondaryFrequency) or current_secondary
    if type(data.settings) == "table" then
        radio_settings.autoRejoin = data.settings.autoRejoin == true
        radio_settings.notifications = data.settings.notifications == true
    end
end

local provider_joining = false
local function reset_radio(reason)
    connection_version = connection_version + 1
    -- Zero state before calling exports: Yaca emits frequency events on leave.
    current_primary, current_secondary = 0, 0
    Bridge.Radio.Leave()
    pending_members = {}
    remove_salty_sender_watches()
    clear_hud_members()
    SendNUIMessage({ type = "radio:disconnected", data = { reason = reason } })
end
RegisterNetEvent("sky_phone:radio:disconnected", function(data)
    reset_radio(type(data) == "table" and data.reason or nil)
end)
AddEventHandler("sky_phone:client:restricted", reset_radio)

local function join_radio(primary, secondary)
    local blocked = Bridge.PlayerState and Bridge.PlayerState.GetBlockReason()
    if blocked then return { success = false, error = blocked } end
    connection_version = connection_version + 1
    local version = connection_version
    if not Bridge.Radio.SupportsSecondary() then
        secondary = 0
    end
    local approved = request("connect", {
        frequency = primary,
        secondaryFrequency = secondary,
    })
    blocked = Bridge.PlayerState and Bridge.PlayerState.GetBlockReason()
    if version ~= connection_version or blocked then
        return { success = false, error = blocked or "request_cancelled" }
    end
    if not approved.success then
        return approved
    end

    if type(approved.data) ~= "table" then
        return { success = false, error = "request_failed" }
    end
    local data = approved.data
    local approved_primary = tonumber(data.frequency) or 0
    local approved_secondary = tonumber(data.secondaryFrequency) or 0
    provider_joining = true
    local joined = Bridge.Radio.Join(approved_primary, approved_secondary)
    provider_joining = false
    if not joined then
        request("disconnect")
        return { success = false, error = "voice_unavailable" }
    end

    blocked = Bridge.PlayerState and Bridge.PlayerState.GetBlockReason()
    if version ~= connection_version or blocked then
        reset_radio(blocked or "request_cancelled")
        request("disconnect")
        return { success = false, error = blocked or "request_cancelled" }
    end
    if current_primary ~= approved_primary or current_secondary ~= approved_secondary then
        clear_hud_members()
    end
    current_primary = approved_primary
    current_secondary = approved_secondary
    flush_pending_members()
    if approved_primary > 0 and type(data.members) == "table" then
        set_hud_members(1, data.members)
    end
    refresh_salty_sender_watches()
    Bridge.Radio.SetVolume(current_volume)
    data.secondaryFrequency = approved_secondary
    data.provider = Bridge.Radio.GetProvider()
    data.secondarySupported = Bridge.Radio.SupportsSecondary()
    data.speakerSupported = Bridge.Radio.SupportsSpeaker()
    data.speakerEnabled = data.speakerSupported and data.speakerEnabled == true
    if data.speakerSupported and Bridge.Radio.GetSpeaker() ~= data.speakerEnabled then
        Bridge.Radio.SetSpeaker(data.speakerEnabled)
    end
    return { success = true, data = data }
end

local function leave_radio()
    connection_version = connection_version + 1
    current_primary = 0
    current_secondary = 0
    Bridge.Radio.Leave()
    pending_members = {}
    remove_salty_sender_watches()
    clear_hud_members()
    return request("disconnect")
end

AddEventHandler("sky_phone:client:radioProviderUpdated", function()
    if current_primary <= 0 then
        return
    end
    local version = connection_version
    if not Bridge.Radio.Join(current_primary, current_secondary) or version ~= connection_version then
        reset_radio("request_cancelled")
        request("disconnect")
        current_primary = 0
        current_secondary = 0
        clear_hud_members()
        return
    end

    Bridge.Radio.SetVolume(current_volume)
    refresh_salty_sender_watches()
end)

RegisterNUICallback("radio:get", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    local version = connection_version
    local result = request("get")
    if version ~= connection_version then cb({ success = false, error = "request_cancelled" }); return end
    if result.success and type(result.data) == "table" then
        apply_server_state(result.data)
        result.data.volume = current_volume
        result.data.provider = Bridge.Radio.GetProvider()
        result.data.secondarySupported = Bridge.Radio.SupportsSecondary()
        result.data.speakerSupported = Bridge.Radio.SupportsSpeaker()
        result.data.speakerEnabled = result.data.speakerSupported and result.data.speakerEnabled == true
        if result.data.speakerSupported and Bridge.Radio.GetSpeaker() ~= result.data.speakerEnabled then
            Bridge.Radio.SetSpeaker(result.data.speakerEnabled)
        end
        result.data.secondaryMembers = nil
    elseif result.success then
        result = { success = false, error = "request_failed" }
    end
    cb(result)
end)

RegisterNUICallback("radio:connect", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    cb(join_radio(data.frequency, data.secondaryFrequency))
end)

RegisterNUICallback("radio:disconnect", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    cb(leave_radio())
end)

RegisterNUICallback("radio:set-volume", function(data, cb)
    local volume = type(data) == "table" and tonumber(data.volume) or nil
    if not volume then
        cb({ success = false, error = "invalid_volume" })
        return
    end
    volume = math.max(0, math.min(100, math.floor(volume + 0.5)))
    if Bridge.Radio.SetVolume(volume) == false then
        cb({ success = false, error = "voice_unavailable" })
        return
    end
    current_volume = volume
    cb({ success = true, data = { volume = current_volume } })
end)

RegisterNUICallback("radio:set-speaker", function(data, cb)
    if type(data) ~= "table" or type(data.enabled) ~= "boolean" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    local result = request("set-speaker", { enabled = data.enabled })
    if not result.success then
        cb(result)
        return
    end
    Bridge.Radio.SetSpeaker(data.enabled)
    result.data = {
        speakerEnabled = data.enabled,
        speakerSupported = true,
    }
    cb(result)
end)

RegisterNUICallback("radio:save-settings", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    local result = request("save-settings", data)
    if result.success then
        apply_server_state({ settings = result.data })
    end
    cb(result)
end)

RegisterNUICallback("radio:save-badge", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    cb(request("save-badge", data))
end)

RegisterNUICallback("radio:save-display-name", function(data, cb)
    if type(data) ~= "table" then
        cb({ success = false, error = "invalid_request" })
        return
    end
    cb(request("save-display-name", data))
end)

RegisterNetEvent("sky_phone:radio:members", function(data)
    if type(data) ~= "table" then
        return
    end
    local frequency = tonumber(data.frequency)
    if not frequency or frequency <= 0 then
        return
    end
    local channel_id = frequency == current_primary and 1 or frequency == current_secondary and 2 or nil
    if not channel_id then
        pending_members[frequency] = data.members
        return
    end
    pending_members[frequency] = nil
    set_hud_members(channel_id, data.members)
    if channel_id == 1 then
        SendNUIMessage({ type = "radio:updated", data = data })
    end
end)

RegisterNetEvent("yaca:external:isRadioReceiving", function(state, channel, player_id)
    if Bridge.Radio.GetProvider() ~= "yaca" then
        return
    end
    set_hud_talking(player_id, state == true, tonumber(channel) or 1)
end)

RegisterNetEvent("yaca:external:isRadioTalking", function(state, channel)
    if Bridge.Radio.GetProvider() ~= "yaca" then
        return
    end
    set_hud_talking(GetPlayerServerId(PlayerId()), state == true, tonumber(channel) or 1)
end)

RegisterNetEvent("yaca:external:isRadioEnabled", function(state)
    if Bridge.Radio.GetProvider() == "yaca" and not state then
        clear_hud_members()
    end
end)

-- pma-voice notifies the speaker locally and everyone else over the net.
-- The sender is excluded from setTalkingOnRadio, so radioActive is required.
AddEventHandler("pma-voice:radioActive", function(talking)
    local provider = Bridge.Radio.GetProvider()
    if (provider ~= "pma" and provider ~= "sky") or current_primary <= 0 then
        return
    end
    set_hud_talking(GetPlayerServerId(PlayerId()), talking == true, 1)
end)

RegisterNetEvent("pma-voice:setTalkingOnRadio", function(player_id, talking)
    local provider = Bridge.Radio.GetProvider()
    if (provider ~= "pma" and provider ~= "sky") or current_primary <= 0 then
        return
    end
    set_hud_talking(player_id, talking == true, 1)
end)

RegisterNetEvent("sky_voice:member", function(kind, room, player_id, active)
    if source ~= 65535 or kind ~= "radio" or current_secondary <= 0 or current_secondary ~= room
        or Bridge.Radio.GetProvider() ~= "sky" then return end
    set_hud_talking(player_id, active == true, 2)
end)

AddEventHandler("sky_phone:client:nuiReady", function()
    send_hud_config()
    send_hud_members()
end)

RegisterNetEvent("sky_phone:radio:notification", function(data)
    if not radio_settings.notifications or current_primary <= 0 then
        return
    end
    local locale = SkyPhoneLocales.Resolve(Config.Bridge.Locale).Nui.Apps.radio
    local template = data.joined and locale.memberJoined or locale.memberLeft
    SendNUIMessage({
        type = "notification:show",
        data = {
            appId = "radio",
            title = locale.name,
            text = template:gsub("{name}", tostring(data.playerName or locale.unknownMember)),
        },
    })
end)

local function try_auto_rejoin()
    if auto_rejoin_pending or current_primary > 0 then
        return
    end
    auto_rejoin_pending = true
    local result = request("get")
    if result.success then
        apply_server_state(result.data)
        local data = result.data or {}
        if radio_settings.autoRejoin and tonumber(data.savedFrequency) and tonumber(data.savedFrequency) > 0 then
            local joined = join_radio(data.savedFrequency, data.savedSecondaryFrequency)
            if not joined.success then
                Bridge.Debug("warn", "[sky_phone] Radio auto-rejoin failed: %s", tostring(joined.error))
            end
        end
    end
    auto_rejoin_pending = false
end

AddEventHandler("playerSpawned", function()
    SetTimeout(2000, try_auto_rejoin)
end)

AddEventHandler("onClientResourceStart", function(resource_name)
    if resource_name == GetCurrentResourceName() then
        SetTimeout(5000, try_auto_rejoin)
    end
end)

RegisterNetEvent("yaca:external:setRadioFrequency", function(channel, frequency)
    if Bridge.Radio.GetProvider() ~= "yaca" then
        return
    end
    local channel_id = tonumber(channel)
    local value = math.max(0, tonumber(frequency) or 0)
    -- Our own approved joins/leaves are echoed by Yaca. Do not submit another
    -- join (and hit its rate limit) while applying or confirming that state.
    if provider_joining or (channel_id == 1 and value == current_primary)
        or (channel_id == 2 and value == current_secondary) then return end
    if channel_id == 1 then
        hud_members[1] = {}
        pending_members = {}
        current_primary = value
        if value == 0 then
            current_secondary = 0
            hud_members[2] = {}
            hud_talking = {}
            request("disconnect")
        else
            local result = request("connect", { frequency = current_primary, secondaryFrequency = current_secondary })
            if not result.success then reset_radio(result.error); request("disconnect") end
        end
    elseif channel_id == 2 then
        hud_members[2] = {}
        pending_members = {}
        current_secondary = value == current_primary and 0 or value
        if current_primary > 0 then
            local result = request("connect", { frequency = current_primary, secondaryFrequency = current_secondary })
            if not result.success then reset_radio(result.error); request("disconnect") end
        end
    end
    send_hud_members()
end)
