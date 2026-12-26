-- Cena: Descida/ancoragem do rover (quick time event com as setas do teclado)
-- Acertar toda a sequência = pouso perfeito. Poucos erros (tolerância do rover) = pouso duro (casco danificado).
-- Erros demais = falha: o rover perde casco e UMA tentativa; sem tentativas ele é perdido para sempre.
-- Números (tamanho da sequência, tempo, danos): assets/data/rovers.json ("geral")
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local Rovers = require("src.entities.rovers")
local Surface = require("src.world.surface")

local Pouso = {}

-- Ângulo de cada seta (a seta base aponta para cima)
local ANGULOS = { up = 0, right = math.pi / 2, down = math.pi, left = -math.pi / 2 }
local ORDEM = { "up", "down", "left", "right" }

local alvo, stats, nomeRover, condicoes
local fase = "contagem"      -- "contagem" -> "qte" -> "resultado"
local tempo = 0              -- contagem regressiva ou tempo restante da seta atual
local limite = 1             -- tempo máximo por seta
local sequencia = {}
local passos = {}            -- "ok" ou "erro" para cada seta já respondida
local indice = 1
local erros = 0
local resultado = nil

function Pouso.enter(a)
    alvo = a
    local data = Session.data
    nomeRover = data.roverModel
    stats = Rovers.stats(data, nomeRover)
    condicoes = Surface.getCondicoes(alvo.type)

    -- Quanto maior a gravidade, mais setas e menos tempo para cada uma
    local cfg = Rovers.geral().qte
    local quantidade = math.min(10, cfg.base + math.floor(condicoes.gravidade * cfg.porGravidade))
    limite = math.max(cfg.tempoMinimo, cfg.tempoBase - condicoes.gravidade * cfg.tempoPorGravidade)

    -- love.math.random: o math.random é reiniciado pelo gerador de mundo e repetiria as sequências
    sequencia = {}
    for i = 1, quantidade do
        sequencia[i] = ORDEM[love.math.random(1, #ORDEM)]
    end

    passos = {}
    indice = 1
    erros = 0
    resultado = nil
    fase = "contagem"
    tempo = cfg.contagem
end

local function finalizar()
    local tipo
    if erros == 0 then
        tipo = "perfeito"
    elseif erros <= stats.tolerancia then
        tipo = "duro"
    else
        tipo = "falha"
    end

    local info = Rovers.registrarPouso(Session.data, nomeRover, tipo)
    Session.save()

    resultado = {
        tipo = tipo,
        pousou = tipo ~= "falha" and not info.destruido,
        dano = info.dano,
        destruido = info.destruido,
        tentativas = info.tentativas,
    }
    fase = "resultado"
end

local function registrar(acertou)
    passos[indice] = acertou and "ok" or "erro"
    if not acertou then
        erros = erros + 1
    end

    indice = indice + 1
    if indice > #sequencia then
        finalizar()
    else
        tempo = limite
    end
end

function Pouso.update(dt)
    if fase == "contagem" then
        tempo = tempo - dt
        if tempo <= 0 then
            fase = "qte"
            tempo = limite
        end
    elseif fase == "qte" then
        tempo = tempo - dt
        if tempo <= 0 then
            registrar(false)   -- Tempo esgotado conta como erro
        end
    end
end

function Pouso.keypressed(key)
    if fase == "contagem" then
        if key == "escape" then
            SceneManager.switch("scanner", alvo)   -- Cancelar antes de começar não custa nada
        end
    elseif fase == "qte" then
        if ANGULOS[key] then
            registrar(key == sequencia[indice])
        end
    elseif fase == "resultado" then
        if key == "return" or key == "kpenter" or key == "escape" then
            if resultado.pousou then
                SceneManager.switch("rover", alvo)
            else
                SceneManager.switch("scanner", alvo)
            end
        end
    end
end

-- Desenho --------------------------------------------------------------------------

local function desenharSeta(direcao, cx, cy, escala)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.rotate(ANGULOS[direcao])
    love.graphics.polygon("fill",
        0, -40 * escala,
        30 * escala, 0,
        12 * escala, 0,
        12 * escala, 40 * escala,
        -12 * escala, 40 * escala,
        -12 * escala, 0,
        -30 * escala, 0)
    love.graphics.pop()
end

local function textoResultado()
    if resultado.tipo == "perfeito" then
        return { "POUSO PERFEITO!", "O rover foi ancorado em segurança." }
    elseif resultado.tipo == "duro" then
        return { "POUSO DURO", "Rover ancorado, mas o casco sofreu -" .. resultado.dano .. " de dano." }
    elseif resultado.destruido then
        return { "ROVER PERDIDO!", "Danificado permanentemente: não há como recuperá-lo.",
                 "Compre uma reposição na garagem." }
    end
    return { "FALHA NO POUSO!", "Casco -" .. resultado.dano .. " e uma tentativa perdida.",
             "Pousos de emergência restantes: " .. resultado.tentativas }
end

function Pouso.draw()
    local larguraTela = love.graphics.getWidth()
    local alturaTela = love.graphics.getHeight()
    local meioX = larguraTela / 2

    love.graphics.clear(0.02, 0.03, 0.06)

    love.graphics.setColor(0, 1, 0)
    love.graphics.print("=== DESCIDA DO ROVER " .. stats.nome .. " ===", 70, 60)
    love.graphics.print(string.format("Alvo: %s | GRAV: %.2f g | TEMP: %d C | Tolerância a erros: %d",
        alvo.name, condicoes.gravidade, condicoes.temperatura, stats.tolerancia), 70, 85)

    if fase == "contagem" then
        love.graphics.setColor(1, 1, 0)
        love.graphics.print("PREPARAR PARA A DESCIDA... " .. math.ceil(tempo), meioX - 110, alturaTela / 2 - 20)
        love.graphics.setColor(0.7, 0.7, 0.7)
        love.graphics.print("Pressione a seta indicada antes que o tempo acabe. [ESC] Cancelar", meioX - 240, alturaTela / 2 + 20)

    elseif fase == "qte" then
        -- Seta atual
        love.graphics.setColor(1, 1, 1)
        desenharSeta(sequencia[indice], meioX, alturaTela / 2 - 40, 2)

        -- Barra de tempo
        local proporcao = math.max(0, tempo / limite)
        love.graphics.setColor(0.2, 0.2, 0.2)
        love.graphics.rectangle("fill", meioX - 200, alturaTela / 2 + 110, 400, 16)
        love.graphics.setColor(proporcao > 0.3 and 0.2 or 1, proporcao > 0.3 and 0.9 or 0.3, 0.2)
        love.graphics.rectangle("fill", meioX - 200, alturaTela / 2 + 110, 400 * proporcao, 16)

        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Erros: " .. erros .. " (aguenta até " .. stats.tolerancia .. ")", meioX - 70, alturaTela / 2 + 140)
    end

    -- Progresso da sequência
    if fase ~= "contagem" then
        local inicio = meioX - (#sequencia * 40) / 2
        for i, direcao in ipairs(sequencia) do
            if passos[i] == "ok" then
                love.graphics.setColor(0.2, 0.9, 0.3)
            elseif passos[i] == "erro" then
                love.graphics.setColor(1, 0.3, 0.3)
            elseif i == indice then
                love.graphics.setColor(1, 1, 1)
            else
                love.graphics.setColor(0.4, 0.4, 0.4)
            end
            desenharSeta(direcao, inicio + (i - 1) * 40 + 20, alturaTela - 110, 0.3)
        end
    end

    if fase == "resultado" then
        local linhas = textoResultado()
        local corTitulo = resultado.pousou and { 0.3, 1, 0.3 } or { 1, 0.3, 0.3 }
        for i, linha in ipairs(linhas) do
            love.graphics.setColor(i == 1 and corTitulo or { 1, 1, 1 })
            love.graphics.print(linha, meioX - 220, alturaTela / 2 - 60 + (i - 1) * 28)
        end
        love.graphics.setColor(0.7, 0.7, 0.7)
        love.graphics.print("[ENTER] Continuar", meioX - 60, alturaTela / 2 + 70)
    end
end

return Pouso
