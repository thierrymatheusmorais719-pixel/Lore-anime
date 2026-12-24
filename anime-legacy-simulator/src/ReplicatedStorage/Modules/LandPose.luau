--!strict
-- LandPose (ModuleScript) — ReplicatedStorage > Modules > LandPose
-- Anima os bichos de quatro patas no CLIENTE. A passada acompanha a velocidade de verdade (a pata não escorrega): devagar é
-- passo de trote, em pares cruzados; correndo vira galope, com o corpo subindo e descendo. O corpo respira, a cabeça espia e
-- o rabo balança. Usa as mesmas peças de SeaPose; quem chama move tudo de uma vez com SeaPose.flush.

local Blink = require(script.Parent:WaitForChild("Blink"))
local SeaPose = require(script.Parent:WaitForChild("SeaPose"))

local LandPose = {}
local A, sin, cos, clamp, TAU = CFrame.Angles, math.sin, math.cos, math.clamp, math.pi * 2

-- Leg = do ombro ao chão na malha; Gallop = velocidade (já dividida pelo tamanho) em que começa a galopar; Tail = quanto balança
type Gait = { Leg: number, Gallop: number, Swing: number, Tail: number, Neck: number }
local GAIT: { [string]: Gait } = {
	Urso = { Leg = 4.8, Gallop = 19, Swing = 0.42, Tail = 0.1, Neck = 0.05 },
	Lobo = { Leg = 5.2, Gallop = 20, Swing = 0.5, Tail = 0.3, Neck = 0.08 },
	Tigre = { Leg = 4.7, Gallop = 18, Swing = 0.46, Tail = 0.35, Neck = 0.05 },
	Raposinha = { Leg = 3.1, Gallop = 14, Swing = 0.55, Tail = 0.35, Neck = 0.08 },
	Esquilo = { Leg = 1.2, Gallop = 4, Swing = 0.7, Tail = 0.5, Neck = 0.05 },
	Dragao = { Leg = 5, Gallop = 26, Swing = 0.42, Tail = 0.3, Neck = 0.1 },
}
-- começo da passada de cada pata (parte do ciclo)
local TROT = { FrontL = 0, FrontR = 0.5, BackL = 0.5, BackR = 0 }
local GALLOP = { FrontL = 0.5, FrontR = 0.62, BackL = 0, BackR = 0.1 }

local PAWS = { FrontDL = true, FrontDR = true, BackDL = true, BackDR = true }

export type Act = {
	strike: number?, -- 0 a 1: do recuo até a mordida ou patada; nil = sem golpe
	slam: number?, -- 0 a 1: fica em pé e cai com as duas patas
	fall: number?, -- 0 a 1: tomba de lado
	sit: number?, -- 0 a 1: sentado (bicho manso parado)
	fly: number?, -- 0 a 1: no ar, de asas abertas (dragão)
	climb: number?, -- -1 a 1: descendo ou subindo
	look: number?, -- para onde a cabeça vira (radianos)
}

local function ease(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- sobe de 0 a 1 entre a e b e volta a 0 entre c e d
local function hump(t: number, a: number, b: number, c: number, d: number): number
	return ease((t - a) / (b - a)) * (1 - ease((t - c) / (d - c)))
end

-- cf = no chão, embaixo do meio do corpo; speed em studs por segundo. Devolve quanto o corpo saiu do lugar (quem monta acompanha)
function LandPose.step(rig: SeaPose.Rig, cf: CFrame, dt: number, speed: number, act: Act?): CFrame
	local gait = GAIT[rig.Species] or GAIT.Lobo
	local size = rig.Size
	local pace = speed / size
	local last = rig.Last or cf
	rig.Last = cf
	if dt > 0 then
		local before = last:VectorToObjectSpace(cf.LookVector)
		rig.Turn += (clamp(math.atan2(-before.X, -before.Z) / dt, -4, 4) - rig.Turn) * (1 - math.exp(-dt * 6))
		rig.Effort += (pace - rig.Effort) * (1 - math.exp(-dt * 9)) -- aqui Effort é a velocidade na medida do bicho
		rig.Clock += dt
		if rig.Eyes then -- correndo ou atacando aperta os olhos; caído, fecha
			local fight = act or {} :: Act
			Blink.step(rig.Eyes, dt, 0.12 * clamp(rig.Effort / 12, 0, 1) + (if (fight.strike or 0) > 0 then 0.3 else 0) - 0.3 * rig.Fear, clamp((fight.fall or 0) * 1.6, 0, 1))
		end
	end
	local extra: Act = act or {}
	local fly, climb = extra.fly or 0, extra.climb or 0
	local run = ease((rig.Effort - gait.Gallop * 0.75) / (gait.Gallop * 0.5)) -- 0 = trote, 1 = galope
	local go = ease(rig.Effort / 2.5) * (1 - fly)
	run *= 1 - fly
	local swing = gait.Swing * (0.55 + 0.45 * math.min(1, rig.Effort / gait.Gallop) + 0.25 * run)
	local stride = 4 * gait.Leg * math.sin(swing) * (1 + 0.55 * run) -- studs andados por ciclo (no galope há um instante no ar)
	rig.Phase += dt * TAU * rig.Effort / stride
	local phase, clock, turn = rig.Phase, rig.Clock, clamp(rig.Turn, -2.4, 2.4)
	local strike, slam, fall, sit = extra.strike or -1, extra.slam or -1, extra.fall or 0, extra.sit or 0
	local crouch = if strike >= 0 then hump(strike, 0, 0.4, 0.45, 0.62) else 0
	local lunge = if strike >= 0 then hump(strike, 0.42, 0.62, 0.7, 1) else 0
	local rear = if slam >= 0 then hump(slam, 0, 0.45, 0.8, 0.98) else 0

	-- batida das asas: forte para subir, quase planando na descida e na velocidade
	local effort = clamp(0.75 + 0.6 * climb - 0.012 * rig.Effort, 0.16, 1.25)
	if fly > 0 then
		rig.Stream += dt * (3.4 + 2.4 * effort)
	end
	local beat = sin(rig.Stream + 0.42 * sin(rig.Stream))

	-- corpo
	local breath = sin(clock * 2.1) * (1 - go)
	local bob = 0.05 * breath + go * (1 - run) * 0.09 * cos(phase * 2) * gait.Leg / 5 + run * 0.4 * sin(phase + 0.6) * gait.Leg / 5
	local pitch = run * 0.1 * sin(phase + 1.9) - 0.12 * crouch + 0.1 * lunge
	local back = CFrame.identity
	if rear > 0 then -- ergue-se sobre as patas de trás: gira em volta da garupa
		local hip = CFrame.new(0, gait.Leg * 0.9 * size, gait.Leg * 0.75 * size)
		back = hip * A(1.02 * rear, 0, 0) * hip:Inverse()
	end
	if sit > 0 then
		local chest = CFrame.new(0, gait.Leg * size, -gait.Leg * 0.6 * size)
		back = chest * A(0.42 * sit, 0, 0) * chest:Inverse()
	end
	local sway = back * CFrame.new(0, (bob - 0.35 * crouch * gait.Leg / 5) * size, (0.7 * crouch - 1.5 * lunge) * size) * A(pitch, 0, turn * 0.05 * (1 + run) + go * (1 - run) * 0.02 * sin(phase))
	if fall > 0 then
		sway = CFrame.new(0, gait.Leg * 0.45 * size * sin(ease(fall) * math.pi / 2), 0) * A(0, 0, 1.5 * ease(fall)) * CFrame.new(0, -gait.Leg * 0.35 * size * ease(fall), 0) * sway
	end
	if fly > 0 then
		sway *= CFrame.new(0, -0.55 * beat * effort * fly * size, 0) * A(0.03 * cos(rig.Stream) * effort * fly, 0, 0)
	end
	local body = cf * sway

	for i, link in ipairs(rig.Links) do
		local name = link.kind
		local turnBy = CFrame.identity
		local limb, half, side = string.match(name, "^(%a+)([UD])([LR])$")
		if link.turn and rig.Eyes then
			turnBy = Blink.lid(rig.Eyes, link.turn)
		elseif limb and half and side and (limb == "Front" or limb == "Back") then
			local key = limb .. side
			local at = phase - TAU * (TROT[key] + (GALLOP[key] - TROT[key]) * run)
			local reach = sin(at) * swing * go
			local lift = math.max(0, cos(at)) * go * (0.6 + 0.7 * run)
			local front = limb == "Front"
			if half == "U" then
				local a = reach + (if front then 0.3 else 0.22) * lift - pitch * 0.8
				if front then
					a += 0.34 * crouch + (if side == "L" and rig.Species ~= "Lobo" then 1.5 * lunge + 0.5 * crouch else 0.3 * lunge) + rear * (0.5 + 0.25 * sin(clock * 9 + (if side == "L" then 0 else 2))) - 0.36 * sit
				else
					a += 0.26 * crouch - 0.34 * lunge - 0.95 * rear + 0.85 * sit
				end
				a += fly * (if front then -0.75 - 0.05 * sin(clock * 2 + (if side == "L" then 0 else 1)) else -0.95)
				turnBy = A(a, 0, (if side == "L" then -1 else 1) * fall * 0.25)
			else
				local a = -(if front then 1.25 else 0.95) * lift
				if front then
					a -= 0.62 * crouch + (if side == "L" and rig.Species ~= "Lobo" then 0.5 * crouch else 0) + 0.75 * rear
				else
					a -= 0.5 * crouch + 0.1 * rear + 1.15 * sit
				end
				a += fly * (if front then -0.75 else 0.35)
				turnBy = A(a, 0, 0)
			end
		elseif name == "Neck" then
			turnBy = A(gait.Neck * sin(phase * 2 + 0.8) * go * (1 - run) - pitch * 0.7 + 0.04 * sin(clock * 0.9) * (1 - go) + 0.3 * crouch - 0.25 * lunge - 0.5 * rear - 0.24 * sit, turn * 0.14 + (extra.look or 0) * 0.45, 0)
		elseif name == "Head" then
			local idle = (1 - go) * (0.22 * sin(clock * 0.43) + 0.12 * sin(clock * 0.91 + 1))
			turnBy = A(0.03 * sin(clock * 1.3) - pitch * 0.3 + 0.12 * lunge - 0.3 * rear - 0.16 * sit, turn * 0.12 + idle * (1 - sit * 0.4) + (extra.look or 0) * 0.5, 0)
		elseif name == "WingUL" or name == "WingUR" then -- fechada no chão, para trás e colada no corpo; no ar, bate inteira
			local s = if name == "WingUL" then -1 else 1
			local shut = 1 - fly
			turnBy = A(0.1 * beat * effort * fly, -s * (0.85 * shut + 0.12 * fly), 0) * A(0, 0, s * ((-0.05 + 0.02 * sin(clock * 1.7)) * shut + (0.52 * beat * effort - 0.1) * fly))
		elseif name == "WingDL" or name == "WingDR" then
			local s = if name == "WingDL" then -1 else 1
			local shut = 1 - fly
			turnBy = A(0, -s * 1.75 * shut, 0) * A(0, 0, s * (-0.25 * shut + 0.5 * sin(rig.Stream - 0.95) * effort * fly))
		elseif name == "Jaw" then
			turnBy = A(0.07 - 0.04 * sin(clock * 2.1) - 0.1 * run - 0.6 * math.max(hump(strike, 0.1, 0.4, 0.55, 0.66), rear), 0, 0)
		else
			local n = tonumber(string.match(name, "^T(%d)$"))
			if n then
				local wave = sin(clock * (1.6 + 2.2 * run) - n * 0.8)
				turnBy = A(-0.12 * run + 0.05 * sin(phase - n) * go, gait.Tail * 0.5 * wave - turn * 0.16, 0)
				if sit > 0 and n == 1 then
					turnBy *= A(-0.4 * sit, 0, 0)
				end
			end
		end
		local frame = (if link.parent > 0 then rig.Frames[link.parent] else body) * link.step * turnBy
		rig.Frames[i] = frame
	end
	-- a pata mais baixa nunca passa do chão: se o balanço do corpo a empurrou para dentro da terra, o bicho inteiro sobe
	local deep = 0
	if fly < 1 then
		for i, link in ipairs(rig.Links) do
			if PAWS[link.kind] then
				local center, half = cf:ToObjectSpace(rig.Frames[i] * rig.Offsets[i]), rig.Parts[i].Size / 2
				for z = -1, 1, 2 do -- ponta e calcanhar
					deep = math.max(deep, -(center * Vector3.new(0, -half.Y, z * half.Z * 0.6)).Y)
				end
			end
		end
		deep = math.min(deep, gait.Leg * 0.4 * size) * (1 - fly) * (1 - fall)
	end
	local up = cf.UpVector * deep
	for i, part in ipairs(rig.Parts) do
		SeaPose.place(part, rig.Frames[i] * rig.Offsets[i] + up)
	end
	return CFrame.new(0, deep, 0) * sway
end

return LandPose
