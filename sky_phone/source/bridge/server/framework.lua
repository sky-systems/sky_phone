-- Each adapter selects its provider once, after the SQL-backed startup settings are available.
Citizen.Await(SkyPhoneConfigurator.Ready)

local configured_framework = Config.Bridge.Framework

if configured_framework == "auto" then
    if GetResourceState("es_extended") == "started" then
        configured_framework = "esx"
    elseif GetResourceState("qbx_core") == "started" then
        configured_framework = "qbox"
    elseif GetResourceState("qb-core") == "started" then
        configured_framework = "qb"
    else
        -- No supported framework is running: use the standalone adapter.
        configured_framework = "standalone"
        Bridge.Debug("warn", "[sky_phone] No ESX, QBCore or Qbox resource is started; running standalone. Start your framework before sky_phone if this is not intended.")
    end
end

if configured_framework ~= "esx" and configured_framework ~= "qbox" and configured_framework ~= "qb"
    and configured_framework ~= "standalone" then
    error(("[sky_phone] Unsupported or unavailable framework '%s'."):format(tostring(configured_framework)))
end

Bridge.Framework.Name = configured_framework

function Bridge.Framework.GetName()
    return Bridge.Framework.Name
end
