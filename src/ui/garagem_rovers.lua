-- Abas da garagem dedicadas aos rovers: ROVERS (equipar, comprar, consertar, trocar broca)
-- e MELHORIAS (aprimoramentos do rover equipado).
-- Cada aba tem: nome, enter(retomar), draw(x, y, w) e keypressed(key, aviso).
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local Rovers = require("src.entities.rovers")
local Ships = require("src.entities.ships")
local Economy = require("src.systems.economy")

local GaragemRovers = {}

-- Paleta (mesma da garagem)
local COR_BORDA = {0, 1, 0}
local COR_BORDA_SUAVE = {0, 0.5, 0.2}
local COR_TEXTO = {1, 1, 1}
local COR_EQUIPADA = {0.3, 0.8, 1}
local COR_BLOQUEADA = {0.8, 0.3, 0.3}
local COR_INATIVA = {0.45, 0.45, 0.45}
local COR_BARRA_FUNDO = {0.2, 0.2, 0.2}

local PREVIEW_SCALE = 6
local ROW_H = 52

-- Funções auxiliares ------------------------------------------------------------

local function barra(rotulo, valor, maximo, texto, x, y, cor)
    local proporcao = maximo > 0 and math.max(0, math.min(1, valor / maximo)) or 0
    love.graphics.setColor(COR_TEXTO)
    love.graphics.print(rotulo, x, y)
    love.graphics.setColor(COR_BARRA_FUNDO)
    love.graphics.rectangle("fill", x + 170, y + 3, 220, 12)
    love.graphics.setColor(cor)
    love.graphics.rectangle("fill", x + 170, y + 3, 220 * proporcao, 12)
    love.graphics.setColor(COR_TEXTO)
    love.graphics.print(texto, x + 405, y)
end

local function desenharPreview(rover, x, y, w, h, desbloqueado)
    local forma = Ships.buildShape(rover, PREVIEW_SCALE)

    love.graphics.setColor(COR_BORDA_SUAVE)
    love.graphics.rectangle("line", x, y, w, h)
    love.graphics.setColor(COR_TEXTO)
    love.graphics.print(rover.nome, x + 10, y + 8)

    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.setColor(desbloqueado and forma.color or COR_INATIVA)
    for _, poligono in ipairs(forma.body) do
        love.graphics.polygon("line", poligono)
    end
    love.graphics.pop()
end

-- ========================================================================
-- ABA: ROVERS
-- ========================================================================

local Aba = { nome = "ROVERS" }
local selecionado = 1
local maximos = {}

local ATRIBUTOS = {
    { campo = "velocidade",      rotulo = "Velocidade",       cor = {0.2, 0.8, 0.3}, fmt = "%d" },
    { campo = "potenciaMandril", rotulo = "Potência mandril", cor = {1, 0.7, 0.2},   fmt = "%.1f" },
    { campo = "autonomia",       rotulo = "Autonomia (s)",    cor = {0.3, 0.8, 1},   fmt = "%d" },
    { campo = "capacidade",      rotulo = "Capacidade",       cor = {0.8, 0.5, 1},   fmt = "%d" },
    { campo = "alcanceSensor",   rotulo = "Sensor (px)",      cor = {0.9, 0.9, 0.3}, fmt = "%d" },
}

local function statusDoRover(rover)
    local data = Session.data
    local desbloqueado = Rovers.isUnlocked(data, rover.nome)

    if desbloqueado and Rovers.isDestroyed(data, rover.nome) then
        local preco = rover.preco_reposicao or rover.preco
        return "PERDIDO" .. (preco and (" - reposição $" .. preco) or ""), COR_BLOQUEADA
    elseif rover.nome == data.roverModel then
        return "EQUIPADO", COR_EQUIPADA
    elseif desbloqueado then
        return "DESBLOQUEADO", COR_BORDA
    elseif rover.preco then
        return "BLOQUEADO - $" .. rover.preco, COR_BLOQUEADA
    end
    return "BLOQUEADO", COR_BLOQUEADA
end

function Aba.enter(retomar)
    maximos = {}
    for _, attr in ipairs(ATRIBUTOS) do
        local maior = 0
        for _, rover in ipairs(Rovers.list()) do
            maior = math.max(maior, Rovers.stats(Session.data, rover.nome)[attr.campo])
        end
        maximos[attr.campo] = maior
    end

    if not retomar then
        selecionado = 1
        for i, rover in ipairs(Rovers.list()) do
            if rover.nome == Session.data.roverModel then
                selecionado = i
            end
        end
    end
end

function Aba.draw(x, y, w)
    local data = Session.data
    local lista = Rovers.list()
    local listaW = 270

    -- Lista de rovers (esquerda)
    for i, rover in ipairs(lista) do
        local linhaY = y + (i - 1) * ROW_H
        local texto, cor = statusDoRover(rover)
        local bloqueado = not Rovers.isUnlocked(data, rover.nome)

        if i == selecionado then
            love.graphics.setColor(0, 1, 0, 0.15)
            love.graphics.rectangle("fill", x, linhaY, listaW, ROW_H - 6)
            love.graphics.setColor(COR_BORDA)
            love.graphics.rectangle("line", x, linhaY, listaW, ROW_H - 6)
        end

        love.graphics.setColor(bloqueado and COR_INATIVA or COR_TEXTO)
        love.graphics.print(rover.nome, x + 10, linhaY + 6)
        love.graphics.setColor(cor)
        love.graphics.print(texto, x + 10, linhaY + 24)
    end

    -- Detalhes do rover selecionado (direita)
    local rover = lista[selecionado]
    local desbloqueado = Rovers.isUnlocked(data, rover.nome)
    local painelX = x + listaW + 30
    local painelW = w - listaW - 30

    desenharPreview(rover, painelX, y, painelW, 130, desbloqueado)

    love.graphics.setColor(COR_TEXTO)
    love.graphics.printf(rover.descricao or "", painelX, y + 138, painelW, "left")

    local stats = Rovers.stats(data, rover.nome)
    for i, attr in ipairs(ATRIBUTOS) do
        barra(attr.rotulo, stats[attr.campo], maximos[attr.campo], string.format(attr.fmt, stats[attr.campo]),
            painelX, y + 180 + (i - 1) * 24, attr.cor)
    end

    -- Estado do rover (só para os desbloqueados)
    local baseY = y + 180 + #ATRIBUTOS * 24 + 12
    if desbloqueado then
        local estado = Rovers.ensureState(data, rover.nome)
        barra("Casco", estado.casco, stats.vidaUtil, math.floor(estado.casco) .. "/" .. stats.vidaUtil, painelX, baseY, {0.3, 0.6, 1})
        barra("Broca", estado.broca, stats.vidaBroca, math.floor(estado.broca) .. "/" .. stats.vidaBroca, painelX, baseY + 24, {1, 0.7, 0.2})

        love.graphics.setColor(COR_TEXTO)
        love.graphics.print(string.format("Pousos de emergência: %d/%d | Escudo térmico: nv %d | Aquático: %s",
            estado.tentativas, stats.tentativasMax, stats.escudoTermico, stats.aquatico and "sim" or "não"),
            painelX, baseY + 52)
    else
        love.graphics.setColor(COR_BLOQUEADA)
        love.graphics.print(rover.requisito or "Bloqueado.", painelX, baseY)
    end

    love.graphics.setColor(COR_BORDA)
    love.graphics.print("[ENTER] Equipar/Comprar | [C] Consertar casco | [B] Trocar broca ($" .. Rovers.geral().custoBroca .. ")",
        painelX, baseY + 82)
end

function Aba.keypressed(key, aviso)
    local data = Session.data
    local lista = Rovers.list()
    local rover = lista[selecionado]

    if key == "up" then
        selecionado = (selecionado - 2) % #lista + 1
    elseif key == "down" then
        selecionado = selecionado % #lista + 1

    elseif key == "return" or key == "kpenter" then
        local desbloqueado = Rovers.isUnlocked(data, rover.nome)
        if desbloqueado and not Rovers.isDestroyed(data, rover.nome) then
            if rover.nome == data.roverModel then
                aviso("Este rover já está equipado.")
            else
                data.roverModel = rover.nome
                Rovers.ensureState(data, rover.nome)
                Session.save()
                aviso(rover.nome .. " equipado!")
            end
        else
            -- Bloqueado: compra. Perdido: compra uma reposição.
            local ok, msg = Economy.buyRover(Session, rover)
            aviso(msg)
            if ok then Session.save() end
        end

    elseif key == "c" then
        if not Rovers.isUnlocked(data, rover.nome) or Rovers.isDestroyed(data, rover.nome) then
            aviso("Este rover não está disponível para conserto.")
        else
            local estado = Rovers.ensureState(data, rover.nome)
            local stats = Rovers.stats(data, rover.nome)
            if estado.casco >= stats.vidaUtil then
                aviso("O casco está intacto.")
            elseif data.money < Rovers.geral().custoReparoPorPonto then
                aviso("Créditos insuficientes para o conserto.")
            else
                SceneManager.switch("reparo", rover.nome)
            end
        end

    elseif key == "b" then
        if not Rovers.isUnlocked(data, rover.nome) then
            aviso("Rover bloqueado.")
        else
            local ok, msg = Economy.replaceDrill(Session, rover.nome)
            aviso(msg)
            if ok then Session.save() end
        end
    end
end

GaragemRovers.rovers = Aba

-- ========================================================================
-- ABA: MELHORIAS (rover equipado)
-- ========================================================================

local Melhorias = { nome = "MELHORIAS" }
local melhoriaSel = 1

function Melhorias.enter(retomar)
    if not retomar then
        melhoriaSel = 1
    end
end

function Melhorias.draw(x, y, w)
    local data = Session.data
    local nome = data.roverModel
    local estado = Rovers.ensureState(data, nome)
    local lista = Rovers.melhorias()

    love.graphics.setColor(COR_TEXTO)
    love.graphics.print("Rover equipado: " .. nome .. (estado.destruido and "  (PERDIDO)" or ""), x, y)

    -- Lista de melhorias (esquerda)
    local listaW = 520
    for i, m in ipairs(lista) do
        local linhaY = y + 30 + (i - 1) * ROW_H
        local nivel = estado.melhorias[m.id] or 0
        local maximo = nivel >= m.max

        if i == melhoriaSel then
            love.graphics.setColor(0, 1, 0, 0.15)
            love.graphics.rectangle("fill", x, linhaY, listaW, ROW_H - 6)
            love.graphics.setColor(COR_BORDA)
            love.graphics.rectangle("line", x, linhaY, listaW, ROW_H - 6)
        end

        love.graphics.setColor(COR_TEXTO)
        love.graphics.print(m.nome .. "  [" .. string.rep("#", nivel) .. string.rep("-", m.max - nivel) .. "]", x + 10, linhaY + 6)

        love.graphics.setColor(COR_INATIVA)
        love.graphics.print(m.descricao, x + 10, linhaY + 26)

        love.graphics.setColor(maximo and COR_EQUIPADA or COR_BORDA)
        local custo = maximo and "MÁXIMO" or ("$" .. m.custos[nivel + 1])
        love.graphics.print(custo, x + listaW - 80, linhaY + 6)
    end

    -- Atributos atuais (direita)
    local painelX = x + listaW + 30
    local stats = Rovers.stats(data, nome)
    love.graphics.setColor(COR_BORDA)
    love.graphics.print("--- ATRIBUTOS ATUAIS ---", painelX, y + 30)
    love.graphics.setColor(COR_TEXTO)
    local linhas = {
        string.format("Velocidade: %d", stats.velocidade),
        string.format("Mandril: %.1f", stats.potenciaMandril),
        string.format("Autonomia: %d s", stats.autonomia),
        "Escudo térmico: nível " .. stats.escudoTermico,
        "Navegação aquática: " .. (stats.aquatico and "sim" or "não"),
    }
    for i, linha in ipairs(linhas) do
        love.graphics.print(linha, painelX, y + 30 + i * 24)
    end

    love.graphics.setColor(COR_BORDA)
    love.graphics.print("[ENTER] Comprar próximo nível", x, y + 30 + #lista * ROW_H + 10)
end

function Melhorias.keypressed(key, aviso)
    local lista = Rovers.melhorias()

    if key == "up" then
        melhoriaSel = (melhoriaSel - 2) % #lista + 1
    elseif key == "down" then
        melhoriaSel = melhoriaSel % #lista + 1
    elseif key == "return" or key == "kpenter" then
        local ok, msg = Economy.buyUpgrade(Session, Session.data.roverModel, lista[melhoriaSel])
        aviso(msg)
        if ok then Session.save() end
    end
end

GaragemRovers.melhorias = Melhorias

return GaragemRovers
