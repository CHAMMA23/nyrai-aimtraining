-- NYRA-I Aimtraining Server
local sharedConfig = require 'config.shared'
local Guard = require '@core.modules.guard'

local Sessions = {}

local fallbackMap = {
    ['WEAPON_NVMCARBINERIFLE'] = 'WEAPON_CARBINERIFLE',
    ['WEAPON_NVMCOMBATPISTOL'] = 'WEAPON_COMBATPISTOL',
    ['WEAPON_NVMAPPISTOL'] = 'WEAPON_APPISTOL',
}

local statLabels = {
    damage = 'DAMAGE',
    hits = 'HITS',
    kills = 'KILLS',
}

local function resolveModeKey(modeName)
    if type(modeName) ~= 'string' then return nil end
    if sharedConfig.modes[modeName] then return modeName end
    for k, v in pairs(sharedConfig.modes) do
        if v.label == modeName or k:lower() == modeName:lower() or (v.label or ''):lower() == modeName:lower() then
            return k
        end
    end
    return nil
end

local function modeDuration(mode)
    if mode.type == 'hanger' then
        return sharedConfig.hangerDurationMsec
    elseif mode.type == 'vehicle' then
        return sharedConfig.vehicleDurationMsec
    elseif mode.scripted and mode.scripted.durationMsec and mode.scripted.durationMsec > 0 then
        return mode.scripted.durationMsec
    end
    return 600000
end

local function giveWeapon(source, weaponName)
    local fallback = fallbackMap[weaponName]
    -- Base weapons come out in the player's equipped locker skin.
    if GetResourceState('shop') == 'started' then
        local ok, skinned = pcall(function() return exports.shop:ResolveWeaponSkin(source, weaponName) end)
        if ok and type(skinned) == 'string' then weaponName = skinned end
    end
    local activityWeapons = { [weaponName] = 9999 }
    exports.core:GiveWeapon(source, weaponName, 9999)
    if fallback then
        activityWeapons[fallback] = 9999
        exports.core:GiveWeapon(source, fallback, 9999)
    end
    TriggerClientEvent('core:client:activityWeapons', source, activityWeapons)
    TriggerClientEvent('uis:equipGrantedWeapon', source, weaponName)
    if fallback then
        TriggerClientEvent('uis:equipGrantedWeapon', source, fallback)
    end
end

local function giveWeaponRepeated(source, session)
    for _, delay in ipairs({ 0, 350, 900 }) do
        SetTimeout(delay, function()
            if Sessions[source] == session and GetPlayerPing(source) > 0 then
                giveWeapon(source, session.weapon)
            end
        end)
    end
end

local function personalBest(identifier, mode)
    return tonumber(MySQL.scalar.await('SELECT MAX(score) FROM aimtraining_scores WHERE identifier = ? AND mode = ?', { identifier, mode })) or 0
end

local function startSession(source, modeKey, weapon, isTest)
    local current = Guard.activity(source)
    if current and current ~= 'aimtraining' then
        return false, 'Leave your current activity first.'
    end

    local bucket = 3000 + source
    exports.core:SetPlayerRoutingBucket(source, bucket)

    local session = {
        mode = modeKey,
        weapon = weapon,
        bucket = bucket,
        isTest = isTest == true,
    }
    Sessions[source] = session

    Player(source).state:set('activityOwner', 'aimtraining', true)
    Player(source).state:set('inSafezone', false, true)
    Player(source).state:set('pvpAllowed', true, true)

    TriggerClientEvent('aimtraining:enterMode', source, modeKey, false)
    giveWeaponRepeated(source, session)
    exports.core:Log('SUCCESS', ('Player entered aim training mode: %s with weapon: %s (Bucket: %s)'):format(modeKey, weapon, bucket), source)
    return true
end

local function stopSession(source, notifyClient)
    Sessions[source] = nil
    exports.core:SetPlayerRoutingBucket(source, 0)
    Player(source).state:set('adminFrozen', false, true)
    Player(source).state:set('activityOwner', nil, true)
    Player(source).state:set('inSafezone', true, true)
    Player(source).state:set('pvpAllowed', false, true)
    Player(source).state:set('isDead', false, true)
    exports.core:RemoveAllWeapons(source)
    if notifyClient then
        TriggerClientEvent('aimtraining:stopGame', source, true)
    end
end

RegisterNetEvent('aimtraining:stopGame', function()
    local src = source
    if not Sessions[src] then return end
    stopSession(src, true)
    exports.core:Log('INFO', 'Player stopped aim training', src)
end)

RegisterNetEvent('aimtraining:startGame', function()
    local src = source
    local session = Sessions[src]
    if not session then return end
    session.startedAt = GetGameTimer()
    session.finished = false
    local player = exports.core:GetPlayer(src)
    local best = (player and not session.isTest) and personalBest(player.identifier, session.mode) or 0
    TriggerClientEvent('aimtraining:startGame', src, best)
end)

RegisterNetEvent('aimtraining:server:clientLoaded', function()
    local src = source
    local session = Sessions[src]
    if session then
        giveWeaponRepeated(src, session)
    end
end)

RegisterNetEvent('aimtraining:server:resetGame', function()
    local src = source
    local session = Sessions[src]
    if not session or not Guard.rateLimit(src, 'aimReset', 3, 3000) then return end
    session.startedAt = nil
    session.finished = false
    exports.core:SetPlayerRoutingBucket(src, session.bucket)
    TriggerClientEvent('aimtraining:enterMode', src, session.mode, false)
    giveWeaponRepeated(src, session)
end)

local function count(value, maximum)
    return Guard.toInt(value, 0, maximum or 1000000)
end

---@return table leaderboard data in the shape the results screen expects
local function buildResults(session, player, stats, finalScore, previousBest)
    local mode = sharedConfig.modes[session.mode]
    local calc = mode.scoreCalculation or {}

    local scoreCalculation = {}
    for key, label in pairs(statLabels) do
        local base = key == 'damage' and stats.damage or key == 'hits' and stats.hits or stats.kills
        local multiplier = calc[key] or 0
        scoreCalculation[key] = { label = label, base = base, multiplier = multiplier, total = math.floor(base * multiplier * 100) / 100 }
    end

    local function pct(a, b) return b > 0 and math.floor(a / b * 10000) / 100 or 0 end

    local rows = MySQL.query.await([[
        SELECT username, MAX(score) AS score, MAX(accuracy) AS accuracy
        FROM aimtraining_scores WHERE mode = ? GROUP BY identifier, username ORDER BY score DESC LIMIT 10
    ]], { session.mode }) or {}
    local scores = {}
    for i, row in ipairs(rows) do
        scores[i] = { rank = i, playerName = row.username, score = tonumber(row.score) or 0, accuracy = tonumber(row.accuracy) or 0 }
    end

    local entries = tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM aimtraining_scores WHERE mode = ?', { session.mode })) or 0
    local below = tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM aimtraining_scores WHERE mode = ? AND score < ?', { session.mode, finalScore })) or 0
    local medianRow = entries > 0 and MySQL.scalar.await('SELECT score FROM aimtraining_scores WHERE mode = ? ORDER BY score LIMIT 1 OFFSET ?', { session.mode, math.floor((entries - 1) / 2) }) or 0

    local history = player and MySQL.query.await([[
        SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS date, MAX(score) AS value
        FROM aimtraining_scores WHERE identifier = ? AND mode = ?
        GROUP BY DATE_FORMAT(created_at, '%Y-%m-%d') ORDER BY date DESC LIMIT 14
    ]], { player.identifier, session.mode }) or {}
    local dataChart = {}
    for i = #history, 1, -1 do
        dataChart[#dataChart + 1] = { date = history[i].date, value = tonumber(history[i].value) or 0 }
    end

    return {
        challengeLabel = (mode.label or session.mode):upper(),
        scoreCalculation = scoreCalculation,
        selectedStatistic = calc.multiplier == 'damage_eff' and 'damage_eff' or 'accuracy',
        statistics = {
            accuracy = { label = 'ACC', value1 = stats.hits, value2 = stats.shots, percentage = pct(stats.hits, stats.shots) },
            damage_eff = { label = 'DMG EFF', value1 = stats.damage, value2 = stats.damagePossible, percentage = pct(stats.damage, stats.damagePossible) },
            headshots = { label = 'HEADSHOTS', value1 = stats.headshots, value2 = stats.hits, percentage = pct(stats.headshots, stats.hits) },
        },
        previousScore = previousBest,
        finalScore = finalScore,
        dataChart = dataChart,
        leaderboardData = {
            statistics = {
                entries = { label = 'Entries', value = entries },
                median = { label = 'Median', value = tonumber(medianRow) or 0 },
                percentile = { label = 'Percentile', value = entries > 0 and math.floor(below / entries * 1000) / 10 or 0 },
            },
            scores = scores,
        },
    }
end

RegisterNetEvent('aimtraining:server:finishGame', function(durationMsec, numKills, numShots, numShotsHit, numShotsHitHead, numDamageDealt, numDamagePossible)
    local src = source
    local session = Sessions[src]
    if not session or session.finished or not session.startedAt then return end
    session.finished = true

    local mode = sharedConfig.modes[session.mode]
    local maxDuration = modeDuration(mode)
    local elapsed = GetGameTimer() - session.startedAt

    local stats = {
        duration = count(durationMsec, maxDuration + 5000),
        kills = count(numKills, 100000),
        shots = count(numShots, 100000),
        hits = count(numShotsHit, 100000),
        headshots = count(numShotsHitHead, 100000),
        damage = count(numDamageDealt, 100000000),
        damagePossible = count(numDamagePossible, 100000000),
    }

    local valid = true
    for _, value in pairs(stats) do
        if value == nil then valid = false end
    end
    if valid then
        -- Results must be physically possible for the time actually spent in the session.
        valid = stats.hits <= stats.shots
            and stats.headshots <= stats.hits
            and (stats.damagePossible == 0 or stats.damage <= stats.damagePossible)
            and elapsed + 3000 >= stats.duration
            and stats.shots <= math.ceil(elapsed / 1000 + 1) * 20
    end
    if not valid then
        exports.core:Log('WARN', ('Rejected implausible aim training result (%s)'):format(session.mode), src)
        TriggerClientEvent('uis:notify', src, { type = 'error', text = 'Training result could not be verified.' })
        stopSession(src, true)
        return
    end

    local score = math.floor(CalculateScore(mode.scoreCalculation, stats.damage, stats.damagePossible, stats.shots, stats.hits, stats.kills) * 100 + 0.5)
    local accuracy = stats.shots > 0 and math.floor(stats.hits / stats.shots * 10000) / 100 or 0

    local player = exports.core:GetPlayer(src)
    local previousBest = (player and not session.isTest) and personalBest(player.identifier, session.mode) or 0

    if player and not session.isTest then
        MySQL.insert.await([[
            INSERT INTO aimtraining_scores (identifier, username, mode, score, kills, accuracy, headshots, duration)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ]], { player.identifier, player.username, session.mode, score, stats.kills, math.floor(accuracy), stats.headshots, stats.duration })
    end

    TriggerClientEvent('aimtraining:finishGame', src, buildResults(session, player, stats, score, previousBest))
    exports.core:Log('INFO', ('Player finished aim training (%s) with score %s'):format(session.mode, score), src)
end)

lib.callback.register('aimtraining:server:getScores', function(source, mode)
    local modeKey = resolveModeKey(mode)
    if not modeKey then return {} end
    local rows = MySQL.query.await([[
        SELECT username, MAX(score) AS score, MAX(accuracy) AS accuracy
        FROM aimtraining_scores WHERE mode = ? GROUP BY identifier, username ORDER BY score DESC LIMIT 25
    ]], { modeKey }) or {}
    local scores = {}
    for i, row in ipairs(rows) do
        scores[i] = { rank = i, playerName = row.username, score = tonumber(row.score) or 0, accuracy = tonumber(row.accuracy) or 0 }
    end
    return scores
end)

lib.callback.register('aimtraining:server:enterMode', function(source, mode)
    if not Guard.rateLimit(source, 'aimEnter', 3, 5000) then
        return false, 'Please wait a moment.'
    end
    local modeKey = resolveModeKey(mode)
    if not modeKey then
        return false, 'Unknown training mode.'
    end
    local modeData = sharedConfig.modes[modeKey]
    return startSession(source, modeKey, modeData.weaponName or 'WEAPON_NVMCARBINERIFLE', false)
end)

--- Opens the range with a specific weapon (shop "test gun"); scores are not recorded.
---@param source integer
---@param weaponName string
---@param weaponType? string 'pistol' | 'rifle'
exports('EnterTestRange', function(source, weaponName, weaponType)
    local modeKey = weaponType == 'pistol' and 'Hopouts' or 'Hopouts_AR'
    if not sharedConfig.modes[modeKey] then
        modeKey = next(sharedConfig.modes)
    end
    return startSession(source, modeKey, weaponName, true)
end)

exports('StopPlayerGame', function(source)
    if Sessions[source] then
        stopSession(source, true)
    end
end)

exports('IsInTraining', function(source)
    return Sessions[source] ~= nil
end)

AddEventHandler('playerDropped', function()
    Sessions[source] = nil
end)
