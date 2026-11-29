Config = {}

-- Framework, inventory, money and target providers are detected by this resource.
-- Qbox is the priority path, with QBCore/ESX fallbacks where equivalent APIs exist.

Config.WaterMark = false
Config.Debug = false

-- Payment is provider-neutral. `cash` and `bank` use framework money accounts;
-- `item` charges a named inventory item; `none` makes purchases free.
Config.Payment = {
    mode = 'cash', -- cash | bank | item | none
    item = 'black_money',
}

Config.InventoryImages = {
    ImagePath = nil,
    ImageCase = 'lower',
    ImageExtension = '.png'
}

-- Optional rs-vehiclecrime integration. The shop remains fully usable if the
-- resource is stopped/missing; the service category is simply omitted.
Config.VehicleCrimeIntegration = {
    enabled = true,
    resource = 'rs-vehiclecrime',
    categoryKey = 'vehicle_crime',
    categoryLabel = 'Vehicle Crime',
    authorizationSeconds = 45,
    services = {
        {
            id = 'network',
            label = 'Vehicle Crime Network',
            description = 'Reputation, key rules, locksmith info and how to get started.',
            button = 'Open Network',
            clientEvent = 'rs_vehiclecrime:client:openMainMenu',
        },
        {
            id = 'contracts',
            label = 'Vehicle Theft Contracts',
            description = 'Browse street, premium and high-end theft contracts.',
            button = 'View Contracts',
            clientEvent = 'rs_vehiclecrime:client:openContracts',
        },
        {
            id = 'clone_key',
            label = 'Program Cloned Vehicle Key',
            description = 'Bring an accessed vehicle, blank key and programmer. Hotwiring never creates a physical key.',
            button = 'Start Programmer',
            clientEvent = 'rs_vehiclecrime:client:openIllegalCloneFromBlackMarket',
            requiresAuthorization = true,
        },
    }
}

Config.BlackListedJob = {'police'}


-- Keeps the menu order stable. Extra categories not listed here are appended alphabetically.
Config.CategoryOrder = {
    'vehicle_crime',
    "vehicle_mods",
    "hacking",
    "robbery",
    "druglab",
    "utilities",
    "tools"
}

Config.Categories = {
    -- Illegal vehicle mods & kits
    vehicle_mods = {
        label = "Vehicle Mods",
        items = {
            { name = "telescop",              label = "Air Bags",               price = 40000, stock = 2  },
            { name = "nitrous",               label = "NOS Bottle",             price = 4500,  stock = 4  },
            { name = "veh_turbo",             label = "Turbocharger Kit",       price = 35000, stock = 2  },
            { name = "bulletproof_tires_kit", label = "Bulletproof Tire Kit",   price = 18000, stock = 2  },
            { name = "fake_plate",            label = "Fake Plate",             price = 8000,  stock = 5  },
            { name = "plate_cloner",          label = "Plate Cloner",           price = 12000, stock = 2  },
            { name = "veh_armor",             label = "Armored Panel",          price = 45000, stock = 1  },
            { name = "rs_thruster_kit",       label = "RS Thruster Kit",        price = 25000, stock = 2  },
            { name = "rs_thruster_refill",    label = "Thruster Gas Cartridge", price = 2500,  stock = 5  }
        }
    },

    -- Hacking & electronics
    hacking = {
        label = "Hacking & Electronics",
        items = {
           
            { name = "cryptostick",        label = "Crypto Stick",         price = 1200,  stock = 4  },
            { name = "electronickit",      label = "Electronic Kit",       price = 700,   stock = 4  },
            { name = "radioscanner",       label = "Radio Scanner",        price = 500,   stock = 1  },
            { name = "signal_jammer",      label = "Signal Jammer",        price = 15000, stock = 1  },
            { name = "micro_recon_camera", label = "Micro Recon Camera",   price = 4500,  stock = 4  },
            { name = "ecu_flash_tool",     label = "ECU Flash Tool",       price = 3500,  stock = 2  },
            { name = "key_programmer",     label = "Vehicle Key Programmer", price = 8500, stock = 2 },
            { name = "blank_vehicle_key",  label = "Blank Vehicle Key",      price = 650, stock = 8 }, 
            { name = "trojan_usb",         label = "USB Bank Heist",       price = 3500,  stock = 4  }, 
            { name = "security_card_01",   label = "Stolen Bank Key Card", price = 2500,  stock = 2  }, 
            { name = "laundry_card",       label = "Money Laundry",        price = 500,   stock = 2  },
            { name = "c4_bomb",            label=  "C4 Bomb",              price=2500000, stock = 1  }

        }
    },

    -- Robbery / theft tools
    robbery = {
        label = "Robbery & Theft",
        items = {
            { name = "lockpick",          label = "Lockpick Set",        price = 250,  stock = 30 },
            { name = "hotwire_kit",       label = "Hotwire Kit",         price = 600,  stock = 8  },
            { name = "thermite",          label = "Thermite",            price = 900,  stock = 10 },
            { name = "drill",             label = "Drill",               price = 1100, stock = 6  },
            { name = "toolbox",           label = "Chopshop Kit",        price = 9000, stock = 2  },
            { name = "screwdriverset",    label = "Screw Driver Set",    price = 1000, stock = 2  }, 
            { name = "advancedlockpick",  label = "Advanced Lockpick",      price = 1200, stock = 4  }, 

            { name = "pl_hackingdevice",  label = "ATM Hacking Device",   price = 50,  stock = 2  },
            { name = "pl_drill",          label = "ATM Drill",            price = 100, stock = 2  }, 
            { name = "pl_rope",           label = "ATM Rope",             price = 50,  stock = 2  },  

     



        }
    },

    -- Drug & lab production gear
    druglab = {
        label = "Drug & Lab Gear",
        items = {
    { name = "hydrochloricacid",    label = "Hydrochloric Acid",       price = 3200, stock = 3 },
    { name = "labkey",              label = "Enter Methlab",           price = 500,  stock = 1 },
    { name = "respirator",          label = "Respirator Mask",         price = 250,  stock = 1 },
    { name = "acetone",             label = "Acetone",                 price = 120,  stock = 3 },
    { name = "ephedrine",           label = "Pseudoephedrine",         price = 150,  stock = 3 },
    { name = "lithium",             label = "Lithium",                 price = 250,  stock = 3 },
    { name = "empty_bottle",        label = "Empty Bottle Mix LSD",    price = 75,   stock = 3 },
    { name = "bakingsoda",          label = "Baking Soda for Cocaine", price = 50,   stock = 5 },

    { name = "chemicalvapor",       label = "Chemical Vapors",        price = 2200, stock = 2 },
    { name = "trimming_scissors",   label = "Trimming Scissors",      price = 950,  stock = 2 },
    { name = "methtray",            label = "Meth Tray",              price = 1800, stock = 2 },
    { name = "methkey",             label = "Meth Lab Key",           price = 750,  stock = 1 },
    { name = "cocainekey",          label = "Cocaine Lab Key",        price = 750,  stock = 1 },
    { name = "weedkey",             label = "Weed Lab key",           price = 750,  stock = 1 },
    { name = "finescale",           label = "Fine Scale",             price = 1200, stock = 2 },
    { name = "coke_small_brick",    label = "Coke Package",           price = 1200, stock = 2 }


           
        }
    },

    -- General utilities & misc
    utilities = {
        label = "Utilities",
        items = {
            { name = "bandage", label = "Bandage", price = 5000,  stock = 20 },
            { name = "armor",   label = "Body Armor", price = 35000, stock = 10 },
            { name = "markedbills", label = "Marked Bills", price = 3000, stock = 5 }
        }
    },

    -- Small tools & crafting pieces
    tools = {
        label = "Tools & Components",
        items = {
            { name = "electron_part",    label = "Electronic Parts",     price = 200,    stock = 30 },
            { name = "fuse_kit",         label = "Fuse Kit",             price = 150,    stock = 25 },
            { name = "wheel_lug_master", label = "Wheel Lug Set",        price = 400,    stock = 15 },
            { name = "sprayremover",     label = "Spray Paint Remover",   price = 50000,   stock = 5 },
            { name = "weapontint_0",     label = "Default Tint",         price = 5000,   stock = 5 },
            { name = "weapontint_1",     label = "Green Weapon Tint",    price = 5000,   stock = 5 },
            { name = "weapontint_2",     label = "Gold Weapon Tint",     price = 5000,   stock = 5 },
            { name = "weapontint_3",     label = "Pink Weapon Tint",     price = 5000,   stock = 5 },
            { name = "weapontint_4",     label = "Army Weapon Tint",     price = 55000,  stock = 5 },
            { name = "weapontint_5",     label = "LSPD Weapon Tint",     price = 25000,  stock = 5 },
            { name = "weapontint_6",     label = "Orange Weapon Tint",   price = 5000,   stock = 5 }, 
            { name = "weapontint_7",     label = "Platinum Weapon Tint", price = 5000,   stock = 5 }





        }
    }
}

-- Security / anti-abuse settings
Config.Security = {
    SyncDistance = 200.0,
    OpenDistance = 3.0,
    SessionTimeoutSeconds = 180,
    DefaultBucket = 0,
    MaxCartLineItems = 20,
    MaxQuantityPerItem = 10
}

-- Black market locations now live in server/locations.lua so coordinates are not exposed in shared config.
