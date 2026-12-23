--!strict
-- KrakenClient (LocalScript) — StarterPlayer > StarterPlayerScripts > KrakenClient
-- Desenha e anima o Boss Kraken: emergir, tentáculos que se erguem e batem na água, bolas de tinta, rugido e morte.
-- O dano é todo do servidor (SeaCreatures); aqui só ficam o desenho e o empurrão, porque cada cliente é dono da
-- física do próprio personagem e do próprio barco.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
local Kraken = SeaLifeConfig.Kraken
local WATER = SeaConfig.Water
local FLAT = Vector3.new(1, 0, 1)
local INK, DANGER, GLOW = Color3.fromRGB(26, 16, 38), Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 150, 60)
local SHOW = 1500 -- além disto não desenha

local folder = Instance.new("Folder")
folder.Name = "KrakenFx"
folder.Parent = workspace

local function sound(name: string, volume: number, pitch: number)
	local id = (GameConfig.Sounds :: any)[name]
	if type(id) == "string" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = volume
		s.PlaybackSpeed = pitch
		s.Parent = SoundService
		s:Play()
		Debris:AddItem(s, 6)
	end
end

local function shape(name: string, kind: Enum.PartType, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = kind
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = folder
	return p
end

local function waterAt(x: number, z: number): number
	return WATER + (if SeaWaves.On then SeaWaves.height(x, z, workspace:GetServerTimeNow()) else 0)
end

-- parede de luz vermelha: aparece por cima das ondas e vai enchendo até a hora do golpe
local function warn3d(spot: Vector3, radius: number, time: number)
	local upright = CFrame.new(spot.X, WATER + 12, spot.Z) * CFrame.Angles(0, 0, math.rad(90))
	local wall = shape("Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.ForceField, 0.1)
	wall.Size = Vector3.new(40, radius * 2, radius * 2)
	wall.CFrame = upright
	local core = shape("Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.Neon, 0.78)
	core.Size = Vector3.new(36, 2, 2)
	core.CFrame = upright
	TweenService:Create(core, TweenInfo.new(time, Enum.EasingStyle.Linear), { Size = Vector3.new(36, radius * 2, radius * 2) }):Play()
	Debris:AddItem(wall, time)
	Debris:AddItem(core, time)
end

--------------------------------------------------------------------------------
-- EMPURRÃO no meu barco ou no meu personagem
--------------------------------------------------------------------------------
local function push(from: Vector3, radius: number, force: number, lift: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	local away = (root.Position - from) * FLAT
	if away.Magnitude > radius then
		return
	end
	local dir = if away.Magnitude > 0.5 then away.Unit else Vector3.xAxis
	if humanoid.SeatPart then
		player:SetAttribute("Shove", dir * force) -- o BoatClient soma isto ao movimento do barco
	else
		root.AssemblyLinearVelocity = dir * force + Vector3.new(0, lift, 0)
	end
	humanoid.CameraOffset = Vector3.new(0, 1.2, 0)
	task.delay(0.12, function()
		humanoid.CameraOffset = Vector3.zero
	end)
end

--------------------------------------------------------------------------------
-- O BICHO
--------------------------------------------------------------------------------
type Attack = { arm: number, yaw: number, start: number, warning: number }
type View = { rig: SeaPose.Rig, model: Model, arms: { SeaPose.ArmState }, attacks: { Attack }, yaw: number, roar: number, sink: number, up: number, foam: number }
local view: View? = nil
local building = false

local function reset(model: Model, rig: SeaPose.Rig): View
	local arms = {}
	for i = 1, Kraken.Arms do
		arms[i] = { raise = 0, slam = 0, yaw = 0 }
	end
	return { rig = rig, model = model, arms = arms, attacks = {}, yaw = 0, roar = -10, sink = 0, up = 0, foam = 0 }
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function draw(v: View, eye: Vector3, dt: number, now: number)
	local risen = v.model:GetAttribute("Risen")
	local clock = workspace:GetServerTimeNow()
	local alive = v.model:GetAttribute("Alive") ~= false
	local goal = 0
	if type(risen) == "number" and risen > 0 then
		goal = smooth((clock - risen) / Kraken.RiseTime)
	end
	v.up = if goal > 0 then goal else math.max(0, v.up - dt / 3) -- voltando para o fundo
	v.sink = if alive then 0 else v.sink + dt
	local lair = Kraken.Lair
	if v.up <= 0.001 then
		SeaPose.kraken(v.rig, CFrame.new(lair.X, WATER - Kraken.Depth, lair.Z), now, v.arms, 0, nil)
		return
	end
	-- o corpo acompanha devagar quem está mais perto (é o jogador desta tela)
	local rel = (eye - lair) * FLAT
	if rel.Magnitude > 20 and alive and #v.attacks == 0 then
		-- só a cabeça parece girar: vira no máximo meio passo entre dois tentáculos
		local want = math.atan2(-rel.X, -rel.Z)
		local diff = (want - v.yaw + math.pi) % (2 * math.pi) - math.pi
		v.yaw += math.clamp(diff, -0.5 * dt, 0.5 * dt)
	end
	for _, arm in ipairs(v.arms) do
		arm.raise, arm.slam = 0, 0
	end
	for i = #v.attacks, 1, -1 do
		local a = v.attacks[i]
		local t = now - a.start
		if t > a.warning + 2.2 then
			table.remove(v.attacks, i)
			continue
		end
		-- qual tentáculo desenhado aponta agora para o alvo (o corpo pode ter girado)
		local turn = (a.yaw - v.yaw) % (2 * math.pi)
		local index = math.floor(turn / (math.pi / 4)) % 8 + 1
		local arm = v.arms[index]
		arm.yaw = turn - (index - 0.5) * math.pi / 4
		local fall = a.warning - 0.28
		if t < fall then
			arm.raise = math.max(arm.raise, smooth(t / (fall * 0.75)))
		elseif t < a.warning + 0.8 then
			local k = math.clamp((t - fall) / 0.28, 0, 1)
			arm.raise, arm.slam = 1, k * k * k
		else
			local back = 1 - smooth((t - a.warning - 0.8) / 1.4)
			arm.raise, arm.slam = 0, back
		end
	end
	local rage = v.model:GetAttribute("Enraged") == true
	local roaring = math.clamp(1 - (now - v.roar) / 1.6, 0, 1)
	local y = WATER + Kraken.Lift - Kraken.Depth * (1 - v.up) - v.sink * v.sink * 9
	local shakeX = roaring * math.sin(now * 40) * 0.8
	local base = CFrame.new(lair.X + shakeX, y, lair.Z) * CFrame.Angles(0, v.yaw, 0) * CFrame.Angles(roaring * 0.12, 0, math.min(v.sink * 0.12, 0.5))
	SeaPose.kraken(v.rig, base, now, v.arms, if rage then 1 else roaring, eye)
	-- espuma em volta do corpo
	v.foam -= dt
	if v.foam <= 0 and (eye - lair).Magnitude < 700 then
		local moving = v.up < 0.98 or not alive
		v.foam = if moving then 0.07 else 0.45
		local a = math.random() * 6.28
		local x, z = lair.X + math.cos(a) * 31, lair.Z + math.sin(a) * 31
		SeaSplash.at(Vector3.new(x, waterAt(x, z), z), if moving then 15 else 7, if moving then 14 else 5)
	end
end

local enemies = workspace:WaitForChild("Enemies")
enemies.ChildRemoved:Connect(function(child)
	if view and view.model == child then
		SeaPose.destroy(view.rig)
		view = nil
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, os.clock()
	local v = view
	local near = (eye - Kraken.Lair).Magnitude < SHOW
	if v and near then
		draw(v, eye, math.min(dt, 0.1), now)
		SeaPose.flush()
	elseif near and not building then
		for _, model in ipairs(enemies:GetChildren()) do
			local risen = model:GetAttribute("Risen")
			if model:IsA("Model") and type(risen) == "number" and risen > 0 then
				building = true
				task.spawn(function() -- a primeira vez monta a malha
					local rig = SeaPose.new("Kraken", Kraken.Size, {}, folder)
					if model.Parent then
						view = reset(model, rig)
					else
						SeaPose.destroy(rig)
					end
					building = false
				end)
				break
			end
		end
	end
end)

--------------------------------------------------------------------------------
-- GOLPES
--------------------------------------------------------------------------------
local function throwInk(spot: Vector3, radius: number, time: number)
	local yaw = if view then view.yaw else 0
	local mouth = Kraken.Lair + Vector3.new(0, 34, 0) + CFrame.Angles(0, yaw, 0).LookVector * 24
	local ball = shape("InkBall", Enum.PartType.Ball, INK, Enum.Material.SmoothPlastic, 0)
	ball.Size = Vector3.new(11, 11, 11)
	local trail = Instance.new("ParticleEmitter")
	trail.Texture = "rbxasset://textures/particles/smoke_main.dds"
	trail.Color = ColorSequence.new(INK, Color3.fromRGB(86, 50, 120))
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 1) })
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = NumberRange.new(0.5, 0.8)
	trail.Speed = NumberRange.new(0, 2)
	trail.Rate = 45
	trail.Parent = ball
	local started = os.clock()
	local goal = Vector3.new(spot.X, WATER + 3, spot.Z)
	local top = 40 + (goal - mouth).Magnitude * 0.22
	while true do
		local k = math.min(1, (os.clock() - started) / time)
		ball.CFrame = CFrame.new(mouth:Lerp(goal, k) + Vector3.new(0, 4 * k * (1 - k) * top, 0))
		if k >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	ball.Transparency = 1
	trail.Rate = 0
	Debris:AddItem(ball, 1)
	local at = Vector3.new(spot.X, waterAt(spot.X, spot.Z), spot.Z)
	SeaSplash.at(at, radius, 22, INK)
	SeaSplash.at(at, radius * 0.6, 10)
	push(spot, radius, Kraken.Ink.Push, 40)
	sound("Skill", 0.5, 0.55)
end

PowerEffect.OnClientEvent:Connect(function(_: any, _: any, kind: any, pos: any, extra: any)
	if type(kind) ~= "string" or string.sub(kind, 1, 6) ~= "Kraken" or typeof(pos) ~= "Vector3" or typeof(extra) ~= "Vector3" then
		return
	end
	local radius, time = extra.Y, extra.Z
	if kind == "KrakenSlam" then
		local rel = (pos - Kraken.Lair) * FLAT
		if view then
			table.insert(view.attacks, { arm = extra.X, yaw = math.atan2(-rel.X, -rel.Z), start = os.clock(), warning = time })
		end
		warn3d(pos, radius, time)
		task.wait(time)
		local dir = rel.Unit
		for i = 1, 5 do -- o tentáculo inteiro bate: água sobe ao longo dele
			local p = Kraken.Lair + dir * (30 + i * 17)
			SeaSplash.at(Vector3.new(p.X, waterAt(p.X, p.Z), p.Z), if i == 5 then 20 else 13, 16)
		end
		push(pos, radius, Kraken.Slam.Push, 55)
		sound("Ultimate", 0.9, 0.5)
	elseif kind == "KrakenInk" then
		warn3d(pos, radius, time)
		throwInk(pos, radius, time)
	elseif kind == "KrakenRoar" then
		local reach, force = extra.X, extra.Y
		if view then
			view.roar = os.clock() + time * 0.5
		end
		warn3d(pos, reach, time)
		task.wait(time)
		if view then
			view.roar = os.clock()
		end
		for i = 1, 14 do -- anel de água
			local a = i / 14 * 2 * math.pi
			local x, z = pos.X + math.cos(a) * reach * 0.7, pos.Z + math.sin(a) * reach * 0.7
			SeaSplash.at(Vector3.new(x, waterAt(x, z), z), 14, 12)
		end
		local wave = shape("RoarWave", Enum.PartType.Ball, GLOW, Enum.Material.ForceField, 0)
		wave.CFrame = CFrame.new(pos + Vector3.new(0, 25, 0))
		wave.Size = Vector3.new(20, 20, 20)
		TweenService:Create(wave, TweenInfo.new(0.7), { Size = Vector3.one * reach * 2, Transparency = 1 }):Play()
		Debris:AddItem(wave, 0.8)
		push(pos, reach, force, 45)
		sound("Awaken", 1, 0.4)
	end
end)
