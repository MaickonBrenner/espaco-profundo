-- Dados persistentes da sessão (dinheiro, pontos, nave, rovers, explorações...).
-- Fonte única de verdade, compartilhada entre as cenas.
local SaveManager = require("src.core.savemanager")
local Rovers = require("src.entities.rovers")

local Session = {}

Session.data = {}

local exploredSet = {}  -- Índice rápido dos IDs de data.exploredBodies

local function contem(lista, valor)
    for _, v in ipairs(lista) do
        if v == valor then
            return true
        end
    end
    return false
end

-- Garante coerência dos dados carregados (saves antigos ou editados à mão)
local function normalizar()
    local d = Session.data

    -- A nave equipada sempre conta como desbloqueada
    Session.unlockShip(d.shipModel)

    -- O rover equipado precisa existir, estar desbloqueado e ter estado
    d.roverModel = Rovers.get(d.roverModel).nome
    Session.unlockRover(d.roverModel)
    Rovers.ensureState(d, d.roverModel)
end

function Session.load()
    Session.data = SaveManager.loadGame()

    exploredSet = {}
    for _, id in ipairs(Session.data.exploredBodies) do
        exploredSet[id] = true
    end

    normalizar()
end

function Session.save()
    SaveManager.saveGame(Session.data)
end

-- Volta o save para os valores iniciais (apaga todo o progresso)
function Session.reset()
    Session.data = SaveManager.getDefaultSave()
    exploredSet = {}
    normalizar()
    Session.save()
end

-- Planetas/asteroides explorados -------------------------------------------

function Session.isExplored(id)
    return id ~= nil and exploredSet[id] == true
end

function Session.markExplored(id)
    if id ~= nil and not exploredSet[id] then
        exploredSet[id] = true
        table.insert(Session.data.exploredBodies, id)
    end
end

-- Naves desbloqueadas ------------------------------------------------------

function Session.isShipUnlocked(nome)
    return contem(Session.data.unlockedShips, nome)
end

function Session.unlockShip(nome)
    if not Session.isShipUnlocked(nome) then
        table.insert(Session.data.unlockedShips, nome)
    end
end

-- Rovers desbloqueados -----------------------------------------------------

function Session.isRoverUnlocked(nome)
    return Rovers.isUnlocked(Session.data, nome)
end

function Session.unlockRover(nome)
    if not contem(Session.data.unlockedRovers, nome) then
        table.insert(Session.data.unlockedRovers, nome)
    end
end

return Session
