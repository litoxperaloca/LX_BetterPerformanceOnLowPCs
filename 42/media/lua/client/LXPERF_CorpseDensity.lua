--[[
    LX_BetterPerformanceOnLowPCs - tope de cadaveres POR DENSIDAD.

    POR QUE ESTO Y NO OTRA COSA
    Medi 83.039 tirones de una PC real: 6.495 segundos de frames congelados.
    La causa CORPSE_DENSITY_BURDEN explica el 29,6% y dispara con una MEDIANA
    DE 111 CADAVERES en pantalla (percentil 90: 177). No es que los cadaveres
    sean caros de a uno: es que se llega a ese regimen y ahi se cae.

    LO QUE EL JUEGO YA HACE, Y POR QUE NO ALCANZA
    B42 borra cadaveres por TIEMPO (HoursForCorpseRemoval, 216 horas por
    defecto: nueve dias de juego). No tiene ningun tope por DENSIDAD. Durante
    una pelea grande los cuerpos se apilan y el tiempo no ayuda, que es
    justamente cuando aparece el tiron.

    OJO: zombie.iso.CorpseCount.maxCorpseCount EXISTE en el motor, pero NO es
    un tope de render. Lo leen FliesSound y BodyDamage: son las moscas y la
    enfermedad por cadaveres. Tocarlo cambia salud y sonido sin mejorar un
    solo frame. Por eso este mod no lo usa.

    ESTE MOD NO SE ENCIENDE SOLO
    Borrar cadaveres cambia tu partida: se va el loot que llevan encima y
    cambian las moscas y la enfermedad. Por eso viene APAGADO y, encendido,
    por defecto respeta los cuerpos que todavia tienen cosas.

    Y NO PUEDE COSTAR LO QUE AHORRA
    Un barrido de 3.700 casillas de un saque seria, el mismo, un tiron. El
    recorrido va troceado: un puñado de casillas por tick hasta terminar, y
    despues descansa. Nunca hace trabajo en el frame en que no toca. Lo mismo al
    sacar: de a pocos por tick, porque quitar cien cuerpos juntos tambien es un tiron.

    Y EN PANTALLA DIVIDIDA, UNA CAJA POR JUGADOR
    Una sola caja que cubra a los dos crece con la distancia entre ellos: a 300
    casillas de separacion eran 22.000 casillas (130.000 en diagonal) en vez de 7.400, casi todas de
    zonas que ni estan cargadas.
]]

if isServer and isServer() then return end

LXPERF = LXPERF or {}

local CFG = {
    on        = false,   -- apagado: cambia tu partida, lo decidis vos
    max       = 60,      -- cadaveres tolerados cerca de los jugadores
    radius    = 30,      -- "cerca", en casillas
    keepLoot  = true,    -- no tocar cuerpos que todavia tienen cosas
    everySec  = 30,      -- cada cuanto se revisa
    perTick   = 160,     -- casillas por tick: el techo del costo propio
    dropTick  = 4,       -- cadaveres quitados por tick
    safeNear  = 6,       -- nunca tocar lo que tenes al lado
}
LXPERF.corpseCfg = CFG

local function log(m) print("[LX_BetterPerformance] " .. tostring(m)) end
LXPERF.log = log

-- =====================================================================
-- Jugadores locales
-- =====================================================================

local function localPlayers()
    local out = {}
    if type(getSpecificPlayer) ~= "function" then return out end
    for i = 0, 3 do
        local ok, p = pcall(getSpecificPlayer, i)
        if ok and p ~= nil then
            local okD, dead = pcall(function() return p:isDead() end)
            if not (okD and dead == true) then out[#out + 1] = p end
        end
    end
    return out
end

-- =====================================================================
-- Recorrido troceado
-- =====================================================================
-- Estado del barrido en curso. Mientras scan ~= nil se sigue recorriendo;
-- cuando termina se decide que sacar y se duerme hasta la proxima vuelta.

local scan = nil
local nextRunMs = 0

local function nowMs()
    local ok, t = pcall(getTimestampMs)
    if ok and type(t) == "number" then return t end
    return 0
end

local function startScan()
    local players = localPlayers()
    if #players == 0 then return nil end
    -- una caja por jugador, en SU piso
    local boxes = {}
    for _, p in ipairs(players) do
        local px, py, pz = math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
        boxes[#boxes + 1] = { x0 = px - CFG.radius, x1 = px + CFG.radius,
                              y0 = py - CFG.radius, y1 = py + CFG.radius, z = pz }
    end
    return { boxes = boxes, at = 1, cx = boxes[1].x0, cy = boxes[1].y0,
             found = {}, players = players }
end

-- true si esa casilla ya se miro con la caja de un jugador anterior.
local function seen(x, y, z)
    for i = 1, scan.at - 1 do
        local b = scan.boxes[i]
        if z == b.z and x >= b.x0 and x <= b.x1 and y >= b.y0 and y <= b.y1 then return true end
    end
    return false
end

-- Distancia al jugador local mas cercano, al cuadrado.
local function nearestSq(players, x, y)
    local best = math.huge
    for _, p in ipairs(players) do
        local dx, dy = p:getX() - x, p:getY() - y
        local d = dx * dx + dy * dy
        if d < best then best = d end
    end
    return best
end

-- Un cuerpo con cosas adentro es loot: por defecto no se toca.
local function hasLoot(body)
    local ok, cont = pcall(function() return body:getContainer() end)
    if not ok or cont == nil then return false end
    local ok2, n = pcall(function() return cont:getItems():size() end)
    return ok2 and type(n) == "number" and n > 0
end

-- Los errores los ataja el pcall de onTick: uno por casilla creaba 160 funciones por tick.
local function step(cell)
    for _ = 1, CFG.perTick do
        local box = scan.boxes[scan.at]
        if scan.cy > box.y1 then
            scan.at = scan.at + 1
            box = scan.boxes[scan.at]
            if box == nil then return true end            -- recorrido terminado
            scan.cx, scan.cy = box.x0, box.y0
        end
        if scan.at == 1 or not seen(scan.cx, scan.cy, box.z) then
            local sq = cell:getGridSquare(scan.cx, scan.cy, box.z)
            local bodies = sq and sq:getDeadBodys()
            if bodies then
                for i = 0, bodies:size() - 1 do
                    local b = bodies:get(i)
                    -- solo zombies: el cuerpo de un jugador no se toca jamas
                    if b and b:isZombie() then
                        scan.found[#scan.found + 1] = { body = b, sq = sq, x = scan.cx, y = scan.cy,
                            d = nearestSq(scan.players, scan.cx, scan.cy) }
                    end
                end
            end
        end
        scan.cx = scan.cx + 1
        if scan.cx > box.x1 then scan.cx = box.x0; scan.cy = scan.cy + 1 end
    end
    return false
end

-- =====================================================================
-- Recorte
-- =====================================================================

-- Ordena una vez y deja la lista lista para ir sacando de a pocos.
local function planTrim()
    -- los mas LEJANOS primero: lo que tenes encima se queda
    table.sort(scan.found, function(a, b) return a.d > b.d end)
    scan.left = #scan.found - CFG.max
    scan.next, scan.removed = 1, 0
end

-- Devuelve true cuando no queda nada por sacar.
local function trim()
    local safe = CFG.safeNear * CFG.safeNear
    for _ = 1, CFG.dropTick do
        local item = scan.found[scan.next]
        if scan.left <= 0 or item == nil then return true end
        scan.next = scan.next + 1
        -- la distancia se mide de nuevo: los jugadores se movieron durante el recorrido
        if nearestSq(scan.players, item.x, item.y) > safe
            and item.body:getSquare() == item.sq
            and not (CFG.keepLoot and hasLoot(item.body)) then
            local ok = pcall(function() item.sq:removeCorpse(item.body, false) end)
            if not ok then
                pcall(function() item.body:removeFromWorld() end)
            end
            scan.left = scan.left - 1
            scan.removed = scan.removed + 1
        end
    end
    return false
end

-- =====================================================================
-- Tick
-- =====================================================================

local function onTick()
    if not CFG.on then return end
    local ok, err = pcall(function()
        local cell = getCell()
        if cell == nil then return end

        if scan == nil then
            if nowMs() < nextRunMs then return end
            scan = startScan()
            if scan == nil then nextRunMs = nowMs() + CFG.everySec * 1000 end
            return
        end

        if scan.left == nil then
            if step(cell) then planTrim() end
        elseif trim() then
            if scan.removed > 0 then
                log(("quitados %d cadaveres lejanos (habia %d, tope %d)")
                    :format(scan.removed, #scan.found, CFG.max))
            end
            scan = nil
            nextRunMs = nowMs() + CFG.everySec * 1000
        end
    end)
    -- si algo falla se apaga solo: un mod de rendimiento que tira errores
    -- cada tick es peor que no tenerlo
    if not ok then
        log("apagando el tope de cadaveres por un error: " .. tostring(err))
        CFG.on = false
        scan = nil
    end
end

if Events ~= nil and Events.OnTick ~= nil then
    Events.OnTick.Add(onTick)
end
