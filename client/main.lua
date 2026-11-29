local spawnedPeds = {}
local marketCoords = {}
local currentSession = nil

local uiOpen = false
local opening = false
local lastCloseAt = 0
local REOPEN_COOLDOWN = 400
local uiGeneration = 0
local callbackFailures = {}
local syncState = { failures = 0, inFlight = false, lastSuccess = nil, retryMs = 3000 }

local function nowMs()
    return GetGameTimer()
end

local function notify(description, ntype)
    Bridge.Notify(description, ntype or 'error')
end

local function requestServer(name, ...)
    local ok, response = pcall(lib.callback.await, name, false, ...)
    if not ok or type(response) ~= 'table' then
        local now = nowMs()
        local previous = callbackFailures[name]
        if not previous or now - previous >= 60000 then
            print(('[rs-blackmarket] callback failed: %s | %s'):format(name,
                ok and 'missing or invalid response' or tostring(response)))
            callbackFailures[name] = now
        end
        return nil
    end
    if callbackFailures[name] then
        print(('[rs-blackmarket] callback recovered: %s'):format(name))
        callbackFailures[name] = nil
    end
    return response
end

local function closeUi()
    uiGeneration = uiGeneration + 1
    opening = false
    currentSession = nil
    uiOpen = false
    lastCloseAt = nowMs()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'hideUI' })
    TriggerServerEvent('rs-blackmarket:server:closeSession')
end

local function startInputLock(generation)
    CreateThread(function()
        while uiOpen and uiGeneration == generation do
            Wait(0)
            DisableAllControlActions(0)
            DisablePlayerFiring(PlayerId(), true)
            -- Keep Push-to-Talk (N) enabled for voice RP while browsing
            EnableControlAction(0, 249, true)
        end
    end)
end

local function startSessionWatchdog(marketId, generation)
    local maxDist = (tonumber(Config.Security and Config.Security.OpenDistance) or 3.0) + 1.5
    CreateThread(function()
        while uiOpen and uiGeneration == generation do
            Wait(400)
            local ped = PlayerPedId()
            if not DoesEntityExist(ped) or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then
                closeUi()
                return
            end
            local coords = marketCoords[marketId]
            if coords and #(GetEntityCoords(ped) - coords) > maxDist then
                closeUi()
                notify('You moved too far from the dealer.', 'error')
                return
            end
        end
    end)
end

RegisterNUICallback('buyItems', function(data, cb)
    if not currentSession or not currentSession.marketId or not currentSession.token then
        cb({ status = 'error', message = 'Invalid market session.' })
        notify('Invalid market session.', 'error')
        return
    end

    local session = currentSession
    local response = requestServer(
        'rs-blackmarket:server:purchaseItems',
        type(data) == 'table' and data.cart or {},
        session.marketId,
        session.token
    )

    if currentSession ~= session then
        cb({ status = 'error', message = 'The market session has closed.' })
        return
    end

    if not response then
        local message = 'Purchase confirmation was not received. Check your inventory and balance before trying again.'
        cb({ status = 'error', message = message })
        closeUi()
        notify(message, 'error')
        return
    end

    cb(response)

    if response.status == 'ok' then
        notify('Deal confirmed. Items delivered.', 'success')
        closeUi()
    else
        if response.message then
            notify(response.message, 'error')
        end
        if response.fatal then
            closeUi()
        end
    end
end)

RegisterNUICallback('runAction', function(data, cb)
    if not currentSession or not currentSession.marketId or not currentSession.token then
        cb({ status = 'error', message = 'Invalid market session.' })
        return notify('Invalid market session.', 'error')
    end

    local session = currentSession
    local response = requestServer('rs-blackmarket:server:runService',
        tostring(type(data) == 'table' and data.action or ''), session.marketId, session.token)
    if currentSession ~= session then cb({ status = 'error', message = 'The market session has closed.' }); return end
    cb(response or { status = 'error', message = 'No response from server.' })

    if response and response.status == 'ok' and response.clientEvent then
        local eventName = response.clientEvent
        closeUi()
        SetTimeout(100, function() TriggerEvent(eventName) end)
    elseif response and response.message then
        notify(response.message, 'error')
        if response.fatal then closeUi() end
    end
end)

RegisterNUICallback('hideFrame', function(_, cb)
    closeUi()
    cb({ status = 'ok' })
end)

local function startSessionRenewal(generation)
    local configuredTimeout = tonumber(Config.Security and Config.Security.SessionTimeoutSeconds) or 180
    local intervalMs = math.max(5000, math.min(45000, math.floor(configuredTimeout * 1000 / 3)))
    CreateThread(function()
        while uiOpen and uiGeneration == generation do
            Wait(intervalMs)
            if not uiOpen or uiGeneration ~= generation then return end
            local session = currentSession
            if session and session.token then
                local response = requestServer('rs-blackmarket:renewSession', session.marketId, session.token)
                if not uiOpen or uiGeneration ~= generation or currentSession ~= session then return end
                if response and response.status ~= 'ok' and response.fatal then
                    notify(response.message or 'The market session has ended.', 'error')
                    closeUi()
                    return
                end
            end
        end
    end)
end

local function OpenBlackMarket(marketId)
    if uiOpen or opening then return end
    if nowMs() - lastCloseAt < REOPEN_COOLDOWN then return end

    local ped = PlayerPedId()
    if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end

    opening = true
    local generation = uiGeneration

    local response = requestServer('rs-blackmarket:requestOpen', marketId)
    if generation ~= uiGeneration then return end

    if not response then
        opening = false
        notify('No response from server.', 'error')
        return
    end

    if response.status ~= 'ok' then
        opening = false
        if response.message then
            notify(response.message, 'error')
        end
        return
    end

    currentSession = {
        marketId = response.marketId,
        token = response.token
    }

    SendNUIMessage({
        action = 'showUI',
        products = response.products,
        balance = response.balance,
        paymentMode = response.paymentMode
    })
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)

    uiOpen = true
    opening = false
    startInputLock(generation)
    startSessionWatchdog(response.marketId, generation)
    startSessionRenewal(generation)
end

local function StartPoint(data, marketId)
    local model = type(data.ped) == 'string' and joaat(data.ped) or data.ped
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        print(('[rs-blackmarket] Invalid dealer ped model for market %s: %s'):format(tostring(marketId), tostring(data.ped)))
        return
    end

    RequestModel(model)
    local deadline = nowMs() + 5000
    while not HasModelLoaded(model) and nowMs() < deadline do Wait(25) end
    if not HasModelLoaded(model) then
        print(('[rs-blackmarket] Timed out loading dealer ped model for market %s'):format(tostring(marketId)))
        return
    end

    local coords = vector3(data.coords.x, data.coords.y, data.coords.z)
    local ped = CreatePed(0, model, coords.x, coords.y, coords.z - 1.0, data.heading or 0.0, false, false)
    SetEntityAsMissionEntity(ped, true, true)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetPedDiesWhenInjured(ped, false)
    SetPedFleeAttributes(ped, 0, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(model)

    spawnedPeds[marketId] = ped
    marketCoords[marketId] = coords

    Bridge.AddDealerTarget(marketId, ped, {
        label = 'Black Market Dealer',
        icon = 'fas fa-mask',
        distance = 1.5,
        coords = coords,
        canTrigger = function()
            local p = PlayerPedId()
            return not uiOpen and not opening and not IsEntityDead(p) and not IsPedInAnyVehicle(p, false)
                and (nowMs() - lastCloseAt >= REOPEN_COOLDOWN)
        end,
        onSelect = function()
            OpenBlackMarket(marketId)
        end
    })
end

local function RemovePoint(marketId, ped)
    Bridge.RemoveDealerTarget(marketId, ped)

    if ped and DoesEntityExist(ped) then
        DeleteEntity(ped)
    end

    spawnedPeds[marketId] = nil
    marketCoords[marketId] = nil
end

CreateThread(function()
    while true do
        Wait(syncState.retryMs)

        syncState.inFlight = true
        local visibleMarkets = requestServer('rs-blackmarket:getVisibleMarkets')
        syncState.inFlight = false
        if not visibleMarkets then
            syncState.failures = syncState.failures + 1
            syncState.retryMs = math.min(30000, 3000 * 2 ^ math.min(syncState.failures, 4))
            goto continue
        end
        syncState.failures, syncState.retryMs, syncState.lastSuccess = 0, 3000, nowMs()
        local shouldExist = {}

        for marketId, data in pairs(visibleMarkets) do
            shouldExist[marketId] = true
            if not spawnedPeds[marketId] or not DoesEntityExist(spawnedPeds[marketId]) then
                if spawnedPeds[marketId] then RemovePoint(marketId, spawnedPeds[marketId]) end
                StartPoint(data, marketId)
            end
        end

        for marketId, ped in pairs(spawnedPeds) do
            if not shouldExist[marketId] then
                RemovePoint(marketId, ped)
            end
        end
        ::continue::
    end
end)

RegisterCommand('rsblackmarketdiag', function()
    local dealers = 0
    for _ in pairs(spawnedPeds) do dealers = dealers + 1 end
    local ver = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '1.2.6'
    print(('[rs-blackmarket] v%s sync inFlight=%s failures=%d retryMs=%d lastSuccess=%s dealers=%d opening=%s uiOpen=%s'):format(
        ver, tostring(syncState.inFlight), syncState.failures, syncState.retryMs, tostring(syncState.lastSuccess),
        dealers, tostring(opening), tostring(uiOpen)))
end, false)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    local hadFocus = uiOpen
    uiGeneration = uiGeneration + 1
    currentSession, uiOpen, opening = nil, false, false
    if hadFocus then SetNuiFocus(false, false) end

    for marketId, ped in pairs(spawnedPeds) do
        RemovePoint(marketId, ped)
    end
end)
