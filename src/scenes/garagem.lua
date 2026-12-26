-- Cena: Garagem (central da nave: trocar de nave, inventário, melhorias e rovers)
-- Estilo do mapa: fundo preto e bordas verdes. Abas trocadas com as setas esquerda/direita.
local Config = require("src.config")
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local Player = require("src.entities.player")
local Ships = require("src.entities.ships")
local Economy = require("src.systems.economy")
local Surface = require("src.world.surface")
local GaragemRovers = require("src.ui.garagem_rovers")

local Garagem = {}

-- Paleta própria da garagem
local COR_BORDA = {0, 1, 0}
local COR_BORDA_SUAVE = {0, 0.5, 0.2}
local COR_TEXTO = {1, 1, 1}
local COR_EQUIPADA = {0.3, 0.8, 1}
local COR_BLOQUEADA = {0.8, 0.3, 0.3}
local COR_INATIVA = {0.45, 0.45, 0.45}
local COR_BARRA_FUNDO = {0.2, 0.2, 0.2}
local COR_AVISO = {1, 1, 0}

local PREVIEW_SCALE = 6   -- A nave é desenhada 6x maior que no jogo
local ROW_H = 52          -- Altura de cada linha da lista de naves

-- Atributos mostrados ao lado da nave (campo do naves.json, rótulo e cor da barra)
local ATRIBUTOS = {
    { campo = "aceleracao",             rotulo = "Aceleração",       cor = {0.2, 0.8, 0.3} },
    { campo = "velocidade_max",         rotulo = "Velocidade máx.",  cor = {0.2, 0.8, 0.3} },
    { campo = "velocidade_rotacao",     rotulo = "Rotação",          cor = {0.2, 0.8, 0.3} },
    { campo = "tanque",                 rotulo = "Tanque",           cor = {1, 0.5, 0} },
    { campo = "coeficiente_de_consumo", rotulo = "Consumo (por s)",  cor = {0.9, 0.3, 0.3} },
    { campo = "vida",                   rotulo = "Casco",            cor = {0.3, 0.6, 1} },
    { campo = "escudo",                 rotulo = "Escudo",           cor = {0.3, 0.8, 1} },
}

local ROTULOS_ITENS = {
    fuel = "Combustível (reserva)",
    scrap = "Sucata",
}

-- Estado exclusivo desta cena
local abaAtual = 1
local selecionada = 1
local titulo = "GARAGEM"
local mensagem = ""
local mensagemTimer = 0
local maximos = {}     -- Maior valor de cada atributo entre todas as naves (escala das barras)
local formas = {}      -- Cache do desenho de cada nave

local function mostrarMensagem(texto)
    mensagem = texto
    mensagemTimer = Config.ui.messageDuration
end

local function calcularMaximos()
    maximos = {}
    for _, attr in ipairs(ATRIBUTOS) do
        local maior = 0
        for _, nave in ipairs(Ships.list()) do
            maior = math.max(maior, Ships.stat(nave, attr.campo))
        end
        maximos[attr.campo] = maior
    end
end

local function getForma(nave)
    if not formas[nave.nome] then
        formas[nave.nome] = Ships.buildShape(nave, PREVIEW_SCALE)
    end
    return formas[nave.nome]
end

-- Texto e cor do estado de uma nave na lista
local function statusDaNave(nave)
    if nave.nome == Session.data.shipModel then
        return "EQUIPADA", COR_EQUIPADA
    elseif Session.isShipUnlocked(nave.nome) then
        return "DESBLOQUEADA", COR_BORDA
    elseif nave.preco then
        return "BLOQUEADA - $" .. nave.preco, COR_BLOQUEADA
    end
    return "BLOQUEADA", COR_BLOQUEADA
end

-- Equipar, comprar ou avisar o motivo do bloqueio
local function acaoNave(nave)
    local data = Session.data

    if nave.nome == data.shipModel then
        mostrarMensagem("Esta nave já está equipada.")
    elseif Session.isShipUnlocked(nave.nome) then
        data.shipModel = nave.nome
        Player.setShip(nave.nome, true)
        Session.save()
        mostrarMensagem(nave.nome .. " equipada!")
    else
        local ok, msg = Economy.buyShip(Session, nave)
        mostrarMensagem(msg)
        if ok then
            Session.save()
        end
    end
end

-- Abas ---------------------------------------------------------------------

local function desenharPreview(nave, x, y, w, h)
    local desbloqueada = Session.isShipUnlocked(nave.nome)
    local forma = getForma(nave)

    love.graphics.setColor(COR_BORDA_SUAVE)
    love.graphics.rectangle("line", x, y, w, h)

    love.graphics.setColor(COR_TEXTO)
    love.graphics.print(nave.nome, x + 10, y + 8)

    local texto, cor = statusDaNave(nave)
    love.graphics.setColor(cor)
    love.graphics.print(texto, x + 10, y + h - 24)

    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)

    love.graphics.setColor(desbloqueada and forma.color or COR_INATIVA)
    for _, poligono in ipairs(forma.body) do
        love.graphics.polygon("line", poligono)
    end

    if desbloqueada then
        love.graphics.setColor(forma.flameColor)
        for _, poligono in ipairs(forma.flame) do
            love.graphics.polygon("line", poligono)
        end
    end
    love.graphics.pop()
end

local function desenharAtributos(nave, x, y)
    for i, attr in ipairs(ATRIBUTOS) do
        local linhaY = y + (i - 1) * 26
        local valor = Ships.stat(nave, attr.campo)
        local maximo = maximos[attr.campo]
        local proporcao = maximo > 0 and valor / maximo or 0

        love.graphics.setColor(COR_TEXTO)
        love.graphics.print(attr.rotulo, x, linhaY)

        love.graphics.setColor(COR_BARRA_FUNDO)
        love.graphics.rectangle("fill", x + 170, linhaY + 3, 220, 12)
        love.graphics.setColor(attr.cor)
        love.graphics.rectangle("fill", x + 170, linhaY + 3, 220 * proporcao, 12)

        love.graphics.setColor(COR_TEXTO)
        love.graphics.print(string.format("%g", valor), x + 405, linhaY)
    end

    local linhaY = y + #ATRIBUTOS * 26
    love.graphics.setColor(COR_TEXTO)
    love.graphics.print("Armas", x, linhaY)
    love.graphics.print(Ships.stat(nave, "armas") and "Sim" or "Não", x + 170, linhaY)
end

local function desenharAbaNaves(x, y, w)
    local naves = Ships.list()
    local listaW = 270

    -- Lista de naves (esquerda)
    for i, nave in ipairs(naves) do
        local linhaY = y + (i - 1) * ROW_H
        local texto, cor = statusDaNave(nave)
        local bloqueada = not Session.isShipUnlocked(nave.nome)

        if i == selecionada then
            love.graphics.setColor(0, 1, 0, 0.15)
            love.graphics.rectangle("fill", x, linhaY, listaW, ROW_H - 6)
            love.graphics.setColor(COR_BORDA)
            love.graphics.rectangle("line", x, linhaY, listaW, ROW_H - 6)
        end

        love.graphics.setColor(bloqueada and COR_INATIVA or COR_TEXTO)
        love.graphics.print(nave.nome, x + 10, linhaY + 6)
        love.graphics.setColor(cor)
        love.graphics.print(texto, x + 10, linhaY + 24)
    end

    -- Detalhes da nave selecionada (direita)
    local nave = naves[selecionada]
    local painelX = x + listaW + 30
    local painelW = w - listaW - 30

    desenharPreview(nave, painelX, y, painelW, 190)

    love.graphics.setColor(COR_TEXTO)
    love.graphics.printf(nave.descricao or "", painelX, y + 200, painelW, "left")

    desenharAtributos(nave, painelX, y + 245)
end

local function desenharAbaInventario(x, y, w)
    local data = Session.data
    local linhas = {
        "Créditos: $" .. data.money,
        "Pontuação: " .. data.score,
        "Nave equipada: " .. data.shipModel,
        "Rover equipado: " .. data.roverModel,
        "Corpos explorados: " .. #data.exploredBodies,
    }

    love.graphics.setColor(COR_TEXTO)
    for i, texto in ipairs(linhas) do
        love.graphics.print(texto, x, y + (i - 1) * 24)
    end

    local linhaY = y + #linhas * 24 + 20
    love.graphics.setColor(COR_BORDA)
    love.graphics.print("--- ITENS ---", x, linhaY)

    local chaves = {}
    for chave in pairs(data.inventory or {}) do
        chaves[#chaves + 1] = chave
    end
    table.sort(chaves)

    love.graphics.setColor(COR_TEXTO)
    for i, chave in ipairs(chaves) do
        local rotulo = ROTULOS_ITENS[chave] or chave
        love.graphics.print(rotulo .. ": " .. tostring(data.inventory[chave]), x, linhaY + i * 24)
    end

    -- Minérios trazidos pelo rover (coluna da direita)
    local colunaX = x + 420
    love.graphics.setColor(COR_BORDA)
    love.graphics.print("--- MINÉRIOS ---", colunaX, y)

    local ids = {}
    for id in pairs(data.minerios) do
        ids[#ids + 1] = id
    end
    table.sort(ids)

    local total = 0
    love.graphics.setColor(COR_TEXTO)
    if #ids == 0 then
        love.graphics.setColor(COR_INATIVA)
        love.graphics.print("Nenhum minério no porão.", colunaX, y + 24)
    end
    for i, id in ipairs(ids) do
        local minerio = Surface.getMinerio(id)
        local valor = (minerio and minerio.valor or 0) * data.minerios[id]
        total = total + valor
        love.graphics.print((minerio and minerio.nome or id) .. " x" .. data.minerios[id] .. "  ($" .. valor .. ")", colunaX, y + i * 24)
    end

    if #ids > 0 then
        love.graphics.setColor(COR_BORDA)
        love.graphics.print("Total: $" .. total .. " | [V] Vender todos os minérios", colunaX, y + (#ids + 1) * 24 + 10)
    end
end

local function teclasInventario(key, aviso)
    if key == "v" then
        local ok, msg = Economy.sellOres(Session)
        aviso(msg)
        if ok then
            Session.save()
        end
    end
end

local function teclasNaves(key)
    local naves = Ships.list()
    if key == "up" then
        selecionada = (selecionada - 2) % #naves + 1
    elseif key == "down" then
        selecionada = selecionada % #naves + 1
    elseif key == "return" or key == "kpenter" then
        acaoNave(naves[selecionada])
    end
end

local ABAS = {
    { nome = "NAVES",      draw = desenharAbaNaves,      keypressed = teclasNaves },
    { nome = "INVENTARIO", draw = desenharAbaInventario, keypressed = teclasInventario },
    GaragemRovers.melhorias,
    GaragemRovers.rovers,
}

local function desenharAbas(x, y)
    local fonte = love.graphics.getFont()
    local cursor = x

    for i, aba in ipairs(ABAS) do
        local texto = (i == abaAtual) and ("[ " .. aba.nome .. " ]") or aba.nome
        love.graphics.setColor(i == abaAtual and COR_BORDA or COR_INATIVA)
        love.graphics.print(texto, cursor, y)
        cursor = cursor + fonte:getWidth(texto) + 30
    end
end

-- Callbacks da cena ----------------------------------------------------------

-- local: planeta ou estação onde fica a garagem (só para mostrar o nome)
-- local_: planeta, estação ou estrutura onde fica a garagem (só para mostrar o nome)
-- retomar: true ao voltar de outra tela (ex: conserto), mantendo aba e seleção
function Garagem.enter(local_, retomar)
    Player.vx, Player.vy = 0, 0   -- Nave atracada
    calcularMaximos()

    if not retomar then
        titulo = "GARAGEM" .. (local_ and (" - " .. string.upper(local_.name)) or "")
        abaAtual = 1
        mensagem = ""
        mensagemTimer = 0

        -- Já abre com a nave equipada selecionada
        selecionada = 1
        for i, nave in ipairs(Ships.list()) do
            if nave.nome == Session.data.shipModel then
                selecionada = i
            end
        end
    end

    for _, aba in ipairs(ABAS) do
        if aba.enter then
            aba.enter(retomar)
        end
    end
end

function Garagem.update(dt)
    if mensagemTimer > 0 then
        mensagemTimer = mensagemTimer - dt
        if mensagemTimer <= 0 then
            mensagem = ""
        end
    end
end

function Garagem.draw()
    local screenW = love.graphics.getWidth()
    local screenH = love.graphics.getHeight()

    -- Moldura (mesmo estilo do mapa)
    love.graphics.setColor(0, 0, 0, 0.9)
    love.graphics.rectangle("fill", 50, 50, screenW - 100, screenH - 100)
    love.graphics.setColor(COR_BORDA)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", 50, 50, screenW - 100, screenH - 100)

    -- Cabeçalho
    love.graphics.print("=== " .. titulo .. " ===", 70, 70)
    local creditos = "Créditos: $" .. Session.data.money
    love.graphics.print(creditos, screenW - 70 - love.graphics.getFont():getWidth(creditos), 70)

    desenharAbas(70, 100)
    love.graphics.line(70, 125, screenW - 70, 125)

    -- Conteúdo da aba atual
    ABAS[abaAtual].draw(70, 140, screenW - 140)

    -- Mensagem e instruções
    if mensagem ~= "" then
        love.graphics.setColor(COR_AVISO)
        love.graphics.print(mensagem, 70, screenH - 105)
    end
    love.graphics.setColor(COR_BORDA)
    love.graphics.print("Cima/Baixo: Selecionar | Esq/Dir: Trocar aba | [ENTER]: Equipar/Comprar | [ESC]: Sair da Garagem", 70, screenH - 75)

    love.graphics.setLineWidth(1)
end

function Garagem.keypressed(key)
    if key == "escape" then
        SceneManager.switch("gameplay")
    elseif key == "left" then
        abaAtual = (abaAtual - 2) % #ABAS + 1
    elseif key == "right" then
        abaAtual = abaAtual % #ABAS + 1
    elseif ABAS[abaAtual].keypressed then
        ABAS[abaAtual].keypressed(key, mostrarMensagem)
    end
end

return Garagem
