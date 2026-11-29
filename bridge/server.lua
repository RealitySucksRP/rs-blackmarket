Bridge = Bridge or {}

local QB, ESX

local function started(name) return name and GetResourceState(name) == 'started' end
local function safe(fn, ...)
    local args = table.pack(...)
    local ok, a, b = pcall(function() return fn(table.unpack(args, 1, args.n)) end)
    if not ok then
        if Config.Debug then print(('[rs-blackmarket] internal bridge error: %s'):format(tostring(a))) end
        return nil
    end
    return a, b
end

local function getQB()
    if QB then return QB end
    if started('qb-core') then QB = safe(function() return exports['qb-core']:GetCoreObject() end) end
    return QB
end

local function getESX()
    if ESX then return ESX end
    if started('es_extended') then ESX = safe(function() return exports.es_extended:getSharedObject() end) end
    return ESX
end

function Bridge.GetPlayer(src)
    src = tonumber(src)
    if not src then return nil end
    if Bridge.GetFramework() == 'qbox' and started('qbx_core') then
        return safe(function() return exports.qbx_core:GetPlayer(src) end)
    end
    local qb = getQB()
    if qb and qb.Functions and qb.Functions.GetPlayer then return safe(qb.Functions.GetPlayer, src) end
    local esx = getESX()
    if esx and esx.GetPlayerFromId then return safe(esx.GetPlayerFromId, src) end
    return nil
end

function Bridge.GetJob(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    if player.PlayerData then
        local job = player.PlayerData.job
        return type(job) == 'table' and job.name or job
    end
    if player.getJob then
        local job = safe(player.getJob)
        return type(job) == 'table' and job.name or job
    end
    return nil
end

function Bridge.GetCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    local ok, c = pcall(GetEntityCoords, ped)
    if not ok then return nil end
    return c and vector3(c.x, c.y, c.z) or nil
end

local function paymentMode()
    return tostring((Config.Payment and Config.Payment.mode) or 'cash'):lower()
end

local function frameworkMoney(src, account)
    if Bridge.GetFramework() == 'qbox' and started('qbx_core') then
        return tonumber(safe(function() return exports.qbx_core:GetMoney(src, account) end)) or 0
    end
    local player = Bridge.GetPlayer(src)
    if player and player.Functions and player.Functions.GetMoney then
        return tonumber(safe(player.Functions.GetMoney, account)) or 0
    end
    if player and player.getAccount and account == 'bank' then
        local a = safe(player.getAccount, 'bank')
        return type(a) == 'table' and tonumber(a.money) or 0
    end
    if player and player.getMoney and account == 'cash' then return tonumber(safe(player.getMoney)) or 0 end
    return 0
end

local function removeFrameworkMoney(src, account, amount, reason)
    if frameworkMoney(src, account) < amount then return false end
    if Bridge.GetFramework() == 'qbox' and started('qbx_core') then
        return safe(function() return exports.qbx_core:RemoveMoney(src, account, amount, reason) end) == true
    end
    local player = Bridge.GetPlayer(src)
    if player and player.Functions and player.Functions.RemoveMoney then return safe(player.Functions.RemoveMoney, account, amount, reason) == true end
    if player and account == 'bank' and player.removeAccountMoney then
        return safe(function() player.removeAccountMoney('bank', amount, reason); return true end) == true
    end
    if player and account == 'cash' and player.removeMoney then
        return safe(function() player.removeMoney(amount, reason); return true end) == true
    end
    return false
end

local function addFrameworkMoney(src, account, amount, reason)
    if Bridge.GetFramework() == 'qbox' and started('qbx_core') then
        return safe(function() return exports.qbx_core:AddMoney(src, account, amount, reason) end) == true
    end
    local player = Bridge.GetPlayer(src)
    if player and player.Functions and player.Functions.AddMoney then return safe(player.Functions.AddMoney, account, amount, reason) == true end
    if player and account == 'bank' and player.addAccountMoney then
        return safe(function() player.addAccountMoney('bank', amount, reason); return true end) == true
    end
    if player and account == 'cash' and player.addMoney then
        return safe(function() player.addMoney(amount, reason); return true end) == true
    end
    return false
end

function Bridge.GetMoney(src)
    local mode = paymentMode()
    if mode == 'none' then return math.huge end
    if mode == 'cash' then return frameworkMoney(src, 'cash') end
    if mode == 'bank' then return frameworkMoney(src, 'bank') end
    if mode == 'item' then
        if started('ox_inventory') then return tonumber(safe(function() return exports.ox_inventory:GetItemCount(src, Config.Payment.item) end)) or 0 end
        local player = Bridge.GetPlayer(src)
        local item = player and player.Functions and player.Functions.GetItemByName and safe(player.Functions.GetItemByName, Config.Payment.item)
        if not item and player and player.getInventoryItem then
            item = safe(player.getInventoryItem, Config.Payment.item)
        end
        return item and tonumber(item.amount or item.count) or 0
    end
    return 0
end

function Bridge.RemoveMoney(src, amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if amount <= 0 then return true end
    local mode = paymentMode()
    if mode == 'none' then return true end
    if mode == 'cash' then return removeFrameworkMoney(src, 'cash', amount, 'rs-blackmarket purchase') end
    if mode == 'bank' then return removeFrameworkMoney(src, 'bank', amount, 'rs-blackmarket purchase') end
    if mode == 'item' then return Bridge.RemoveItem(src, Config.Payment.item, amount) end
    return false
end

function Bridge.AddMoney(src, amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if amount <= 0 then return true end
    local mode = paymentMode()
    if mode == 'none' then return true end
    if mode == 'cash' then return addFrameworkMoney(src, 'cash', amount, 'rs-blackmarket refund') end
    if mode == 'bank' then return addFrameworkMoney(src, 'bank', amount, 'rs-blackmarket refund') end
    if mode == 'item' then return Bridge.AddItem(src, Config.Payment.item, amount) end
    return false
end

function Bridge.AddItem(src, itemName, amount, metadata)
    if started('ox_inventory') then return safe(function() return exports.ox_inventory:AddItem(src, itemName, amount, metadata) end) == true end
    local player = Bridge.GetPlayer(src)
    if player and player.Functions and player.Functions.AddItem then
        return safe(player.Functions.AddItem, itemName, amount, false, metadata) == true
    end
    if player and player.addInventoryItem then
        return safe(function() player.addInventoryItem(itemName, amount); return true end) == true
    end
    return false
end

function Bridge.RemoveItem(src, itemName, amount, metadata)
    if started('ox_inventory') then return safe(function() return exports.ox_inventory:RemoveItem(src, itemName, amount, metadata) end) == true end
    local player = Bridge.GetPlayer(src)
    if player and player.Functions and player.Functions.RemoveItem then
        return safe(player.Functions.RemoveItem, itemName, amount, false) == true
    end
    if player and player.removeInventoryItem then
        local item = player.getInventoryItem and safe(player.getInventoryItem, itemName)
        if item and (tonumber(item.count) or 0) < amount then return false end
        return safe(function() player.removeInventoryItem(itemName, amount); return true end) == true
    end
    return false
end

function Bridge.CanCarryItems(src, items)
    local totalWeight = 0
    local oxActive = started('ox_inventory')
    for _, entry in ipairs(items or {}) do
        if oxActive then
            local definition = safe(function() return exports.ox_inventory:Items(entry.name) end)
            if not definition then return false, ('Item %s is missing from ox_inventory.'):format(entry.name) end
            if safe(function() return exports.ox_inventory:CanCarryItem(src, entry.name, entry.quantity, entry.metadata) end) ~= true then
                return false, ('You do not have enough inventory space for %s.'):format(entry.label or entry.name)
            end
            totalWeight = totalWeight + ((tonumber(definition.weight) or 0) * (tonumber(entry.quantity) or 1))
        else
            local player = Bridge.GetPlayer(src)
            local shared = getQB()
            if shared and shared.Shared and shared.Shared.Items and not shared.Shared.Items[entry.name] then
                return false, ('Item %s is missing from the configured inventory.'):format(entry.name)
            end
            if not player then return false, 'Unable to load player inventory.' end
            if player.canCarryItem and safe(player.canCarryItem, entry.name, entry.quantity) ~= true then
                return false, ('You do not have enough inventory space for %s.'):format(entry.label or entry.name)
            end
        end
    end
    if oxActive and totalWeight > 0 then
        local canWeight = safe(function() return exports.ox_inventory:CanCarryWeight(src, totalWeight) end)
        if canWeight ~= true then
            return false, 'Combined order weight could not be confirmed for your inventory.'
        end
    end
    return true
end

function Bridge.Notify(src, message, notifyType)
    if Bridge.GetFramework() == 'qbox' and started('qbx_core') then
        local result = safe(function() exports.qbx_core:Notify(src, tostring(message or ''), notifyType or 'inform', 5000); return true end)
        if result then return true end
    end
    local qb = getQB()
    if qb and qb.Functions and qb.Functions.Notify then safe(qb.Functions.Notify, src, message, notifyType or 'primary', 5000); return true end
    TriggerClientEvent('rs-blackmarket:client:bridgeNotify', src, tostring(message or ''), notifyType or 'inform')
    return true
end

CreateThread(function()
    Wait(750)
    Bridge.RefreshDetection()
    print(('[rs-blackmarket] internal bridge ready framework=%s inventory=%s payment=%s'):format(
        tostring(Bridge.Framework), tostring(Bridge.Inventory), paymentMode()
    ))
end)
