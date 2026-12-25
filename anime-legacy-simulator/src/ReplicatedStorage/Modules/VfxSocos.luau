--!strict
-- VfxSocos (ModuleScript) — ReplicatedStorage > Modules > VfxSocos
-- Efeitos do combate corpo a corpo: estocadas de luz, redemoinhos de vento, estrelas de impacto e a explosão final.
-- Só desenho, no CLIENTE. Os tempos vêm de GameConfig.Chain, os mesmos que o servidor usa para dar o dano.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand

local VfxSocos = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local AIR = Color3.fromRGB(214, 236, 255)
local DUST = Color3.fromRGB(168, 142, 116)
local VOLT = Color3.fromRGB(130, 150, 255)

local function facing(pos: Vector3, dir: Vector3): CFrame -- eixo Y apontado para a frente: o vento gira em volta do soco
	return CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- acompanha quem está batendo: os efeitos saem de onde a pessoa está agora
type Where = () -> Vector3?

local function flurry(where: Where, dir: Vector3, move: GameConfig.Blow, color: Color3) -- muitos socos seguidos
	task.spawn(function()
		for n = 1, move.Hits do
			local at = where()
			if not at then
				return
			end
			if kit.visible(at) then
				local side = V(-dir.Z, 0, dir.X) * rand(-1.3, 1.3)
				local fist = at + dir * 1.8 + side + V(0, rand(-0.4, 1.3), 0)
				Formas.thrust(fist, dir, rand(8, 12), rand(0.6, 1.2), AIR, 0.16)
				if n % 2 == 1 then
					Formas.swirl(facing(at + dir * 2.6 + V(0, 0.6, 0), dir), rand(2.4, 3.6), 4, 0.2, AIR, 0.3)
				end
				Formas.starburst(fist + dir * rand(3.5, 6), rand(1.1, 1.8), if n % 3 == 0 then color else AIR, 0.11)
			end
			task.wait(move.Interval)
		end
	end)
end

-- a explosão final: clarão, cúpula de vento, cacos pretos e nuvem de poeira com faíscas
function VfxSocos.explosion(center: Vector3, ground: Vector3, radius: number)
	Formas.starburst(center, radius * 0.42, VOLT, 0.3)
	Formas.windDome(ground + V(0, 1, 0), radius * 1.05, 22, 1.3, Color3.fromRGB(226, 242, 255), 1)
	task.delay(0.12, Formas.windDome, ground + V(0, 1, 0), radius * 1.35, 12, 0.8, Color3.fromRGB(190, 226, 255), 1.1)
	Formas.spikes(center, BLACK, 14, radius * 0.2, radius * 1.2, radius * 0.05, 0.4)
	if not kit.combat("Impacto", CFrame.new(ground + V(0, 0.4, 0)), { Size = radius * 2, Color = VOLT, Hot = WHITE, Soil = kit.soil(ground).color:Lerp(WHITE, 0.25) }) then
		kit.groundRing(ground, WHITE, radius * 1.4, 0.45, 0.6)
	end
	kit.groundRing(ground, VOLT, radius, 0.6, 0.9)
	ImpactoSolo.play({ Position = ground, Radius = radius * 0.72, Intensity = 1.25, Duration = 2.2, Glow = VOLT })
	for _ = 1, 26 do -- cacos pretos, como tinta, soltos no ar
		local s = rand(0.12, 0.5)
		local out = V(rand(-1, 1), rand(0.1, 1), rand(-1, 1))
		local from = center + out * radius * 0.25
		local chip = kit.solid(if math.random() < 0.5 then Enum.PartType.Ball else Enum.PartType.Block, Enum.Material.SmoothPlastic, BLACK, V(s, s, s), CFrame.new(from), 1.3)
		kit.tween(chip, rand(0.8, 1.2), { CFrame = CFrame.new(center + out * radius * rand(0.7, 1.15)) * CFrame.Angles(rand(-4, 4), rand(-4, 4), 0), Size = V(0.03, 0.03, 0.03) }, Enum.EasingStyle.Quart)
	end
	local a = kit.at(kit.anchor(CFrame.new(ground + V(0, 1.5, 0)), 4))
	kit.emitter(a, TEX.smoke, Color3.fromRGB(150, 116, 88), { Color = ColorSequence.new(Color3.fromRGB(168, 130, 98), Color3.fromRGB(84, 66, 54)), Lifetime = NumberRange.new(1.4, 2.8), Speed = NumberRange.new(4, 24), SpreadAngle = Vector2.new(75, 75),
		EmissionDirection = Enum.NormalId.Top, Drag = 3.5, Acceleration = V(0, 2.5, 0), Size = kit.seq(0, radius * 0.16, 0.3, radius * 0.42, 1, radius * 0.6), RotSpeed = NumberRange.new(-40, 40), Transparency = kit.seq(0, 0.25, 0.5, 0.45, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(30)
	kit.embers(ground + V(0, 1.5, 0), Color3.fromRGB(255, 226, 180), 60, 30, -14)
end


local function thunder(where: Where, dir: Vector3, move: GameConfig.Blow, onBoom: (center: Vector3) -> ()) -- salto e soco no chão
	local up = where()
	if up and kit.visible(up) then
		kit.dust(up + kit.GROUND, 5, DUST)
		Formas.swirl(CFrame.new(up + V(0, 1, 0)), 4, 8, 0.32, AIR, 0.45)
		for i = 1, 5 do -- faíscas no punho enquanto sobe
			task.delay(move.Delay * i / 6, function()
				local at = where()
				if at then
					local fist = at + V(0, 3 + i * 0.7, 0)
					kit.bolt(fist, fist + V(rand(-4, 4), rand(-3, 3), rand(-4, 4)), VOLT, 0.16, 0.2, 1)
				end
			end)
		end
	end
	task.delay(move.Delay, function()
		local at = where()
		if at then
			local ground = Formas.floor(at + dir * 5, at.Y + kit.GROUND.Y)
			onBoom(ground + V(0, 2, 0))
			if kit.visible(at) then
				Formas.thrust(ground + V(0, 9, 0), V(0, -1, 0), 10, 2.4, VOLT, 0.22)
				VfxSocos.explosion(ground + V(0, 2.5, 0), ground, move.Radius)
			end
		end
	end)
end

-- golpe `step` da sequência; `target` é onde bate e `landed` diz se acertou alguém
function VfxSocos.golpe(where: Where, target: Vector3, step: number, color: Color3, landed: boolean, onBoom: (center: Vector3) -> ())
	local from, move = where(), GameConfig.Chain[step]
	if not from or not move then
		return
	end
	local dir = (target - from) * V(1, 0.4, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
	if move.Radius > 0 then
		thunder(where, (dir * V(1, 0, 1)).Unit, move, onBoom)
		return
	elseif not kit.visible(target) then
		return
	elseif move.Hits > 1 then
		flurry(where, dir, move, color)
		return
	end
	local fist = from + dir * 1.8 + V(0, 0.7, 0)
	local rising = step == 5
	if step == 3 then -- gancho: o vento varre deitado
		Formas.swirl(CFrame.new(from + V(0, 0.8, 0)), 4.4, 6, 0.3, AIR, 0.36)
	elseif rising then
		Formas.swirl(CFrame.new(from + V(0, 0.5, 0)), 4.8, 8, 0.36, AIR, 0.46)
		Formas.thrust(fist - V(0, 2, 0), (dir * 0.5 + V(0, 1, 0)).Unit, 11, 1.5, color, 0.26)
	else
		Formas.thrust(fist, dir, 9 + step * 1.5, 1.1, color, 0.2)
		Formas.swirl(facing(fist + dir * 1.6, dir), 2.5, 5, 0.24, AIR, 0.34)
	end
	if landed or step >= 3 then -- o clarão do golpe vem do pacote; se a tela já está cheia, sai a estrela simples
		local at = target + V(rand(-0.5, 0.5), rand(0, 1), rand(-0.5, 0.5))
		if not kit.combat(if rising then "Forte" else "Golpe", CFrame.new(at), { Size = if rising then 7 elseif landed then 5 else 3.6, Color = color }) then
			Formas.starburst(at, if rising then 2.9 elseif landed then 1.7 else 1.2, color, if rising then 0.2 else 0.13)
		end
	end
	if rising then
		kit.dust(V(target.X, from.Y + kit.GROUND.Y, target.Z), 4, DUST)
	end
end

-- QUEDA: rastro que afina atrás de quem desce, cone de vento e o chão que afunda. `ground` = onde pousa; `time` = até lá
function VfxSocos.queda(where: Where, ground: Vector3, time: number, color: Color3, onLand: (center: Vector3) -> ())
	local from = where()
	if not from then
		return
	end
	local show = kit.visible(from) or kit.visible(ground)
	local path = ground + V(0, 3, 0) - from
	local dir = if path.Magnitude > 0.1 then path.Unit else V(0, -1, 0)
	if show then
		Formas.swirl(facing(from, dir), 3, 5, 0.26, AIR, 0.3)
		local host = kit.anchor(CFrame.new(from), time + 0.5)
		local tail, head = kit.at(host), kit.at(host)
		for order, layer in ipairs({ { 3.4, BLACK, 0.55 }, { 2.7, color, 0.25 }, { 0.9, WHITE, 0.05 } }) do -- borda escura, cor e miolo
			local b = kit.beam(host, tail, head, ColorSequence.new(layer[2] :: Color3), 0, layer[1] :: number, NumberSequence.new(1, layer[3] :: number))
			b.Segments, b.ZOffset = 1, order * 0.1
			task.delay(time, kit.tween, b, 0.22, { Width1 = 0 })
		end
		kit.tween(head, time, { Position = path }, Enum.EasingStyle.Linear) -- junto com o corpo
		task.delay(time * 0.5, kit.tween, tail, time * 0.5 + 0.2, { Position = path * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(time, function()
		onLand(ground + V(0, 2, 0))
		if not show then
			return
		end
		local radius = GameConfig.Aerial.Radius
		local deep = color:Lerp(BLACK, 0.3) -- luz mais funda: o corpo continua aparecendo no meio
		if not kit.combat("Vento", CFrame.new(ground + V(0, 0.4, 0)), { Size = radius * 1.8, Color = AIR, Hot = WHITE, Soil = kit.soil(ground).color:Lerp(WHITE, 0.25) }) then
			Formas.starburst(ground + dir * V(3, 0, 3) + V(0, 0.8, 0), 1, deep, 0.12)
		end
		Formas.windDome(ground + V(0, 0.6, 0), radius * 0.9, 12, 0.9, AIR, 0.6)
		kit.groundRing(ground, deep, radius, 0.4, 0.5)
		ImpactoSolo.play({ Position = ground, Radius = radius * 0.7, Intensity = 0.9, Duration = 1.6, Glow = deep })
	end)
end

-- FINALIZAÇÃO: o ar é puxado para a mão, um instante de silêncio, e o golpe atravessa o alvo num leque comprido
function VfxSocos.finalizar(where: Where, target: Vector3, color: Color3, onHit: (center: Vector3) -> ())
	local from, delay = where(), GameConfig.Finisher.Delay
	if not from then
		return
	end
	local flat = (target - from) * V(1, 0, 1)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else V(0, 0, -1)
	local show = kit.visible(target)
	if show then -- riscos correndo para o punho
		local palm = from + dir * -0.6 + V(-dir.Z, 0.4, dir.X)
		for _ = 1, 10 do
			local out = kit.randomDir() * rand(3, 6.5)
			local line = kit.solid(Enum.PartType.Block, Enum.Material.Neon, color, V(0.12, 0.12, 1.4), CFrame.lookAt(palm + out, palm), delay)
			kit.tween(line, delay * rand(0.6, 0.85), { CFrame = CFrame.lookAt(palm + out * 0.04, palm), Size = V(0.03, 0.03, 0.2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
	task.delay(delay, function()
		onHit(target)
		if not show then
			return
		end
		Formas.spikes(target, BLACK, 12, 1, 11, 0.6, 0.4)
		local deep = color:Lerp(BLACK, 0.3)
		if not kit.combat("Critico", CFrame.new(target), { Size = 9, Color = color }) then
			Formas.starburst(target, 1.3, deep, 0.12)
		end
		for i = -2, 2 do -- o leque: cinco lanças de vento de tamanhos diferentes saindo das costas do alvo
			local ray = (CFrame.lookAt(target, target + dir) * CFrame.Angles(rand(-0.06, 0.14), i * 0.2, 0)).LookVector
			task.delay(math.abs(i) * 0.025, Formas.thrust, target + ray, ray, 20 - math.abs(i) * 4 + rand(0, 3), if i == 0 then 2.2 else 1, if i % 2 == 0 then deep else AIR, 0.34)
		end
		Formas.swirl(facing(target + dir * 2, dir), 4.6, 7, 0.34, AIR, 0.45)
		local floor = Formas.floor(target, target.Y + kit.GROUND.Y)
		kit.dust(floor + dir * 6, 7, kit.soil(floor).color)
		kit.debris(floor + dir * 3, 2.5, 12, 30, 0.8)
	end)
end

return VfxSocos
