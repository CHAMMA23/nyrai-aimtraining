local maps = require 'data.maps' ---@type AimTrainingMaps
local sharedConfig = require 'config.shared'

exports('getMapsForUI', function()
    ---@type AimTrainingMapUI[]
    local uiMaps = {}

    for label, modeData in pairs(sharedConfig.modes) do
        table.insert(uiMaps, {
            id = label,
            label = label,
            category = 'general',
            background = maps[modeData.mapName].background,
        })
    end

    table.sort(uiMaps, function(lhs, rhs)
        return lhs.label < rhs.label
    end)

    return uiMaps
end)

exports('enterMode', function(modeName, isTraining)
    return lib.callback.await('aimtraining:server:enterMode', false, modeName, isTraining)
end)
