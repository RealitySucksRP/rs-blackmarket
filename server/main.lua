local currentStock = {}
local marketSessions = {}
local marketItems = {}
local processing = {}
local rateLimits = {}
local tokenSeq = 0
local visibilityRequests, visibilityReturns = 0, 0

local SecurityConfig = Config.Security or {}
local SyncDistance = tonumber(SecurityConfig.SyncDistance) or 200.0
local OpenDistance = tonumber(SecurityConfig.OpenDistance) or 3.0
local SessionTimeoutMs = math.floor((tonumber(SecurityConfig.SessionTimeoutSeconds) or 60) * 1000)
local MaxCartLineItems = tonumber(SecurityConfig.MaxCartLineItems) or 25
local MaxQuantityPerItem = tonumber(SecurityConfig.MaxQuantityPerItem) or 50
local DefaultBucket = tonumber(SecurityConfig.DefaultBucket) or 0
local BlackMarkets = ServerConfig and ServerConfig.BlackMarket or {}
local RESOURCE_VERSION = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '1.2.6'

math.randomseed(os.time() + GetGameTimer())

local function debug(msg)
    if Config.Debug then
        print(msg)
    end
end

local function getNowMs()
    return GetGameTimer()
end

local function allowRate(src, bucket, cooldownMs)
    rateLimits[src] = rateLimits[src] or {}
    local now = getNowMs()
    local prev = rateLimits[src][bucket] or -100000
    if (now - prev) < cooldownMs then return false end
    rateLimits[src][bucket] = now
    return true
end

local function createToken(src, marketId)
    tokenSeq = (tokenSeq % 2000000000) + 1
    return ('%s:%s:%s:%s:%s:%s'):format(
        src, marketId, getNowMs(), tokenSeq,
        math.random(100000, 999999), math.random(100000, 999999)
    )
end

local function getStockKey(categoryKey, itemName)
    return ('%s:%s'):format(tostring(categoryKey), tostring(itemName))
end

local function isFiniteInt(n)
    return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

local function getOrderedCategoryKeys()
    local ordered = {}
    local used = {}

    if type(Config.CategoryOrder) == 'table' then
        for _, categoryKey in ipairs(Config.CategoryOrder) do
            if Config.Categories[categoryKey] and not used[categoryKey] then
                ordered[#ordered + 1] = categoryKey
                used[categoryKey] = true
            end
        end
    end

    local extras = {}
    for categoryKey in pairs(Config.Categories or {}) do
        if not used[categoryKey] then
            extras[#extras + 1] = categoryKey
        end
    end
    table.sort(extras)

    for _, categoryKey in ipairs(extras) do
        ordered[#ordered + 1] = categoryKey
    end

    return ordered
end

local function isJobBlacklisted(job)
    if not job then return false end
    local lowered = tostring(job):lower()
    for _, blacklisted in ipairs(Config.BlackListedJob or {}) do
        if lowered == tostring(blacklisted):lower() then
            return true
        end
    end
    return false
end

local function isPlayerAlive(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return false end
    local ok, hp = pcall(GetEntityHealth, ped)
    if not ok then return false end
    return (tonumber(hp) or 0) > 0
end

local function isInMarketBucket(src, market)
    local expectedBucket = tonumber(market and market.bucket) or DefaultBucket
    local ok, bucket = pcall(GetPlayerRoutingBucket, src)
    -- Never authorize cross-instance trades if the bucket native is unavailable.
    if not ok or type(bucket) ~= 'number' then return false end
    return bucket == expectedBucket
end

local function isPlayerNearMarket(src, marketId, maxDistance)
    local market = BlackMarkets[marketId]
    if not market then return false end
    if not isInMarketBucket(src, market) then return false end

    local playerCoords = Bridge.GetCoords(src)
    if not playerCoords then return false end

    return #(playerCoords - market.coords) <= (maxDistance or OpenDistance)
end

local function registerMarketItems()
    currentStock = {}
    marketItems = {}

    for _, categoryKey in ipairs(getOrderedCategoryKeys()) do
        local category = Config.Categories[categoryKey]
        if category and type(category.items) == 'table' then
            for _, item in ipairs(category.items) do
                local lineKey = getStockKey(categoryKey, item.name)
                local stock = math.max(0, math.floor(tonumber(item.stock) or 0))
                local price = math.max(0, math.floor(tonumber(item.price) or 0))

                currentStock[lineKey] = stock
                marketItems[lineKey] = {
                    lineKey = lineKey,
                    categoryKey = categoryKey,
                    categoryLabel = category.label or categoryKey,
                    name = item.name,
                    label = item.label or item.name,
                    price = price,
                    stock = stock
                }
            end
        end
    end
end

local function buildProductsPayload()
    local products = {}

    for _, categoryKey in ipairs(getOrderedCategoryKeys()) do
        local categoryData = Config.Categories[categoryKey]
        local categoryPayload = {
            key = categoryKey,
            label = categoryData.label or categoryKey,
            items = {}
        }

        for _, item in ipairs(categoryData.items or {}) do
            local lineKey = getStockKey(categoryKey, item.name)
            if currentStock[lineKey] == nil then
                currentStock[lineKey] = math.max(0, math.floor(tonumber(item.stock) or 0))
            end

            categoryPayload.items[#categoryPayload.items + 1] = {
                lineKey = lineKey,
                categoryKey = categoryKey,
                name = item.name,
                label = item.label or item.name,
                price = '$' .. tostring(math.max(0, math.floor(tonumber(item.price) or 0))),
                stock = math.max(0, currentStock[lineKey]),
                icon = Bridge.GetImagePath(item.name)
            }
        end

        products[#products + 1] = categoryPayload
    end

    local integration = Config.VehicleCrimeIntegration
    if integration and integration.enabled and GetResourceState(integration.resource or 'rs-vehiclecrime') == 'started' then
        local serviceItems = {}
        for _, service in ipairs(integration.services or {}) do
            serviceItems[#serviceItems + 1] = {
                kind = 'action',
                lineKey = ('service:%s'):format(service.id),
                categoryKey = integration.categoryKey or 'vehicle_crime',
                name = service.id,
                label = service.label,
                description = service.description,
                button = service.button or 'Open',
                action = service.id,
                stock = -1,
                price = '',
                icon = nil,
            }
        end
        if #serviceItems > 0 then
            table.insert(products, 1, {
                key = integration.categoryKey or 'vehicle_crime',
                label = integration.categoryLabel or 'Vehicle Crime',
                items = serviceItems,
            })
        end
    end

    return products
end

local function invalidateSession(src)
    marketSessions[src] = nil
end

local function validateMarketSession(source, marketId, token)
    marketId = tonumber(marketId)
    local session = marketSessions[source]
    if not session or session.marketId ~= marketId or type(token) ~= 'string' or session.token ~= token then
        return nil, 'Invalid market session.'
    end
    if getNowMs() > session.expiresAt then
        invalidateSession(source)
        return nil, 'Session expired. Reopen the market and try again.'
    end
    if not isPlayerAlive(source) then
        invalidateSession(source)
        return nil, 'You cannot make a deal while incapacitated.'
    end
    if not isPlayerNearMarket(source, marketId, OpenDistance + 1.0) then
        invalidateSession(source)
        return nil, 'You are too far away from the dealer.'
    end
    if isJobBlacklisted(Bridge.GetJob(source)) then
        invalidateSession(source)
        return nil, 'Access denied for blacklisted job.'
    end
    return session, nil
end

registerMarketItems()

lib.callback.register('rs-blackmarket:getVisibleMarkets', function(source)
    if not allowRate(source, 'visible', 750) then
        return {}
    end
    visibilityRequests = visibilityRequests + 1
    local playerCoords = Bridge.GetCoords(source)
    if not playerCoords then
        visibilityReturns = visibilityReturns + 1
        return {}
    end

    local visibleMarkets = {}
    for marketId, market in pairs(BlackMarkets) do
        if isInMarketBucket(source, market) and #(playerCoords - market.coords) <= SyncDistance then
            visibleMarkets[marketId] = {
                ped = market.ped,
                heading = market.heading,
                coords = {
                    x = market.coords.x,
                    y = market.coords.y,
                    z = market.coords.z
                }
            }
        end
    end

    visibilityReturns = visibilityReturns + 1
    return visibleMarkets
end)

lib.callback.register('rs-blackmarket:requestOpen', function(source, marketId)
    if not allowRate(source, 'open', 350) then
        return { status = 'error', message = 'Please wait a moment before reopening.' }
    end

    marketId = tonumber(marketId)
    local market = BlackMarkets[marketId]
    if not market then
        debug(('[rs-blackmarket] Invalid marketId from player %s'):format(source))
        return { status = 'error', message = 'Invalid market.' }
    end

    if not isPlayerAlive(source) then
        return { status = 'error', message = 'You cannot access the dealer right now.' }
    end

    local job = Bridge.GetJob(source)
    if isJobBlacklisted(job) then
        return { status = 'error', message = 'Access denied for blacklisted job.' }
    end

    if not isPlayerNearMarket(source, marketId, OpenDistance) then
        debug(('[rs-blackmarket] Player %s tried to open market %s from too far away'):format(source, marketId))
        return { status = 'error', message = 'You are not close enough to the dealer.' }
    end

    marketSessions[source] = {
        marketId = marketId,
        token = createToken(source, marketId),
        expiresAt = getNowMs() + SessionTimeoutMs
    }

    return {
        status = 'ok',
        marketId = marketId,
        token = marketSessions[source].token,
        products = buildProductsPayload(),
        balance = Bridge.GetMoney(source),
        paymentMode = tostring((Config.Payment and Config.Payment.mode) or 'cash'):lower(),
    }
end)

-- Lightweight authenticated keepalive while a player is browsing, including long intro scenes.
-- Each renewal verifies live position, routing bucket, health and job again.
lib.callback.register('rs-blackmarket:renewSession', function(source, marketId, token)
    if not allowRate(source, 'renew', 15000) then
        return { status = 'error', message = 'Please wait before renewing the session.' }
    end
    local session, err = validateMarketSession(source, marketId, token)
    if not session then return { status = 'error', message = err, fatal = true } end
    session.expiresAt = getNowMs() + SessionTimeoutMs
    return { status = 'ok' }
end)

lib.callback.register('rs-blackmarket:server:purchaseItems', function(source, cart, marketId, token)
    if processing[source] then
        debug(('[rs-blackmarket] Dropped overlapping purchase from player %s'):format(source))
        return { status = 'error', message = 'A purchase is already being processed.' }
    end
    processing[source] = true

    local function finish(result)
        processing[source] = nil
        return result
    end

    local session, sessionErr = validateMarketSession(source, marketId, token)
    if not session then
        return finish({ status = 'error', message = sessionErr, fatal = true })
    end

    if type(cart) ~= 'table' or next(cart) == nil then
        return finish({ status = 'error', message = 'Your cart is empty.' })
    end

    -- 1. Aggregate duplicate lineKeys FIRST to block duplicate-entry stock & max-qty exploits
    local rawEntryCount = 0
    local aggregated = {}
    local orderedKeys = {}

    for cartKey, itemData in pairs(cart) do
        rawEntryCount = rawEntryCount + 1
        if rawEntryCount > (MaxCartLineItems * 2) then
            invalidateSession(source)
            return finish({ status = 'error', message = 'Too many items in cart.', fatal = true })
        end

        local lineKey = tostring((type(itemData) == 'table' and itemData.lineKey) or cartKey)
        local itemConfig = marketItems[lineKey]
        if not itemConfig then
            debug(("[rs-blackmarket] Invalid item line in cart from player %s: '%s'"):format(source, tostring(lineKey)))
            invalidateSession(source)
            return finish({ status = 'error', message = 'Invalid item in cart.', fatal = true })
        end

        local quantity = tonumber(type(itemData) == 'table' and itemData.quantity or nil)
        if not isFiniteInt(quantity) or quantity < 1 then
            invalidateSession(source)
            return finish({ status = 'error', message = ('Invalid quantity for %s.'):format(itemConfig.label), fatal = true })
        end

        if not aggregated[lineKey] then
            if #orderedKeys >= MaxCartLineItems then
                invalidateSession(source)
                return finish({ status = 'error', message = 'Too many different items in cart.', fatal = true })
            end
            aggregated[lineKey] = 0
            orderedKeys[#orderedKeys + 1] = lineKey
        end
        aggregated[lineKey] = aggregated[lineKey] + quantity
    end
    -- Stable order makes partial-delivery recovery deterministic across Lua table iterations.
    table.sort(orderedKeys)

    -- 2. Validate aggregated totals against MaxQuantityPerItem and live stock
    local totalPrice = 0
    local validatedItems = {}
    local nameTotals = {}
    for _, lineKey in ipairs(orderedKeys) do
        local itemConfig = marketItems[lineKey]
        local quantity = aggregated[lineKey]

        if quantity > MaxQuantityPerItem then
            return finish({
                status = 'error',
                message = ('Too many %s requested at once (max %d).'):format(itemConfig.label, MaxQuantityPerItem)
            })
        end
        nameTotals[itemConfig.name] = (nameTotals[itemConfig.name] or 0) + quantity
        if nameTotals[itemConfig.name] > MaxQuantityPerItem then
            return finish({
                status = 'error',
                message = ('Too many %s requested at once (max %d).'):format(itemConfig.label, MaxQuantityPerItem)
            })
        end

        local stock = currentStock[lineKey] or 0
        if stock < quantity then
            -- Keep session alive and send refreshed stock so UI updates smoothly
            return finish({
                status = 'error',
                message = ('Not enough stock for %s (%d left).'):format(itemConfig.label, stock),
                products = buildProductsPayload(),
            })
        end

        local lineTotal = itemConfig.price * quantity
        if not isFiniteInt(lineTotal) or lineTotal < 0 then
            invalidateSession(source)
            return finish({ status = 'error', message = 'Invalid transaction total.', fatal = true })
        end

        totalPrice = totalPrice + lineTotal
        if not isFiniteInt(totalPrice) or totalPrice > 2147483647 then
            invalidateSession(source)
            return finish({ status = 'error', message = 'Invalid transaction total.', fatal = true })
        end
        validatedItems[#validatedItems + 1] = {
            lineKey = lineKey,
            name = itemConfig.name,
            label = itemConfig.label,
            quantity = quantity,
            unitPrice = itemConfig.price
        }
    end

    local player = Bridge.GetPlayer(source)
    if not player then
        invalidateSession(source)
        return finish({ status = 'error', message = 'Unable to load player data.', fatal = true })
    end

    local money = Bridge.GetMoney(source)
    if money < totalPrice then
        debug(('[rs-blackmarket] Player %s tried to purchase for $%s but only has $%s'):format(source, totalPrice, money))
        return finish({
            status = 'error',
            message = 'You do not have enough money for this purchase.',
            balance = money,
        })
    end

    local canCarry, carryMessage = Bridge.CanCarryItems(source, validatedItems)
    if not canCarry then
        debug(('[rs-blackmarket] Player %s failed inventory pre-check: %s'):format(source, carryMessage or 'unknown'))
        return finish({ status = 'error', message = carryMessage or 'You do not have enough inventory space.' })
    end

    -- 3. Atomically reserve stock BEFORE any yielding money/inventory call (prevents multi-player oversell race)
    local reserved = {}
    for _, entry in ipairs(validatedItems) do
        if (currentStock[entry.lineKey] or 0) < entry.quantity then
            for _, r in ipairs(reserved) do
                currentStock[r.lineKey] = (currentStock[r.lineKey] or 0) + r.quantity
            end
            return finish({
                status = 'error',
                message = ('%s just sold out.'):format(entry.label),
                products = buildProductsPayload(),
            })
        end
        currentStock[entry.lineKey] = currentStock[entry.lineKey] - entry.quantity
        reserved[#reserved + 1] = entry
    end

    local function restoreStock()
        for _, r in ipairs(reserved) do
            currentStock[r.lineKey] = (currentStock[r.lineKey] or 0) + r.quantity
        end
    end

    if not Bridge.RemoveMoney(source, totalPrice) then
        restoreStock()
        debug(('[rs-blackmarket] Failed to charge player %s for $%s'):format(source, totalPrice))
        return finish({ status = 'error', message = 'Unable to take payment.' })
    end
    debug(('[rs-blackmarket] Charged $%s from Player %s'):format(totalPrice, source))

    local addedItems = {}
    for _, entry in ipairs(validatedItems) do
        local added = Bridge.AddItem(source, entry.name, entry.quantity)
        if not added then
            -- If an earlier delivery cannot be removed, keep its paid value and stock
            -- reserved. Never give a full refund while delivered items may remain.
            local retainedValue, retained = 0, {}
            for _, rollback in ipairs(addedItems) do
                if not Bridge.RemoveItem(source, rollback.name, rollback.quantity) then
                    retainedValue = retainedValue + rollback.unitPrice * rollback.quantity
                    retained[rollback.lineKey] = true
                    print(('^1[rs-blackmarket] CRITICAL: failed to remove %sx %s from player %s during rollback^7'):format(rollback.quantity, rollback.name, source))
                end
            end
            -- Return stock for failed/not-delivered lines and successfully reversed lines.
            -- Retained deliveries remain sold even when the rest of the cart fails.
            for _, r in ipairs(reserved) do
                if not retained[r.lineKey] then
                    currentStock[r.lineKey] = (currentStock[r.lineKey] or 0) + r.quantity
                end
            end
            local refund = totalPrice - retainedValue
            local refunded = refund <= 0 or Bridge.AddMoney(source, refund)
            if not refunded then
                print(('^1[rs-blackmarket] CRITICAL: failed to refund $%s to player %s after failed delivery of %s^7'):format(refund, source, entry.name))
            end
            if retainedValue > 0 or not refunded then
                print(('^1[rs-blackmarket] CRITICAL: partial checkout needs staff review: player=%s, failed=%s, total=$%s, retainedValue=$%s, refund=$%s, refundOK=%s^7'):format(
                    source, entry.name, totalPrice, retainedValue, refund, tostring(refunded)))
                invalidateSession(source)
                return finish({ status = 'error', fatal = true,
                    message = 'Order could not be completed. Check inventory and balance and contact staff before retrying.' })
            end
            debug(("[rs-blackmarket] Rolled back failed purchase for Player %s. Failed item='%s'."):format(source, entry.name))
            return finish({ status = 'error', message = ('Could not add %s. Payment refunded.'):format(entry.label) })
        end

        addedItems[#addedItems + 1] = {
            lineKey = entry.lineKey,
            name = entry.name,
            quantity = entry.quantity,
            unitPrice = entry.unitPrice
        }
        debug(("[rs-blackmarket] Delivered %sx '%s' to Player %s"):format(entry.quantity, entry.name, source))
    end

    invalidateSession(source)
    return finish({ status = 'ok', total = totalPrice })
end)

lib.callback.register('rs-blackmarket:server:runService', function(source, action, marketId, token)
    local _, err = validateMarketSession(source, marketId, token)
    if err then return { status = 'error', message = err, fatal = true } end

    local integration = Config.VehicleCrimeIntegration
    local resource = integration and (integration.resource or 'rs-vehiclecrime') or 'rs-vehiclecrime'
    if not integration or not integration.enabled or GetResourceState(resource) ~= 'started' then
        invalidateSession(source)
        return { status = 'error', message = 'Vehicle crime network is offline.' }
    end

    local selected
    for _, service in ipairs(integration.services or {}) do
        if service.id == action then selected = service break end
    end
    if not selected then
        invalidateSession(source)
        return { status = 'error', message = 'Unknown service.' }
    end

    if selected.requiresAuthorization then
        local ok, granted = pcall(function()
            return exports[resource]:AuthorizeBlackMarketService(source, selected.id, integration.authorizationSeconds or 45)
        end)
        if not ok or granted ~= true then
            invalidateSession(source)
            return { status = 'error', message = 'The underground programmer is unavailable.' }
        end
    end

    invalidateSession(source)
    return { status = 'ok', clientEvent = selected.clientEvent }
end)

RegisterNetEvent('rs-blackmarket:server:closeSession', function()
    invalidateSession(source)
end)

AddEventHandler('onServerResourceStart', function(startedResourceName)
    if startedResourceName ~= GetCurrentResourceName() then return end
    Bridge.RefreshDetection()
    registerMarketItems()
end)

AddEventHandler('playerDropped', function()
    invalidateSession(source)
    processing[source] = nil
    rateLimits[source] = nil
end)

RegisterCommand('rsblackmarketdiag', function(source)
    if source ~= 0 then return end
    local markets = 0
    for _ in pairs(BlackMarkets) do markets = markets + 1 end
    print(('[rs-blackmarket] v%s callbacks registered | markets=%d visibilityRequests=%d handlerReturns=%d onesync=%s'):format(
        RESOURCE_VERSION, markets, visibilityRequests, visibilityReturns, GetConvar('onesync', 'off')))
end, true)

print(('[rs-blackmarket] v%s hardened callbacks registered (visibility, open, renew, purchase, service).'):format(RESOURCE_VERSION))
