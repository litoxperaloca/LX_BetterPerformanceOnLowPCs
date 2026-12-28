--[[
    LX_BetterPerformanceOnLowPCs - tope de cadaveres POR DENSIDAD.

    POR QUE ESTO Y NO OTRA COSA
    Medi 83.039 tirones de una PC real: 6.495 segundos de frames congelados.
    La causa CORPSE_DENSITY_BURDEN explica el 29,6% y dispara con una MEDIANA
    DE 111 CADAVERES en pantalla (percentil 90: 177). No es que los cadaveres
    sean caros de a uno: es que se llega a ese regimen y ahi se cae.

    LO QUE EL JUEGO YA HACE, Y POR QUE NO ALCANZA
    B42 borra cadaveres por TIEMPO (HoursForCorpseRemoval, 216 horas por
    defecto: nueve dias de juego). No tiene ningun tope por DENSIDAD.

    OJO: zombie.iso.CorpseCount.maxCorpseCount EXISTE en el motor, pero NO es
    un tope de render. Lo leen FliesSound y BodyDamage: son las moscas y la
    enfermedad por cadaveres. Por eso este mod no lo usa.

    ESTE MOD NO SE ENCIENDE SOLO
    Borrar cadaveres cambia tu partida: se va lo que llevan encima y cambian
    las moscas y la enfermedad. Viene APAGADO y, encendido, solo trabaja
    cuando el juego va lento y respeta los cuerpos que tienen algo mas que la
    ropa puesta. (Hasta la 0.2 la ropa contaba como loot, y como todo zombi
    muere vestido no se sacaba casi ninguno.)

    Y NO PUEDE COSTAR LO QUE AHORRA
    - No recorre nada si desde la ultima vuelta nadie se movio de zona y no
      murieron zombis suficientes para pasar el tope.
    - Recorre por chunk: una zona sin cargar o un piso que no existe se saltean
      enteros. Dos chunks por tick, y se sacan de a pocos cuerpos por tick.
]]

if isServer and isServer() then return end

LXPERF = LXPERF or {}

local CFG = {
    on        = false,   -- apagado: cambia tu partida, lo decidis vos
    onlySlow  = true,    -- limpiar solo si el juego va lento
    minFps    = 35,      -- "lento": menos cuadros por segundo que esto
    max       = 60,      -- cadaveres tolerados cerca de los jugadores
    radius    = 30,      -- "cerca", en casillas
    keepLoot  = true,    -- no tocar cuerpos con algo mas que la ropa puesta
    notice    = true,    -- decir en pantalla cuantos se sacaron
    everySec  = 30,      -- pausa entre vueltas
    slowSec   = 3,       -- segundos seguidos por debajo de minFps
    perTick   = 2,       -- pisos de chunk (64 casillas) por tick
    dropTick  = 4,       -- cadaveres quitados por tick
    safeNear  = 6,       -- nunca tocar lo que tenes al lado
    below     = 3,       -- pisos por debajo que se cuentan (se ven desde arriba)
    above     = 1,       -- y por encima
}
LXPERF.corpseCfg = CFG

local CHUNK = 8

local function log(m) print("[LX_BetterPerformance] " .. tostring(m)) end
LXPERF.log = log

-- =====================================================================
-- Jugadores locales
-- =====================================================================

local function localPlayers()
    local out = {}
    for i = 0, 3 do
        local p = getSpecificPlayer(i)
        if p and not p:isDead() then
            out[#out + 1] = { player = p, x = math.floor(p:getX()), y = math.floor(p:getY()), z = math.floor(p:getZ()) }
        end
    end
    return out
end

-- Distancia al jugador local mas cercano, al cuadrado.
local function nearestSq(players, x, y)
    local best = math.huge
    for _, p in ipairs(players) do
        local dx, dy = p.player:getX() - x, p.player:getY() - y
        local d = dx * dx + dy * dy
        if d < best then best = d end
    end
    return best
end

-- =====================================================================
-- Cuando hace falta
-- =====================================================================

local scan = nil         -- vuelta en curso, o nil
local nextRunMs = 0
local last = nil         -- { players =, left = } al terminar la vuelta anterior
local born = 0           -- cadaveres nuevos desde entonces
local slowSince, nextSampleMs = nil, 0

-- Olvida lo aprendido: cambio la configuracion o empieza otra partida.
function LXPERF.resetCorpses()
    scan, last, born, slowSince = nil, nil, 0, nil
    nextRunMs = getTimestampMs() + CFG.everySec * 1000
end

-- true despues de unos segundos seguidos de pocos cuadros: un tiron suelto no cuenta.
local function isSlow(now)
    if now >= nextSampleMs then
        nextSampleMs = now + 500
        if getAverageFPS() < CFG.minFps then slowSince = slowSince or now else slowSince = nil end
    end
    return slowSince ~= nil and now - slowSince >= CFG.slowSec * 1000
end

-- Sin gente nueva en la zona ni muertos de sobra, otra vuelta encontraria lo mismo.
local function worthScanning(players)
    if last == nil or #players ~= #last.players then return true end
    if born > 0 and last.left + born > CFG.max then return true end
    local far = CFG.radius / 2
    for i, p in ipairs(players) do
        local q = last.players[i]
        if math.abs(p.x - q.x) > far or math.abs(p.y - q.y) > far or p.z ~= q.z then return true end
    end
    return false
end

-- =====================================================================
-- Recorrido troceado, por chunk
-- =====================================================================

-- Los chunks de la caja de cada jugador, sin repetir los que comparten.
local function startScan(players)
    local jobs, byKey = {}, {}
    for _, p in ipairs(players) do
        for wx = math.floor((p.x - CFG.radius) / CHUNK), math.floor((p.x + CFG.radius) / CHUNK) do
            for wy = math.floor((p.y - CFG.radius) / CHUNK), math.floor((p.y + CFG.radius) / CHUNK) do
                local key = wx .. ":" .. wy
                local job = byKey[key]
                if job then
                    job.z0, job.z1 = math.min(job.z0, p.z - CFG.below), math.max(job.z1, p.z + CFG.above)
                else
                    job = { wx = wx, wy = wy, z0 = p.z - CFG.below, z1 = p.z + CFG.above }
                    byKey[key] = job
                    jobs[#jobs + 1] = job
                end
            end
        end
    end
    return { players = players, jobs = jobs, at = 1, z = nil, found = {} }
end

local function inside(players, x, y, z)
    for _, p in ipairs(players) do
        if math.abs(x - p.x) <= CFG.radius and math.abs(y - p.y) <= CFG.radius
            and z >= p.z - CFG.below and z <= p.z + CFG.above then return true end
    end
    return false
end

local function lookAt(chunk, job, z)
    for ly = 0, CHUNK - 1 do
        for lx = 0, CHUNK - 1 do
            local sq = chunk:getGridSquare(lx, ly, z)
            -- getDeadBodys crea una lista: solo si hay alguno
            if sq and sq:getDeadBody() then
                local x, y = job.wx * CHUNK + lx, job.wy * CHUNK + ly
                if inside(scan.players, x, y, z) then
                    local bodies = sq:getDeadBodys()
                    for i = 0, bodies:size() - 1 do
                        local b = bodies:get(i)
                        -- solo zombis muertos de verdad: ni jugadores, ni animales, ni los que se hacen los muertos
                        if b:isZombie() and not b:isFakeDead() then
                            scan.found[#scan.found + 1] = { body = b, sq = sq, x = x, y = y, d = nearestSq(scan.players, x, y) }
                        end
                    end
                end
            end
        end
    end
end

-- Devuelve true cuando termino el recorrido.
local function step(cell)
    local looked = 0
    while looked < CFG.perTick do
        local job = scan.jobs[scan.at]
        if job == nil then return true end
        local chunk = cell:getChunkForGridSquare(job.wx * CHUNK, job.wy * CHUNK, 0)
        if chunk and scan.z == nil then
            scan.z = math.max(job.z0, chunk:getMinLevel())
        end
        if chunk == nil or scan.z > math.min(job.z1, chunk:getMaxLevel()) then
            scan.at, scan.z = scan.at + 1, nil
        else
            lookAt(chunk, job, scan.z)
            scan.z = scan.z + 1
            looked = looked + 1
        end
    end
    return false
end

-- =====================================================================
-- Recorte
-- =====================================================================

-- La ropa puesta no cuenta: todos mueren vestidos. Una mochila puesta si, y todo lo demas tambien.
local function hasLoot(body)
    local container = body:getContainer()
    local items = container and container:getItems()
    if not items then return false end
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if not body:isEquippedClothing(item) or instanceof(item, "InventoryContainer") then return true end
    end
    return false
end
LXPERF._hasLoot = hasLoot -- expuesto para las pruebas

-- Ordena una vez y deja la lista lista para ir sacando de a pocos.
local function planTrim()
    -- los mas LEJANOS primero: lo que tenes encima se queda
    table.sort(scan.found, function(a, b) return a.d > b.d end)
    scan.extra = #scan.found - CFG.max
    scan.next, scan.removed = 1, 0
end

-- Devuelve true cuando no queda nada por sacar.
local function trim()
    local safe = CFG.safeNear * CFG.safeNear
    for _ = 1, CFG.dropTick do
        local item = scan.found[scan.next]
        if scan.extra <= 0 or item == nil then return true end
        scan.next = scan.next + 1
        -- la distancia se mide de nuevo: los jugadores se movieron durante el recorrido
        if nearestSq(scan.players, item.x, item.y) > safe
            and item.body:getSquare() == item.sq
            and not (CFG.keepLoot and hasLoot(item.body)) then
            item.sq:removeCorpse(item.body, false)
            scan.extra = scan.extra - 1
            scan.removed = scan.removed + 1
        end
    end
    return false
end

local function finish()
    if scan.removed > 0 then
        log(("quitados %d cadaveres lejanos (habia %d, tope %d)"):format(scan.removed, #scan.found, CFG.max))
        if CFG.notice then
            for _, p in ipairs(localPlayers()) do
                HaloTextHelper.addText(p.player, getText("UI_LXPERF_cleaned", tostring(scan.removed)))
            end
        end
    end
    last = { players = scan.players, left = #scan.found - scan.removed }
    scan, born = nil, 0
    nextRunMs = getTimestampMs() + CFG.everySec * 1000
end

-- =====================================================================
-- Tick
-- =====================================================================

local function work()
    local cell = getCell()
    if cell == nil then return end
    if scan == nil then
        local now = getTimestampMs()
        if CFG.onlySlow and not isSlow(now) then return end
        if now < nextRunMs then return end
        local players = localPlayers()
        if #players > 0 and worthScanning(players) then
            scan = startScan(players)
        else
            nextRunMs = now + CFG.everySec * 1000
        end
    elseif scan.extra == nil then
        if step(cell) then planTrim() end
    elseif trim() then
        finish()
    end
end

local function onTick()
    -- en un servidor los cadaveres son de todos: no se tocan
    if not CFG.on or isClient() then return end
    local ok, err = pcall(work)
    if ok then return end
    -- si algo falla se apaga solo: un mod de rendimiento que tira errores
    -- cada tick es peor que no tenerlo
    log("apagando el tope de cadaveres por un error: " .. tostring(err))
    CFG.on, scan = false, nil
    if LXPERF.onBroken then LXPERF.onBroken() end
end

Events.OnTick.Add(onTick)
Events.OnDeadBodySpawn.Add(function() born = born + 1 end)
