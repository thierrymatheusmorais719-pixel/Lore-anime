--!strict
-- VfxExplosao (ModuleScript) — ReplicatedStorage > Modules > VfxExplosao
-- Explosão gigante com o fogo do jogo: bola de chamas que incha, parede de poeira que corre pelo
-- chão, e chamas (Fogo) que sobem em golfadas e viram fumaça. Nada de vidro nem de bolha transparente. Roda só no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand
local TAU = 2 * math.pi

local VfxExplosao = {}
local WHITE, GOLD, FIRE = Color3.new(1, 1, 1), Color3.fromRGB(255, 206, 110), Color3.fromRGB(255, 96, 24)
local SOOT, DUST = Color3.fromRGB(40, 34, 40), Color3.fromRGB(196, 168, 136)

local function out(t: number): number -- sai depressa e chega devagar
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function soft(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

type Shape = { part: BasePart, put: (at: Vector3, sx: number, sy: number, turn: number) -> () }
local function shape(name: string, life: number): Shape?
	local piece = SeaMesh.pieces("Explosao")[name]
	if not piece then
		return nil
	end
	local holder = kit.anchor(CFrame.new(0, -500, 0), life)
	local p = SeaMesh.clone(piece, 0.05, holder)
	p.Name = "Explosao" .. name
	p.CFrame = CFrame.new(0, -500, 0)
	p.CastShadow = false
	return {
		part = p,
		put = function(at, sx, sy, turn)
			p.Size = piece.size * V(sx, sy, sx)
			p.CFrame = CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(piece.center * V(sx, sy, sx))
		end,
	}
end

function VfxExplosao.preload()
	SeaMesh.pieces("Explosao")
end

-- `radius` = raio do dano em studs; `power` 1 = um meteoro; `low` = aparelho fraco ou explosão longe
function VfxExplosao.play(ground: Vector3, radius: number, power: number, low: boolean?)
	local unit = radius / 10 * power -- as peças têm raio 10
	local LIFE = 4.6
	-- clarão branco e cheio, por dois ou três quadros
	local core = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, WHITE, Vector3.one * radius * 0.3, CFrame.new(ground + V(0, radius * 0.2, 0)), 0.1)
	kit.tween(core, 0.09, { Size = Vector3.one * radius * 0.9 * power }, Enum.EasingStyle.Quart)
	Formas.starburst(ground + V(0, radius * 0.3, 0), radius * 0.55 * power, GOLD, 0.2)
	kit.light(kit.anchor(CFrame.new(ground + V(0, radius * 0.6, 0)), 2.4), FIRE, 60, 2.2, true)

	-- a bola de fogo: rolos de chama que incham, sobem e viram coluna
	kit.puffs(ground + V(0, radius * 0.45, 0), radius * power, radius * 0.6 * power, GOLD, FIRE, if low then 8 else 16, 1.1)
	kit.blaze(ground, radius * 0.7, radius * 1.1 * power, FIRE, GOLD, 0.9)

	-- poeira de verdade correndo com a parede e fumaça que sobe em volta do cogumelo
	local host = kit.anchor(CFrame.new(ground + V(0, 1.5, 0)), LIFE + 3)
	for i = 1, if low then 8 else 16 do
		local a = i / (if low then 8 else 16) * TAU
		local spout = kit.at(host, V(math.cos(a), 0, math.sin(a)) * radius * 0.5)
		spout.CFrame = CFrame.lookAt(spout.Position, spout.Position + V(math.cos(a), 0.22, math.sin(a)) * 10) * CFrame.Angles(-math.pi / 2, 0, 0)
		local puff = kit.emitter(spout, TEX.smoke, DUST, { Rate = 0, Lifetime = NumberRange.new(1.3, 2.7), Speed = NumberRange.new(radius * 1.2, radius * 2.8) :: any, Drag = 1.5, SpreadAngle = Vector2.new(16, 9),
			Size = kit.seq(0, radius * 0.16, 0.3, radius * 0.5, 1, radius * 0.95), Transparency = kit.seq(0, 0.05, 0.45, 0.25, 1, 1), RotSpeed = NumberRange.new(-26, 26), LightEmission = 0, LightInfluence = 1 })
		puff:Emit(if low then 3 else 6)
	end
	local smoke = kit.at(host, V(0, 0, 0))
	local plume = kit.emitter(smoke, TEX.smoke, SOOT, { Rate = 0, Lifetime = NumberRange.new(2.2, 4), Speed = NumberRange.new(4, 13), SpreadAngle = Vector2.new(70, 70), Acceleration = V(0, 5, 0), Drag = 0.6,
		Size = kit.seq(0, radius * 0.45, 1, radius * 1.05), Transparency = kit.seq(0, 0.1, 0.55, 0.3, 1, 1), RotSpeed = NumberRange.new(-16, 16), LightEmission = 0, LightInfluence = 1 })

	-- as peças vêm depois do clarão: se a malha ainda estiver sendo montada, a batida não atrasa
	task.spawn(function()
		local waves = { shape("Onda", 1.7), if low then nil else shape("Onda", 1.7) }
		local turn = rand(0, TAU)
		-- o fogo sobe em golfadas, cada uma menor, e vira fumaça no alto
		for i, step in ipairs({ { 0.16, 0.95, 0.5 }, { 0.36, 1.45, 0.42 }, { 0.6, 1.9, 0.36 } }) do
			if not low or i == 1 then
				task.delay(step[1], function()
					kit.puffs(ground + V(rand(-0.15, 0.15) * radius, radius * power * step[2], rand(-0.15, 0.15) * radius), radius * 0.45 * power, radius * step[3] * power, GOLD, FIRE, if low then 5 else 9, 0.9)
				end)
			end
		end
		local covered = 0
		Formas.animate(LIFE, function(k)
			local t = k * LIFE
			smoke.Position = V(0, radius * power * (0.6 + 1.6 * out((t - 0.2) / 2.1)), 0)
			-- parede da onda de choque: corre pelo chão, cresce e se desfaz afundando
			for i, w in waves do
				local s = w :: Shape
				local u = (t - (i - 1) * 0.17) / 1.15
				if u >= 0 and u < 1 then
					local wide = unit * (0.35 + (if i == 1 then 2.9 else 2.1) * out(u))
					local high = unit * (if i == 1 then 1.5 else 1) * math.sin(math.min(1, u * 1.25 + 0.12) * math.pi) + 0.02
					s.put(ground - V(0, high * 1.1 * soft((u - 0.6) / 0.4), 0), wide, math.max(0.02, high), turn * i + u * 0.2)
				elseif u >= 1 then
					s.part.CFrame = CFrame.new(0, -500, 0)
				end
			end
			if t > 0.45 + covered * 0.3 and covered < 5 then -- coluna de fumaça escura atrás das chamas
				covered += 1
				plume:Emit(if low then 2 else 5)
			end
		end)
		plume.Enabled = false
	end)
end

return VfxExplosao
