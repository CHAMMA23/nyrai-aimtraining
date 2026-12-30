local config = require 'config.client' ---@type AimTrainingClientConfig
local sharedConfig = require 'config.shared' ---@type AimTrainingSharedConfig

local ui = exports.ui

local headings = {
    0.0,
    90.0,
    180.0,
    270.0,
}

local vehicleSpeed = config.vehicleSpawnDistance / (config.vehicleMovementDuration / 1000.0)

---@param game AimTrainingClientState
---@param vehicleData AimTrainingVehicle
---@param includeStats boolean
local function deleteVehicle(game, vehicleData, includeStats)
    DeleteEntity(vehicleData.ped)
    vehicleData.ped = 0

    DeleteEntity(vehicleData.handle)
    vehicleData.handle = 0

    if includeStats then
        game.numDamagePossible += 1
    end
end

---@param game AimTrainingClientState
---@param vehicleData AimTrainingVehicle
local function createVehicle(game, vehicleData)
    vehicleData.handle = CreateVehicle(
        config.vehicleModel,
        vehicleData.spawnCoords.x,
        vehicleData.spawnCoords.y,
        vehicleData.spawnCoords.z,
        vehicleData.heading,
        false,
        false
    )

    FreezeEntityPosition(vehicleData.handle, true)
    SetEntityInvincible(vehicleData.handle, true)
    SetEntityCollision(vehicleData.handle, false, false)

    -- Ensures that the wheels don't disappear at longer distances
    SetVehicleLodMultiplier(vehicleData.handle, 2.0)

    vehicleData.ped = ClonePed(cache.ped, false, false, false)
    SetPedIntoVehicle(vehicleData.ped, vehicleData.handle, -1)

    SetBlockingOfNonTemporaryEvents(vehicleData.ped, true)
    SetPedConfigFlag(vehicleData.ped, 46, true) -- DisableHornAudioWhenDead

    vehicleData.lastCoords = vehicleData.spawnCoords
    vehicleData.spawnTime = GetGameTimer()

    game.updateUI = true
end

---@param game AimTrainingClientState
---@param ignoreVehicleData AimTrainingVehicle
local function createOtherVehicles(game, ignoreVehicleData)
    local numAlive = 0
    for _, vehicleData in pairs(game.vehicles) do
        if vehicleData.handle ~= 0 then
            numAlive += 1
        elseif vehicleData ~= ignoreVehicleData then
            createVehicle(game, vehicleData)
            numAlive += 1
        end

        if numAlive >= 2 then
            break
        end
    end
end

---@param game AimTrainingClientState
---@param vehicleData AimTrainingVehicle
local function handleVehicle(game, vehicleData)
    if vehicleData.handle == 0 then
        return
    end

    if HasEntityBeenDamagedByAnyPed(vehicleData.ped) then
        game.numKills += 1
        game.numShotsHit += 1
        game.numDamageDealt += 1
        game.updateUI = true

        deleteVehicle(game, vehicleData, true)
        createOtherVehicles(game, vehicleData)

        PlaySoundFrontend(-1, 'Enter_1st', 'GTAO_FM_Events_Soundset', false)

        return
    end

    vehicleData.lastCoords = vehicleData.lastCoords + vehicleData.direction * GetFrameTime() * vehicleSpeed
    SetEntityCoordsNoOffset(
        vehicleData.handle,
        vehicleData.lastCoords.x,
        vehicleData.lastCoords.y,
        vehicleData.lastCoords.z,
        false,
        false,
        false
    )

    local durationActive = GetGameTimer() - vehicleData.spawnTime
    if durationActive > config.vehicleMovementDuration then
        deleteVehicle(game, vehicleData, true)
        createOtherVehicles(game, vehicleData)
    end
end

---@param game AimTrainingClientState
local function deleteAllVehicles(game)
    for _, vehicleData in pairs(game.vehicles) do
        deleteVehicle(game, vehicleData, false)
    end
end

---@param game AimTrainingClientState
local function handleEndAndUI(game)
    local sessionTimeElapsedMsec = GetGameTimer() - game.startTime
    local sessionTimeElapsed = sessionTimeElapsedMsec // 1000

    if not game.updateUI and sessionTimeElapsed == game.lastSessionTimeSeconds then
        return
    end

    local roundTimeRemaining = (sharedConfig.vehicleDurationMsec - sessionTimeElapsedMsec) // 1000

    if roundTimeRemaining <= 0 then
        TriggerServerEvent(
            'aimtraining:server:finishGame',
            sharedConfig.vehicleDurationMsec,
            game.numKills,
            game.numShots,
            game.numShotsHit,
            game.numShotsHitHead,
            game.numDamageDealt,
            game.numDamagePossible
        )
        deleteAllVehicles(game)
        game.isEnding = true
        return
    end

    local kps = sessionTimeElapsed > 0 and game.numKills / sessionTimeElapsed or 0
    local shotsPerMinute = sessionTimeElapsed > 0 and (game.numShots * 60.0) // sessionTimeElapsed or 0
    local averageTTK = game.numKills > 0 and sessionTimeElapsed / game.numKills or 0.0

    ui:setAimTrainingData({
        title = game.modeName,
        roundTimeRemaining = roundTimeRemaining,
        sessionTimeElapsed = sessionTimeElapsed,
        killCount = game.numKills,
        kps = kps,
        accuracyCount = game.numShotsHit,
        accuracyTotal = game.numShots,
        damageCount = game.numDamageDealt,
        damageTotal = game.numDamagePossible,
        shotsPerMinute = shotsPerMinute,
        averageTimeToKill = averageTTK,
        hasProgress = game.bestScore ~= nil,
        currentProgress = math.min(100.0, sessionTimeElapsedMsec / sharedConfig.vehicleDurationMsec * 100.0),
        bestProgress = 100.0,
    })

    game.lastSessionTimeSeconds = sessionTimeElapsed
    game.updateUI = false
end

---@param game AimTrainingClientState
local function handlePendingStart(game)
    for _, vehicleData in pairs(game.vehicles) do
        if vehicleData.ped ~= 0 and HasEntityBeenDamagedByAnyPed(vehicleData.ped) then
            TriggerServerEvent('aimtraining:startGame')
            game.startTime = GetGameTimer()

            deleteVehicle(game, vehicleData, false)
            createOtherVehicles(game, vehicleData)

            PlaySoundFrontend(-1, 'Enter_1st', 'GTAO_FM_Events_Soundset', false)

            break
        end
    end
end

---@param game AimTrainingClientState
function OnTickVehicleMode(game)
    if not game.startTime then
        handlePendingStart(game)
        return
    end

    for _, vehicleData in pairs(game.vehicles) do
        handleVehicle(game, vehicleData)
    end

    CheckHasFired(game)
    handleEndAndUI(game)
end

---@param game AimTrainingClientState
function CleanupVehicleMode(game)
    SetModelAsNoLongerNeeded(config.vehicleModel)
    deleteAllVehicles(game)
end

---@param game AimTrainingClientState
function SetupVehicleMode(game)
    lib.requestModel(config.vehicleModel)

    for index, heading in pairs(headings) do
        local forwardRads = math.rad(heading - 90.0)
        local forwardDirection = vector3(math.cos(forwardRads), math.sin(forwardRads), 0.0)

        local rightRads = math.rad(heading)
        local rightDirection = vector3(math.cos(rightRads), math.sin(rightRads), 0.0)

        local spawnOffset = forwardDirection * (config.vehicleSpawnDistance / 2.0) + rightDirection * 2.0

        ---@type AimTrainingVehicle
        local vehicleData = {
            handle = 0,
            ped = -0,
            direction = -forwardDirection,
            heading = heading,
            spawnCoords = game.map.spawnLocation.xyz + spawnOffset,
            spawnTime = 0,
            lastCoords = vector3(0.0, 0.0, 0.0),
        }

        table.insert(game.vehicles, vehicleData)

        if index > 1 then
            createVehicle(game, vehicleData)
        end
    end
end
