--!strict
-- SabioCampo (ModuleScript) — ServerScriptService > Combat > SabioCampo
-- O MODO SÁBIO do Vendaval, regras do SERVIDOR (números em GameConfig.ModoSabio e GameConfig.Gamabunta). Tecla Y: fica parado juntando a energia da natureza e o modo começa;
-- cair no meio cancela. Com ele em campo a tecla G chama o Gamabunta, que usa as regras do GuardiaoCampo.
-- Publica no Player: SabioCarga (hora do servidor em que a energia fica pronta; 0 = não está juntando), Sabio (ligado?) e SabioUntil (quando acaba). O desenho é do SabioCliente.

local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local GuardiaoCampo = require(script.Parent:WaitForChild("GuardiaoCampo"))
local OWNER = "Vendaval"

local SabioCampo = {}
export type Tools = { root: (player: Player) -> BasePart?, hold: (player: Player, root: BasePart, dir: Vector3, time: number) -> () }
type Field = { ready: number, finish: number, root: BasePart, on: boolean }
local tools: Tools
local fields: { [Player]: Field } = {}

function SabioCampo.start(given: Tools)
	tools = given
end
function SabioCampo.active(player: Player): boolean
	local f = fields[player]
	return f ~= nil and f.on
end
-- quanto o dano cresce (1 = nada)
function SabioCampo.bonus(player: Player): number
	return if SabioCampo.active(player) then GameConfig.ModoSabio.DamageMultiplier else 1
end
function SabioCampo.leave(player: Player)
	if fields[player] then
		fields[player] = nil
		if player.Parent then
			player:SetAttribute("SabioCarga", 0)
			player:SetAttribute("SabioUntil", 0)
			player:SetAttribute("Sabio", false)
		end
	end
end

-- as duas devolvem (saiu?, espera): com `espera` a recarga é só essa, e não a da ficha
function SabioCampo.sage(player: Player, _power: any, tech: GameConfig.Technique, root: BasePart, dir: Vector3): (boolean, number?)
	if fields[player] then
		DataManager.notify(player, "O Modo Sábio já está ligado", tech.Color)
		return true, 1
	end
	if root.Anchored then
		return true, 0.6
	end
	local now = os.clock()
	fields[player] = { ready = now + tech.Charge, finish = now + tech.Charge + tech.Duration, root = root, on = false }
	player:SetAttribute("SabioCarga", workspace:GetServerTimeNow() + tech.Charge)
	tools.hold(player, root, dir, tech.Charge)
	return true, nil
end
function SabioCampo.toad(player: Player, _power: any, tech: GameConfig.Technique, root: BasePart, _dir: Vector3): (boolean, number?)
	local f = fields[player]
	if not f or not f.on then
		DataManager.notify(player, "Ligue o Modo Sábio primeiro (tecla Y)", tech.Color)
		return true, 0.6
	elseif GuardiaoCampo.active(player) then
		return true, 0.6
	end
	local time = math.min(tech.Duration, f.finish - os.clock())
	if time < tech.Charge + 3 then -- não daria tempo de lutar com ele: não gasta a recarga
		DataManager.notify(player, "O Modo Sábio já está acabando", tech.Color)
		return true, 0.6
	end
	GuardiaoCampo.call(player, tech.Id, root, time)
	return true, nil
end

function SabioCampo.step(now: number)
	for player, f in pairs(fields) do
		local data = DataManager.get(player)
		if now >= f.finish or tools.root(player) ~= f.root or not data or data.EquippedPower ~= OWNER then
			SabioCampo.leave(player)
		elseif not f.on and now >= f.ready then
			f.on = true
			player:SetAttribute("SabioCarga", 0)
			player:SetAttribute("SabioUntil", workspace:GetServerTimeNow() + f.finish - now)
			player:SetAttribute("Sabio", true)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	fields[player] = nil
end)

return SabioCampo
