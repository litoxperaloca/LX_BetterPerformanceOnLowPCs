--[[
    LX_BetterPerformanceOnLowPCs - opciones.
    Menu principal -> Opciones -> MODS -> "LX Better Performance".

    Viene APAGADO a proposito. Encenderlo borra cadaveres, y eso cambia tu
    partida: se va el loot que llevan encima, y cambian las moscas y la
    enfermedad por cuerpos. Es una decision tuya, no un default mio.
]]

if not PZAPI or not PZAPI.ModOptions then return end
require "LXPERF_CorpseDensity"

if LXPERF == nil or LXPERF.corpseCfg == nil then return end
local CFG = LXPERF.corpseCfg

local opts = PZAPI.ModOptions:create("LXBetterPerformance", getText("UI_LXPERF_name"))
opts:addDescription(getText("UI_LXPERF_desc"))
opts:addSeparator()

local tOn    = opts:addTickBox("CORPSES_ON", getText("UI_LXPERF_corpses"), false,
                               getText("UI_LXPERF_corpses_tip"))
local sMax   = opts:addSlider("CORPSES_MAX", getText("UI_LXPERF_max"), 20, 200, 10, 60,
                              getText("UI_LXPERF_max_tip"))
local sRad   = opts:addSlider("CORPSES_RADIUS", getText("UI_LXPERF_radius"), 10, 60, 5, 30,
                              getText("UI_LXPERF_radius_tip"))
local tLoot  = opts:addTickBox("KEEP_LOOT", getText("UI_LXPERF_loot"), true,
                               getText("UI_LXPERF_loot_tip"))

local dependientes = { sMax, sRad, tLoot }

-- onChange salta ANTES de que el valor quede guardado en option.value, asi que
-- getValue() todavia devuelve el anterior: hay que usar el value que llega.
local function aplicarEstado(override)
    local on
    if override ~= nil then on = (override == true) else on = (tOn:getValue() == true) end
    for _, o in ipairs(dependientes) do
        if o and o.setEnabled then pcall(o.setEnabled, o, on) end
    end
end

tOn.onChange = function(self, value) aplicarEstado(value) end

opts.apply = function(self)
    CFG.on       = (tOn:getValue() == true)
    CFG.max      = tonumber(sMax:getValue()) or 60
    CFG.radius   = tonumber(sRad:getValue()) or 30
    CFG.keepLoot = (tLoot:getValue() == true)
    aplicarEstado()
    LXPERF.log(("tope de cadaveres: %s, max %d, radio %d, conservar loot %s")
        :format(CFG.on and "si" or "no", CFG.max, CFG.radius,
                CFG.keepLoot and "si" or "no"))
end

-- apply() lo llama el menu al aceptar; al arrancar hay que llamarlo nosotros
-- para que los valores guardados lleguen a CFG antes del primer barrido.
if Events ~= nil and Events.OnGameStart ~= nil then
    Events.OnGameStart.Add(function() pcall(opts.apply, opts) end)
end
