local mathUtils = require '@core.modules.math'

---@param bounds AimTrainingMapZoneBase[]
function IsPositionInBounds(bounds, position)
    for _, bound in pairs(bounds) do
        if mathUtils.isPositionInAxisAlignedBox(position, bound.min, bound.max) then
            return true
        end
    end
    return false
end

---@param mapData AimTrainingMap
---@param targetPosition vector3
---@param startPosition vector3?
function IsPositionValidForGame(mapData, targetPosition, startPosition)
    if not IsPositionInBounds(mapData.zones, targetPosition) then
        return false
    end

    if IsPositionInBounds(mapData.safeZones, targetPosition) then
        return false
    end

    if not startPosition then
        return true
    end

    local distanceBetween = #(targetPosition - startPosition)
    local directionToEnd = norm(targetPosition - startPosition)

    for _, bound in pairs(mapData.safeZones) do
        if
            mathUtils.doesRayInterceptAxisAlignedBox(
                startPosition,
                directionToEnd,
                distanceBetween,
                bound.min,
                bound.max
            )
        then
            return false
        end
    end

    return true
end

---@param startPosition vector3
---@param endPosition vector3
---@param ignoreEntity integer
---@return boolean
function IsSpaceBetweenPositionsObstructed(startPosition, endPosition, ignoreEntity)
    local stHandle = StartExpensiveSynchronousShapeTestLosProbe(
        startPosition.x,
        startPosition.y,
        startPosition.z,
        endPosition.x,
        endPosition.y,
        endPosition.z,
        1 | 16,
        ignoreEntity,
        7
    )
    return select(2, GetShapeTestResult(stHandle))
end

---@param mapData AimTrainingMap
---@param modelHash string
function GetRandomValidSpawnPosition(mapData, modelHash)
    local attempts = 0
    while true do
        local randomBoundIndex = math.random(1, #mapData.zones)
        local bound = mapData.zones[randomBoundIndex]

        local modelMin, modelMax = GetModelDimensions(modelHash)

        local bbMin = bound.min - modelMin * 1.1
        local bbMax = bound.max - modelMax * 1.1

        local randomCoords = vector3(
            bbMin.x + math.random() * (bbMax.x - bbMin.x),
            bbMin.y + math.random() * (bbMax.y - bbMin.y),
            bbMin.z + math.random() * (bbMax.z - bbMin.z)
        )

        if
            IsPositionInBounds(mapData.zones, randomCoords)
            and not IsPositionInBounds(mapData.safeZones, randomCoords)
        then
            return randomCoords
        end

        attempts = attempts + 1
        assert(attempts < 10000)
    end
end

---@param game AimTrainingClientState
---@return boolean
function CheckHasFired(game)
    local currentWeapon = GetSelectedPedWeapon(cache.ped)

    local hasFound, currentAmmo = GetAmmoInClip(cache.ped, currentWeapon)
    if not hasFound then
        return false
    end

    if currentAmmo > game.lastAmmoAmount then
        game.lastAmmoAmount = currentAmmo
    end

    local ammoLost = game.lastAmmoAmount - currentAmmo
    if ammoLost > 0 then
        game.numShots += ammoLost
        game.updateUI = true

        game.lastAmmoAmount = GetMaxAmmoInClip(cache.ped, currentWeapon, false)
        SetAmmoInClip(cache.ped, currentWeapon, game.lastAmmoAmount)

        return true
    end

    return false
end
