Bridge = Bridge or {}

local function started(resourceName)
    return resourceName and GetResourceState(resourceName) == 'started'
end

function Bridge.ResourceStarted(resourceName)
    return started(resourceName)
end

function Bridge.GetFramework()
    if started('qbx_core') then return 'qbox' end
    if started('qb-core') then return 'qbcore' end
    if started('es_extended') then return 'esx' end
    return 'standalone'
end

function Bridge.GetInventoryProvider()
    if started('ox_inventory') then return 'ox_inventory' end
    if started('qb-inventory') then return 'qb-inventory' end
    if started('qs-inventory') then return 'qs-inventory' end
    return 'framework'
end

function Bridge.RefreshDetection()
    Bridge.Framework = Bridge.GetFramework()
    Bridge.Inventory = Bridge.GetInventoryProvider()
    Bridge.UsesOxInventory = Bridge.Inventory == 'ox_inventory'
    return Bridge.Framework
end

local function trimTrailingSlash(path)
    return tostring(path or ''):gsub('/+$', '')
end

function Bridge.GetInventoryImageBasePath()
    local imageConfig = Config.InventoryImages or {}
    if imageConfig.ImagePath and imageConfig.ImagePath ~= '' then return imageConfig.ImagePath end
    if started('ox_inventory') then return 'ox_inventory/web/images/' end
    if started('qb-inventory') then return 'qb-inventory/html/images/' end
    if started('qs-inventory') then return 'qs-inventory/html/images/' end
    return 'ox_inventory/web/images/'
end

function Bridge.GetImageFileName(itemName)
    local imageConfig = Config.InventoryImages or {}
    local mode = tostring(imageConfig.ImageCase or 'lower'):lower()
    local name = tostring(itemName or '')
    if mode == 'upper' then name = string.upper(name)
    elseif mode ~= 'none' and mode ~= 'original' then name = string.lower(name) end
    return name .. tostring(imageConfig.ImageExtension or '.png')
end

function Bridge.GetImagePath(itemName)
    return ('nui://%s/%s'):format(trimTrailingSlash(Bridge.GetInventoryImageBasePath()), Bridge.GetImageFileName(itemName))
end

Bridge.RefreshDetection()
