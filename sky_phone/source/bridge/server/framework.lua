-- Each adapter selects its provider once, after the SQL-backed startup settings are available.
Citizen.Await(SkyPhoneConfigurator.Ready)

local configured_framework = Bridge.Framework.Resolve(Config.Bridge.Framework)
if Config.Bridge.Framework == "auto" and configured_framework == "standalone" then
    Bridge.Debug("warn", "[sky_phone] No ESX, QBCore or Qbox resource is started. Running standalone. Start your framework before sky_phone if this is not intended.")
end

if configured_framework ~= "esx" and configured_framework ~= "qbox" and configured_framework ~= "qb"
    and configured_framework ~= "standalone" then
    error(("[sky_phone] Unsupported or unavailable framework '%s'."):format(tostring(configured_framework)))
end

Bridge.Framework.Name = configured_framework

function Bridge.Framework.GetName()
    return Bridge.Framework.Name
end

-- Only listen for server-side framework events. A character can log out without disconnecting.
function Bridge.Framework.RegisterJobEvents(on_change)
    local function refresh(player_source)
        on_change(player_source, false)
    end
    local function unload(player_source)
        on_change(player_source, true)
    end

    if configured_framework == "esx" then
        AddEventHandler("esx:playerLoaded", refresh)
        AddEventHandler("esx:setJob", refresh)
        AddEventHandler("esx:playerDropped", unload)
    elseif configured_framework == "qb" or configured_framework == "qbox" then
        AddEventHandler("QBCore:Server:PlayerLoaded", function(player)
            refresh(player.PlayerData.source)
        end)
        AddEventHandler("QBCore:Server:OnJobUpdate", refresh)
        AddEventHandler("QBCore:Server:SetDuty", refresh)
        AddEventHandler("QBCore:Server:OnPlayerUnload", unload)
    elseif configured_framework == "standalone" then
        AddEventHandler("playerJoining", function()
            refresh(source)
        end)
    end
end

if configured_framework ~= "esx" then
    function Bridge.Framework.GetOnDutyJob(source)
        local job = Bridge.Framework.GetJob(source)
        if job.onDuty then return job.name end
    end
end
