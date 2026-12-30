local sharedConfig = require 'config.shared' ---@type AimTrainingSharedConfig

local ui = exports.ui

local iplName = 'sm_smugdlc_interior_placement_interior_0_smugdlc_int_01_milo_'
local interiorId = 260353

local entitySets = {
    'set_floor_2',
    'set_floor_decal_9',
    'set_lighting_hangar_c',
    'set_lighting_hangar_c',
    'set_tint_shell',
}

local moveOffsets = {
    vector3(4.0, 0.0, 0.0),
    vector3(-4.0, 0.0, 0.0),
    vector3(2.0, 4.0, 0.0),
    vector3(-2.0, 4.0, 0.0),
}

local isMapLoaded = false

AddRelationshipGroup('AIMTRAINING_ENEMY')
SetRelationshipBetweenGroups(5, `AIMTRAINING_ENEMY`, `PLAYER`)
SetRelationshipBetweenGroups(5, `PLAYER`, `AIMTRAINING_ENEMY`)

---@param game AimTrainingClientState
function SetupHangerMode(game)
    SetEntityInvincible(cache.ped, true)

    if not isMapLoaded then
        RequestIpl(iplName)

        for _, entitySet in pairs(entitySets) do
            ActivateInteriorEntitySet(interiorId, entitySet)
        end

        RefreshInterior(interiorId)
        isMapLoaded = true
    end

    game.pedHandle = ClonePed(cache.ped, false, false, false)
    SetEntityCoordsNoOffset(game.pedHandle, -1267.2778, -3004.3008, -48.4901, false, true, true)
    SetEntityHeading(game.pedHandle, 178.9327)

    SetEntityMaxHealth(game.pedHandle, 1000)
    SetEntityHealth(game.pedHandle, 1000)
    SetEntityInvincible(game.pedHandle, false)

    SetPedSuffersCriticalHits(game.pedHandle, false)
    SetPedCombatAbility(game.pedHandle, 2)
    SetPedCombatAttributes(game.pedHandle, 5, true)
    SetPedCombatAttributes(game.pedHandle, 13, true)
    SetPedCombatAttributes(game.pedHandle, 27, true)
    SetPedCombatAttributes(game.pedHandle, 31, true)
    SetPedCombatAttributes(game.pedHandle, 38, true)
    SetPedCombatAttributes(game.pedHandle, 4, true)
    SetPedCombatAttributes(game.pedHandle, 21, true)
    SetPedCombatMovement(game.pedHandle, 1)

    SetPedCanRagdoll(game.pedHandle, false)
    SetPedCanRagdollFromPlayerImpact(game.pedHandle, false)

    GiveWeaponToPed(game.pedHandle, `WEAPON_APPISTOL`, 250, false, true)

    SetPedRelationshipGroupHash(game.pedHandle, `AIMTRAINING_ENEMY`)
    SetPedFiringPattern(game.pedHandle, `FIRING_PATTERN_FULL_AUTO`)

    SetPedInfiniteAmmo(game.pedHandle, true, `WEAPON_APPISTOL`)
    SetPedInfiniteAmmoClip(game.pedHandle, true)

    SetBlockingOfNonTemporaryEvents(game.pedHandle, true)
end

---@param game AimTrainingClientState
function CleanupHangerMode(game)
    if game.pedHandle ~= 0 then
        DeleteEntity(game.pedHandle)
        game.pedHandle = 0
    end
end

function StopHangerMode()
    SetEntityInvincible(cache.ped, false)
    SetPedInfiniteAmmo(cache.ped, false, `WEAPON_APPISTOL`)
    SetPedInfiniteAmmoClip(cache.ped, false)

    if isMapLoaded then
        for _, entitySet in pairs(entitySets) do
            DeactivateInteriorEntitySet(interiorId, entitySet)
        end

        RemoveIpl(iplName)

        RefreshInterior(interiorId)
        isMapLoaded = false
    end
end

---@param game AimTrainingClientState
local function tryGetOnGroundPosition(game)
    local currentCoords = GetEntityCoords(game.pedHandle)

    -- Intentionally mutate the table so that the direction it goes to next is random
    lib.table.shuffle(moveOffsets)

    -- Pick a location that causes the target to move and they can walk to directly (i.e. no walls or out of bounds)
    for _, offset in pairs(moveOffsets) do
        local targetCoords = GetOffsetFromEntityInWorldCoords(cache.ped, offset.x, offset.y, offset.z)
        if #(currentCoords - targetCoords) > 2.0 then
            local stHandle = StartExpensiveSynchronousShapeTestLosProbe(
                currentCoords.x,
                currentCoords.y,
                currentCoords.z,
                targetCoords.x,
                targetCoords.y,
                targetCoords.z,
                -1,
                game.pedHandle,
                7
            )
            local didHit = select(2, GetShapeTestResult(stHandle))
            if didHit == false or didHit == 0 then
                return targetCoords
            end
        end
    end

    return GetOffsetFromEntityInWorldCoords(cache.ped, 4.0, 0.0, 0.0)
end

---@param ped any
---@return boolean
---@return AimTrainingDamageType?
local function hasTargetPedBeenDamaged(ped)
    if not HasEntityBeenDamagedByAnyPed(ped) then
        return false, nil
    end

    local hasDamagedBone, boneTag = GetPedLastDamageBone(ped)

    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedLastDamageBone(ped)
    ClearEntityLastDamageEntity(ped)

    local hitPart = 'body'
    if hasDamagedBone and boneTag == 0x796E then
        hitPart = 'head'
    end

    return true, hitPart
end

---@param game AimTrainingClientState
local function handleWaitingStart(game)
    local isDamaged, hitPart = hasTargetPedBeenDamaged(game.pedHandle)
    if not isDamaged or not hitPart then
        return
    end

    if hitPart == 'body' and game.mode.hanger.headshotsOnly then
        return
    end

    TriggerServerEvent('aimtraining:startGame')
    game.startTime = GetGameTimer()
end

---@param game AimTrainingClientState
local function handlePedInteractions(game)
    if GetScriptTaskStatus(game.pedHandle, `SCRIPT_TASK_GO_TO_COORD_WHILE_AIMING_AT_ENTITY`) == 7 then
        local offset = tryGetOnGroundPosition(game)
        TaskGoToCoordWhileAimingAtEntity(
            game.pedHandle,
            offset.x,
            offset.y,
            offset.z,
            cache.ped,
            1.5,
            true,
            0.5,
            0.5,
            true,
            64,
            true,
            `FIRING_PATTERN_FULL_AUTO`,
            20000
        )
    end

    local isDamaged, hitPart = hasTargetPedBeenDamaged(game.pedHandle)
    if not isDamaged or not hitPart then
        return
    end

    local accepted = false

    if hitPart == 'head' then
        accepted = true
        if not game.lastDamageType then
            game.lastDamageType = 'head'
        end
    elseif hitPart == 'body' and not game.mode.hanger.headshotsOnly then
        accepted = true
        game.lastDamageType = 'body'
    end

    if accepted then
        game.lastDamageTime = GetGameTimer()
        game.numShotsHit += 1
    end
end

---@param game AimTrainingClientState
local function handleSimulatedDamage(game)
    local currentTime = GetGameTimer()

    local lastSimulatedMsec = currentTime - game.lastSimulatedDamageTime
    local simulationRateMsec = 1000 / game.mode.hanger.damageResolution

    if lastSimulatedMsec < simulationRateMsec then
        return
    end

    game.numDamagePossible += 20

    if game.lastDamageTime >= simulationRateMsec then
        game.numDamageDealt += game.lastDamageType == 'head' and 20 or 5
    end

    game.lastDamageTime = 0
    game.lastDamageType = nil
    game.lastSimulatedDamageTime = currentTime
    game.updateUI = true
end

---@param game AimTrainingClientState
local function handleEndAndUI(game)
    local sessionTimeElapsedMsec = GetGameTimer() - game.startTime
    local sessionTimeElapsed = sessionTimeElapsedMsec // 1000

    if not game.updateUI and sessionTimeElapsed == game.lastSessionTimeSeconds then
        return
    end

    local roundTimeRemaining = (sharedConfig.hangerDurationMsec - sessionTimeElapsedMsec) // 1000
    local shotsPerMinute = sessionTimeElapsed > 0 and (game.numShots * 60.0) // sessionTimeElapsed or 0

    if roundTimeRemaining <= 0 then
        TriggerServerEvent(
            'aimtraining:server:finishGame',
            sharedConfig.hangerDurationMsec,
            game.numKills,
            game.numShots,
            game.numShotsHit,
            game.numShotsHitHead,
            game.numDamageDealt,
            game.numDamagePossible
        )
        SetBlockingOfNonTemporaryEvents(game.pedHandle, true)
        ClearPedTasksImmediately(game.pedHandle)
        game.isEnding = true
        return
    end

    ui:setAimTrainingData({
        title = game.modeName,
        roundTimeRemaining = roundTimeRemaining,
        sessionTimeElapsed = sessionTimeElapsed,
        killCount = game.numKills,
        kps = 0,
        accuracyCount = game.numShotsHit,
        accuracyTotal = game.numShots,
        damageCount = game.numDamageDealt,
        damageTotal = game.numDamagePossible,
        shotsPerMinute = shotsPerMinute,
        averageTimeToKill = 0.0,
        hasProgress = game.bestScore ~= nil,
        currentProgress = math.min(100.0, sessionTimeElapsedMsec / sharedConfig.hangerDurationMsec * 100.0),
        bestProgress = 100.0,
    })

    game.lastSessionTimeSeconds = sessionTimeElapsed
    game.updateUI = false
end

---@param game AimTrainingClientState
function OnTickHangerMode(game)
    if game.isEnding then
        SetBlockingOfNonTemporaryEvents(game.pedHandle, true)
        return
    end

    if not game.startTime then
        handleWaitingStart(game)
        return
    end

    CheckHasFired(game)
    handlePedInteractions(game)
    handleSimulatedDamage(game)
    handleEndAndUI(game)
end
