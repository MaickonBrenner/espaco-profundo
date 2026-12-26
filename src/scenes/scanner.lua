-- Cena: Scanner de superfície de planetas/asteroides (antigo estado "PLANET_SCANNER")
-- Mostra o terreno, as condições de pouso e permite lançar o rover.
-- O terreno vem de src/world/surface.lua; as condições, de assets/data/condicoes.json
local SceneManager = require("src.core.scene_manager")
local Session = require("src.core.session")
local Rovers = require("src.entities.rovers")
local Surface = require("src.world.surface")

local Scanner = {}

local TAMANHO_BLOCO = Surface.TILE
local velocidadeCamera = 400

local cameraX = 0
local cameraY = 0
local superficie = nil
local condicoes = nil
local nomeAlvo = nil
local alvoAtual = nil
local mensagem = ""
local mensagemTimer = 0

Scanner.sementeAltitude = 0
Scanner.sementeHumidade = 0
Scanner.tipoAlvo = "PLANETA"

function Scanner.load(alt, hum, tipo)
    Scanner.sementeAltitude = alt or math.random(1, 99999)
    Scanner.sementeHumidade = hum or math.random(1, 99999)
    Scanner.tipoAlvo = tipo or "MARTE"
    
    cameraX = 0
    cameraY = 0
    superficie = Surface.gerar(Scanner.sementeAltitude, Scanner.sementeHumidade, Scanner.tipoAlvo)
    condicoes = Surface.getCondicoes(Scanner.tipoAlvo)
end

-- Chamado pelo SceneManager ao entrar na cena: recebe o alvo escaneado
function Scanner.enter(alvo)
    alvoAtual = alvo
    nomeAlvo = alvo.name
    mensagem = ""
    mensagemTimer = 0
    Scanner.load(alvo.seedAltitude, alvo.seedHumidity, alvo.type)
end

local function mostrarMensagem(texto)
    mensagem = texto
    mensagemTimer = 4
end

function Scanner.update(dt)
    if love.keyboard.isDown("left") then
        cameraX = cameraX - velocidadeCamera * dt
    end
    if love.keyboard.isDown("right") then
        cameraX = cameraX + velocidadeCamera * dt
    end
    if love.keyboard.isDown("up") then
        cameraY = cameraY - velocidadeCamera * dt
    end
    if love.keyboard.isDown("down") then
        cameraY = cameraY + velocidadeCamera * dt
    end

    local larguraMundo = superficie.largura * TAMANHO_BLOCO
    local alturaMundo = superficie.altura * TAMANHO_BLOCO
    local larguraTela = love.graphics.getWidth()
    local alturaTela = love.graphics.getHeight()

    cameraX = math.max(0, math.min(cameraX, larguraMundo - larguraTela))
    cameraY = math.max(0, math.min(cameraY, alturaMundo - alturaTela))

    if mensagemTimer > 0 then
        mensagemTimer = mensagemTimer - dt
        if mensagemTimer <= 0 then
            mensagem = ""
        end
    end
end

function Scanner.draw()
    love.graphics.clear(0.05, 0.05, 0.1)

    love.graphics.push()
    love.graphics.translate(-cameraX, -cameraY)
    
    for y = 1, superficie.altura do
        for x = 1, superficie.largura do
            local cor = superficie.cores[y][x]
            love.graphics.setColor(cor[1], cor[2], cor[3])
            love.graphics.rectangle("fill", (x - 1) * TAMANHO_BLOCO, (y - 1) * TAMANHO_BLOCO, TAMANHO_BLOCO, TAMANHO_BLOCO)
        end
    end
    
    love.graphics.pop()

    -- Dados do rover equipado e condições de pouso
    local data = Session.data
    local estado = Rovers.state(data, data.roverModel)
    local stats = Rovers.stats(data, data.roverModel)
    local podePousar, motivo = Rovers.podePousar(data, data.roverModel, condicoes)
    
    -- HUD do Computador de Bordo
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.rectangle("fill", 10, 10, 600, 150)
    
    love.graphics.setColor(0, 1, 0)
    love.graphics.print("ANÁLISE DE SUPERFÍCIE: " .. (nomeAlvo or "Desconhecido"), 20, 20)
    love.graphics.print("Setas: Mover visor | [ENTER]: Lançar rover | [ESC/BACKSPACE]: Retornar ao Espaço", 20, 40)
    love.graphics.print("CLASSE: " .. Scanner.tipoAlvo .. " | ALT: " .. Scanner.sementeAltitude .. " | HUM: " .. Scanner.sementeHumidade, 20, 60)
    love.graphics.print(string.format("TEMP: %d C | GRAV: %.2f g | ÁGUA: %s",
        condicoes.temperatura, condicoes.gravidade, condicoes.agua and "sim" or "não"), 20, 80)

    love.graphics.print(string.format("ROVER: %s | Casco %d/%d | Broca %d/%d | Pousos de emergência: %d",
        stats.nome, math.floor(estado.casco), stats.vidaUtil, math.floor(estado.broca), stats.vidaBroca, estado.tentativas), 20, 100)

    if podePousar then
        love.graphics.setColor(0.3, 1, 0.3)
        love.graphics.print("POUSO: LIBERADO", 20, 120)
    else
        love.graphics.setColor(1, 0.4, 0.3)
        love.graphics.print("POUSO: BLOQUEADO - " .. motivo, 20, 120)
    end

    if mensagem ~= "" then
        love.graphics.setColor(1, 1, 0)
        love.graphics.print(mensagem, 20, 140)
    end
end

function Scanner.keypressed(key)
    if key == "escape" or key == "backspace" then
        SceneManager.switch("gameplay")
    elseif key == "return" or key == "kpenter" then
        local ok, motivo = Rovers.podePousar(Session.data, Session.data.roverModel, condicoes)
        if ok then
            SceneManager.switch("pouso", alvoAtual)
        else
            mostrarMensagem(motivo)
        end
    end
end

return Scanner
