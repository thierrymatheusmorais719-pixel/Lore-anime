--!strict
-- GuardiaoCampo (ModuleScript) — ServerScriptService > Combat > GuardiaoCampo
-- Os guardiões do Despertar (GameConfig.Guardioes: Kakashi, Shisui e Ituchi), regras do SERVIDOR. O guardião vem com a tecla Ctrl e fica enquanto o Despertar durar: o dano
-- recebido cai (Guarda e Duelo leem o atributo), a chegada empurra quem está perto e cada clique vira um golpe dele, com recarga contada aqui.
-- O Gamabunta (Modo Sábio) e a Kurama (Modo Rikudou), do SabioCampo, usam as mesmas regras.
-- Publica no Player: Guardiao (qual é) e GuardiaoUntil (hora do servidor em que ele sai; 0 = não está). O desenho é do GuardiaoCliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Crateras = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crateras"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local Linha = require(script.Parent:WaitForChild("Linha"))
local Targets = require(script.Parent:WaitForChild("ArtesGuerra")).Targets
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.new(0, 4, 0)

local GuardiaoCampo = {}
export type Tools = {
	effect: RemoteEvent,
	root: (player: Player) -> BasePart?, -- nil = morto ou sem personagem
	busy: (player: Player) -> boolean,
}
type Field = { power: string, needs: string, rule: GameConfig.Guardian, finish: number, nextAt: number, step: number, root: BasePart }
local tools: Tools
local fields: { [Player]: Field } = {}

function GuardiaoCampo.start(given: Tools)
	tools = given
end
function GuardiaoCampo.active(player: Player): boolean
	return fields[player] ~= nil
end
function GuardiaoCampo.leave(player: Player)
	if fields[player] then
		fields[player] = nil
		if player.Parent then
			player:SetAttribute("GuardiaoUntil", 0)
		end
	end
end

local function strike(player: Player, from: Vector3, dir: Vector3, damage: number, push: number, test: (Vector3, number) -> boolean): number
	local hits = 0
	for _, foe in ipairs(Targets.each(player, from, test)) do
		if Linha.clear(from + UP, foe.root.Position) then
			Targets.hurt(player, foe, damage, "skill")
			Targets.shove(foe, from - dir, push)
			hits += 1
		end
	end
	return hits
end

-- vem junto com o Despertar; poder sem guardião não faz nada
function GuardiaoCampo.call(player: Player, id: string, root: BasePart, time: number)
	local rule = GameConfig.Guardioes[id]
	if not rule then
		return
	end
	local now = os.clock()
	local field: Field = { power = rule.Power or id, needs = rule.Needs or "Awakened", rule = rule, finish = now + time, nextAt = now + rule.Charge + 0.3, step = 0, root = root }
	fields[player] = field
	player:SetAttribute("Guardiao", id)
	player:SetAttribute("GuardiaoTempo", time) -- quanto ele vai ficar: por aqui a tela sabe se ele acabou de chegar
	player:SetAttribute("GuardiaoUntil", workspace:GetServerTimeNow() + time)
	task.delay(rule.Charge, function()
		local here = tools.root(player)
		if fields[player] == field and here then
			Targets.award(player, strike(player, here.Position, Vector3.zero, rule.Blast, rule.Shock, function(rel, pad)
				return (rel * FLAT).Magnitude <= rule.Radius + pad and math.abs(rel.Y) < 30
			end))
		end
	end)
end

-- UM CLIQUE: o braço da vez bate à frente. false = ainda não pode
function GuardiaoCampo.punch(player: Player, root: BasePart, target: { alive: boolean, root: BasePart }?): boolean
	local field = fields[player]
	local now = os.clock()
	if not field or now < field.nextAt or tools.busy(player) then
		return false
	end
	local rule = field.rule
	field.nextAt = now + rule.Every
	field.step = field.step % 2 + 1
	local look = root.CFrame.LookVector * FLAT
	local dir = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	if target and target.alive then
		local gap = (target.root.Position - root.Position) * FLAT
		if gap.Magnitude > 0.1 and gap.Magnitude <= rule.Reach + 8 then
			dir = gap.Unit
		end
	end
	tools.effect:FireAllClients(player, field.power, "DonoSoco", root.Position, dir, field.step)
	task.delay(rule.Hit, function()
		local here = tools.root(player)
		if here and fields[player] == field then
			Crateras.trample(here.Position + dir * rule.Reach * 0.72, rule.Half * 1.6)
			Targets.award(player, math.min(1, strike(player, here.Position, dir, rule.Damage, rule.Push, function(rel, pad)
				local side = rel * FLAT
				local along = side:Dot(dir)
				return along >= -pad and along <= rule.Reach + pad and (side - dir * along).Magnitude <= rule.Half + pad and math.abs(rel.Y) < 26
			end)))
		end
	end)
	return true
end

-- confere quem ainda pode ter o guardião
function GuardiaoCampo.step(now: number)
	for player, field in pairs(fields) do
		local data = DataManager.get(player)
		if now >= field.finish or player:GetAttribute(field.needs) ~= true or tools.root(player) ~= field.root or not data or data.EquippedPower ~= field.power then
			GuardiaoCampo.leave(player)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	fields[player] = nil
end)

return GuardiaoCampo
