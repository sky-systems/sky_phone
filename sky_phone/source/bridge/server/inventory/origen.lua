Citizen.Await(SkyPhoneConfigurator.Ready)

if Bridge.Inventory.Name ~= "origen" then
    return
end

local inventory = exports.origen_inventory
local inventory_reader

local function normalize(item)
    local normalized = Bridge.Inventory.NormalizeItem(item)
    if not normalized or not normalized.name or normalized.amount < 1 then
        return nil
    end
    return normalized
end

local function get_inventory(source)
    local function read_inventory(method_name)
        if method_name == "getItems" then
            return inventory:getItems(source)
        end
        return inventory:getInventoryItems(source)
    end

    if inventory_reader then
        local success, items = pcall(read_inventory, inventory_reader)
        if success then
            return type(items) == "table" and items or {}
        end
        inventory_reader = nil
    end

    local success, items = pcall(read_inventory, "getItems")
    if success then
        inventory_reader = "getItems"
        return type(items) == "table" and items or {}
    end

    local legacy_success, legacy_items = pcall(read_inventory, "getInventoryItems")
    if legacy_success then
        inventory_reader = "getInventoryItems"
        Bridge.Debug(
            "warn",
            "[sky_phone] Origen inventory is using the legacy getInventoryItems export; update the provider if it is removed."
        )
        return type(legacy_items) == "table" and legacy_items or {}
    end

    error(("[sky_phone] Origen inventory could not read player items through getItems or getInventoryItems: %s")
        :format(tostring(legacy_items or items)))
end

function Bridge.Inventory.GetResourceName()
    return "origen_inventory"
end

function Bridge.Inventory.GetSlot(source, slot_id)
    for index, item in pairs(get_inventory(source)) do
        local normalized = normalize(item)
        local item_slot = normalized and (normalized.slot or tonumber(index)) or nil
        if normalized and item_slot and tostring(item_slot) == tostring(slot_id) then
            normalized.slot = item_slot
            return normalized
        end
    end
    return nil
end

function Bridge.Inventory.GetSlotsWithItem(source, item_name, metadata)
    local matches = {}
    for index, item in pairs(get_inventory(source)) do
        local normalized = normalize(item)
        if normalized and normalized.name == item_name
            and Bridge.Inventory.MetadataMatches(normalized.metadata, metadata) then
            normalized.slot = normalized.slot or tonumber(index) or index
            matches[#matches + 1] = normalized
        end
    end
    return matches
end

function Bridge.Inventory.SetSlotMetadata(source, slot_id, metadata)
    local slot = Bridge.Inventory.GetSlot(source, slot_id)
    if not slot then
        return false
    end

    local requested_metadata = type(metadata) == "table" and metadata or {}
    inventory:setMetadata(source, slot.slot, requested_metadata)
    local updated = Bridge.Inventory.GetSlot(source, slot.slot)
    return updated and Bridge.Inventory.MetadataMatches(updated.metadata, requested_metadata) or false
end

function Bridge.Inventory.CanCarryItem(source, item_name, count)
    return inventory:canCarryItem(source, item_name, count) == true
end

function Bridge.Inventory.AddItem(source, item_name, count, slot, metadata)
    if not Bridge.Inventory.CanCarryItem(source, item_name, count, metadata) then
        return false
    end
    return inventory:addItem(source, item_name, count, slot, metadata or {}) == true
end

function Bridge.Inventory.RemoveItem(source, item_name, count, slot, metadata)
    if metadata and not slot then
        local slots = Bridge.Inventory.GetSlotsWithItem(source, item_name, metadata)
        slot = slots[1] and slots[1].slot or nil
        if not slot then
            return 0
        end
    end
    return inventory:removeItem(source, item_name, count, slot) == true and count or 0
end

function Bridge.Inventory.RegisterUsableItem(item_name, callback)
    return Bridge.Framework.RegisterUsableItem(item_name, function(source, ...)
        callback(source, normalize(Bridge.Inventory.ResolveUsableItem(...)))
    end)
end
