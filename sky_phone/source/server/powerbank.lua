Bridge.Database.AfterMigration("sky_phone", function()
    local item_name = "powerbank"
    local registered = false

    function SkyPhoneBattery.HasPowerbank(source)
        for _, slot in ipairs(Bridge.Inventory.GetSlotsWithItem(source, item_name)) do
            if slot.name == item_name and (tonumber(slot.count or slot.amount) or 0) > 0 then
                return true
            end
        end
        return false
    end

    local function use_powerbank(source)
        if not Config.Battery.Enabled or not SkyPhone.AllowOperation(source, "powerbank", 10, 10) then
            return
        end
        -- UsePowerbank checks the live inventory after resolving the equipped phone.
        SkyPhoneBattery.UsePowerbank(source)
    end

    -- Leave other resources' item handlers untouched until batteries are enabled.
    local function register_powerbank()
        if registered or not Config.Battery.Enabled or Bridge.Inventory.Name == "standalone" then
            return
        end
        if item_name == Config.Phone.Item or item_name == Config.Sim.RegisteredItem or item_name == Config.Sim.AnonymousItem then
            Bridge.Debug("error", "[sky_phone] The powerbank item cannot also be a phone or SIM item.")
            return
        end
        registered = Bridge.Inventory.RegisterUsableItem(item_name, use_powerbank)
        if not registered then
            error(("[sky_phone] Inventory '%s' did not register the powerbank item."):format(Bridge.Inventory.GetResourceName()))
        end
    end

    register_powerbank()
    AddEventHandler("sky_phone:configurator:serverUpdated", register_powerbank)
end)
