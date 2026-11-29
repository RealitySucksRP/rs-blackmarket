ServerConfig = ServerConfig or {}

-- Keep black market locations server-side so they are not exposed in shared config.
ServerConfig.BlackMarket = {
    [1] = {
        ped = 's_m_y_blackops_03',
        coords = vector3(-2166.0630, 5196.2642, 16.8804),
        heading = 93.8263
    },
    -- Add More
}
