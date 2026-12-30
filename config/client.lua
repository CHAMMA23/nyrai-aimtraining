---@type AimTrainingClientConfig
return {
    invincibleHealth = 100000,
    duiPath = 'nui://aimtraining/web/index.html',
    duiTextureDictName = 'aimtraining_duis',
    duiTextureNameFmt = 'health_%s',
    recordingResolution = 50,
    targetTypes = {
        ['Cube'] = {
            modelHash = `cubeaimtrainer`,
            healthOffset = 0.25,
        },
        ['WideCylinder'] = {
            modelHash = `cyclinder`,
            healthOffset = 0.4,
        },
        ['LongCylinder'] = {
            modelHash = `cyclindersmall`,
            healthOffset = 0.9,
        },
        ['Sphere'] = {
            modelHash = `sphere`,
            healthOffset = 0.25,
        },
    },
    vehicleModel = `issi7`,
    vehicleSpawnDistance = 140.0,
    vehicleMovementDuration = 10000,
}
