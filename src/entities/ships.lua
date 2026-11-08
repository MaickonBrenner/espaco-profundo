-- Catálogo de naves (assets/data/naves.json): consulta de atributos e formato.
-- Usado pelo Player (nave em uso) e pela Garagem (lista e pré-visualização).
local DataLoader = require("src.core.data_loader")

local Ships = {}

-- Valores usados quando a nave não define o campo no naves.json
local DEFAULTS = {
    raio = 12,
    aceleracao = 300,
    velocidade_max = 400,
    atrito = 0.98,
    velocidade_rotacao = 4,
    tanque = 100,
    coeficiente_de_consumo = 1.5,  -- combustível gasto por segundo com o motor ligado
    vida = 100,
    escudo = 0,
    armas = false,
}

-- Formato usado se a nave não tiver "formato" (mesmo desenho da Starter-Mk1)
local FORMATO_PADRAO = {
    cor = {0.2, 0.8, 1},
    corpo = { {{1.5, 0}, {-1, 1}, {-0.5, 0}, {-1, -1}} },
    corChama = {1, 0.5, 0},
    chama = { {{-0.5, 0}, {-1.5, -0.5}, {-1.2, 0}, {-1.5, 0.5}} },
}

function Ships.list()
    return DataLoader.load("naves")
end

-- Retorna a nave pelo nome, ou nil
function Ships.find(nome)
    for _, nave in ipairs(Ships.list()) do
        if nave.nome == nome then
            return nave
        end
    end
    return nil
end

-- Retorna a nave pelo nome; se não existir, usa a primeira da lista
function Ships.get(nome)
    local nave = Ships.find(nome)
    if not nave then
        local primeira = Ships.list()[1]
        print("Nave '" .. tostring(nome) .. "' não encontrada em naves.json; usando " .. primeira.nome)
        return primeira
    end
    return nave
end

-- Valor de um atributo, com padrão se a nave não definir
function Ships.stat(nave, campo)
    if nave[campo] ~= nil then
        return nave[campo]
    end
    return DEFAULTS[campo]
end

-- Converte polígonos em múltiplos do raio ({{x,y},...}) para listas planas em pixels
local function escalarPoligonos(poligonos, raio)
    local resultado = {}
    for _, pontos in ipairs(poligonos or {}) do
        local plano = {}
        for _, p in ipairs(pontos) do
            plano[#plano + 1] = p[1] * raio
            plano[#plano + 1] = p[2] * raio
        end
        resultado[#resultado + 1] = plano
    end
    return resultado
end

-- Monta o desenho da nave. "escala" multiplica o raio (1 = tamanho do jogo; maior = pré-visualização)
function Ships.buildShape(nave, escala)
    local formato = nave.formato or FORMATO_PADRAO
    local raio = Ships.stat(nave, "raio") * (escala or 1)

    return {
        color = formato.cor or FORMATO_PADRAO.cor,
        body = escalarPoligonos(formato.corpo or FORMATO_PADRAO.corpo, raio),
        flameColor = formato.corChama or FORMATO_PADRAO.corChama,
        flame = escalarPoligonos(formato.chama or {}, raio),
    }
end

return Ships
