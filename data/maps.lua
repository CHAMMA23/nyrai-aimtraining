---@type AimTrainingMaps
return {
    ['Range'] = {
        background = 'range',
        spawnLocation = vector4(-3455.6941, -2004.6221, 1497.7789, 181.9962),
        type = 'scripted',
        zones = {
            {
                range = 'Close',
                min = vector3(-3463.5588, -2018.5929, 1496.8197),
                max = vector3(-3447.8372, -2015.0913, 1500.7576),
            },
            {
                range = 'Average',
                min = vector3(-3463.5588, -2022.0902, 1498.3738),
                max = vector3(-3447.8372, -2018.7366, 1502.3019),
            },
            {
                range = 'Far',
                min = vector3(-3463.5588, -2024.6504, 1499.9426),
                max = vector3(-3447.8372, -2022.1465, 1503.8630),
            },
        },
        safeZones = {},
    },
    ['Neon'] = {
        background = 'neon',
        spawnLocation = vector4(4076.8579, 2125.4675, 509.1086, 0.0),
        type = 'scripted',
        zones = {
            {
                range = 'Average',
                min = vector3(4058.8579, 2148.4675, 509.4086),
                max = vector3(4094.8579, 2163.4675, 511.4086),
            },
        },
        safeZones = {},
    },
    ['AimingLong'] = {
        background = 'aiming-long',
        spawnLocation = vector4(4068.92, 2995.0, 424.62, 0.0),
        type = 'scripted',
        zones = {
            {
                range = 'Average',
                min = vector3(4060.2859, 2986.4080, 424.0773),
                max = vector3(4077.4841, 3003.5962, 428.8836),
            },
            {
                range = 'Far',
                min = vector3(4055.3889, 2981.5188, 424.0773),
                max = vector3(4082.3191, 3008.4458, 428.8836),
            },
        },
        safeZones = {
            {
                min = vector3(4066.1575, 2992.1299, 424.0827),
                max = vector3(4071.6282, 2997.8623, 428.8836),
            },
        },
    },
    ['Ascended'] = {
        background = 'ascended',
        spawnLocation = vector4(4329.99, 5834.41, 414.13, 0.0),
        type = 'scripted',
        zones = {
            -- North Side
            {
                range = 'Close',
                min = vector3(4325.7588, 5839.7305, 413.5547),
                max = vector3(4334.4702, 5844.4033, 421.1147),
            },
            {
                range = 'Average',
                min = vector3(4325.7588, 5844.4146, 413.5716),
                max = vector3(4334.4707, 5849.1440, 421.1147),
            },
            {
                range = 'Far',
                min = vector3(4325.7588, 5849.1890, 413.5590),
                max = vector3(4334.4536, 5853.1660, 418.3343),
            },
            -- East Side
            {
                range = 'Close',
                min = vector3(4335.6118, 5830.5376, 413.5457),
                max = vector3(4340.6714, 5838.7124, 421.1147),
            },
            {
                range = 'Average',
                min = vector3(4340.6641, 5830.5386, 413.6892),
                max = vector3(4345.7339, 5838.7119, 421.1147),
            },
            {
                range = 'Far',
                min = vector3(4345.7363, 5830.5386, 413.7134),
                max = vector3(4350.0293, 5838.7124, 418.3343),
            },
            -- South Side
            {
                range = 'Close',
                min = vector3(4325.6880, 5824.7119, 413.5500),
                max = vector3(4334.4014, 5829.4058, 421.1147),
            },
            {
                range = 'Average',
                min = vector3(4325.6880, 5819.9492, 413.5522),
                max = vector3(4334.4014, 5824.7207, 421.1147),
            },
            {
                range = 'Far',
                min = vector3(4325.6880, 5815.9556, 413.5538),
                max = vector3(4334.4004, 5819.9556, 418.3343),
            },
            -- West Side
            {
                range = 'Close',
                min = vector3(4320.1514, 5830.5381, 413.5453),
                max = vector3(4324.4336, 5838.7119, 421.1147),
            },
            {
                range = 'Average',
                min = vector3(4315.0786, 5830.5381, 413.5527),
                max = vector3(4320.1870, 5838.7124, 421.1147),
            },
            {
                range = 'Far',
                min = vector3(4310.0410, 5830.5376, 413.5623),
                max = vector3(4315.1133, 5838.7119, 418.3343),
            },
        },
        safeZones = {},
    },
    ['Box'] = {
        background = 'box',
        spawnLocation = vector4(-3473.8364, 6916.9604, 271.3662, 0.0),
        type = 'scripted',
        zones = {
            {
                range = 'Average',
                min = vector3(-3485.7058, 6903.3896, 258.4273),
                max = vector3(-3461.8235, 6930.7334, 282.3102),
            },
        },
        safeZones = {
            {
                min = vector3(-3475.5735, 6915.2573, 200.0),
                max = vector3(-3471.9575, 6918.8691, 400.0),
            },
        },
    },
    ['PedTracking'] = {
        background = 'ped-tracking',
        spawnLocation = vector4(-1267.0, -3013.135, -49.5, 0.0),
        type = 'hanger',
        zones = {},
        safeZones = {},
    },
    ['Docks'] = {
        background = 'docks',
        spawnLocation = vector4(978.2822, -3007.6343, 5.6008, 266.3677),
        type = 'vehicle',
        zones = {},
        safeZones = {},
    },
}
