local itemName = 'money'

local defaultPos = { x = -322.9576, y = -967.6486, z = 31.0806, h = 147.1372 }
local crateClosed = 'prop_box_wood05a'
local crateOpen = 'prop_box_wood05b'
local lootModel = 'bkr_prop_bkr_cashpile_01'

local drop = {
    exists = false,
    isOpened = false,
    lootAvailable = false,
    locked = false,
    coords = defaultPos,
    modelClosed = crateClosed,
    modelOpened = crateOpen,
    modelLoot = lootModel,
}

local function broadcastState(target)
    if target then
        TriggerClientEvent('mkkd:state', target, drop)
    else
        TriggerClientEvent('mkkd:state', -1, drop)
    end
end
local locations = {
    { x = -98.4065,  y = -428.4458, z = 35.2776, h = 272.1047 },
    { x = 76.4288,   y = -435.7068, z = 36.5521, h = 294.1535 },
    { x = 818.7726,  y = -485.9601, z = 29.3132, h = 193.6471 },
    { x = 1129.5681, y = -643.6198, z = 55.7473, h = 162.2234 },
    { x = 2791.6384, y = -708.0364, z = 3.7107,  h = 268.2095 },
    { x = 2530.3364, y = 2630.5093, z = 36.9448, h = 260.1936 },
    { x = 2241.9094, y = 3199.3418, z = 47.5314, h = 347.0604 },
    { x = 2442.5281, y = 3804.1836, z = 39.3574, h = 318.6414 },
    { x = 2115.9204, y = 4789.8530, z = 40.1808, h = 197.2553 },
    { x = -324.5612, y = -1023.1914, z = 29.3851, h = 328.4716 },
}

local function spawnNow()
    if drop.exists then return end
    drop.exists = true
    drop.isOpened = false
    drop.lootAvailable = false
    drop.locked = false
    drop.coords = locations[math.random(1, #locations)]
    broadcastState()
    TriggerClientEvent('mkkd:ui', -1, 'Dropas nusileido', 'Dropas nusileido su prizais. Eik ieškoti!')
end

local function scheduleNext()
    local ms = math.random(600000, 900000)
    SetTimeout(ms, function()
        if not drop.exists then
            spawnNow()
        else
            SetTimeout(30000, function()
                scheduleNext()
            end)
        end
    end)
end
 

CreateThread(function()
    math.randomseed(os.time() + GetGameTimer())
    math.random(); math.random(); math.random()
    while true do
        Wait(1000)
        if drop.exists then
            broadcastState()
        end
    end
end)

RegisterNetEvent('mkkd:spawn', function()
    if drop.exists then return end
    spawnNow()
end)

RegisterNetEvent('mkkd:open', function()
    if not drop.exists or drop.isOpened then return end
    drop.isOpened = true
    drop.lootAvailable = true
    drop.locked = false
    broadcastState()
end)

RegisterNetEvent('mkkd:clear', function()
    if not drop.exists then return end
    drop.exists = false
    drop.isOpened = false
    drop.lootAvailable = false
    broadcastState()
end)


RegisterNetEvent('mkkd:claim', function()
    local src = source
    if not src or src <= 0 then return end

    local amount = math.random(15000, 17000)

    local ok = false
    if GetResourceState('ox_inventory') == 'started' then
        local res = exports.ox_inventory:AddItem(src, itemName, amount)
        if type(res) == 'boolean' then
            ok = res
        elseif type(res) == 'number' then
            ok = res > 0
        elseif type(res) == 'table' and res then
            ok = (res.count or res.amount or 0) > 0
        end
    end

    if not ok then
        if ESX and ESX.GetPlayerFromId then
            local xPlayer = ESX.GetPlayerFromId(src)
            if xPlayer then
                xPlayer.addAccountMoney('money', amount)
                ok = true
            end
        end
    end

    if ok then
        if drop.exists then
            drop.lootAvailable = false
            drop.locked = false
            broadcastState()
        end
        TriggerClientEvent('mkkd:ann', src, amount)
        SetTimeout(30000, function()
            if drop.exists then
                drop.exists = false
                drop.isOpened = false
                drop.lootAvailable = false
                broadcastState()
                TriggerClientEvent('mkkd:despawn', -1)
            end
        end)
        scheduleNext()
    else
    end
end)

RegisterNetEvent('mkkd:lock', function()
    if drop.exists and not drop.locked then
        drop.locked = true
        broadcastState()
    end
end)

AddEventHandler('playerJoining', function(playerSrc)
    if drop.exists then
        broadcastState(playerSrc)
    end
end)

AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() then
        scheduleNext()
    end
end)
