--!strict
-- PoseChao (ModuleScript) — ReplicatedStorage > Modules > PoseChao
-- Assenta uma pose no chão: calcula onde fica cada parte do corpo R15 e sobe a cintura o quanto o pé, o joelho ou a mão tiver afundado.
-- É feito uma vez por pose (não a cada quadro), então não pesa.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))

local PoseChao = {}
local V = Vector3.new

-- { junta, junta de onde sai, ponto da junta, centro da peça, tamanho }, em studs a partir do HumanoidRootPart (que fica a 3 do chão)
local BODY: { { any } } = {
	{ "Root", "", V(0, -0.9, 0), V(0, -0.8, 0), V(2, 0.4, 1) }, { "Waist", "Root", V(0, -0.6, 0), V(0, 0.2, 0), V(2, 1.6, 1) }, { "Neck", "Waist", V(0, 1, 0), V(0, 1.6, 0), V(1.2, 1.2, 1.2) },
}
for side, s in pairs({ Right = 1, Left = -1 }) do
	for _, b in ipairs({ { "Shoulder", "Waist", 1.1, 0.7, 1.5, 0.55, 0.9 }, { "Elbow", "Shoulder", 1.5, 0.1, 1.5, -0.3, 0.8 }, { "Wrist", "Elbow", 1.5, -0.7, 1.5, -0.85, 0.3 },
		{ "Hip", "Root", 0.5, -1, 0.5, -1.45, 0.9 }, { "Knee", "Hip", 0.5, -1.9, 0.5, -2.3, 0.8 }, { "Ankle", "Knee", 0.5, -2.7, 0.5, -2.85, 0.3 } }) do
		local from = b[2] :: string
		table.insert(BODY, { side .. b[1], if from == "Waist" or from == "Root" then from else side .. from, V(b[3] * s, b[4], 0), V(b[5] * s, b[6], 0), V(1, b[7], 1) })
	end
end

-- altura do ponto mais baixo do corpo em relação ao chão (negativo = afundou)
function PoseChao.lowest(pose: BanditPose.Pose): number
	local frames: { [string]: CFrame } = {}
	local pivots: { [string]: Vector3 } = {}
	local low = math.huge
	for _, b in ipairs(BODY) do
		local joint, from, at, center, size = b[1] :: string, b[2] :: string, b[3] :: Vector3, b[4] :: Vector3, b[5] :: Vector3
		local base = frames[from] or CFrame.new(0, 3, 0)
		local cf = base * CFrame.new(at - (pivots[from] or Vector3.zero)) * BanditPose.cframe(joint, pose, 1)
		frames[joint], pivots[joint] = cf, at
		local box = cf * CFrame.new(center - at)
		local reach = math.abs(box.RightVector.Y) * size.X + math.abs(box.UpVector.Y) * size.Y + math.abs(box.LookVector.Y) * size.Z
		low = math.min(low, box.Position.Y - reach / 2)
	end
	return low
end

local done: { [BanditPose.Pose]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- corrige a própria pose. `rest` = o corpo está deitado: encosta certinho, para cima ou para baixo
function PoseChao.seat(pose: BanditPose.Pose, rest: boolean?)
	if done[pose] then
		return
	end
	done[pose] = true
	local low = PoseChao.lowest(pose)
	if low < 0 or rest then
		pose.Move = (pose.Move or Vector3.zero) - Vector3.new(0, low, 0)
	end
end

return PoseChao
