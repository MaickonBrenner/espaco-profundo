-- Superfície de planetas/asteroides: grade de terreno (cores, água) e depósitos de minério.
-- Usada pelo Scanner (visualização) e pela cena do Rover (navegação e mineração).
-- Condições de pouso: assets/data/condicoes.json | Minérios: assets/data/minerios.json
-- Paletas de cor: planetas.json / asteroides.json (via Catalog)
local DataLoader = require("src.core.data_loader")
local Catalog = require("src.world.catalog")

local Surface = {}

Surface.TILE = 16
Surface.LARGURA = 200
Surface.ALTURA = 150

-- Condições de pouso -----------------------------------------------------------

-- Temperatura, gravidade, escudo térmico exigido, se é pousável e onde há água
function Surface.getCondicoes(tipo)
    local dados = DataLoader.load("condicoes")
    local condicoes = {}
    for k, v in pairs(dados.padrao) do condicoes[k] = v end
    for k, v in pairs(dados.tipos[tipo] or {}) do condicoes[k] = v end
    return condicoes
end

function Surface.getMinerio(id)
    for _, m in ipairs(DataLoader.load("minerios").minerios) do
        if m.id == id then
            return m
        end
    end
    return nil
end

-- Cores -------------------------------------------------------------------------

local function limitar(v)
    return math.max(0, math.min(1, v))
end

-- Uma camada vale para este ponto se passar em todas as condições que ela define:
--   "ate"        -> altitude menor que o valor
--   "umidadeMin" -> umidade maior ou igual ao valor
--   "umidadeMax" -> umidade menor que o valor
local function camadaServe(camada, alt, hum)
    if camada.ate and alt >= camada.ate then return false end
    if camada.umidadeMin and hum < camada.umidadeMin then return false end
    if camada.umidadeMax and hum >= camada.umidadeMax then return false end
    return true
end

-- Converte altitude e umidade (0 a 1) numa cor usando a paleta do tipo.
-- "camadas": vence a PRIMEIRA camada da lista que servir (coloque as mais específicas antes).
--            Se nenhuma servir, usa a cor da última camada.
-- "gradiente": tom de cinza = base + altitude * fator, somado a uma "tinta" por canal
--              e, opcionalmente, a "tintaUmidade" multiplicada pela umidade.
local function corDoBioma(superficie, alt, hum)
    if not superficie then
        return {1, 1, 1}
    end

    if superficie.modo == "gradiente" then
        local tom = superficie.base + alt * superficie.fator
        local tinta = superficie.tinta or {0, 0, 0}
        local tintaUmida = superficie.tintaUmidade or {0, 0, 0}
        return {
            limitar(tom + tinta[1] + tintaUmida[1] * hum),
            limitar(tom + tinta[2] + tintaUmida[2] * hum),
            limitar(tom + tinta[3] + tintaUmida[3] * hum),
        }
    end

    for _, camada in ipairs(superficie.camadas) do
        if camadaServe(camada, alt, hum) then
            return camada.cor
        end
    end
    return superficie.camadas[#superficie.camadas].cor
end

-- Minérios que ocorrem neste tipo de terreno, com seus pesos
local function candidatosPara(tipo)
    local lista, total = {}, 0
    for _, m in ipairs(DataLoader.load("minerios").minerios) do
        local peso = m.ocorre and m.ocorre[tipo]
        if peso and peso > 0 then
            table.insert(lista, { minerio = m, peso = peso })
            total = total + peso
        end
    end
    return lista, total
end

local function escolherMinerio(candidatos, total, valor01)
    local alvo = valor01 * total
    local acumulado = 0
    for _, c in ipairs(candidatos) do
        acumulado = acumulado + c.peso
        if alvo < acumulado then
            return c.minerio
        end
    end
    return candidatos[#candidatos].minerio
end

-- Geração --------------------------------------------------------------------------

-- Gera o terreno a partir das sementes. Retorna:
--   { largura, altura, cores[y][x], agua[y][x], depositos = {lista}, chave }
-- Cada depósito: { x, y (casa), cx, cy (centro em pixels), minerio (id), restante }
function Surface.gerar(sementeAlt, sementeHum, tipo)
    local condicoes = Surface.getCondicoes(tipo)
    local paleta = Catalog.getSuperficie(tipo)
    local cfgMin = DataLoader.load("minerios").geracao
    local candidatos, totalPeso = candidatosPara(tipo)

    local sup = {
        largura = Surface.LARGURA,
        altura = Surface.ALTURA,
        cores = {},
        agua = {},
        depositos = {},
        chave = tipo .. ":" .. sementeAlt .. ":" .. sementeHum,
    }

    local offsetXAlt = sementeAlt % 1000
    local offsetYAlt = (sementeAlt / 2) % 1000
    local offsetXHum = sementeHum % 1000
    local offsetYHum = (sementeHum / 2) % 1000

    -- Deslocamentos independentes para os ruídos de minério
    local oMinX = (sementeAlt * 7 + sementeHum * 3) % 1000
    local oMinY = (sementeAlt * 3 + sementeHum * 7) % 1000 + 500
    local oTipoX = (sementeAlt * 5 + sementeHum * 11) % 1000 + 200
    local oTipoY = (sementeAlt * 11 + sementeHum * 5) % 1000 + 700
    local oRicX = (sementeAlt * 13 + sementeHum) % 1000 + 300
    local oRicY = (sementeAlt + sementeHum * 13) % 1000 + 900

    local escala = cfgMin.escala
    local T = Surface.TILE

    for y = 1, sup.altura do
        sup.cores[y] = {}
        sup.agua[y] = {}
        for x = 1, sup.largura do
            local alt = love.math.noise((x + offsetXAlt) / 40.0, (y + offsetYAlt) / 40.0)
            local hum = love.math.noise((x + offsetXHum) / 40.0, (y + offsetYHum) / 40.0)

            sup.cores[y][x] = corDoBioma(paleta, alt, hum)
            local naAgua = condicoes.agua ~= nil and alt < condicoes.agua
            sup.agua[y][x] = naAgua

            -- Depósitos de minério: manchas onde um terceiro ruído passa do limiar (nunca na água)
            if totalPeso > 0 and not naAgua then
                local n = love.math.noise((x + oMinX) / escala, (y + oMinY) / escala)
                if n > cfgMin.limiar then
                    local t = love.math.noise((x + oTipoX) / (escala * 1.5), (y + oTipoY) / (escala * 1.5))
                    local r = love.math.noise((x + oRicX) / 3, (y + oRicY) / 3)
                    t = limitar((t - 0.3) / 0.4)   -- o ruído se concentra perto de 0.5: espalha a escolha
                    r = limitar((r - 0.3) / 0.4)

                    local minerio = escolherMinerio(candidatos, totalPeso, t)
                    local faixa = cfgMin.riquezaMax - cfgMin.riquezaMin + 1
                    table.insert(sup.depositos, {
                        x = x, y = y,
                        cx = (x - 0.5) * T, cy = (y - 0.5) * T,
                        minerio = minerio.id,
                        restante = math.min(cfgMin.riquezaMax, cfgMin.riquezaMin + math.floor(r * faixa)),
                    })
                end
            end
        end
    end

    return sup
end

-- Navegação -------------------------------------------------------------------------

local function casaDe(px, py)
    return math.floor(px / Surface.TILE) + 1, math.floor(py / Surface.TILE) + 1
end

function Surface.naAgua(sup, px, py)
    local tx, ty = casaDe(px, py)
    return sup.agua[ty] ~= nil and sup.agua[ty][tx] == true
end

-- Fora do mapa ou (água sem navegação aquática)
function Surface.bloqueado(sup, px, py, aquatico)
    local tx, ty = casaDe(px, py)
    if tx < 1 or tx > sup.largura or ty < 1 or ty > sup.altura then
        return true
    end
    return sup.agua[ty][tx] == true and not aquatico
end

-- Ponto de pouso: a casa livre mais próxima do centro do mapa (em pixels)
function Surface.pontoSeguro(sup, aquatico)
    local cx, cy = math.floor(sup.largura / 2), math.floor(sup.altura / 2)
    for r = 0, math.max(sup.largura, sup.altura) do
        for dy = -r, r do
            for dx = -r, r do
                if math.max(math.abs(dx), math.abs(dy)) == r then
                    local tx, ty = cx + dx, cy + dy
                    if tx >= 1 and tx <= sup.largura and ty >= 1 and ty <= sup.altura
                        and (aquatico or not sup.agua[ty][tx]) then
                        return (tx - 0.5) * Surface.TILE, (ty - 0.5) * Surface.TILE
                    end
                end
            end
        end
    end
    return cx * Surface.TILE, cy * Surface.TILE
end

return Surface
