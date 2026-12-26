-- Cena: Menu principal
local Config = require("src.config")
local Session = require("src.core.session")
local SceneManager = require("src.core.scene_manager")
local DrawUtils = require("src.ui.draw_utils")

local Menu = {}

local confirmandoReset = false  -- Aguardando confirmação para apagar o progresso

function Menu.enter()
    confirmandoReset = false
end

function Menu.draw()
    local alturaTela = love.graphics.getHeight()
    local data = Session.data
    local C = Config.colors

    local tituloLinha1 = "=== [ E S P A Ç O   P R O F U N D O ] ==="
    local instrucao = "Pressione [ENTER] para Iniciar Missão"
    local txtDinheiro = "Créditos: $" .. data.money
    local txtPontos = "Pontuação: " .. data.score
    local txtNave = "Modelo da Nave: " .. data.shipModel

    local startY = alturaTela / 2 - 60

    love.graphics.setColor(C.title)
    DrawUtils.centered(tituloLinha1, startY)

    love.graphics.setColor(C.white)
    DrawUtils.centered(instrucao, startY + 50)
    DrawUtils.centered(txtDinheiro, startY + 95)
    DrawUtils.centered(txtPontos, startY + 120)
    DrawUtils.centered(txtNave, startY + 145)

    love.graphics.setColor(C.muted)
    DrawUtils.centered("[F9] Apagar progresso", startY + 190)
    if confirmandoReset then
        love.graphics.setColor(C.message)
        DrawUtils.centered("Apagar TODO o progresso? [S] Sim  /  [N] Não", startY + 215)
    end
end

function Menu.keypressed(key)
    if confirmandoReset then
        if key == "s" then
            Session.reset()
            love.event.quit("restart")  -- reinicia o jogo com tudo zerado
        elseif key == "n" or key == "escape" then
            confirmandoReset = false
        end
        return
    end

    if key == "return" then
        SceneManager.switch("gameplay")
    elseif key == "f9" then
        confirmandoReset = true
    end
end

return Menu
