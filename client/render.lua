local config = require 'config.client'
local sharedConfig = require 'config.shared' ---@type AimTrainingSharedConfig

local ui = exports.ui

---@type integer?
local duiTextureDictionary = nil

---@param game AimTrainingClientState
function CheckUpdateUI(game)
    if not game.startTime then
        return
    end

    local sessionTimeElapsedMsec = GetGameTimer() - game.startTime
    local sessionTimeElapsed = sessionTimeElapsedMsec // 1000

    if not game.updateUI and sessionTimeElapsed == game.lastSessionTimeSeconds then
        return
    end

    local kps = sessionTimeElapsed > 0 and game.numKills / sessionTimeElapsed or 0
    local averageTTK = game.numKills > 0 and sessionTimeElapsed / game.numKills or 0.0

    local roundTimeRemaining = math.max(0, game.mode.scripted.durationMsec - sessionTimeElapsed * 1000)
        // 1000
    local shotsPerMinute = sessionTimeElapsed > 0 and (game.numShots * 60.0) // sessionTimeElapsed or 0

    local currentScore = CalculateScore(
        game.mode.scoreCalculation,
        game.numDamageDealt,
        game.numDamagePossible,
        game.numShots,
        game.numShotsHit,
        game.numKills
    )

    local gameProgressRatio = 0.0
    if game.mode.scripted.durationMsec == -1 then
        local maxScore = game.mode.scripted.totalTargets * game.mode.scripted.targetHealth
        gameProgressRatio = game.numDamageDealt / maxScore
    else
        gameProgressRatio = math.min(sessionTimeElapsedMsec / game.mode.scripted.durationMsec, 1.0)
    end

    local lastScore = game.bestScore and (game.bestScore * gameProgressRatio) or 0.0

    ui:setAimTrainingData({
        title = game.modeName,
        roundTimeRemaining = game.mode.scripted.durationMsec ~= -1 and roundTimeRemaining
            or sessionTimeElapsed,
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
        currentProgress = math.min(100.0, currentScore * 100.0),
        bestProgress = math.min(100.0, lastScore * 100.0),
    })

    game.lastSessionTimeSeconds = sessionTimeElapsed
    game.updateUI = false
end

---@param game AimTrainingClientState
---@param numToMake integer
function CreateTexturePool(game, numToMake)
    for _ = 1, numToMake do
        local duiObject = CreateDui(config.duiPath, 225, 30)
        while not IsDuiAvailable(duiObject) do
            Wait(0)
        end

        if game.isEnding then
            DestroyDui(duiObject)
            return
        end

        local duiHandle = GetDuiHandle(duiObject)

        if not duiTextureDictionary then
            duiTextureDictionary = CreateRuntimeTxd(config.duiTextureDictName)
        end

        local textureName = string.format(config.duiTextureNameFmt, game.numTexturesCreated)

        CreateRuntimeTextureFromDuiHandle(duiTextureDictionary, textureName, duiHandle)

        game.numTexturesCreated += 1

        table.insert(game.availableTextures, {
            duiObject = duiObject,
            duiHandle = duiHandle,
            textureName = textureName,
        })
    end
end

---@param game AimTrainingClientState
function CleanupTextureRenders(game)
    for _, texture in pairs(game.availableTextures) do
        pcall(function()
            DestroyDui(texture.duiObject)
        end)
    end
end

---@param target AimTrainingTargetState
function UpdateTargetHealth(target)
    local healthRatio = GetEntityHealth(target.entity) / GetEntityMaxHealth(target.entity)
    SendDuiMessage(
        target.texture.duiObject,
        json.encode({
            type = 'setHealth',
            percent = healthRatio * 100.0,
        })
    )
end

---@param game AimTrainingClientState
function SetupGameUI(game)
    ui:setAimTrainingVisible(true)

    local roundTime = 0
    if game.mode.type == 'scripted' then
        roundTime = game.mode.scripted.durationMsec ~= -1 and game.mode.scripted.durationMsec // 1000 or 0
    elseif game.mode.type == 'hanger' then
        roundTime = sharedConfig.hangerDurationMsec // 1000
    elseif game.mode.type == 'vehicle' then
        roundTime = sharedConfig.vehicleDurationMsec // 1000
    end

    ui:setAimTrainingData({
        title = game.modeName,
        roundTimeRemaining = roundTime,
        sessionTimeElapsed = 0,
        killCount = 0,
        kps = 0.0,
        accuracyCount = 0.0,
        accuracyTotal = 0.0,
        damageCount = 0.0,
        damageTotal = 0.0,
        shotsPerMinute = 0.0,
        averageTimeToKill = 0.0,
        hasProgress = false,
        currentProgress = 0.0,
        bestProgress = 0.0,
    })
end

function CloseGameUI()
    ui:setAimTrainingVisible(false)
    ui:setAimTrainingLeaderboardVisible(false)
    ui:enableMenu()
    ui:setWatermarkMicVisible(true)
    ui:setVitalsVisible(true)
end
