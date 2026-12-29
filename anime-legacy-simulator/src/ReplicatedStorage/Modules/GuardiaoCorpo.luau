--!strict
-- GuardiaoCorpo (ModuleScript) — ReplicatedStorage > Modules > GuardiaoCorpo
-- O corpo do guardião de 45 metros do Kakashi (SeaMeshes/GuardiaoKakashi*): quadril, cintura, cabeça, ombro, cotovelo, mão, dedos, coxa, joelho, pé e três partes em cada asa.
-- Ele anda com os pés pregados no chão (Passadas), corre voando com as asas, respira, e cada golpe nasce no quadril e chega na mão por último. Medidas em unidades do modelo.
-- Só a conta das posições; quem desenha é o GuardiaoDono.

local Passadas = require(script.Parent:WaitForChild("Passadas"))
local V, CF = Vector3.new, CFrame.new
local ZERO = Vector3.zero
local sin, cos, rad = math.sin, math.cos, math.rad

local GuardiaoCorpo = {}
type Pose = { [string]: Vector3 }
type Key = { t: number, pose: Pose } -- t: 0 = começo do gesto, 1 = a hora em que o golpe acerta; depois de 1, em segundos (1 + segundos)
export type Body = { walk: Passadas.Walk, bones: { [string]: CFrame }, gesture: (name: string, hit: number) -> (), step: (at: CFrame, dt: number, now: number) -> CFrame, landed: { Vector3 }, fly: number }

-- juntas em repouso (as mesmas de tools/fauna/susanos_dono.py, já nos eixos do jogo; D = direita = +X)
local J: { [string]: Vector3 } = { Corpo = V(0, 4.9, 0), Tronco = V(0, 6.1, 0.1), Cabeca = V(0, 9.3, -0.1) }
for side, s in pairs({ D = 1, E = -1 }) do
	J["Braco" .. side], J["Antebraco" .. side], J["Mao" .. side], J["Dedos" .. side] = V(1.35 * s, 8.7, 0), V(1.7 * s, 7.35, -0.35), V(1.95 * s, 6, -0.95), V(1.95 * s, 5.62, -1.05)
	J["Asa" .. side], J["AsaMeio" .. side], J["AsaPonta" .. side] = V(0.9 * s, 9, 1), V(4.3 * s, 9, 1.5), V(7.3 * s, 9, 1.9)
	J["Coxa" .. side], J["Perna" .. side], J["Pe" .. side] = V(0.75 * s, 4.5, 0), V(0.85 * s, 2.36, 0), V(0.9 * s, 0.5, 0.05)
end
local CHAIN = { { "Tronco", "Corpo" }, { "Cabeca", "Tronco" } } -- pai sempre antes do filho
for _, side in ipairs({ "D", "E" }) do
	for _, link in ipairs({ { "Braco", "Tronco" }, { "Antebraco", "Braco" }, { "Mao", "Antebraco" }, { "Dedos", "Mao" }, { "Asa", "Tronco" }, { "AsaMeio", "Asa" }, { "AsaPonta", "AsaMeio" } }) do
		table.insert(CHAIN, { link[1] .. side, if link[2] == "Tronco" then "Tronco" else link[2] .. side })
	end
end
-- quanto cada parte chega depois do quadril, em segundos: é isto que tira a dureza
local LATE: { [string]: number } = { Tronco = 0.03, Cabeca = 0.05, Braco = 0.05, Antebraco = 0.09, Mao = 0.13, Dedos = 0.13, Asa = 0.08, AsaMeio = 0.16, AsaPonta = 0.24 }

local function mirror(p: Pose): Pose -- o mesmo gesto com o outro lado do corpo
	local out: Pose = {}
	for name, v in pairs(p) do
		local last = string.sub(name, -1)
		local other = if last == "D" then string.sub(name, 1, -2) .. "E" elseif last == "E" then string.sub(name, 1, -2) .. "D" else name
		out[other] = if name == "Quadril" then V(-v.X, v.Y, v.Z) elseif name == "Avanco" then v else V(v.X, -v.Y, -v.Z)
	end
	return out
end
local function both(p: Pose): Pose -- preenche o lado esquerdo igual ao direito
	local out = mirror(p)
	for name, v in pairs(p) do
		out[name] = v
	end
	return out
end
local OPEN = { AsaD = V(8, 14, 16), AsaMeioD = V(0, 12, 4), AsaPontaD = V(0, 10, 3) } -- asas abertas para a frente e para o alto
local function wings(p: Pose, k: number): Pose
	for name, v in pairs(both(OPEN)) do
		p[name] = v * k
	end
	return p
end

-- GESTOS. Quadril e Avanco = deslocamento; o resto = giro em graus. Braço: +X para a frente, +Z abre (lado direito). Tronco: -X dobra para a frente, -Y gira para a direita
local punchWind: Pose = wings({ Avanco = V(0, 0, -0.1), Quadril = V(0.25, -0.55, 0.45), Corpo = V(4, -20, 0), Tronco = V(9, -34, -4), Cabeca = V(-6, 40, 0), BracoD = V(-42, 0, 40), AntebracoD = V(118, 0, 0), DedosD = V(-80, 0, 0),
	BracoE = V(62, 0, -14), AntebracoE = V(64, 0, 0), DedosE = V(-60, 0, 0) }, 0.7)
local punchHit: Pose = wings({ Avanco = V(0, 0, 1.5), Quadril = V(-0.2, -1.55, -0.6), Corpo = V(-16, 22, 0), Tronco = V(-46, 30, 6), Cabeca = V(40, -36, 0), BracoD = V(92, 0, -8), AntebracoD = V(2, 0, 0), DedosD = V(-95, 0, 0),
	BracoE = V(-34, 0, -30), AntebracoE = V(82, 0, 0), DedosE = V(-60, 0, 0) }, -0.9)
local hammerWind: Pose = wings({ Avanco = V(0, 0, -0.2), Quadril = V(0.2, 0.1, 0.4), Corpo = V(6, -12, 0), Tronco = V(18, -26, -10), Cabeca = V(-14, 28, 0), BracoD = V(168, 0, 14), AntebracoD = V(58, 0, 0), DedosD = V(-85, 0, 0),
	BracoE = V(48, 0, -30), AntebracoE = V(40, 0, 0) }, 1.2)
local hammerHit: Pose = wings({ Avanco = V(0, 0, 1.4), Quadril = V(-0.2, -1.8, -0.5), Corpo = V(-20, 14, 0), Tronco = V(-52, 20, 8), Cabeca = V(46, -24, 0), BracoD = V(78, 0, -4), AntebracoD = V(10, 0, 0), DedosD = V(-95, 0, 0),
	BracoE = V(-46, 0, -34), AntebracoE = V(50, 0, 0) }, -1)
local cutWind: Pose = wings({ Quadril = V(0.3, -0.5, 0.3), Corpo = V(0, -26, 0), Tronco = V(4, -44, 0), Cabeca = V(-4, 52, 0), BracoD = V(84, -62, 0), AntebracoD = V(50, 0, 0), MaoD = V(-20, 0, 0), BracoE = V(40, 0, -20), AntebracoE = V(70, 0, 0) }, 0.8)
local cutHit: Pose = wings({ Avanco = V(0, 0, 1.2), Quadril = V(-0.3, -1.3, -0.3), Corpo = V(-12, 30, 0), Tronco = V(-32, 48, 0), Cabeca = V(26, -58, 0), BracoD = V(76, 44, 0), AntebracoD = V(8, 0, 0), MaoD = V(14, 0, 0), BracoE = V(-40, 0, -44), AntebracoE = V(40, 0, 0) }, -0.7)
local slamWind: Pose = wings(both({ Avanco = V(0, 0, -0.1), Quadril = V(0, 0.15, 0.4), Corpo = V(8, 0, 0), Tronco = V(24, 0, 0), Cabeca = V(-18, 0, 0), BracoD = V(170, 0, 10), AntebracoD = V(46, 0, 0), DedosD = V(-80, 0, 0) }), 1.8)
local slamHit: Pose = wings(both({ Avanco = V(0, 0, 1.6), Quadril = V(0, -2, -0.6), Corpo = V(-24, 0, 0), Tronco = V(-56, 0, 0), Cabeca = V(50, 0, 0), BracoD = V(84, 0, -6), AntebracoD = V(4, 0, 0), DedosD = V(-95, 0, 0) }), -1.3)
local function blow(wind: Pose, hit: Pose, keep: number, back: number): { Key }
	return { { t = 0, pose = {} }, { t = 0.58, pose = wind }, { t = 0.72, pose = wind }, { t = 1, pose = hit }, { t = 1 + keep, pose = hit }, { t = 1 + keep + back, pose = {} } }
end
local curled: Pose = both({ Quadril = V(0, -2.3, 0.2), Corpo = V(-18, 0, 0), Tronco = V(-44, 0, 0), Cabeca = V(-16, 0, 0), BracoD = V(74, 34, 0), AntebracoD = V(96, 0, 0), DedosD = V(-80, 0, 0), AsaD = V(0, 52, -10), AsaMeioD = V(0, 46, 0), AsaPontaD = V(0, 40, 0) })
local roar: Pose = both({ Quadril = V(0, -0.5, 0), Corpo = V(4, 0, 0), Tronco = V(20, 0, 0), Cabeca = V(20, 0, 0), BracoD = V(-24, 0, 52), AntebracoD = V(46, 0, 0), DedosD = V(-20, 0, 0), AsaD = V(6, 6, 26), AsaMeioD = V(0, 4, 5), AsaPontaD = V(0, 0, 4) })
local MOVES: { [string]: { Key } } = {
	D = blow(punchWind, punchHit, 0.16, 0.5), E = blow(mirror(punchWind), mirror(punchHit), 0.16, 0.5),
	D2 = blow(hammerWind, hammerHit, 0.18, 0.5), E2 = blow(mirror(hammerWind), mirror(hammerHit), 0.18, 0.5),
	Corte = blow(cutWind, cutHit, 0.16, 0.55), Dois = blow(slamWind, slamHit, 0.26, 0.7),
	-- a chegada: nasce encolhido dentro das asas, abre tudo de uma vez e se firma
	Chegada = { { t = 0, pose = curled }, { t = 0.62, pose = curled }, { t = 1, pose = roar }, { t = 1.7, pose = roar }, { t = 2.6, pose = {} } },
}
GuardiaoCorpo.Moves = MOVES

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function turn(d: Vector3): CFrame
	return CFrame.fromOrientation(rad(d.X), rad(d.Y), rad(d.Z))
end
-- o giro (ou deslocamento) que o gesto pede para uma parte no segundo `t`
local function sample(keys: { Key }, name: string, t: number, hit: number): Vector3
	local function at(k: Key): number
		return if k.t <= 1 then k.t * hit else hit + k.t - 1
	end
	for i = 2, #keys do
		if t < at(keys[i]) or i == #keys then
			local a, b = keys[i - 1], keys[i]
			local from = at(a)
			local x = math.clamp((t - from) / math.max(0.01, at(b) - from), 0, 1)
			x = if b.t == 1 then x * x * x else ease(x) -- o golpe acelera até bater; o resto começa e termina macio
			return (a.pose[name] or ZERO):Lerp(b.pose[name] or ZERO, x)
		end
	end
	return ZERO
end
local PARTS = { "Avanco", "Quadril", "Corpo" }
for _, link in ipairs(CHAIN) do
	table.insert(PARTS, link[1])
end
local lateOf: { [string]: number } = {}
for _, name in ipairs(PARTS) do
	lateOf[name] = LATE[name] or LATE[(string.gsub(name, "[DE]$", ""))] or 0
end

-- `scale` = studs por unidade do modelo
function GuardiaoCorpo.new(at: CFrame, scale: number, blowTime: number): Body
	local walk = Passadas.new(at, { { home = V(0.98, 0, 0.1) * scale, turn = 0 }, { home = V(-0.98, 0, -0.1) * scale, turn = 0.5 } },
		{ reach = 1.55 * scale, lift = 0.75 * scale, duty = 0.62, girth = 1.6 * scale, slow = 0.55, fast = 1.5 })
	local pose: Pose = {}
	local keys: { Key }?, struck, hitAt = MOVES.Chegada, os.clock(), blowTime
	local bones: { [string]: CFrame } = {}
	local body: Body
	local lean, sway, bob, dip = ZERO, 0, 0, 0
	local fly, soft, last, beat = 0, ZERO, at, 0
	local function add(name: string, v: Vector3)
		pose[name] = (pose[name] or ZERO) + v
	end
	local function step(here: CFrame, dt: number, now: number): CFrame
		dt = math.max(dt, 1 / 240)
		local t = now - struck
		if keys and t > hitAt + keys[#keys].t + 0.3 then
			keys = nil
		end
		for _, name in ipairs(PARTS) do
			pose[name] = if keys then sample(keys, name, math.max(0, t - lateOf[name]), hitAt) else ZERO
		end
		-- o corpo avança com o golpe; os pés dão o passo
		local ground = here * CF(0, 0, -pose.Avanco.Z * scale)
		local raw = (here.Position - last.Position) / dt
		last = here
		if raw.Magnitude > 1500 then
			raw = ZERO
		end
		soft = soft:Lerp(raw, math.min(1, dt * 5))
		local fast = (soft * V(1, 0, 1)).Magnitude
		local wantFly = if fast > 62 or math.abs(soft.Y) > 26 then 1 else 0
		fly += (wantFly - fly) * math.min(1, dt * 3.5)
		body.fly = fly
		Passadas.step(walk, ground, dt)
		table.clear(body.landed)
		if fly < 0.4 then
			for _, f in ipairs(walk.landed) do
				table.insert(body.landed, f.plant)
				dip = 1 -- o peso cai em cima da perna
			end
		end
		dip *= math.exp(-dt * 5)
		local going = math.clamp(walk.speed / (0.9 * scale), 0, 1) * (1 - fly)
		local a = walk.phase * math.pi * 2
		local flow = here:VectorToObjectSpace(soft) / math.max(1, 5 * scale)
		lean = lean:Lerp(V(math.clamp(flow.X, -1, 1), 0, math.clamp(flow.Z, -1, 1)), math.min(1, dt * 3))
		-- o peso vai para o pé que está no chão (o pé direito está no ar no começo do ciclo)
		sway += ((-cos(a - 0.6)) * going - sway) * math.min(1, dt * 7)
		bob += (cos(a * 2 - 0.5) * going - bob) * math.min(1, dt * 9)

		-- em pé: respira fundo e devagar, muda o peso de perna, olha em volta
		local calm = 1 - math.max(going, fly)
		local breath, drift = sin(now * 1.25), sin(now * 0.43)
		add("Quadril", V(0.16 * drift * calm + 0.24 * sway, -0.16 + 0.03 * breath - 0.09 * going + 0.07 * bob - 0.2 * dip, 0))
		add("Corpo", V(-1 * going - 34 * fly, 9 * sin(a) * going + 2.5 * drift * calm, 3 * sway + 1.4 * drift * calm))
		add("Tronco", V(1.6 * breath - 6 * going - 3 * dip - 8 * fly, -14 * sin(a - 0.35) * going - 3 * drift * calm, -4 * sway - 1.6 * drift * calm))
		add("Cabeca", V(-1.2 * breath + 5 * going + 3 * dip + 34 * fly, 5 * sin(a - 0.35) * going + 9 * sin(now * 0.37) * calm, 1.5 * sway))
		for side, s in pairs({ D = 1, E = -1 }) do
			local swing = sin(a - 0.5) * s -- cada braço vai com a perna do outro lado
			add("Braco" .. side, V(5 + 1.6 * breath - 20 * swing * going - 44 * fly - 2 * dip, 0, s * (7 + 1.5 * breath + 3 * going + 12 * fly)))
			add("Antebraco" .. side, V(16 + 2 * sin(now * 1.25 - 0.6) + (12 - 14 * sin(a - 1.1) * s) * going + 14 * fly + 5 * dip, 0, 0))
			add("Mao" .. side, V(-4 * sin(now * 1.25 - 1.1) - 10 * sin(a - 1.7) * s * going, 0, 0))
			add("Dedos" .. side, V(-22 - 5 * sin(now * 0.9 + s) - 18 * going, 0, 0))
			-- asas: em repouso meio recolhidas e respirando; voando, a batida nasce no ombro e chega na ponta depois
			local power = 2.5 + 3 * going + 24 * fly
			add("Asa" .. side, V(-6 * going, s * (-8 * calm - 14 * going - 6 * fly - 3 * sin(beat - 0.5) + 6 * lean.Z), s * (power * sin(beat) + 3 * dip + 6 * fly)))
			add("AsaMeio" .. side, V(0, s * (-12 * calm - 16 * going - (4 + 12 * fly) * sin(beat - 1)), s * 0.22 * power * sin(beat - 1)))
			add("AsaPonta" .. side, V(0, s * (-14 * calm - 16 * going - (6 + 16 * fly) * sin(beat - 1.8)), s * 0.22 * power * sin(beat - 1.8)))
		end
		beat += dt * (1.25 + 1.2 * going + 4.4 * fly)

		-- monta de dentro para fora
		local up = 1.4 * fly + 0.35 * fly * sin(beat + 1.2)
		local hips = CF(pose.Quadril + V(0, up, 0)) * CF(J.Corpo) * turn(pose.Corpo + V(0, 0, -7 * lean.X)) * CF(-J.Corpo)
		bones.Corpo = hips
		for _, link in ipairs(CHAIN) do
			local name, joint = link[1], J[link[1]]
			bones[name] = bones[link[2]] * CF(joint) * turn(pose[name]) * CF(-joint)
		end
		for i, side in ipairs({ "D", "E" }) do
			local s, foot = if side == "D" then 1 else -1, walk.feet[i]
			local hip, knee, ankle = J["Coxa" .. side], J["Perna" .. side], J["Pe" .. side]
			local spot = ground:PointToObjectSpace(foot.at) / scale
			local u = foot.swing
			-- o calcanhar sobe primeiro, a ponta sobe no fim, e o pé assenta
			local roll = if u > 0 then (-34 * sin(math.pi * math.min(1, u * 1.7)) * (1 - u) + 20 * math.max(0, sin(math.pi * (u * 1.5 - 0.5)))) * math.min(1, foot.lift / (0.2 * scale)) else 0
			local goal = spot + V(ankle.X - 0.98 * s + 0.08 * s, ankle.Y, ankle.Z)
			goal += V(0, 0.55, 0.2) * math.max(0, -roll / 34)
			if fly > 0.01 then -- no ar as pernas ficam para trás, uma mais dobrada
				goal = goal:Lerp(V(0.7 * s, 1.5 + up + (if s > 0 then 0.9 else 0) + 0.12 * sin(beat - 1), 2.6 + 0.2 * s), fly)
				roll += (-48 - roll) * fly
			end
			local thigh, shin, reach = Passadas.limb(hips, hip, knee, ankle, hips * hip, goal, hips:VectorToWorldSpace(V(0.18 * s, 0, -1)))
			bones["Coxa" .. side], bones["Perna" .. side] = thigh, shin
			bones["Pe" .. side] = CF(reach) * CFrame.fromOrientation(rad(roll), rad(-7 * s), 0) * CF(-ankle)
		end
		return ground
	end
	body = { walk = walk, bones = bones, landed = {}, fly = 0, step = step, gesture = function(name: string, hit: number)
		keys, struck, hitAt = MOVES[name] or MOVES.Dois, os.clock(), math.max(0.15, hit)
	end }
	return body
end

return GuardiaoCorpo
