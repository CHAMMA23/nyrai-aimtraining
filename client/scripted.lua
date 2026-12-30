local config = require 'config.client' ---@type AimTrainingClientConfig

---@param game AimTrainingClientState
local function ensureTargetsCreated(game)
    local numActiveTargets = #game.targets

    local numTargetsLeft = 100
    if game.mode.scripted.totalTargets ~= -1 then
        numTargetsLeft = game.mode.scripted.totalTargets - game.numKills - numActiveTargets
    end

    local numTargetsNeeded = game.mode.scripted.maxActiveTargets - numActiveTargets
    local numTargetsToCreate = math.min(numTargetsLeft, numTargetsNeeded)

    for _ = 1, numTargetsToCreate do
        CreateNewTarget(game)
    end
end

---@param game AimTrainingClientState
local function checkEndGameState(game)
    if not game.startTime or game.isEnding then
        return
    end

    local timeElapsedMsec = GetGameTimer() - game.startTime
    local isOverTimeLimit = game.mode.scripted.durationMsec ~= -1
        and timeElapsedMsec > game.mode.scripted.durationMsec

    if isOverTimeLimit or #game.targets == 0 then
        TriggerServerEvent(
            'aimtraining:server:finishGame',
            timeElapsedMsec,
            game.numKills,
            game.numShots,
            game.numShotsHit,
            game.numShotsHitHead,
            game.numDamageDealt,
            game.numDamagePossible
        )
        game.isEnding = true
    end
end

function DisableMovementControls()
    for controlId = 30, 35 do
        DisableControlAction(controlId, controlId, true)
    end
end

---@param game AimTrainingClientState
function OnTickScriptedMode(game)
    DisableMovementControls()

    if not game.isEnding then
        for targetIndex = #game.targets, 1, -1 do
            local target = game.targets[targetIndex]
            if not HandleTarget(game, target) then
                table.remove(game.targets, targetIndex)
            end
        end

        ensureTargetsCreated(game)

        if CheckHasFired(game) and not game.hitThisFrame then
            PlaySoundFrontend(-1, 'Near_Miss_Counter', 'GTAO_FM_Events_Soundset', false)
        end

        CheckUpdateUI(game)
    end

    game.hitThisFrame = false
    checkEndGameState(game)
end

---@param game AimTrainingClientState
function SetupScriptedMode(game)
    for _, targetType in pairs(game.mode.scripted.targets) do
        local typeData = config.targetTypes[targetType]
        lib.requestModel(typeData.modelHash)
    end

    CreateTexturePool(game, game.mode.scripted.maxActiveTargets)

    ensureTargetsCreated(game)
end

---@param game AimTrainingClientState
function CleanupScriptedMode(game)
    for _, target in pairs(game.targets) do
        CleanupTarget(game, target)
    end

    for _, targetType in pairs(game.mode.scripted.targets) do
        local typeData = config.targetTypes[targetType]
        SetModelAsNoLongerNeeded(typeData.modelHash)
    end

    CleanupTextureRenders(game)
end
