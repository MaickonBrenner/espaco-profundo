-- Cena: Mini game de conserto do rover (acerte o ponto verde com o ESPAÇO)
-- Cada acerto repara parte do casco que falta; o custo é cobrado por ponto reparado.
-- Parâmetros (rodadas, velocidade, tamanho da zona): assets/data/rovers.json ("geral.reparo")
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local Rovers = require("src.entities.rovers")
local Economy = require("src.systems.economy")

local Reparo = {}

local nomeRover = nil
local cfg = nil
local fase = "jogando"       -- "jogando" -> "resultado"
local rodada = 1
local acertos = 0
local sinais = {}            -- true/false por rodada
local posicao = 0            -- cursor de 0 a 1
local sentido = 1
local velocidade = 1
local zonaCentro = 0.5
local zonaLargura = 0.2
local resultado = nil

local function novaRodada()
    posicao = 0
    sentido = 1
    velocidade = cfg.velocidadeBase + cfg.aceleracaoPorRodada * (rodada - 1)
    zonaLargura = math.max(0.08, cfg.zonaBase - cfg.zonaReducaoPorRodada * (rodada - 1))
    zonaCentro = zonaLargura / 2 + love.math.random() * (1 - zonaLargura)
end

-- nome: rover a consertar (vem da aba ROVERS da garagem)
function Reparo.enter(nome)
    nomeRover = Rovers.get(nome or Session.data.roverModel).nome
    cfg = Rovers.geral().reparo
    fase = "jogando"
    rodada = 1
    acertos = 0
    sinais = {}
    resultado = nil
    novaRodada()
end

local function voltarParaGaragem()
    SceneManager.switch("garagem", nil, true)   -- true = retomar a garagem de onde estava
end

local function finalizar()
    local reparo, custo = Economy.repairRover(Session, nomeRover, acertos, cfg.rodadas)
    Session.save()
    resultado = { reparo = reparo, custo = custo }
    fase = "resultado"
end

function Reparo.update(dt)
    if fase ~= "jogando" then return end

    posicao = posicao + sentido * velocidade * dt
    if posicao >= 1 then
        posicao = 1
        sentido = -1
    elseif posicao <= 0 then
        posicao = 0
        sentido = 1
    end
end

function Reparo.keypressed(key)
    if fase == "jogando" then
        if key == "space" then
            local acertou = math.abs(posicao - zonaCentro) <= zonaLargura / 2
            sinais[rodada] = acertou
            if acertou then
                acertos = acertos + 1
            end

            rodada = rodada + 1
            if rodada > cfg.rodadas then
                finalizar()
            else
                novaRodada()
            end
        elseif key == "escape" then
            voltarParaGaragem()   -- Cancelar não custa nada
        end
    elseif fase == "resultado" then
        if key == "return" or key == "kpenter" or key == "escape" then
            voltarParaGaragem()
        end
    end
end

function Reparo.draw()
    local larguraTela = love.graphics.getWidth()
    local alturaTela = love.graphics.getHeight()
    local meioX = larguraTela / 2
    local barraX, barraY, barraW, barraH = meioX - 300, alturaTela / 2 - 20, 600, 40

    love.graphics.clear(0.02, 0.03, 0.06)

    love.graphics.setColor(0, 1, 0)
    love.graphics.print("=== OFICINA: CONSERTO DO ROVER " .. nomeRover .. " ===", 70, 60)
    love.graphics.print("Pressione [ESPAÇO] quando o marcador estiver na zona verde. [ESC] Cancelar", 70, 85)

    if fase == "jogando" then
        love.graphics.setColor(0.2, 0.2, 0.2)
        love.graphics.rectangle("fill", barraX, barraY, barraW, barraH)

        love.graphics.setColor(0.2, 0.8, 0.3)
        love.graphics.rectangle("fill", barraX + (zonaCentro - zonaLargura / 2) * barraW, barraY, zonaLargura * barraW, barraH)

        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("fill", barraX + posicao * barraW - 3, barraY - 8, 6, barraH + 16)

        love.graphics.print("Rodada " .. math.min(rodada, cfg.rodadas) .. " de " .. cfg.rodadas, meioX - 50, barraY - 50)
    end

    -- Resultado de cada rodada
    for i = 1, cfg.rodadas do
        if sinais[i] == true then
            love.graphics.setColor(0.2, 0.9, 0.3)
        elseif sinais[i] == false then
            love.graphics.setColor(1, 0.3, 0.3)
        else
            love.graphics.setColor(0.4, 0.4, 0.4)
        end
        love.graphics.rectangle("fill", meioX - (cfg.rodadas * 30) / 2 + (i - 1) * 30, barraY + 90, 22, 22)
    end

    if fase == "resultado" then
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Acertos: " .. acertos .. " de " .. cfg.rodadas, meioX - 70, barraY - 40)
        love.graphics.print("Casco reparado: +" .. resultado.reparo .. " pontos | Custo: $" .. resultado.custo, meioX - 150, barraY)
        love.graphics.setColor(0.7, 0.7, 0.7)
        love.graphics.print("[ENTER] Voltar à garagem", meioX - 90, barraY + 40)
    end
end

return Reparo
