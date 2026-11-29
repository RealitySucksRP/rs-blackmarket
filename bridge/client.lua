Bridge = Bridge or {}
Bridge.ActiveDealerTargets = Bridge.ActiveDealerTargets or {}

local function targetName(marketId)
    return ('rs_blackmarket_dealer_%s'):format(tostring(marketId))
end

function Bridge.Notify(message, notifyType)
    if GetResourceState('qbx_core') == 'started' then
        local ok = pcall(function() exports.qbx_core:Notify(tostring(message or ''), notifyType or 'inform', 5000) end)
        if ok then return true end
    end
    lib.notify({ title = 'Black Market', description = message, type = notifyType or 'inform' })
    return true
end

RegisterNetEvent('rs-blackmarket:client:bridgeNotify', function(message, notifyType)
    Bridge.Notify(message, notifyType)
end)

local function addTextUiTarget(marketId, ped, options)
    local entry = { type = 'textui', active = true, ped = ped, shown = false }
    Bridge.ActiveDealerTargets[marketId] = entry
    CreateThread(function()
        while entry.active and DoesEntityExist(ped) do
            local wait = 500
            local coords = options.coords or GetEntityCoords(ped)
            local dist = #(GetEntityCoords(PlayerPedId()) - coords)
            if dist <= (options.distance or 1.8) then
                wait = 0
                if not entry.shown then
                    lib.showTextUI(('[E] %s'):format(options.label or 'Black Market Dealer'))
                    entry.shown = true
                end
                if IsControlJustReleased(0, 38) and (not options.canTrigger or options.canTrigger()) then
                    if options.onSelect then options.onSelect() end
                    Wait(350)
                end
            elseif entry.shown then
                lib.hideTextUI(); entry.shown = false
            end
            Wait(wait)
        end
        if entry.shown then lib.hideTextUI() end
    end)
end

function Bridge.AddDealerTarget(marketId, ped, options)
    Bridge.RemoveDealerTarget(marketId, ped)
    local name = targetName(marketId)

    if GetResourceState('ox_target') == 'started' then
        local ok, accepted = pcall(function()
            return exports.ox_target:addLocalEntity(ped, {{
                name = name,
                label = options.label or 'Black Market Dealer',
                icon = options.icon or 'fas fa-mask',
                distance = options.distance or 1.8,
                canInteract = function() return not options.canTrigger or options.canTrigger() end,
                onSelect = function() if options.onSelect then options.onSelect() end end,
            }})
        end)
        if ok and accepted ~= false then
            Bridge.ActiveDealerTargets[marketId] = { type = 'ox_target', ped = ped, name = name }
            return true
        end
    end

    if GetResourceState('qb-target') == 'started' then
        local ok, accepted = pcall(function()
            return exports['qb-target']:AddTargetEntity(ped, {
                options = {{
                    icon = options.icon or 'fas fa-mask',
                    label = options.label or 'Black Market Dealer',
                    canInteract = function() return not options.canTrigger or options.canTrigger() end,
                    action = function() if options.onSelect then options.onSelect() end end,
                }},
                distance = options.distance or 1.8,
            })
        end)
        if ok and accepted ~= false then
            Bridge.ActiveDealerTargets[marketId] = { type = 'qb-target', ped = ped, name = name }
            return true
        end
    end

    addTextUiTarget(marketId, ped, options)
    return true
end

function Bridge.RemoveDealerTarget(marketId, ped)
    local entry = Bridge.ActiveDealerTargets[marketId]
    if not entry then return end
    if entry.type == 'textui' then
        entry.active = false
        if entry.shown then lib.hideTextUI() end
    elseif entry.type == 'ox_target' and GetResourceState('ox_target') == 'started' then
        pcall(function() exports.ox_target:removeLocalEntity(ped or entry.ped, { entry.name }) end)
    elseif entry.type == 'qb-target' and GetResourceState('qb-target') == 'started' then
        pcall(function() exports['qb-target']:RemoveTargetEntity(ped or entry.ped, { entry.name }) end)
    end
    Bridge.ActiveDealerTargets[marketId] = nil
end
