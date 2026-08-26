fx_version 'cerulean'
game 'gta5'

author 'FM-JF'
description 'Prescribe and pickup medications at pharmacy'
version '1.0'

lua54 'yes'

ui_page 'web/build/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/**/*'
}

server_scripts {
    'server/**/*'
}

files {
    'web/build/index.html',
    'web/build/**/*'
}

dependencies {
    'qb-core',
    'ox_lib',
    'ox_inventory',
    'ox_target'
}