--!strict
-- ImperfeitoCampo (ModuleScript) — ServerScriptService > Combat > ImperfeitoCampo
-- Guardião Imperfeito (tecla G do ArcoVoltaico, com os olhos da tecla Y acesos; não precisa do Despertar), regras do SERVIDOR. É a forma que vem ANTES do Vigia:
-- o meio corpo de ossos fica em volta de quem chamou por GameConfig.Imperfeito.Duration segundos. Enquanto ele está ali o dano recebido cai (Guarda e Duelo leem o
-- atributo) e cada clique vira um golpe do braço dele. Some quando acaba o tempo, quando os olhos apagam, quando o dono cai ou quando o Vigia inteiro chega.
-- Publica no Player: ImperfeitoUntil (hora do servidor em que ele sai; 0 = não está). O desenho é do ImperfeitoCliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local Linha = require(script.Parent:WaitForChild("Linha"))
local Targets = require(script.Parent:WaitForChild("ArtesGuerra")).Targets
local tech, arm = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.new(0, 4, 0)

local ImperfeitoCampo = {}
export type Tools = {
	effect: RemoteEvent,
	root: (player: Player) -> BasePart?, -- nil = morto ou sem personagem
	busy: (player: Player) -> boolean,
	hold: (player: Player, root: BasePart, dir: Vector3, time: number) -> (),
	armor: (player: Player, time: number) -> (),
}
type Field = { power: string, finish: number, nextAt: number, step: number, root: BasePart }
local tools: Tools
local fields: { [Player]: Field } = {}

function ImperfeitoCampo.start(given: Tools)
	tools = given
end
function ImperfeitoCampo.active(player: Player): boolean
	return fields[player] ~= nil
end
function ImperfeitoCampo.leave(player: Player)
	if fields[player] then
		fields[player] = nil
		if player.Parent then
			player:SetAttribute("ImperfeitoUntil", 0)
		end
	end
end
-- o que falta para poder chamar; nil = pode
function ImperfeitoCampo.missing(player: Player): string?
	if ((player:GetAttribute("VigiaUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		return "O guardião inteiro já está em campo"
	elseif player:GetAttribute("Olho") ~= true then
		return "Ative primeiro os olhos (tecla " .. GameConfig.OlharTempestade.Key.Name .. ")"
	end
	return nil
end

local function strike(player: Player, from: Vector3, dir: Vector3, damage: number, push: number, kind: string, test: (Vector3, number) -> boolean): number
	local hits = 0
	for _, foe in ipairs(Targets.each(player, from, test)) do
		if Linha.clear(from + UP, foe.root.Position) then
			Targets.hurt(player, foe, damage, kind)
			Targets.shove(foe, from - dir, push)
			hits += 1
		end
	end
	return hits
end

-- CHAMAR: as costelas fecham em volta e, na batida (Charge), os dois braços atingem quem está perto
function ImperfeitoCampo.call(player: Player, power: GameConfig.Power, root: BasePart, dir: Vector3)
	local now = os.clock()
	local field: Field = { power = power.Id, finish = now + tech.Duration, nextAt = now + tech.Charge + 0.3, step = 0, root = root }
	fields[player] = field
	player:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + tech.Duration)
	tools.hold(player, root, dir, tech.Charge)
	tools.armor(player, tech.Charge)
	tools.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	task.delay(tech.Charge, function()
		local here = tools.root(player)
		if fields[player] ~= field or not here then
			return
		end
		Targets.award(player, strike(player, here.Position, Vector3.zero, tech.DamageMultiplier, tech.Push, "skill", function(rel, pad)
			return (rel * FLAT).Magnitude <= tech.Radius + pad and math.abs(rel.Y) < 20
		end))
	end)
end

-- UM CLIQUE: o braço da vez soca à frente. false = ainda não pode
function ImperfeitoCampo.punch(player: Player, root: BasePart, target: { alive: boolean, root: BasePart }?): boolean
	local field = fields[player]
	local now = os.clock()
	if not field or now < field.nextAt or tools.busy(player) then
		return false
	end
	field.nextAt = now + arm.Every
	field.step = field.step % 2 + 1
	local look = root.CFrame.LookVector * FLAT
	local dir = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	if target and target.alive then
		local gap = (target.root.Position - root.Position) * FLAT
		if gap.Magnitude > 0.1 and gap.Magnitude <= arm.Reach + 8 then
			dir = gap.Unit
		end
	end
	tools.effect:FireAllClients(player, field.power, "ImperfeitoSoco", root.Position, dir, field.step)
	task.delay(arm.Hit, function()
		local here = tools.root(player)
		if here and fields[player] == field then
			Targets.award(player, math.min(1, strike(player, here.Position, dir, arm.Damage, arm.Push, "skill", function(rel, pad)
				local side = rel * FLAT
				local along = side:Dot(dir)
				return along >= -pad and along <= arm.Reach + pad and (side - dir * along).Magnitude <= arm.Half + pad and math.abs(rel.Y) < 18
			end)))
		end
	end)
	return true
end

-- confere quem ainda pode ter o guardião
function ImperfeitoCampo.step(now: number)
	for player, field in pairs(fields) do
		local data = DataManager.get(player)
		if now >= field.finish or player:GetAttribute("Olho") ~= true or tools.root(player) ~= field.root or not data or data.EquippedPower ~= field.power then
			ImperfeitoCampo.leave(player)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	fields[player] = nil
end)

return ImperfeitoCampo
