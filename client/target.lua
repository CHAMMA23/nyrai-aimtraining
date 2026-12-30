local config = require 'config.client'
local mathUtils = require '@core.modules.math'

---@param game AimTrainingClientState
---@param target AimTrainingTargetState
function CleanupTarget(game, target)
    if target.texture then
        table.insert(game.availableTextures, target.texture)
        target.texture = nil
    end
    DeleteEntity(target.entity)
end

---@param game AimTrainingClientState
---@param target AimTrainingTargetStateWander
local function setTargetNewWanderTarget(game, target)
    local attempts = 0
    local currentCoords = GetEntityCoords(target.entity)

    while true do
        local randomHeading = math.rad(math.random(0, 360))
        local randomDirection = vector3(math.sin(randomHeading), math.cos(randomHeading), 0.0)

        local randomDuration = math.random(500, 4000)
        local randomTargetCoords = currentCoords
            + randomDirection * (randomDuration / 1000) * target.movementSpeed

        if
            IsPositionValidForGame(game.map, randomTargetCoords, currentCoords)
            and not IsSpaceBetweenPositionsObstructed(currentCoords, randomTargetCoords, target.entity)
        then
            local currentTime = GetGameTimer()

            if randomDuration > 1000 and math.random(1, 4) == 1 then
                target.jumpDuration = math.random(500, math.min(randomDuration, 1500) - 50)
                target.jumpEndTime = currentTime + target.jumpDuration
            else
                target.jumpDuration = 0
                target.jumpEndTime = 0
            end

            local moveDistance = #(currentCoords - randomTargetCoords)
            if randomDuration > 1000 and math.random(1, 3) == 1 then
                target.shouldStrafe = true
                target.numStrafeLobes = moveDistance // 3
            else
                target.shouldStrafe = false
                target.numStrafeLobes = 0
            end

            target.startPosition = currentCoords
            target.endPosition = randomTargetCoords
            target.distanceToMove = moveDistance

            target.moveDirection = norm(randomTargetCoords - currentCoords)
            target.moveEndTime = currentTime + randomDuration

            return
        end

        attempts = attempts + 1
        if attempts > 1000 then
            print(('Failed to create target after %s attempts'):format(attempts))
            CleanupTarget(game, target)
            break
        end
    end
end

---@param game AimTrainingClientState
---@param target AimTrainingTargetStateWander
local function handleTargetWanderMovement(game, target)
    local currentTime = GetGameTimer()
    if currentTime > target.moveEndTime then
        setTargetNewWanderTarget(game, target)
    end

    local timeLeft = (target.moveEndTime - currentTime) / 1000.0
    local targetDistance = timeLeft * target.movementSpeed

    local zOffset = 0
    if target.jumpEndTime ~= 0 and currentTime < target.jumpEndTime then
        local jumpTimeMsecLeft = target.jumpEndTime - currentTime
        if jumpTimeMsecLeft < target.jumpDuration then
            local jumpTimeLeft = (jumpTimeMsecLeft / target.jumpDuration)
            zOffset = math.sin(math.pi * jumpTimeLeft) * 0.5
        end
    end

    local targetPosition = target.endPosition + -target.moveDirection * targetDistance

    if target.shouldStrafe then
        local moveDirectionRight = vector3(target.moveDirection.y, -target.moveDirection.x, 0.0)
        targetPosition = targetPosition
            + moveDirectionRight
                * math.sin(target.numStrafeLobes * math.pi * (targetDistance / target.distanceToMove))
                * 0.25
    end

    SetEntityCoordsNoOffset(
        target.entity,
        targetPosition.x,
        targetPosition.y,
        target.endPosition.z + zOffset,
        false,
        false,
        true
    )
end

---@param game AimTrainingClientState
---@param target AimTrainingTargetStateSlide
local function setTargetNewSlideTarget(game, target)
    local currentCoords = GetEntityCoords(target.entity)

    local foundBound = nil
    local foundBoundLength = 0.0
    for _, bound in pairs(game.map.zones) do
        if mathUtils.isPositionInAxisAlignedBox(currentCoords, bound.min, bound.max) then
            local boundLength = #(bound.min - bound.max)
            if boundLength > foundBoundLength then
                foundBound = bound
                foundBoundLength = boundLength
            end
        end
    end

    assert(foundBound)

    -- TODO: I really don't like this table allocation
    local distances = {
        {
            length = math.abs(foundBound.min.x - currentCoords.x),
            direction = vector3(-1.0, 0.0, 0.0),
        },
        {
            length = math.abs(foundBound.max.x - currentCoords.x),
            direction = vector3(1.0, 0.0, 0.0),
        },
        {
            length = math.abs(foundBound.min.y - currentCoords.y),
            direction = vector3(0.0, -1.0, 0.0),
        },
        {
            length = math.abs(foundBound.max.y - currentCoords.y),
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

    local lengthInside = furthestDistanceTable.length * 0.95
    target.switchTime = GetGameTimer() + (lengthInside / target.movementSpeed) * 1000
    target.targetCoords = currentCoords + furthestDistanceTable.direction * lengthInside
    target.direction = -furthestDistanceTable.direction
end

---@param game AimTrainingClientState
---@param target AimTrainingTargetStateSlide
local function handleTargetSlideMovement(game, target)
    local currentTime = GetGameTimer()

    local timeUntilSwitch = (target.switchTime - currentTime) / 1000.0
    if timeUntilSwitch <= 0.0 then
        setTargetNewSlideTarget(game, target)
    end

    local expectedDistance = timeUntilSwitch * target.movementSpeed

    local expectedCoords = target.targetCoords + target.direction * expectedDistance
    SetEntityCoordsNoOffset(
        target.entity,
        expectedCoords.x,
        expectedCoords.y,
        expectedCoords.z,
        false,
        false,
        true
    )
end

---@param target AimTrainingTargetState
---@param updateHealth boolean
local function drawTargetHealthTexture(target, updateHealth)
    local coords = GetEntityCoords(target.entity)

    local visible, x, y =
        GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z + target.typeData.healthOffset)
    if not visible then
        return
    end

    DrawSprite(
        config.duiTextureDictName,
        target.texture.textureName,
        x + 0.026,
        y,
        0.1,
        0.02,
        0.0,
        255,
        255,
        255,
        255
    )

    if updateHealth then
        UpdateTargetHealth(target)
    end
end

---@param game AimTrainingClientState
---@param target AimTrainingTargetState
function HandleTarget(game, target)
    local didHealthChange = false

    if HasEntityBeenDamagedByEntity(target.entity, cache.ped, false) then
        ClearEntityLastDamageEntity(target.entity)

        if not game.startTime then
            TriggerServerEvent('aimtraining:startGame')
        end

        local targetHealth = GetEntityHealth(target.entity)
        if targetHealth < target.lastHealth then
            local damageDealt = target.lastHealth - targetHealth
            game.numDamageDealt += damageDealt

            if game.mode.scripted.targetHealth == -1 then
                SetEntityHealth(target.entity, config.invincibleHealth)
            else
                target.lastHealth = targetHealth
            end

            didHealthChange = true
        end

        game.numShotsHit += 1
        game.updateUI = true
        game.hitThisFrame = true

        PlaySoundFrontend(-1, 'Enter_1st', 'GTAO_FM_Events_Soundset', false)

        if targetHealth <= 0 then
            game.numKills += 1
            CleanupTarget(game, target)
            return false
        end
    end

    if target.texture then
        drawTargetHealthTexture(target, didHealthChange)
    end

    if not game.startTime then
        return true
    end

    if target.movementType == 'Wander' then
        ---@cast target AimTrainingTargetStateWander
        handleTargetWanderMovement(game, target)
    elseif target.movementType == 'Slide' then
        ---@cast target AimTrainingTargetStateSlide
        handleTargetSlideMovement(game, target)
    end

    return true
end

---@param movementType string
local function getMovementDefaultState(movementType)
    if movementType == 'Wander' then
        return {
            startPosition = vector3(0.0, 0.0, 0.0),
            endPosition = vector3(0.0, 0.0, 0.0),
            moveEndTime = 0,
            shouldStrafe = false,
            movementSpeed = 4.0,
            jumpEndTime = 0,
            jumpDuration = 0,
        }
    elseif movementType == 'Slide' then
        return {
            targetCoords = vector3(0.0, 0.0, 0.0),
            switchTime = 0,
            movementSpeed = 4.0,
            direction = vector3(0.0, 0.0, 0.0),
        }
    end
    return {}
end

---@param game AimTrainingClientState
function CreateNewTarget(game)
    local targetType = game.mode.scripted.targets[math.random(1, #game.mode.scripted.targets)]
    local typeData = config.targetTypes[targetType]

    local spawnPosition = GetRandomValidSpawnPosition(game.map, typeData.modelHash)
    local object = CreateObject(
        typeData.modelHash,
        spawnPosition.x,
        spawnPosition.y,
        spawnPosition.z,
        false,
        false,
        false
    )

    FreezeEntityPosition(object, true)
    SetEntityDecalsDisabled(object, true)

    local targetHealth = game.mode.scripted.targetHealth == -1 and config.invincibleHealth
        or game.mode.scripted.targetHealth
    SetEntityMaxHealth(object, targetHealth)
    SetEntityHealth(object, targetHealth)

    local texture = nil
    if game.mode.scripted.targetHealth ~= -1 then
        texture = table.remove(game.availableTextures)
        game.numDamagePossible += game.mode.scripted.targetHealth
    end

    ---@type AimTrainingTargetState
    local target = lib.table.merge({
        typeData = typeData,
        entity = object,
        movementType = game.mode.scripted.movementType,
        lastHealth = targetHealth,
        texture = texture,
    }, getMovementDefaultState(game.mode.scripted.movementType))

    if texture then
        UpdateTargetHealth(target)
    end

    table.insert(game.targets, target)
end
