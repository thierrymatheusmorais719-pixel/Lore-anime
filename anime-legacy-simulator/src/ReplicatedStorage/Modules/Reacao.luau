--!strict
-- Reacao (ModuleScript) — ReplicatedStorage > Modules > Reacao
-- Animações de quem apanha (graus das juntas do R15, feitas à mão): lançado para o alto, caído e levantando. Quem decide é o servidor
-- (módulo Reacoes, atributos Reacao e ReacaoAte); o ReacaoClient anima.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local PoseChao = require(script.Parent:WaitForChild("PoseChao"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))

local Reacao = {}
local V, P, D = Vector3.new, PosePoderes.P, PosePoderes.D
local REST = P(5, 4, V(0, 0, 0), V(0, 0, 0), V(0, 0, 6), 10, V(0, 0, -6), 10)
local LYING = -1.42

-- NO AR: o queixo sobe com o soco, o corpo arqueia e os braços e as pernas ficam para trás; depois boia, mole
local AIR = {
	{ 0.08, D(14, 0, V(16, 0, 0), V(46, 0, 0), V(-20, 0, 24), 12, 0, { root = V(14, 0, 0) }), true },
	{ 0.34, P(10, 14, V(26, 8, 0), V(38, 0, 0), V(54, 0, 58), 22, V(34, 0, -70), 30, { root = V(46, 0, 0), lh = V(26, 0, -10), lk = 34, rh = V(6, 0, 8), rk = 58 }) },
	{ 0.9, P(10, 14, V(20, -8, 0), V(26, 14, 0), V(76, 0, 64), 26, V(60, 0, -52), 34, { root = V(66, 0, 0), lh = V(38, 0, -8), lk = 46, rh = V(18, 0, 10), rk = 30 }) },
	{ 1.6, P(10, 14, V(24, 6, 0), V(34, -10, 0), V(62, 0, 72), 30, V(74, 0, -60), 22, { root = V(56, 0, 0), lh = V(22, 0, -10), lk = 30, rh = V(34, 0, 8), rk = 52 }) },
	{ 2.8, P(10, 14, V(20, -4, 0), V(28, 8, 0), V(74, 0, 62), 24, V(58, 0, -68), 32, { root = V(68, 0, 0), lh = V(34, 0, -8), lk = 44, rh = V(16, 0, 10), rk = 34 }) },
}
-- NO CHÃO: bate de costas, quica, para, apoia a mão e levanta. Tempos de 0 a 1 (fração do tempo caído)
local GROUND = {
	{ 0.06, D(20, 6, V(-4, 0, 0), V(-20, 0, 0), V(84, 0, 56), 16, 0, { root = V(88, 0, 0), up = LYING }), true },
	{ 0.2, P(34, 10, V(-14, 0, 0), V(14, 8, 0), V(50, 0, 70), 34, V(40, 0, -66), 28, { root = V(80, 0, 0), up = LYING + 0.7 }) },
	{ 0.34, P(16, 12, V(0, 0, 0), V(0, 24, 0), V(6, 0, 72), 14, V(8, 0, -54), 26, { root = V(88, 0, 0), up = LYING }), true },
	{ 0.52, P(30, 16, V(-20, 20, 0), V(-12, -10, 0), V(-24, 0, 40), 20, V(40, 0, -30), 40, { root = V(62, 0, 0), up = LYING + 0.25 }) },
	{ 0.74, P(0, 0, V(-24, 16, 0), V(6, -10, 0), V(-6, 0, 22), 16, V(54, 20, 0), 70, { up = -0.66, lh = V(88, 0, -8), lk = 88, rh = V(0, 0, 8), rk = 92 }) },
	{ 1, P(12, 14, V(-8, 6, 0), V(4, -4, 0), V(30, 0, 14), 60, V(46, 0, -12), 72) },
}
Reacao.Keys = { Lancado = AIR, Caido = GROUND }

-- pose no segundo t; `time` = quanto dura (só a queda estica com o tempo)
function Reacao.pose(kind: string, time: number): (t: number) -> BanditPose.Pose
	local down = kind == "Caido"
	local keys = {}
	for i, key in ipairs(if down then GROUND else AIR) do
		local pose: BanditPose.Pose = key[2] :: any
		if down then
			PoseChao.seat(pose, math.abs((pose.Root :: Vector3).X) > 85)
		end
		keys[i] = { At = (key[1] :: number) * (if down then time else 1), Pose = pose, Cut = key[3] == true }
	end
	local pose: BanditPose.Pose = {}
	local stop = keys[#keys].At - 0.0001
	return function(t: number): BanditPose.Pose
		LegiaoPoses.sample(keys, math.min(t, stop), REST, 0.3, pose)
		return pose
	end
end

return Reacao
