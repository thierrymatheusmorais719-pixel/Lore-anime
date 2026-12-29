--!strict
-- GuardiaoGestos (ModuleScript) — ReplicatedStorage > Modules > GuardiaoGestos
-- O movimento do Guardião Esmeralda (Shisui) e do Guardião Rubro (Ituchi), nas mesmas molas do GuardiaoAnima que movem os do Sasuke: o tronco puxa, o ombro segue,
-- o cotovelo dobra e a mão com a arma chega por último e estala. Nada para seco e um golpe emenda no outro.
-- Aqui só se descreve; quem conta é o GuardiaoAnima e quem desenha é o GuardiaoDono.
-- Ângulos em graus: { pitch + ergue o que aponta para a frente, yaw + vira para a esquerda, roll + sobe o lado direito, avanço (Z), altura (Y) }. D = lado direito dele.

local Anima = require(script.Parent:WaitForChild("GuardiaoAnima"))
local key, clip, put, pulse = Anima.key, Anima.clip, Anima.put, Anima.pulse
local sin, abs = math.sin, math.abs

local GuardiaoGestos = {}
GuardiaoGestos.Parent = { -- em que parte cada parte está presa (a de cima vem sempre antes); a que falta fica presa no Corpo
	GuardiaoShisui = { { "Tronco", "Corpo" }, { "Cabeca", "Tronco" }, { "Agulhas", "Tronco" }, { "PortaD", "Tronco" }, { "PortaE", "Tronco" }, { "BracoD", "Tronco" }, { "AnteD", "BracoD" }, { "MaoD", "AnteD" },
		{ "BracoE", "Tronco" }, { "AnteE", "BracoE" }, { "MaoE", "AnteE" }, { "DedosE", "MaoE" } },
	GuardiaoItuchi = { { "Tronco", "Corpo" }, { "Cabeca", "Tronco" }, { "Coroa", "Cabeca" }, { "Nuca", "Cabeca" }, { "BracoD", "Tronco" }, { "AnteD", "BracoD" }, { "MaoD", "AnteD" }, { "SeloD", "BracoD" }, { "Cabaca", "SeloD" },
		{ "BracoE", "Tronco" }, { "AnteE", "BracoE" }, { "Escudo", "AnteE" } },
} :: { [string]: { { string } } }

-- o que os dois têm em comum: respirar com o corpo inteiro, inclinar para onde vão e virar primeiro com a cabeça. Andando os braços NÃO balançam: ficam em guarda
local function alive(s: Anima.State, clock: number, walk: number, calm: number)
	local breath, slow = sin(clock * 1.9), sin(clock * 0.75)
	local ahead, aside, turn = s.speed.Z, s.speed.X, s.turn
	local step = sin(s.stride * 0.6) * walk
	put(s, "Corpo", -5 * ahead, slow * 2 * calm, -3 * aside + step * 1.5, 0, 0)
	put(s, "Tronco", breath * 2.6 * calm - 9 * ahead, slow * 5 * calm - turn * 9, sin(clock * 0.95) * 2 * calm - 6 * aside - step * 2)
	put(s, "Cabeca", -sin(clock * 1.9 - 0.5) * 2.4 * calm + 10 * ahead, sin(clock * 0.5) * 11 * calm + turn * 17, -slow * 3 * calm + step)
end

----------------------------------------------------------------------- ESMERALDA: um lutador solto, de lança em espiral. Balança o peso de um lado para o outro e a mão aberta provoca
local function lancer(s: Anima.State, clock: number, walk: number, calm: number)
	local late, tail, slow = sin(clock * 1.9 - 0.8), sin(clock * 1.9 - 1.5), sin(clock * 0.75)
	local ahead, fall, turn = s.speed.Z, s.speed.Y, s.turn
	alive(s, clock, walk, calm)
	put(s, "BracoD", late * 4 * calm + 10 * walk + 10 * fall, -turn * 9, late * 2.5 * calm + 8 * abs(fall))
	put(s, "AnteD", 6 + tail * 5 * calm + 12 * walk, slow * 5 * calm)
	put(s, "MaoD", -10 + sin(clock * 1.9 - 2) * 7 * calm - 28 * ahead - 6 * walk, sin(clock * 0.95) * 8 * calm, sin(clock * 0.95 - 0.6) * 5 * calm) -- a lança dança na mão e abaixa ao correr
	put(s, "BracoE", 4 - late * 4 * calm + 8 * walk + 10 * fall, -turn * 9, -late * 3 * calm - 8 * abs(fall))
	put(s, "AnteE", 4 - tail * 6 * calm + 10 * walk, sin(clock * 0.95 + 1) * 7 * calm)
	put(s, "MaoE", sin(clock * 1.9 - 2.2) * 9 * calm, 0, sin(clock * 0.95) * 5 * calm)
	put(s, "DedosE", sin(clock * 1.9 - 2.9) * 12 * calm - 20 * pulse(clock, 5, 1.2) * calm)
	if s.leave > 0 then
		put(s, "Tronco", -24 * s.leave)
		put(s, "Cabeca", -22 * s.leave)
		put(s, "BracoD", -14 * s.leave)
		put(s, "MaoD", -50 * s.leave)
	end
end
local DOOR: Anima.Pose = { PortaD = { 0, -57 }, PortaE = { 0, 57 } }
local function doors(pose: Anima.Pose): Anima.Pose
	pose.PortaD, pose.PortaE = DOOR.PortaD, DOOR.PortaE
	return pose
end
GuardiaoGestos.GuardiaoShisui = {
	rest = lancer, soft = 1,
	joints = {
		{ name = "Corpo", freq = 2.2, damp = 0.75, late = 0 }, { name = "Tronco", freq = 2.5, damp = 0.66, late = 0 }, { name = "Cabeca", freq = 3, damp = 0.58, late = 0.03 },
		{ name = "BracoD", freq = 2.6, damp = 0.58, late = 0.02 }, { name = "AnteD", freq = 2.9, damp = 0.5, late = 0.045 }, { name = "MaoD", freq = 3.2, damp = 0.46, late = 0.07 },
		{ name = "BracoE", freq = 2.6, damp = 0.58, late = 0.02 }, { name = "AnteE", freq = 2.9, damp = 0.5, late = 0.045 }, { name = "MaoE", freq = 3.2, damp = 0.46, late = 0.07 }, { name = "DedosE", freq = 3.8, damp = 0.45, late = 0.09 },
		{ name = "PortaD", freq = 2.4, damp = 0.6, late = 0 }, { name = "PortaE", freq = 2.4, damp = 0.6, late = 0.03 },
	},
	-- brota encolhido, com a lança atravessada; gira, abre os braços e aponta a lança para a frente
	enter = clip(0.4, {
		key(0, 1, { Tronco = { -34, -20 }, Cabeca = { -24 }, BracoD = { 34, 30, -14 }, AnteD = { 30, 20 }, MaoD = { -30, 40 }, BracoE = { 30, -34, 14 }, AnteE = { 34, -20 }, DedosE = { -50 } }),
		key(0.55, 0, { Tronco = { -30, -34, -6 }, Cabeca = { -16, 20 }, BracoD = { 24, 34, -14 }, AnteD = { 34, 20 }, MaoD = { -20, 40 }, BracoE = { 36, -40, 14 }, AnteE = { 40, -24 }, DedosE = { -50 } }),
		key(1, 1.8, { Corpo = { 6, 0, 0, 0.2 }, Tronco = { 20, 14, 4 }, Cabeca = { 14, -10 }, BracoD = { 20, -46, 46 }, AnteD = { 26, -14 }, MaoD = { 14, -20 }, BracoE = { 18, 46, -44 }, AnteE = { 24, 18 }, MaoE = { 26 }, DedosE = { 34 } }),
		key(1.7, 0.5, { Corpo = { 7, 0, 0, 0.2 }, Tronco = { 22, 8, 3 }, Cabeca = { 18, 6 }, BracoD = { 24, -50, 48 }, AnteD = { 30, -14 }, MaoD = { 10, -20 }, BracoE = { 22, 48, -46 }, AnteE = { 28, 18 }, MaoE = { 30 }, DedosE = { 30 } }),
		key(2.3, 0, { Corpo = { -5, 0, 0, -0.5 }, Tronco = { -8, 22 }, Cabeca = { 4, -18 }, BracoD = { 44, 6, 8 }, AnteD = { 22 }, MaoD = { -96 }, BracoE = { -14, 12, -10 }, AnteE = { 20 } }), key(3.2, 0, {}),
	}),
	blows = {
		{
			clip(1, { -- estocada: recolhe a lança junto do corpo, torce o tronco e espeta com o corpo inteiro
				key(0.5, 0.6, { Corpo = { 5, -8, 0, 0.7 }, Tronco = { 8, -40, -6 }, Cabeca = { -6, 40 }, BracoD = { -26, -14, 26 }, AnteD = { 66, 8 }, MaoD = { -118, 10 }, BracoE = { 40, -16, -6 }, AnteE = { 18, -10 }, DedosE = { 20 } }),
				key(0.96, 2.2, { Corpo = { -8, 8, 0, -1.7, -0.1 }, Tronco = { -16, 40, 6 }, Cabeca = { 12, -38 }, BracoD = { 74, 14, 4 }, AnteD = { 14, 4 }, MaoD = { -146, 0 }, BracoE = { -30, 20, -22 }, AnteE = { 30, 10 }, DedosE = { -30 } }),
				key(1.35, 0.5, { Corpo = { -9, 10, 0, -1.8, -0.15 }, Tronco = { -18, 46, 7 }, Cabeca = { 14, -44 }, BracoD = { 78, 18, 4 }, AnteD = { 10, 4 }, MaoD = { -146, 0 }, BracoE = { -34, 22, -24 }, AnteE = { 34, 10 }, DedosE = { -34 } }),
				key(2.3, 0, { Corpo = { -2, 2, 0, -0.4 }, Tronco = { -4, 12 }, Cabeca = { 3, -10 }, BracoD = { 14, 4 }, AnteD = { 18 }, MaoD = { -30 } }), key(3.2, 0, {}),
			}, nil, 0.6),
			clip(1, { -- roda a lança por trás da cabeça e varre a frente da direita para a esquerda
				key(0.5, 0.6, { Corpo = { 3, -10, 3, 0.4 }, Tronco = { 6, -46, 8 }, Cabeca = { -4, 44, -4 }, BracoD = { 66, -56, 40 }, AnteD = { 34, -20 }, MaoD = { -30, -30, -20 }, BracoE = { 22, -10, -10 }, AnteE = { 20 } }),
				key(0.98, 1.7, { Corpo = { -6, 8, -3, -1.3, -0.1 }, Tronco = { -14, 34, -6 }, Cabeca = { 10, -30 }, BracoD = { 70, 16, 0 }, AnteD = { 8, 12 }, MaoD = { -150, 20 }, BracoE = { -24, 26, -28 }, AnteE = { 26, 12 } }),
				key(1.35, 0.5, { Corpo = { -6, 14, -4, -1.3, -0.1 }, Tronco = { -14, 52, -8 }, Cabeca = { 10, -46 }, BracoD = { 62, 42, -4 }, AnteD = { 6, 24 }, MaoD = { -140, 40 }, BracoE = { -30, 32, -32 }, AnteE = { 30, 14 } }),
				key(2.4, 0, { Tronco = { -3, 14 }, Cabeca = { 2, -12 }, BracoD = { 18, 12 }, AnteD = { 14 }, MaoD = { -30, 10 } }), key(3.3, 0, {}),
			}, nil, 0.4),
		},
		{
			clip(1, { -- palma aberta: abre o braço e arrasta tudo para dentro
				key(0.48, 0.6, { Corpo = { 4, 8, 0, 0.4 }, Tronco = { 7, 42, 6 }, Cabeca = { -4, -38 }, BracoE = { 34, 46, -36 }, AnteE = { 26, 26 }, MaoE = { 26, 14 }, DedosE = { 34 }, BracoD = { 10, -10, 8 }, AnteD = { 20 } }),
				key(0.96, 2, { Corpo = { -8, -8, 0, -1.5, -0.1 }, Tronco = { -16, -34, -5 }, Cabeca = { 10, 32 }, BracoE = { 40, -26, -4 }, AnteE = { 6, -20 }, MaoE = { 4, -14 }, DedosE = { -34 }, BracoD = { -20, -18, 18 }, AnteD = { 24 }, MaoD = { -20 } }),
				key(1.35, 0.5, { Corpo = { -8, -12, 0, -1.5, -0.15 }, Tronco = { -18, -48, -7 }, Cabeca = { 12, 44 }, BracoE = { 32, -48, 2 }, AnteE = { 10, -34 }, MaoE = { -10, -20 }, DedosE = { -52 }, BracoD = { -24, -20, 20 }, AnteD = { 28 }, MaoD = { -24 } }),
				key(2.3, 0, { Corpo = { -2, -2, 0, -0.3 }, Tronco = { -4, -12 }, Cabeca = { 3, 10 }, BracoE = { 10, -12 }, AnteE = { 10, -8 }, DedosE = { -20 } }), key(3.2, 0, {}),
			}, nil, 0.5),
			clip(1, { -- ergue a mão bem alto e esmaga o chão
				key(0.52, 0.6, { Corpo = { 7, 4, 0, 0.4, 0.1 }, Tronco = { 18, 24, -6 }, Cabeca = { -14, -20 }, BracoE = { 122, 10, -16 }, AnteE = { 36, 6 }, MaoE = { 34 }, DedosE = { 30 }, BracoD = { -8, -14, 10 }, AnteD = { 24 } }),
				key(0.96, 2.4, { Corpo = { -11, -4, 0, -1.5, -0.2 }, Tronco = { -26, -20, 4 }, Cabeca = { 24, 18 }, BracoE = { 60, -8, -4 }, AnteE = { 0 }, MaoE = { -8 }, DedosE = { 26 }, BracoD = { -28, -20, 20 }, AnteD = { 30 } }),
				key(1.5, 0.5, { Corpo = { -12, -5, 0, -1.6, -0.25 }, Tronco = { -30, -22, 4 }, Cabeca = { 26, 20 }, BracoE = { 62, -8, -4 }, AnteE = { 0 }, MaoE = { 0 }, DedosE = { 34 }, BracoD = { -30, -20, 20 }, AnteD = { 32 } }),
				key(2.5, 0, { Corpo = { -2, 0, 0, -0.3 }, Tronco = { -6, -6 }, Cabeca = { 5, 6 }, BracoE = { 12 }, AnteE = { 14 }, DedosE = { -14 } }), key(3.4, 0, {}),
			}, nil, 1.4),
		},
	},
	extra = {
		Dois = clip(1, { -- os dois braços no alto, o corpo arqueado para trás, e tudo desce junto
			key(0.52, 0.6, { Corpo = { 9, 0, 0, 0.5, 0.15 }, Tronco = { 26 }, Cabeca = { -18 }, BracoD = { 112, 6, 14 }, AnteD = { 34 }, MaoD = { -92 }, BracoE = { 122, -6, -14 }, AnteE = { 36 }, MaoE = { 30 }, DedosE = { 30 } }),
			key(0.96, 2.4, { Corpo = { -12, 0, 0, -1.7, -0.2 }, Tronco = { -30 }, Cabeca = { 28 }, BracoD = { 72, 12 }, AnteD = { 14 }, MaoD = { -128 }, BracoE = { 60, -10 }, AnteE = { -2 }, MaoE = { -6 }, DedosE = { 26 } }),
			key(1.6, 0.5, { Corpo = { -13, 0, 0, -1.8, -0.25 }, Tronco = { -34 }, Cabeca = { 30 }, BracoD = { 74, 12 }, AnteD = { 16 }, MaoD = { -122 }, BracoE = { 62, -10 }, AnteE = { -2 }, MaoE = { 0 }, DedosE = { 34 } }),
			key(2.8, 0, { Corpo = { -2, 0, 0, -0.3 }, Tronco = { -7 }, Cabeca = { 6 }, BracoD = { 16 }, AnteD = { 14 }, MaoD = { -30 }, BracoE = { 14 }, AnteE = { 12 } }), key(3.8, 0, {}),
		}, nil, 1.8),
		Portas = clip(0.35, { -- abraça o próprio peito, estufa e as portas se escancaram; os braços voam para trás
			key(0.4, 0, { Corpo = { -5, 0, 0, 0.2 }, Tronco = { -20 }, Cabeca = { -14 }, BracoD = { 24, 34, -8 }, AnteD = { 30, 26 }, MaoD = { -16 }, BracoE = { 26, -34, 8 }, AnteE = { 30, -26 }, DedosE = { -40 } }),
			key(0.8, 0.5, doors({ Corpo = { 5, 0, 0, 0.1 }, Tronco = { 16 }, Cabeca = { 10 }, BracoD = { 6, -48, 44 }, AnteD = { 24, -20 }, MaoD = { 10, -20 }, BracoE = { 8, 46, -42 }, AnteE = { 22, 20 }, MaoE = { 24 }, DedosE = { 30 } })),
			key(1, 1.4, doors({ Corpo = { -5, 0, 0, -0.7 }, Tronco = { 4 }, Cabeca = { 6 }, BracoD = { -4, -56, 50 }, AnteD = { 28, -24 }, MaoD = { 16, -20 }, BracoE = { -2, 54, -48 }, AnteE = { 26, 24 }, MaoE = { 28 }, DedosE = { 34 } })),
			key(1.9, 0.5, doors({ Corpo = { -5, 0, 0, -0.7 }, Tronco = { 6 }, Cabeca = { 8 }, BracoD = { -4, -58, 52 }, AnteD = { 30, -24 }, MaoD = { 16, -20 }, BracoE = { -2, 56, -50 }, AnteE = { 28, 24 }, MaoE = { 28 }, DedosE = { 34 } })), key(3, 0, {}),
		}, nil, 1),
	},
} :: Anima.Rig

----------------------------------------------------------------------- RUBRO: um espadachim calmo. Espada de fogo pronta, o espelho sempre na frente, a cabaça pendurada balança e as chamas da cabeça correm atrás
local function swordsman(s: Anima.State, clock: number, walk: number, calm: number)
	local late, tail, slow = sin(clock * 1.9 - 0.8), sin(clock * 1.9 - 1.5), sin(clock * 0.75)
	local ahead, aside, fall, turn = s.speed.Z, s.speed.X, s.speed.Y, s.turn
	alive(s, clock, walk, calm)
	put(s, "BracoD", late * 3.5 * calm + 6 * walk + 9 * fall, -turn * 8, late * 2.5 * calm + 7 * abs(fall))
	put(s, "AnteD", tail * 4.5 * calm + 5 * walk, slow * 4 * calm)
	put(s, "MaoD", sin(clock * 1.9 - 2) * 6 * calm - 18 * ahead, sin(clock * 0.95) * 6 * calm, sin(clock * 0.95 - 0.6) * 7 * calm)
	put(s, "SeloD", late * -3 * calm + 3 * walk, sin(clock * 0.95 + 1) * 5 * calm)
	put(s, "Cabaca", sin(clock * 1.3) * 7 * calm + 16 * ahead + sin(s.stride * 0.6) * 7 * walk, 0, sin(clock * 1.05) * 8 * calm + 12 * aside + turn * 12) -- pendurada, fica para trás
	put(s, "BracoE", -late * 2.5 * calm + 9 * fall, -turn * 8, -late * 2 * calm - 7 * abs(fall), 0, 0.05 * late * calm)
	put(s, "AnteE", -tail * 3 * calm, slow * 3 * calm)
	put(s, "Escudo", sin(clock * 1.9 - 2) * -3 * calm + 5 * ahead, slow * 4 * calm - turn * 8, sin(clock * 0.95) * 3 * calm, 0, 0.12 + 0.9 * math.max(0, ahead))
	-- as chamas: ondulam sempre e correm atrás da cabeça
	put(s, "Coroa", sin(clock * 3.1) * 4 + 15 * ahead + 8 * fall, sin(clock * 1.7) * 4, sin(clock * 2.3) * 4.5 + 9 * aside + turn * 12, 0, 0.05 * sin(clock * 4.1))
	put(s, "Nuca", sin(clock * 2.7 - 1) * 3 + 8 * ahead, sin(clock * 1.5) * 3 + turn * 6, sin(clock * 2.1 - 0.8) * 3 + 5 * aside)
	if s.leave > 0 then
		put(s, "Tronco", -20 * s.leave)
		put(s, "Cabeca", -20 * s.leave)
		put(s, "MaoD", -40 * s.leave)
		put(s, "Escudo", -14 * s.leave)
	end
end
GuardiaoGestos.GuardiaoItuchi = {
	rest = swordsman, soft = 0.8,
	joints = {
		{ name = "Corpo", freq = 2.1, damp = 0.75, late = 0 }, { name = "Tronco", freq = 2.4, damp = 0.68, late = 0 }, { name = "Cabeca", freq = 2.9, damp = 0.6, late = 0.03 }, { name = "Coroa", freq = 1.7, damp = 0.34, late = 0.1 }, { name = "Nuca", freq = 2, damp = 0.4, late = 0.07 },
		{ name = "BracoD", freq = 2.6, damp = 0.6, late = 0.02 }, { name = "AnteD", freq = 2.9, damp = 0.52, late = 0.045 }, { name = "MaoD", freq = 3.2, damp = 0.48, late = 0.07 }, { name = "SeloD", freq = 2.4, damp = 0.5, late = 0.06 }, { name = "Cabaca", freq = 1.5, damp = 0.24, late = 0.1 },
		{ name = "BracoE", freq = 2.5, damp = 0.62, late = 0.02 }, { name = "AnteE", freq = 2.8, damp = 0.56, late = 0.04 }, { name = "Escudo", freq = 2.7, damp = 0.54, late = 0.06 },
	},
	-- nasce ajoelhado atrás do espelho; abre a guarda num arco e desce a espada em guarda
	enter = clip(0.4, {
		key(0, 1, { Corpo = { -6 }, Tronco = { -26, 14 }, Cabeca = { -26 }, BracoD = { 20, 24, -10 }, AnteD = { 24, 14 }, MaoD = { -40 }, BracoE = { 10, -20, 6 }, AnteE = { 10, -10 }, Escudo = { 0, -10 }, Coroa = { -20 } }),
		key(0.55, 0, { Corpo = { -7, 6 }, Tronco = { -28, 26 }, Cabeca = { -24, -14 }, BracoD = { 10, 30, -10 }, AnteD = { 30, 14 }, MaoD = { -50, 10 }, BracoE = { 14, -24, 6 }, AnteE = { 14, -12 }, Escudo = { 0, -14 }, Coroa = { -14 } }),
		key(1, 1.7, { Corpo = { 5, -4, 0, 0.2 }, Tronco = { 16, -20, 6 }, Cabeca = { 10, 16 }, BracoD = { 50, -30, 40 }, AnteD = { 26, -10 }, MaoD = { -64, 0, -10 }, SeloD = { 20 }, BracoE = { 12, 34, -26 }, AnteE = { 10, 16 }, Escudo = { 4, 20 } }),
		key(1.65, 0.5, { Corpo = { 6, -5, 0, 0.2 }, Tronco = { 18, -26, 6 }, Cabeca = { 14, 22 }, BracoD = { 56, -34, 44 }, AnteD = { 30, -12 }, MaoD = { -70, 0, -12 }, SeloD = { 24 }, BracoE = { 14, 38, -30 }, AnteE = { 12, 18 }, Escudo = { 4, 24 } }),
		key(2.2, 0, { Corpo = { -4, 4, 0, -0.5 }, Tronco = { -10, 20 }, Cabeca = { 6, -16 }, BracoD = { 18, 12 }, AnteD = { -4 }, MaoD = { -78 }, BracoE = { 2, 10, -6 } }), key(3.2, 0, {}),
	}),
	blows = {
		{
			clip(1, { -- corte de cima, em diagonal: a espada cai por trás do ombro e desce rasgando
				key(0.5, 0.6, { Corpo = { 6, -8, 0, 0.5 }, Tronco = { 15, -36, 8 }, Cabeca = { -10, 34 }, BracoD = { 64, -26, 26 }, AnteD = { 40, -8 }, MaoD = { -52, 0, -14 }, SeloD = { 10 }, BracoE = { 8, -14, 0, -0.2 }, Escudo = { 0, -10 } }),
				key(0.96, 2.3, { Corpo = { -8, 8, 0, -1.6, -0.1 }, Tronco = { -20, 32, -6 }, Cabeca = { 16, -28 }, BracoD = { 34, 16, -4 }, AnteD = { -6, 6 }, MaoD = { -98, 6 }, SeloD = { 34 }, Cabaca = { -40 }, BracoE = { -4, 26, -14 }, AnteE = { 0, 12 }, Escudo = { 0, 18 } }),
				key(1.35, 0.5, { Corpo = { -9, 12, 0, -1.7, -0.15 }, Tronco = { -24, 46, -9 }, Cabeca = { 18, -40 }, BracoD = { 26, 32, 2 }, AnteD = { 0, 12 }, MaoD = { -112, 14 }, SeloD = { 38 }, Cabaca = { -44 }, BracoE = { -6, 32, -18 }, AnteE = { 0, 14 }, Escudo = { 0, 22 } }),
				key(2.3, 0, { Corpo = { -2, 2, 0, -0.3 }, Tronco = { -5, 14 }, Cabeca = { 4, -12 }, BracoD = { 4, 8 }, MaoD = { -30, 6 }, BracoE = { 0, 8 } }), key(3.3, 0, {}),
			}, nil, 0.8),
			clip(1, { -- corte deitado: abre o espelho, a lâmina vai longe para o lado e varre a frente
				key(0.5, 0.6, { Corpo = { 2, -12, 2, 0.4 }, Tronco = { 4, -46, 6 }, Cabeca = { -2, 44 }, BracoD = { 30, -48, 30 }, AnteD = { 10, -26 }, MaoD = { -44, -36, -16 }, BracoE = { 4, 10, -8 }, Escudo = { 0, 14 } }),
				key(0.98, 1.7, { Corpo = { -6, 10, -2, -1.4, -0.1 }, Tronco = { -13, 32, -5 }, Cabeca = { 10, -28 }, BracoD = { 30, 12, 6 }, AnteD = { 0, 14 }, MaoD = { -98, 14 }, SeloD = { 24 }, Cabaca = { -30 }, BracoE = { -4, 34, -20 }, AnteE = { 0, 16 }, Escudo = { 0, 24 } }),
				key(1.35, 0.5, { Corpo = { -6, 16, -3, -1.4, -0.1 }, Tronco = { -13, 52, -7 }, Cabeca = { 10, -46 }, BracoD = { 28, 38, 2 }, AnteD = { 0, 26 }, MaoD = { -98, 34 }, SeloD = { 26 }, Cabaca = { -32 }, BracoE = { -6, 40, -24 }, AnteE = { 0, 18 }, Escudo = { 0, 28 } }),
				key(2.4, 0, { Tronco = { -3, 14 }, Cabeca = { 2, -12 }, BracoD = { 6, 10 }, MaoD = { -32, 10 }, BracoE = { 0, 10 } }), key(3.4, 0, {}),
			}, nil, 0.4),
		},
		{
			clip(1, { -- pancada de espelho: recolhe o ombro e empurra com o corpo todo
				key(0.48, 0.6, { Corpo = { 5, 8, 0, 0.7 }, Tronco = { 8, 34, 4 }, Cabeca = { -6, -30 }, BracoE = { -14, 20, -10, 0.4 }, AnteE = { 16, 14 }, Escudo = { -4, 16 }, BracoD = { 10, -10, 10 }, AnteD = { 8 } }),
				key(0.95, 2.2, { Corpo = { -9, -8, 0, -1.9, -0.05 }, Tronco = { -13, -32, -4 }, Cabeca = { 10, 28 }, BracoE = { 26, -10, 4, -0.7 }, AnteE = { 4, 2 }, Escudo = { -12, 22 }, BracoD = { -8, -26, 22 }, AnteD = { 14 }, MaoD = { 10 } }),
				key(1.35, 0.5, { Corpo = { -10, -9, 0, -2, -0.05 }, Tronco = { -14, -38, -5 }, Cabeca = { 11, 34 }, BracoE = { 28, -12, 4, -0.8 }, AnteE = { 4, 2 }, Escudo = { -12, 26 }, BracoD = { -10, -30, 24 }, AnteD = { 16 }, MaoD = { 12 } }),
				key(2.2, 0, { Corpo = { -2, -2, 0, -0.4 }, Tronco = { -3, -10 }, Cabeca = { 3, 9 }, BracoE = { 6 } }), key(3.1, 0, {}),
			}, nil, 1),
			clip(1, { -- varre com a borda do espelho, de dentro para fora
				key(0.48, 0.6, { Corpo = { -4, -8, 0, 0.3, -0.1 }, Tronco = { -10, -38, -5 }, Cabeca = { 6, 34 }, BracoE = { 10, -34, 10 }, AnteE = { 6, -22 }, Escudo = { 0, -26 }, BracoD = { 6, -14, 12 }, AnteD = { 10 } }),
				key(0.96, 1.9, { Corpo = { -4, 8, 0, -1.4, 0 }, Tronco = { -4, 26, 5 }, Cabeca = { 4, -22 }, BracoE = { 24, 12, -10, -0.3 }, AnteE = { 4, 12 }, Escudo = { 0, 14 }, BracoD = { -4, 6, 6 } }),
				key(1.35, 0.5, { Corpo = { -2, 12, 0, -1.3, 0 }, Tronco = { 2, 46, 8 }, Cabeca = { 0, -42 }, BracoE = { 26, 36, -24 }, AnteE = { 6, 24 }, Escudo = { 0, 30 }, BracoD = { -8, 10, 4 } }),
				key(2.3, 0, { Tronco = { 0, 12 }, Cabeca = { 0, -10 }, BracoE = { 4, 10 }, Escudo = { 0, 6 } }), key(3.2, 0, {}),
			}, nil, 0.6),
		},
	},
	extra = {
		Dois = clip(1, { -- espada e espelho no alto, segura, e os dois descem de uma vez
			key(0.54, 0.6, { Corpo = { 8, 0, 0, 0.6, 0.1 }, Tronco = { 22, -10 }, Cabeca = { -16, 8 }, BracoD = { 88, -8, 20 }, AnteD = { 36 }, MaoD = { -76 }, SeloD = { 16 }, BracoE = { 44, 14, -14, 0, 0.6 }, AnteE = { 12, 8 }, Escudo = { -62, 8 } }),
			key(0.96, 2.5, { Corpo = { -12, 0, 0, -1.8, -0.15 }, Tronco = { -28, 8 }, Cabeca = { 26, -6 }, BracoD = { 44, 14 }, AnteD = { -4 }, MaoD = { -98 }, SeloD = { 30 }, Cabaca = { -36 }, BracoE = { 20, 12, -6, -0.4, 0.5 }, AnteE = { 4, 4 }, Escudo = { 4, 4, 0, 0, 1.2 } }),
			key(1.6, 0.5, { Corpo = { -13, 0, 0, -1.9, -0.2 }, Tronco = { -31, 8 }, Cabeca = { 28, -6 }, BracoD = { 40, 14 }, AnteD = { -4 }, MaoD = { -98 }, SeloD = { 34 }, Cabaca = { -40 }, BracoE = { 20, 12, -6, -0.4, 0.5 }, AnteE = { 4, 4 }, Escudo = { 7, 4, 0, 0, 1.3 } }),
			key(2.8, 0, { Corpo = { -2, 0, 0, -0.3 }, Tronco = { -6, 4 }, Cabeca = { 5 }, BracoD = { 10 }, MaoD = { -30 } }), key(3.8, 0, {}),
		}, nil, 1.8),
	},
} :: Anima.Rig

return GuardiaoGestos
