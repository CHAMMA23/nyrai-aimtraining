fx_version 'cerulean'
game 'gta5'

name 'aimtraining'
description 'NYRA-I aimtraining'
version '1.0.0'

dependencies {
    'ox_lib',
    'core',
}

shared_scripts {
    '@ox_lib/init.lua',
    'shared/calculation.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

client_scripts {
    '@core/client/init.lua',
    '@devmenu/client/warmenu.lua',
    'client/debug.lua',
    'client/hanger.lua',
    'client/integration.lua',
    'client/main.lua',
    'client/nui.lua',
    'client/recorder.lua',
    'client/render.lua',
    'client/scripted.lua',
    'client/target.lua',
    'client/utils.lua',
    'client/vehicles.lua',
}

files {
    'config/**/*.lua',
    'data/**/*.lua',
    'shared/*.lua',
    'web/index.html',
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'
