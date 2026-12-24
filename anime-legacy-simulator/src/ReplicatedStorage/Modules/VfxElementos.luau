--!strict
-- VfxElementos (ModuleScript) — ReplicatedStorage > Modules > VfxElementos
-- Efeitos das habilidades por tecla (PowerConfig). Duas partes: o que é de cada ELEMENTO (como queima, congela, eletrocuta ou explode)
-- e o que é de cada FORMA (projétil, avanço, área, onda...). Assim um poder novo já nasce com efeito, só com as cores dele.
-- Roda só no CLIENTE e não desenha nada longe da câmera.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand, animate = Vector3.new, Formas.rand, Formas.animate
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local TAU = math.pi * 2
local FLAT = V(1, 0, 1)

type Ability = PowerConfig.Ability
export type Scene = {
	element: string, ability: Ability, c: Color3, hot: Color3, model: Model?,
	pos: Vector3, dir: Vector3, more: any, time: any,
	mine: { shake: (number, number) -> (), punch: (number, number) -> (), impact: (number) -> (), flash: (Color3, number) -> () }?, -- câmera de quem usou
}
local VfxElementos = {}

local function rootOf(s: Scene): BasePart?
	local r = s.model and s.model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
local function floorOf(p: Vector3): Vector3
	return Formas.floor(p, p.Y + kit.GROUND.Y)
end
local function side(dir: Vector3): Vector3
	return V(-dir.Z, 0, dir.X)
end
local function polar(a: number, r: number): Vector3
	return V(math.cos(a) * r, 0, math.sin(a) * r)
end

--------------------------------------------------------------------------------
-- GELO: cristais que brotam do chão
--------------------------------------------------------------------------------
-- cristal pontudo (quatro cunhas em cruz). Brota, fica e afunda
local function crystal(base: Vector3, height: number, lean: Vector3, color: Color3, life: number)
	local width = height * rand(0.36, 0.5)
	local up = (V(0, 1, 0) + lean).Unit
	local at = CFrame.lookAt(base, base + up) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.Angles(0, rand(0, TAU), 0)
	for i = 0, 3 do
		local w = kit.solid(Enum.PartType.Wedge, if i % 2 == 0 then Enum.Material.Glacier else Enum.Material.Ice, color:Lerp(WHITE, i * 0.1), V(width * 0.55, height, width * 0.55), at, life + 0.6)
		w.Transparency = if i % 2 == 0 then 0.05 else 0.3
		local goal = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, height * 0.42, -width * 0.27) -- lado alto no meio: a ponta fica no centro
		w.CFrame = goal - up * height
		kit.tween(w, 0.16, { CFrame = goal }, Enum.EasingStyle.Back)
		task.delay(life, function()
			kit.tween(w, 0.5, { CFrame = goal - up * height * 0.9, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end
local function frost(ground: Vector3, radius: number, life: number) -- placa de gelo no chão
	local plate = kit.solid(Enum.PartType.Cylinder, Enum.Material.Glacier, Color3.fromRGB(150, 212, 246), V(0.12, 1, 1), CFrame.new(ground + V(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), life + 0.7)
	plate.Transparency = 0.25
	kit.tween(plate, 0.35, { Size = V(0.12, radius * 2, radius * 2) }, Enum.EasingStyle.Quart)
	task.delay(life, function()
		kit.tween(plate, 0.6, { Transparency = 1 })
	end)
end
local function mist(p: Vector3, spread: number, count: number)
	kit.smoke(kit.at(kit.anchor(CFrame.new(p), 2)), spread, spread * 0.32, count, 1.5, Color3.fromRGB(214, 238, 252))
end

--------------------------------------------------------------------------------
-- ELEMENTOS: rastro, carga e impacto de cada um
--------------------------------------------------------------------------------
type Element = {
	trail: (host: BasePart, size: number, c: Color3, hot: Color3) -> { ParticleEmitter },
	charge: (p: Vector3, size: number, time: number, c: Color3, hot: Color3) -> (),
	impact: (p: Vector3, ground: Vector3, size: number, c: Color3, hot: Color3) -> (),
	path: (ground: Vector3, dir: Vector3, size: number, k: number, c: Color3, hot: Color3) -> (), -- marca deixada por avanço ou onda
}
local ELEMENT: { [string]: Element } = {
	Fogo = {
		trail = function(host, size, c, hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.energy, c, { Rate = 90, Lifetime = NumberRange.new(0.25, 0.55), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-200, 200),
					Size = kit.seq(0, size * 1.3, 0.4, size, 1, 0.1), Transparency = kit.seq(0, 0.1, 0.5, 0.35, 1, 1), Acceleration = V(0, 8, 0), Brightness = 4 }),
				kit.emitter(a, TEX.glow, hot, { Color = kit.cooling(hot, c), Rate = 45, Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, 10, 0),
					Size = kit.seq(0, size * 0.18, 1, 0), LightEmission = 1, Brightness = 5 }),
				kit.emitter(a, TEX.smoke, c:Lerp(BLACK, 0.8), { Rate = 14, Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(1, 2), Size = kit.seq(0, size * 0.6, 1, size * 2), Transparency = kit.seq(0, 0.6, 1, 1), LightEmission = 0, LightInfluence = 1, Acceleration = V(0, 5, 0) }),
			}
		end,
		charge = function(p, size, time, c, hot)
			local host = kit.anchor(CFrame.new(p), time)
			kit.emitter(kit.at(host), TEX.glow, hot, { Color = kit.cooling(hot, c), Rate = 70, Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(-size * 2.4, -size * 1.6), SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Sphere,
				Size = kit.seq(0, 0, 0.6, 0.5, 1, 0.1), LightEmission = 1, Brightness = 5 })
			kit.light(host, c, size * 4, time, true)
		end,
		impact = function(p, ground, size, c, hot)
			kit.flash(p, c, size * 0.3)
			Formas.starburst(p, size * 0.42, hot, 0.16)
			kit.puffs(p, size * 0.6, size * 0.28, kit.core(hot), c, 7, 0.55)
			kit.sparks(p, c, 22, size * 5)
			kit.embers(p, hot, 18, size * 2.4, 9)
			if p.Y - ground.Y < size then
				kit.fireRing(ground, size * 0.55, 6, size * 0.75, c, hot, 0.6)
				kit.scorch(ground, size * 0.6, 3)
				kit.dust(ground, size * 0.8, kit.soil(ground).color)
			end
		end,
		path = function(ground, _dir, size, _k, c, hot)
			kit.tongue(ground + V(rand(-1, 1), 0, rand(-1, 1)), rand(0.7, 1.2) * size, V(rand(-0.6, 0.6), 0, rand(-0.6, 0.6)), c, hot, size * 0.24, rand(0.6, 1))
			kit.scorch(ground, size * 0.4, 2.4)
		end,
	},
	Gelo = {
		trail = function(host, size, c, _hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.smoke, Color3.fromRGB(220, 242, 255), { Rate = 50, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.5, 1, size * 1.5),
					Transparency = kit.seq(0, 0.5, 1, 1), LightEmission = 0.3, Acceleration = V(0, -2, 0) }),
				kit.emitter(a, TEX.star, c:Lerp(WHITE, 0.5), { Rate = 34, Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, size * 0.3, 1, 0), Brightness = 3, Acceleration = V(0, -8, 0), RotSpeed = NumberRange.new(-180, 180) }),
			}
		end,
		charge = function(p, size, time, c, _hot)
			local host = kit.anchor(CFrame.new(p), time)
			kit.emitter(kit.at(host), TEX.star, c:Lerp(WHITE, 0.6), { Rate = 60, Lifetime = NumberRange.new(0.4, 0.6), Speed = NumberRange.new(-size * 2, -size * 1.2), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.6, 0.6, 1, 0), RotSpeed = NumberRange.new(-200, 200), Brightness = 3 })
			kit.light(host, c, size * 4, time, true)
			Formas.swirl(CFrame.new(p), size * 0.6, 8, 0.2, WHITE, time)
		end,
		impact = function(p, ground, size, c, hot)
			kit.flash(p, c, size * 0.24)
			Formas.spikes(p, WHITE, 9, 0.4, size * 0.9, 0.28, 0.22)
			mist(p, size * 0.7, 9)
			for _ = 1, 9 do -- lascas que voam e caem
				local l = size * rand(0.05, 0.13)
				local out = kit.randomDir()
				local chip = kit.solid(Enum.PartType.Wedge, Enum.Material.Ice, c:Lerp(WHITE, rand(0.2, 0.7)), V(l * 0.6, l * 2, l), CFrame.new(p) * CFrame.Angles(rand(0, 6), rand(0, 6), 0), 0.8)
				kit.tween(chip, 0.7, { CFrame = CFrame.new(p + out * size * rand(0.5, 1.1) - V(0, size * 0.3, 0)) * CFrame.Angles(rand(-8, 8), rand(-8, 8), 0), Transparency = 1 }, Enum.EasingStyle.Quart)
			end
			if p.Y - ground.Y < size then
				frost(ground, size * 0.75, 1.6)
				for i = 1, 5 do
					local a = i / 5 * TAU + rand(-0.4, 0.4)
					crystal(ground + polar(a, size * 0.35), size * rand(0.35, 0.65), polar(a, 0.55), hot:Lerp(c, 0.5), 1.4)
				end
			end
		end,
		path = function(ground, dir, size, k, c, hot)
			frost(ground, size * 0.5, 1.8)
			for _, s in ipairs({ -1, 1 }) do
				crystal(ground + side(dir) * s * size * rand(0.15, 0.4), size * rand(0.35, 0.6) * k, side(dir) * s * 0.45 + dir * 0.25, hot:Lerp(c, 0.55), 1.6)
			end
		end,
	},
	Raio = {
		trail = function(host, size, c, hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.star, hot, { Rate = 70, Lifetime = NumberRange.new(0.08, 0.2), Speed = NumberRange.new(4, 18), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.45, 1, 0), Squash = kit.seq(0, 2, 1, 3), Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 6 }),
				kit.emitter(a, TEX.glow, c, { Rate = 40, Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(0), Size = kit.seq(0, size, 1, 0), Transparency = kit.seq(0, 0.3, 1, 1), Brightness = 3 }),
			}
		end,
		charge = function(p, size, time, c, hot)
			kit.light(kit.anchor(CFrame.new(p), time), c, size * 4, time, true)
			task.spawn(function()
				for _ = 1, math.ceil(time / 0.07) do
					kit.bolt(p + kit.randomDir() * size * rand(0.7, 1.2), p, if math.random() < 0.4 then hot else c, 0.24, 0.12, 0)
					task.wait(0.07)
				end
			end)
		end,
		impact = function(p, ground, size, c, hot)
			kit.flash(p, c, size * 0.3)
			Formas.starburst(p, size * 0.45, hot, 0.12)
			kit.sparks(p, hot, 20, size * 6)
			for i = 1, 5 do
				local a = i / 5 * TAU + rand(-0.4, 0.4)
				kit.bolt(p, ground + polar(a, size * rand(0.6, 1)), c, 0.4, 0.28, 1)
			end
			if p.Y - ground.Y < size then
				kit.cracks(ground, size * 0.6, c, 5, 1.2)
				kit.scorch(ground, size * 0.45, 2.6)
				kit.groundRing(ground, hot, size, 0.3, 0.4)
			end
		end,
		path = function(ground, dir, size, _k, c, hot)
			kit.bolt(ground + side(dir) * rand(-1, 1) * size * 0.4 + V(0, size * 0.7, 0), ground + dir * rand(-2, 3), if math.random() < 0.4 then hot else c, 0.35, 0.3, 1)
			kit.scorch(ground, size * 0.25, 1.8)
		end,
	},
	Energia = {
		trail = function(host, size, c, hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.energy, c, { Rate = 60, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(0.5, 3), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-260, 260), Size = kit.seq(0, size, 1, size * 0.3), Transparency = kit.seq(0, 0.1, 1, 1), Brightness = 4 }),
				kit.emitter(a, TEX.glow, hot, { Rate = 40, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(2, 7), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.25, 1, 0), LightEmission = 1, Brightness = 4 }),
			}
		end,
		charge = function(p, size, time, c, hot)
			local host = kit.anchor(CFrame.new(p), time)
			kit.emitter(kit.at(host), TEX.glow, c, { Rate = 80, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(-size * 3, -size * 2), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.5, 0.5, 1, 0.1), Squash = kit.seq(0, 2, 1, 3),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 4 })
			kit.light(host, hot, size * 4, time, true)
		end,
		impact = function(p, ground, size, c, hot)
			kit.flash(p, c, size * 0.3)
			Formas.starburst(p, size * 0.45, hot, 0.16)
			Formas.windDome(p, size * 0.8, 5, 0.6, c, 0.4)
			kit.sparks(p, c, 20, size * 5)
			kit.energy(p, c, 10, size * 2, size * 0.3, 4)
			if p.Y - ground.Y < size then
				kit.groundRing(ground, c, size, 0.4, 0.6)
				kit.cracks(ground, size * 0.6, c, 6, 1.4)
				kit.rocks(ground, size * 0.45, 7, size * 0.09)
				kit.dust(ground, size * 0.8, kit.soil(ground).color)
			end
		end,
		path = function(ground, dir, size, k, c, _hot)
			local half = size * 0.45
			kit.cutLine(ground + V(0, 0.2, 0), side(dir), half * 1.4 * k, 0.3, c, 0.6)
			kit.debris(ground, half, 3, 16, 0.5)
		end,
	},
}

--------------------------------------------------------------------------------
-- FORMAS
--------------------------------------------------------------------------------
local FORM: { [string]: (s: Scene, el: Element) -> () } = {}

-- projéteis: cada um sai de um lado, faz uma curva leve e explode junto com o dano do servidor
function FORM.Bolt(s, el)
	local a = s.ability
	local dist = if type(s.more) == "number" then s.more else a.Range
	local count = if type(s.time) == "number" then s.time else a.Hits
	local width = math.clamp(a.Size * 0.2, 0.9, 2.2)
	el.charge(s.pos + s.dir * 2, 3, a.CastTime + 0.1, s.c, s.hot)
	for i = 1, count do
		task.delay(a.CastTime + (i - 1) * a.Interval, function()
			local time = dist / a.Speed
			local lean = side(s.dir) * (if i % 2 == 0 then 1 else -1) * (1.2 + i * 0.3)
			local from, goal = s.pos + s.dir * 2 + lean * 0.5 + V(0, 0.6, 0), s.pos + s.dir * dist
			local host = kit.anchor(CFrame.lookAt(from, goal), time + 0.9)
			local list = el.trail(host, width, s.c, s.hot)
			local parts: { BasePart } = {}
			if s.element == "Gelo" then -- lança de gelo: duas cunhas compridas
				for k = 0, 1 do
					local w = kit.solid(Enum.PartType.Wedge, Enum.Material.Ice, s.hot:Lerp(s.c, 0.4), V(0.5, 5.5, 0.6), host.CFrame, time)
					w.Transparency = 0.1
					table.insert(parts, w)
				end
			else
				table.insert(parts, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, s.c:Lerp(s.hot, 0.45), V(width, width, width), host.CFrame, time))
			end
			kit.light(host, s.c, 14, time, true)
			Formas.thrust(from, s.dir, 6, 1, s.hot, 0.18)
			animate(time, function(t)
				local p = from:Lerp(goal, t) + lean * math.sin(t * math.pi) * 1.4
				local cf = CFrame.lookAt(p, p + (goal - from) + lean * math.cos(t * math.pi) * 3)
				host.CFrame = cf
				for k, w in ipairs(parts) do
					w.CFrame = if s.element == "Gelo" then cf * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.Angles(0, (k - 1) * math.pi, 0) * CFrame.new(0, 0, -0.3) else cf
				end
			end)
			for _, e in ipairs(list) do
				e.Enabled = false
			end
			el.impact(goal, floorOf(goal), a.Size, s.c, s.hot)
			if s.mine then
				s.mine.shake(0.5, 0.18)
			end
		end)
	end
end

-- avanço: rastro do elemento colado no corpo e marca no chão
function FORM.Dash(s, el)
	local a = s.ability
	local dist = if type(s.more) == "number" then s.more else a.Range
	local time = if type(s.time) == "number" then s.time else dist / a.Speed
	kit.flash(s.pos, s.c, 1.8)
	Formas.thrust(s.pos, s.dir, dist, 2.4, s.c, 0.35)
	Formas.swirl(CFrame.lookAt(s.pos, s.pos + s.dir) * CFrame.Angles(math.rad(-90), 0, 0), 4, 8, 0.3, s.hot, 0.45)
	local host = kit.anchor(CFrame.new(s.pos), time + 1)
	local list = el.trail(host, 3, s.c, s.hot)
	kit.light(host, s.c, 24, time, true)
	local marks, stamps = math.ceil(dist / 5), 0
	animate(time, function(t)
		local p = s.pos + s.dir * dist * t
		host.CFrame = CFrame.lookAt(p, p + s.dir)
		if t * marks > stamps then
			stamps += 1
			el.path(floorOf(p), s.dir, a.Size, 1, s.c, s.hot)
			if s.model and stamps % 2 == 0 then
				Movimento.afterimage(s.model, s.c, 0.4)
			end
		end
	end)
	for _, e in ipairs(list) do
		e.Enabled = false
	end
	local goal = s.pos + s.dir * dist
	el.impact(goal, floorOf(goal), a.Size * 0.9, s.c, s.hot)
	if s.mine then
		s.mine.shake(0.9, 0.25)
	end
end

function FORM.Blink(s, el)
	local dist = if type(s.more) == "number" then s.more else s.ability.Range
	local goal = s.pos + s.dir * dist
	Formas.starburst(s.pos, 3, s.hot, 0.14)
	kit.ring(CFrame.new(s.pos) * CFrame.Angles(math.rad(90), 0, 0), s.c, 5, 0.4, 0.25, 0.4)
	for i = 0, 2 do
		if s.element == "Raio" then
			kit.bolt(s.pos + V(0, i - 1, 0), goal + V(0, 1 - i, 0), if i == 1 then s.hot else s.c, 0.5, 0.35, 3)
		else
			Formas.thrust(s.pos + V(0, i - 1, 0), s.dir, dist, 0.7, if i == 1 then s.hot else s.c, 0.3)
		end
	end
	for k = 1, 4 do
		el.path(floorOf(s.pos:Lerp(goal, k / 5)), s.dir, s.ability.Size, 0.8, s.c, s.hot)
	end
	kit.ring(CFrame.new(goal) * CFrame.Angles(math.rad(90), 0, 0), s.c, 0.5, 7, 0.3, 0.5)
	kit.flash(goal, s.c, 2)
	kit.sparks(goal, s.hot, 16, 34)
	if s.mine then
		s.mine.punch(16, 0.45)
	end
end

-- anel de aviso no chão enquanto carrega
local function mark(ground: Vector3, radius: number, time: number, c: Color3, hot: Color3)
	kit.sigil(ground, c, hot, radius, time + 0.3)
	kit.ring(CFrame.new(ground + V(0, 0.5, 0)), c, radius, radius * 0.96, time + 0.1, 0.35)
end

local BURST: { [string]: (s: Scene, el: Element, ground: Vector3, radius: number) -> () } = {}
-- Pilar do Inferno / Pilar Azul: coluna de fogo que gira enquanto o dano pulsa
function BURST.Pilar(s, _el, ground, radius)
	local a = s.ability
	local time = (a.Hits - 1) * a.Interval + 0.4
	kit.pillar(ground, s.c, s.c:Lerp(s.hot, 0.5), radius * 0.42, 48)
	kit.fireRing(ground, radius * 0.5, 10, 24, s.c, s.hot, 1.1)
	kit.fireRing(ground, radius * 0.9, 14, 12, s.c, s.hot, 1.1)
	kit.cracks(ground, radius, s.c, 9, time + 1)
	kit.scorch(ground, radius, 5)
	kit.rocks(ground, radius * 0.7, 10, 1.4)
	for k = 0, 2 do
		local path = {}
		for i = 0, 12 do
			local q = k / 3 * TAU + i * 0.7
			path[i + 1] = ground + polar(q, radius * (0.55 - i * 0.015)) + V(0, i * 3.2, 0)
		end
		kit.serpent(path, 0.55, 1.8, 0.9, if k == 1 then s.hot else s.c, s.hot, time * 0.6)
	end
	for i = 0, a.Hits - 1 do
		task.delay(i * a.Interval, function()
			kit.fireRing(ground, radius * (0.35 + 0.12 * (i % 5)), 9, 11 - i, s.c, s.hot, 0.6)
			kit.embers(ground + V(0, 4, 0), s.hot, 20, 34, 26)
			if s.mine then
				s.mine.shake(0.8, 0.2)
			end
		end)
	end
	kit.smoke(kit.at(kit.anchor(CFrame.new(ground + V(0, 26, 0)), 4)), radius, radius * 0.6, 10, 3, Color3.fromRGB(52, 42, 40))
end
-- Supernova: o sol já cresceu na carga; aqui ele estoura
function BURST.Supernova(s, _el, ground, radius)
	local p = s.pos
	kit.flash(p + V(0, 6, 0), s.c, 4.5)
	Formas.starburst(p + V(0, 6, 0), radius * 0.3, s.hot, 0.16)
	Formas.spikes(p + V(0, 6, 0), s.hot, 18, 4, radius * 1.5, 1.1, 0.4)
	kit.dome(p, s.c, radius, 0.7)
	task.delay(0.1, function()
		kit.dome(p, s.hot, radius * 0.75, 0.6)
	end)
	Formas.windDome(p, radius * 0.9, 9, 2, s.c, 0.7)
	for i = 1, 3 do
		task.delay((i - 1) * 0.09, function()
			kit.fireRing(ground, radius * (0.25 + i * 0.22), 8 + i * 5, 17 - i * 3, s.c, s.hot, 1.1)
			kit.groundRing(ground, if i == 2 then s.hot else s.c, radius * (0.8 + i * 0.15), 0.6, 1.6)
		end)
	end
	kit.puffs(ground + V(0, 4, 0), radius * 0.7, radius * 0.2, s.hot, s.c, 16, 1)
	Formas.meteors(p + V(0, 8, 0), s.c, 12, 90, 1.6, ground.Y)
	Formas.crater(ground, radius * 0.35, s.c, 5)
	kit.scorch(ground, radius * 0.8, 6)
	kit.rocks(ground, radius * 0.4, 16, 2.4)
	kit.embers(p, s.hot, 70, 70, 14)
	kit.smoke(kit.at(kit.anchor(CFrame.new(ground + V(0, 10, 0)), 4)), radius * 0.9, radius * 0.4, 16, 3, Color3.fromRGB(58, 46, 42))
end
-- Campo Congelante: chão vira gelo em ondas e uma floresta de cristais sobe
function BURST.Campo(s, _el, ground, radius)
	frost(ground, radius, 3.4)
	kit.groundRing(ground, WHITE, radius, 0.45, 1.2)
	Formas.windDome(ground + V(0, 2, 0), radius * 0.9, 7, 1, WHITE, 0.5)
	mist(ground + V(0, 2, 0), radius * 0.8, 22)
	for r = 1, 3 do
		task.delay((r - 1) * 0.07, function()
			local n = 5 + r * 4
			for i = 1, n do
				local a = i / n * TAU + rand(-0.15, 0.15)
				crystal(floorOf(ground + polar(a, radius * r * 0.3) + V(0, 3, 0)), rand(4, 7) + r * 1.4, polar(a, 0.35 + r * 0.12), s.c:Lerp(s.hot, rand(0.2, 0.9)), 2.6)
			end
		end)
	end
	local host = kit.anchor(CFrame.new(ground + V(0, 14, 0)), 3.5, V(radius * 1.8, 1, radius * 1.8))
	kit.emitter(host, TEX.star, WHITE, { Rate = 60, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(2, 6), EmissionDirection = Enum.NormalId.Bottom, Size = kit.seq(0, 0.35, 1, 0.1), RotSpeed = NumberRange.new(-120, 120), Drag = 0.5, Brightness = 2 })
end
-- Julgamento do Céu: um raio enorme, com as nuvens abertas por selos
function BURST.Julgamento(s, el, ground, radius)
	local sky = ground + V(rand(-8, 8), 130, rand(-8, 8))
	for i = 1, 5 do
		kit.bolt(sky + polar(i / 5 * TAU, 6), ground + polar(i / 5 * TAU, 1.5), if i % 2 == 0 then s.hot else s.c, if i == 1 then 5 else 2.4, 0.6, 5)
	end
	kit.pillar(ground, s.c, s.hot, 9, 130)
	kit.dome(ground, s.c, radius, 0.55)
	el.impact(ground + V(0, 2, 0), ground, radius * 0.8, s.c, s.hot)
	Formas.crater(ground, radius * 0.4, s.c, 5)
	kit.rocks(ground, radius * 0.5, 16, 2.2)
	task.spawn(function()
		for _ = 1, 8 do -- descargas que ficam andando pelo chão
			local a, b = kit.around(ground, radius), kit.around(ground, radius)
			kit.bolt(a + V(0, 0.6, 0), b + V(0, 0.6, 0), s.c, 0.6, 0.3, 2)
			task.wait(0.09)
		end
	end)
end
-- Cem Golpes: punhos de luz
function BURST.Golpes(s, _el, ground, radius)
	local a = s.ability
	local from = s.pos - s.dir * a.Range
	for i = 1, a.Hits do
		task.delay((i - 1) * a.Interval, function()
			local goal = s.pos + side(s.dir) * rand(-0.5, 0.5) * radius + V(0, rand(-1, 4), 0)
			Formas.thrust(from + V(0, rand(-0.5, 1.5), 0), (goal - from).Unit, (goal - from).Magnitude, 1.1, if i % 3 == 0 then s.hot else s.c, 0.16)
			Formas.starburst(goal, rand(1.4, 2.6), s.hot, 0.12)
			kit.sparks(goal, s.c, 6, 30)
			if s.mine and i % 2 == 0 then
				s.mine.shake(0.4, 0.1)
			end
		end)
	end
	task.delay(a.Hits * a.Interval, function()
		kit.dome(s.pos, s.c, radius, 0.4)
		kit.groundRing(ground, s.hot, radius * 1.3, 0.4, 1)
	end)
end
local BURST_OF: { [string]: string } = { PilarFogo = "Pilar", PilarAzul = "Pilar", Supernova = "Supernova", CampoCongelante = "Campo", JulgamentoCeu = "Julgamento", CemGolpes = "Golpes" }

function FORM.Burst(s, el)
	local a = s.ability
	local radius = if type(s.more) == "number" then s.more else a.Size
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local ground = floorOf(s.pos)
	mark(ground, radius, cast, s.c, s.hot)
	local kind = BURST_OF[a.Id]
	if kind == "Supernova" then -- um sol nasce acima da cabeça e puxa tudo para dentro
		local spot = CFrame.new(s.pos + V(0, 13, 0))
		local sun = VfxOrbe.new(spot, { Color = s.c, Hot = s.hot, Size = 11, Life = cast + 0.05, Orbits = 3, Zigzags = 3 })
		el.charge(spot.Position, 16, cast, s.c, s.hot)
		task.spawn(animate, cast, function(t: number)
			sun.move(spot * CFrame.new(0, -7 * math.max(0, t - 0.8) / 0.2, 0), 0.08 + 0.92 * t * t)
		end)
	elseif kind == "Julgamento" then
		for i = 1, 3 do
			kit.sigil(ground + V(0, 34 + i * 9, 0), if i == 2 then s.hot else s.c, s.hot, radius * (0.4 + i * 0.22), cast + 0.5)
		end
		el.charge(ground + V(0, 40, 0), 22, cast, s.c, s.hot)
	else
		el.charge(s.pos, 5, cast, s.c, s.hot)
	end
	task.wait(cast)
	if s.mine then
		local big = a.Slot == "V"
		s.mine.shake(if big then 2.2 else 1.1, if big then 0.8 else 0.35)
		s.mine.punch(if big then 18 else 8, if big then 0.8 else 0.4)
		if big then
			s.mine.impact(1)
			s.mine.flash(s.hot, 0.3)
		end
	end
	if kind then
		BURST[kind](s, el, ground, radius)
	else
		kit.dome(s.pos, s.c, radius, 0.45)
		el.impact(s.pos, ground, radius, s.c, s.hot)
	end
end

-- onda reta. Gelo: muralha de cristais que cresce; energia: três garras de luz
function FORM.Lane(s, el)
	local a = s.ability
	local width = if type(s.more) == "number" then s.more else a.Size
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local big = a.Slot == "V"
	el.charge(s.pos + V(0, if big then 8 else 1, 0), if big then 14 else 3, cast, s.c, s.hot)
	if big then
		kit.sigil(floorOf(s.pos), s.c, s.hot, 12, cast + 0.4)
	end
	task.wait(cast)
	if s.mine then
		s.mine.shake(if big then 2 else 0.8, if big then 0.9 else 0.25)
		s.mine.punch(if big then 16 else 7, 0.6)
		if big then
			s.mine.flash(s.hot, 0.35)
		end
	end
	local time = a.Range / a.Speed
	if s.element == "Gelo" then
		local steps = math.ceil(a.Range / 7)
		for i = 1, steps do
			local center = floorOf(s.pos + s.dir * (i / steps * a.Range))
			frost(center, width * 0.8, 3)
			for k = -2, 2 do
				local tall = (1 - math.abs(k) * 0.24) * (7 + 15 * i / steps) * rand(0.75, 1.15)
				crystal(center + side(s.dir) * k * width * 0.36 + s.dir * rand(-2, 2), tall, side(s.dir) * k * 0.2 + s.dir * 0.4, s.c:Lerp(s.hot, rand(0.2, 0.9)), 2.6 + i * 0.03)
			end
			if i % 3 == 0 then
				mist(center + V(0, 5, 0), width * 0.8, 6)
				kit.debris(center, width * 0.6, 4, 26, 0.9)
			end
			task.wait(time / steps)
		end
		local goal = s.pos + s.dir * a.Range
		el.impact(goal, floorOf(goal), width * 1.4, s.c, s.hot)
		return
	end
	-- garras: três luas crescentes que cortam o chão
	Formas.starburst(s.pos + s.dir * 3, 2.6, s.hot, 0.14)
	for i = -1, 1 do
		kit.blade(s.pos + side(s.dir) * i * width * 0.4 + V(0, 0.5, 0), s.dir, a.Range, width * 0.62, 1.5, if i == 0 then s.hot else s.c, time + 0.12, math.rad(72 + i * 8))
	end
	local steps = math.ceil(a.Range / 8)
	for i = 1, steps do
		el.path(floorOf(s.pos + s.dir * (i / steps * a.Range)), s.dir, width, 1, s.c, s.hot)
		task.wait(time / steps)
	end
end

-- rugido: anéis de ar em leque, com o chão arrancado
function FORM.Cone(s, el)
	local a = s.ability
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	el.charge(s.pos + V(0, 1.5, 0), 5, cast, s.c, s.hot)
	task.wait(cast)
	local mouth = CFrame.lookAt(s.pos + V(0, 1.5, 0), s.pos + V(0, 1.5, 0) + s.dir)
	kit.flash(mouth.Position + s.dir * 2, s.c, 2.4)
	if s.mine then
		s.mine.shake(2, 0.7)
		s.mine.punch(14, 0.7)
	end
	local open = math.rad(a.Size / 2)
	for i = 1, 6 do
		task.delay((i - 1) * 0.07, function()
			local d = a.Range * i / 6
			kit.ring(CFrame.new(mouth.Position + s.dir * d * 0.75) * mouth.Rotation * CFrame.Angles(math.rad(90), 0, 0), if i % 2 == 0 then s.hot else s.c, d * 0.2, d * 0.75, 0.4, 0.9)
			for k = -2, 2 do
				local out = CFrame.Angles(0, open * k / 2.4, 0) * s.dir
				local ground = floorOf(s.pos + out * d)
				kit.dust(ground, 5, kit.soil(ground).color)
				if i % 2 == 0 then
					kit.debris(ground, 3, 2, 26, 0.8)
				end
			end
		end)
	end
	for k = -3, 3 do
		Formas.thrust(mouth.Position, CFrame.Angles(0, open * k / 3.2, 0) * s.dir, a.Range, 1.6, if k % 2 == 0 then s.c else s.hot, 0.4)
	end
	kit.cracks(floorOf(s.pos + s.dir * 6), 12, s.c, 7, 1.6)
end

function FORM.Chain(s, el)
	local path = if type(s.more) == "table" then s.more else {}
	el.charge(s.pos + s.dir * 2, 2.5, 0.12, s.c, s.hot)
	local from = s.pos + s.dir * 1.5
	for i, p in ipairs(path) do
		if typeof(p) ~= "Vector3" then
			return
		end
		kit.bolt(from, p, s.c, 1.1 - i * 0.08, 0.4, 3)
		kit.bolt(from, p, s.hot, 0.5, 0.28, 1)
		el.impact(p, floorOf(p), 5.5, s.c, s.hot)
		from = p
		if s.mine then
			s.mine.shake(0.5, 0.14)
		end
		task.wait(s.ability.Interval)
	end
end

function FORM.Strikes(s, el)
	local p = s.pos
	local ground = floorOf(p)
	if s.more == "golpe" then
		local sky = ground + V(rand(-14, 14), 90, rand(-14, 14))
		if s.element == "Raio" then
			kit.bolt(sky, ground, s.c, 2, 0.45, 4)
			kit.bolt(sky, ground, s.hot, 0.9, 0.3, 1)
			el.impact(ground + V(0, 1, 0), ground, 7, s.c, s.hot)
		else -- estrela cadente
			kit.meteor(ground + V(rand(-20, 20), 60, rand(-20, 20)), ground, 2.4, s.c, s.hot, 0.18)
			task.wait(0.18)
			el.impact(ground + V(0, 1, 0), ground, 7, s.c, s.hot)
		end
		if s.mine then
			s.mine.shake(0.7, 0.18)
		end
		return
	end
	local radius = if type(s.more) == "number" then s.more else s.ability.Size
	local cast = if type(s.time) == "number" then s.time else s.ability.CastTime
	mark(ground, radius, cast + s.ability.Hits * s.ability.Interval, s.c, s.hot)
	kit.sigil(ground + V(0, 46, 0), s.c, s.hot, radius * 0.9, cast + s.ability.Hits * s.ability.Interval + 0.3)
end

-- ESFERA: cresce devagar puxando gotas de energia, sai reta e abre uma cratera que some depois
local held: { [Model]: { orb: VfxOrbe.Orb, size: number } } = setmetatable({}, { __mode = "k" }) :: any
function FORM.Orb(s, el)
	local a = s.ability
	local size = if a.Slot == "V" then 13 else 6
	local dark = a.Slot == "V"
	local function make(cf: CFrame, life: number): VfxOrbe.Orb
		return VfxOrbe.new(cf, { Color = s.hot, Hot = s.c, Size = size, Life = life, Dark = dark, Orbits = 3, Zigzags = if dark then 6 else 2, Second = s.hot })
	end
	if s.more == "tiro" then
		local dist = if type(s.time) == "number" then s.time else a.Range
		local time = dist / a.Speed
		local from = s.pos + s.dir * (3 + size * 0.5) + V(0, size * 0.25, 0)
		local goal = s.pos + s.dir * dist
		local orb = make(CFrame.new(from), time + 0.05)
		orb.move(CFrame.new(from), 1)
		for i = 0, 2 do -- anéis do disparo
			kit.ring(CFrame.lookAt(from, goal) * CFrame.new(0, 0, i * 4) * CFrame.Angles(math.rad(90), 0, 0), if i == 1 then s.hot else s.c, 2, size * (2.2 - i * 0.4), 0.4, 1)
		end
		if s.mine then
			s.mine.shake(1.6, 0.4)
			s.mine.punch(16, 0.7)
		end
		local steps, stamps = math.ceil(dist / 9), 0
		animate(time, function(t)
			local p = from:Lerp(goal, t)
			orb.move(CFrame.new(p), 1)
			if t * steps > stamps then
				stamps += 1
				local ground = floorOf(p)
				kit.dust(ground, size * 0.7, kit.soil(ground).color)
				kit.debris(ground, size * 0.4, 3, 24, 0.9)
			end
		end)
		local ground = floorOf(goal)
		local radius = a.Size
		kit.flash(goal, s.c, if dark then 8 else 4)
		Formas.starburst(goal, radius * 0.55, s.hot, 0.24)
		Formas.spikes(goal, s.c, 16, 3, radius * 1.4, 1.1, 0.4)
		kit.dome(goal, s.c, radius, 0.8)
		Formas.windDome(goal, radius, 9, 2, s.hot, 0.7)
		el.impact(goal, ground, radius * 0.7, s.c, s.hot)
		kit.groundRing(ground, s.hot, radius * 1.2, 0.7, 2)
		if dark then
			kit.pillar(ground, s.c, s.hot, 14, 90)
			Formas.meteors(goal, s.c, 12, 90, 1.5, ground.Y)
			kit.smoke(kit.at(kit.anchor(CFrame.new(ground + V(0, 8, 0)), 4)), radius * 0.8, radius * 0.4, 14, 3, Color3.fromRGB(60, 48, 52))
		end
		Formas.crater(ground, radius * 0.42, s.c, if dark then 7 else 3)
		kit.rocks(ground, radius * 0.45, if dark then 18 else 9, radius * 0.06)
		if s.mine then
			s.mine.shake(if dark then 2.8 else 1.2, if dark then 1 else 0.4)
			if dark then
				s.mine.impact(1)
				s.mine.flash(s.hot, 0.35)
			end
		end
		return
	end
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local ground = floorOf(s.pos)
	local spot = CFrame.new(s.pos + V(0, 5 + size * 0.55, 0))
	local orb = make(spot, cast)
	el.charge(spot.Position, size * 1.6, cast, s.c, s.hot)
	kit.cracks(ground, 10, s.c, 8, cast)
	if s.model then
		held[s.model] = { orb = orb, size = size }
	end
	local rocks = 0
	animate(cast, function(t)
		orb.move(spot * CFrame.new(kit.randomDir() * 0.12 * t), 0.06 + 0.94 * t ^ 1.4)
		if t * 7 > rocks then -- pedras e ondas de pressão enquanto cresce
			rocks += 1
			kit.groundRing(ground, s.c, 8 + rocks * 2, 0.5, 0.5)
			kit.debris(ground, 7, 3, 20, 0.6)
			if s.mine then
				s.mine.shake(0.25 + 0.6 * t, 0.2)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- UTILIDADE (F): voo, escudo e contra-golpe acompanham o corpo
--------------------------------------------------------------------------------
local following: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function follow(s: Scene, time: number, fn: (root: BasePart, t: number) -> ())
	local model = s.model
	local serial = 0
	if model then
		serial = (following[model] or 0) + 1
		following[model] = serial
	end
	local started = os.clock()
	while os.clock() - started < time do
		local root = rootOf(s)
		if not root or not model or following[model] ~= serial then
			return
		end
		fn(root, (os.clock() - started) / time)
		task.wait()
	end
end

function FORM.Fly(s, el)
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	local ground = floorOf(s.pos)
	el.impact(s.pos, ground, 9, s.c, s.hot)
	kit.groundRing(ground, s.hot, 14, 0.5, 1)
	local host = kit.anchor(CFrame.new(s.pos), time + 0.8)
	local list = el.trail(host, 1.6, s.c, s.hot)
	-- asas de luz: três penas de cada lado
	local wings: { { beam: Beam, tip: Attachment, k: number, s: number } } = {}
	for _, sign in ipairs({ -1, 1 }) do
		for k = 1, 3 do
			local a0, a1 = kit.at(host, V(sign * 0.5, 1.2, 0.6)), kit.at(host, V(sign * 5, 2, 2))
			for order, layer in ipairs({ { 2.4, s.c, 0.35 }, { 0.8, kit.core(s.hot), 0 } }) do
				local b = kit.beam(host, a0, a1, ColorSequence.new(layer[2] :: Color3), layer[1] :: number, 0.05, NumberSequence.new(layer[3] :: number, 1), TEX.glow)
				b.CurveSize0, b.CurveSize1, b.ZOffset = sign * 1.4, 0, order * 0.1
				table.insert(wings, { beam = b, tip = a1, k = k, s = sign })
			end
		end
	end
	follow(s, time, function(root, _t)
		host.CFrame = root.CFrame
		local flap = math.sin(os.clock() * 7)
		for _, w in ipairs(wings) do
			w.tip.Position = V(w.s * (6.6 - w.k * 1.1), 5.2 - w.k * 2.3 + flap * (1.8 - w.k * 0.3), 2.2 + w.k * 0.6)
		end
	end)
	for _, e in ipairs(list) do
		e.Enabled = false
	end
	for _, w in ipairs(wings) do
		w.beam:Destroy()
	end
end

local function finish(s: Scene, el: Element) -- fim do escudo ou contra-golpe
	local radius = if type(s.time) == "number" then s.time else s.ability.Size
	if s.model then
		following[s.model] = (following[s.model] or 0) + 1
	end
	local ground = floorOf(s.pos)
	if s.more == "quebra" then
		kit.dome(s.pos, s.c, radius, 0.5)
		Formas.windDome(s.pos, radius * 0.9, 7, 1.2, s.hot, 0.5)
		el.impact(s.pos, ground, radius * 0.8, s.c, s.hot)
		if s.mine then
			s.mine.shake(1.6, 0.4)
			s.mine.punch(10, 0.5)
		end
	else
		kit.sparks(s.pos, s.c, 14, 20)
	end
end

function FORM.Shield(s, el)
	if s.more == "quebra" or s.more == "fim" then
		finish(s, el)
		return
	end
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	kit.flash(s.pos, s.c, 2)
	kit.groundRing(floorOf(s.pos), s.c, 9, 0.4, 0.8)
	local host = kit.anchor(CFrame.new(s.pos), time + 0.8)
	local beast = s.ability.Id == "MantoBesta"
	local list = el.trail(host, if beast then 3 else 1, s.c, s.hot)
	local shell = kit.solid(Enum.PartType.Ball, Enum.Material.ForceField, s.c, V(1, 1, 1), host.CFrame, time + 0.1)
	shell.Transparency = if beast then 0.4 else 0
	kit.tween(shell, 0.25, { Size = V(10, 10, 10) }, Enum.EasingStyle.Back)
	local hoops = {}
	for i = 1, 2 do
		hoops[i] = Formas.hoop(host, CFrame.Angles(math.rad(35 * (if i == 1 then 1 else -1)), 0, 0), 5.2, 0.16, s.hot, 0.4)
	end
	local shards: { BasePart } = {}
	if s.element == "Gelo" then -- placas de gelo em órbita
		for i = 1, 6 do
			local w = kit.solid(Enum.PartType.Wedge, Enum.Material.Ice, s.c:Lerp(s.hot, i / 6), V(0.5, 3.4, 1.4), host.CFrame, time)
			w.Transparency = 0.15
			shards[i] = w
		end
	end
	local nextTail = 0
	follow(s, time, function(root, t)
		host.CFrame = CFrame.new(root.Position)
		shell.CFrame = host.CFrame * CFrame.Angles(0, os.clock() * 1.5, 0)
		for i, w in ipairs(shards) do
			local q = i / #shards * TAU + os.clock() * 2.4
			w.CFrame = CFrame.new(root.Position + polar(q, 4.4) + V(0, math.sin(os.clock() * 3 + i) * 0.6, 0)) * CFrame.Angles(0, -q, math.rad(12))
		end
		for _, h in ipairs(hoops) do
			h.fade(if t > 0.85 then (1 - t) / 0.15 else 1)
		end
		if beast and os.clock() > nextTail then -- labaredas que chicoteiam atrás, como caudas
			nextTail = os.clock() + 0.16
			local back = -root.CFrame.LookVector * FLAT
			kit.tongue(root.Position + back * 1.4 - V(0, 1.4, 0), 6, (back + side(back) * rand(-0.9, 0.9)) * 4.5, s.c, s.hot, 1.5, 0.5)
		end
	end)
	for _, e in ipairs(list) do
		e.Enabled = false
	end
	shell:Destroy()
	host:Destroy()
	for _, w in ipairs(shards) do
		w:Destroy()
	end
end

function FORM.Counter(s, el)
	if s.more == "quebra" then
		finish(s, el)
		return
	end
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	kit.flash(s.pos, s.hot, 1.4)
	local host = kit.anchor(CFrame.new(s.pos), time + 0.2)
	local hoop = Formas.hoop(host, CFrame.new(), 4.6, 0.22, s.c, 0.3)
	local inner = Formas.hoop(host, CFrame.Angles(math.rad(90), 0, 0), 3.8, 0.12, s.hot, 0.4)
	local nextBolt = 0
	follow(s, time, function(root, t)
		host.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, os.clock() * 5, 0)
		hoop.size(1 - 0.25 * t)
		inner.size(1 - 0.25 * t)
		if s.element == "Raio" and os.clock() > nextBolt then
			nextBolt = os.clock() + 0.09
			local p = root.Position + kit.randomDir() * 4
			kit.bolt(p, root.Position + kit.randomDir() * 3, s.c, 0.25, 0.14, 0)
		end
	end)
	host:Destroy()
end

--------------------------------------------------------------------------------
-- ENTRADA
--------------------------------------------------------------------------------
function VfxElementos.play(s: Scene)
	local form, el = FORM[s.ability.Shape], ELEMENT[s.element] or ELEMENT.Energia
	if form and (s.mine or kit.visible(s.pos)) then
		task.spawn(form, s, el)
	end
end

return VfxElementos
