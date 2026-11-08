-- Nave do jogador. Os atributos e o formato vêm de assets/data/naves.json (via Ships),
-- escolhidos pelo nome da nave (Session.data.shipModel).
local Ships = require("src.entities.ships")

local Player = {}

-- Aplica os atributos e o formato de uma nave do naves.json.
-- manterProporcao: se true, mantém a proporção de combustível/casco ao trocar de nave
-- (evita reabastecer de graça trocando na garagem).
function Player.setShip(nomeNave, manterProporcao)
    local nave = Ships.get(nomeNave)

    local propCombustivel, propCasco = 1, 1
    if manterProporcao and Player.maxFuel and Player.maxHull then
        propCombustivel = Player.fuel / Player.maxFuel
        propCasco = Player.hull / Player.maxHull
    end

    Player.shipName = nave.nome
    Player.radius = Ships.stat(nave, "raio")
    Player.acceleration = Ships.stat(nave, "aceleracao")
    Player.maxSpeed = Ships.stat(nave, "velocidade_max")
    Player.friction = Ships.stat(nave, "atrito")
    Player.rotationSpeed = Ships.stat(nave, "velocidade_rotacao")
    Player.fuelBurnRate = Ships.stat(nave, "coeficiente_de_consumo")

    -- Atributos de sobrevivência da nave
    Player.maxFuel = Ships.stat(nave, "tanque")
    Player.fuel = Player.maxFuel * propCombustivel
    Player.maxHull = Ships.stat(nave, "vida")
    Player.hull = Player.maxHull * propCasco        -- Integridade estrutural (vida)
    Player.shield = Ships.stat(nave, "escudo")
    Player.hasWeapons = Ships.stat(nave, "armas")

    Player.shape = Ships.buildShape(nave)
end

function Player.load(nomeNave)
    Player.x = love.graphics.getWidth() / 2
    Player.y = love.graphics.getHeight() / 2
    
    Player.angle = 0
    
    Player.vx = 0
    Player.vy = 0

    Player.setShip(nomeNave)
end

-- Motor ligado: tecla de aceleração pressionada E tem combustível
function Player.isThrusting()
    return (love.keyboard.isDown("w") or love.keyboard.isDown("up")) and Player.fuel > 0
end

function Player.getFuelRatio()
    return Player.fuel / Player.maxFuel
end

function Player.isFuelFull()
    return Player.fuel >= Player.maxFuel
end

function Player.refuel()
    Player.fuel = Player.maxFuel
end

function Player.update(dt)
    -- Rotação
    if love.keyboard.isDown("a") or love.keyboard.isDown("left") then
        Player.angle = Player.angle - Player.rotationSpeed * dt
    end
    if love.keyboard.isDown("d") or love.keyboard.isDown("right") then
        Player.angle = Player.angle + Player.rotationSpeed * dt
    end

    -- Aceleração (consome combustível se houver)
    if Player.isThrusting() then
        Player.vx = Player.vx + math.cos(Player.angle) * Player.acceleration * dt
        Player.vy = Player.vy + math.sin(Player.angle) * Player.acceleration * dt
        
        -- Consome combustível proporcionalmente ao uso do motor
        Player.fuel = math.max(0, Player.fuel - Player.fuelBurnRate * dt)
    end

    Player.vx = Player.vx * Player.friction
    Player.vy = Player.vy * Player.friction

    local currentSpeed = math.sqrt(Player.vx^2 + Player.vy^2)
    if currentSpeed > Player.maxSpeed then
        Player.vx = (Player.vx / currentSpeed) * Player.maxSpeed
        Player.vy = (Player.vy / currentSpeed) * Player.maxSpeed
    end

    Player.x = Player.x + Player.vx * dt
    Player.y = Player.y + Player.vy * dt
end

function Player.draw()
    love.graphics.push()
    love.graphics.translate(Player.x, Player.y)
    love.graphics.rotate(Player.angle)

    -- Casco: um ou mais polígonos definidos no JSON da nave
    love.graphics.setColor(Player.shape.color)
    for _, poligono in ipairs(Player.shape.body) do
        love.graphics.polygon("line", poligono)
    end
    
    -- Desenha o fogo do motor apenas se estiver acelerando E tiver combustível
    if Player.isThrusting() then
        love.graphics.setColor(Player.shape.flameColor)
        for _, poligono in ipairs(Player.shape.flame) do
            love.graphics.polygon("line", poligono)
        end
    end

    love.graphics.pop()
    love.graphics.setColor(1, 1, 1)
end

return Player
