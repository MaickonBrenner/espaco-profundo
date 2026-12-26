-- Catálogo e estado dos rovers (assets/data/rovers.json e rover_melhorias.json).
-- O estado de cada rover (casco, broca, tentativas, melhorias) fica no save: data.roverStates[nome].
-- Este módulo não usa a Session: recebe os dados do save (data) como parâmetro.
local DataLoader = require("src.core.data_loader")

local Rovers = {}

-- Valores usados quando o rover não define o campo no rovers.json
local DEFAULTS = {
    velocidade = 120,
    vida_util = 100,
    potencia_mandril = 10,
    vida_broca = 100,
    autonomia_bateria = 180,
    capacidade_carga = 12,
    tentativas_pouso = 3,
    tolerancia_pouso = 1,
    alcance_sensor = 160,
    escudo_termico = 0,
    aquatico = false,
    raio = 9,
}

local function contem(lista, valor)
    for _, v in ipairs(lista or {}) do
        if v == valor then return true end
    end
    return false
end

-- Catálogo -------------------------------------------------------------------

function Rovers.geral()
    return DataLoader.load("rovers").geral
end

function Rovers.list()
    return DataLoader.load("rovers").rovers
end

function Rovers.find(nome)
    for _, rover in ipairs(Rovers.list()) do
        if rover.nome == nome then
            return rover
        end
    end
    return nil
end

-- Retorna o rover pelo nome; se não existir, usa o primeiro da lista
function Rovers.get(nome)
    local rover = Rovers.find(nome)
    if not rover then
        local primeiro = Rovers.list()[1]
        print("Rover '" .. tostring(nome) .. "' não encontrado em rovers.json; usando " .. primeiro.nome)
        return primeiro
    end
    return rover
end

function Rovers.campo(rover, nome)
    if rover[nome] ~= nil then
        return rover[nome]
    end
    return DEFAULTS[nome]
end

function Rovers.melhorias()
    return DataLoader.load("rover_melhorias").melhorias
end

function Rovers.findMelhoria(id)
    for _, m in ipairs(Rovers.melhorias()) do
        if m.id == id then
            return m
        end
    end
    return nil
end

-- Estado (save) --------------------------------------------------------------

local function novoEstado(rover)
    local melhorias = {}
    for _, m in ipairs(Rovers.melhorias()) do
        melhorias[m.id] = 0
    end
    return {
        casco = Rovers.campo(rover, "vida_util"),
        broca = Rovers.campo(rover, "vida_broca"),
        tentativas = Rovers.campo(rover, "tentativas_pouso"),  -- Pousos de emergência restantes
        destruido = false,                                     -- Perdido para sempre
        melhorias = melhorias,
    }
end

-- Retorna o estado do rover, criando-o (novo, de fábrica) se ainda não existir
function Rovers.ensureState(data, nome)
    local rover = Rovers.get(nome)
    data.roverStates = data.roverStates or {}

    local estado = data.roverStates[rover.nome]
    if not estado then
        estado = novoEstado(rover)
        data.roverStates[rover.nome] = estado
    end

    -- Garante todas as melhorias (cobre melhorias novas adicionadas ao JSON)
    estado.melhorias = estado.melhorias or {}
    for _, m in ipairs(Rovers.melhorias()) do
        if estado.melhorias[m.id] == nil then
            estado.melhorias[m.id] = 0
        end
    end
    return estado
end

Rovers.state = Rovers.ensureState

-- Substitui o rover por uma unidade nova (reposição depois de perder o anterior)
function Rovers.resetState(data, nome)
    local rover = Rovers.get(nome)
    data.roverStates = data.roverStates or {}
    data.roverStates[rover.nome] = novoEstado(rover)
    return data.roverStates[rover.nome]
end

function Rovers.isUnlocked(data, nome)
    if contem(data.unlockedRovers, nome) then
        return true
    end
    local rover = Rovers.find(nome)
    -- Alguns rovers vêm junto com uma nave (ex: V.E.G.A com a Sprinter)
    return rover ~= nil and rover.desbloqueado_com_nave ~= nil
        and contem(data.unlockedShips, rover.desbloqueado_com_nave)
end

function Rovers.isDestroyed(data, nome)
    local estado = data.roverStates and data.roverStates[nome]
    return estado ~= nil and estado.destruido == true
end

-- Atributos efetivos (base do JSON + melhorias compradas) ---------------------

function Rovers.stats(data, nome)
    local rover = Rovers.get(nome)
    local estado = data.roverStates and data.roverStates[rover.nome]
    local niveis = estado and estado.melhorias or {}

    local function bonus(id)
        local def = Rovers.findMelhoria(id)
        return def and def.bonus * (niveis[id] or 0) or 0
    end

    return {
        nome = rover.nome,
        velocidade = Rovers.campo(rover, "velocidade") * (1 + bonus("velocidade")),
        vidaUtil = Rovers.campo(rover, "vida_util"),
        potenciaMandril = Rovers.campo(rover, "potencia_mandril") * (1 + bonus("mandril")),
        vidaBroca = Rovers.campo(rover, "vida_broca"),
        autonomia = Rovers.campo(rover, "autonomia_bateria") * (1 + bonus("bateria")),
        capacidade = Rovers.campo(rover, "capacidade_carga"),
        escudoTermico = Rovers.campo(rover, "escudo_termico") + math.floor(bonus("escudo_termico")),
        aquatico = Rovers.campo(rover, "aquatico") == true or (niveis.aquatico or 0) >= 1,
        tentativasMax = Rovers.campo(rover, "tentativas_pouso"),
        tolerancia = Rovers.campo(rover, "tolerancia_pouso"),
        alcanceSensor = Rovers.campo(rover, "alcance_sensor"),
    }
end

-- Pouso ----------------------------------------------------------------------

-- O rover pode ser lançado neste alvo? Retorna (true) ou (false, motivo)
function Rovers.podePousar(data, nome, condicoes)
    local estado = Rovers.ensureState(data, nome)
    if estado.destruido then
        return false, "Rover perdido: compre uma reposição na garagem."
    end
    if not condicoes.pousavel then
        return false, condicoes.motivo or "Pouso impossível neste alvo."
    end

    local stats = Rovers.stats(data, nome)
    if stats.escudoTermico < condicoes.escudo_termico then
        return false, "Requer escudo térmico nível " .. condicoes.escudo_termico
            .. " (rover: nível " .. stats.escudoTermico .. ")."
    end
    return true
end

-- Aplica o resultado de um pouso ao rover. tipo: "perfeito" | "duro" | "falha"
--   duro  -> pousa, mas perde casco
--   falha -> não pousa, perde casco e UMA tentativa; sem tentativas (ou sem casco) = perdido para sempre
-- Retorna { dano, destruido, tentativas }
function Rovers.registrarPouso(data, nome, tipo)
    local geral = Rovers.geral()
    local estado = Rovers.ensureState(data, nome)

    local dano = 0
    if tipo == "duro" then
        dano = geral.danoPousoDuro
    elseif tipo == "falha" then
        dano = geral.danoPousoFalho
        estado.tentativas = estado.tentativas - 1
    end

    estado.casco = math.max(0, estado.casco - dano)
    if estado.casco <= 0 or estado.tentativas <= 0 then
        estado.destruido = true
    end

    return { dano = dano, destruido = estado.destruido, tentativas = estado.tentativas }
end

return Rovers
