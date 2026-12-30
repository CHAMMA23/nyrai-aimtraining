local config = require 'config.client' ---@type AimTrainingClientConfig
local mathUtils = require '@core.modules.math'
local maps = require 'data.maps' ---@type AimTrainingMaps

local core = exports.core

---@param startPosition vector3
---@param mapData AimTrainingMap
---@param speed number
---@param duration integer
---@return AimTrainingRecordingTargetPoint[]
local function getSlidePoints(startPosition, mapData, speed, duration)
    local foundBound = nil
    local foundBoundLength = 0.0
    for _, bound in pairs(mapData.zones) do
        if mathUtils.isPositionInAxisAlignedBox(startPosition, bound.min, bound.max) then
            local boundLength = #(bound.min - bound.max)
            if boundLength > foundBoundLength then
                foundBound = bound
                foundBoundLength = boundLength
            end
        end
    end

    assert(foundBound)

    local distances = {
        {
            length = math.abs(foundBound.min.x - startPosition.x),
            direction = vector3(-1.0, 0.0, 0.0),
        },
        {
            length = math.abs(foundBound.max.x - startPosition.x),
            direction = vector3(1.0, 0.0, 0.0),
        },
        {
            length = math.abs(foundBound.min.y - startPosition.y),
            direction = vector3(0.0, -1.0, 0.0),
        },
        {
            length = math.abs(foundBound.max.y - startPosition.y),
            direction = vector3(0.0, 1.0, 0.0),
        },
    }

    local furthestDistanceTable = nil
    local furthestDistance = 0.0

    for _, distance in pairs(distances) do
        if distance.length > furthestDistance then
            furthestDistanceTable = distance
            furthestDistance = distance.length
        end
    end

    assert(furthestDistanceTable)

    local distance = furthestDistanceTable.length * 0.95
    local lastPosition = startPosition

    ---@type AimTrainingRecordingTargetPoint[]
    local points = {}

    while duration > 0 do
        local stepDuration = math.min(config.recordingResolution, duration)
        local stepDistance = math.min(distance, speed * stepDuration / 1000.0)
        stepDuration = math.ceil((stepDistance / speed) * 1000)

        local position = lastPosition + furthestDistanceTable.direction * stepDistance

        table.insert(points, {
            position = position,
            duration = stepDuration,
        })

        lastPosition = position
        distance -= stepDistance
        duration -= config.recordingResolution
    end

    return points
end

---@param startPosition vector3
---@param speed number
---@param maxDuration number
---@param movementType string
---@param mapData AimTrainingMap
---@return AimTrainingRecordingTargetPoint
local function getNextRecordingPoints(startPosition, speed, maxDuration, movementType, mapData)
    ---@type AimTrainingRecordingTargetPoint[]
    local points = nil

    if movementType == 'wander' then
        -- points = getWanderPoints()
    elseif movementType == 'slide' then
        points = getSlidePoints(startPosition, mapData, speed, maxDuration)
    end

    assert(points)

    return points
end

---@param mapData AimTrainingMap
---@param targetType string
---@param targetSpeed number
---@param duration integer
---@param movementType string
---@return AimTrainingRecordingTarget
local function recordSingleTarget(mapData, targetType, targetSpeed, duration, movementType)
    local typeData = config.targetTypes[targetType]

    lib.requestModel(typeData.modelHash)
    local spawnPosition = GetRandomValidSpawnPosition(mapData, typeData.modelHash)
    local object = CreateObject(
        typeData.modelHash,
        spawnPosition.x,
        spawnPosition.y,
        spawnPosition.z,
        false,
        false,
        false
    )
    SetModelAsNoLongerNeeded(typeData.modelHash)

    FreezeEntityPosition(object, true)

    ---@type AimTrainingRecordingTargetPoint[]
    local targetPoints = {
        { position = spawnPosition },
    }

    if targetSpeed > 0.0 then
        local time = 0
        local lastPosition = spawnPosition

        while time < duration do
            local points =
                getNextRecordingPoints(lastPosition, targetSpeed, duration - time, movementType, mapData)

            for _, point in pairs(points) do
                table.insert(targetPoints, point)

                lastPosition = point.position
                time += point.duration
            end
        end
    end

    return {
        type = targetType,
        movementType = movementType,
        points = targetPoints,
    }
end

---@param mapName string
---@param movementType string
---@param rangeName string
---@param targetTypes table<string, boolean>
---@param duration integer
---@param targetSpeed number
---@param numTargets integer
function StartRecording(mapName, movementType, rangeName, targetTypes, duration, targetSpeed, numTargets)
    local mapData = maps[mapName]
    core:TeleportToCoords(mapData.spawnLocation)

    ---@type string[]
    local targetTypeList = {}

    for targetType in pairs(targetTypes) do
        table.insert(targetTypeList, targetType)
    end

    assert(duration > 0)
    assert(#targetTypeList >= 1)
    assert(targetSpeed >= 0.0)
    assert(numTargets >= 1)

    for _ = 1, numTargets do
        local targetType = targetTypeList[math.random(1, #targetTypeList)]
        local targetRecording = recordSingleTarget(mapData, targetType, targetSpeed, duration, movementType)
    end
end
