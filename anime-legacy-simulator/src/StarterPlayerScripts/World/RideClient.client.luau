--!strict
-- RideClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > RideClient
-- Montarias de terra e céu. Desenha o bicho embaixo de cada jogador com o atributo "Mount", põe quem monta sentado na sela e, para
-- o próprio jogador, controla o voo do dragão: pular decola, a câmera guia, Espaço sobe, Ctrl desce, Shift acelera, encostar no
-- chão pousa. Só o dono move o próprio personagem, como em todo jogo do Roblox; o servidor confere os limites do mapa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local GroundFit = require(Modules:WaitForChild("GroundFit"))
local LandPose = require(Modules:WaitForChild("LandPose"))
local Animador = require(Modules:WaitForChild("AnimationSystem"):WaitForChild("R6AnimationController"))
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local MountRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MountRequest") :: RemoteEvent

local FLAT = Vector3.new(1, 0, 1)
local me = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "Rides"
folder.Parent = workspace

type View = { mount: MountConfig.Mount, model: Model, root: BasePart, rig: SeaPose.Rig?, last: Vector3, speed: number, climb: number, fly: number, clear: number, look: number, fit: GroundFit.Fit, sway: CFrame }
local views: { [Player]: View } = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
-- distância das patas até o chão ou a água (math.huge = bem alto)
local function clearance(view: View): number
	params.FilterDescendantsInstances = { view.model, folder }
	local foot = MountConfig.hip(view.mount) + 1
	local hit = workspace:Raycast(view.root.Position, Vector3.new(0, -(foot + 16), 0), params)
	local gap = if hit then hit.Distance - foot else math.huge
	return math.min(gap, math.max(0, view.root.Position.Y - foot - SeaConfig.Water))
end

local function drop(player: Player)
	local view = views[player]
	views[player] = nil
	if view and view.rig then
		SeaPose.destroy(view.rig)
	end
end

local function raise(player: Player, mount: MountConfig.Mount, model: Model, root: BasePart)
	local view: View = { mount = mount, model = model, root = root, rig = nil, last = root.Position, speed = 0, climb = 0, fly = 0, clear = 0, look = 0, fit = GroundFit.new(), sway = CFrame.identity }
	views[player] = view
	task.spawn(function()
		local rig = SeaPose.mount(mount, mount.Size or 1, folder)
		if views[player] == view then
			view.rig = rig
		else
			SeaPose.destroy(rig) -- desceu enquanto era montada
		end
	end)
end

local function carry(view: View, rig: SeaPose.Rig, dt: number)
	local root, mount = view.root, view.mount
	local p = root.Position
	local v = (p - view.last) / math.max(dt, 1 / 240)
	view.last = p
	if v.Magnitude > 320 then -- teleporte
		v = Vector3.zero
	end
	view.speed += ((v * FLAT).Magnitude - view.speed) * math.min(1, dt * 8)
	view.climb += (math.clamp(v.Y / 45, -1, 1) - view.climb) * math.min(1, dt * 4)
	view.look -= dt
	if view.look <= 0 and mount.Fly then
		view.look = 0.1
		view.clear = clearance(view)
	end
	view.fly += ((if mount.Fly and view.clear > 3 then 1 else 0) - view.fly) * math.min(1, dt * 5)
	local seat = mount.Seat or Vector3.zero
	local cf = root.CFrame * CFrame.new(0, -(MountConfig.hip(mount) + 1), -seat.Z * rig.Size)
	local flat = cf.LookVector * FLAT
	local lean = CFrame.identity -- no chão, o bicho acompanha o morro e quem monta vai junto
	if view.fly < 1 and flat.Magnitude > 0.1 then
		params.FilterDescendantsInstances = { view.model, folder }
		local fitted = cf:ToObjectSpace(GroundFit.step(view.fit, cf.Position, flat.Unit, 3 * rig.Size, 1.1 * rig.Size, dt, params))
		if math.abs(fitted.Y) < 2.5 then -- pulando ou caindo: fica como está
			lean = fitted:Lerp(CFrame.identity, view.fly)
		end
	end
	view.sway = lean * LandPose.step(rig, cf * lean, dt, view.speed, { fly = view.fly, climb = view.climb })
end

--------------------------------------------------------------------------------
-- VOO (só o próprio jogador)
--------------------------------------------------------------------------------
type Flight = { root: BasePart, humanoid: Humanoid, hold: Attachment, push: LinearVelocity, steer: AlignOrientation, velocity: Vector3, since: number, yaw: number }
local flight: Flight? = nil
local function land()
	local f = flight
	flight = nil
	CameraFov.set("Voo", 0, 4)
	if f then
		f.push:Destroy()
		f.steer:Destroy()
		f.hold:Destroy()
		f.humanoid.PlatformStand = false
	end
end
local function takeOff(view: View)
	local humanoid = view.model:FindFirstChildOfClass("Humanoid")
	if flight or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or view.root.Anchored then
		return
	end
	local root = view.root
	local hold = Instance.new("Attachment")
	hold.Name = "DragonFlight"
	hold.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = hold
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.MaxForce = 1e6
	push.VectorVelocity = Vector3.new(0, 30, 0)
	push.Parent = root
	local steer = Instance.new("AlignOrientation")
	steer.Mode = Enum.OrientationAlignmentMode.OneAttachment
	steer.Attachment0 = hold
	steer.MaxTorque = 1e6
	steer.Responsiveness = 14
	steer.CFrame = root.CFrame.Rotation
	steer.Parent = root
	humanoid.PlatformStand = true -- solta o andar: agora quem manda é o voo
	local ahead = root.CFrame.LookVector
	flight = { root = root, humanoid = humanoid, hold = hold, push = push, steer = steer, velocity = Vector3.new(0, 30, 0), since = os.clock(), yaw = math.atan2(-ahead.X, -ahead.Z) }
end
local function fly(f: Flight, view: View, dt: number)
	local spec = view.mount.Fly
	local camera = workspace.CurrentCamera
	if not spec or not camera or not f.root.Parent or f.humanoid.Health <= 0 or f.humanoid.SeatPart then
		land()
		return
	end
	local move = f.humanoid.MoveDirection -- vale para teclado, controle e celular
	local look = camera.CFrame.LookVector
	local flat = look * FLAT
	local up = if flat.Magnitude > 0.05 then look.Y * move:Dot(flat.Unit) * 1.15 else 0
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) or f.humanoid.Jump then
		up += 0.55
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		up -= 0.6
	end
	local since = os.clock() - f.since
	if since < 0.7 then
		up = math.max(up, 0.6) -- decolagem
	end
	local fast = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and move.Magnitude > 0.1
	local goal = (move + Vector3.new(0, up, 0)) * (if fast then spec.Boost else spec.Speed)
	-- segura dentro do mapa e abaixo do teto
	local p, limit = f.root.Position, SeaConfig.Half - 40
	if p.Y > SeaConfig.Water + MountConfig.Ceiling then
		goal = Vector3.new(goal.X, math.min(goal.Y, -6), goal.Z)
	end
	if math.abs(p.X) > limit then
		goal = Vector3.new(-math.sign(p.X) * 30, goal.Y, goal.Z)
	end
	if math.abs(p.Z) > limit then
		goal = Vector3.new(goal.X, goal.Y, -math.sign(p.Z) * 30)
	end
	f.velocity = f.velocity:Lerp(goal, 1 - math.exp(-dt * 2.6))
	f.push.VectorVelocity = f.velocity + Vector3.new(0, math.sin(os.clock() * 1.7) * 1.4, 0)
	-- vira para onde vai, com o focinho subindo e descendo e o corpo inclinando na curva
	local turn = 0
	if move.Magnitude > 0.1 then
		turn = (math.atan2(-move.X, -move.Z) - f.yaw + math.pi) % (2 * math.pi) - math.pi
		f.yaw += turn * (1 - math.exp(-dt * 3.2))
	end
	local pitch = math.clamp(math.atan2(f.velocity.Y, math.max(30, (f.velocity * FLAT).Magnitude)) * 0.75, -0.7, 0.6)
	f.steer.CFrame = CFrame.Angles(0, f.yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, math.clamp(turn * 0.55, -0.6, 0.6))
	CameraFov.set("Voo", if fast then 14 else 5, 3)
	if since > 1 and view.clear < 1.2 and f.velocity.Y < 4 then
		land()
	end
end
UserInputService.JumpRequest:Connect(function()
	local view = views[me]
	if view and view.mount.Fly and not flight then
		takeOff(view)
	end
end)

-- celular: botão para descer (no teclado é a tecla H)
local gui = Instance.new("ScreenGui")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Name = "RideHUD"
gui.ResetOnSpawn = false
gui.Parent = me:WaitForChild("PlayerGui")
local leave = Instance.new("TextButton")
leave.Name = "LeaveMount"
leave.Text = "Descer"
leave.AnchorPoint = Vector2.new(0.5, 0)
leave.Position, leave.Size = UDim2.new(0.5, 0, 0, 76), UDim2.fromOffset(120, 38)
leave.Visible = false
Ui.button(leave, Ui.C.gray, 8, 21)
leave.Parent = gui
leave.Activated:Connect(function()
	MountRequest:FireServer("Leave")
end)

--------------------------------------------------------------------------------
local look = 0
RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	look -= dt
	if look <= 0 then
		look = 0.15
		for _, player in ipairs(Players:GetPlayers()) do
			local mount = MountConfig.get(player:GetAttribute("Mount"))
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local view = views[player]
			if view and (not mount or mount ~= view.mount or root ~= view.root) then
				drop(player)
			elseif not view and mount and mount.Seat and char and root and root:IsA("BasePart") and (player == me or (root.Position - eye).Magnitude < MountConfig.Show) then
				raise(player, mount, char, root)
			end
		end
		leave.Visible = views[me] ~= nil and UserInputService.TouchEnabled
	end
	local any = false
	for player, view in pairs(views) do
		if not player.Parent or not view.root.Parent or (player ~= me and (view.root.Position - eye).Magnitude > MountConfig.Hide) then
			drop(player)
		elseif view.rig then
			carry(view, view.rig, dt)
			any = true
		end
	end
	local f, mine = flight, views[me]
	if f and mine then
		fly(f, mine, dt)
	elseif f then
		land()
	end
	if any then
		SeaPose.flush()
	end
end)

-- quem monta senta na sela: roda depois das animações do Roblox e fica por cima delas
local A = CFrame.Angles
local POSE: { [string]: CFrame } = {
	RightHip = A(1.12, 0, 0) * A(0, 0, 0.62), LeftHip = A(1.12, 0, 0) * A(0, 0, -0.62), RightKnee = A(-1.15, 0, 0), LeftKnee = A(-1.15, 0, 0), RightAnkle = A(0.1, 0, 0), LeftAnkle = A(0.1, 0, 0),
	RightShoulder = A(0.72, 0, -0.12), LeftShoulder = A(0.72, 0, 0.12), RightElbow = A(0.62, 0, 0), LeftElbow = A(0.62, 0, 0), RightWrist = CFrame.identity, LeftWrist = CFrame.identity, Waist = A(-0.08, 0, 0), Neck = A(0.05, 0, 0),
}
RunService.Stepped:Connect(function()
	for _, view in pairs(views) do
		local lean = math.clamp(view.speed / 90, 0, 1) * 0.22
		local actor = Animador.Actors[view.model]
		if actor then -- R6: quem senta o corpo é o R6AnimationController; daqui vai só o balanço da montaria
			actor.sway = CFrame.new(view.sway.Position) * view.sway.Rotation * A(-lean, 0, 0)
			continue
		end
		for _, part in ipairs(view.model:GetChildren()) do
			for _, motor in ipairs(if part:IsA("BasePart") then part:GetChildren() else {}) do
				if motor:IsA("Motor6D") or motor:IsA("AnimationConstraint") then
					if motor.Name == "Root" then
						motor.Transform = CFrame.new(view.sway.Position) * view.sway.Rotation * A(-lean, 0, 0)
					elseif motor.Name == "Waist" then
						motor.Transform = POSE.Waist * A(-lean, 0, 0)
					elseif POSE[motor.Name] then
						motor.Transform = POSE[motor.Name]
					end
				end
			end
		end
	end
end)
