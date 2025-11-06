local crateModel = "prop_box_wood05a"
local crateModelOpen = "prop_box_wood05b"
local lootPileModel = "bkr_prop_bkr_cashpile_01"
local defaultCoords = { x = -322.9576, y = -967.6486, z = 31.0806, h = 147.1372 }

local markerType = 32
local markerColor = { r = 0x26, g = 0x59, b = 0xFD, a = 160 }
local markerSize = { x = 0.65, y = 0.65, z = 0.65 }
local markerZ = 0.6
local markerOffset = 1.0

local blipIcon = 306
local blipColor = 32

local spawnedObj = 0
local spawnedBlip = nil
local spawnedLootObj = 0
local isOpened = false
local notifiedProximity = false
local textUIShown = false
local serverExists = false
local serverLootAvailable = false
local serverLocked = false
local stateKey = nil

local function showText(text)
    if type(lib) == 'table' and lib.showTextUI then
        lib.showTextUI(text)
        return true
    end
    return false
end

local function hideText()
    if type(lib) == 'table' and lib.hideTextUI then
        lib.hideTextUI()
        return true
    end
    return false
end

local function playAnim(dict, anim, durationMs)
    local ped = PlayerPedId()
    RequestAnimDict(dict)
    local start = GetGameTimer()
    while not HasAnimDictLoaded(dict) do
        Wait(0)
        if GetGameTimer() - start > 8000 then break end
    end
    FreezeEntityPosition(ped, true)
    TaskPlayAnim(ped, dict, anim, 4.0, -4.0, durationMs, 49, 0.0, false, false, false)
    local untilTime = GetGameTimer() + durationMs
    while GetGameTimer() < untilTime do
        DisableAllControlActions(0)
        Wait(0)
    end
    ClearPedTasks(ped)
    FreezeEntityPosition(ped, false)
end

local function loadModel(model)
    if not IsModelValid(model) then
        return false, ("Model invalid: %s"):format(tostring(model))
    end
    if not HasModelLoaded(model) then
        RequestModel(model)
        local started = GetGameTimer()
        while not HasModelLoaded(model) do
            Wait(0)
            if GetGameTimer() - started > 10000 then
                return false, "Timed out loading model"
            end
        end
    end
    return true
end
local function loopMarker(obj)
    local thisObj = obj
    CreateThread(function()
        while thisObj ~= 0 and DoesEntityExist(thisObj) do
            if isOpened or serverLocked then
                if textUIShown then hideText(); textUIShown = false end
                if isOpened then break end
            end
            local pos = GetEntityCoords(thisObj)
            local fwd = GetEntityForwardVector(thisObj)
            local mpos = vector3(
                pos.x + fwd.x * markerOffset,
                pos.y + fwd.y * markerOffset,
                pos.z + markerZ
            )
            DrawMarker(markerType, mpos.x, mpos.y, mpos.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                markerSize.x, markerSize.y, markerSize.z,
                markerColor.r, markerColor.g, markerColor.b, markerColor.a,
                false, false, 2, false, nil, nil, false)
            Wait(0)
        end
    end)
end

local function showHint()
    if type(lib) == 'table' and lib.notify then
        lib.notify({ title = 'Siunta', description = 'Kazkas gero netoli taves, eik ir surask!', type = 'inform', position = 'top' })
    end
end

local function swapOpen()
    if spawnedObj == 0 or not DoesEntityExist(spawnedObj) then return end
    local pos = GetEntityCoords(spawnedObj)
    local heading = GetEntityHeading(spawnedObj)
    DeleteObject(spawnedObj)
    spawnedObj = 0
    local modelHash = joaat(crateModelOpen)
    local ok = loadModel(modelHash)
    if not ok then return end
    local obj = CreateObjectNoOffset(modelHash, pos.x, pos.y, pos.z, true, true, false)
    if obj ~= 0 then
        spawnedObj = obj
        SetEntityHeading(spawnedObj, heading)
        PlaceObjectOnGroundProperly(spawnedObj)
        FreezeEntityPosition(spawnedObj, true)
        SetEntityAsMissionEntity(spawnedObj, true, false)
        if spawnedBlip ~= nil and DoesBlipExist(spawnedBlip) then RemoveBlip(spawnedBlip) end
        spawnedBlip = AddBlipForEntity(spawnedObj)
        if spawnedBlip ~= nil then
            SetBlipSprite(spawnedBlip, blipIcon)
            SetBlipColour(spawnedBlip, blipColor)
        end
    end
    SetModelAsNoLongerNeeded(modelHash)
end

local function openCrate()
    if isOpened then return end
    local ped = PlayerPedId()
    local dict = 'anim_heist@hs3f@ig14_open_car_trunk@female@'
    local anim = 'open_trunk_rushed'
    
    playAnim(dict, anim, 2600)
    
    TriggerServerEvent('mkkd:open')
    hideText(); textUIShown = false
end

function loopOpen(obj)
    local thisObj = obj
    CreateThread(function()
        while thisObj ~= 0 and DoesEntityExist(thisObj) do
            local ped = PlayerPedId()
            local pedPos = GetEntityCoords(ped)

            local pos = GetEntityCoords(thisObj)
            local fwd = GetEntityForwardVector(thisObj)
            local markerPos = vector3(pos.x + fwd.x * markerOffset, pos.y + fwd.y * markerOffset, pos.z + markerZ)

            if not notifiedProximity and #(pedPos - pos) <= 10.0 then
                notifiedProximity = true
                showHint()
            end

            if not isOpened then
                local distToMarker = #(pedPos - markerPos)
                if distToMarker <= 1.2 and not serverLocked then
                    if not textUIShown then
                        if showText('[E] Atidaryti deze') then
                            textUIShown = true
                        end
                    end
                    if IsControlJustPressed(0, 38) then
                        TriggerServerEvent('mkkd:lock')
                        openCrate()
                    end
                elseif textUIShown then
                    hideText()
                    textUIShown = false
                end
            else
                if textUIShown then
                    hideText()
                    textUIShown = false
                end
            end

            Wait(0)
        end

        if textUIShown then
            hideText()
            textUIShown = false
        end
    end)
end

function spawnLoot()
    if spawnedObj == 0 or not DoesEntityExist(spawnedObj) then return end
    if spawnedLootObj ~= 0 and DoesEntityExist(spawnedLootObj) then return end

    local lootHash = joaat(lootPileModel)
    local ok = loadModel(lootHash)
    if not ok then return end

    local pos = GetEntityCoords(spawnedObj)
    local fwd = GetEntityForwardVector(spawnedObj)
    local up = vector3(0.0, 0.0, 1.0)
    local offset = vector3(fwd.x * 0.0, fwd.y * 0.0, 0.05)
    local lootPos = vector3(pos.x + offset.x, pos.y + offset.y, pos.z + offset.z)

    local obj = CreateObjectNoOffset(lootHash, lootPos.x, lootPos.y, lootPos.z, true, true, false)
    if obj ~= 0 then
        spawnedLootObj = obj
        SetEntityRotation(spawnedLootObj, 0.0, 0.0, GetEntityHeading(spawnedObj), 2, true)
        FreezeEntityPosition(spawnedLootObj, true)
        SetEntityAsMissionEntity(spawnedLootObj, true, false)
    end
    SetModelAsNoLongerNeeded(lootHash)
end

function loopLoot()
    CreateThread(function()
        local showing = false
        local taken = false
        while spawnedObj ~= 0 and DoesEntityExist(spawnedObj) and isOpened and not taken do
            local ped = PlayerPedId()
            local pedPos = GetEntityCoords(ped)

            if spawnedLootObj ~= 0 and DoesEntityExist(spawnedLootObj) then
                local cashPos = GetEntityCoords(spawnedLootObj)
                local dist = #(pedPos - cashPos)
                if dist <= 1.5 and not serverLocked and serverLootAvailable then
                    if not showing then
                        if showText('[E] Paimti pinigus') then showing = true end
                    end
                    if IsControlJustPressed(0, 38) then
                        TriggerServerEvent('mkkd:lock')
                        playAnim('anim@scripted@player@mission@tun_table_grab@gold@heeled@', 'grab', 2000)

                        if spawnedLootObj ~= 0 and DoesEntityExist(spawnedLootObj) then
                            DeleteObject(spawnedLootObj)
                            spawnedLootObj = 0
                        end

                        TriggerServerEvent('mkkd:claim')
                        taken = true
                        if showing then hideText(); showing = false end
                    end
                elseif showing then
                    hideText(); showing = false
                end
            end

            Wait(0)
        end

        if showing then hideText() end
    end)
end




local function wipe()
    if spawnedObj ~= 0 and DoesEntityExist(spawnedObj) then
        DeleteObject(spawnedObj)
        spawnedObj = 0
    end
    if spawnedLootObj ~= 0 and DoesEntityExist(spawnedLootObj) then
        DeleteObject(spawnedLootObj)
        spawnedLootObj = 0
    end
    if spawnedBlip ~= nil and DoesBlipExist(spawnedBlip) then
        RemoveBlip(spawnedBlip)
    end
    spawnedBlip = nil
end




 

AddEventHandler('onClientResourceStop', function(resName)
    if resName == GetCurrentResourceName() then
        wipe()
    end
end)

RegisterNetEvent('mkkd:ann', function(amount)
    local title = 'Dropas paimta!'
    local message = ('Tu pirmasis paimei. Ir Gavai %s. Dropas dings po 30 sekundziu.'):format(amount)
    SendNUIMessage({ action = 'showAnnouncement', title = title, message = message, duration = 6000 })
end)

RegisterNetEvent('mkkd:ui', function(title, message, duration)
    SendNUIMessage({ action = 'showAnnouncement', title = title or 'Pranešimas', message = message or '', duration = duration or 6000 })
end)

RegisterNetEvent('mkkd:state', function(state)
    serverExists = state.exists or false
    isOpened = state.isOpened or false
    serverLootAvailable = state.lootAvailable or false
    serverLocked = state.locked or false
    local newKey = (serverExists and '1' or '0') .. ':' .. string.format('%.2f:%.2f:%.2f:%d', state.coords.x or 0.0, state.coords.y or 0.0, state.coords.z or 0.0, math.floor(state.coords.h or 0)) .. ':' .. (isOpened and '1' or '0') .. ':' .. (serverLootAvailable and '1' or '0')
    if stateKey == newKey then return end
    stateKey = newKey
    if not serverExists then
        wipe()
        return
    end
    local desiredModel = isOpened and crateModelOpen or crateModel
    if spawnedObj == 0 or not DoesEntityExist(spawnedObj) then
        local modelHash = joaat(desiredModel)
        local ok = loadModel(modelHash)
        if not ok then return end
        local x,y,z,h = state.coords.x, state.coords.y, state.coords.z, state.coords.h
        local ground, gz = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
        if ground then z = gz end
        local obj = CreateObjectNoOffset(modelHash, x, y, z, true, true, false)
        if obj ~= 0 then
            spawnedObj = obj
            SetEntityHeading(spawnedObj, h)
            PlaceObjectOnGroundProperly(spawnedObj)
            FreezeEntityPosition(spawnedObj, true)
            SetEntityAsMissionEntity(spawnedObj, true, false)
            if spawnedBlip ~= nil and DoesBlipExist(spawnedBlip) then RemoveBlip(spawnedBlip) end
            spawnedBlip = AddBlipForEntity(spawnedObj)
            if spawnedBlip ~= nil then SetBlipSprite(spawnedBlip, blipIcon); SetBlipColour(spawnedBlip, blipColor) end
            if not isOpened then loopMarker(spawnedObj); loopOpen(spawnedObj) end
        end
        SetModelAsNoLongerNeeded(modelHash)
    else
        local currentModel = GetEntityModel(spawnedObj)
        if currentModel ~= joaat(desiredModel) then
            if isOpened then
                swapOpen()
            else
                local pos = GetEntityCoords(spawnedObj)
                local h = GetEntityHeading(spawnedObj)
                DeleteObject(spawnedObj); spawnedObj = 0
                local mh = joaat(crateModel)
                local ok = loadModel(mh)
                if ok then
                    local obj = CreateObjectNoOffset(mh, pos.x, pos.y, pos.z, true, true, false)
                    if obj ~= 0 then
                        spawnedObj = obj
                        SetEntityHeading(spawnedObj, h)
                        PlaceObjectOnGroundProperly(spawnedObj)
                        FreezeEntityPosition(spawnedObj, true)
                        SetEntityAsMissionEntity(spawnedObj, true, false)
                        if spawnedBlip ~= nil and DoesBlipExist(spawnedBlip) then RemoveBlip(spawnedBlip) end
                        spawnedBlip = AddBlipForEntity(spawnedObj)
                        if spawnedBlip ~= nil then SetBlipSprite(spawnedBlip, blipIcon); SetBlipColour(spawnedBlip, blipColor) end
                        loopMarker(spawnedObj); loopOpen(spawnedObj)
                    end
                    SetModelAsNoLongerNeeded(mh)
                end
            end
        end
    end
    if isOpened and serverLootAvailable then
        if spawnedLootObj == 0 or not DoesEntityExist(spawnedLootObj) then
            spawnLoot()
            loopLoot()
        end
    else
        if spawnedLootObj ~= 0 and DoesEntityExist(spawnedLootObj) then
            DeleteObject(spawnedLootObj)
            spawnedLootObj = 0
        end
    end
end)

RegisterNetEvent('mkkd:despawn', function()
    wipe()
end)





