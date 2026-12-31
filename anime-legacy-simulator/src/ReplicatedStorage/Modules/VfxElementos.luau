--!strict
-- VfxElementos (ModuleScript) — ReplicatedStorage > Modules > VfxElementos
-- Efeitos das habilidades por tecla (PowerConfig). Duas partes: o que é de cada ELEMENTO (como queima, congela, eletrocuta ou explode)
-- e o que é de cada FORMA (projétil, avanço, área, onda...). Assim um poder novo já nasce com efeito, só com as cores dele.
-- Roda só no CLIENTE e não desenha nada longe da câmera.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxFlip = require(script.Parent:WaitForChild("VfxFlip"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local VfxResto = require(script.Parent:WaitForChild("VfxResto"))
local VfxVaria = require(script.Parent:WaitForChild("VfxVaria"))
local VfxPacote = require(script.Parent:WaitForChild("VfxPacote"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand, animate = Vector3.new, Formas.rand, Formas.animate
local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2
local FLAT = V(1, 0, 1)

type Ability = PowerConfig.Ability
export type Scene = {
	element: string, ability: Ability, c: Color3, hot: Color3, model: Model?,
	pos: Vector3, dir: Vector3, more: any, time: any,
	mine: { shake: (number, number) -> (), punch: (number, number) -> (), impact: (number, Vector3?, Color3?) -> (), flash: (Color3, number) -> () }?, -- câmera de quem usou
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
-- cacho de cristais. Brota com um tranco, fica e afunda
local function grow(shape: VfxMalha.Shape, life: number, move: (k: number) -> ())
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local t = os.clock() - t0
			if t < 0.24 then
				local u = t / 0.24 - 1
				move(1 + 2.4 * u ^ 3 + 1.4 * u ^ 2) -- passa um pouco do tamanho e volta
				task.wait()
			elseif t < life then
				move(1)
				task.wait(life - t)
			else
				local u = math.min(1, (t - life) / 0.5)
				move(1 - u * u)
				shape.part.Transparency = math.max(shape.part.Transparency, u * u)
				if u >= 1 then
					break
				end
				task.wait()
			end
		end
		shape.part:Destroy()
	end)
end
local function crystal(base: Vector3, height: number, lean: Vector3, color: Color3, life: number)
	local width = height * rand(0.36, 0.5)
	local up = (V(0, 1, 0) + lean).Unit
	local at = CFrame.lookAt(base, base + up) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.Angles(0, rand(0, TAU), 0)
	if VfxMalha.icy() then
		local shape = VfxMalha.new("Cristal" .. math.random(1, 3), at, V(1, 1, 1) * 0.05, { Color = color, Life = life + 0.8, Alpha = 0.04, Matte = true })
		if shape then
			shape.part.CastShadow = height > 5
			grow(shape, life, function(k)
				local tall = height * math.max(0.03, k)
				shape.move(at, V(height * (0.75 + 0.35 * k), tall * 1.12, height * (0.75 + 0.35 * k)))
			end)
			return
		end
	end
	-- sem a malha: quatro cunhas em cruz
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
	local spot = CFrame.new(ground + V(0, 0.02, 0)) * CFrame.Angles(0, rand(0, TAU), 0)
	local shape = if VfxMalha.icy() then VfxMalha.new("Placa", spot, V(0.1, 0.1, 0.1), { Color = Color3.fromRGB(176, 224, 250), Life = life + 0.8, Alpha = 0.12, Matte = true }) else nil
	if shape then
		local tall = math.clamp(radius, 3, 14)
		grow(shape, life, function(k)
			shape.move(spot, V(radius * math.clamp(k, 0.05, 1), tall * math.max(0.1, k), radius * math.clamp(k, 0.05, 1)))
		end)
		return
	end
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
-- marca do pacote no chão: rachadura com brasa na cor do golpe. `only` = só a rachadura, sem chamas saindo
local CRACK = { Impact1 = true, Impact2 = true }
local function crack(ground: Vector3, size: number, c: Color3, hot: Color3, only: boolean?)
	kit.pack("Rachadura", ground + V(0, 0.3, 0), { Scale = math.min(size, 40) / 10, Color = c, Hot = hot, Only = if only then CRACK else nil })
end
-- clarão do segundo pacote no lugar do acerto, na cor do golpe. false = tela cheia, e o golpe usa o clarão simples
local function blast(name: string, p: Vector3, size: number, c: Color3, hot: Color3): boolean
	return kit.combat(name, CFrame.new(p), { Size = math.min(size * 1.5, 44), Color = c, Hot = hot })
end
type Element = {
	trail: (host: BasePart, size: number, c: Color3, hot: Color3) -> { ParticleEmitter },
	charge: (p: Vector3, size: number, time: number, c: Color3, hot: Color3) -> (),
	impact: (p: Vector3, ground: Vector3, size: number, c: Color3, hot: Color3) -> (),
	path: (ground: Vector3, dir: Vector3, size: number, k: number, c: Color3, hot: Color3) -> (), -- marca deixada por avanço ou onda
}
local ELEMENT: { [string]: Element } = {
	Fogo = {
		trail = function(host, size, c, hot)
			return VfxPacote.trail(host, "Bola", { Scale = size * 0.38, Color = c, Hot = hot }) -- bola de fogo do pacote
		end,
		charge = function(p, size, time, c, hot)
			local host = kit.anchor(CFrame.new(p), time)
			kit.emitter(kit.at(host), TEX.glow, hot, { Color = kit.cooling(hot, c), Rate = 70, Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(-size * 2.4, -size * 1.6), SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Sphere,
				Size = kit.seq(0, 0, 0.6, 0.5, 1, 0.1), LightEmission = 1, Brightness = 5 })
			kit.light(host, c, size * 4, time, true)
		end,
		impact = function(p, ground, size, c, hot)
			kit.flash(p, c, size * 0.22)
			local foot = if p.Y - ground.Y < size then ground else p - V(0, size * 0.3, 0)
			if not kit.pack("Explosao", p, { Scale = math.min(size, 40) / 10, Color = c, Hot = hot }) then
				kit.puffs(p, size * 0.4, size * 0.4, hot, c, 8, 0.6)
			end
			kit.blaze(foot, size * 0.35, size * 0.8, c, hot, 0.35)
			kit.sparks(p, c, 22, size * 5)
			if p.Y - ground.Y < size then
				kit.fireRing(ground, size * 0.55, 6, size * 0.75, c, hot, 0.6)
				kit.scorch(ground, size * 0.6, 3)
				crack(ground, size, c, hot)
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
			if not blast("Critico", p, size * 0.8, c, hot) then
				kit.flash(p, c, size * 0.24)
			end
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
				crack(ground, size * 0.9, c, hot, true)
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
			if not blast(if size >= 14 then "Supremo" else "Faisca", p, size, c, hot) then
				kit.flash(p, c, size * 0.3)
				Formas.starburst(p, size * 0.45, hot, 0.12)
			end
			kit.sparks(p, hot, 20, size * 6)
			local low = p.Y - ground.Y < size
			kit.pack("Raio", if low then ground + V(0, 0.3, 0) else p, { Scale = math.min(size, 40) / 9, Color = c, Hot = hot })
			VfxFlip.play("Faisca", p, { Size = math.min(40, size * 1.5), Color = c, Hot = WHITE, Life = 0.34, From = 0.85, Front = 1 }) -- descarga desenhada
			for i = 1, 3 do
				local a = i / 3 * TAU + rand(-0.4, 0.4)
				kit.bolt(p, ground + polar(a, size * rand(0.6, 1)), c, 0.4, 0.28, 1)
			end
			if low then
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
	-- SOMBRA: brasas pretas com borda vermelha e fumaça que se abre; tudo translúcido, para ninguém sumir atrás
	Sombra = {
		trail = function(host, size, c, _hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.smoke, Color3.fromRGB(26, 12, 26), { Rate = 40, Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-120, 120),
					Size = kit.seq(0, size * 0.7, 1, size * 1.8), Transparency = kit.seq(0, 0.35, 0.5, 0.65, 1, 1), LightEmission = 0 }),
				kit.emitter(a, TEX.energy, c, { Rate = 46, Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-260, 260),
					Size = kit.seq(0, size * 0.9, 1, 0.1), Transparency = kit.seq(0, 0.15, 0.6, 0.45, 1, 1), Brightness = 4 }),
			}
		end,
		charge = function(p, size, time, c, _hot)
			local host = kit.anchor(CFrame.new(p), time)
			kit.emitter(kit.at(host), TEX.glow, c, { Rate = 70, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(-size * 2.6, -size * 1.7), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.5, 0.5, 1, 0.1),
				Squash = kit.seq(0, 2.5, 1, 1), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 4 })
			kit.emitter(kit.at(host), TEX.smoke, Color3.fromRGB(20, 8, 20), { Rate = 26, Lifetime = NumberRange.new(0.4, 0.6), Speed = NumberRange.new(-size, -size * 0.6), SpreadAngle = Vector2.new(180, 180),
				Size = kit.seq(0, size * 0.5, 1, 0.2), Transparency = kit.seq(0, 1, 0.4, 0.5, 1, 0.8), LightEmission = 0 })
			kit.light(host, c, size * 3, time, true)
		end,
		impact = function(p, ground, size, c, hot)
			blast("Sombra", p, size, c, hot)
			Formas.spikes(p, Color3.fromRGB(16, 6, 16), 13, size * 0.12, size * 1.05, size * 0.07, 0.34)
			Formas.spikes(p, c, 7, size * 0.1, size * 0.8, size * 0.03, 0.26)
			VfxFlip.play("Fumaca", p, { Size = math.min(34, size * 1.7), Color = Color3.fromRGB(34, 14, 34), Hot = c, Life = 0.7, From = 0.5, Alpha = 0.72 })
			kit.sparks(p, c, 16, size * 5)
			kit.light(kit.anchor(CFrame.new(p), 0.5), c, size * 2, 0.3)
			if p.Y - ground.Y < size then
				crack(ground, size * 1.1, c, c, true)
				kit.groundRing(ground, c, size, 0.4, 0.6)
				ImpactoSolo.play({ Position = ground, Radius = size * 0.5, Intensity = 0.8, Duration = 1.6, Glow = c })
			end
		end,
		path = function(ground, dir, size, k, c, _hot)
			kit.cutLine(ground + V(0, 0.2, 0), dir, size * 0.9 * k, 0.5, Color3.fromRGB(24, 8, 24), 0.7)
			kit.cutLine(ground + V(0, 0.25, 0), dir, size * 0.8 * k, 0.16, c, 0.55)
			if math.random() < 0.5 then
				kit.energy(ground + V(0, 1, 0), c, 3, 6, 0.8, 6)
			end
		end,
	},
	-- VENTO: cortes finos, espirais e folhas de ar; quase sem clarão
	Vento = {
		trail = function(host, size, c, hot)
			local a = kit.at(host)
			return {
				kit.emitter(a, TEX.glow, hot, { Rate = 60, Lifetime = NumberRange.new(0.15, 0.35), Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.22, 1, 0),
					Squash = kit.seq(0, 3, 1, 3), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = kit.seq(0, 0.1, 1, 1), LightEmission = 0.8 }),
				kit.emitter(a, TEX.smoke, c:Lerp(WHITE, 0.6), { Rate = 18, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(1, 3), Size = kit.seq(0, size * 0.4, 1, size * 1.4), Transparency = kit.seq(0, 0.65, 1, 1) }),
			}
		end,
		charge = function(p, size, time, c, hot)
			for i = 0, 2 do
				Formas.swirl(CFrame.new(p + V(0, i * size * 0.25 - size * 0.2, 0)), size * (0.9 - i * 0.16), 5, 0.14, if i == 1 then hot else c, time + 0.1)
			end
		end,
		impact = function(p, ground, size, c, hot)
			for i = 1, 3 do -- cortes cruzados
				task.delay((i - 1) * 0.04, function()
					kit.slash(CFrame.new(p) * CFrame.Angles(rand(-0.6, 0.6), rand(0, TAU), rand(-1.3, 1.3)), if i == 2 then hot else c, size * rand(0.7, 0.95), size * 0.09, 0.3)
				end)
			end
			if not blast("Giro", p, size, c, hot) then
				Formas.starburst(p, size * 0.3, hot, 0.12)
			end
			kit.pack("Tornado", if p.Y - ground.Y < size then ground + V(0, 0.3, 0) else p, { Scale = math.min(size, 34) / 9, Color = c, Hot = hot, Life = math.clamp(size * 0.07, 0.5, 1.2) })
			kit.sparks(p, hot, 14, size * 5)
			if p.Y - ground.Y < size then
				kit.dust(ground, size * 0.7, kit.soil(ground).color)
				kit.groundRing(ground, hot, size, 0.32, 0.4)
			end
		end,
		path = function(ground, dir, size, k, c, hot)
			local lean = side(dir) * rand(-0.3, 0.3)
			kit.cutLine(ground + V(0, 0.15, 0), (dir + lean).Unit, size * k, 0.22, c, 0.6)
			Formas.thrust(ground + V(0, rand(0.6, 2.4), 0) + side(dir) * rand(-1, 1) * size * 0.35, dir, size, 0.25, hot, 0.2)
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
			if not blast(if size >= 14 then "Supremo" else "Energia", p, size, c, hot) then
				kit.flash(p, c, size * 0.3)
				Formas.starburst(p, size * 0.45, hot, 0.16)
			end
			Formas.windDome(p, size * 0.8, 5, 0.6, c, 0.4)
			kit.sparks(p, c, 20, size * 5)
			kit.energy(p, c, 10, size * 2, size * 0.3, 4)
			if p.Y - ground.Y < size then
				kit.groundRing(ground, c, size, 0.4, 0.6)
				crack(ground, size * 1.1, c, hot, true)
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

-- explosão grande não some de uma vez: um resto dela fica no ar e evapora (quanto maior, mais tempo)
local LINGER: { [string]: string } = { Fogo = "Fogo", Gelo = "Bruma", Raio = "Rede", Sombra = "Sombra", Vento = "Espiral", Energia = "Coroa" }
for name, el in pairs(ELEMENT) do
	local burst = el.impact
	el.impact = function(p, ground, size, c, hot)
		burst(p, ground, size, c, hot)
		local a = math.random() * TAU
		VfxVaria.impact(name, p, ground, polar(a, 1), size, size >= 14, c, hot) -- a forma do acerto, uma diferente a cada golpe
		if size >= 9 then
			VfxResto.play({ Position = p, Ground = ground, Radius = math.min(size, 40) * 0.62, Color = c, Hot = hot, Time = math.clamp(size * 0.4, 4, 10), Form = LINGER[name] })
		end
	end
end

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
			local sculpted: { { shape: VfxMalha.Shape, size: Vector3 } } = {}
			local function shape(name: string, size: Vector3, color: Color3, matte: boolean?)
				local made = VfxMalha.new(name, host.CFrame, size, { Color = color, Life = time + 0.1, Matte = matte })
				if made then
					table.insert(sculpted, { shape = made, size = size })
				end
			end
			if s.element == "Gelo" and VfxMalha.icy() then
				shape("Lanca", V(8, 8, 8), s.hot:Lerp(s.c, 0.35), true)
			elseif s.element ~= "Gelo" and VfxMalha.ready() then -- miolo fervendo dentro de uma casca que se rasga para trás
				shape("Nucleo", V(1, 1, 1) * width * 0.72, s.c:Lerp(s.hot, 0.25))
				shape("Cauda", V(width, width, width * 3), s.c)
			elseif s.element == "Gelo" then -- lança de gelo: duas cunhas compridas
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
				for k, m in ipairs(sculpted) do
					m.shape.move(cf * CFrame.new(0, 0, if k == 2 then -width * 0.9 else 0) * CFrame.Angles(0, 0, t * time * (if k == 2 then 9 else -6)), m.size)
				end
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
	local host = kit.anchor(CFrame.lookAt(s.pos, s.pos + s.dir), time + 1)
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

-- QUEBRA-GUARDA: escudo partido em vermelho em cima de quem vai usar, para quem está bloqueando saber que não adianta
function VfxElementos.warn(model: Model?, time: number)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not kit.visible(root.Position) then
		return
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "QuebraGuarda"
	sign.Size, sign.StudsOffsetWorldSpace = UDim2.fromScale(2.2, 2.2), V(0, 5.2, 0)
	sign.AlwaysOnTop, sign.MaxDistance = true, 160
	sign.Adornee = root
	for _, half in ipairs({ -1, 1 }) do
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5 + half * 0.17, 0.5), UDim2.fromScale(0.28, 0.72)
		f.Rotation = half * 12
		f.BackgroundColor3, f.BorderSizePixel = Color3.fromRGB(255, 66, 54), 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.35, 0)
		corner.Parent = f
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness = Color3.fromRGB(40, 6, 8), 2
		line.Parent = f
		f.Parent = sign
	end
	sign.Parent = workspace:FindFirstChild("LocalFx") or workspace
	task.delay(math.max(time, 0.35) + 0.15, sign.Destroy, sign)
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
	kit.pillar(ground, s.c, s.c:Lerp(s.hot, 0.5), radius * (if VfxMalha.ready() then 0.16 else 0.42), 48)
	kit.pack("Tornado", ground + V(0, 0.3, 0), { Scale = radius / 6, Color = s.c, Hot = s.hot, Life = time }) -- o pilar é um tornado de fogo
	kit.pack("Explosao", ground + V(0, radius * 0.35, 0), { Scale = radius / 13, Color = s.c, Hot = s.hot })
	crack(ground, radius * 1.1, s.c, s.hot)
	kit.fireRing(ground, radius * 0.9, 14, 12, s.c, s.hot, 1.1)
	kit.cracks(ground, radius, s.c, 9, time + 1)
	kit.scorch(ground, radius, 5)
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.72, Intensity = 0.8, Duration = time + 0.6, Glow = s.c })
	local sculpted = VfxMalha.ready()
	for k = 0, if sculpted then -1 else 2 do -- sem a malha: três serpentes de fogo
		local path = {}
		for i = 0, 12 do
			local q = k / 3 * TAU + i * 0.7
			path[i + 1] = ground + polar(q, radius * (0.55 - i * 0.015)) + V(0, i * 3.2, 0)
		end
		kit.serpent(path, 0.55, 1.8, 0.9, if k == 1 then s.hot else s.c, s.hot, time * 0.6)
	end
	for i = 0, a.Hits - 1 do
		task.delay(i * a.Interval, function()
			local wide = radius * (0.75 + 0.12 * (i % 3))
			kit.blaze(ground, wide * 0.55, 30 + 5 * (i % 3), s.c, s.hot, math.max(0.2, a.Interval)) -- a coluna de fogo
			VfxMalha.burst("Vortice", CFrame.new(ground + V(0, 1, 0)), { Color = s.c, Life = 0.9, From = V(radius * 1.1, 4, radius * 1.1), To = V(radius * 0.4, 60, radius * 0.4), Turn = -5, Hold = 0.3 })
			if not sculpted then
				kit.fireRing(ground, radius * (0.35 + 0.12 * (i % 5)), 9, 11 - i, s.c, s.hot, 0.6)
			end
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
	-- a bola de fogo: rolos de chama que enchem o raio, e o fogaréu que sobe do chão
	kit.puffs(p + V(0, radius * 0.2, 0), radius * 0.8, radius * 0.45, s.hot, s.c, 16, 1)
	kit.blaze(ground, radius * 0.7, radius * 0.8, s.c, s.hot, 0.7)
	if not VfxMalha.ready() then
		Formas.windDome(p, radius * 0.9, 9, 2, s.c, 0.7)
	end
	for i = 1, 3 do
		task.delay((i - 1) * 0.09, function()
			kit.fireRing(ground, radius * (0.25 + i * 0.22), 8 + i * 5, 17 - i * 3, s.c, s.hot, 1.1)
			kit.groundRing(ground, if i == 2 then s.hot else s.c, radius * (0.8 + i * 0.15), 0.6, 1.6)
		end)
	end
	kit.pack("Explosao", p + V(0, radius * 0.15, 0), { Scale = radius / 15, Color = s.c, Hot = s.hot })
	crack(ground, radius, s.c, s.hot)
	kit.puffs(ground + V(0, 4, 0), radius * 0.7, radius * 0.2, s.hot, s.c, 6, 1)
	Formas.meteors(p + V(0, 8, 0), s.c, 12, 90, 1.6, ground.Y)
	Formas.crater(ground, radius * 0.35, s.c, 5)
	kit.scorch(ground, radius * 0.8, 6)
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.5, Intensity = 1.5, Duration = 3, Glow = s.hot })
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
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.55, Intensity = 1.3, Duration = 2.6, Glow = s.c })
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
-- Punho Incandescente e Impacto Amaldiçoado: o golpe entra e o elemento sai pelas costas do alvo
function BURST.Punho(s, el, ground, radius)
	local a = s.ability
	local hand = s.pos - s.dir * (a.Range * 0.55)
	el.impact(s.pos, ground, radius * 0.85, s.c, s.hot)
	Formas.thrust(hand, s.dir, radius * 2.4, 2.2, s.c, 0.26)
	Formas.thrust(hand, s.dir, radius * 2, 0.8, s.hot, 0.2)
	for i = 1, 3 do -- anéis que o soco atravessa
		kit.ring(CFrame.lookAt(s.pos, s.pos + s.dir) * CFrame.new(0, 0, -i * radius * 0.3) * CFrame.Angles(math.rad(90), 0, 0), if i == 2 then s.hot else s.c, 0.6, radius * (0.75 - i * 0.14), 0.28 + i * 0.05, 0.35)
	end
	if s.element == "Fogo" then
		for i = -2, 2 do -- línguas de fogo em leque, para a frente
			local out = CFrame.Angles(0, i * 0.26, 0) * s.dir
			kit.tongue(floorOf(s.pos + out * radius * 0.4), radius * rand(0.6, 0.95), out * radius * 0.7, s.c, s.hot, radius * 0.24, rand(0.4, 0.6))
		end
		ImpactoSolo.play({ Position = ground, Radius = radius * 0.55, Intensity = 0.7, Duration = 1.4, Glow = s.c })
	end
end
-- Chute Explosivo: meia-lua de fogo no ar e a explosão que arranca o chão
function BURST.Chute(s, el, ground, radius)
	local a = s.ability
	local foot = s.pos - s.dir * (a.Range * 0.6)
	kit.slash(CFrame.lookAt(foot, foot + s.dir) * CFrame.Angles(0, math.rad(90), math.rad(24)), s.c, radius * 0.8, 1.6, 0.32)
	kit.slash(CFrame.lookAt(foot, foot + s.dir) * CFrame.Angles(0, math.rad(90), math.rad(24)), s.hot, radius * 0.7, 0.7, 0.26)
	el.impact(s.pos, ground, radius, s.c, s.hot)
	kit.groundRing(ground, s.hot, radius * 1.4, 0.4, 1)
	kit.embers(s.pos, s.hot, 40, 46, 6)
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.7, Intensity = 1.1, Duration = 2, Glow = s.c })
end
-- lâminas: um corte por acerto, cada um num ângulo, e o último abre tudo de lado a lado
function BURST.Laminas(s, el, ground, radius)
	local a = s.ability
	local wide = a.Range == 0 -- em volta de quem usa
	if s.element == "Vento" then -- os cortes giram dentro de um tornado
		kit.pack("Tornado", ground + V(0, 0.3, 0), { Scale = radius / 12, Color = s.c, Hot = s.hot, Life = a.Hits * a.Interval })
	end
	for i = 1, a.Hits do
		task.delay((i - 1) * a.Interval, function()
			local center = if wide then s.pos + polar(i * 2.4, radius * rand(0.25, 0.7)) + V(0, rand(-0.5, 2), 0) else s.pos + V(0, rand(-0.5, 1.2), 0)
			local face = CFrame.lookAt(center, center + s.dir) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad((i * 67) % 180 - 90), 0, 0)
			local r = if wide then radius * 0.42 else radius * rand(0.62, 0.8)
			kit.slash(face, if i % 3 == 0 then s.hot else s.c, r, 0.9, 0.24)
			if i % 2 == 0 then
				kit.sparks(center, s.hot, 5, 26)
			end
			if s.mine and i % 3 == 0 then
				s.mine.shake(0.35, 0.1)
			end
		end)
	end
	task.delay(a.Hits * a.Interval, function()
		kit.slash(CFrame.lookAt(s.pos, s.pos + s.dir) * CFrame.Angles(0, math.rad(90), 0), s.hot, radius * 0.95, 1.8, 0.36)
		el.impact(s.pos, ground, radius * 0.6, s.c, s.hot)
	end)
end
-- Ruptura: tudo é puxado para dentro, um instante de silêncio, e abre em raios pretos e vermelhos
function BURST.Ruptura(s, el, ground, radius)
	el.impact(s.pos, ground, radius * 0.8, s.c, s.hot)
	kit.dome(s.pos, s.c, radius, 0.55)
	Formas.windDome(s.pos, radius * 0.95, 9, 1.4, s.c, 0.6)
	for i = 1, 8 do
		local q = i / 8 * TAU + rand(-0.2, 0.2)
		local goal = ground + polar(q, radius * rand(0.8, 1.05))
		kit.bolt(s.pos, goal + V(0, 0.5, 0), if i % 2 == 0 then s.c else Color3.fromRGB(40, 12, 34), 1, 0.45, 2)
	end
	kit.groundRing(ground, s.c, radius * 1.2, 0.55, 1.6)
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.6, Intensity = 1.6, Duration = 3, Glow = s.c })
end
local BURST_OF: { [string]: string } = { PunhoIncandescente = "Punho", ImpactoAmaldicoado = "Punho", ChuteExplosivo = "Chute", MarteloTrovao = "Julgamento", CeuRachado = "Julgamento",
	SequenciaDestrutiva = "Golpes", FomeSombria = "Golpes", MilGolpes = "Golpes", DancaLaminas = "Laminas", JardimLaminas = "Laminas", GarrasLoucas = "Laminas", Ruptura = "Ruptura",
	SolAzul = "Supernova", InvernoEterno = "Campo", ColunaKi = "Pilar",  PilarFogo = "Pilar", PilarAzul = "Pilar", Supernova = "Supernova", CampoCongelante = "Campo", JulgamentoCeu = "Julgamento", CemGolpes = "Golpes" }

function FORM.Burst(s, el)
	local a = s.ability
	local radius = if type(s.more) == "number" then s.more else a.Size
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local ground = floorOf(s.pos)
	if a.Range == 0 or a.Range > 10 then -- golpe colado no corpo não precisa de aviso no chão
		mark(ground, radius, cast, s.c, s.hot)
	end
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
		s.mine.impact(if big then 1 else 0.45, s.pos, s.c)
		if big then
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
		s.mine.impact(if big then 1 else 0.45, s.pos + s.dir * 8, s.c)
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
	if s.element == "Sombra" or s.element == "Vento" then -- o arco sai da mão ou da espada, sem clarão em cima do corpo
		local face = CFrame.lookAt(s.pos, s.pos + s.dir) * CFrame.new(0, 0.6, -2.5) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(if big then 86 else 34), 0, 0)
		kit.slash(face, s.c, width * 0.75, if big then 2.2 else 1.3, 0.38)
		kit.slash(face, if s.element == "Sombra" then Color3.fromRGB(24, 8, 24) else s.hot, width * 0.66, 0.8, 0.32)
	else
		Formas.starburst(s.pos + s.dir * 3, 2.6, s.hot, 0.14)
	end
	for i = -1, 1 do
		kit.blade(s.pos + side(s.dir) * i * width * 0.4 + V(0, 0.5, 0), s.dir, a.Range, width * 0.62, 1.5, if i == 0 then s.hot else s.c, time + 0.12, math.rad(72 + i * 8))
	end
	local steps = math.ceil(a.Range / 8)
	for i = 1, steps do
		local spot = floorOf(s.pos + s.dir * (i / steps * a.Range))
		el.path(spot, s.dir, width, 1, s.c, s.hot)
		if big and s.element == "Vento" and i % 4 == 0 then -- a onda deixa redemoinhos no caminho
			kit.pack("Tornado", spot + V(0, 0.3, 0), { Scale = width / 14, Color = s.c, Hot = s.hot, Life = 0.7 })
		end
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
		s.mine.impact(0.7, mouth.Position + s.dir * 6, s.c)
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
		local orb = if a.Name:find("Arrow") then nil else make(CFrame.new(from), time + 0.05)
		if orb then orb.move(CFrame.new(from), 1) end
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
			if orb then orb.move(CFrame.new(p), 1) end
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
		ImpactoSolo.play({ Position = ground, Radius = radius * 0.55, Intensity = if dark then 1.5 else 1, Duration = if dark then 3 else 2, Glow = s.c })
		if s.mine then
			s.mine.shake(if dark then 2.8 else 1.2, if dark then 1 else 0.4)
			s.mine.impact(if dark then 1 else 0.6, goal, s.c)
			if dark then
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
		Formas.windDome(s.pos, radius * 0.9, 7, 1.2, s.hot, 0.5)
		if VfxGolpes.clean(s.ability) then -- a bolha que se abre é o efeito do pacote; sem as nuvens do elemento
			kit.groundRing(ground, s.c, radius * 1.2, 0.5, 1)
			kit.cracks(ground, radius * 0.6, s.hot, 8, 1.2)
			kit.streaks(s.pos, s.hot, 26, radius * 5, 0.7)
		else
			kit.dome(s.pos, s.c, radius, 0.5)
			el.impact(s.pos, ground, radius * 0.8, s.c, s.hot)
		end
		if s.mine then
			s.mine.shake(1.6, 0.4)
			s.mine.punch(10, 0.5)
			s.mine.impact(0.6, s.pos, s.c)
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
	-- fitas de energia soltas em volta do corpo; os aros são só para quando a malha não vem
	local shell: { { shape: VfxMalha.Shape, r: number, turn: number, alpha: number } } = {}
	for i, layer in ipairs({ { if beast then "Redemoinho" else "Rede", 5, 1.1, s.c, 0.15 }, { "Rede", 4.5, -1.6, s.hot, 0.35 } } :: { { any } }) do
		local made = VfxMalha.new(layer[1], CFrame.new(s.pos) * CFrame.Angles(i, 0, i), V(1, 1, 1) * layer[2], { Color = layer[4], Life = time + 0.5, Alpha = layer[5] })
		if made then
			table.insert(shell, { shape = made, r = layer[2], turn = layer[3], alpha = layer[5] })
		end
	end
	local hoops = {}
	for i = 1, if #shell == 0 then 2 else 0 do
		hoops[i] = Formas.hoop(host, CFrame.Angles(math.rad(35 * (if i == 1 then 1 else -1)), 0, 0), 5.2, 0.16, s.hot, 0.4)
	end
	local shards: { BasePart } = {}
	if not beast then -- placas do elemento em órbita: gelo de verdade, ou lâminas acesas
		for i = 1, 6 do
			local ice = if s.element == "Gelo" then VfxMalha.new("Lanca", host.CFrame, V(1, 1, 1) * 4.4, { Color = s.c:Lerp(s.hot, i / 9), Life = time + 0.2, Matte = true }) else nil
			if ice then
				shards[i] = ice.part
				continue
			end
			shards[i] = kit.solid(Enum.PartType.Wedge, if s.element == "Gelo" then Enum.Material.Ice else Enum.Material.Neon, s.c:Lerp(s.hot, i / 9), V(if s.element == "Gelo" then 0.5 else 0.22, 3.4, 1.4), host.CFrame, time)
		end
	end
	local nextTail = 0
	follow(s, time, function(root, t)
		host.CFrame = CFrame.new(root.Position)
		for i, w in ipairs(shards) do
			local q = i / #shards * TAU + os.clock() * 2.4
			w.CFrame = CFrame.new(root.Position + polar(q, 4.4) + V(0, math.sin(os.clock() * 3 + i) * 0.6, 0)) * CFrame.Angles(0, -q, math.rad(12))
			if w.Name == "GlaciarLanca" then -- a lança é deitada: fica em pé, com a ponta para cima
				w.CFrame *= CFrame.Angles(math.rad(90), 0, 0)
			end
		end
		local shown = if t > 0.85 then (1 - t) / 0.15 else math.min(1, t * time / 0.25)
		for i, l in ipairs(shell) do
			local clock = os.clock() * l.turn
			l.shape.move(CFrame.new(root.Position) * CFrame.Angles(i + clock * 0.4, clock, i), V(1, 1, 1) * l.r * (0.7 + 0.3 * shown) * (1 + 0.03 * math.sin(os.clock() * 5 + i)))
			l.shape.part.Transparency = 1 - (1 - l.alpha) * shown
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
	host:Destroy()
	for _, w in ipairs(shards) do
		w:Destroy()
	end
	for _, l in ipairs(shell) do
		l.shape.part:Destroy()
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
	-- postura de espera: espiral no chão e fitas que se fecham em volta do corpo
	local floor = VfxMalha.new("Vortice", CFrame.new(s.pos), V(1, 1, 1), { Color = s.c, Life = time + 0.3 })
	local cage = VfxMalha.new("Redemoinho", CFrame.new(s.pos), V(1, 1, 1), { Color = s.hot, Life = time + 0.3, Alpha = 0.1 })
	local hoop = if floor then nil else Formas.hoop(host, CFrame.new(), 4.6, 0.22, s.c, 0.3)
	local inner = if floor then nil else Formas.hoop(host, CFrame.Angles(math.rad(90), 0, 0), 3.8, 0.12, s.hot, 0.4)
	local nextBolt = 0
	follow(s, time, function(root, t)
		host.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, os.clock() * 5, 0)
		if hoop and inner then
			hoop.size(1 - 0.25 * t)
			inner.size(1 - 0.25 * t)
		end
		if floor and cage then
			local r = 5.4 - 1.6 * t
			floor.move(CFrame.new(root.Position - V(0, 2.4, 0)) * CFrame.Angles(0, os.clock() * -6, 0), V(r, 3, r))
			cage.move(CFrame.new(root.Position) * CFrame.Angles(0.3, os.clock() * 4, 0.2), V(1, 1, 1) * (4.4 - 1.1 * t))
		end
		if s.element == "Raio" and os.clock() > nextBolt then
			nextBolt = os.clock() + 0.09
			local p = root.Position + kit.randomDir() * 4
			kit.bolt(p, root.Position + kit.randomDir() * 3, s.c, 0.25, 0.14, 0)
		end
	end)
	host:Destroy()
	for _, shape in ipairs({ floor :: any, cage :: any }) do
		shape.part:Destroy()
	end
end

--------------------------------------------------------------------------------
-- ENTRADA
--------------------------------------------------------------------------------
-- desenho próprio de cada golpe dos lutadores, por Id da habilidade (registrado pelo módulo Lutas)
VfxElementos.Arts = {} :: { [string]: { draw: ((s: any, el: any) -> ())?, element: any, extra: ((s: any) -> ())? } }
local function onda(s: Scene,cf: CFrame,r: number,tilt: number,life: number,dist: number)
	local host=kit.anchor(cf,life+.1)
	local turn=CFrame.Angles(0,0,tilt)
	if (s.ability :: any).Marca==3 then
		Formas.arc(host,turn,r*.97,-2.82,2.5,r*.51,Color3.fromRGB(26,1,4),.04,life)
		Formas.arc(host,turn,r*1.07,-2.82,2.5,r*.045,Color3.fromRGB(255,30,12),.02,life)
	end
	Formas.arc(host,turn,r,-2.82,2.5,r*.36,s.c,.13,life)
	Formas.arc(host,turn,r*1.04,-2.82,2.5,r*.09,s.hot,.02,life)
	if dist>0 then kit.tween(host,life,{CFrame=cf*CFrame.new(0,0,-dist)},Enum.EasingStyle.Linear) end
end
local function sombra(s: Scene,cf: CFrame,scale: number)
	local m=s.model
	if not m then return end
	local base=m:GetPivot()
	for _,part in ipairs(m:GetChildren()) do
		if part:IsA("BasePart") and part.Name~="HumanoidRootPart" and part.Transparency<1 then
			local rel=base:ToObjectSpace(part.CFrame)
			local at=cf*CFrame.new(rel.Position*scale)*rel.Rotation
			local echo=kit.solid(Enum.PartType.Block,Enum.Material.Neon,s.c,part.Size*scale,at,.52)
			echo.Transparency=.46
			kit.tween(echo,.42,{Transparency=1,CFrame=at+s.dir*3})
		end
	end
end
local function assinatura(s: Scene,n: number)
	local a=s.ability
	local id=a.Name
	local p=s.pos
	local dir=if s.dir.Magnitude>.001 then s.dir.Unit else Vector3.new(0,0,-1)
	local cf=CFrame.lookAt(p,p+dir)
	local sword=n==3 or n==4 or n==9 or n==11 or n==12
	if a.Shape=="Lane" and sword then
		task.wait(a.CastTime)
		local r=math.min(14,a.Size*.72)
		onda(s,cf*CFrame.new(0,0,r-2),r,if a.Awake then 1.14 else -.56,a.Range/a.Speed,a.Range)
		if a.Awake then onda(s,cf,r*.75,-.78,a.Range/a.Speed,a.Range) end
	elseif id:find("Rasengan") or id=="Chidori" then
		local arm=s.model and (s.model:FindFirstChild("RightHand") or s.model:FindFirstChild("Right Arm"))
		if arm and arm:IsA("BasePart") then
			local t=if a.Shape=="Dash" then .38 else a.CastTime+.15
			local host=kit.anchor(arm.CFrame,t+.2)
			local c=Color3.fromRGB(55,183,255)
			kit.light(host,c,12,t,true)
			for k=1,4 do Formas.arc(host,CFrame.Angles(k*1.3,0,k*.7),if a.Awake then 2 else .95,0,5.6,.38,c,.05,t) end
			animate(t,function(u) host.CFrame=arm.CFrame*CFrame.new(0,-.88,-.6)*CFrame.Angles(0,u*18,u*8) end)
		end
	elseif id:find("Arrow") and s.more=="tiro" then
		local length=if type(s.time)=="number" then s.time else a.Range
		local life=math.max(.05,length/a.Speed)
		for k=-1,1 do
			local at=cf*CFrame.new(k*.55,1,0)*CFrame.Angles(0,k*.48,0)
			local shaft=kit.solid(Enum.PartType.Block,Enum.Material.Neon,if k==0 then s.hot else s.c,V(.22,.22,if k==0 then 8 else 2.6),at,life+.05)
			kit.tween(shaft,life,{CFrame=at+dir*length},Enum.EasingStyle.Linear)
		end
	elseif id=="Spectral Warrior" then sombra(s,cf*CFrame.new(0,3,4),2.9)
	elseif a.Shape=="Blink" or a.Shape=="Dash" then
		local length=if type(s.more)=="number" then s.more else a.Range
		for i=1,3 do
			local x=cf*CFrame.new(0,0,-length*i/4)
			if sword then onda(s,x,5,i*1.4,.34,2) end
			if n==6 then Formas.swirl(x*CFrame.new(0,-2,0),2,5,.25,s.hot,.29)
			else sombra(s,x,1) end
			task.wait(.046)
		end
	elseif a.Shape=="Burst" then
		task.wait(a.CastTime)
		if id:find("Domain") then
			kit.sigil(floorOf(p),s.c,s.hot,36,4.8)
			kit.dome(p,s.c,36,.62)
		end
		if id:find("Wheel") or id:find("Cyclone") or id:find("Tornado") then
			for i=1,4 do Formas.swirl(cf*CFrame.new(0,i*1.8,0),3+i*1.6,5,.48,s.c,.54+i*.09) end
		end
		for i=1,a.Hits do
			local side=if i%2==0 then 1 else -1
			if id:find("Clone") or id=="Shadow Army" then sombra(s,cf*CFrame.new(3*side,0,4-i),1) end
			if id:find("Domain") then
				onda(s,cf,27,i*.73,.56,0)
				kit.groundRing(floorOf(p),s.hot,32,.56,.6)
			elseif sword or a.Hits>1 then
				onda(s,cf*CFrame.new(0,0,4),if a.Slot=="V" then 12 else 5,i*1.91,.26,3)
			end
			if i<a.Hits then task.wait(a.Interval) end
		end
	end
end

local function marca(s: Scene,n: number)
	local a=s.ability
	local big=a.Slot=="V"
	local p=s.pos
	local d=if s.dir.Magnitude>.01 then s.dir.Unit else V(0,0,-1)
	local cf=CFrame.lookAt(p,p+d)
	local cast=math.max(.12,a.CastTime)
	local count=if big then 10 elseif s.mine then 5 else 3
	if n==2 then
		for i=-1,1,2 do kit.bolt(p+cf.RightVector*5*i+V(0,4,0),p+d*3,s.hot,.21,cast,1) end
	end
	for i=1,count do
		local theta=math.pi*2*i/count+n*.6
		local pivot=cf*CFrame.Angles(0,0,theta)
		local r=if big then 8 else 3.4
		local start=pivot*CFrame.new(r,0,0)
		local goal=pivot*CFrame.Angles(0,0,if n==1 or n==4 or n==9 then 1.45 else .41)*CFrame.new(.7,0,-3)
		if n==6 then start=cf*CFrame.new((i%2-.5)*1.6,-2,i*.43) end
		local blade=kit.solid(Enum.PartType.Wedge,Enum.Material.Neon,if i%2==1 then s.hot else s.c,V(.09,if big then .56 else .24,if n==3 or n==4 then 4 else 2),start,cast+.42)
		kit.tween(blade,cast,{CFrame=goal,Transparency=.45})
		task.delay(cast,function()
			if blade.Parent then
				local length=if n==5 and a.Shape=="Lane" then a.Range else if big then 14 else 6
				kit.tween(blade,.23,{CFrame=pivot*CFrame.new(if n==5 then .5 else r,0,-length*.5),Size=V(.06,.14,length),Transparency=1})
			end
		end)
	end
	if big then
		task.wait(cast)
		local ground=floorOf(p+d*3)
		kit.cracks(ground,14,s.c,7,1.8)
		kit.debris(ground,7,5,24,.8)
	end
end

function VfxElementos.play(s: Scene)
	local n=(s.ability :: any).Marca
	local title=s.ability.Name
	if n==1 and not s.ability.Awake then
		s.c=Color3.fromRGB(20,155,255) s.hot=Color3.fromRGB(181,251,255)
	elseif n==2 and not s.ability.Awake then
		s.c=Color3.fromRGB(57,139,255) s.hot=Color3.fromRGB(190,255,255)
	elseif n==3 then
		s.element="Vento"
		s.c=if s.ability.Awake then Color3.fromRGB(178,0,13) else Color3.fromRGB(30,118,255) -- sem a Bankai a energia é azul
		s.hot=if s.ability.Awake then Color3.fromRGB(255,42,31) else Color3.fromRGB(206,242,255)
	elseif n==4 and s.ability.Awake then
		s.c=Color3.fromRGB(36,155,64) s.hot=Color3.fromRGB(161,255,81)
	elseif n==5 and s.ability.Awake then
		s.c=Color3.fromRGB(230,243,255) s.hot=Color3.fromRGB(255,255,255)
	elseif n==6 and string.find(s.ability.Id,"Bansho") then -- Shinra Banshoman: dourado
		s.c=Color3.fromRGB(255,206,84) s.hot=Color3.fromRGB(255,250,224)
	elseif n==6 and s.ability.Awake then -- Shinra, chamas azuis
		s.c=Color3.fromRGB(26,128,255) s.hot=Color3.fromRGB(176,244,255)
	elseif n==16 then
		s.c=Color3.fromRGB(112,170,84); s.hot=Color3.fromRGB(226,240,190)
	elseif n==18 then
		s.c=Color3.fromRGB(206,14,22); s.hot=Color3.fromRGB(255,96,72)
	elseif n==9 then s.element="Vento"
	elseif n==10 then
		s.c=if title:find("Blue") then Color3.fromRGB(25,107,255) elseif title:find("Red") then Color3.fromRGB(255,28,53) elseif title:find("Hollow") or title:find("Domain") then Color3.fromRGB(146,61,255) else Color3.fromRGB(45,130,255) -- o roxo é só do Vazio e do domínio
		if not title:find("Red") and not title:find("Hollow") then s.hot=Color3.fromRGB(200,240,255) end
	elseif n==11 then
		s.c=Color3.fromRGB(178,9,18) s.hot=Color3.fromRGB(255,210,190)
	end
	if (n==9 and s.ability.Awake) or title:find("Arrow") or (n==2 and (title=="Fireball" or title=="Infernal Flames")) then s.element="Fogo" s.c=Color3.fromRGB(255,83,22) s.hot=Color3.fromRGB(255,238,121) end
	local form, el = FORM[s.ability.Shape], ELEMENT[s.element] or ELEMENT.Energia
	local art = VfxElementos.Arts[s.ability.Id]
	if art then
		form, el = art.draw or form, art.element or el
		if art.hold and type(s.more)~="string" then form = art.hold end
	end
	if form and (s.mine or kit.visible(s.pos)) then
		if art and (art.draw or (art.hold and type(s.more)~="string")) then -- o personagem já tem desenho próprio (LutasMarcas)
		elseif n and type(s.more)~="string" and (s.mine or (workspace.CurrentCamera and (workspace.CurrentCamera.CFrame.Position-s.pos).Magnitude<95)) then
			task.spawn(assinatura,s,n)
			if n~=3 and n~=4 and n~=9 and n~=11 and n~=12 then task.spawn(marca,s,n) end
		elseif n and s.more=="tiro" then task.spawn(assinatura,s,n) end
		if art and art.extra then
			task.spawn(art.extra, s) -- soma ao desenho de sempre (ex.: a mão cheia de raios)
		end
		task.spawn(form, s, el)
		task.spawn(VfxGolpes.play, s) -- os efeitos do pacote do dono do jogo, nos lutadores de anime
	end
end

return VfxElementos
