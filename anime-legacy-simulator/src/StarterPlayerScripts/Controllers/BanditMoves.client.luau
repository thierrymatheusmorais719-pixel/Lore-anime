--!strict
-- BanditMoves (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > BanditMoves
-- Anima bandidos e piratas com as poses do BanditPose e põe a arma na mão deles. Roda depois das animações do Roblox e
-- fica por cima delas; de longe (onde não se nota) vale só a animação oficial, que não custa nada.
-- É só visual: quem decide dano, vida e movimento continua sendo o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local BanditPose = require(Modules:WaitForChild("BanditPose"))
local HitStop = require(Modules:WaitForChild("HitStop"))
local Visao = require(Modules:WaitForChild("Visao"))

local RANGE = 130
local MAX_ACTIVE = 14 -- os mais perto
local FLAT = Vector3.new(1, 0, 1)
local STRIDE = 5.4 -- studs por passada completa, no tamanho normal
local enemies = workspace:WaitForChild("Enemies")

type Fighter = { model: Model, root: BasePart, joints: { [string]: any }, scale: number, pose: BanditPose.Pose, stride: number, seed: number,
	hits: any, windup: any, hurtAt: number, strikeAt: number, strikeKind: number, last: Vector3, speed: number, distance: number, hidden: boolean? }
local fighters: { [Model]: Fighter } = {}

local function piece(parent: Instance, hand: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, wedge: boolean?)
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color, p.Material = color, material
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
	p.Reflectance = if name == "Blade" then 0.25 else 0
	p.CFrame = hand.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = hand, p, offset
	weld.Parent = p
	p.Parent = parent
end

-- lâmina para a frente do punho (-Z), fio para baixo
local function arm(model: Model, hand: BasePart, blade: string, scale: number)
	local holder = Instance.new("Folder")
	holder.Name = "HandBlade"
	local long = if blade == "Cutlass" then 2.5 else 1.35
	local s = scale
	local grip = CFrame.new(0, -0.12 * s, 0)
	local steel, wood, brass = Color3.fromRGB(190, 198, 208), Color3.fromRGB(66, 42, 30), Color3.fromRGB(176, 136, 68)
	piece(holder, hand, "Grip", Vector3.new(0.17, 0.22, 0.95) * s, grip, wood, Enum.Material.Wood)
	piece(holder, hand, "Pommel", Vector3.new(0.24, 0.28, 0.14) * s, grip * CFrame.new(0, 0, 0.52 * s), brass, Enum.Material.Metal)
	piece(holder, hand, "Guard", Vector3.new(0.2, 0.62, 0.12) * s, grip * CFrame.new(0, 0, -0.52 * s), brass, Enum.Material.Metal)
	piece(holder, hand, "Blade", Vector3.new(0.07, 0.3, long) * s, grip * CFrame.new(0, 0, -(0.56 + long / 2) * s), steel, Enum.Material.Metal)
	-- ponta: a rampa desce para a frente
	piece(holder, hand, "Blade", Vector3.new(0.07, 0.3, 0.5) * s, grip * CFrame.new(0, 0, -(0.8 + long) * s), steel, Enum.Material.Metal, true)
	holder.Parent = model
end

local function enlist(model: Model): Fighter?
	local id = model:GetAttribute("EnemyId")
	local skin = if type(id) == "string" then GameConfig.EnemySkins[id] else nil
	local root = model:FindFirstChild("HumanoidRootPart")
	local hand = model:FindFirstChild("RightHand")
	if not skin or not skin.Blade or not root or not root:IsA("BasePart") or not hand or not hand:IsA("BasePart") then
		return nil
	end
	local joints = {}
	for joint, limb in pairs(BanditPose.Joints) do
		local part = model:FindFirstChild(limb)
		-- o Roblox usa Motor6D ou AnimationConstraint nas juntas; os dois têm Transform
		local found = part and part:FindFirstChild(joint)
		if not found or not (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
			return nil
		end
		joints[joint] = found
	end
	local scale = root.Size.Y / 2
	arm(model, hand, skin.Blade, scale)
	return { model = model, root = root, joints = joints, scale = scale, pose = BanditPose.idle(0), stride = 0, seed = math.random() * 60,
		hits = model:GetAttribute("Hits"), windup = model:GetAttribute("Windup"), hurtAt = -9, strikeAt = -9, strikeKind = 1, last = root.Position, speed = 0, distance = 0 }
end

enemies.ChildRemoved:Connect(function(child)
	fighters[child :: Model] = nil
end)

local near: { Fighter } = {}
local clock = 1
local function gather(eye: Vector3)
	table.clear(near)
	for _, model in ipairs(enemies:GetChildren()) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if model:IsA("Model") and root and root:IsA("BasePart") and model:GetAttribute("Alive") ~= false then
			local distance = (root.Position - eye).Magnitude
			if distance < RANGE then
				local f = fighters[model]
				if not f then
					f = enlist(model) :: any
					if f then
						fighters[model] = f
					end
				end
				if f then
					f.distance = distance
					table.insert(near, f)
				end
			end
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	for i = #near, MAX_ACTIVE + 1, -1 do
		near[i] = nil
	end
end

local function animate(f: Fighter, dt: number, now: number)
	local at = f.root.Position
	local speed = ((at - f.last) * FLAT).Magnitude / math.max(dt, 1 / 240)
	f.last = at
	f.speed += (math.min(speed, 40) - f.speed) * math.min(1, dt * 10)
	f.stride += f.speed * dt / (STRIDE * f.scale) * 2 * math.pi
	local t = now + f.seed
	-- o jogador mais perto: longe = tocaia, perto = guarda
	local rival, gap: number = nil :: BasePart?, 45
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - at).Magnitude < gap then
			rival, gap = root, (root.Position - at).Magnitude
		end
	end
	local goal: BanditPose.Pose
	local quick = 9
	if now - f.hurtAt < 0.22 then
		goal, quick = BanditPose.hurt(), 22
	elseif now - f.strikeAt < BanditPose.StrikeTime then
		goal, quick = BanditPose.strike(f.strikeKind, (now - f.strikeAt) / BanditPose.StrikeTime), 26
	elseif f.speed > 1.2 then
		goal = if rival then BanditPose.run(t, f.stride) else BanditPose.sneak(t, f.stride)
		quick = 14
	elseif rival and gap < 14 * f.scale then
		goal = BanditPose.guard(t)
	else
		goal, quick = BanditPose.idle(t), 7
	end
	local windup = f.model:GetAttribute("Windup") -- o servidor avisou que o golpe vem: a faca sai junto
	if windup ~= f.windup then
		f.windup, f.strikeAt = windup, now
		f.strikeKind = f.strikeKind % 3 + 1
	end
	local hits = f.model:GetAttribute("Hits")
	if hits ~= f.hits then
		f.hits, f.hurtAt = hits, now
	end
	if not Visao.sees(at, 14 * f.scale) then -- atrás da câmera: o golpe e o susto já foram anotados, só o corpo espera
		f.hidden = true
		return
	end
	BanditPose.blend(f.pose, goal, if f.hidden then 1 else 1 - math.exp(-dt * quick))
	f.hidden = false
	for joint, motor in pairs(f.joints) do
		motor.Transform = BanditPose.cframe(joint, f.pose, f.scale)
	end
end

-- pausa de impacto: segura a pose em que o golpe pegou e vibra o corpo
local function hold(f: Fighter)
	local tremble = HitStop.tremble(f.model)
	for joint, motor in pairs(f.joints) do
		local at = BanditPose.cframe(joint, f.pose, f.scale)
		motor.Transform = if joint == "Root" and tremble then tremble * at else at
	end
end

-- Stepped roda depois que o Roblox aplica as animações e antes da física: a nossa pose fica por cima
RunService.Stepped:Connect(function(_, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	Visao.look(camera)
	clock += dt
	if clock > 0.35 then
		clock = 0
		gather(camera.CFrame.Position)
	end
	local now = os.clock()
	for _, f in ipairs(near) do
		if f.root.Parent and f.model:GetAttribute("Alive") ~= false then
			if HitStop.since(f.model) then
				hold(f)
			else
				animate(f, dt, now)
			end
		end
	end
end)
