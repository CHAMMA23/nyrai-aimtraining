---@param scoreCalculation AimTrainingSharedConfigScoreCalculation
---@param numDamageDealt integer
---@param numDamagePossible integer
---@param numShots integer
---@param numShotsHit integer
---@param numKilled integer
---@return number totalScore
---@return number accuracy
---@return number damageEfficiency
function CalculateScore(scoreCalculation, numDamageDealt, numDamagePossible, numShots, numShotsHit, numKilled)
    local accuracy = numShots > 0 and (numShotsHit / numShots) or 0.0
    local damageEfficiency = numDamagePossible > 0 and (numDamageDealt / numDamagePossible) or 0.0

    local damageScore = numDamageDealt * scoreCalculation.damage
    local hitsScore = numShotsHit * scoreCalculation.hits
    local killsScore = numKilled * scoreCalculation.kills

    local totalScore = damageScore + hitsScore + killsScore

    if scoreCalculation.multiplier == 'accuracy' then
        totalScore *= accuracy
    elseif scoreCalculation.multiplier == 'damage_eff' then
        totalScore *= damageEfficiency
    end

    return totalScore, accuracy, damageEfficiency
end
