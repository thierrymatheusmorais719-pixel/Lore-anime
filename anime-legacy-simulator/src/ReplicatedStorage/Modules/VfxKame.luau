--!strict
-- VfxKame (ModuleScript) — ReplicatedStorage > Modules > VfxKame
-- O feixe azul do Goku, com as peças do arquivo do dono do jogo (ReplicatedStorage > Modelos > Kamehameha, feito por tools/modelos).
-- A energia junta entre as duas mãos, estoura na soltura e o feixe cresce na velocidade do golpe (a mesma do servidor), fica aceso e afina até
-- sumir. Para em parede. Só desenho: dano, alcance e tempo são do servidor. Roda só no CLIENTE.

local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, V, CF = K.kit, K.V, K.CF

local VfxKame = {}

type Look = {
	Model: string, -- nome em ReplicatedStorage > Modelos
	Stay: number, -- segundos aceso depois de chegar ao fim
	Power: number, -- peso do tranco na câmera
	Reach: number, -- distância das mãos até a boca do feixe
}
type Group = { model: Instance, parts: { { part: BasePart, home: CFrame } }, emitters: { ParticleEmitter }, beams: { { beam: Beam, w0: number, w1: number } } }

local CLOSE = 0.32 -- segundos para o feixe afinar e sumir
local FADE = 1.6 -- tempo para as últimas faíscas acabarem

local function group(kame: Instance, name: string): Group
	local model = kame:FindFirstChild(name) :: Instance
	local g: Group = { model = model, parts = {}, emitters = {}, beams = {} }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(g.parts, { part = d, home = d.CFrame })
		elseif d:IsA("ParticleEmitter") then
			d.Rate *= math.min(1, Graphics.Current.Effects)
			table.insert(g.emitters, d)
		elseif d:IsA("Beam") then
			table.insert(g.beams, { beam = d, w0 = d.Width0, w1 = d.Width1 })
		elseif d:IsA("PointLight") then
			d.Enabled = Graphics.Current.Lights
		end
	end
	return g
end
local function place(g: Group, at: CFrame)
	for _, p in ipairs(g.parts) do
		p.part.CFrame = at * p.home
	end
end
local function turn(g: Group, on: boolean)
	for _, e in ipairs(g.emitters) do
		e.Enabled = on
	end
end
local function widen(g: Group, k: number)
	for _, b in ipairs(g.beams) do
		b.beam.Width0, b.beam.Width1 = b.w0 * k, b.w1 * k
	end
end
local function dark(g: Group) -- a luz some junto com o brilho
	for _, p in ipairs(g.parts) do
		for _, d in ipairs(p.part:GetDescendants()) do
			if d:IsA("PointLight") then
				kit.tween(d, 0.3, { Brightness = 0 })
			end
		end
	end
end

-- meio das duas mãos, com a pose do golpe
local function hands(s: K.Scene): Vector3
	local body = s.model
	local sum, n = Vector3.zero, 0
	for _, name in ipairs({ "Right Arm", "Left Arm" }) do
		local arm = body and body:FindFirstChild(name)
		if arm and arm:IsA("BasePart") then
			sum += (K.limb(arm) * CF(0, -1.1, 0)).Position
			n += 1
		end
	end
	return if n == 2 then sum / 2 else s.pos + s.dir * 1.4
end

-- até onde o feixe vai: parede tapada embaixo e em cima, como no servidor (Linha.clear)
local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.RespectCanCollide = true
local function free(from: Vector3, dir: Vector3, range: number): number
	local list: { Instance } = { workspace.Terrain }
	for _, name in ipairs({ "Islands", "Sea", "Maps" }) do
		table.insert(list, workspace:FindFirstChild(name) :: any)
	end
	walls.FilterDescendantsInstances = list
	local best = 0
	for _, up in ipairs({ 1, 5 }) do
		local start = from + V(0, up, 0)
		local hit = workspace:Raycast(start, dir * range, walls)
		if not hit then
			return range
		end
		best = math.max(best, (hit.Position - start).Magnitude)
	end
	return math.max(6, best)
end

function VfxKame.draw(look: Look): K.Draw
	return function(s)
		local a = s.ability
		local cast = if type(s.time) == "number" then s.time else a.CastTime
		local wide = if type(s.more) == "number" then math.clamp(s.more / a.Size, 1, 1.8) else 1 -- golpe segurado: feixe mais grosso
		local travel = a.Range / a.Speed
		local kame = Modelos.copy(look.Model, 2)
		if not kame then
			warn("VfxKame: falta o modelo " .. look.Model)
			return
		end
		local dir = s.dir.Unit
		local host = kit.anchor(CF(s.pos), cast + travel + look.Stay + CLOSE + FADE)
		local charge, mouth, tip, burst, spark = group(kame, "Carga"), group(kame, "Saida"), group(kame, "Ponta"), group(kame, "Solta"), group(kame, "Faisca")
		local where = if s.mine then nil else s.pos

		-- 1. JUNTA: a energia nasce entre as mãos e vai com elas para trás do corpo
		place(charge, CF(hands(s)))
		charge.model.Parent = host
		turn(charge, true)
		K.Formas.animate(cast, function()
			place(charge, CF(hands(s)))
		end)
		if not host.Parent then
			kame:Destroy()
			return
		end
		turn(charge, false)
		dark(charge)

		-- 2. SOLTA
		local from = hands(s) + dir * look.Reach
		local aim = K.aim(from, dir)
		local far = free(s.pos, dir, a.Range)
		K.hit(s, look.Power, from)
		Audio.play("Energia", 1, 0.8, where)
		place(burst, aim)
		place(mouth, aim)
		place(tip, aim * CF(0, 0, -4))
		widen(mouth, 0)
		for _, g in ipairs({ burst, mouth, tip, spark }) do
			g.model.Parent = host
			turn(g, true)
		end
		for _, b in ipairs(mouth.beams) do
			b.beam.Enabled = true
		end
		task.delay(0.35, turn, burst, false)
		local floor = K.floor(s.pos)
		kit.dust(floor, 9, kit.soil(floor).color)

		-- 3. FEIXE: a ponta anda na velocidade do golpe; por onde passa levanta a poeira e risca o chão
		local time = travel + look.Stay + CLOSE
		local box = spark.parts[1]
		local thick = box.part.Size
		local done, shaken, ended, closing = 0, 0, false, false
		K.Formas.animate(time, function(t)
			local now = t * time
			local dist = math.min(far, now * a.Speed + 4)
			local shut = math.clamp((now - travel - look.Stay) / CLOSE, 0, 1)
			widen(mouth, math.min(1, now / 0.12) * (1 - shut) * wide * (1 + 0.07 * math.sin(now * 46))) -- a grossura pulsa, como energia viva
			if shut > 0 and not closing then
				closing = true
				for _, g in ipairs({ mouth, tip, spark }) do
					turn(g, false)
					dark(g)
				end
			end
			place(tip, aim * CF(0, 0, -dist))
			box.part.Size = V(dist, thick.Y * wide, thick.Z * wide)
			place(spark, aim * CF(0, 0, -dist / 2))
			while done * 12 + 12 <= dist and shut == 0 do
				done += 1
				local over = from + dir * done * 12
				local ground = K.floor(over)
				if over.Y - ground.Y < 9 then
					kit.dust(ground, 5, kit.soil(ground).color)
					if look.Power >= 2 and done % 2 == 0 then
						kit.cracks(ground, 7, s.c, 4, 2.4)
					end
				end
			end
			if dist >= far and not ended then
				ended = true
				local ground = K.floor(from + dir * far)
				if from.Y - ground.Y < 12 then
					kit.groundRing(ground, s.c, a.Size * 0.9, 0.5, 0.6)
					kit.debris(ground, 6, 7, 26, 0.9)
				end
			end
			if s.mine and shut == 0 and now - shaken > 0.16 then
				shaken = now
				s.mine.shake(0.22 * look.Power, 0.18)
			end
		end)
		for _, b in ipairs(mouth.beams) do
			b.beam.Enabled = false
		end
	end
end

return VfxKame
