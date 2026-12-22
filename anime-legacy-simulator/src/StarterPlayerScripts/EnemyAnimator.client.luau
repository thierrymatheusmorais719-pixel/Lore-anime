--!strict
-- EnemyAnimator (LocalScript) — StarterPlayer > StarterPlayerScripts > EnemyAnimator
-- Anima os inimigos por código (Motor6D.Transform), sem precisar de animações publicadas: respiração parado, passada
-- andando e os braços do boss subindo durante o aviso da pancada. É só visual e roda em cada cliente.

local RunService = game:GetService("RunService")

local MAX_DISTANCE = 160 -- inimigos mais longe que isso não são animados
local enemiesFolder = workspace:WaitForChild("Enemies")
local JOINT_NAMES = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }

type Rig = { root: BasePart, joints: { [string]: Motor6D }, phase: number, walk: number, raise: number, scale: number }
local rigs: { [Model]: Rig } = {}

local function readRig(model: Model): Rig?
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Motor6D } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			joints[d.Name] = d
		end
	end
	for _, name in ipairs(JOINT_NAMES) do
		if not joints[name] then
			return nil -- ainda replicando, ou rig de outro tipo (R15): não anima
		end
	end
	return { root = root, joints = joints, phase = math.random() * 6, walk = 0, raise = 0, scale = root.Size.Y / 2 }
end

enemiesFolder.ChildRemoved:Connect(function(child)
	rigs[child :: Model] = nil
end)

local function animate(rig: Rig, dt: number, slam: boolean)
	local v = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude / math.sqrt(rig.scale)
	local blend = math.min(1, dt * 8)
	rig.walk += (math.clamp(speed / 10, 0, 1) - rig.walk) * blend
	rig.raise += ((slam and 1 or 0) - rig.raise) * math.min(1, dt * 5)
	rig.phase += dt * (1.6 + rig.walk * (4 + speed * 0.35))
	local swing = math.sin(rig.phase)
	local w, r = rig.walk, rig.raise
	local j = rig.joints
	-- nas juntas do R6 os lados são espelhados: o mesmo ângulo leva um membro para a frente e o outro para trás
	local arm = swing * 0.85 * w * (1 - r)
	local breathe = swing * 0.05 * (1 - w)
	j["Right Shoulder"].Transform = CFrame.Angles(breathe, 0, arm + 2.7 * r)
	j["Left Shoulder"].Transform = CFrame.Angles(breathe, 0, arm - 2.7 * r)
	j["Right Hip"].Transform = CFrame.Angles(0, 0, -swing * 0.7 * w)
	j["Left Hip"].Transform = CFrame.Angles(0, 0, -swing * 0.7 * w)
	local bob = math.abs(math.cos(rig.phase)) * 0.12 * w + breathe * 0.5
	j["RootJoint"].Transform = CFrame.new(0, 0, bob * rig.scale) * CFrame.Angles(0.12 * w, 0, 0)
	j["Neck"].Transform = CFrame.Angles(-0.06 * w + breathe * 0.4, 0, 0)
end

RunService.Stepped:Connect(function(_, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local fx = workspace:FindFirstChild("BossFx")
	local warning = fx and fx:FindFirstChild("SlamWarning")
	for _, model in ipairs(enemiesFolder:GetChildren()) do
		if model:IsA("Model") then
			local rig = rigs[model]
			if not rig then
				local new = readRig(model)
				if new then
					rigs[model] = new
					rig = new
				end
			end
			if rig and (rig.root.Position - camera.CFrame.Position).Magnitude < MAX_DISTANCE then
				local slam = warning ~= nil and model:GetAttribute("IsBoss") == true
				animate(rig, dt, slam)
			end
		end
	end
end)
