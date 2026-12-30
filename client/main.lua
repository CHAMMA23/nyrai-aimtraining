local sharedConfig = require 'config.shared' ---@type AimTrainingSharedConfig
local maps = require 'data.maps' ---@type AimTrainingMaps

local core = exports.core
local ui = exports.ui

---@type AimTrainingClientState?
local currentGame = nil

---@param game AimTrainingClientState
local function mainGameTick(game)
    if game.mode.type == 'scripted' then
        OnTickScriptedMode(game)
    elseif game.mode.type == 'hanger' then
        OnTickHangerMode(game)
    elseif game.mode.type == 'vehicle' then
        OnTickVehicleMode(game)
    end
end

---@param game AimTrainingClientState
local function resetGame(game)
    game.isEnding = true
    if game.mode.type == 'scripted' then
        CleanupScriptedMode(game)
    elseif game.mode.type == 'hanger' then
        CleanupHangerMode(game)
    elseif game.mode.type == 'vehicle' then
        CleanupVehicleMode(game)
    end
end

---@async
---@param game AimTrainingClientState
---@param coords vector3
---@return boolean ready
local function fadeAndTeleport(game, coords)
    DoScreenFadeOut(250)

    while not IsScreenFadedOut() do
        if game ~= currentGame then
            DoScreenFadeIn(0)
            return false
        end

        DisableMovementControls()
        Wait(0)
    end

    if game ~= currentGame then
        return false
    end
    FreezeEntityPosition(cache.ped, false)
    core:TeleportToCoords(coords)
    return game == currentGame
end

---@async
---@param game AimTrainingClientState
---@return boolean ready
local function loadAndFadeIn(game)
    Wait(500)
    if game ~= currentGame then
        return false
    end

    local startTime = GetGameTimer()
    while GetGameTimer() - startTime < 5000 do
        if game ~= currentGame then
            return false
        end

        if GetNumberOfStreamingRequests() == 0 then
            break
        end

        DisableMovementControls()
        Wait(0)
    end

    SetupGameUI(game)

    DoScreenFadeIn(250)
    while not IsScreenFadedIn() do
        if game ~= currentGame then
            return false
        end

        DisableMovementControls()
        Wait(0)
    end

    return true
end

---@param modeName string
---@param isReset boolean
RegisterNetEvent('aimtraining:enterMode', function(modeName, isReset)
    local modeData = sharedConfig.modes[modeName]
    local mapData = maps[modeData.mapName]

    if isReset and currentGame then
        resetGame(currentGame)
    end

    ---@type AimTrainingClientState
    local game = {
        modeName = modeName,
        map = mapData,
        mode = modeData,
        targets = {},
        lastAmmoAmount = 0,
        numKills = 0,
        numShots = 0,
        numShotsHit = 0,
        numShotsHitHead = 0,
        numDamageDealt = 0,
        numDamagePossible = 0,
        updateUI = false,
        hitThisFrame = false,
        lastSessionTimeSeconds = 0,
        isEnding = false,
        availableTextures = {},
        numTexturesCreated = 0,
        pedHandle = 0,
        lastDamageTime = 0,
        lastSimulatedDamageTime = 0,
        vehicles = {},
    }
    currentGame = game

    ui:disableMenu()
    ui:setWatermarkMicVisible(false)
    ui:setVitalsVisible(false)

    if not isReset then
        if not fadeAndTeleport(game, mapData.spawnLocation) then
            return
        end
    else
        SetupGameUI(game)
    end
    if currentGame ~= game then
        return
    end

    if game.mode.type == 'scripted' then
        SetupScriptedMode(game)
    elseif game.mode.type == 'hanger' then
        SetupHangerMode(game)
    elseif game.mode.type == 'vehicle' then
        SetupVehicleMode(game)
    end

    if currentGame ~= game then
        return
    end
    TriggerServerEvent('aimtraining:server:clientLoaded')

    if not isReset and not loadAndFadeIn(game) then
        return
    end

    while currentGame == game and not game.isEnding do
        mainGameTick(game)
        Wait(0)
    end
end)

---@param bestScore number?
RegisterNetEvent('aimtraining:startGame', function(bestScore)
    if currentGame then
        currentGame.startTime = GetGameTimer()
        currentGame.bestScore = bestScore
    end
end)

---@param leaderboard AimTrainingLeaderboard
RegisterNetEvent('aimtraining:finishGame', function(leaderboard)
    if not currentGame then
        return
    end

    currentGame.isEnding = true

    ui:setAimTrainingVisible(false)
    ui:setAimTrainingLeaderboardVisible(true)
    ui:setAimTrainingLeaderboardData(leaderboard)
end)

---@param game AimTrainingClientState
---@param wasBucketReset boolean
---@param skipFade boolean
local function stopGame(game, wasBucketReset, skipFade)
    -- Invalidate the session before yielding: an in-flight enter/fade must not
    -- install its scene or disable controls again after a leave request.
    if currentGame == game then
        currentGame = nil
    end
    resetGame(game)
    CloseGameUI()

    if game.mode.type == 'hanger' then
        StopHangerMode()
    end

    if wasBucketReset and not skipFade then
        DoScreenFadeOut(250)
        Wait(250)
    end

    if wasBucketReset and currentGame == nil then
        FreezeEntityPosition(cache.ped, false)
        SetPlayerControl(cache.playerId, true, 0)
        SetEntityCollision(cache.ped, true, true)
        SetEntityVisible(cache.ped, true, false)
        ClearFocus()
        TriggerEvent('core:client:teleportToSpawn')

        if not skipFade then
            Wait(500)
            if currentGame == nil then
                DoScreenFadeIn(250)
            end
        end
    end
end

---@param resourceName string
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    if currentGame then
        stopGame(currentGame, true, true)
    end
end)

---@param wasBucketReset boolean
RegisterNetEvent('aimtraining:stopGame', function(wasBucketReset)
    if currentGame then
        stopGame(currentGame, wasBucketReset, false)
    end
end)

lib.addKeybind({
    name = 'resetaimtraining',
    description = 'Reset Aim Training Game',
    defaultKey = 'R',
    onPressed = function()
        if currentGame then
            TriggerServerEvent('aimtraining:server:resetGame')
        end
    end,
})
