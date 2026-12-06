function Bridge.Calls.GetProvider()
    return Bridge.Voice.Resolve(Config.Calls.VoiceProvider)
end

function Bridge.Calls.IsAvailable()
    local selected = Bridge.Calls.GetProvider()
    return selected ~= nil and (selected ~= "yaca" or Bridge.Yaca.IsEnabled())
end

function Bridge.Calls.SupportsSpeaker()
    local selected = Bridge.Calls.GetProvider()
    return Bridge.Speaker.IsEnabled() and (selected == "yaca" or selected == "saltychat" or selected == "pma")
end

function Bridge.Calls.SupportsMute()
    return Bridge.Calls.GetProvider() ~= nil
end

local sky_calls = {}

local function set_sky_call(player_source, channel)
    local called, ok, reason = pcall(function()
        return exports.sky_voice:setPlayerCall(player_source, channel)
    end)
    if not called or not ok then
        Bridge.Debug("error", "[sky_phone] Sky Voice call assignment failed: %s", tostring(called and reason or ok))
        return false
    end
    return true
end

local function release_sky_call(player_source, channel)
    if GetResourceState("sky_voice") ~= "started" then return end
    local state = exports.sky_voice:getPlayerVoiceState(player_source)
    if state and state.call == channel then set_sky_call(player_source, 0) end
end

-- SaltyChat's alive export controls general speech, not just the telephone.
-- Remember the pre-mute voice state; never revive a dead/downed player on unmute.
local salty_muted = {}
local function player_is_dead(player_source)
    if Bridge.PlayerState then return Bridge.PlayerState.Get(player_source).dead end
    local player = Player(player_source)
    local state = player and player.state
    if state and (state.isDead or state.dead or state.isdead or state.inlaststand) then return true end
    local ped = GetPlayerPed(player_source)
    return not ped or ped == 0 or GetEntityHealth(ped) <= 0
end
local function set_salty_muted(player_source, enabled)
    if GetResourceState("saltychat") ~= "started" then return false end
    local success, err = pcall(function()
        local previous = salty_muted[player_source]
        if enabled then
            if previous then return end
            local alive = exports.saltychat:GetPlayerAlive(player_source)
            assert(type(alive) == "boolean", "SaltyChat returned an invalid alive state")
            exports.saltychat:SetPlayerAlive(player_source, false)
            salty_muted[player_source] = { alive = alive }
        elseif previous then
            exports.saltychat:SetPlayerAlive(player_source, previous.alive and not player_is_dead(player_source))
            salty_muted[player_source] = nil
        end
    end)
    if not success then
        Bridge.Debug("error", "[sky_phone] SaltyChat could not update mute for source %s: %s",
            tostring(player_source), tostring(err), { always = true })
    end
    return success
end
CreateThread(function()
    while true do
        Wait(next(salty_muted) and 250 or 1000)
        if GetResourceState("saltychat") == "started" then
            for player_source, previous in pairs(salty_muted) do
                local success, err = pcall(function()
                    if player_is_dead(player_source) then previous.alive = false end
                    -- A revive/voice refresh can restore alive while the call is muted.
                    if exports.saltychat:GetPlayerAlive(player_source) then
                        previous.alive = not player_is_dead(player_source)
                        exports.saltychat:SetPlayerAlive(player_source, false)
                    end
                end)
                if not success then
                    Bridge.Debug("error", "[sky_phone] SaltyChat could not maintain mute for source %s: %s",
                        tostring(player_source), tostring(err), { always = true })
                end
            end
        end
    end
end)
AddEventHandler("playerDropped", function() salty_muted[source] = nil end)
AddEventHandler("onResourceStop", function(resource)
    if resource == "saltychat" then salty_muted = {} return end
    if resource == GetCurrentResourceName() then
        for player_source in pairs(salty_muted) do set_salty_muted(player_source, false) end
    end
end)

function Bridge.Calls.Start(identifier, player_handles, channel)
    local selected = Bridge.Calls.GetProvider()
    if selected == "sky" then
        local caller, recipient = tonumber(player_handles[1]), tonumber(player_handles[2])
        if not caller or not recipient or not set_sky_call(caller, channel) then return false, selected end
        if not set_sky_call(recipient, channel) then
            release_sky_call(caller, channel)
            return false, selected
        end
        sky_calls[identifier] = channel
        return true, selected
    end
    if selected == "pma" then
        return SkyPhonePmaCalls.Start(identifier, player_handles, channel), selected
    end
    if selected == "yaca" then
        if not Bridge.Yaca.IsEnabled() then
            return false, selected
        end
        local caller_source = tonumber(player_handles[1])
        local target_source = tonumber(player_handles[2])
        if not caller_source or not target_source then
            Bridge.Debug(
                "error",
                "[sky_phone] Yaca refused call %s because a player source was invalid.",
                tostring(identifier),
                { always = true }
            )
            return false, selected
        end

        local success, error_message = pcall(function()
            exports["yaca-voice"]:callPlayer(caller_source, target_source, true)
        end)
        if not success then
            Bridge.Debug(
                "error",
                "[sky_phone] Yaca could not start call %s: %s",
                tostring(identifier),
                tostring(error_message),
                { always = true }
            )
            return false, selected
        end
        return true, selected
    end
    if selected ~= "saltychat" then
        return false, nil
    end

    local success, error_message = pcall(function()
        exports.saltychat:AddPlayersToCall(tostring(identifier), player_handles)
    end)
    if not success then
        Bridge.Debug(
            "error",
            "[sky_phone] SaltyChat could not add players to call %s: %s",
            tostring(identifier),
            tostring(error_message),
            { always = true }
        )
        return false, selected
    end
    return true, selected
end

function Bridge.Calls.Stop(identifier, player_handles, provider)
    local selected = provider or Bridge.Calls.GetProvider()
    if selected == "sky" then
        local channel = sky_calls[identifier]
        sky_calls[identifier] = nil
        if channel then
            for _, player in ipairs(player_handles) do release_sky_call(tonumber(player), channel) end
        end
        return
    end
    if selected == "pma" then SkyPhonePmaCalls.Stop(identifier) return end
    if selected == "yaca" then
        if GetResourceState("yaca-voice") ~= "started" then
            return
        end
        local caller_source = tonumber(player_handles[1])
        local target_source = tonumber(player_handles[2])
        if not caller_source or not target_source then
            Bridge.Debug(
                "error",
                "[sky_phone] Yaca could not stop call %s because a player source was invalid.",
                tostring(identifier),
                { always = true }
            )
            return
        end

        local success, error_message = pcall(function()
            exports["yaca-voice"]:callPlayer(caller_source, target_source, false)
        end)
        if not success then
            Bridge.Debug(
                "error",
                "[sky_phone] Yaca could not stop call %s: %s",
                tostring(identifier),
                tostring(error_message),
                { always = true }
            )
        end
        return
    end
    if selected ~= "saltychat" or GetResourceState("saltychat") ~= "started" then
        return
    end

    for _, player_source in ipairs(player_handles) do set_salty_muted(tonumber(player_source), false) end
    local success, error_message = pcall(function()
        exports.saltychat:RemovePlayersFromCall(tostring(identifier), player_handles)
    end)
    if not success then
        Bridge.Debug(
            "error",
            "[sky_phone] SaltyChat could not remove players from call %s: %s",
            tostring(identifier),
            tostring(error_message),
            { always = true }
        )
    end
end

function Bridge.Calls.SetSpeaker(player_source, enabled, provider)
    if enabled == true and not Bridge.Speaker.IsEnabled() then
        return false
    end
    local selected = provider or Bridge.Calls.GetProvider()
    if selected == "pma" then
        return SkyPhonePmaCalls.Set(tonumber(player_source), "speakers", enabled)
    end
    local resource_name = Bridge.Voice.resources[selected]
    if (selected ~= "yaca" and selected ~= "saltychat")
        or GetResourceState(resource_name) ~= "started"
    then
        return false
    end

    local success, error_message = pcall(function()
        if selected == "yaca" then
            exports["yaca-voice"]:enablePhoneSpeaker(tonumber(player_source), enabled == true)
        else
            exports.saltychat:SetPhoneSpeaker(tonumber(player_source), enabled == true)
        end
    end)
    if not success then
        Bridge.Debug(
            "error",
            "[sky_phone] %s could not update the phone speaker for source %s: %s",
            selected == "yaca" and "Yaca" or "SaltyChat",
            tostring(player_source),
            tostring(error_message),
            { always = true }
        )
        return false
    end
    return true
end

function Bridge.Calls.SetMuted(player_source, enabled, provider)
    local selected = provider or Bridge.Calls.GetProvider()
    if selected == "sky" then
        if GetResourceState("sky_voice") ~= "started" then return false end
        local called, ok, reason = pcall(function()
            return exports.sky_voice:setPlayerCallMuted(tonumber(player_source), enabled)
        end)
        if not called or not ok then
            Bridge.Debug("error", "[sky_phone] Sky Voice call mute failed: %s", tostring(called and reason or ok))
            return false
        end
        return true
    end
    if selected == "pma" then
        return SkyPhonePmaCalls.Set(tonumber(player_source), "muted", enabled)
    end
    if selected == "saltychat" then return set_salty_muted(tonumber(player_source), enabled == true) end
    if selected ~= "yaca" or GetResourceState("yaca-voice") ~= "started" then
        return false
    end

    local success, error_message = pcall(function()
        exports["yaca-voice"]:muteOnPhone(tonumber(player_source), enabled == true)
    end)
    if not success then
        Bridge.Debug(
            "error",
            "[sky_phone] Yaca could not update the phone mute state for source %s: %s",
            tostring(player_source),
            tostring(error_message),
            { always = true }
        )
        return false
    end
    return true
end

function Bridge.Radio.GetProvider()
    return Bridge.Voice.Resolve(Config.Radio.VoiceProvider)
end

function Bridge.Radio.SupportsSecondary()
    local selected = Bridge.Radio.GetProvider()
    return Config.Radio.AllowSecondary and (selected == "sky" or selected == "yaca" or selected == "saltychat")
end

function Bridge.Radio.SupportsSpeaker()
    return Bridge.Speaker.IsEnabled() and Bridge.Radio.GetProvider() == "saltychat"
end

function Bridge.Radio.SetPlayerSpeaker(player_source, enabled)
    if enabled == true and not Bridge.Speaker.IsEnabled() then
        return false
    end
    if Bridge.Radio.GetProvider() ~= "saltychat" then
        return false
    end

    local success, error_message = pcall(function()
        exports.saltychat:SetPlayerRadioSpeaker(tonumber(player_source), enabled == true)
    end)
    if not success then
        Bridge.Debug(
            "error",
            "[sky_phone] SaltyChat could not update the radio speaker for source %s: %s",
            tostring(player_source),
            tostring(error_message),
            { always = true }
        )
        return false
    end
    return true
end

function Bridge.Radio.ConnectSkyPlayer(player, primary, secondary)
    local called, ok, reason = pcall(function()
        local voice = exports.sky_voice
        local previous = voice:getPlayerVoiceState(player)
        local joined, failure = voice:setPlayerRadio(player, primary)
        if not joined then return false, failure end
        joined, failure = voice:setPlayerSecondaryRadio(player, secondary)
        if joined then return true end

        local restored = voice:setPlayerRadio(player, previous and previous.radio or 0)
        if restored then restored = voice:setPlayerSecondaryRadio(player, previous and previous.secondary_radio or 0) end
        if not restored then
            Bridge.Debug("error", "[sky_phone] Could not restore the previous Sky Voice radio channels.")
        end
        return false, failure
    end)
    if not called or not ok then
        Bridge.Debug("error", "[sky_phone] Sky Voice radio assignment failed: %s", tostring(called and reason or ok))
        return false
    end
    return true
end

function Bridge.Radio.DisconnectPlayer(player_source, provider)
    local selected = provider or Bridge.Radio.GetProvider()
    local ok, result = pcall(function()
        if selected == "sky" then
            if GetResourceState("sky_voice") ~= "started" then return true end
            local voice = exports.sky_voice
            local secondary = voice:setPlayerSecondaryRadio(tonumber(player_source), 0)
            local primary = voice:setPlayerRadio(tonumber(player_source), 0)
            return secondary and primary
        elseif selected == "pma" then
            exports["pma-voice"]:setPlayerRadio(tonumber(player_source), 0)
        elseif selected == "saltychat" then
            exports.saltychat:SetPlayerRadioSpeaker(tonumber(player_source), false)
            exports.saltychat:SetPlayerRadioChannel(tonumber(player_source), "", true)
            exports.saltychat:SetPlayerRadioChannel(tonumber(player_source), "", false)
        elseif selected == "yaca" then
            exports["yaca-voice"]:setPlayerRadioChannel(tonumber(player_source), 1, "0")
            exports["yaca-voice"]:setPlayerRadioChannel(tonumber(player_source), 2, "0")
        end
    end)
    if not ok or result == false then Bridge.Debug("error", "[sky_phone] Radio disconnect failed: %s", tostring(result)) end
    return ok and result ~= false
end
