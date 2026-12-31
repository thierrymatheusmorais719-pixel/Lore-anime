--!strict
-- ArtesGuerra (ModuleScript) — ServerScriptService > Combat > ArtesGuerra
-- Regras das artes do poder Madaro Utchira. Roda só no SERVIDOR: alvo, dano, tempo e recarga são decididos aqui.
--   Wall     Katon: Gouka Mekyaku: parede de fogo que avança e empurra
--   Wave     Katon: Gouka Meshitsu: onda em leque que deixa os inimigos queimando
--   Twin     Tengai Shinsen: Gêmeos: dois meteoros no mesmo lugar, um depois do outro
--   Counter  Utchira Gaeshi: guarda curta que anula golpes e devolve uma onda de impacto
--   Shades   Limbo: Hengokku: cópias de quem usou atacam os inimigos por perto
--   Gaze     Noite da Lua Rubra: um inimigo fica preso numa ilusão e leva o dano quando ela se quebra
--   Eclipse  Queda do Eclipse: puxa o alvo da mira, ergue e esmaga no chão; quem está em volta leva metade
--   Eye      olhos acesos: dano maior enquanto estiverem ligados
--   Slash    Getsuga Tensho da Bankai (Ichigo): a cena inteira parado e protegido; no corte, uma onda corre para a frente
--   Cuts     Dismantle Duplo (Sukuna): cada corte de tech.Cuts sai na sua hora, em faixa reta ou em leque
--   Drain    Caminho Pretta: suga os inimigos em volta; cura, enche a energia e absorve os golpes recebidos
-- O CombatAndTrainServer confere poder equipado e recarga antes de chamar, e empresta as funções de dano (start).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local Duelo = require(script.Parent:WaitForChild("Duelo"))
local Crateras = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crateras"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))

local ArtesGuerra = {}
local FLAT = Vector3.new(1, 0, 1)
local HEAL = 0.03 -- Dreno: parte da vida que volta a cada pulso que acertou alguém
local BLOCK_ENERGY = 12 -- Dreno: energia por golpe absorvido

export type Foe = { config: GameConfig.Enemy, model: Model, humanoid: Humanoid, root: BasePart, alive: boolean, heldUntil: number, rival: Player? } -- rival = adversário no PvP
export type Combat = {
	enemies: { [Model]: Foe },
	effect: RemoteEvent,
	root: (player: Player) -> BasePart?,
	hold: (player: Player, root: BasePart, direction: Vector3, time: number) -> (),
	displace: (foe: Foe, target: Vector3, time: number) -> (),
	carry: (foe: Foe, front: Vector3, height: number, pull: number, total: number) -> Vector3?, -- nil = pesado demais
	push: (foe: Foe, from: Vector3, distance: number) -> (),
	damage: (player: Player, foe: Foe, amount: number, kind: string) -> number,
	registerHit: (player: Player, energy: number) -> (),
	amount: (player: Player, multiplier: number) -> number,
	owns: (player: Player, powerId: string) -> boolean,
	busy: (player: Player, time: number) -> (),
}
type Power = GameConfig.Power
type Tech = GameConfig.Technique
type Cast = (player: Player, power: Power, tech: Tech, root: BasePart, direction: Vector3) -> (boolean, number?)

local combat: Combat
function ArtesGuerra.start(tools: Combat)
	combat = tools
end

local ENERGY = GameConfig.Awakening.EnergyPerSkillHit

-- todos os alvos que passam no teste (`rel` = posição deles a partir de `from`): inimigos vivos e, no PvP, os adversários
type Test = (rel: Vector3, pad: number) -> boolean
local RIVAL = { IsBoss = false, Scale = 1, Name = "Jogador", IslandId = "" } :: any
local function each(player: Player, from: Vector3, test: Test): { Foe }
	local list: { Foe } = {}
	for _, foe in pairs(combat.enemies) do
		if foe.alive and test(foe.root.Position - from, GameConfig.reachOf(foe.config)) then
			table.insert(list, foe)
		end
	end
	for _, rival in ipairs(Duelo.each(player, from, test)) do
		local root = combat.root(rival)
		local model = rival.Character
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if root and model and humanoid then
			table.insert(list, { config = RIVAL, model = model, humanoid = humanoid, root = root, alive = true, heldUntil = 0, rival = rival })
		end
	end
	return list
end
local function around(player: Player, center: Vector3, radius: number): { Foe }
	return each(player, center, function(rel, pad)
		return rel.Magnitude <= radius + pad
	end)
end
-- faixa reta de `origin` para `dir`: do pé de quem usou até `length`, com `half` de cada lado
local function lane(dir: Vector3, length: number, half: number, high: number?): Test
	return function(rel, pad)
		local flat = rel * FLAT
		local along = flat:Dot(dir)
		return along >= -pad and along <= length + pad and (flat - dir * along).Magnitude <= half + pad and math.abs(rel.Y) < (high or 30)
	end
end
-- dano: `multiplier` do GameConfig, igual para inimigos e adversários (cada um com a sua conta)
local function hurt(player: Player, foe: Foe, multiplier: number, kind: string, breaks: boolean?): boolean
	if foe.rival then
		return Duelo.hit(player, foe.rival, multiplier, kind, breaks)
	end
	return combat.damage(player, foe, combat.amount(player, multiplier), kind) > 0
end
local function shove(foe: Foe, from: Vector3, distance: number)
	if foe.rival then
		Duelo.shove(foe.rival, from, distance)
	elseif foe.alive then
		combat.push(foe, from, distance)
	end
end
local function stun(foe: Foe, time: number)
	if foe.rival then
		if foe.humanoid.Health > 0 then
			combat.hold(foe.rival, foe.root, foe.root.CFrame.LookVector, time * GameConfig.Pvp.StunFactor)
		end
	else
		foe.heldUntil = math.max(foe.heldUntil, os.clock() + time)
		foe.humanoid:MoveTo(foe.root.Position)
	end
end
local function award(player: Player, hits: number)
	if hits > 0 then
		combat.registerHit(player, ENERGY * hits)
	end
end
-- as mesmas ferramentas servem às habilidades por tecla (Elementos)
ArtesGuerra.Targets = { each = each, around = around, lane = lane, hurt = hurt, shove = shove, award = award }

--------------------------------------------------------------------------------
-- MURALHA DE CHAMAS
--------------------------------------------------------------------------------
local function wall(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	combat.hold(player, root, dir, tech.Charge)
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, dir)
	task.delay(tech.Charge, function()
		if not combat.owns(player, power.Id) then
			return
		end
		local burnt: { [Model]: boolean } = {}
		local started = os.clock()
		local hits = 0
		repeat
			local front = math.min((os.clock() - started) * tech.Speed, tech.Range)
			for _, foe in ipairs(each(player, origin, function(rel, pad)
				local flat = rel * FLAT
				local along = flat:Dot(dir)
				return along >= -pad and along <= front + 3 + pad and (flat - dir * along).Magnitude <= tech.Radius + pad and math.abs(rel.Y) < 24
			end)) do
				if not burnt[foe.model] and player.Parent then -- cada um leva o fogo uma vez, quando a parede chega
					burnt[foe.model] = true
					hits += 1
					if foe.rival then
						shove(foe, foe.root.Position - dir, tech.Push)
					else
						combat.displace(foe, foe.root.Position + dir * tech.Push, 0.4)
					end
					hurt(player, foe, tech.DamageMultiplier, "skill")
				end
			end
			task.wait(0.08)
		until front >= tech.Range or not player.Parent
		if player.Parent then
			award(player, hits)
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- MARÉ DE FOGO
--------------------------------------------------------------------------------
local function wave(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	local edge = math.cos(math.rad(tech.Range / 2))
	combat.hold(player, root, dir, tech.Charge + 0.2)
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, dir)
	task.delay(tech.Charge, function()
		if not combat.owns(player, power.Id) then
			return
		end
		local caught = each(player, origin, function(rel, pad)
			local flat = rel * FLAT
			return flat.Magnitude <= tech.Radius + pad and math.abs(rel.Y) < 24 and (flat.Magnitude <= 6 + pad or flat.Unit:Dot(dir) >= edge)
		end)
		for _, foe in ipairs(caught) do
			task.delay(((foe.root.Position - origin) * FLAT).Magnitude / tech.Speed, function()
				if player.Parent and foe.alive then
					hurt(player, foe, tech.DamageMultiplier, "skill")
					shove(foe, origin, tech.Push)
				end
			end)
		end
		award(player, #caught)
		task.wait(tech.Radius / tech.Speed)
		for _ = 1, math.floor(tech.Duration / tech.TickInterval) do -- continua queimando
			task.wait(tech.TickInterval)
			if not combat.owns(player, power.Id) then
				return
			end
			for _, foe in ipairs(caught) do
				if foe.alive then
					hurt(player, foe, tech.DamageMultiplier * 0.1, "skill")
				end
			end
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- CÉUS GÊMEOS
--------------------------------------------------------------------------------
local function twin(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	local dist = tech.Range -- cai no primeiro inimigo da mira, mas nunca em cima de quem chamou
	for _, foe in ipairs(each(player, origin, function(rel, pad)
		local flat = rel * FLAT
		local along = flat:Dot(dir)
		return along > 0 and along < tech.Range and (flat - dir * along).Magnitude <= 10 + pad and math.abs(rel.Y) < 24
	end)) do
		dist = math.min(dist, ((foe.root.Position - origin) * FLAT):Dot(dir))
	end
	local center = origin + dir * math.max(dist, 20)
	combat.hold(player, root, dir, tech.Charge + 0.4)
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, center - origin)
	local pit = Crateras.prepare(center, tech.Radius)
	for n = 1, 2 do
		task.delay(tech.Charge + tech.Speed + (n - 1) * tech.TickInterval, function()
			Crateras.open(pit) -- só o primeiro abre
			if not combat.owns(player, power.Id) then
				return
			end
				local foes = around(player, center, tech.Radius * (if n == 1 then 1 else 1.25))
			for _, foe in ipairs(foes) do
				if n == 1 and not foe.config.IsBoss then
					stun(foe, tech.TickInterval) -- atordoado até o segundo
				elseif n == 2 then
					shove(foe, center, tech.Push)
				end
				hurt(player, foe, tech.DamageMultiplier, "ult")
			end
			award(player, #foes)
		end)
	end
	return true
end

--------------------------------------------------------------------------------
-- GUARDAS: Utchira Gaeshi (uma vez, devolve) e Caminho Pretta (absorve tudo enquanto dura)
--------------------------------------------------------------------------------
local function counter(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local answered = false
	local function answer(strong: boolean)
		if answered then
			return
		end
		answered = true
		local here = combat.root(player)
		if not here or not combat.owns(player, power.Id) then
			return
		end
		combat.effect:FireAllClients(player, power.Id, "EspelhoOnda", here.Position, dir, strong)
		local force = tech.DamageMultiplier * (if strong then 2 else 1)
		local foes = around(player, here.Position, tech.Radius)
		for _, foe in ipairs(foes) do
			shove(foe, here.Position, tech.Push)
			hurt(player, foe, force, "skill")
		end
		award(player, #foes)
	end
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	Guarda.raise(player, tech.Duration, function()
		answer(true)
	end)
	task.delay(tech.Duration, function()
		answer(false) -- ninguém bateu: a onda sai mais fraca
	end)
	return true
end

local function drain(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	combat.hold(player, root, dir, tech.Charge + tech.Duration)
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	Guarda.raise(player, tech.Charge + tech.Duration, function()
		combat.registerHit(player, BLOCK_ENERGY)
		combat.effect:FireAllClients(player, power.Id, "DrenoGolpe", root.Position)
	end)
	task.delay(tech.Charge, function()
		for _ = 1, math.floor(tech.Duration / tech.TickInterval) do
			local here = combat.root(player)
			if not here or not combat.owns(player, power.Id) then
				Guarda.drop(player)
				combat.effect:FireAllClients(player, power.Id, "DrenoFim", root.Position)
				return
			end
			local foes = around(player, here.Position, tech.Radius)
			table.sort(foes, function(a, b)
				return (a.root.Position - here.Position).Magnitude < (b.root.Position - here.Position).Magnitude
			end)
			local hits = 0
			for i = 1, math.min(#foes, tech.Range) do
				if hurt(player, foes[i], tech.DamageMultiplier, "skill") then
					hits += 1
				end
			end
			if hits > 0 then
				combat.registerHit(player, GameConfig.Awakening.EnergyPerHit * hits)
				local humanoid = here.Parent and here.Parent:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * HEAL)
				end
			end
			task.wait(tech.TickInterval)
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- SOMBRAS DO ALÉM
--------------------------------------------------------------------------------
local function shades(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	combat.hold(player, root, dir, tech.Charge)
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	task.delay(tech.Charge, function()
		local finish = os.clock() + tech.Duration
		local turn = 0
		while os.clock() < finish and combat.owns(player, power.Id) do
			local here = combat.root(player)
			local foes = if here then around(player, here.Position, tech.Radius) else {}
			if here and #foes > 0 then
				table.sort(foes, function(a, b)
					return (a.root.Position - here.Position).Magnitude < (b.root.Position - here.Position).Magnitude
				end)
				local who = turn % tech.Range + 1 -- uma sombra por vez, cada uma no seu alvo
				local foe = foes[turn % math.min(#foes, tech.Range) + 1]
				turn += 1
				combat.effect:FireAllClients(player, power.Id, "SombraGolpe", foe.root.Position, foe.root.Position - here.Position, who)
				task.delay(tech.TickInterval, function()
					if foe.alive and combat.owns(player, power.Id) then
						if not foe.config.IsBoss and not foe.rival then
							stun(foe, GameConfig.Combat.HitStun)
						end
						hurt(player, foe, tech.DamageMultiplier, "hit")
						shove(foe, here.Position, tech.Push)
						combat.registerHit(player, 0) -- soma combo, mas não enche a energia
					end
				end)
			end
			task.wait(tech.Speed)
		end
		combat.effect:FireAllClients(player, power.Id, "SombrasFim", root.Position)
	end)
	return true
end

--------------------------------------------------------------------------------
-- OLHAR DA ILUSÃO
--------------------------------------------------------------------------------
-- quem está mais perto e mais no centro da mira
local function aimed(player: Player, origin: Vector3, dir: Vector3, range: number): Foe?
	local best: Foe?, score = nil, math.huge
	for _, foe in ipairs(each(player, origin, function(rel, pad)
		local flat = rel * FLAT
		return rel.Magnitude <= range + pad and (flat.Magnitude <= 4 + pad or flat.Unit:Dot(dir) > 0.7)
	end)) do
		local flat = (foe.root.Position - origin) * FLAT
		local aim = if flat.Magnitude > 0.1 then flat.Unit:Dot(dir) else 1
		local s = flat.Magnitude + (1 - aim) * 90 -- perto e no centro da mira
		if s < score then
			best, score = foe, s
		end
	end
	return best
end

local function gaze(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	local best = aimed(player, origin, dir, tech.Range)
	if not best then
		return false
	end
	local foe = best :: Foe
	combat.hold(player, root, dir, tech.Charge)
	local time = tech.Duration * (if foe.config.IsBoss then tech.Speed else 1)
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, foe.root.Position - origin, foe.model, time)
	task.delay(tech.Charge, function()
		if not foe.alive or not combat.owns(player, power.Id) then
			return
		end
		if foe.rival and Guarda.block(foe.rival) then
			return
		end
		stun(foe, time)
		task.wait(time)
		if foe.alive and combat.owns(player, power.Id) then -- a ilusão se quebra
			hurt(player, foe, tech.DamageMultiplier, "ult")
			award(player, 1)
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- QUEDA DO ECLIPSE: agarra o alvo da mira, ergue e esmaga. Quem é pesado demais não sai do lugar: o eclipse cai em cima dele
--------------------------------------------------------------------------------
local FRONT, LIFT = 13, 15 -- onde ele bate (à frente de quem usou) e até que altura sobe, em studs
local function eclipse(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	local foe = aimed(player, origin, dir, tech.Range)
	if not foe then
		return false
	end
	combat.hold(player, root, dir, tech.Charge + tech.Duration + 0.25)
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, foe.root.Position - origin, foe.model, foe.config.IsBoss)
	task.delay(tech.Charge, function()
		if not foe.alive or not foe.root.Parent or not combat.owns(player, power.Id) then
			combat.effect:FireAllClients(player, power.Id, "EclipseFim", origin)
			return
		end
		local spot = foe.root.Position
		local rival = foe.rival
		if rival then
			if Guarda.block(rival) then -- defendeu: os fios se partem
				combat.effect:FireAllClients(player, power.Id, "EclipseFim", origin)
				return
			end
			-- o corpo do adversário é do aparelho dele: aqui só vão os empurrões, no mesmo tempo dos outros
			Guarda.stun(rival, tech.Duration)
			spot = origin + dir * FRONT
			local pull = (spot - foe.root.Position) * FLAT / tech.Speed
			combat.effect:FireClient(rival, nil, "", "Shove", origin, (if pull.Magnitude > 160 then pull.Unit * 160 else pull) + Vector3.new(0, 24, 0))
			task.delay(tech.Speed, function()
				combat.effect:FireClient(rival, nil, "", "Shove", origin, Vector3.new(0, 62, 0))
			end)
			task.delay(tech.Duration - 0.14, function()
				combat.effect:FireClient(rival, nil, "", "Shove", origin, Vector3.new(0, -130, 0))
			end)
		else
			stun(foe, tech.Duration)
			spot = combat.carry(foe, origin + dir * FRONT, LIFT, tech.Speed, tech.Duration) or spot
		end
		combat.effect:FireAllClients(player, power.Id, "EclipsePuxa", spot, dir, foe.model)
		task.wait(tech.Duration)
		if not combat.owns(player, power.Id) then
			return
		end
		local hits = 0
		if foe.alive and hurt(player, foe, tech.DamageMultiplier, "ult") then
			hits += 1
		end
		for _, other in ipairs(around(player, spot, tech.Radius)) do
			if other.model ~= foe.model then
				hurt(player, other, tech.DamageMultiplier * 0.5, "skill")
				shove(other, spot, tech.Push)
				hits += 1
			end
		end
		award(player, hits)
	end)
	return true
end

--------------------------------------------------------------------------------
-- OLHOS: liga e desliga. O atributo "Olho" é do servidor; o cliente só desenha
-- O Olhar da Tempestade tem FASES (GameConfig.OlharFases): cada toque acende mais uma gota (atributo "Gotas", 1 a 3) e só o toque depois da terceira
-- desperta a estrela (atributo "Olho"), que é o que o guardião pede. O toque seguinte apaga tudo
--------------------------------------------------------------------------------
local fading: { [Humanoid]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function eye(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): (boolean, number?)
	local now = workspace:GetServerTimeNow()
	if ((player:GetAttribute("VigiaUntil") or 0) :: number) > now or ((player:GetAttribute("TitanUntil") or 0) :: number) > now then
		return true -- com o gigante em campo os olhos não se apagam
	end
	local on = player:GetAttribute("Olho") ~= true
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if hum and tech.Charge > 0 and not fading[hum] then
		fading[hum] = true
		hum.Died:Once(function() -- quem cai perde os olhos
			player:SetAttribute("Gotas", 0)
			player:SetAttribute("Olho", false)
		end)
	end
	if on and tech == GameConfig.OlharTempestade then
		local phases = GameConfig.OlharFases
		local stage = ((player:GetAttribute("Gotas") or 0) :: number) + 1
		if stage <= #phases.Bonus then
			player:SetAttribute("Gotas", stage)
			combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
			return true, phases.Every
		end
	end
	player:SetAttribute("Gotas", 0)
	player:SetAttribute("Olho", on)
	if on then
		combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
		if tech.Charge > 0 then -- olhos com cena: parado e protegido até ela acabar
			combat.hold(player, root, dir, tech.Charge)
			Guarda.evade(player, tech.Charge + 0.2)
		end
	end
	return true
end

-- quanto o dano cresce com os olhos acesos (1 = nada). Só vale para o poder que tem os olhos
function ArtesGuerra.eyeBonus(player: Player, powerId: string?): number
	local stage = (player:GetAttribute("Gotas") or 0) :: number
	if player:GetAttribute("Olho") == true or stage > 0 then
		local power = GameConfig.getPower(powerId or "")
		for _, tech in ipairs(power and power.Techniques or {}) do
			if tech.Kind == "Eye" and (stage == 0 or tech == GameConfig.OlharTempestade) then
				return if stage > 0 then GameConfig.OlharFases.Bonus[stage] else tech.DamageMultiplier
			end
		end
		player:SetAttribute("Gotas", 0)
		player:SetAttribute("Olho", false) -- trocou de poder: os olhos se apagam
	end
	return 1
end

--------------------------------------------------------------------------------
-- O ATAQUE DA BANKAI (GameConfig.GetsugaFinal)
--------------------------------------------------------------------------------
local function slash(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local origin = root.Position
	local body = root.Parent
	combat.hold(player, root, dir, tech.Duration)
	Guarda.evade(player, tech.Duration + 0.2) -- a cena da câmera dura isto: ninguém apanha sem enxergar
	combat.effect:FireAllClients(player, power.Id, tech.Id, origin, dir)
	for _, foe in ipairs(each(player, origin, lane(dir, tech.Range * 0.5, tech.Radius))) do
		if not foe.rival then -- no PvP ninguém fica preso: dá para sair da frente
			stun(foe, tech.Charge + 0.3)
		end
	end
	task.delay(tech.Charge, function()
		if not combat.owns(player, power.Id) or root.Parent ~= body or not body or not body.Parent then
			return
		end
		local caught = 0
		local struck: { [Model]: boolean } = {}
		local started = os.clock()
		repeat
			local front = math.min((os.clock() - started) * tech.Speed + 10, tech.Range)
			for _, foe in ipairs(each(player, origin, lane(dir, front, tech.Radius))) do
				if not struck[foe.model] and player.Parent then -- cada um uma vez, quando a onda chega
					struck[foe.model] = true
					caught += 1
					hurt(player, foe, tech.DamageMultiplier, "ult", true)
					shove(foe, foe.root.Position - dir, tech.Push)
				end
			end
			task.wait(0.05)
		until front >= tech.Range or not player.Parent
		if player.Parent then
			award(player, math.min(caught, 4))
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- CORTES EM SEQUÊNCIA (GameConfig.CorteDuplo)
--------------------------------------------------------------------------------
local function fan(dir: Vector3, length: number, degrees: number): Test -- leque aberto para `dir`; quem está colado em quem usou também leva
	local edge = math.cos(math.rad(degrees / 2))
	return function(rel, pad)
		local flat = rel * FLAT
		local far = flat.Magnitude
		return far <= length + pad and math.abs(rel.Y) < 20 and (far <= pad + 3 or flat:Dot(dir) >= far * edge)
	end
end
local function cuts(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local body = root.Parent
	combat.hold(player, root, dir, tech.Duration)
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	local energized = 0
	for _, cut in ipairs(tech.Cuts or {}) do
		task.delay(cut.At, function()
			local human = body and body:FindFirstChildOfClass("Humanoid")
			if not player.Parent or not combat.owns(player, power.Id) or root.Parent ~= body or not human or human.Health <= 0 then
				return
			end
			local from, caught = root.Position, 0
			for _, foe in ipairs(each(player, from, if cut.Arc then fan(dir, cut.Range, cut.Arc) else lane(dir, cut.Range, cut.Width))) do
				caught += 1
				hurt(player, foe, cut.Damage, "skill", false)
				if cut.Push > 0 then
					shove(foe, from, cut.Push)
				end
			end
			local gain = math.min(caught, 4 - energized) -- a arte inteira rende no máximo a energia de quatro acertos
			energized += gain
			award(player, gain)
		end)
	end
	return true
end

ArtesGuerra.casts = { Slash = slash, Cuts = cuts, Wall = wall, Wave = wave, Twin = twin, Counter = counter, Shades = shades, Gaze = gaze, Drain = drain, Eclipse = eclipse, Eye = eye } :: { [string]: Cast }

--------------------------------------------------------------------------------
-- ARSENAL DO COLOSSO (GameConfig.Arsenal). `inField` = o Colosso ainda é o mesmo que começou o golpe
--------------------------------------------------------------------------------
function ArtesGuerra.arsenal(player: Player, power: Power, art: GameConfig.TitanArt, root: BasePart, dir: Vector3, inField: () -> boolean)
	local origin = root.Position
	local function strike(from: Vector3, multiplier: number, kind: string, test: Test, skip: { [Model]: boolean }?): number
		local hits = 0
		for _, foe in ipairs(each(player, from, test)) do
			if not (skip and skip[foe.model]) then
				if skip then
					skip[foe.model] = true
				end
				hurt(player, foe, multiplier, kind)
				shove(foe, from, art.Push)
				hits += 1
			end
		end
		return hits
	end
	local function round(radius: number): Test
		return function(rel, pad)
			return (rel * FLAT).Magnitude <= radius + pad and math.abs(rel.Y) < 45
		end
	end
	local function fan(reach: number, degrees: number): Test
		local edge = math.cos(math.rad(degrees / 2))
		return function(rel, pad)
			local flat = rel * FLAT
			return flat.Magnitude <= reach + pad and math.abs(rel.Y) < 45 and (flat.Magnitude <= 9 + pad or flat.Unit:Dot(dir) >= edge)
		end
	end
	combat.hold(player, root, dir, if art.Shape == "Dash" then art.Charge else art.Charge + 0.45)
	combat.effect:FireAllClients(player, power.Id, "Arsenal", origin, dir, art.Id)
	if art.Shape == "Supreme" then
		for _, at in ipairs(GameConfig.SupremeCuts) do
			task.delay(at, function()
				if inField() then
					award(player, strike(origin, art.DamageMultiplier * 0.25, "skill", fan(art.Width * 0.8, 160)))
				end
			end)
		end
	end
	task.delay(art.Charge, function()
		if not inField() then
			return
		end
		if art.Shape == "Arc" then
			award(player, strike(origin, art.DamageMultiplier, "ult", fan(art.Range, art.Width)))
		elseif art.Shape == "Round" or art.Shape == "Supreme" then
			award(player, strike(origin + dir * art.Range, art.DamageMultiplier, "ult", round(art.Width)))
		else -- Lane e Dash: cada um leva o golpe uma vez, quando ele passa
			local struck: { [Model]: boolean } = {}
			local started, hits = os.clock(), 0
			local front = 0
			repeat
				front = math.min((os.clock() - started) * art.Speed, art.Range)
				hits += strike(origin, art.DamageMultiplier * (if art.Shape == "Dash" then 0.6 else 1), "ult", lane(dir, front + 4, art.Width), struck)
				task.wait(0.05)
			until front >= art.Range or not inField()
			if art.Shape == "Dash" and inField() then
				local here = combat.root(player)
				-- o corte final sai de onde a pessoa chegou, mas nunca além do que a investida permite
				if here and ((here.Position - origin) * FLAT).Magnitude <= art.Range + 14 then
					hits += strike(here.Position, art.DamageMultiplier, "ult", fan(art.Width * 2.2, 200))
				end
			end
			award(player, hits)
		end
	end)
end

return ArtesGuerra
