local config = require 'config.client' ---@type AimTrainingClientConfig
local maps = require 'data.maps' ---@type AimTrainingMaps
local mathUtils = require '@core.modules.math'

local devmenu = exports.devmenu
local core = exports.core

local isDebuggingZones = false
local isDebuggingRayIntercepts = false

local mapNames = {}
local mapIndex = 1

local movementTypes = { 'Static', 'Wander', 'Slide' }
local movementIndex = 1

local rangeLookup = {}
local rangeIndex = 1

local targetTypes = {}
local targetTypesSelected = {}

local duration = 30000
local targetSpeed = 2.0
local numTargets = 25

for mapName, mapData in pairs(maps) do
    table.insert(mapNames, mapName)

    rangeLookup[mapName] = {}

    for _, zoneData in pairs(mapData.zones) do
        table.insert(rangeLookup[mapName], zoneData.range)
    end

    table.sort(rangeLookup[mapName])
end

table.sort(mapNames)

for targetType in pairs(config.targetTypes) do
    table.insert(targetTypes, targetType)
    targetTypesSelected[targetType] = false
end

table.sort(targetTypes)

local function debugZonesThread()
    while isDebuggingZones do
        for _, mapData in pairs(maps) do
            for _, zoneData in pairs(mapData.zones) do
                devmenu:drawBox(zoneData.min, zoneData.max)
            end

            if mapData.safeZones then
                for _, zoneData in pairs(mapData.safeZones) do
                    devmenu:drawBox(zoneData.min, zoneData.max)
                end
            end
        end
        Wait(0)
    end
end

---@param playerCoords vector3
---@return table|nil
local function getClosestMap(playerCoords)
    local closestMapData = nil
    local closestDistance = 100.0

    for _, mapData in pairs(maps) do
        local firstZoneBounds = mapData.zones[1]
        if firstZoneBounds then
            local distanceToBounds = #(playerCoords - firstZoneBounds.min)
            if distanceToBounds < closestDistance then
                closestMapData = mapData
                closestDistance = distanceToBounds
            end
        end
    end

    return closestMapData
end

local function debugRayInterceptsThread()
    while isDebuggingRayIntercepts do
        local playerCoords = GetEntityCoords(cache.ped)
        local closestMapData = getClosestMap(playerCoords)

        if closestMapData and closestMapData.safeZones then
            for angleDeg = 1, 360 do
                local angleRads = math.rad(angleDeg)
                local direction = vector3(math.sin(angleRads), math.cos(angleRads), 0.0)

                local interceptsAnyBounds = false
                for _, bound in pairs(closestMapData.safeZones) do
                    if
                        mathUtils.doesRayInterceptAxisAlignedBox(
                            playerCoords,
                            direction,
                            15.0,
                            bound.min,
                            bound.max
                        )
                    then
                        interceptsAnyBounds = true
                        break
                    end
                end

                if not interceptsAnyBounds then
                    local endPos = playerCoords + direction * 15.0
                    DrawLine(
                        playerCoords.x,
                        playerCoords.y,
                        playerCoords.z,
                        endPos.x,
                        endPos.y,
                        endPos.z,
                        255,
                        0,
                        0,
                        255
                    )
                end
            end
        end

        Wait(0)
    end
end

local function mainMenu()
    WarMenu.MenuButton('~b~Record', 'record')

    if WarMenu.CheckBox('Draw Zones', isDebuggingZones) then
        isDebuggingZones = not isDebuggingZones
        if isDebuggingZones then
            Citizen.CreateThread(debugZonesThread)
        end
    end

    if WarMenu.CheckBox('Draw Ray Intercepts', isDebuggingRayIntercepts) then
        isDebuggingRayIntercepts = not isDebuggingRayIntercepts
        if isDebuggingRayIntercepts then
            Citizen.CreateThread(debugRayInterceptsThread)
        end
    end

    for mapName, mapData in pairs(maps) do
        if WarMenu.Button(('[TP] %s'):format(mapName)) then
            core:TeleportToCoords(mapData.spawnLocation)
        end
    end
end

local function recordMenu()
    mapIndex = select(2, WarMenu.ComboBox('Map', mapNames, mapIndex))

    movementIndex = select(2, WarMenu.ComboBox('Movement', movementTypes, movementIndex))

    local selectedMapName = mapNames[mapIndex]
    local ranges = rangeLookup[selectedMapName]
    rangeIndex = math.min(rangeIndex, #ranges)

    rangeIndex = select(2, WarMenu.ComboBox('Range', ranges, rangeIndex))

    for _, targetType in pairs(targetTypes) do
        if WarMenu.CheckBox(targetType, targetTypesSelected[targetType]) then
            targetTypesSelected[targetType] = not targetTypesSelected[targetType]
        end
    end

    local durationInput =
        select(2, WarMenu.InputButton('Duration (msec)', 'Enter Duration (msec)', '', 8, tostring(duration)))
    if durationInput then
        duration = tonumber(durationInput) or duration
    end

    local targetSpeedInput = select(
        2,
        WarMenu.InputButton('Target Speed (m/s)', 'Enter Target Speed (m/s)', '', 8, tostring(targetSpeed))
    )
    if targetSpeedInput then
        targetSpeed = tonumber(targetSpeedInput) or targetSpeed
    end

    local numTargetsInput =
        select(2, WarMenu.InputButton('Num Targets', 'Enter Target Amount', '', 4, tostring(numTargets)))
    if numTargetsInput then
        numTargets = tonumber(numTargetsInput) or numTargets
    end

    if WarMenu.Button('~g~Start Recording') then
        StartRecording(
            selectedMapName,
            movementTypes[movementIndex],
            ranges[rangeIndex],
            targetTypesSelected,
            duration,
            targetSpeed,
            numTargets
        )
    end
end

local function menuDispatch()
    if WarMenu.Begin('aimtraining') then
        mainMenu()
        WarMenu.End()
    elseif WarMenu.Begin('record') then
        recordMenu()
        WarMenu.End()
    end
    return WarMenu.IsAnyMenuOpened()
end

local function registerMenu()
    devmenu:RegisterSubMenu('Aim Training', menuDispatch, function()
        WarMenu.OpenMenu('aimtraining')
    end)

    WarMenu.CreateMenu('aimtraining', 'Aim Training', 'Main Menu')
    WarMenu.CreateSubMenu('record', 'aimtraining', 'Record')
end

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName == 'devmenu' then
        registerMenu()
    end
end)

Citizen.CreateThread(function()
    if GetResourceState('devmenu') == 'started' then
        registerMenu()
    end
end)
