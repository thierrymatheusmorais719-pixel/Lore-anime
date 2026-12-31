--!strict
-- Elementos (ModuleScript) — ServerScriptService > Combat > Elementos
-- Regras das habilidades de PowerConfig (teclas Z X C V F). Roda só no SERVIDOR: poder equipado, fôlego, recarga, alvo, dano e efeito
-- de estado são decididos aqui. O cliente recebe só o que precisa desenhar (VfxElementos).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local CargaConfig = require(Modules:WaitForChild("CargaConfig"))
local Coreo = require(Modules:WaitForChild("Coreo"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local ArtesGuerra = require(script.Parent:WaitForChild("ArtesGuerra"))
local Bencao = require(script.Parent:WaitForChild("Bencao"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Stamina = require(script.Parent:WaitForChild("Stamina"))
local StatusEffect = require(script.Parent:WaitForChild("StatusEffect"))

local Elementos = {}
type Ability = PowerConfig.Ability
type Foe = ArtesGuerra.Foe
local Aereo = require(script.Parent:WaitForChild("Aereo"))
local Linha = require(script.Parent:WaitForChild("Linha"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))
local VigiaCampo = require(script.Parent:WaitForChild("VigiaCampo"))
local Quebraveis = require(ServerScriptService:WaitForChild("World"):WaitForChild("Quebraveis"))
local Crateras = require(ServerScriptService:WaitForChild("World"):WaitForChild("Crateras"))
local FLAT = Vector3.new(1, 0, 1)
local Targets = ArtesGuerra.Targets
local combat: ArtesGuerra.Combat

local readyAt: { [Player]: { [string]: number } } = {}

function Elementos.start(tools: ArtesGuerra.Combat)
	combat = tools
end

type Cast = { player: Player, power: GameConfig.Power, ability: Ability, root: BasePart, dir: Vector3, size: number, extra: number, scale: number, grow: number }

local function show(c: Cast, origin: Vector3, more: any, time: number?)
	combat.effect:FireAllClients(c.player, c.power.Id, c.ability.Id, origin, c.dir, more, time, c.grow)
end
local function alive(c: Cast): boolean
	return combat.owns(c.player, c.power.Id)
end

-- dano, empurrão e efeito de estado em um alvo. `push` = empurrão só deste acerto (o normal é o Push da habilidade)
local function strike(c: Cast, foe: Foe, from: Vector3, share: number?, push: number?): boolean
	local a = c.ability
	if not Linha.clear(from, foe.root.Position) then
		return false -- há uma parede no meio
	end
	local multiplier = a.Damage * c.scale * (share or 1)
	if multiplier <= 0 or not Targets.hurt(c.player, foe, multiplier, if a.Slot == "V" then "ult" else "skill", a.Breaks) then
		return false
	end
	if (a :: any).Pull and not push then
		local delta=(foe.root.Position-from)*FLAT
		if delta.Magnitude>1 then Targets.shove(foe,foe.root.Position+delta,math.min(18,delta.Magnitude)) end
	elseif (push or a.Push) > 0 then
		Targets.shove(foe, from, push or a.Push)
	end
	if a.Status then
		if foe.rival then
			StatusEffect.strike(c.player, foe.rival, a.Status)
		else
			StatusEffect.apply(c.player, foe :: any, a.Status, combat.amount(c.player, multiplier), from)
		end
	end
	local blessed = Bencao.status(c.player) -- a chama da bênção queima junto com qualquer golpe
	if blessed and blessed ~= a.Status then
		if foe.rival then
			StatusEffect.strike(c.player, foe.rival, blessed)
		else
			StatusEffect.apply(c.player, foe :: any, blessed, combat.amount(c.player, multiplier), from)
		end
	end
	return true
end
local function strikeAll(c: Cast, foes: { Foe }, from: Vector3, share: number?, push: number?): number
	local hits = 0
	for _, foe in ipairs(foes) do
		if strike(c, foe, from, share, push) then
			hits += 1
		end
	end
	Targets.award(c.player, hits)
	return hits
end

-- golpe forte também quebra o que é quebrável no cenário (volta sozinho depois)
local function smash(c: Cast, at: Vector3)
	if c.ability.Damage * c.ability.Hits >= 9 then
		Quebraveis.shatter(at, math.min(c.size, 40))
	end
	local a: any = c.ability
	if a.Arrasa then -- árvores, pedras e enfeites em volta também são arrancados (e voltam depois)
		Quebraveis.shatter(at, math.min(c.size, 40))
		Crateras.sweep(at, math.min(c.size * 0.7, 24) * a.Arrasa, CargaConfig.Drag.Widest, a.Pull == true)
	end
end

-- para onde dá para avançar: para antes de paredes
local function reachOf(origin: Vector3, dir: Vector3, range: number): number
	local walls = Linha.params()
	local free = range
	for _, up in ipairs({ -0.5, 1.6 }) do
		local wall = workspace:Raycast(origin + Vector3.new(0, up, 0), dir * range, walls)
		if wall then
			free = math.min(free, math.max(0, (wall.Position - origin).Magnitude - 2.5))
		end
	end
	return free
end

-- primeiro inimigo na linha: a distância em que o projétil explode
local function meet(c: Cast, origin: Vector3, half: number): number
	local best = c.ability.Range
	for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, c.ability.Range, half))) do
		local along = ((foe.root.Position - origin) * FLAT):Dot(c.dir)
		best = math.min(best, math.max(3, along - (foe.config.Reach or 0)))
	end
	return best
end

-- tiro da boca do guardião: passa por quem está perto e estoura no primeiro inimigo depois de From (ou no fim do alcance)
type Boca = { From: number, Range: number, Speed: number }
local function beyond(c: Cast, origin: Vector3, far: Boca): number
	local best = far.Range
	for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, far.Range, c.size * 0.4))) do
		local along = ((foe.root.Position - origin) * FLAT):Dot(c.dir) - (foe.config.Reach or 0)
		if along >= far.From then
			best = math.min(best, along)
		end
	end
	return best
end
-- a viagem dela: acerta uma vez cada inimigo por onde passa. Espera até chegar
local function sweepTo(c: Cast, origin: Vector3, dist: number, speed: number, hit: { [any]: boolean })
	local started = os.clock()
	repeat
		task.wait(0.1)
		local front = math.min(dist, (os.clock() - started) * speed)
		local foes = {}
		if alive(c) then
			for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, front, c.size * 0.4))) do
				if not hit[foe.root] then
					hit[foe.root] = true
					table.insert(foes, foe)
				end
			end
			if #foes > 0 then
				strikeAll(c, foes, origin)
			end
		end
	until front >= dist
end

--------------------------------------------------------------------------------
-- AS FORMAS
--------------------------------------------------------------------------------
local shapes: { [string]: (c: Cast) -> boolean } = {}

function shapes.Bolt(c)
	local a = c.ability
	local count = a.Hits + c.extra
	combat.hold(c.player, c.root, c.dir, a.CastTime)
	local goals = {}
	for i = 1, count do
		goals[i] = 0
	end
	local origin = c.root.Position
	local dist = meet(c, origin, c.size * 0.6)
	show(c, origin, dist, count)
	for i = 1, count do
		task.delay(a.CastTime + (i - 1) * a.Interval + dist / a.Speed, function()
			if alive(c) then
				local at = origin + c.dir * dist
				strikeAll(c, Targets.around(c.player, at, c.size), origin)
			end
		end)
	end
	return true
end

-- CORRIDA COM O GOLPE NA MÃO: quem usa anda para onde quiser, bem mais rápido, e o golpe estoura no primeiro alvo (ou parede) que tocar.
-- Quem decide a velocidade, o toque e o fim é o servidor; o cliente só desenha
local function run(c: Cast): boolean
	local a = c.ability
	local rule = a.Corre :: { Time: number, Touch: number }
	local root = c.root
	local body = root.Parent
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.SeatPart then
		return false
	end
	local function look(): Vector3
		local flat = root.CFrame.LookVector * FLAT
		return if flat.Magnitude > 0.05 then flat.Unit else c.dir
	end
	local function runs(): boolean
		return alive(c) and root.Parent == body and humanoid.Health > 0
	end
	Guarda.armor(c.player, a.CastTime + rule.Time)
	combat.busy(c.player, a.CastTime + 0.1)
	show(c, root.Position, rule.Time, a.CastTime)
	task.spawn(function()
		task.wait(a.CastTime)
		local walls = Linha.params()
		Speeds.set(humanoid, "Corrida", math.clamp(a.Speed / math.max(humanoid.WalkSpeed, 1), 1, 4))
		local finish = os.clock() + rule.Time
		local met = false
		while runs() and os.clock() < finish and not met do
			combat.busy(c.player, 0.15) -- com a mão ocupada não soca nem usa outro golpe
			local dir = look()
			for _, foe in ipairs(Targets.around(c.player, root.Position + dir * 2.5, rule.Touch)) do
				if Linha.clear(root.Position, foe.root.Position) then
					met = true
					break
				end
			end
			met = met or workspace:Raycast(root.Position, dir * 4, walls) ~= nil
			if not met then
				task.wait(0.05)
			end
		end
		Speeds.set(humanoid, "Corrida", 1)
		if not met or not runs() then -- acabou o tempo, trocou de poder ou caiu: os raios só apagam
			combat.effect:FireAllClients(c.player, c.power.Id, a.Id, root.Position, c.dir, "fim")
			return
		end
		c.dir = look()
		combat.hold(c.player, root, c.dir, 0.32)
		local spot = root.Position + c.dir * 4
		show(c, spot, "bate", c.size)
		smash(c, spot)
		strikeAll(c, Targets.around(c.player, spot, c.size), root.Position)
	end)
	return true
end

function shapes.Dash(c)
	local a = c.ability
	if a.Corre then
		return run(c)
	end
	local origin = c.root.Position
	local dist = reachOf(origin, c.dir, a.Range)
	local time = math.max(0.12, dist / a.Speed)
	Guarda.evade(c.player, time + 0.1)
	combat.busy(c.player, time)
	show(c, origin, dist, time)
	local hit: { [Model]: boolean } = {}
	task.spawn(function()
		local started, hits = os.clock(), 0
		repeat
			local front = math.min(1, (os.clock() - started) / time) * dist
			for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, front, c.size))) do
				if not hit[foe.model] then
					hit[foe.model] = true
					if strike(c, foe, origin + c.dir * (front - 6)) then
						hits += 1
					end
				end
			end
			task.wait(0.05)
		until os.clock() - started > time + 0.05 or not alive(c)
		Targets.award(c.player, hits)
	end)
	return true
end

function shapes.Blink(c)
	local origin = c.root.Position
	local dist = reachOf(origin, c.dir, c.ability.Range)
	local goal = origin + c.dir * dist
	Guarda.evade(c.player, 0.3)
	show(c, origin, dist)
	c.root.CFrame = CFrame.lookAt(goal, goal + c.dir)
	c.root.AssemblyLinearVelocity = Vector3.zero
	strikeAll(c, Targets.each(c.player, origin, Targets.lane(c.dir, dist, c.size)), origin)
	return true
end

-- prende quem está na área por `time` segundos
local function seize(c: Cast, foes: { Foe }, time: number)
	for _, foe in ipairs(foes) do
		if foe.rival then
			StatusEffect.strike(c.player, foe.rival, "Atordoado")
		else
			foe.heldUntil = math.max(foe.heldUntil, os.clock() + time)
			foe.humanoid:MoveTo(foe.root.Position)
		end
	end
end

-- EXPANSÃO DE DOMÍNIO: abre em volta de quem usa. Quem está dentro fica preso e leva um pulso a cada Interval. Cai antes da hora se o dono
-- morrer, sair de dentro ou trocar de poder
local WIDEST = 46 -- a cúpula não passa disto, nem carregada
local function domain(c: Cast): boolean
	local a = c.ability
	local center, radius = c.root.Position, math.min(c.size, WIDEST)
	combat.hold(c.player, c.root, c.dir, a.CastTime + 0.25)
	show(c, center, radius, a.CastTime)
	local function stands(): boolean
		local here = combat.root(c.player)
		if alive(c) and here and (here.Position - center).Magnitude <= radius + 4 then
			return true
		end
		combat.effect:FireAllClients(c.player, c.power.Id, a.Id, center, c.dir, "fim")
		return false
	end
	task.delay(a.CastTime, function()
		if not stands() then
			return
		end
		for i = 1, a.Hits do
			task.wait(a.Interval)
			if not stands() then
				return
			end
			local hits = 0
			local foes = Targets.around(c.player, center, radius)
			local rivals: { Foe } = {}
			if a.Preso and i * a.Interval > a.Preso then -- domínio longo: jogador só fica preso no começo, depois pode lutar ou fugir; inimigo continua preso
				for k = #foes, 1, -1 do
					if foes[k].rival then
						table.insert(rivals, table.remove(foes, k) :: Foe)
					end
				end
			end
			seize(c, foes, a.Interval + 0.2)
			table.move(rivals, 1, #rivals, #foes + 1, foes)
			for _, foe in ipairs(foes) do
				if strike(c, foe, foe.root.Position) then -- lá dentro não há parede que proteja
					hits += 1
				end
			end
			Targets.award(c.player, math.min(hits, 2))
		end
	end)
	return true
end

-- CENA LONGA: quem estava na área quando começou fica preso até a batida; quem chega depois só leva o dano. Morrer ou trocar de poder cancela
local function scene(c: Cast): boolean
	local a = c.ability
	local cena = a.Cena :: { After: number, Evade: boolean?, Rivals: number? }
	local center = c.root.Position + c.dir * a.Range
	combat.hold(c.player, c.root, c.dir, a.CastTime + cena.After)
	Guarda.armor(c.player, a.CastTime + cena.After)
	if cena.Evade then
		Guarda.evade(c.player, a.CastTime + 0.5) -- a cena é longa: ninguém é derrotado no meio dela
	end
	show(c, center, c.size, a.CastTime)
	local caught: { [Model]: boolean } = {}
	for _, foe in ipairs(Targets.around(c.player, center, c.size)) do
		caught[foe.model] = true
	end
	task.spawn(function()
		local started = os.clock()
		while alive(c) do
			local left = a.CastTime - (os.clock() - started)
			if left <= 0.02 then
				break
			end
			local held = {}
			for _, foe in ipairs(Targets.around(c.player, center, c.size + 6)) do
				if caught[foe.model] and (not foe.rival or left <= (cena.Rivals or math.huge)) then
					table.insert(held, foe)
				end
			end
			seize(c, held, 0.7)
			task.wait(math.min(0.5, left))
		end
		if alive(c) then
			smash(c, center)
			strikeAll(c, Targets.around(c.player, center, c.size), center + Vector3.new(0, 6, 0))
		end
	end)
	return true
end

-- as lâminas do gigante descem do alto: pegam tudo na frente dele, dos pés até a ponta, e só um teto protege
local function giant(c: Cast): boolean
	local a, rule = c.ability, GameConfig.Vigia
	local cast = if VigiaCampo.active(c.player) then a.CastTime else rule.Arrive -- a primeira vez tem a chegada dele
	combat.hold(c.player, c.root, c.dir, cast + 0.1)
	if cast == rule.Arrive then
		Guarda.evade(c.player, cast + (a.Hits - 1) * a.Interval + 0.3) -- ninguém é derrotado no meio da própria cena
	end
	local origin = c.root.Position
	show(c, origin + c.dir * rule.Reach, c.size, cast)
	task.delay(cast, function()
		for i = 1, a.Hits do
			if not alive(c) then
				return
			end
			if i == a.Hits then
				smash(c, origin + c.dir * rule.Reach)
			end
			local hits = 0
			for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, rule.Reach + c.size, math.max(rule.Half, c.size), rule.MaxHeight))) do
				if strike(c, foe, foe.root.Position - c.dir + Vector3.new(0, 40, 0)) then
					hits += 1
				end
			end
			Targets.award(c.player, math.min(hits, 4)) -- a área é enorme: não enche a energia de uma vez
			if i < a.Hits then
				task.wait(a.Interval)
			end
		end
	end)
	return true
end

function shapes.Burst(c)
	local a = c.ability
	if a.Gigante then
		return giant(c)
	end
	if a.Dominio then
		return domain(c)
	elseif a.Cena then
		return scene(c)
	end
	combat.hold(c.player, c.root, c.dir, a.CastTime + 0.1 + (a.Firma or 0))
	local center = c.root.Position + (if a.Reto then Vector3.zero else c.dir * a.Range)
	if a.Prende then -- mira na cabeça de quem está mais perto do meio
		local best = math.huge
		local goal = center
		for _, foe in ipairs(Targets.around(c.player, center, c.size)) do
			local gap = ((foe.root.Position - center) * FLAT).Magnitude
			if gap < best and Linha.clear(c.root.Position, foe.root.Position) then
				best, goal = gap, foe.root.Position
			end
		end
		local way = (goal - c.root.Position) * FLAT
		if way.Magnitude > 2 then
			center, c.dir = goal, way.Unit
			c.root.CFrame = CFrame.lookAt(c.root.Position, c.root.Position + c.dir)
		end
	end
	show(c, center, c.size, a.CastTime)
	local last = a.Fecha
	if last then
		Guarda.armor(c.player, a.CastTime + (a.Firma or 0))
	end
	if a.Prende then
		seize(c, Targets.around(c.player, center, c.size), a.CastTime + 0.25)
	end
	task.delay(a.CastTime, function()
		if alive(c) and not last then
			smash(c, center)
		end
		for i = 1, a.Hits do
			if not alive(c) then
				return
			end
			local foes = if a.Reto then Targets.each(c.player, center, Targets.lane(c.dir, a.Range, c.size)) else Targets.around(c.player, center, c.size)
			local from = if a.Range > 0 then center - c.dir * 0.5 else center
			if last and i == a.Hits then -- a última pancada é a que quebra tudo e joga longe
				smash(c, center)
				strikeAll(c, foes, from, last.Share, last.Push)
				return
			end
			if a.Prende then -- outro jogador só fica preso na primeira vez (seize, lá em cima)
				local held = {}
				for _, foe in ipairs(foes) do
					if not foe.rival then
						table.insert(held, foe)
					end
				end
				seize(c, held, a.Interval + 0.25)
			end
			strikeAll(c, foes, from)
			if i < a.Hits then
				task.wait(a.Interval)
			end
		end
	end)
	return true
end

function shapes.Lane(c)
	local a = c.ability
	local drop = a.Queda
	combat.hold(c.player, c.root, c.dir, a.CastTime + (if drop then drop.Wait + 0.5 else a.Firma or 0))
	local origin = c.root.Position
	show(c, origin, c.size, a.CastTime)
	if drop then -- segundo tempo: a pancada de cima para baixo
		task.delay(a.CastTime + drop.Wait, function()
			if alive(c) then
				local spot = origin + c.dir * drop.Range
				smash(c, spot)
				strikeAll(c, Targets.around(c.player, spot, drop.Size * c.size / a.Size), spot + Vector3.new(0, 5, 0), drop.Share)
			end
		end)
	end
	task.delay(a.CastTime, function()
		local done: { [Model]: boolean } = {}
		local started, hits, swept = os.clock(), 0, 4
		local first: Foe? = nil
		repeat
			if not alive(c) then
				break
			end
			local front = math.min(a.Range, (os.clock() - started) * a.Speed + 4)
			if (a :: any).Arrasa and front >= swept then -- a esfera apaga o cenário por onde passa
				swept = front + c.size * 0.8
				smash(c, origin + c.dir * front)
			end
			for _, foe in ipairs(Targets.each(c.player, origin, Targets.lane(c.dir, front, c.size))) do
				if not done[foe.model] then
					done[foe.model] = true
					if strike(c, foe, origin) then
						hits += 1
						first = first or foe
					end
				end
			end
			task.wait(0.06)
		until front >= a.Range or (a.Esmaga ~= nil and first ~= nil)
		Targets.award(c.player, hits)
		local crush = a.Esmaga
		if crush and alive(c) then -- as mãos brotam do chão embaixo do primeiro que foi pego (ou no fim do caminho)
			local spot = if first then first.root.Position else origin + c.dir * a.Range
			seize(c, Targets.around(c.player, spot, crush.Size), crush.Wait + 0.2)
			combat.effect:FireAllClients(c.player, c.power.Id, a.Id, spot, c.dir, "esmaga", nil, c.grow)
			task.wait(crush.Wait)
			if alive(c) then
				smash(c, spot)
				strikeAll(c, Targets.around(c.player, spot, crush.Size), spot, crush.Share)
			end
		end
	end)
	return true
end

function shapes.Cone(c)
	local a = c.ability
	combat.hold(c.player, c.root, c.dir, a.CastTime)
	local origin = c.root.Position
	local far = a.Range * c.size / a.Size -- carregado, o cone vai mais longe com a mesma abertura
	show(c, origin, far, a.CastTime)
	local open = math.cos(math.rad(a.Size / 2))
	task.delay(a.CastTime, function()
		if alive(c) then
			strikeAll(c, Targets.each(c.player, origin, function(rel, pad)
				local side = rel * FLAT
				return side.Magnitude <= far + pad and math.abs(rel.Y) < 30 and (side.Magnitude <= 5 + pad or side.Unit:Dot(c.dir) >= open)
			end), origin)
		end
	end)
	return true
end

function shapes.Chain(c)
	local a = c.ability
	local origin = c.root.Position
	local used: { [Model]: boolean } = {}
	local path: { Vector3 } = {}
	local foes: { Foe } = {}
	local from = origin
	for i = 1, a.Hits + c.extra do
		local best: Foe?, gap = nil, math.huge
		for _, foe in ipairs(Targets.around(c.player, from, if i == 1 then a.Range else c.size)) do
			local rel = (foe.root.Position - from) * FLAT
			-- o primeiro precisa estar na frente; os saltos vão para o mais perto
			if not used[foe.model] and rel.Magnitude < gap and (i > 1 or rel.Magnitude < 6 or rel.Unit:Dot(c.dir) > 0.35) then
				best, gap = foe, rel.Magnitude
			end
		end
		if not best then
			break
		end
		used[best.model] = true
		from = best.root.Position
		table.insert(path, from)
		table.insert(foes, best)
	end
	if #foes == 0 then
		return false
	end
	show(c, origin, path)
	for i, foe in ipairs(foes) do
		task.delay((i - 1) * a.Interval, function()
			if alive(c) and foe.alive and strike(c, foe, origin, 0.88 ^ (i - 1)) then
				Targets.award(c.player, 1)
			end
		end)
	end
	return true
end

function shapes.Strikes(c)
	local a = c.ability
	if a.Cena then
		return scene(c)
	end
	local count = a.Hits + c.extra
	combat.hold(c.player, c.root, c.dir, a.CastTime)
	local center = c.root.Position + c.dir * a.Range
	show(c, center, c.size, a.CastTime)
	task.delay(a.CastTime, function()
		for i = 1, count do
			if not alive(c) then
				return
			end
			local foes = Targets.around(c.player, center, c.size)
			local target = foes[(i - 1) % math.max(1, #foes) + 1]
			local q, r = math.random() * math.pi * 2, c.size * math.sqrt(math.random())
			local spot = if target then target.root.Position else center + Vector3.new(math.cos(q) * r, 0, math.sin(q) * r)
			combat.effect:FireAllClients(c.player, c.power.Id, a.Id, spot, c.dir, "golpe", nil, c.grow)
			strikeAll(c, Targets.around(c.player, spot, 7 * CargaConfig.size(c.grow, a)), spot)
			task.wait(a.Interval)
		end
	end)
	return true
end

-- SURRA NO AR: avança até o inimigo mais perto à frente, lança ele para cima, bate Hits vezes no ar e crava no chão, estourando em volta. Chefes e
-- quem não pode ser lançado apanham no chão
function shapes.Surra(c)
	local a = c.ability
	local origin = c.root.Position
	local found: Foe?, gap = nil, math.huge
	for _, foe in ipairs(Targets.around(c.player, origin, a.Range)) do
		local rel = (foe.root.Position - origin) * FLAT
		if rel.Magnitude < gap and (rel.Magnitude < 7 or rel.Unit:Dot(c.dir) > 0.3) and Linha.clear(origin, foe.root.Position) then
			found, gap = foe, rel.Magnitude
		end
	end
	if not found then
		return false
	end
	local foe: Foe = found
	local rel = (foe.root.Position - origin) * FLAT
	c.dir = if rel.Magnitude > 0.5 then rel.Unit else c.dir
	local total = a.CastTime + a.Hits * a.Interval + 0.55
	Guarda.armor(c.player, total)
	Guarda.evade(c.player, a.CastTime)
	combat.hold(c.player, c.root, c.dir, total)
	show(c, origin, foe.model, a.CastTime)
	local near = reachOf(origin, c.dir, math.max(0, gap - 5 - (foe.config.Reach or 0)))
	c.root.CFrame = CFrame.lookAt(origin + c.dir * near, origin + c.dir * (near + 1))
	seize(c, { foe }, a.CastTime + 0.3)
	task.delay(a.CastTime, function()
		if not alive(c) or not foe.alive then
			return
		end
		local state: any = foe
		local up = not foe.rival and not foe.config.IsBoss and Aereo.launch(state, c.player)
		local spot = foe.root.Position
		for _ = 1, a.Hits do
			if not alive(c) then
				return
			elseif not foe.alive or not foe.root.Parent then
				break
			end
			if up and state.aloft then
				state.aloft.floatUntil = math.max(state.aloft.floatUntil, os.clock() + a.Interval + 0.35)
			elseif not foe.rival then
				seize(c, { foe }, a.Interval + 0.35)
			end
			if strike(c, foe, c.root.Position, nil, 0) then
				Targets.award(c.player, 1)
			end
			spot = foe.root.Position
			task.wait(a.Interval)
		end
		if not alive(c) then
			return
		end
		local floor = workspace:Raycast(spot + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), Linha.params())
		local ground = if floor then floor.Position + Vector3.new(0, 3, 0) else Vector3.new(spot.X, origin.Y, spot.Z)
		if up and state.aloft then
			Aereo.slam(state, 0.18)
		end
		combat.effect:FireAllClients(c.player, c.power.Id, a.Id, ground, c.dir, "crava", nil, c.grow)
		task.wait(0.18)
		if alive(c) then
			local rule = a.Fecha :: { Share: number, Push: number }
			smash(c, ground)
			strikeAll(c, Targets.around(c.player, ground, c.size), ground, rule.Share, rule.Push)
		end
	end)
	return true
end

function shapes.Orb(c)
	local a = c.ability
	local cast = if (a :: any).Segura then math.max(0.45, a.CastTime * (1 - c.grow)) else a.CastTime -- quem já segurou não espera tudo de novo
	combat.hold(c.player, c.root, c.dir, cast + 0.15)
	local origin = c.root.Position
	show(c, origin, c.size, cast)
	task.delay(cast, function()
		if not alive(c) then
			return
		end
		local far = if a.Boca and ((c.player:GetAttribute("GuardiaoUntil") or 0) :: number) > workspace:GetServerTimeNow() then a.Boca else nil
		local dist = if far then beyond(c, origin, far) else meet(c, origin, 5)
		combat.effect:FireAllClients(c.player, c.power.Id, a.Id, origin, c.dir, "tiro", dist, c.grow)
		local hit: { [any]: boolean } = {}
		if far then
			sweepTo(c, origin, dist, far.Speed, hit)
		else
			task.wait(dist / a.Speed)
		end
		if alive(c) then
			local at = origin + c.dir * dist
			if a.Boca then -- longe assim o chão já é outro: desce ou sobe até ele
				local ground = workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -100, 0), Linha.params())
				at = if ground then ground.Position + Vector3.new(0, 3, 0) else at
			end
			smash(c, at)
			local foes = {}
			for _, foe in ipairs(Targets.around(c.player, at, c.size)) do
				if not hit[foe.root] then -- quem a esfera já acertou no caminho não toma duas vezes
					table.insert(foes, foe)
				end
			end
			strikeAll(c, foes, at)
			for _ = 1, (a :: any).Cortes or 0 do -- a cúpula fica aberta e continua cortando quem está dentro
				task.wait(a.Interval)
				if not alive(c) then
					return
				end
				strikeAll(c, Targets.around(c.player, at, c.size), at, 0.4)
			end
		end
	end)
	return true
end

function shapes.Fly(c)
	local a = c.ability
	c.player:SetAttribute("FlySpeed", a.Speed)
	c.player:SetAttribute("FlyUntil", workspace:GetServerTimeNow() + a.Duration)
	show(c, c.root.Position, a.Duration)
	return true
end

function shapes.Shield(c)
	local a = c.ability
	local left = a.Hits
	local over = false
	local function burst(broken: boolean)
		if over then
			return
		end
		over = true
		Guarda.drop(c.player)
		local here = combat.root(c.player)
		if here then
			combat.effect:FireAllClients(c.player, c.power.Id, a.Id, here.Position, c.dir, if broken then "quebra" else "fim", c.size)
			if broken and alive(c) then
				strikeAll(c, Targets.around(c.player, here.Position, c.size), here.Position)
			end
		end
	end
	Guarda.raise(c.player, a.Duration, function()
		left -= 1
		if left <= 0 then
			task.defer(burst, true) -- segurou tudo o que podia: estoura em volta
		end
	end)
	show(c, c.root.Position, a.Duration)
	task.delay(a.Duration, burst, false)
	return true
end

function shapes.Counter(c)
	local a = c.ability
	local done = false
	Guarda.raise(c.player, a.Duration, function()
		if done then
			return
		end
		done = true
		task.defer(function()
			Guarda.evade(c.player, 0.6)
			Guarda.drop(c.player)
			local here = combat.root(c.player)
			if here and alive(c) then
				combat.effect:FireAllClients(c.player, c.power.Id, a.Id, here.Position, c.dir, "quebra", c.size)
				strikeAll(c, Targets.around(c.player, here.Position, c.size), here.Position)
			end
		end)
	end)
	combat.busy(c.player, 0.25)
	show(c, c.root.Position, a.Duration)
	return true
end

-- GOLPE COREOGRAFADO: o corpo segue os `Passos` (quem anda é o cliente, pela mesma conta do Coreo) e cada `Batida` acerta onde o corpo está naquele segundo.
-- `Bencao` = no segundo `Em`, fortalece quem usou. Morrer ou trocar de poder cancela o que falta
function shapes.Coreo(c)
	local a: any = c.ability
	local origin = c.root.Position
	local want = Coreo.far(a)
	local far = if want > 0 then reachOf(origin, c.dir, want) else 0
	local total = Coreo.length(a)
	combat.busy(c.player, total)
	Guarda.armor(c.player, total)
	if a.Esquiva then -- os segundos em que o corpo está fora do alcance (sumiu ou está voando)
		task.delay(a.Esquiva[1], function()
			if alive(c) then
				Guarda.evade(c.player, a.Esquiva[2] - a.Esquiva[1])
			end
		end)
	end
	show(c, origin, far, a.CastTime)
	if a.Bencao then
		task.delay(a.Bencao.Em, function()
			if alive(c) then
				Bencao.give(c.player, a.Id, a.Bencao)
			end
		end)
	end
	local list = table.clone(a.Batidas or {})
	table.sort(list, function(x: any, y: any)
		return x.Em < y.Em
	end)
	task.spawn(function()
		local began = os.clock()
		local grow = c.size / a.Size
		for _, b: any in ipairs(list) do
			task.wait(math.max(0, b.Em - (os.clock() - began)))
			if not alive(c) then
				return
			end
			local ahead = math.min(far, (Coreo.at(a, b.Em)))
			local here = origin + c.dir * ahead
			local center = here + c.dir * (b.Frente or 0)
			local radius = b.Raio * grow
			local foes = if b.Fila then Targets.each(c.player, here, Targets.lane(c.dir, b.Fila * grow, radius)) else Targets.around(c.player, center, radius)
			if b.Quebra then
				smash(c, if b.Fila then here + c.dir * b.Fila * 0.5 else center)
			end
			strikeAll(c, foes, here, b.Parte, b.Empurra)
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- PEDIDO
--------------------------------------------------------------------------------
-- quem chama já conferiu poder equipado, atordoamento e direção. `charge` = carga de 0 a 1, medida no servidor. Devolve true se saiu
function Elementos.cast(player: Player, power: GameConfig.Power, ability: Ability, root: BasePart, dir: Vector3, charge: number?): boolean
	if not PowerConfig.allowed(power.Id, ability, player:GetAttribute("Awakened") == true, GameConfig.kitOf(player)) then
		return false -- a normal não vale no Despertar, e a especial só vale nele; o mesmo com o Modo Sábio
	end
	local shape = shapes[ability.Shape]
	local list = readyAt[player] or {}
	readyAt[player] = list
	local now = os.clock()
	if not shape or now < (list[ability.Id] or 0) then
		return false
	end
	local awake = player:GetAttribute("Awakened") == true
	local cost = ability.Cost * (if awake then PowerConfig.Awake.Cost else 1)
	if not Stamina.has(player, cost) then
		list[ability.Id] = now + 0.4
		DataManager.notify(player, "Sem fôlego para " .. ability.Name, Color3.fromRGB(140, 230, 160))
		return false
	end
	local level = (player:GetAttribute("Level") or 1) :: number
	local grow = charge or 0
	local c: Cast = {
		player = player, power = power, ability = ability, root = root, dir = dir,
		size = ability.Size * (if awake and ability.Shape ~= "Cone" then PowerConfig.Awake.Size else 1) * CargaConfig.size(grow, ability),
		extra = if awake and (ability.Shape == "Bolt" or ability.Shape == "Chain" or ability.Shape == "Strikes") then PowerConfig.Awake.Bolts else 0,
		scale = (1 + ability.Scaling * (level - 1)) * CargaConfig.damage(grow),
		grow = grow,
	}
	if ability.HyperArmor then
		Guarda.armor(player, ability.CastTime + 0.2)
	end
	if not shape(c) then
		list[ability.Id] = now + 0.5
		DataManager.notify(player, "Nenhum alvo na mira", Color3.fromRGB(255, 150, 150))
		return false
	end
	Stamina.spend(player, cost)
	local cooldown = ability.Cooldown * (if awake and ability.Slot == "V" then GameConfig.Awakening.UltimateCooldownMultiplier else 1)
	list[ability.Id] = now + cooldown
	local finish = workspace:GetServerTimeNow() + cooldown
	player:SetAttribute(ability.Id .. "ReadyAt", finish)
	return true
end

-- põe a habilidade em recarga sem usá-la; devolve a hora em que volta
function Elementos.spend(player: Player, powerId: string, id: string): number?
	local ability = PowerConfig.ability(powerId, id)
	if not ability then
		return nil
	end
	local list = readyAt[player] or {}
	readyAt[player] = list
	list[id] = os.clock() + ability.Cooldown
	local finish = workspace:GetServerTimeNow() + ability.Cooldown
	player:SetAttribute(id .. "ReadyAt", finish)
	return finish
end

-- um puxão do golpe que ARRASTA enquanto é segurado: a esfera fica à frente do corpo e vai para onde a pessoa anda. Quem está perto é trazido
-- para ela, leva um dano pequeno, e o que é solto no cenário é arrancado. `beat` = número do puxão. false = este golpe não arrasta
function Elementos.drag(player: Player, powerId: string, id: string, k: number, beat: number): boolean
	local ability: any = PowerConfig.ability(powerId, id)
	local root = combat.root(player)
	if not ability or not ability.Arrasta or not root or not Stamina.has(player, ability.Cost * PowerConfig.Awake.Cost) then
		return false
	end
	local rule = CargaConfig.Drag
	local look = root.CFrame.LookVector * FLAT
	local center = root.Position + (if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)) * rule.Ahead
	if not Linha.clear(root.Position, center) then
		center = root.Position -- parede na frente: a esfera não atravessa
	end
	local radius = rule.Radius + rule.Grow * k
	local level = (player:GetAttribute("Level") or 1) :: number
	local hits = 0
	for _, foe in ipairs(Targets.around(player, center, radius)) do
		if not Linha.clear(center, foe.root.Position) then
			continue
		end
		if Targets.hurt(player, foe, ability.Damage * rule.Damage * (1 + ability.Scaling * (level - 1)), "skill", false) then
			hits += 1
		end
		local delta = (foe.root.Position - center) * FLAT
		if delta.Magnitude > 2.5 and (not foe.rival or beat % 2 == 0) then
			Targets.shove(foe, foe.root.Position + delta, if foe.rival then 5 else math.min(9, delta.Magnitude - 1))
		end
		if not foe.rival and not foe.config.IsBoss then
			foe.heldUntil = math.max(foe.heldUntil, os.clock() + rule.Every + 0.05) -- preso no puxão, não foge andando
		end
	end
	Targets.award(player, math.min(hits, 1))
	Quebraveis.shatter(center, radius * rule.Scenery)
	Crateras.sweep(center, radius * rule.Scenery, rule.Widest, true)
	return true
end

Players.PlayerRemoving:Connect(function(player: Player)
	readyAt[player] = nil
end)

return Elementos
