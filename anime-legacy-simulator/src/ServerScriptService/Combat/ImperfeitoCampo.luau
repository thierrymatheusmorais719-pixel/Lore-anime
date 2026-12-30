--!strict
-- ImperfeitoCampo (ModuleScript) — ServerScriptService > Combat > ImperfeitoCampo
-- Guardião Imperfeito (tecla G do ArcoVoltaico, com os olhos da tecla Y acesos; não precisa do Despertar), regras do SERVIDOR. É a forma que vem ANTES do Vigia:
-- o meio corpo de ossos fica em volta de quem chamou por GameConfig.Imperfeito.Duration segundos. Enquanto ele está ali o dano recebido cai (Guarda e Duelo leem o
-- atributo) e cada clique vira um golpe do braço dele. Some quando acaba o tempo, quando os olhos apagam, quando o dono cai ou quando o Vigia inteiro chega.
-- A mesma tecla, com os ossos já em campo, traz o DESPERTO (GameConfig.ImperfeitoDesperto) e, mais uma vez, veste a ARMADURA (GameConfig.ImperfeitoArmadura):
-- a cada forma, mais tempo, mais defesa e golpes mais fortes.
-- Publica no Player: ImperfeitoUntil (hora do servidor em que ele sai; 0 = não está) e ImperfeitoFase (1 = ossos, 3 = desperto, 2 = armadura). O desenho é do ImperfeitoCliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Crateras = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crateras"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local Linha = require(script.Parent:WaitForChild("Linha"))
local Targets = require(script.Parent:WaitForChild("ArtesGuerra")).Targets
local tech, arm, plate, awake = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco, GameConfig.ImperfeitoArmadura, GameConfig.ImperfeitoDesperto
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.new(0, 4, 0)

local ImperfeitoCampo = {}
export type Tools = {
	effect: RemoteEvent,
	root: (player: Player) -> BasePart?, -- nil = morto ou sem personagem
	busy: (player: Player) -> boolean,
	hold: (player: Player, root: BasePart, dir: Vector3, time: number) -> (),
	armor: (player: Player, time: number) -> (),
	cool: (player: Player, time: number) -> (), -- segundos até a tecla valer de novo
}
type Field = { power: string, finish: number, nextAt: number, step: number, root: BasePart, stage: number, bornAt: number, stageAt: number }
local tools: Tools
local fields: { [Player]: Field } = {}

function ImperfeitoCampo.start(given: Tools)
	tools = given
end
function ImperfeitoCampo.active(player: Player): boolean
	return fields[player] ~= nil
end
function ImperfeitoCampo.leave(player: Player)
	local field = fields[player]
	if field then
		fields[player] = nil
		if player.Parent then
			player:SetAttribute("ImperfeitoUntil", 0)
			player:SetAttribute("ImperfeitoFase", 0)
			if field.stage ~= 2 then -- saiu sem vestir a armadura: falta o resto da recarga dos ossos
				tools.cool(player, math.max(0.5, field.bornAt + tech.Cooldown - os.clock()))
			end
		end
	end
end
-- o que falta para poder chamar; nil = pode
function ImperfeitoCampo.missing(player: Player): string?
	if ((player:GetAttribute("VigiaUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		return "O guardião inteiro já está em campo"
	elseif player:GetAttribute("Olho") ~= true then
		return GameConfig.OlharFases.Missing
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

-- PASSAR DE FORMA: dos ossos para o Desperto e dele para a armadura, que começa a recarga inteira da tecla
local function dress(player: Player, field: Field, root: BasePart, dir: Vector3)
	local now = os.clock()
	local last = field.stage == 3
	local plate = if last then plate else awake
	field.stage, field.finish, field.nextAt, field.step, field.stageAt = if last then 2 else 3, now + plate.Duration, now + plate.Charge + 0.3, 0, now
	local stage = field.stage
	player:SetAttribute("ImperfeitoFase", stage)
	player:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + plate.Duration)
	tools.cool(player, if last then tech.Cooldown + plate.Duration * 0.5 else plate.After)
	tools.hold(player, root, dir, plate.Charge)
	tools.armor(player, plate.Charge)
	tools.effect:FireAllClients(player, field.power, tech.Id, root.Position, dir)
	task.delay(plate.Charge, function()
		local here = tools.root(player)
		if fields[player] == field and field.stage == stage and here then
			Targets.award(player, strike(player, here.Position, Vector3.zero, plate.Blast, plate.Shock, "skill", function(rel, pad)
				return (rel * FLAT).Magnitude <= plate.Radius + pad and math.abs(rel.Y) < 30
			end))
		end
	end)
end
-- CHAMAR: as costelas fecham em volta e, na batida (Charge), os dois braços atingem quem está perto
function ImperfeitoCampo.call(player: Player, power: GameConfig.Power, root: BasePart, dir: Vector3)
	local now = os.clock()
	local old = fields[player]
	if old then
		if old.stage ~= 2 and now - old.stageAt >= (if old.stage == 1 then awake.After else plate.After) and old.power == power.Id then
			dress(player, old, root, dir)
		end
		return
	end
	local field: Field = { power = power.Id, finish = now + tech.Duration, nextAt = now + tech.Charge + 0.3, step = 0, root = root, stage = 1, bornAt = now, stageAt = now }
	fields[player] = field
	player:SetAttribute("ImperfeitoFase", 1)
	player:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + tech.Duration)
	tools.cool(player, awake.After) -- a tecla volta logo, para a próxima forma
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
	local blow = if field.stage == 2 then plate elseif field.stage == 3 then awake else arm
	field.nextAt = now + blow.Every
	field.step = field.step % 2 + 1
	local look = root.CFrame.LookVector * FLAT
	local dir = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	if target and target.alive then
		local gap = (target.root.Position - root.Position) * FLAT
		if gap.Magnitude > 0.1 and gap.Magnitude <= blow.Reach + 8 then
			dir = gap.Unit
		end
	end
	tools.effect:FireAllClients(player, field.power, "ImperfeitoSoco", root.Position, dir, field.step)
	task.delay(blow.Hit, function()
		local here = tools.root(player)
		if here and fields[player] == field then
			Crateras.trample(here.Position + dir * blow.Reach * 0.8, blow.Half * 1.4)
			Targets.award(player, math.min(1, strike(player, here.Position, dir, blow.Damage, blow.Push, "skill", function(rel, pad)
				local side = rel * FLAT
				local along = side:Dot(dir)
				return along >= -pad and along <= blow.Reach + pad and (side - dir * along).Magnitude <= blow.Half + pad and math.abs(rel.Y) < 22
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
