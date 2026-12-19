Citizen.Await(SkyPhoneConfigurator.Ready)

-- Standalone inventory adapter: used when no supported inventory resource is running.
-- There is no inventory resource: every connected player always carries exactly one
-- phone, which opens with the keybind or /phone. Nothing else can be given or taken,
-- so SIM cards and item metadata stay off (the bridge forces Unique/SIM to false).

if Bridge.Inventory.Name ~= "standalone" then
    return
end

local function is_player(source)
    source = tonumber(source)
    return source ~= nil and source > 0 and Bridge.Framework.GetIdentifier(source) ~= nil
end

local function has_metadata(metadata)
    return type(metadata) == "table" and next(metadata) ~= nil
end

local function phone_item()
    return {
        name = Config.Phone.Item,
        slot = Config.Phone.Item,
        count = 1,
        amount = 1,
        metadata = {},
    }
end

Bridge.Inventory.GetResourceName = GetCurrentResourceName

function Bridge.Inventory.GetSlot(source, slot_id)
    if tostring(slot_id) ~= Config.Phone.Item or not is_player(source) then
        return nil
    end
    return phone_item()
end

function Bridge.Inventory.GetSlotsWithItem(source, item_name, metadata)
    if item_name ~= Config.Phone.Item or has_metadata(metadata) or not is_player(source) then
        return {}
    end
    return { phone_item() }
end

function Bridge.Inventory.SetSlotMetadata()
    return false
end

function Bridge.Inventory.CanCarryItem()
    return false
end

function Bridge.Inventory.AddItem()
    return false
end

function Bridge.Inventory.RemoveItem()
    return 0
end

function Bridge.Inventory.RegisterUsableItem()
    return true
end
