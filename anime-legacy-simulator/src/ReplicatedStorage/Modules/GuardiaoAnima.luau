--!strict
-- GuardiaoAnima (ModuleScript) — ReplicatedStorage > Modules > GuardiaoAnima
-- O movimento dos guardiões da tecla G: os ossos e a armadura. Só conta, sem criar nada; quem desenha é o GuardiaoOsso.
-- Cada junta tem um alvo (respiração + andar + golpe) e chega nele por uma mola: o tronco puxa, o ombro segue, a mão chega por último e passa um pouco do ponto.
-- Por isso nada para seco e um golpe emenda no outro de onde o braço estiver.
-- Ângulos em graus: pitch + levanta o que aponta para a frente, yaw + vira para a esquerda, roll + sobe o lado direito. push e lift nas medidas do modelo.

local GuardiaoAnima = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, clamp, exp = math.rad, math.sin, math.cos, math.clamp, math.exp
local TAU = math.pi * 2
local CHANNELS = 5 -- pitch, yaw, roll, push (Z), lift (Y)

type Pose = { [string]: { number } }
type Key = { at: number, pose: Pose, power: number } -- `at` em frações do tempo da batida (1 = o servidor acerta); power: < 1 chega freando, > 1 chega acelerando, 0 = sai e chega macio
export type Clip = { keys: { Key }, length: number, snap: number, spin: { number }?, quake: number? } -- snap = quanto o golpe endurece as molas (0 a 1); spin = { começo, fim } de uma volta inteira do corpo; quake = tremor na batida
type Joint = { name: string, freq: number, damp: number, late: number, curl: Vector3? } -- freq em Hz; damp < 1 balança; late = atraso em segundos; curl = eixo em que os dedos fecham (o canal 1 gira nele)
export type Rig = { joints: { Joint }, blows: { { Clip } }, enter: Clip, rest: (State, number, number, number) -> () } -- blows[passo][variação]
export type State = {
	rig: Rig, slot: { [string]: number }, x: { number }, v: { number }, goal: { number }, hold: { number }, over: { number }, count: { number }, clip: Clip?, clipAt: number, hit: number,
	pivot: Vector3, drift: Vector3, yaw: number, spin: number, last: Vector3, lastYaw: number, speed: Vector3, turn: number, stride: number, leave: number, whirl: number, base: CFrame, started: boolean,
}

local function heading(at: CFrame): number
	local look = at.LookVector
	return math.atan2(-look.X, -look.Z)
end
local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function key(at: number, power: number, pose: Pose): Key
	return { at = at, power = power, pose = pose }
end
local function clip(snap: number, keys: { Key }, spin: { number }?, quake: number?): Clip
	return { keys = keys, length = keys[#keys].at, snap = snap, spin = spin, quake = quake }
end
-- soma no alvo da junta `name`
local function put(s: State, name: string, pitch: number, yaw: number?, roll: number?, push: number?, lift: number?)
	local o, g = s.slot[name], s.goal
	g[o + 1] += pitch
	g[o + 2] += yaw or 0
	g[o + 3] += roll or 0
	g[o + 4] += push or 0
	g[o + 5] += lift or 0
end
-- um número de -1 a 1 que fica parado e troca de repente, sem repetir igual: o cacoete da fera
local function twitch(c: number, every: number, seed: number): number
	local n = math.floor(c / every)
	local a, b = sin(n * 12.9898 + seed) * 43758.5453, sin((n + 1) * 12.9898 + seed) * 43758.5453
	a, b = (a - math.floor(a)) * 2 - 1, (b - math.floor(b)) * 2 - 1
	return a + (b - a) * smooth((c / every - n - 0.86) / 0.14)
end
-- 0 quase sempre; de tempos em tempos sobe até 1 e volta, durante `long` segundos
local function pulse(c: number, every: number, long: number): number
	local t = c % every
	return if t < long then sin(t / long * math.pi) else 0
end

----------------------------------------------------------------------- OSSOS: uma fera. Curvado, ofegante, cabeça que se torce, anda se puxando pelas mãos
local function wild(s: State, clock: number, walk: number, calm: number)
	local pant, sway = sin(clock * 3.3), sin(clock * 1.1)
	local late = sin(clock * 3.3 - 0.7)
	local rattle = pulse(clock + 2, 6.5, 0.7) * calm * sin(clock * 38) -- os ossos chacoalham
	local cock = twitch(clock, 1.7, 3) * calm
	local ahead, aside, fall, turn = s.speed.Z, s.speed.X, s.speed.Y, s.turn
	local pull = s.stride -- cada braçada puxa o corpo: estica devagar, crava e puxa com força
	local right, left = sin(pull + 0.45 * sin(pull)), -sin(pull + 0.45 * sin(pull))
	local rush = clamp(s.speed.Magnitude, 0, 1)
	put(s, "Corpo", -3 - 9 * ahead, 0, -5 * aside, 0, -0.12 - (0.22 - 0.2 * math.abs(cos(pull))) * walk + 0.05 * pant * calm)
	put(s, "Tronco", -9 + pant * 2.4 * calm - 8 * ahead + rattle * 0.9, sway * 6 * calm + left * 15 * walk - turn * 9, sway * -3 * calm + right * 7 * walk - 6 * aside)
	put(s, "Cabeca", 11 - pant * 1.6 * calm + 14 * ahead - rattle * 1.2, twitch(clock + 0.4, 2.3, 9) * 24 * calm + right * 11 * walk + turn * 16, cock * 17 + rattle * 2 + left * 5 * walk)
	put(s, "Queixo", -5 - 5 * math.max(0, pant) * calm - pulse(clock + 2, 6.5, 0.7) * calm * (9 + 9 * sin(clock * 30)) - 8 * walk * math.max(0, right))
	-- braços soltos dos lados, abertos, prontos para dar o bote
	put(s, "BracoD", 8 + late * 3 * calm + (12 + right * 26) * walk + 12 * fall, -20 + sway * 3 * calm - turn * 10 - right * 12 * walk, 10 + pant * 2.5 * calm + 14 * math.abs(fall) + 6 * walk)
	put(s, "AnteD", 4 + late * 4 * calm + (6 + right * 14) * walk, -36 + sin(clock * 0.9) * 7 * calm + right * 16 * walk, 0)
	put(s, "BracoE", 6 - late * 3 * calm + (20 + left * 27) * walk + 12 * fall, 14 + sway * 3 * calm - turn * 10 + left * 8 * walk, -10 - pant * 2.5 * calm - 14 * math.abs(fall) - 6 * walk)
	put(s, "AnteE", 8 + sin(clock * 1.7 + 1) * 5 * calm + (14 + left * 15) * walk, sin(clock * 0.8 + 2) * 7 * calm, 0)
	for i = 1, 2 do -- a mão abre para alcançar e crava os dedos na puxada; parada, tamborila
		local side, reach, tap = if i == 1 then "D" else "E", if i == 1 then right else left, if i == 1 then 0 else 1.9
		put(s, "Mao" .. side, sin(clock * 1.3 + tap) * 7 * calm - 14 * reach * walk)
		put(s, "Dedos" .. side, 6 + sin(clock * 2.6 + tap) * 12 * calm - 26 * reach * walk - 14 * rush)
		put(s, "Pontas" .. side, 10 + sin(clock * 2.6 + tap - 0.8) * 16 * calm - 30 * reach * walk)
	end
	if s.leave > 0 then -- desmonta: a cabeça cai e os braços despencam
		put(s, "Corpo", -8 * s.leave, 0, 6 * s.leave)
		put(s, "Tronco", -26 * s.leave)
		put(s, "Cabeca", -30 * s.leave, 0, 24 * s.leave)
		put(s, "Queixo", -22 * s.leave)
		put(s, "BracoD", -26 * s.leave, 0, -10 * s.leave)
		put(s, "BracoE", -26 * s.leave, 0, 10 * s.leave)
	end
end
local OPEN_D: Pose = { MaoD = { -24 }, DedosD = { -34 }, PontasD = { -20 } }
local OPEN_E: Pose = { MaoE = { -24 }, DedosE = { -34 }, PontasE = { -20 } }
local HOOK_D: Pose = { MaoD = { 16 }, DedosD = { 26 }, PontasD = { 44 } }
local HOOK_E: Pose = { MaoE = { 16 }, DedosE = { 26 }, PontasE = { 44 } }
local function with(pose: Pose, ...: Pose): Pose
	for _, more in ipairs({ ... }) do
		for name, p in pairs(more) do
			pose[name] = p
		end
	end
	return pose
end
GuardiaoAnima.Ossos = {
	rest = wild,
	joints = {
		{ name = "Corpo", freq = 2.6, damp = 0.8, late = 0 }, { name = "Tronco", freq = 3, damp = 0.7, late = 0 }, { name = "Cabeca", freq = 4.2, damp = 0.55, late = 0.02 }, { name = "Queixo", freq = 6, damp = 0.5, late = 0 }, { name = "Glow", freq = 4, damp = 1, late = 0 },
		{ name = "BracoD", freq = 2.8, damp = 0.55, late = 0.015 }, { name = "AnteD", freq = 3, damp = 0.46, late = 0.035 }, { name = "MaoD", freq = 3.6, damp = 0.45, late = 0.055, curl = V(-0.14, 0.988, 0.068) },
		{ name = "DedosD", freq = 4.2, damp = 0.5, late = 0.07, curl = V(-0.14, 0.988, 0.068) }, { name = "PontasD", freq = 4.6, damp = 0.5, late = 0.085, curl = V(-0.14, 0.988, 0.068) },
		{ name = "BracoE", freq = 2.8, damp = 0.55, late = 0.015 }, { name = "AnteE", freq = 3, damp = 0.44, late = 0.035 }, { name = "MaoE", freq = 3.6, damp = 0.45, late = 0.055, curl = V(-0.965, -0.263, 0.007) },
		{ name = "DedosE", freq = 4.2, damp = 0.5, late = 0.07, curl = V(-0.965, -0.263, 0.007) }, { name = "PontasE", freq = 4.6, damp = 0.5, late = 0.085, curl = V(-0.965, -0.263, 0.007) },
	},
	-- sai do chão puxando o corpo pelas mãos, crava as duas garras e urra
	enter = clip(0.45, {
		key(0, 1, with({ Tronco = { 14 }, Cabeca = { -30 }, BracoD = { 112, -20, 10 }, AnteD = { 34, -34 }, BracoE = { 104, 16, -10 }, AnteE = { 40, 10 } }, OPEN_D, OPEN_E)),
		key(0.5, 0, with({ Corpo = { -6, 0, 5 }, Tronco = { 8, -14, -8 }, Cabeca = { -20, 18, 14 }, BracoD = { 104, -34, 18 }, AnteD = { 26, -40 }, BracoE = { 66, 10, -14 }, AnteE = { 16 } }, OPEN_D, HOOK_E)),
		key(0.98, 1.9, with({ Corpo = { -13, 0, 0, -0.7, -0.4 }, Tronco = { -28 }, Cabeca = { 26 }, Queixo = { -8 }, BracoD = { 42, -10 }, AnteD = { 0, -24 }, BracoE = { 46, 2 }, AnteE = { 4 } }, HOOK_D, HOOK_E)),
		key(1.25, 0.6, with({ Corpo = { -14, 0, 0, -0.75, -0.45 }, Tronco = { -30 }, Cabeca = { 22 }, Queixo = { -4 }, BracoD = { 40, -10 }, AnteD = { 0, -24 }, BracoE = { 45, 2 }, AnteE = { 4 } }, HOOK_D, HOOK_E)),
		key(1.75, 0, with({ Corpo = { 12, 0, 0, 0.3, 0.3 }, Tronco = { 26 }, Cabeca = { -32, 6, 6 }, Queixo = { -34 }, BracoD = { 14, -52, 40 }, AnteD = { 14, -44 }, BracoE = { 14, 50, -40 }, AnteE = { 26, 16 } }, OPEN_D, OPEN_E)),
		key(2.35, 0, with({ Corpo = { 11, 0, 0, 0.3, 0.3 }, Tronco = { 24 }, Cabeca = { -28, -10, -8 }, Queixo = { -30 }, BracoD = { 18, -54, 42 }, AnteD = { 18, -46 }, BracoE = { 18, 52, -42 }, AnteE = { 30, 16 } }, OPEN_D, OPEN_E)),
		key(3.2, 0, {}),
	}),
	blows = {
		{
			clip(1, { -- rasga de cima para baixo, atravessando
				key(0.42, 0.6, with({ Corpo = { 7, 0, 0, 0.35, 0.15 }, Tronco = { 18, -24, -12 }, Cabeca = { -16, 20, -10 }, Queixo = { -8 }, BracoD = { 98, -26, 24 }, AnteD = { 26, -24 }, BracoE = { -14, 14, -16 }, AnteE = { 10 } }, OPEN_D)),
				key(0.95, 2, with({ Corpo = { -8, 0, 0, -1, -0.2 }, Tronco = { -18, 32, 8 }, Cabeca = { 16, -22, 8 }, Queixo = { -22 }, BracoD = { 34, 10 }, AnteD = { -10 }, BracoE = { -34, 20, -22 }, AnteE = { 16 } }, HOOK_D)),
				key(1.3, 0.5, with({ Corpo = { -9, 0, 0, -1.05, -0.3 }, Tronco = { -24, 44, 12 }, Cabeca = { 20, -32, 10 }, Queixo = { -16 }, BracoD = { 8, 34, -6 }, AnteD = { -4, 20 }, BracoE = { -38, 24, -26 }, AnteE = { 18 } }, HOOK_D)),
				key(2.1, 0, { Corpo = { -2, 0, 0, -0.3 }, Tronco = { -6, 14, 4 }, Cabeca = { 4, -10 }, BracoD = { 2, 10 }, DedosD = { 14 }, PontasD = { 20 } }), key(3, 0, {}),
			}),
			clip(1, { -- as duas mãos juntas, de cima, como um martelo
				key(0.5, 0.6, with({ Corpo = { 11, 0, 0, 0.5, 0.45 }, Tronco = { 24 }, Cabeca = { -24 }, Queixo = { -28 }, BracoD = { 104, 0, 10 }, AnteD = { 30, -10 }, BracoE = { 104, -4, -10 }, AnteE = { 36, -6 } }, HOOK_D, HOOK_E)),
				key(0.96, 2.4, with({ Corpo = { -13, 0, 0, -1.1, -0.25 }, Tronco = { -26 }, Cabeca = { 26 }, Queixo = { -6 }, BracoD = { 46, 6 }, AnteD = { 2, 6 }, BracoE = { 48, -10 }, AnteE = { 6, -8 } }, HOOK_D, HOOK_E)),
				key(1.5, 0.5, with({ Corpo = { -14, 0, 0, -1.15, -0.28 }, Tronco = { -29 }, Cabeca = { 20 }, Queixo = { -14 }, BracoD = { 44, 6 }, AnteD = { 2, 6 }, BracoE = { 47, -10 }, AnteE = { 6, -8 } }, HOOK_D, HOOK_E)),
				key(2.3, 0, { Corpo = { -3, 0, 0, -0.3 }, Tronco = { -8 }, Cabeca = { 4 }, BracoD = { 8 }, BracoE = { 8 } }), key(3.2, 0, {}),
			}),
		},
		{
			clip(1, { -- garra de osso, de baixo para cima
				key(0.4, 0.6, with({ Corpo = { -6, 0, 5, 0.15, -0.35 }, Tronco = { -14, 28, 12 }, Cabeca = { 14, -20, 12 }, BracoE = { -30, 34, -24 }, AnteE = { -14, 20 }, BracoD = { 8, -14, 10 }, AnteD = { 0, -10 } }, OPEN_E)),
				key(0.95, 1.9, with({ Corpo = { 3, 0, -4, -0.95, 0.3 }, Tronco = { 6, -34, -12 }, Cabeca = { -8, 24, -10 }, Queixo = { -26 }, BracoE = { 62, -22, -8 }, AnteE = { 10, -18 }, BracoD = { -24, -20, 16 } }, HOOK_E)),
				key(1.3, 0.5, with({ Corpo = { 6, 0, -6, -0.8, 0.45 }, Tronco = { 15, -44, -18 }, Cabeca = { -14, 34, -12 }, Queixo = { -18 }, BracoE = { 98, -34, 0 }, AnteE = { 26, -20 }, BracoD = { -28, -24, 18 } }, HOOK_E)),
				key(2.1, 0, { Corpo = { 1, 0, 0, -0.2 }, Tronco = { 4, -14, -5 }, Cabeca = { -4, 10 }, BracoE = { 26, -6 }, DedosE = { 14 }, PontasE = { 20 } }), key(3, 0, {}),
			}),
			clip(1, { -- agarra com as duas mãos e morde, sacudindo a cabeça
				key(0.45, 0.6, with({ Corpo = { 13, 0, 0, 0.8, -0.15 }, Tronco = { 12 }, Cabeca = { -30, 0, 12 }, Queixo = { -14 }, BracoD = { 24, -50, 34 }, AnteD = { 10, -30 }, BracoE = { 24, 48, -34 }, AnteE = { 18, 18 } }, OPEN_D, OPEN_E)),
				key(0.78, 1.6, with({ Corpo = { -6, 0, 0, -1, 0 }, Tronco = { -10 }, Cabeca = { -16, 0, 6 }, Queixo = { -40 }, BracoD = { 48, -30, 14 }, AnteD = { 0, -10 }, BracoE = { 46, 24, -14 }, AnteE = { 0, 6 } }, OPEN_D, OPEN_E)),
				key(0.98, 1.2, with({ Corpo = { -14, 0, 0, -1.8, -0.1 }, Tronco = { -20 }, Cabeca = { 4 }, Queixo = { 6 }, BracoD = { 52, 14 }, AnteD = { 0, 10 }, BracoE = { 44, -18 }, AnteE = { -6, -14 } }, HOOK_D, HOOK_E)),
				key(1.25, 0, with({ Corpo = { -14, 4, 0, -1.8, -0.1 }, Tronco = { -21, 10 }, Cabeca = { 8, 18, 20 }, Queixo = { 6 }, BracoD = { 48, 16 }, AnteD = { 0, 10 }, BracoE = { 42, -16 }, AnteE = { -6, -14 } }, HOOK_D, HOOK_E)),
				key(1.55, 0, with({ Corpo = { -12, -4, 0, -1.5, -0.1 }, Tronco = { -18, -10 }, Cabeca = { 6, -18, -20 }, Queixo = { 5 }, BracoD = { 38, 14 }, AnteD = { -4, 8 }, BracoE = { 38, -14 }, AnteE = { -4, -12 } }, HOOK_D, HOOK_E)),
				key(2.4, 0, { Corpo = { 3, 0, 0, 0.1 }, Tronco = { 4 }, Cabeca = { -12, 0, 6 }, Queixo = { -20 } }), key(3.3, 0, {}),
			}),
		},
	},
} :: Rig

----------------------------------------------------------------------- ARMADURA: um campeão. Ginga atrás do escudo, provoca batendo o punho nele, avança pesado, sem nunca sair do chão, e luta com o corpo todo
local function proud(s: State, clock: number, walk: number, calm: number)
	local breath, late, slow = sin(clock * 1.9), sin(clock * 1.9 - 0.9), sin(clock * 0.7)
	local ahead, aside, fall, turn = s.speed.Z, s.speed.X, s.speed.Y, s.turn
	local tread = s.stride * 0.66
	local step, hop = sin(tread), math.abs(sin(tread)) -- cada passada é um tranco pesado, sempre rente ao chão
	local thud = (1 - hop) ^ 3
	-- andando, os braços balançam trocados: um vai à frente enquanto o outro volta, e a ponta chega um pouco depois
	local swing, lag = step * walk, sin(tread - 0.6) * walk
	local front, rear = math.max(lag, 0), math.max(-lag, 0)
	local gaze = clamp((sin(clock * 0.45) + 0.5 * sin(clock * 0.27 + 1.7)) * 1.6, -1, 1)
	-- a cada 6 s provoca: puxa o punho e bate duas vezes no escudo; o escudo e o corpo sentem
	local t = (clock + 2.5) % 6
	local taunt = smooth(t / 0.35) * (1 - smooth((t - 1.7) / 0.5)) * calm
	local knock, shock = 0, 0
	for i = 0, 1 do
		local u = t - 0.62 - i * 0.48
		knock += smooth((u + 0.16) / 0.12) * (1 - smooth((u - 0.03) / 0.22))
		shock += if u > 0 and u < 0.45 then exp(-u * 9) * cos(u * 34) else 0
	end
	knock *= taunt
	shock *= taunt
	local flare = pulse(clock, 6, 2) * calm -- ergue o fogo negro e o faz crescer
	local guard = (1 - taunt) * calm
	put(s, "Corpo", -11 * ahead - 5 * thud * walk, slow * 3 * guard, -6 * aside + step * 7 * walk, 0.12 * shock, (breath * 0.1 + slow * slow * 0.12) * calm + -0.35 * thud * walk)
	put(s, "Tronco", breath * 3.4 * calm - 5 * ahead + 5 * shock - 5 * thud * walk, gaze * 6 * guard + slow * 5 * guard + 2 * walk + 14 * swing + 20 * taunt + 7 * knock - turn * 8, slow * 4 * guard - 5 * aside - step * 4 * walk + turn * 4)
	put(s, "Cabeca", -3 - breath * 2.2 * calm + 12 * ahead - 9 * taunt + 7 * shock + 4 * thud * walk, gaze * 14 * guard - 2 * walk - 12 * swing - 14 * taunt + turn * 13, -slow * 4 * guard - 5 * taunt - step * 3 * walk)
	put(s, "BracoD", late * 3 * calm + 24 * flare + 16 * taunt - 6 * walk + 40 * swing + 12 * fall, 5 * flare - 26 * taunt + 74 * knock + 10 * front - turn * 10, late * 2.4 * calm + 14 * taunt - 12 * knock + 12 * math.abs(fall) + 5 * walk)
	put(s, "AnteD", late * 2.4 * calm + 18 * flare + 12 * taunt + 34 * front - 6 * rear, 8 * flare - 12 * taunt + 44 * knock - turn * 8)
	put(s, "Mao", late * 6 * calm + 10 * flare + 14 * taunt + 14 * lag)
	put(s, "Dedos", sin(clock * 1.3) * 10 * guard - 22 * flare + 34 * taunt + 22 * front - 10 * rear)
	put(s, "Pontas", sin(clock * 1.3 - 0.7) * 12 * guard - 18 * flare + 46 * taunt + 26 * front - 8 * rear)
	put(s, "Fogo", sin(clock * 7.1) * 6 - 24 * ahead, 0, cos(clock * 6.3) * 6 + 14 * aside + turn * 14, 0.15 * walk, 0.07 * sin(clock * 4.7) + 0.25 * flare)
	-- o braço do escudo balança do outro lado; o punho compensa para a placa ficar em pé
	put(s, "BracoE", late * 2.6 * calm + 6 * walk - 32 * swing + 8 * taunt + 12 * fall + 6 * shock, 8 * swing - 12 * taunt - 5 * shock - turn * 9, -late * 2 * calm - 10 * math.abs(fall))
	put(s, "Escudo", late * 2.2 * calm + 5 * ahead + 20 * lag - 9 * shock, slow * 5 * guard + 8 * lag - 12 * taunt - 8 * shock - turn * 10, slow * 2 * guard - 4 * swing, 0.12 * shock)
	if s.leave > 0 then -- baixa a cabeça e recolhe o escudo, em guarda, enquanto afunda
		put(s, "Tronco", -12 * s.leave)
		put(s, "Cabeca", 18 * s.leave)
		put(s, "BracoD", 10 * s.leave, 26 * s.leave)
		put(s, "BracoE", 6 * s.leave, -16 * s.leave)
		put(s, "Dedos", 30 * s.leave)
		put(s, "Pontas", 34 * s.leave)
	end
end
local SPREAD: Pose = { Mao = { -14 }, Dedos = { -34 }, Pontas = { -30 } }
local CRUSH: Pose = { Mao = { 16 }, Dedos = { 30 }, Pontas = { 46 }, Fogo = { 0, 0, 0, 0.1, -0.1 } }
GuardiaoAnima.Armadura = {
	rest = proud,
	joints = {
		{ name = "Corpo", freq = 2.2, damp = 0.72, late = 0 }, { name = "Tronco", freq = 2.4, damp = 0.68, late = 0 }, { name = "Cabeca", freq = 2.8, damp = 0.62, late = 0.02 }, { name = "Glow", freq = 4, damp = 1, late = 0 }, { name = "BracoD", freq = 2.6, damp = 0.62, late = 0.02 },
		{ name = "AnteD", freq = 2.8, damp = 0.55, late = 0.04 }, { name = "Mao", freq = 3.2, damp = 0.5, late = 0.06 }, { name = "Dedos", freq = 4, damp = 0.5, late = 0.07 }, { name = "Pontas", freq = 4.2, damp = 0.5, late = 0.08 }, { name = "Fogo", freq = 3.2, damp = 0.32, late = 0.08 },
		{ name = "BracoE", freq = 2.4, damp = 0.66, late = 0.015 }, { name = "Escudo", freq = 2.5, damp = 0.58, late = 0.035 },
	},
	-- encolhe, cresce do chão com o punho em chamas para o céu, crava o escudo e abre o peito num urro
	enter = clip(0.6, {
		key(0, 1, with({ Corpo = { -8, 0, 0, 0, -0.8 }, Tronco = { -24, -14 }, Cabeca = { 30 }, BracoD = { 10, 40 }, AnteD = { 16, 24 }, BracoE = { 6, -26, 0, -0.2 }, Escudo = { 4, -18, 0, -0.4 } }, CRUSH)),
		key(0.3, 0, with({ Corpo = { -10, -14, 0, 0, -1 }, Tronco = { -28, -22 }, Cabeca = { 34, 10 }, BracoD = { -10, 30 }, AnteD = { 6, 24 }, BracoE = { 6, -30, 0, -0.2 }, Escudo = { 4, -20, 0, -0.4 } }, CRUSH)),
		key(0.68, 0.5, with({ Corpo = { 9, 10, 5, 0.3, 0 }, Tronco = { 16, 22, 8 }, Cabeca = { -24, -12 }, BracoD = { 108, -6, 14, 0, 0.2 }, AnteD = { 26 }, BracoE = { -10, 24, -20 }, Escudo = { -10, 16 } }, CRUSH)),
		key(0.98, 2.6, with({ Corpo = { -9, 0, 0, 0.5, -0.35 }, Tronco = { -20, -8 }, Cabeca = { 22 }, BracoD = { 8, 10, 0, -0.5 }, AnteD = { 4, 10 }, BracoE = { 10, 4, 0, -0.5 }, Escudo = { 26, 4, 0, -0.7, 0.3 } }, CRUSH)),
		key(1.35, 0.5, with({ Corpo = { -10, 0, 0, 0.5, -0.4 }, Tronco = { -22, -8 }, Cabeca = { 14 }, BracoD = { 8, 10, 0, -0.5 }, AnteD = { 4, 10 }, BracoE = { 10, 4, 0, -0.5 }, Escudo = { 26, 4, 0, -0.7, 0.3 } }, CRUSH)),
		key(1.75, 0, with({ Corpo = { 10, 0, 0, 0.3, 0 }, Tronco = { 20, 4 }, Cabeca = { -28, 8 }, BracoD = { 34, -56, 44 }, AnteD = { 22, -24 }, BracoE = { 26, 44, -26 }, Escudo = { 0, 24 } }, SPREAD)),
		key(2.3, 0, with({ Corpo = { 11, 0, 0, 0.3, 0 }, Tronco = { 22, -4 }, Cabeca = { -30, -8 }, BracoD = { 38, -58, 46 }, AnteD = { 24, -26 }, BracoE = { 28, 46, -28 }, Escudo = { 0, 24 } }, SPREAD)),
		key(3, 0, {}),
	}, nil, 1.6),
	blows = {
		{
			clip(1, { -- avança e arremessa o fogo negro, por baixo, com o corpo inteiro
				key(0.45, 0.6, with({ Corpo = { 6, -14, -6, 0.9, -0.2 }, Tronco = { 8, -40, -10 }, Cabeca = { -6, 40 }, BracoD = { -44, -34, 20, 0.45 }, AnteD = { -14 }, BracoE = { 16, 10 }, Escudo = { 4, 14 } }, CRUSH)),
				key(0.94, 2.2, with({ Corpo = { -13, 10, 5, -2.3, 0 }, Tronco = { -16, 42, 9 }, Cabeca = { 14, -40 }, BracoD = { 36, -10, 0, -1 }, AnteD = { 20, -8 }, BracoE = { -30, 32, -18 }, Escudo = { -10, 18 }, Fogo = { 10, 0, 0, -1.2, 0.5 } }, { Mao = { 26 }, Dedos = { -38 }, Pontas = { -34 } })),
				key(1.4, 0.5, with({ Corpo = { -10, 14, 7, -2.4, 0 }, Tronco = { -10, 50, 12 }, Cabeca = { 8, -46 }, BracoD = { 66, -14, 4, -0.8 }, AnteD = { 30, -8 }, BracoE = { -34, 36, -20 }, Escudo = { -12, 20 } }, { Mao = { 20 }, Dedos = { -34 }, Pontas = { -30 } })),
				key(2.35, 0, { Corpo = { -2, 0, 0, -0.6 }, Tronco = { -2, 12 }, Cabeca = { 0, -10 }, BracoD = { 16 }, AnteD = { 6 } }), key(3.3, 0, {}),
			}, nil, 0.8),
			clip(1, { -- agacha e sobe num gancho com o tronco inteiro, preso ao chão
				key(0.42, 0.6, with({ Corpo = { -8, -12, -6, 0.3, -0.75 }, Tronco = { -16, -34, -8 }, Cabeca = { 16, 32 }, BracoD = { -36, -30, 20, 0.2 }, AnteD = { -10, -10 }, BracoE = { 14, 12 }, Escudo = { 6, 12 } }, CRUSH)),
				key(0.94, 1.9, with({ Corpo = { 7, 14, 8, -1.7, 0 }, Tronco = { 10, 40, 10 }, Cabeca = { -14, -34 }, BracoD = { 76, 6, 2, -0.4 }, AnteD = { 30, 10 }, BracoE = { -28, 34, -20 }, Escudo = { -8, 20 } }, CRUSH)),
				key(1.5, 0.45, with({ Corpo = { 12, 24, 10, -1.3, 0 }, Tronco = { 18, 48, 14 }, Cabeca = { -24, -40 }, BracoD = { 118, 6, 6 }, AnteD = { 34, 6 }, BracoE = { -34, 38, -22 }, Escudo = { -10, 22 } }, CRUSH)),
				key(2.35, 2, { Corpo = { -5, 0, 0, -0.3, -0.35 }, Tronco = { -8, 8 }, Cabeca = { 6 }, BracoD = { 10 }, Dedos = { 14 }, Pontas = { 20 } }), key(3.3, 0, {}),
			}, nil, 0.7),
		},
		{
			clip(1, { -- volta inteira sobre si mesmo e a pancada do escudo na ponta do giro
				key(0.35, 0.6, with({ Corpo = { 0, -26, 6, 0.4, -0.45 }, Tronco = { -8, -32, 6 }, Cabeca = { 4, 40 }, BracoE = { 6, -18, 6 }, Escudo = { 4, -12 }, BracoD = { 14, -30, 26 }, AnteD = { 10, -10 } }, SPREAD)),
				key(0.96, 1.4, with({ Corpo = { -8, 0, -9, -2, 0 }, Tronco = { -10, 16, -7 }, Cabeca = { 9, -10 }, BracoE = { 26, 16, -14, -0.5 }, Escudo = { 8, 6, 0, -1 }, BracoD = { -18, -50, 40 }, AnteD = { -6, -20 } }, SPREAD)),
				key(1.45, 0.5, with({ Corpo = { -9, 22, -11, -2.1, 0 }, Tronco = { -12, 34, -9 }, Cabeca = { 10, -34 }, BracoE = { 28, 26, -18, -0.5 }, Escudo = { 8, 4, 0, -1 }, BracoD = { -22, -40, 34 }, AnteD = { -6, -14 } }, SPREAD)),
				key(2.4, 0, { Corpo = { -2, 4, 0, -0.5 }, Tronco = { -3, 8 }, Cabeca = { 2, -6 }, BracoE = { 6, 4 } }), key(3.4, 0, {}),
			}, { 0.3, 1.05 }, 1),
			clip(1, { -- ergue o escudo e o punho bem alto e desaba com os dois juntos
				key(0.56, 0.5, with({ Corpo = { 14, 0, 0, 0.5, 0 }, Tronco = { 20, 0, 0 }, Cabeca = { -26 }, BracoE = { 60, -4, -12, 0, 0.4 }, Escudo = { -50, 0, 0, 0, 1 }, BracoD = { 112, -6, 14, 0, 0.2 }, AnteD = { 30 } }, CRUSH)),
				key(0.96, 2.6, with({ Corpo = { -18, 0, 0, -2.6, -0.45 }, Tronco = { -22 }, Cabeca = { 26 }, BracoE = { 10, 4, 0, -0.55, 0.1 }, Escudo = { 32, 4, 0, -0.8, 0.4 }, BracoD = { 18, 10, 0, -0.8 }, AnteD = { 6, 10 } }, CRUSH)),
				key(1.75, 0.5, with({ Corpo = { -19, 0, 0, -2.6, -0.5 }, Tronco = { -24 }, Cabeca = { 14 }, BracoE = { 10, 4, 0, -0.55, 0.1 }, Escudo = { 34, 4, 0, -0.8, 0.4 }, BracoD = { 18, 10, 0, -0.8 }, AnteD = { 6, 10 } }, CRUSH)),
				key(2.7, 0, { Corpo = { 3, 0, 0, -0.3, 0 }, Tronco = { 5 }, Cabeca = { -8 }, BracoE = { 8 }, BracoD = { 8, -10, 10 } }), key(3.6, 0, {}),
			}, nil, 1.8),
		},
	},
} :: Rig

function GuardiaoAnima.new(rig: Rig, at: CFrame, back: number): State
	local n = #rig.joints * CHANNELS
	local pivot = (at * CF(0, 0, -back)).Position
	local yaw = heading(at)
	local slot = {}
	for j, joint in ipairs(rig.joints) do
		slot[joint.name] = (j - 1) * CHANNELS
	end
	return { rig = rig, slot = slot, x = table.create(n, 0), v = table.create(n, 0), goal = table.create(n, 0), hold = table.create(n, 0), over = table.create(n, 0), count = { 0, 0 }, clip = nil, clipAt = -9, hit = 0.3,
		pivot = pivot, drift = Vector3.zero, yaw = yaw, spin = 0, last = pivot, lastYaw = yaw, speed = Vector3.zero, turn = 0, stride = 0, leave = 0, whirl = 0, base = at, started = false }
end

local function begin(s: State, clip: Clip, clock: number, hit: number)
	s.clip, s.clipAt, s.hit = clip, clock, hit
	table.move(s.over, 1, #s.over, 1, s.hold) -- emenda: o movimento novo sai de onde o anterior estava
end
-- a chegada; `blow` = segundos até ele bater no chão
function GuardiaoAnima.enter(s: State, clock: number, blow: number)
	begin(s, s.rig.enter, clock, blow)
	for name, p in pairs(s.rig.enter.keys[1].pose) do -- já nasce encolhido
		for i = 1, CHANNELS do
			s.x[s.slot[name] + i], s.hold[s.slot[name] + i] = p[i] or 0, p[i] or 0
		end
	end
end
-- um golpe; cada passo alterna entre os dois jeitos dele, então a sequência tem quatro
-- devolve qual dos quatro saiu: 1 e 3 são do braço direito, 2 e 4 do esquerdo
function GuardiaoAnima.strike(s: State, step: number, clock: number, hit: number): number
	local kinds = s.rig.blows[step]
	s.count[step] += 1
	local kind = (s.count[step] - 1) % #kinds
	begin(s, kinds[kind + 1], clock, hit)
	return kind * 2 + step
end

-- um tranco: o corpo cede para trás e volta sozinho pela mola
function GuardiaoAnima.jolt(s: State, power: number)
	local side = if s.stride % 2 < 1 then 1 else -1
	local soft = if s.rig == GuardiaoAnima.Ossos then 1.5 else 0.7 -- os ossos voam para trás; a armadura mal se mexe
	local v, slot = s.v, s.slot
	v[slot.Corpo + 1] += 60 * power * soft
	v[slot.Corpo + 4] += 5 * power * soft
	v[slot.Tronco + 1] += 110 * power * soft
	v[slot.Tronco + 2] += 70 * power * soft * side
	v[slot.Cabeca + 1] += 190 * power * soft
	v[slot.Cabeca + 3] += 120 * power * soft * side
	v[slot.BracoD + 1] -= 90 * power * soft
	v[slot.BracoE + 1] -= 90 * power * soft
end

local function sample(keys: { Key }, u: number, name: string, i: number, from: number): number
	local before = 0
	for _, k in ipairs(keys) do
		local p = k.pose[name]
		local value = p and p[i] or 0
		if u < k.at then
			local t = clamp((u - before) / (k.at - before), 0, 1)
			t = if k.power == 0 then smooth(t) elseif k.power < 1 then 1 - (1 - t) ^ (1 / k.power) else t ^ k.power
			return from + (value - from) * t
		end
		before, from = k.at, value
	end
	return from
end

-- anda a animação `dt` segundos. `at` = onde ele deveria estar agora; `back` = a distância até quem chama (ele gira em volta do dono, não de si mesmo).
-- `leave` de 0 a 1 = quanto ele já está saindo; `k` = tamanho do modelo
function GuardiaoAnima.step(s: State, dt: number, at: CFrame, back: number, clock: number, leave: number, k: number)
	s.leave = leave
	dt = clamp(dt, 1 / 240, 0.1)
	local pivot = (at * CF(0, 0, -back)).Position
	local yaw = heading(at)
	if not s.started or (pivot - s.last).Magnitude > 30 then -- nasceu agora ou foi teleportado: sem arrastar o corpo pelo mapa
		s.started, s.pivot, s.drift, s.yaw, s.spin, s.last, s.lastYaw = true, pivot, Vector3.zero, yaw, 0, pivot, yaw
	end
	local since = clock - s.clipAt
	local u = since / s.hit
	local move = s.clip
	local busy = if move and u < move.length then 1 - smooth((u - move.length * 0.55) / (move.length * 0.45)) else 0
	-- quanto o dono anda e vira, em proporção
	local blend = 1 - exp(-dt * 9)
	local moved = ANG(0, yaw, 0):VectorToObjectSpace((pivot - s.last) / dt)
	s.speed = s.speed:Lerp(V(clamp(moved.X / 22, -1, 1), clamp(-moved.Y / 40, -1, 1), clamp(-moved.Z / 22, -1, 1)), blend)
	local flat = V(s.speed.X, 0, s.speed.Z).Magnitude
	s.turn += (clamp(((yaw - s.lastYaw + math.pi) % TAU - math.pi) / dt / 6, -1, 1) - s.turn) * blend
	s.last, s.lastYaw = pivot, yaw
	local walk = clamp(flat * 1.5, 0, 1) * (1 - busy)
	s.stride += dt * (4 + 6 * flat) * (if walk > 0.03 then 1 else 0)
	local calm = (1 - 0.75 * walk) * (1 - 0.8 * busy)
	local joints, goal, over, x, v = s.rig.joints, s.goal, s.over, s.x, s.v
	for i = 1, #x do
		goal[i] = 0
	end
	s.rig.rest(s, clock, walk, calm)
	for i = 1, #x do -- durante o golpe a pose de repouso sai da frente
		goal[i] *= 1 - 0.7 * busy
	end
	if move and u < move.length then
		for j, joint in ipairs(joints) do
			local o = (j - 1) * CHANNELS
			for i = 1, CHANNELS do
				over[o + i] = sample(move.keys, (since - joint.late) / s.hit, joint.name, i, s.hold[o + i])
				goal[o + i] += over[o + i]
			end
		end
	else
		for i = 1, #x do
			over[i] = 0
		end
	end
	-- a volta inteira vai por fora das molas: começa e acaba no mesmo lugar
	s.whirl = if move and move.spin then TAU * smooth((u - move.spin[1]) / (move.spin[2] - move.spin[1])) else 0
	if move and move.quake and u > 1 and u < 2.2 then -- na batida o corpo todo treme um instante
		local force = move.quake * exp(-(u - 1) * 5)
		local o = s.slot.Corpo
		goal[o + 3] += force * 3 * sin(clock * 95)
		goal[o + 5] += force * 0.12 * cos(clock * 110)
	end
	-- o golpe endurece as molas para a mão chegar na hora; depois elas afrouxam e o corpo balança até parar
	local snap = if move and u < 1.4 then move.snap else busy * 0.4
	local n = math.ceil(dt * 100)
	local h = dt / n
	for _ = 1, n do
		for j, joint in ipairs(joints) do
			local w = TAU * (joint.freq + (11 - joint.freq) * snap)
			local d = joint.damp + (0.9 - joint.damp) * snap
			local o = (j - 1) * CHANNELS
			for c = o + 1, o + CHANNELS do
				v[c] += ((goal[c] - x[c]) * w * w - 2 * d * w * v[c]) * h
				x[c] += v[c] * h
			end
		end
		-- o corpo inteiro vai atrás do dono: chega um pouco depois e assenta
		local wp = TAU * 3.4
		s.drift += ((pivot - s.pivot) * wp * wp - s.drift * 2 * 0.85 * wp) * h
		s.pivot += s.drift * h
		local wy = TAU * (2.6 + 5 * snap)
		s.spin += (((yaw - s.yaw + math.pi) % TAU - math.pi) * wy * wy - s.spin * 2 * 0.8 * wy) * h
		s.yaw += s.spin * h
	end
	local gap = s.pivot - pivot -- nunca longe a ponto de o dono sair de dentro da guarda
	local most = 0.75 * k
	if gap.Magnitude > most then
		s.pivot = pivot + gap.Unit * most
	end
	local off = (s.yaw - yaw + math.pi) % TAU - math.pi
	s.yaw = yaw + clamp(off, -0.6, 0.6)
	s.base = CF(s.pivot) * ANG(0, s.yaw, 0) * CF(0, 0, back)
end

-- o giro da junta `name` agora
function GuardiaoAnima.pose(s: State, name: string, k: number): CFrame
	local o, x = s.slot[name], s.x
	local curl = s.rig.joints[o / CHANNELS + 1].curl
	if curl then
		return CFrame.fromAxisAngle(curl, rad(x[o + 1]))
	end
	local whirl = if name == "Corpo" then ANG(0, s.whirl, 0) else CFrame.identity
	return CF(0, x[o + 5] * k, x[o + 4] * k) * whirl * ANG(rad(x[o + 1]), rad(x[o + 2]), rad(x[o + 3]))
end

return GuardiaoAnima
