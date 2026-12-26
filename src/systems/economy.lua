-- Regras de negócio de créditos/pontos (antes viviam dentro do keypressed do main).
-- Não desenha nada e não lê input: só altera dados e devolve o resultado.
local Config = require("src.config")
local Rovers = require("src.entities.rovers")
local Surface = require("src.world.surface")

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

-- Rovers ---------------------------------------------------------------------

-- Compra um rover bloqueado ou, se o seu foi perdido, uma REPOSIÇÃO (unidade nova, sem melhorias).
-- Retorna (sucesso, mensagem).
function Economy.buyRover(session, rover)
    local data = session.data
    local desbloqueado = Rovers.isUnlocked(data, rover.nome)

    if desbloqueado and not Rovers.isDestroyed(data, rover.nome) then
        return false, "Este rover já é seu."
    end

    local preco
    if desbloqueado then
        preco = rover.preco_reposicao or rover.preco   -- Reposição de um rover perdido
    else
        if rover.preco == nil then
            return false, rover.requisito or "Este rover ainda está bloqueado."
        end
        preco = rover.preco
    end

    if preco == nil then
        return false, "Não há reposição disponível para este rover."
    end
    if data.money < preco then
        return false, "Créditos insuficientes! ($" .. preco .. " necessários)"
    end

    data.money = data.money - preco
    session.unlockRover(rover.nome)
    Rovers.resetState(data, rover.nome)

    if desbloqueado then
        return true, rover.nome .. " reposto! Pressione [ENTER] para equipar."
    end
    return true, rover.nome .. " desbloqueado! Pressione [ENTER] para equipar."
end

-- Compra o próximo nível de uma melhoria do rover. Retorna (sucesso, mensagem).
function Economy.buyUpgrade(session, nomeRover, melhoria)
    local data = session.data
    local estado = Rovers.ensureState(data, nomeRover)

    if estado.destruido then
        return false, "Rover perdido: não pode receber melhorias."
    end

    local nivel = estado.melhorias[melhoria.id] or 0
    if nivel >= melhoria.max then
        return false, melhoria.nome .. " já está no nível máximo."
    end

    local custo = melhoria.custos[nivel + 1]
    if data.money < custo then
        return false, "Créditos insuficientes! ($" .. custo .. " necessários)"
    end

    data.money = data.money - custo
    estado.melhorias[melhoria.id] = nivel + 1
    return true, melhoria.nome .. " agora no nível " .. (nivel + 1) .. "!"
end

-- Preço da broca nova. Num posto espacial custa mais que na garagem principal
-- (rovers.json: "geral.multiplicadorBrocaPosto", padrão 1.5).
function Economy.precoBroca(noPosto)
    local geral = Rovers.geral()
    if noPosto then
        return math.ceil(geral.custoBroca * (geral.multiplicadorBrocaPosto or 1.5))
    end
    return geral.custoBroca
end

-- Troca a broca por uma nova (vida da broca volta ao máximo). Retorna (sucesso, mensagem).
-- noPosto: true quando a troca é feita num posto espacial (preço maior).
function Economy.replaceDrill(session, nomeRover, noPosto)
    local data = session.data
    local estado = Rovers.ensureState(data, nomeRover)
    local stats = Rovers.stats(data, nomeRover)
    local custo = Economy.precoBroca(noPosto)

    if estado.destruido then
        return false, "Rover perdido."
    elseif estado.broca >= stats.vidaBroca then
        return false, "A broca ainda está nova."
    elseif data.money < custo then
        return false, "Créditos insuficientes! ($" .. custo .. " necessários)"
    end

    data.money = data.money - custo
    estado.broca = stats.vidaBroca
    return true, "Broca nova instalada!"
end

-- Resultado do mini game de conserto: repara casco proporcional aos acertos e cobra por ponto reparado.
-- Retorna (pontosReparados, custo).
function Economy.repairRover(session, nomeRover, acertos, rodadas)
    local data = session.data
    local estado = Rovers.ensureState(data, nomeRover)
    local stats = Rovers.stats(data, nomeRover)
    local custoPorPonto = Rovers.geral().custoReparoPorPonto

    local falta = stats.vidaUtil - estado.casco
    local reparo = math.floor(falta * acertos / rodadas)
    if custoPorPonto > 0 then
        reparo = math.min(reparo, math.floor(data.money / custoPorPonto))  -- Só repara o que dá para pagar
    end

    local custo = reparo * custoPorPonto
    estado.casco = estado.casco + reparo
    data.money = data.money - custo
    return reparo, custo
end

-- Vende todos os minérios do porão pelo valor de cada um. Retorna (sucesso, mensagem).
function Economy.sellOres(session)
    local data = session.data
    local total, quantidade = 0, 0

    for id, qtd in pairs(data.minerios) do
        local minerio = Surface.getMinerio(id)
        total = total + qtd * (minerio and minerio.valor or 0)
        quantidade = quantidade + qtd
    end

    if quantidade == 0 then
        return false, "Não há minérios para vender."
    end

    data.minerios = {}
    data.money = data.money + total
    return true, quantidade .. " minério(s) vendido(s) por $" .. total .. "!"
end

return Economy
