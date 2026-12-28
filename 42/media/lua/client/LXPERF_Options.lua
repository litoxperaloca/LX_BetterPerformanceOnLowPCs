--[[
    LX_BetterPerformanceOnLowPCs - opciones.
    Menu principal -> Opciones -> MODS -> "LX Better Performance".

    Viene APAGADO a proposito. Encenderlo borra cadaveres, y eso cambia tu
    partida: se va lo que llevan encima, y cambian las moscas y la
    enfermedad por cuerpos. Es una decision tuya, no un default mio.
]]

if not PZAPI or not PZAPI.ModOptions then return end
require "LXPERF_CorpseDensity"

if LXPERF == nil or LXPERF.corpseCfg == nil then return end
local CFG = LXPERF.corpseCfg

local opts = PZAPI.ModOptions:create("LXBetterPerformance", getText("UI_LXPERF_name"))
opts:addDescription(getText("UI_LXPERF_desc"))
opts:addSeparator()

local tOn     = opts:addTickBox("CORPSES_ON", getText("UI_LXPERF_corpses"), false, getText("UI_LXPERF_corpses_tip"))
local tSlow   = opts:addTickBox("ONLY_SLOW", getText("UI_LXPERF_slow"), true, getText("UI_LXPERF_slow_tip"))
local sFps    = opts:addSlider("MIN_FPS", getText("UI_LXPERF_fps"), 15, 60, 5, 35, getText("UI_LXPERF_fps_tip"))
local sMax    = opts:addSlider("CORPSES_MAX", getText("UI_LXPERF_max"), 20, 200, 10, 60, getText("UI_LXPERF_max_tip"))
local sRad    = opts:addSlider("CORPSES_RADIUS", getText("UI_LXPERF_radius"), 10, 60, 5, 30, getText("UI_LXPERF_radius_tip"))
local tLoot   = opts:addTickBox("KEEP_LOOT", getText("UI_LXPERF_loot"), true, getText("UI_LXPERF_loot_tip"))
local tNotice = opts:addTickBox("NOTICE", getText("UI_LXPERF_notice"), true, getText("UI_LXPERF_notice_tip"))

local dependents = { tSlow, sMax, sRad, tLoot, tNotice }

local function applyEnabledState(on, slow)
    for _, o in ipairs(dependents) do o:setEnabled(on) end
    sFps:setEnabled(on and slow)
end

-- onChange salta ANTES de que el valor quede guardado en option.value, asi que
-- getValue() todavia devuelve el anterior: hay que usar el value que llega.
tOn.onChange = function(_, value) applyEnabledState(value == true, tSlow:getValue() == true) end
tSlow.onChange = function(_, value) applyEnabledState(true, value == true) end

opts.apply = function()
    CFG.on       = tOn:getValue() == true
    CFG.onlySlow = tSlow:getValue() == true
    CFG.minFps   = sFps:getValue()
    CFG.max      = sMax:getValue()
    CFG.radius   = sRad:getValue()
    CFG.keepLoot = tLoot:getValue() == true
    CFG.notice   = tNotice:getValue() == true
    LXPERF.resetCorpses()
    applyEnabledState(CFG.on, CFG.onlySlow)
    LXPERF.log(("tope de cadaveres: %s, max %d, radio %d, conservar loot %s, solo si va lento %s")
        :format(CFG.on and "si" or "no", CFG.max, CFG.radius, CFG.keepLoot and "si" or "no",
            CFG.onlySlow and ("(menos de " .. CFG.minFps .. " FPS)") or "no"))
end

-- Se apago solo por un error: que el panel lo muestre apagado y se entere quien juega.
LXPERF.onBroken = function()
    tOn:setValue(false)
    applyEnabledState(false, false)
    require("LXPERF_Notice").show({ getText("UI_LXPERF_broken") })
end

-- apply() lo llama el menu al aceptar; al arrancar hay que llamarlo nosotros
-- para que los valores guardados lleguen a CFG antes del primer barrido.
Events.OnGameStart.Add(function() opts:apply() end)
