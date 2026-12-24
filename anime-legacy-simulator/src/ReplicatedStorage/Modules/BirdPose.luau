--!strict
-- BirdPose (ModuleScript) — ReplicatedStorage > Modules > BirdPose
-- Anima a coruja no CLIENTE: no chão fica de asas fechadas virando a cabeça; no ar abre as asas e bate com a ponta atrasada.
-- Peças: Body, Head, WingUL/UR (braço), WingDL/DR (ponta), FootL/R e T1 (cauda). A malha tem as asas abertas.

local Blink = require(script.Parent:WaitForChild("Blink"))
local SeaPose = require(script.Parent:WaitForChild("SeaPose"))

local BirdPose = {}
local A, sin, clamp = CFrame.Angles, math.sin, math.clamp

-- air: 0 = pousada, 1 = voando
function BirdPose.step(rig: SeaPose.Rig, cf: CFrame, dt: number, air: number)
	rig.Clock += dt
	rig.Effort += (clamp(air, 0, 1) - rig.Effort) * math.min(1, dt * 7)
	if rig.Eyes then -- voando aperta os olhos por causa do vento
		Blink.step(rig.Eyes, dt, 0.25 * rig.Effort - 0.3 * rig.Fear, 0)
	end
	local open, clock = rig.Effort, rig.Clock
	rig.Phase += dt * 15
	local beat = sin(rig.Phase) * open
	local body = cf * CFrame.new(0, -0.2 * beat * rig.Size, 0) * A(-0.95 * open, 0, 0)
	for i, link in ipairs(rig.Links) do
		local name, turn = link.kind, CFrame.identity
		local side = if string.sub(name, -1) == "L" then -1 else 1
		if link.turn and rig.Eyes then
			turn = Blink.lid(rig.Eyes, link.turn)
		elseif string.sub(name, 1, 5) == "WingU" then -- fechada: desce colada no corpo
			turn = A(0, side * 0.35 * (1 - open), side * (-1.42 * (1 - open) + 0.7 * beat))
		elseif string.sub(name, 1, 5) == "WingD" then
			turn = A(0, 0, side * (-0.12 * (1 - open) + 0.45 * sin(rig.Phase - 0.9) * open))
		elseif name == "Head" then -- gira muito, de repente, como coruja de verdade
			local glance = clamp(sin(clock * 0.7 + rig.Seed) * 4, -1, 1) * 1.1
			turn = A(0.9 * open, glance * (1 - open), 0.12 * sin(clock * 0.5 + rig.Seed) * (1 - open))
		elseif string.sub(name, 1, 4) == "Foot" then
			turn = A(-0.9 * open, 0, 0)
		elseif name == "T1" then
			turn = A(0.25 * open + 0.1 * beat, 0, 0)
		end
		local frame = (if link.parent > 0 then rig.Frames[link.parent] else body) * link.step * turn
		rig.Frames[i] = frame
		SeaPose.place(rig.Parts[i], frame * rig.Offsets[i])
	end
end

return BirdPose
