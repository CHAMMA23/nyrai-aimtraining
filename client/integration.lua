-- Leave a parked Ranked/shop camera before the reference Aimlabs handler
-- teleports and creates its training scene.
RegisterNetEvent('aimtraining:enterMode', function(_, isReset)
    if isReset then
        return
    end
    TriggerEvent('ranked:setInBackground', true)
    exports.shop:forceStopPreview(true)
    exports.ui:closeRankedMenu()
    ClearFocus()
end)
