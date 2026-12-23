--!strict
-- VfxSocos (ModuleScript) — ReplicatedStorage > Modules > VfxSocos
-- Efeitos do combate corpo a corpo: estocadas de luz, redemoinhos de vento, estrelas de impacto e a explosão do Punho Relâmpago.
-- Só desenho, no CLIENTE. Os tempos vêm de GameConfig.Moves, os mesmos que o servidor usa para dar o dano.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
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

-- golpe `step` (1 a 4) da sequência normal
function VfxSocos.combo(from: Vector3, target: Vector3, step: number, color: Color3)
	if not kit.visible(target) then
		return
	end
	local dir = (target - from) * V(1, 0.4, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
	local fist = from + dir * 1.8 + V(0, 0.7, 0)
	if step == 3 then -- gancho: o vento varre deitado
		Formas.swirl(CFrame.new(from + V(0, 0.8, 0)), 4.4, 6, 0.3, AIR, 0.36)
	elseif step == 4 then
		Formas.swirl(CFrame.new(from + V(0, 0.5, 0)), 4.8, 8, 0.36, AIR, 0.46)
		Formas.thrust(fist - V(0, 2, 0), (dir * 0.5 + V(0, 1, 0)).Unit, 11, 1.5, color, 0.26)
	else
		Formas.thrust(fist, dir, 9 + step * 1.5, 1.1, color, 0.2)
		Formas.swirl(facing(fist + dir * 1.6, dir), 2.5, 5, 0.24, AIR, 0.34)
	end
	Formas.starburst(target + V(rand(-0.5, 0.5), rand(0, 1), rand(-0.5, 0.5)), if step == 4 then 2.9 else 1.55, color, if step == 4 then 0.2 else 0.13)
	if step == 4 then
		kit.dust(V(target.X, from.Y + kit.GROUND.Y, target.Z), 4, DUST)
	end
end

-- acompanha quem está batendo: os efeitos saem de onde a pessoa está agora
type Where = () -> Vector3?

function VfxSocos.rajada(where: Where, dir: Vector3, move: GameConfig.Move)
	task.spawn(function()
		for n = 1, move.Hits do
			task.wait(move.Interval)
			local at = where()
			if not at then
				return
			end
			if kit.visible(at) then
				local side = V(-dir.Z, 0, dir.X) * rand(-1.3, 1.3)
				local fist = at + dir * 1.8 + side + V(0, rand(-0.4, 1.3), 0)
				Formas.thrust(fist, dir, rand(8, 12), rand(0.6, 1.2), move.Color, 0.16)
				if n % 2 == 0 then
					Formas.swirl(facing(at + dir * 2.6 + V(0, 0.6, 0), dir), rand(2.4, 3.6), 4, 0.2, AIR, 0.3)
				end
				if n % 3 == 0 then
					Formas.starburst(fist + dir * rand(3.5, 6), rand(1.2, 1.8), AIR, 0.11)
				end
			end
		end
		task.wait(move.FinisherDelay)
		local at = where()
		if at and kit.visible(at) then
			local fist = at + dir * 2 + V(0, 0.7, 0)
			Formas.thrust(fist, dir, 19, 3, move.Color, 0.34)
			Formas.starburst(fist + dir * 5, 3.6, AIR, 0.22)
			Formas.swirl(facing(fist + dir * 2, dir), 5.4, 9, 0.4, AIR, 0.5)
			kit.ring(facing(fist + dir * 3, dir), WHITE, 1, 11, 0.4, 0.4)
			kit.streaks(fist + dir * 3, AIR, 26, 60, 0.7)
			kit.dust(V(at.X, at.Y + kit.GROUND.Y, at.Z) + dir * 4, 7, DUST)
		end
	end)
end

-- a explosão final: clarão, cúpula de vento, cacos pretos e nuvem de poeira com faíscas
function VfxSocos.explosion(center: Vector3, ground: Vector3, radius: number)
	Formas.starburst(center, radius * 0.42, VOLT, 0.3)
	Formas.windDome(ground + V(0, 1, 0), radius * 1.05, 22, 1.3, Color3.fromRGB(226, 242, 255), 1)
	task.delay(0.12, Formas.windDome, ground + V(0, 1, 0), radius * 1.35, 12, 0.8, Color3.fromRGB(190, 226, 255), 1.1)
	Formas.spikes(center, BLACK, 14, radius * 0.2, radius * 1.2, radius * 0.05, 0.4)
	kit.groundRing(ground, WHITE, radius * 1.4, 0.45, 0.6)
	kit.groundRing(ground, VOLT, radius, 0.6, 0.9)
	kit.cracks(ground, radius * 0.8, VOLT, 9, 1.6)
	kit.rocks(ground, radius * 0.36, 14, 2.6)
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

function VfxSocos.relampago(where: Where, dir: Vector3, move: GameConfig.Move, onBoom: (center: Vector3) -> ())
	task.spawn(function()
		for n = 1, move.Hits do
			task.wait(move.Interval)
			local at = where()
			if not at then
				return
			end
			if kit.visible(at) then
				local fist = at + dir * 2 + V(0, rand(0.2, 1), 0)
				Formas.thrust(fist, dir, 14, 1.7, VOLT, 0.24)
				Formas.swirl(facing(at + dir * 2.4 + V(0, 0.6, 0), dir), 3 + n * 0.35, 7, 0.3, AIR, 0.4)
				Formas.starburst(fist + dir * rand(3, 5), 1.7 + n * 0.2, VOLT, 0.15)
				for _ = 1, 3 do
					kit.bolt(fist, fist + dir * rand(6, 12) + V(rand(-4, 4), rand(-2, 5), rand(-4, 4)), VOLT, 0.16, 0.2, 1)
				end
			end
		end
		task.wait(move.FinisherDelay * 0.35)
		local up = where()
		if up and kit.visible(up) then -- o salto
			kit.dust(up + kit.GROUND, 5, DUST)
			Formas.swirl(CFrame.new(up + V(0, 2, 0)), 3.4, 7, 0.3, AIR, 0.4)
		end
		task.wait(move.FinisherDelay * 0.65)
		local at = where()
		if at then
			local spot = at + dir * math.min(move.Range, move.FinisherRadius) * 0.35
			local ground = Formas.floor(spot, at.Y + kit.GROUND.Y)
			onBoom(ground + V(0, 2, 0))
			if kit.visible(at) then
				VfxSocos.explosion(ground + V(0, 2.5, 0), ground, move.FinisherRadius)
			end
		end
	end)
end

return VfxSocos
