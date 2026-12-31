--!strict
-- LutaKit (ModuleScript) — ReplicatedStorage > Modules > LutaKit
-- Ferramentas para desenhar os golpes dos lutadores (LutadoresArte). Os TEMPOS de cada forma (projétil, avanço, área...) ficam aqui, iguais aos
-- do servidor; cada golpe só diz o que aparece em cada fase: preparação, saída, impacto e o que sobra. Roda só no CLIENTE.
-- A peça central é K.swarm: um grupo de malhas (folhas, espadas, lanternas...) movido por um laço só.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rand, animate = Formas.rand, Formas.animate
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local TAU = math.pi * 2
local FLAT = V(1, 0, 1)

local LutaKit = {}
export type Lens = { shake: (number, number) -> (), punch: (number, number) -> (), impact: (number, Vector3?, Color3?) -> (), flash: (Color3, number) -> () }
export type Scene = { element: string, ability: PowerConfig.Ability, c: Color3, hot: Color3, model: Model?, pos: Vector3, dir: Vector3, more: any, time: any, mine: Lens? }
export type Element = {
	trail: (host: BasePart, size: number, c: Color3, hot: Color3) -> { ParticleEmitter },
	charge: (p: Vector3, size: number, time: number, c: Color3, hot: Color3) -> (),
	impact: (p: Vector3, ground: Vector3, size: number, c: Color3, hot: Color3) -> (),
	path: (ground: Vector3, dir: Vector3, size: number, k: number, c: Color3, hot: Color3) -> (),
}
export type Draw = (s: Scene, el: Element) -> ()

--------------------------------------------------------------------------------
-- CONTAS
--------------------------------------------------------------------------------
function LutaKit.side(dir: Vector3): Vector3
	return V(-dir.Z, 0, dir.X)
end
local side = LutaKit.side
function LutaKit.polar(a: number, r: number, y: number?): Vector3
	return V(math.cos(a) * r, y or 0, math.sin(a) * r)
end
local polar = LutaKit.polar
function LutaKit.floor(p: Vector3): Vector3
	return Formas.floor(p, p.Y + kit.GROUND.Y)
end
local floorOf = LutaKit.floor
-- quadro que olha de `p` na direção `dir`
function LutaKit.aim(p: Vector3, dir: Vector3): CFrame
	return if math.abs(dir.Unit.Y) > 0.995 then CF(p) * ANG(math.rad(if dir.Y > 0 then 90 else -90), 0, 0) else CFrame.lookAt(p, p + dir)
end
-- onde uma parte do corpo está de verdade, com a pose do golpe: segue as juntas (Motor6D) desde a raiz. Sem juntas, o lugar da própria peça
local joint: { [BasePart]: Motor6D } = setmetatable({}, { __mode = "k" }) :: any
function LutaKit.limb(part: BasePart, depth: number?): CFrame
	local m = joint[part]
	if not m or m.Part1 ~= part or not m.Parent then
		m = nil :: any
		local body = part.Parent
		for _, d in ipairs(if body and part.Name ~= "HumanoidRootPart" then body:GetDescendants() else {}) do
			if d:IsA("Motor6D") and d.Part1 == part and d.Part0 and d.Part0:IsDescendantOf(body :: Instance) then
				m = d
				joint[part] = d
				break
			end
		end
	end
	local from = m and m.Part0
	if not m or not from or (depth or 0) > 8 then
		return part.CFrame
	end
	return LutaKit.limb(from, (depth or 0) + 1) * m.C0 * m.Transform * m.C1:Inverse()
end
function LutaKit.out(t: number): number -- sai rápido e assenta
	return 1 - (1 - t) ^ 3
end
function LutaKit.rise(t: number): number -- nasce com um tranco e passa um pouco do tamanho
	local u = math.clamp(t, 0, 1) - 1
	return 1 + 2.4 * u ^ 3 + 1.4 * u ^ 2
end
-- 0 -> 1 -> 0: aparece até `a` e some depois de `b`
function LutaKit.show(t: number, a: number, b: number): number
	return math.clamp(math.min(t / a, (1 - t) / (1 - b)), 0, 1)
end
function LutaKit.many(n: number): number -- quantas peças cabem na qualidade escolhida
	return math.max(1, math.ceil(n * math.min(1, 0.45 + Graphics.Current.Effects * 0.55)))
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
local PLAIN: { [string]: Vector3 } = { Folha = V(0.6, 0.12, 2), Petala = V(0.6, 1, 0.12), Pena = V(0.5, 0.08, 2), Lamina = V(0.3, 0.08, 2), Punho = V(1.5, 1.4, 1.6), Braco = V(0.9, 0.9, 1), Lanterna = V(1.4, 1.8, 1.4), Estrela = V(1.6, 1.6, 0.4),
	Respingo1 = V(1.6, 0.1, 1.6), Respingo2 = V(1.6, 0.1, 1.6), Gota = V(0.7, 0.7, 1.6), Carpa = V(0.7, 0.8, 2.4), Bobina = V(2.2, 0.3, 2.2), Corvo = V(2.6, 0.2, 2), Lobo = V(1, 1.2, 2), PunhoTronco = V(1, 1, 2), Espinho = V(0.8, 2, 0.8), Rocha = V(2, 2, 2) }
export type Piece = { move: (cf: CFrame, size: Vector3) -> (), part: BasePart }
-- uma malha; sem ela (ou antes de chegar), um bloco simples do mesmo tamanho
function LutaKit.piece(name: string, cf: CFrame, size: Vector3, color: Color3, life: number, matte: boolean?, alpha: number?): Piece
	local made = if VfxMalha.has(name) then VfxMalha.new(name, cf, size, { Color = color, Life = life, Matte = matte, Alpha = alpha }) else nil
	if made then
		return made
	end
	local plain = PLAIN[name] or V(1, 1, 1)
	local p = kit.solid(if name == "Esfera" then Enum.PartType.Ball elseif name == "Anel" then Enum.PartType.Cylinder else Enum.PartType.Block, if matte then Enum.Material.SmoothPlastic else Enum.Material.Neon, color, plain * size, cf, life)
	p.Transparency = alpha or 0
	return { part = p, move = function(to: CFrame, s: Vector3)
		p.CFrame, p.Size = to, plain * s
	end }
end

export type Swarm = {
	n: number, mesh: string | (number) -> string, life: number,
	size: number | Vector3 | (number) -> number | Vector3,
	color: Color3 | (number) -> Color3,
	at: (i: number, t: number) -> CFrame, -- t de 0 a 1
	frame: ((i: number, t: number) -> (CFrame, Vector3))?, -- no lugar de `at` e `scale`: a peça que também muda de tamanho a cada quadro
	scale: ((t: number, i: number) -> number)?, -- tamanho durante a vida (padrão: nasce rápido e afina no fim)
	matte: boolean?, alpha: number?,
	fade: number?, -- a partir de que parte da vida fica transparente (padrão: não fica)
	trail: number?, -- largura do rastro de luz de cada peça
	glow: Color3?, -- cor do rastro
	done: (() -> ())?,
}
local function pick(value: any, i: number): any
	return if type(value) == "function" then value(i) else value
end
function LutaKit.swarm(o: Swarm)
	local list: { { piece: Piece, size: Vector3 } } = {}
	for i = 1, o.n do
		local size: any = pick(o.size, i)
		local full = if type(size) == "number" then V(size, size, size) else size
		local color: Color3 = pick(o.color, i)
		local p = LutaKit.piece(pick(o.mesh, i), o.at(i, 0), full * 0.02, color, o.life + 0.4, o.matte, o.alpha)
		if o.trail and Graphics.Current.Effects >= 0.6 and (Graphics.Busy == 0 or i % 2 == 0) then
			local a, b = kit.at(p.part, V(-o.trail / 2, 0, 0)), kit.at(p.part, V(o.trail / 2, 0, 0))
			local line = Instance.new("Trail")
			line.Attachment0, line.Attachment1 = a, b
			line.Color, line.Lifetime = ColorSequence.new(o.glow or color), 0.22
			line.FaceCamera, line.MinLength, line.LightEmission, line.LightInfluence = true, 0.1, 0.8, 0
			line.Transparency, line.WidthScale = NumberSequence.new(0.25, 1), NumberSequence.new(1, 0)
			line.Parent = p.part
		end
		list[i] = { piece = p, size = full }
	end
	local scale = o.scale or function(t: number, _i: number): number
		return math.min(1, t / 0.12) * (if t > 0.75 then 1 - ((t - 0.75) / 0.25) ^ 2 else 1)
	end
	task.spawn(function()
		local base = o.alpha or 0
		animate(o.life, function(t: number)
			for i, one in ipairs(list) do
				if o.frame then
					one.piece.move(o.frame(i, t))
				else
					one.piece.move(o.at(i, t), one.size * math.max(0.01, scale(t, i)))
				end
				if o.fade and t > o.fade then
					one.piece.part.Transparency = base + (1 - base) * (t - o.fade) / (1 - o.fade)
				end
			end
		end)
		for _, one in ipairs(list) do
			one.piece.part:Destroy()
		end
		if o.done then
			o.done()
		end
	end)
end

-- peças soltas que voam em arco, giram e caem: pétalas, cacos, penas
export type Loose = { mesh: string | (number) -> string, n: number, size: number, spread: number, up: number, life: number, color: Color3 | (number) -> Color3, drop: number?, matte: boolean?, float: boolean? }
function LutaKit.loose(p: Vector3, o: Loose)
	local n = LutaKit.many(o.n)
	local dirs, spins = table.create(n), table.create(n)
	for i = 1, n do
		dirs[i] = polar(i / n * TAU + rand(-0.4, 0.4), o.spread * rand(0.35, 1), o.up * rand(0.3, 1))
		spins[i] = V(rand(-5, 5), rand(-5, 5), rand(-5, 5))
	end
	local drop = o.drop or 10
	LutaKit.swarm({ n = n, mesh = o.mesh, size = function(_i)
		return o.size * rand(0.6, 1.15)
	end, color = o.color, life = o.life, matte = if o.matte == nil then true else o.matte, fade = 0.7, at = function(i, t)
		local go = LutaKit.out(t)
		local sway = if o.float then V(math.sin(t * 7 + i) * 0.8, 0, math.cos(t * 6 + i * 2) * 0.8) * t else Vector3.zero
		return CF(p + dirs[i] * go - V(0, drop * t * t, 0) + sway) * ANG(spins[i].X * t, spins[i].Y * t + i, spins[i].Z * t)
	end })
end

-- fio de luz de cantos retos por uma lista de pontos; cresce ponto a ponto em `grow` segundos e some afinando
function LutaKit.wire(points: { Vector3 }, color: Color3, width: number, life: number, grow: number?)
	local total = #points - 1
	for i = 1, total do
		task.delay((grow or 0) * (i - 1) / total, function()
			local a, b = points[i], points[i + 1]
			local long = (b - a).Magnitude
			if long < 0.05 then
				return
			end
			local cf = LutaKit.aim((a + b) / 2, b - a)
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Neon, color, V(width, width, long + width), cf, life)
			kit.tween(p, life, { Size = V(width * 0.1, width * 0.1, long + width) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end
-- caminho de um ponto a outro só com viradas retas, como a trilha de um circuito
function LutaKit.steps(from: Vector3, to: Vector3, turns: number, sway: number): { Vector3 }
	local list, dir = { from }, to - from
	local right = side(if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1))
	local off = V(0, 0, 0)
	for i = 1, turns do
		local base = from:Lerp(to, i / (turns + 1))
		table.insert(list, base + off)
		off = if i == turns then Vector3.zero else right * rand(-sway, sway) + V(0, rand(-sway, sway) * 0.6, 0)
		table.insert(list, base + off)
	end
	table.insert(list, to)
	return list
end

--------------------------------------------------------------------------------
-- CÂMERA DE QUEM USOU
--------------------------------------------------------------------------------
-- força 1 = golpe comum, 2 = supremo
function LutaKit.hit(s: Scene, power: number, at: Vector3?, clean: boolean?) -- clean = só o tremor: o efeito do golpe já traz o clarão dele
	local lens = s.mine
	if not lens then
		return
	end
	lens.shake(math.min(2.4, power * 1.1), 0.2 + power * 0.28)
	lens.punch(4 + power * 6, 0.3 + power * 0.22)
	if clean then
		return
	end
	lens.impact(math.min(1, power * 0.48), at or s.pos, s.c)
	if power >= 2 then
		lens.flash(s.hot, 0.28)
	end
end
local function castOf(s: Scene): number
	return if type(s.time) == "number" then s.time else s.ability.CastTime
end

--------------------------------------------------------------------------------
-- FORMAS: cada função recebe o que desenhar em cada fase
--------------------------------------------------------------------------------
export type Bolts = {
	mesh: string, size: number | Vector3, per: number?, matte: boolean?,
	color: ((i: number) -> Color3)?,
	path: ((i: number, k: number, t: number) -> CFrame)?, -- desvio em volta da linha (no quadro do voo), k = peça do grupo
	curve: ((i: number) -> Vector3)?, -- para onde o caminho se abre, em studs (x = lado, y = altura)
	hit: ((goal: Vector3, ground: Vector3, i: number) -> ())?,
	leave: ((from: Vector3, i: number) -> ())?,
}
function LutaKit.bolts(o: Bolts): Draw
	return function(s, el)
		local a = s.ability
		local dist = if type(s.more) == "number" then s.more else a.Range
		local count = if type(s.time) == "number" then s.time else a.Hits
		el.charge(s.pos + s.dir * 2, 3, a.CastTime + 0.1, s.c, s.hot)
		for i = 1, count do
			task.delay(a.CastTime + (i - 1) * a.Interval, function()
				local time = dist / a.Speed
				local open = if o.curve then o.curve(i) else V((if i % 2 == 0 then 1 else -1) * (1.6 + i * 0.4), 1, 0)
				local right = side(s.dir)
				local from, goal = s.pos + s.dir * 2 + V(0, 0.5, 0), s.pos + s.dir * dist
				local function along(t: number): CFrame
					local bow = math.sin(t * math.pi)
					local tilt = math.cos(t * math.pi) * math.pi / math.max(dist, 1)
					local p = from:Lerp(goal, t) + (right * open.X + V(0, open.Y, 0)) * bow
					return LutaKit.aim(p, s.dir + (right * open.X + V(0, open.Y, 0)) * tilt)
				end
				if o.leave then
					o.leave(from, i)
				end
				local host = kit.anchor(along(0), time + 0.9)
				local list = el.trail(host, math.clamp(a.Size * 0.18, 0.8, 1.8), s.c, s.hot)
				kit.light(host, s.c, 12, time, true)
				LutaKit.swarm({ n = o.per or 1, mesh = o.mesh, size = o.size, matte = o.matte, color = if o.color then o.color(i) else s.c, life = time, trail = 0.9, glow = s.hot, scale = function(t)
					return math.min(1, 0.4 + t * 5)
				end, at = function(k, t)
					return along(t) * (if o.path then o.path(i, k, t) else CFrame.identity)
				end })
				animate(time, function(t)
					host.CFrame = along(t)
				end)
				for _, e in ipairs(list) do
					e.Enabled = false
				end
				if o.hit then
					o.hit(goal, floorOf(goal), i)
				else
					el.impact(goal, floorOf(goal), a.Size, s.c, s.hot)
				end
				if s.mine then
					s.mine.shake(0.45, 0.16)
				end
			end)
		end
	end
end

export type Dash = {
	leave: ((s: Scene, ground: Vector3) -> ())?,
	ride: ((s: Scene, along: (t: number) -> CFrame, time: number) -> ())?, -- o que vai junto com o corpo
	step: ((s: Scene, ground: Vector3, i: number) -> ())?, -- marca a cada 5 studs
	arrive: ((s: Scene, goal: Vector3, ground: Vector3) -> ())?,
	ghosts: Color3?,
}
function LutaKit.dash(o: Dash): Draw
	return function(s, el)
		local a = s.ability
		local dist = if type(s.more) == "number" then s.more else a.Range
		local time = if type(s.time) == "number" then s.time else dist / a.Speed
		local function along(t: number): CFrame
			return LutaKit.aim(s.pos + s.dir * dist * t, s.dir)
		end
		if o.leave then
			o.leave(s, floorOf(s.pos))
		end
		if o.ride then
			o.ride(s, along, time)
		end
		local host = kit.anchor(along(0), time + 0.9)
		local list = el.trail(host, 2.2, s.c, s.hot)
		local marks, done = math.ceil(dist / 5), 0
		animate(time, function(t)
			host.CFrame = along(t)
			if t * marks > done then
				done += 1
				local ground = floorOf(host.Position)
				if o.step then
					o.step(s, ground, done)
				else
					el.path(ground, s.dir, a.Size, 1, s.c, s.hot)
				end
				if s.model and done % 2 == 0 then
					Movimento.afterimage(s.model, o.ghosts or s.c, 0.35)
				end
			end
		end)
		for _, e in ipairs(list) do
			e.Enabled = false
		end
		local goal = s.pos + s.dir * dist
		if o.arrive then
			o.arrive(s, goal, floorOf(goal))
		else
			el.impact(goal, floorOf(goal), a.Size * 0.9, s.c, s.hot)
		end
		LutaKit.hit(s, 0.8, goal)
	end
end

export type Blink = { leave: (s: Scene, ground: Vector3) -> (), between: ((s: Scene, from: Vector3, goal: Vector3) -> ())?, arrive: (s: Scene, goal: Vector3, ground: Vector3) -> () }
function LutaKit.blink(o: Blink): Draw
	return function(s, _el)
		local dist = if type(s.more) == "number" then s.more else s.ability.Range
		local goal = s.pos + s.dir * dist
		if s.model then
			Movimento.afterimage(s.model, s.c, 0.5)
		end
		o.leave(s, floorOf(s.pos))
		if o.between then
			o.between(s, s.pos, goal)
		end
		o.arrive(s, goal, floorOf(goal))
		if s.mine then
			s.mine.punch(14, 0.4)
			s.mine.shake(0.5, 0.16)
		end
	end
end

export type Burst = {
	cast: ((s: Scene, ground: Vector3, radius: number, time: number) -> ())?,
	hit: ((s: Scene, ground: Vector3, radius: number, i: number) -> ())?, -- um por acerto
	finish: ((s: Scene, ground: Vector3, radius: number) -> ())?, -- depois do último
	power: number?,
	clean: boolean?,
}
function LutaKit.burst(o: Burst): Draw
	return function(s, el)
		local a = s.ability
		local radius = if type(s.more) == "number" then s.more else a.Size
		local cast = castOf(s)
		local ground = floorOf(s.pos)
		if a.Range > 10 or (a.Range == 0 and cast >= 0.4) then -- aviso no chão, para dar tempo de sair
			kit.ring(CF(ground + V(0, 0.4, 0)), s.c, radius, radius * 0.97, cast + 0.1, 0.4)
		end
		if o.cast then
			o.cast(s, ground, radius, cast)
		else
			el.charge(s.pos, 5, cast, s.c, s.hot)
		end
		task.wait(cast)
		LutaKit.hit(s, o.power or (if a.Slot == "V" then 2 else 1), nil, o.clean)
		for i = 1, a.Hits do
			if o.hit then
				o.hit(s, ground, radius, i)
			end
			if i > 1 and s.mine then
				s.mine.shake(0.4, 0.12)
			end
			if i < a.Hits then
				task.wait(a.Interval)
			end
		end
		if o.finish then
			o.finish(s, ground, radius)
		end
	end
end

export type Lane = {
	cast: ((s: Scene, ground: Vector3, width: number, time: number) -> ())?,
	launch: ((s: Scene, along: (t: number) -> CFrame, width: number, time: number) -> ())?, -- o corpo da onda
	step: ((s: Scene, ground: Vector3, k: number, width: number) -> ())?, -- k de 0 a 1
	finish: ((s: Scene, goal: Vector3, ground: Vector3, width: number) -> ())?,
	clean: boolean?,
}
function LutaKit.lane(o: Lane): Draw
	return function(s, el)
		local a = s.ability
		local width = if type(s.more) == "number" then s.more else a.Size
		local cast = castOf(s)
		if o.cast then
			o.cast(s, floorOf(s.pos), width, cast)
		else
			el.charge(s.pos + V(0, 1, 0), 3, cast, s.c, s.hot)
		end
		task.wait(cast)
		LutaKit.hit(s, if a.Slot == "V" then 2 else 0.9, s.pos + s.dir * 8, o.clean)
		local time = a.Range / a.Speed
		if o.launch then
			o.launch(s, function(t)
				return LutaKit.aim(s.pos + s.dir * a.Range * t, s.dir)
			end, width, time)
		end
		local steps, done = math.ceil(a.Range / 7), 0
		animate(time, function(t)
			while done < steps and t * steps >= done do
				done += 1
				local ground = floorOf(s.pos + s.dir * a.Range * done / steps)
				if o.step then
					o.step(s, ground, done / steps, width)
				else
					el.path(ground, s.dir, width, 1, s.c, s.hot)
				end
			end
		end)
		local goal = s.pos + s.dir * a.Range
		if o.finish then
			o.finish(s, goal, floorOf(goal), width)
		end
	end
end

export type Cone = { cast: ((s: Scene, time: number) -> ())?, blow: (s: Scene, mouth: Vector3, open: number) -> () } -- open = metade do ângulo, em radianos
function LutaKit.cone(o: Cone): Draw
	return function(s, el)
		local cast = castOf(s)
		if o.cast then
			o.cast(s, cast)
		else
			el.charge(s.pos + s.dir * 2, 4, cast, s.c, s.hot)
		end
		task.wait(cast)
		LutaKit.hit(s, if s.ability.Slot == "V" then 2 else 1.1, s.pos + s.dir * 6)
		o.blow(s, s.pos + V(0, 0.8, 0) + s.dir * 1.5, math.rad(s.ability.Size / 2))
	end
end

export type Orb = {
	hold: (s: Scene, spot: CFrame, time: number) -> (),
	fly: (s: Scene, along: (t: number) -> CFrame, time: number) -> (),
	boom: (s: Scene, goal: Vector3, ground: Vector3, radius: number) -> (),
}
function LutaKit.orb(o: Orb): Draw
	return function(s, _el)
		local a = s.ability
		if s.more == "tiro" then
			local dist = if type(s.time) == "number" then s.time else a.Range
			local far = if a.Boca and dist > a.Range then a.Boca else nil -- saiu da boca do guardião: a mesma conta do servidor
			local time = dist / (if far then far.Speed else a.Speed)
			o.fly(s, function(t)
				return LutaKit.aim(s.pos + s.dir * (3 + (dist - 3) * t) + V(0, 2 * (1 - t), 0), s.dir)
			end, time)
			if s.mine then
				s.mine.shake(1.2, 0.3)
				s.mine.punch(14, 0.6)
			end
			task.wait(time)
			local goal = s.pos + s.dir * dist
			o.boom(s, goal, if a.Boca then Formas.land(goal, 40) else floorOf(goal), a.Size)
			LutaKit.hit(s, if a.Slot == "V" then 2 else 1.1, goal)
			return
		end
		o.hold(s, LutaKit.aim(s.pos, s.dir), castOf(s))
	end
end

export type Strikes = { cast: (s: Scene, ground: Vector3, radius: number, total: number) -> (), fall: (s: Scene, ground: Vector3) -> () }
function LutaKit.strikes(o: Strikes): Draw
	return function(s, _el)
		local ground = floorOf(s.pos)
		if s.more == "golpe" then
			o.fall(s, ground)
			if s.mine then
				s.mine.shake(0.6, 0.16)
			end
			return
		end
		local a = s.ability
		local radius = if type(s.more) == "number" then s.more else a.Size
		local total = castOf(s) + a.Hits * a.Interval
		kit.ring(CF(ground + V(0, 0.4, 0)), s.c, radius, radius * 0.97, total, 0.35)
		o.cast(s, ground, radius, total)
	end
end

export type Chain = { link: (s: Scene, from: Vector3, to: Vector3, i: number) -> () }
function LutaKit.chain(o: Chain): Draw
	return function(s, el)
		el.charge(s.pos + s.dir * 2, 2.5, 0.12, s.c, s.hot)
		local from = s.pos + s.dir * 1.5
		for i, p in ipairs(if type(s.more) == "table" then s.more else {}) do
			if typeof(p) ~= "Vector3" then
				return
			end
			o.link(s, from, p, i)
			from = p
			if s.mine then
				s.mine.shake(0.45, 0.14)
			end
			task.wait(s.ability.Interval)
		end
	end
end

-- acompanha o corpo; para se o escudo quebrar, se outro começar ou se o corpo sumir
local serials: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function follow(s: Scene, time: number, fn: (at: CFrame, t: number) -> ())
	local model = s.model
	local mine = if model then (serials[model] or 0) + 1 else 0
	if model then
		serials[model] = mine
	end
	local started = os.clock()
	while os.clock() - started < time do
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if not model or not root or not root:IsA("BasePart") or serials[model] ~= mine then
			return
		end
		fn(root.CFrame, (os.clock() - started) / time)
		task.wait()
	end
end
export type Ring = { mesh: string, n: number, size: number | Vector3, color: ((i: number) -> Color3)?, matte: boolean?, at: (i: number, n: number, t: number, clock: number) -> CFrame } -- quadro em volta do corpo
export type Guard = { ring: { Ring }, start: ((s: Scene, ground: Vector3) -> ())?, broken: (s: Scene, ground: Vector3, radius: number) -> (), faces: boolean? } -- faces = gira junto com o corpo
-- escudo, contra-golpe e voo: peças em volta de quem usa
function LutaKit.guard(o: Guard): Draw
	return function(s, el)
		local ground = floorOf(s.pos)
		if s.more == "quebra" or s.more == "fim" then
			if s.model then
				serials[s.model] = (serials[s.model] or 0) + 1
			end
			if s.more == "quebra" then
				o.broken(s, ground, if type(s.time) == "number" then s.time else s.ability.Size)
				LutaKit.hit(s, 1.2)
			else
				kit.sparks(s.pos, s.hot, 10, 18)
			end
			return
		end
		local time = if type(s.more) == "number" then s.more else s.ability.Duration
		if o.start then
			o.start(s, ground)
		end
		local host = kit.anchor(CF(s.pos), time + 0.8)
		local list = el.trail(host, 1, s.c, s.hot)
		local pieces: { { piece: Piece, size: Vector3, ring: Ring, i: number, n: number } } = {}
		for _, ring in ipairs(o.ring) do
			local n = LutaKit.many(ring.n)
			for i = 1, n do
				local full = if type(ring.size) == "number" then V(1, 1, 1) * ring.size else ring.size :: Vector3
				table.insert(pieces, { piece = LutaKit.piece(ring.mesh, CF(s.pos), full * 0.02, if ring.color then ring.color(i) else s.c, time + 0.3, ring.matte), size = full, ring = ring, i = i, n = n })
			end
		end
		follow(s, time, function(at, t)
			host.CFrame = at
			local base = if o.faces then at else CF(at.Position)
			local k = LutaKit.show(t, math.min(0.3, 0.3 / time), 0.93)
			for _, one in ipairs(pieces) do
				one.piece.move(base * one.ring.at(one.i, one.n, t, os.clock()), one.size * math.max(0.02, k))
			end
		end)
		for _, e in ipairs(list) do
			e.Enabled = false
		end
		for _, one in ipairs(pieces) do
			one.piece.part:Destroy()
		end
	end
end

--------------------------------------------------------------------------------
-- LUTA (M1): poses por chaves, como na Espada, e o desenho de cada golpe
--------------------------------------------------------------------------------
export type Fight = {
	blow: (here: Vector3, dir: Vector3, step: number, color: Color3) -> (),
	flurry: (here: Vector3, dir: Vector3, n: number, color: Color3) -> (),
	final: (center: Vector3, ground: Vector3, dir: Vector3, radius: number, color: Color3) -> (),
}
-- mesma assinatura do VfxSocos.golpe; os tempos vêm do GameConfig.Chain, os mesmos do servidor
function LutaKit.luta(o: Fight): (where: () -> Vector3?, target: Vector3, step: number, color: Color3, landed: boolean, onBoom: (center: Vector3) -> ()) -> ()
	return function(where, target, step, color, _landed, onBoom)
		local from, move = where(), GameConfig.Chain[step]
		if not from or not move then
			return
		end
		local dir = (target - from) * V(1, 0.3, 1)
		dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
		if move.Radius > 0 then
			task.delay(move.Delay, function()
				local here = where()
				if not here then
					return
				end
				local center = here + dir * 5
				onBoom(center)
				if kit.visible(center) then
					local ground = Formas.floor(center, here.Y - 3)
					o.final(center, ground, (dir * FLAT).Unit, move.Radius, color)
					ImpactoSolo.play({ Position = ground, Radius = move.Radius * 0.6, Intensity = 1, Duration = 2, Glow = color })
				end
			end)
		elseif not kit.visible(target) then
			return
		elseif move.Hits > 1 then
			for i = 1, move.Hits do
				task.delay((i - 1) * move.Interval, function()
					local here = where()
					if here then
						o.flurry(here, dir, i, color)
					end
				end)
			end
		else
			task.delay(0.1, function() -- junto com o golpe
				o.blow(where() or from, dir, step, color)
			end)
		end
	end
end

LutaKit.kit, LutaKit.Formas, LutaKit.Malha = kit, Formas, VfxMalha
LutaKit.V, LutaKit.CF, LutaKit.ANG, LutaKit.rand, LutaKit.TAU, LutaKit.FLAT, LutaKit.WHITE, LutaKit.BLACK = V, CF, ANG, rand, TAU, FLAT, WHITE, BLACK

return LutaKit
