-- Cena: Rover na superfície (modo de mineração)
-- Controles: setas/WASD movem | ESPAÇO perfura minério ao alcance | R (ou ESC) puxa o rover de volta.
-- O terreno é o mesmo do scanner (src/world/surface.lua). Números: assets/data/rovers.json ("geral").
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local Rovers = require("src.entities.rovers")
local Ships = require("src.entities.ships")
local Surface = require("src.world.surface")

local Rover = {}

local TILE = Surface.TILE
local atan2 = math.atan2 or math.atan   -- Lua 5.1/LuaJIT x 5.3

-- Depósitos já esgotados, por superfície. Vale só enquanto o jogo está aberto (não vai para o save).
local memoria = {}

local fase = "operando"      -- "operando" -> "resumo"
local alvo, sup, stats, estado, nomeRover, shape
local x, y, angulo = 0, 0, 0
local camX, camY = 0, 0
local bateria = 0
local carga, cargaTotal = {}, 0
local progresso, depositoAnterior = 0, nil
local perfurando = false
local sinal = nil            -- depósito mais próximo { dist, dx, dy }
local mensagem, mensagemTimer = "", 0
local resumo = {}

local function mostrar(texto)
    mensagem = texto
    mensagemTimer = 3
end

local function aplicarMemoria()
    local m = memoria[sup.chave]
    if not m then return end
    for _, d in ipairs(sup.depositos) do
        local restante = m[d.x .. "," .. d.y]
        if restante ~= nil then
            d.restante = restante
        end
    end
end

local function guardarMemoria()
    local m = {}
    for _, d in ipairs(sup.depositos) do
        m[d.x .. "," .. d.y] = d.restante
    end
    memoria[sup.chave] = m
end

function Rover.enter(a)
    alvo = a
    local data = Session.data
    nomeRover = data.roverModel
    estado = Rovers.state(data, nomeRover)
    stats = Rovers.stats(data, nomeRover)
    shape = Ships.buildShape(Rovers.get(nomeRover), 1)

    sup = Surface.gerar(alvo.seedAltitude, alvo.seedHumidity, alvo.type)
    aplicarMemoria()

    x, y = Surface.pontoSeguro(sup, stats.aquatico)
    angulo = 0
    camX, camY = x, y
    bateria = stats.autonomia
    carga, cargaTotal = {}, 0
    progresso, depositoAnterior, perfurando, sinal = 0, nil, false, nil
    resumo = {}
    fase = "operando"
    mostrar("Rover ancorado! Procure sinais minerais.")
end

-- Recolhe o rover: leva a carga para o porão da nave e mostra o resumo.
-- emergencia = true quando a bateria acabou (parte da carga se perde no resgate).
local function recolher(emergencia)
    local geral = Rovers.geral()
    local perda = emergencia and geral.perdaCargaBateriaZero or 0

    resumo = { emergencia = emergencia, itens = {}, total = 0, perdidos = 0 }
    for id, qtd in pairs(carga) do
        local levados = math.floor(qtd * (1 - perda))
        if levados > 0 then
            Session.data.minerios[id] = (Session.data.minerios[id] or 0) + levados
            table.insert(resumo.itens, { id = id, qtd = levados })
        end
        resumo.total = resumo.total + levados
        resumo.perdidos = resumo.perdidos + (qtd - levados)
    end
    table.sort(resumo.itens, function(a, b) return a.id < b.id end)

    guardarMemoria()
    Session.save()
    fase = "resumo"
end

-- Depósito (com minério sobrando) ao alcance do mandril
local function depositoAoAlcance()
    local alcance = Rovers.geral().alcanceMandril
    local melhor, melhorDist = nil, alcance
    for _, d in ipairs(sup.depositos) do
        if d.restante > 0 then
            local dist = math.sqrt((d.cx - x) ^ 2 + (d.cy - y) ^ 2)
            if dist <= melhorDist then
                melhor, melhorDist = d, dist
            end
        end
    end
    return melhor
end

local function atualizarSinal()
    sinal = nil
    local melhorDist = math.huge
    for _, d in ipairs(sup.depositos) do
        if d.restante > 0 then
            local dist = math.sqrt((d.cx - x) ^ 2 + (d.cy - y) ^ 2)
            if dist < melhorDist then
                melhorDist = dist
                sinal = { dist = dist, dx = d.cx - x, dy = d.cy - y }
            end
        end
    end
end

function Rover.update(dt)
    if fase ~= "operando" then return end

    local geral = Rovers.geral()

    -- Movimento (setas ou WASD); a água só é atravessada com navegação aquática
    local dx, dy = 0, 0
    if love.keyboard.isDown("left") or love.keyboard.isDown("a") then dx = dx - 1 end
    if love.keyboard.isDown("right") or love.keyboard.isDown("d") then dx = dx + 1 end
    if love.keyboard.isDown("up") or love.keyboard.isDown("w") then dy = dy - 1 end
    if love.keyboard.isDown("down") or love.keyboard.isDown("s") then dy = dy + 1 end

    local movendo = dx ~= 0 or dy ~= 0
    if movendo then
        local tamanho = math.sqrt(dx * dx + dy * dy)
        dx, dy = dx / tamanho, dy / tamanho

        local velocidade = stats.velocidade
        if Surface.naAgua(sup, x, y) then
            velocidade = velocidade * geral.velocidadeNaAgua
        end

        local novoX = x + dx * velocidade * dt
        if not Surface.bloqueado(sup, novoX, y, stats.aquatico) then x = novoX end
        local novoY = y + dy * velocidade * dt
        if not Surface.bloqueado(sup, x, novoY, stats.aquatico) then y = novoY end

        angulo = atan2(dy, dx)
    end

    -- Perfuração: gasta broca e bateria; a cada unidade extraída vai para a carga
    perfurando = false
    if love.keyboard.isDown("space") then
        if estado.broca <= 0 then
            mostrar("Broca quebrada! Troque-a na garagem.")
        elseif cargaTotal >= stats.capacidade then
            mostrar("Carga cheia! Puxe o rover de volta [R].")
        else
            local deposito = depositoAoAlcance()
            if deposito then
                perfurando = true
                local minerio = Surface.getMinerio(deposito.minerio)

                if deposito ~= depositoAnterior then
                    progresso = 0
                    depositoAnterior = deposito
                end

                progresso = progresso + dt * (stats.potenciaMandril / 10)
                estado.broca = math.max(0, estado.broca - geral.desgasteBrocaPorSegundo * minerio.dureza * dt)

                local necessario = geral.segundosPorUnidade * minerio.dureza
                if progresso >= necessario then
                    progresso = progresso - necessario
                    deposito.restante = deposito.restante - 1
                    carga[deposito.minerio] = (carga[deposito.minerio] or 0) + 1
                    cargaTotal = cargaTotal + 1
                    mostrar("+1 " .. minerio.nome)
                end
            else
                mostrar("Nenhum minério ao alcance do mandril.")
            end
        end
    end
    if not perfurando then
        progresso = 0
        depositoAnterior = nil
    end

    -- Bateria
    local consumo = geral.consumoBateria
    local taxa = consumo.parado
    if perfurando then taxa = consumo.perfurando elseif movendo then taxa = consumo.andando end
    bateria = bateria - taxa * dt
    if bateria <= 0 then
        bateria = 0
        recolher(true)
        return
    end

    atualizarSinal()

    camX = math.max(0, math.min(x - love.graphics.getWidth() / 2, sup.largura * TILE - love.graphics.getWidth()))
    camY = math.max(0, math.min(y - love.graphics.getHeight() / 2, sup.altura * TILE - love.graphics.getHeight()))

    if mensagemTimer > 0 then
        mensagemTimer = mensagemTimer - dt
        if mensagemTimer <= 0 then mensagem = "" end
    end
end

function Rover.keypressed(key)
    if fase == "operando" then
        if key == "r" or key == "escape" then
            recolher(false)
        end
    elseif fase == "resumo" then
        if key == "return" or key == "kpenter" or key == "escape" then
            SceneManager.switch("gameplay")
        end
    end
end

-- Desenho --------------------------------------------------------------------------

local function barra(rotulo, valor, maximo, px, py, largura, cor)
    local proporcao = maximo > 0 and math.max(0, math.min(1, valor / maximo)) or 0
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(rotulo, px, py)
    love.graphics.setColor(0.25, 0.25, 0.25)
    love.graphics.rectangle("fill", px + 80, py + 2, largura, 12)
    love.graphics.setColor(cor)
    love.graphics.rectangle("fill", px + 80, py + 2, largura * proporcao, 12)
    love.graphics.setColor(1, 1, 1)
    love.graphics.rectangle("line", px + 80, py + 2, largura, 12)
end

-- Direção do depósito mais próximo (8 sentidos)
local function nomeDirecao(dx, dy)
    local passo = math.floor((atan2(dy, dx) / (math.pi / 4)) + 0.5) % 8
    return ({ "L", "SE", "S", "SO", "O", "NO", "N", "NE" })[passo + 1]
end

local function desenharResumo()
    local meioX = love.graphics.getWidth() / 2
    love.graphics.clear(0.02, 0.03, 0.06)

    love.graphics.setColor(0, 1, 0)
    love.graphics.print("=== ROVER " .. stats.nome .. " RECOLHIDO ===", meioX - 140, 150)

    local linha = 190
    if resumo.emergencia then
        love.graphics.setColor(1, 0.4, 0.3)
        love.graphics.print("Bateria esgotada! Resgate de emergência: parte da carga foi perdida.", meioX - 240, linha)
        linha = linha + 30
    end

    love.graphics.setColor(1, 1, 1)
    if #resumo.itens == 0 then
        love.graphics.print("Nenhum minério trazido.", meioX - 90, linha)
    else
        for _, item in ipairs(resumo.itens) do
            local minerio = Surface.getMinerio(item.id)
            love.graphics.print((minerio and minerio.nome or item.id) .. " x" .. item.qtd, meioX - 90, linha)
            linha = linha + 24
        end
    end
    if resumo.perdidos > 0 then
        love.graphics.setColor(1, 0.4, 0.3)
        love.graphics.print("Perdidos no resgate: " .. resumo.perdidos, meioX - 90, linha + 6)
    end

    love.graphics.setColor(0.7, 0.7, 0.7)
    love.graphics.print("Venda os minérios na garagem (aba INVENTARIO).   [ENTER] Voltar à nave", meioX - 250, linha + 50)
end

function Rover.draw()
    if fase == "resumo" then
        desenharResumo()
        return
    end

    local larguraTela = love.graphics.getWidth()
    local alturaTela = love.graphics.getHeight()
    love.graphics.clear(0.05, 0.05, 0.1)

    love.graphics.push()
    love.graphics.translate(-camX, -camY)

    -- Terreno visível
    local x1 = math.max(1, math.floor(camX / TILE) + 1)
    local x2 = math.min(sup.largura, math.floor((camX + larguraTela) / TILE) + 1)
    local y1 = math.max(1, math.floor(camY / TILE) + 1)
    local y2 = math.min(sup.altura, math.floor((camY + alturaTela) / TILE) + 1)
    for ty = y1, y2 do
        for tx = x1, x2 do
            local cor = sup.cores[ty][tx]
            love.graphics.setColor(cor[1], cor[2], cor[3])
            love.graphics.rectangle("fill", (tx - 1) * TILE, (ty - 1) * TILE, TILE, TILE)
        end
    end

    -- Depósitos aparecem só dentro do alcance do sensor
    for _, d in ipairs(sup.depositos) do
        if d.restante > 0 then
            local dist = math.sqrt((d.cx - x) ^ 2 + (d.cy - y) ^ 2)
            if dist <= stats.alcanceSensor then
                local minerio = Surface.getMinerio(d.minerio)
                love.graphics.setColor(minerio.cor[1], minerio.cor[2], minerio.cor[3], 0.9)
                love.graphics.rectangle("fill", (d.x - 1) * TILE + 2, (d.y - 1) * TILE + 2, TILE - 4, TILE - 4)
                love.graphics.setColor(1, 1, 1, 0.8)
                love.graphics.circle("line", d.cx, d.cy, TILE * 0.6)
            end
        end
    end

    -- Feixe do mandril
    if perfurando and depositoAnterior then
        love.graphics.setColor(1, 0.8, 0.2)
        love.graphics.line(x, y, depositoAnterior.cx, depositoAnterior.cy)
    end

    -- Rover
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.rotate(angulo)
    love.graphics.setColor(shape.color)
    for _, poligono in ipairs(shape.body) do
        love.graphics.polygon("line", poligono)
    end
    love.graphics.pop()

    love.graphics.pop()

    -- HUD
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", 10, 10, 330, 168)

    barra("Bateria", bateria, stats.autonomia, 20, 18, 200,
        bateria / stats.autonomia > 0.3 and { 0.2, 0.9, 0.3 } or { 1, 0.3, 0.2 })
    barra("Broca", estado.broca, stats.vidaBroca, 20, 40, 200, { 1, 0.7, 0.2 })
    barra("Casco", estado.casco, stats.vidaUtil, 20, 62, 200, { 0.3, 0.6, 1 })

    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Carga: " .. cargaTotal .. "/" .. stats.capacidade, 20, 88)
    local linha = 108
    local ids = {}
    for id in pairs(carga) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local minerio = Surface.getMinerio(id)
        love.graphics.print("  " .. (minerio and minerio.nome or id) .. " x" .. carga[id], 20, linha)
        linha = linha + 16
    end

    if sinal then
        love.graphics.setColor(1, 0.9, 0.4)
        love.graphics.print(string.format("Sinal mineral: %d px (%s)", sinal.dist, nomeDirecao(sinal.dx, sinal.dy)), 20, 160)
    else
        love.graphics.setColor(0.7, 0.7, 0.7)
        love.graphics.print("Nenhum depósito restante.", 20, 160)
    end

    love.graphics.setColor(0, 1, 0)
    love.graphics.print("Setas/WASD: Mover | ESPAÇO: Perfurar | [R]: Puxar o rover de volta", 20, alturaTela - 30)

    if mensagem ~= "" then
        love.graphics.setColor(1, 1, 0)
        love.graphics.print(mensagem, 20, alturaTela - 55)
    end
end

return Rover
