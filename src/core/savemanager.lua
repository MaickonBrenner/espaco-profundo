local json = require("lib.dkjson")
local SaveManager = {}
local SAVE_FILENAME = "savegame.json"

function SaveManager.getDefaultSave()
    return {
        money = 100,
        score = 0,
        shipModel = "Starter-Mk1",
        unlockedShips = { "Starter-Mk1" },  -- Naves liberadas na garagem
        exploredBodies = {},                -- IDs de planetas/asteroides já escaneados
        roverModel = "SDS-90",              -- Rover equipado
        unlockedRovers = { "SDS-90" },      -- Rovers desbloqueados
        roverStates = {},                   -- Estado de cada rover (casco, broca, tentativas, melhorias)
        minerios = {},                      -- Minérios no porão: id -> quantidade
        inventory = {
            fuel = 100,
            scrap = 0
        }
    }
end

local function copiar(valor)
    if type(valor) ~= "table" then
        return valor
    end
    local c = {}
    for k, v in pairs(valor) do
        c[k] = copiar(v)
    end
    return c
end

-- Preenche campos que faltam num save antigo com os valores padrão
-- (listas existentes são mantidas como estão; só tabelas "de campos" são mescladas)
local function completarPadroes(data, padroes)
    for chave, padrao in pairs(padroes) do
        if data[chave] == nil then
            data[chave] = copiar(padrao)
        elseif type(padrao) == "table" and type(data[chave]) == "table"
            and padrao[1] == nil and next(padrao) ~= nil then
            completarPadroes(data[chave], padrao)
        end
    end
    return data
end

function SaveManager.loadGame()
    if not love.filesystem.getInfo(SAVE_FILENAME) then
        local defaultData = SaveManager.getDefaultSave()
        SaveManager.saveGame(defaultData)
        return defaultData
    end

    local contents, size = love.filesystem.read(SAVE_FILENAME)
    if not contents then
        return SaveManager.getDefaultSave()
    end

    local data, pos, err = json.decode(contents, 1, nil)
    if err or type(data) ~= "table" then
        print("Erro ao decodificar JSON do save: " .. tostring(err))
        return SaveManager.getDefaultSave()
    end

    return completarPadroes(data, SaveManager.getDefaultSave())
end

function SaveManager.saveGame(data)
    local contents = json.encode(data, { indent = true })
    local success, message = love.filesystem.write(SAVE_FILENAME, contents)
    
    if not success then
        print("Erro ao salvar o jogo: " .. (message or "desconhecido"))
    end
end

return SaveManager
