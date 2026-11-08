-- Regras de negócio de créditos/pontos (antes viviam dentro do keypressed do main).
-- Não desenha nada e não lê input: só altera dados e devolve o resultado.
local Config = require("src.config")

local Economy = {}

-- Escanear um alvo pela primeira vez rende créditos e pontos.
-- O alvo é lembrado no save (Session.data.exploredBodies), então reabrir o jogo não repete a recompensa.
-- Retorna true se houve recompensa (ou seja, vale a pena salvar).
function Economy.scanTarget(target, session)
    if target.explored or session.isExplored(target.id) then
        return false
    end

    target.explored = true
    session.markExplored(target.id)
    session.data.money = session.data.money + Config.economy.scanRewardMoney
    session.data.score = session.data.score + Config.economy.scanRewardScore
    return true
end

-- Reabastece/repara a nave numa estação.
-- Retorna (sucesso, mensagem).
function Economy.refuel(data, player, station)
    local cost = Config.economy.refuelCost

    if player.isFuelFull() then
        return false, "Tanque de combustível já está cheio!"
    elseif data.money >= cost then
        data.money = data.money - cost
        player.refuel()
        return true, "Nave reabastecida com sucesso no " .. station.name .. "!"
    else
        return false, "Dinheiro insuficiente para reabastecer! ($" .. cost .. " necessário)"
    end
end

-- Compra (desbloqueia) uma nave do naves.json. Naves sem "preco" só são liberadas por outros meios.
-- Retorna (sucesso, mensagem).
function Economy.buyShip(session, nave)
    if nave.preco == nil then
        return false, nave.requisito or "Esta nave ainda está bloqueada."
    end

    if session.data.money < nave.preco then
        return false, "Créditos insuficientes! ($" .. nave.preco .. " necessários)"
    end

    session.data.money = session.data.money - nave.preco
    session.unlockShip(nave.nome)
    return true, nave.nome .. " desbloqueada! Pressione [ENTER] para equipar."
end

return Economy
