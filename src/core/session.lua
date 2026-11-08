-- Dados persistentes da sessão (dinheiro, pontos, nave, explorações...).
-- Fonte única de verdade, compartilhada entre as cenas.
local SaveManager = require("src.core.savemanager")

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

function Session.load()
    Session.data = SaveManager.loadGame()

    exploredSet = {}
    for _, id in ipairs(Session.data.exploredBodies) do
        exploredSet[id] = true
    end

    -- A nave equipada sempre conta como desbloqueada (cobre saves antigos)
    Session.unlockShip(Session.data.shipModel)
end

function Session.save()
    SaveManager.saveGame(Session.data)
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

return Session
