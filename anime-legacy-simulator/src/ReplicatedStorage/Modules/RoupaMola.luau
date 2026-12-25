--!strict
-- RoupaMola (ModuleScript) — ReplicatedStorage > Modules > RoupaMola
-- TRAJE MOLA VIVA: a roupa do lutador de borracha fora do Despertar. Desenho original deste jogo (malhas de tools/fauna/mola.py): cabelo cor de
-- cobre em mechas soltas, testeira com espiral, jaqueta verde-água, cinto de corda, munhequeira, calça ameixa e bota com sola de mola.
-- Cada mecha e a fita da testeira têm a própria mola (Borracha.sway). Sem malha editável, veste uma versão simples de peças. Só desenho.

local Borracha = require(script.Parent:WaitForChild("Borracha"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))

local RoupaMola = {}
local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local TEAL, AMBER, CREAM, PLUM, ROPE, CORAL, COPPER, HONEY, NIGHT = rgb(34, 158, 154), rgb(255, 186, 74), rgb(244, 232, 208), rgb(104, 68, 140), rgb(222, 188, 132), rgb(226, 96, 70), rgb(196, 88, 44), rgb(255, 178, 92), rgb(45, 43, 73)

-- balanço em volta de `root` (na cabeça). `home` = lugar da peça sem balanço. Peça pendurada (`hang`) gira ao contrário da que fica em pé
local function sway(n: number, root: Vector3, side: Vector3, hang: boolean?): any
	return function(clock: number, home: CFrame, host: BasePart): CFrame
		local spin = Borracha.sway(host, n, side, clock)
		if hang then
			spin = spin:Inverse()
		end
		return home:Inverse() * CF(root) * spin * CF(-root) * home
	end
end

-- para que lado cada mecha aponta na cabeça (frente = -Z)
local LOCKS = { V(-0.5, 0, -0.8), V(0.5, 0, -0.8), V(-1, 0, 0), V(1, 0, 0), V(-0.8, 0, 0.3), V(0.8, 0, 0.3), V(0, 0, 1), V(0, 0, 0.2) }
-- cabelo simples: x, y, z e tamanho de cada tufo
local TUFTS = { { 0, 0.62, 0.05, 1.05 }, { -0.42, 0.56, -0.2, 0.72 }, { 0.42, 0.56, -0.2, 0.72 }, { -0.5, 0.3, 0.3, 0.7 }, { 0.5, 0.3, 0.3, 0.7 }, { 0, 0.95, 0.15, 0.6 }, { -0.24, 0.88, -0.2, 0.5 }, { 0.26, 0.9, -0.1, 0.5 }, { 0, 0.3, 0.6, 0.8 }, { 0, 0.72, -0.5, 0.42 } }

-- add(peça do corpo, forma ou malha, tamanho, lugar, cor, material, balanço)
function RoupaMola.wear(add: any)
	local plain = Enum.Material.SmoothPlastic
	local here = CFrame.identity
	if VfxMalha.has("MolaJaqueta") then
		add("Torso", "MolaJaqueta", Vector3.one, here, WHITE, plain)
		for _, side in ipairs({ "Right", "Left" }) do
			add(side .. "Arm", "MolaManga", Vector3.one, here, WHITE, plain)
			add(side .. "Leg", "MolaPerna", Vector3.one, here, WHITE, plain)
		end
		add("Head", "MolaTouca", Vector3.one, here, WHITE, plain)
		for n, side in ipairs(LOCKS) do
			add("Head", "MolaCacho" .. n, Vector3.one, here, WHITE, plain, sway(n, V(0, 0.2, 0), side))
		end
		add("Head", "MolaFita", Vector3.one, here, WHITE, plain, sway(9, V(0, 0.4, 0.78), V(0, 0, 1), true))
		return
	end
	add("Torso", "Block", V(2.1, 1.55, 1.12), CF(0, 0.26, 0), TEAL, plain)
	add("Torso", "Block", V(0.16, 1.7, 0.06), CF(0, 0.25, -0.58) * CFrame.Angles(0, 0, math.rad(38)), AMBER, plain)
	add("Torso", "Block", V(2.14, 0.34, 1.18), CF(0, -0.8, 0), ROPE, plain)
	for _, side in ipairs({ "Right", "Left" }) do
		add(side .. "Arm", "Block", V(1.1, 0.8, 1.1), CF(0, 0.6, 0), TEAL, plain)
		add(side .. "Arm", "Block", V(1.13, 0.14, 1.13), CF(0, 0.14, 0), AMBER, plain)
		add(side .. "Arm", "Block", V(1.08, 0.5, 1.08), CF(0, -0.5, 0), NIGHT, plain)
		add(side .. "Leg", "Block", V(1.08, 1.3, 1.12), CF(0, 0.34, 0), PLUM, plain)
		add(side .. "Leg", "Block", V(1.03, 0.3, 1.03), CF(0, -0.46, 0), CREAM, plain)
		add(side .. "Leg", "Block", V(1.07, 0.38, 1.3), CF(0, -0.8, -0.1), CORAL, plain)
	end
	add("Head", "Block", V(1.32, 0.2, 1.32), CF(0, 0.32, 0), NIGHT, plain)
	for i, t in ipairs(TUFTS) do
		local at = V(t[1], t[2], t[3])
		add("Head", "Ball", V(t[4], t[4], t[4]), CF(at), if i > 5 then HONEY else COPPER, plain, sway((i - 1) % 9 + 1, V(0, 0.1, 0), at * V(1, 0, 1)))
	end
end

return RoupaMola
