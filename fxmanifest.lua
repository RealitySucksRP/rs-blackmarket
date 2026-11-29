fx_version 'cerulean'
games { 'gta5', 'gta5enhanced' }
nui_callback_strict_mode 'true'

name 'rs-blackmarket'
author 'RealitySucksRP'
description 'rs-blackmarket -- hardened neon-noir black market with self-contained Qbox/QBCore/ESX providers and optional RS Vehicle Crime integration'
version '1.2.6'

lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
    'bridge/shared.lua'
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua'
}

server_scripts {
    'server/locations.lua',
    'bridge/server.lua',
    'server/main.lua'
}

dependencies {
    'ox_lib',
    '/onesync',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/rs-uiscale.js',
    'web/style.css',
    'web/script.js',
    'web/img/left.webp',
    'web/img/right.jpg',
    'web/img/buttons.webp',
    'web/img/preview.jpg',
    'web/media/*'
}
