--!strict
-- NadoClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > NadoClient
-- Natação livre: nada para onde a câmera olha, segura o pulo para subir, dois toques no pulo para girar, e na superfície o pulo salta
-- para fora d'água. Também bolhas, rastro nas mãos e nos pés, barra de ar, som abafado e câmera que inclina.
-- Move só o próprio personagem (dono da física); o ar e o dano são do servidor (NadoService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("NadoConfig"))
local Nado = require(Modules:WaitForChild("Nado"))
local Ajustes = require(Modules:WaitForChild("Ajustes"))
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local Colosso = require(Modules:WaitForChild("Colosso"))
local Olhar = require(Modules:WaitForChild("Olhar"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local VoidTravel = require(Modules:WaitForChild("VoidTravel"))

local player = Players.LocalPlayer
local Water, Bub = Config.Water, Config.Bubbles
local rng = Random.new()

--------------------------------------------------------------------------------
-- SONS
--------------------------------------------------------------------------------
local sounds: { [string]: Sound } = {}
for name, s in pairs(Config.Sounds) do
	local sound = Instance.new("Sound")
	sound.Name = "Nado" .. name
	sound.SoundId = s.Id
	sound.Volume = if name == "Ambience" then 0 else s.Volume
	sound.Looped = name == "Ambience"
	sound.SoundGroup = Audio.Buses.Efeitos
	sound.Parent = script
	sounds[name] = sound
end
local muffle = Instance.new("EqualizerSoundEffect") -- embaixo d'água o mundo fica abafado
muffle.Name = "Mergulho"
muffle.HighGain, muffle.MidGain, muffle.LowGain = 0, 0, 0
muffle.Enabled = false
muffle.Parent = Audio.Buses.Efeitos
local function play(name: string)
	if not player:GetAttribute("SomOff") then
		local sound = sounds[name]
		sound.PlaybackSpeed = 1 + rng:NextNumber(-0.12, 0.12)
		sound:Play()
	end
end
local deaf = 0
local function hear(under: boolean, dt: number)
	deaf += ((if under then 1 else 0) - deaf) * (1 - math.exp(-3 * dt))
	if deaf < 0.01 and not under then
		if muffle.Enabled then
			muffle.Enabled = false
			sounds.Ambience:Stop()
		end
		return
	end
	if not muffle.Enabled then
		muffle.Enabled = true
		if not player:GetAttribute("SomOff") then
			sounds.Ambience:Play()
		end
	end
	muffle.HighGain, muffle.MidGain = -26 * deaf, -7 * deaf
	sounds.Ambience.Volume = Config.Sounds.Ambience.Volume * deaf
end

--------------------------------------------------------------------------------
-- BOLHAS: peças reaproveitadas, movidas todas de uma vez
--------------------------------------------------------------------------------
type Bubble = { part: BasePart, at: Vector3, v: Vector3, size: number, age: number, life: number, phase: number, top: number }
local folder: Folder? = nil
local spare: { BasePart }, bubbles: { Bubble } = {}, {}
local moved: { BasePart }, frames: { CFrame } = {}, {}
local trailDue, breathAt = 0, 0

local function bubble(at: Vector3, v: Vector3, small: number, big: number, top: number)
	if #bubbles >= (if player:GetAttribute("FxLow") == true then Bub.MaxLow else Bub.Max) or at.Y > top - 0.1 then
		return
	end
	local home = folder
	if not home then
		home = Instance.new("Folder")
		home.Name = "BolhasDoNado"
		home.Parent = workspace
		folder = home
	end
	local part = table.remove(spare)
	if not part then
		local new = Instance.new("Part")
		new.Name = "Bolha"
		new.Shape = Enum.PartType.Ball
		new.Material = Enum.Material.SmoothPlastic
		new.Color, new.Reflectance = Bub.Color, 0.12
		new.Anchored = true
		new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = false, false, false, false
		part = new
	end
	local p = part :: BasePart
	local roll = rng:NextNumber()
	local size = small + (big - small) * roll * roll -- muitas pequenas, poucas grandes
	p.Size = Vector3.one * size
	p.Transparency = 0.45 + 0.2 * (1 - math.min(1, size / 0.3))
	p.CFrame = CFrame.new(at)
	p.Parent = home
	table.insert(bubbles, { part = p, at = at, v = v, size = size, age = 0, life = Bub.Life * rng:NextNumber(0.7, 1), phase = rng:NextNumber(0, 6.28), top = top })
end
local function burst(at: Vector3, carried: Vector3, count: number, top: number)
	for _ = 1, count do
		bubble(at + rng:NextUnitVector() * rng:NextNumber(0.2, 1.4), rng:NextUnitVector() * rng:NextNumber(2, 8) + carried * 0.4, 0.07, 0.45, top)
	end
end
local function drift(dt: number)
	if #bubbles == 0 then
		return
	end
	table.clear(moved)
	table.clear(frames)
	local drag = math.min(1, Bub.Drag * dt)
	for n = #bubbles, 1, -1 do
		local b = bubbles[n]
		b.age += dt
		b.v += (Vector3.new(0, Bub.Rise + Bub.RisePerStud * b.size, 0) - b.v) * drag
		b.at += b.v * dt
		if b.age > b.life or b.at.Y + b.size * 0.5 >= b.top then -- chegou em cima: estoura
			bubbles[n] = bubbles[#bubbles]
			bubbles[#bubbles] = nil
			b.part.Parent = nil
			table.insert(spare, b.part)
		else
			local w = 0.18 * (0.2 + 2 * b.size)
			table.insert(moved, b.part)
			table.insert(frames, CFrame.new(b.at + Vector3.new(math.sin(b.age * 4 + b.phase) * w, 0, math.cos(b.age * 2.6 + b.phase) * w)))
		end
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--------------------------------------------------------------------------------
-- RASTRO nas mãos e nos pés: de todos que nadam por perto
--------------------------------------------------------------------------------
type Wet = { trails: { Trail }, things: { Instance }, on: boolean }
local swimmers: { [Model]: Wet } = {}
local LIMBS = { "Right Arm", "Left Arm", "Right Leg", "Left Leg", "RightHand", "LeftHand", "RightFoot", "LeftFoot" }
local function dress(model: Model): Wet
	local w: Wet = { trails = {}, things = {}, on = false }
	for _, name in ipairs(LIMBS) do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Name, b.Name = "NadoA", "NadoB"
			a.Position, b.Position = Vector3.new(0, -limb.Size.Y / 2, 0.22), Vector3.new(0, -limb.Size.Y / 2, -0.22)
			a.Parent, b.Parent = limb, limb
			local t = Instance.new("Trail")
			t.Name = "RastroDoNado"
			t.Attachment0, t.Attachment1 = a, b
			t.Texture = Config.Trails.Texture
			t.Lifetime = Config.Trails.Time
			t.FaceCamera = true
			t.LightEmission, t.LightInfluence = 0.4, 0.4
			t.Color = ColorSequence.new(Color3.fromRGB(226, 246, 255))
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 1) })
			t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0) })
			t.Enabled = false
			t.Parent = limb
			table.insert(w.trails, t)
			table.insert(w.things, a)
			table.insert(w.things, b)
			table.insert(w.things, t)
		end
	end
	return w
end
local function undress(model: Model)
	local w = swimmers[model]
	swimmers[model] = nil
	for _, thing in ipairs(if w then w.things else {}) do
		thing:Destroy()
	end
end
local function trails(eye: Vector3)
	local seen: { [Model]: boolean } = {}
	for _, who in ipairs(Players:GetPlayers()) do
		local model = who.Character
		local root = model and model:FindFirstChild("HumanoidRootPart")
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		if model and hum and root and root:IsA("BasePart") and (root.Position - eye).Magnitude < Config.Trails.Range then
			local mine = who == player
			local on = if mine then Nado.Active else Nado.swims(root, hum, who, nil)
			local w = swimmers[model]
			if on or w then
				seen[model] = true
			end
			if on and not w then
				w = dress(model)
				swimmers[model] = w
			end
			if w and w.on ~= on then
				w.on = on
				for _, t in ipairs(w.trails) do
					t.Enabled = on
				end
				if not mine and math.abs(root.AssemblyLinearVelocity.Y) > Water.Splash then -- os outros também espirram água
					local p = root.Position
					SeaSplash.at(Vector3.new(p.X, Nado.surface(p) or p.Y, p.Z), 3, 14)
				end
			end
		end
	end
	for model in pairs(swimmers) do
		if not seen[model] then
			undress(model)
		end
	end
end

--------------------------------------------------------------------------------
-- BARRA DE AR ao lado da cabeça e aviso vermelho nas bordas: só aparecem quando falta ar
--------------------------------------------------------------------------------
local playerGui = player:WaitForChild("PlayerGui")
local gauge = Instance.new("BillboardGui")
gauge.Name = "BarraDeAr"
gauge.Size = UDim2.fromOffset(13, 96)
gauge.StudsOffset = Vector3.new(3.6, -0.7, 0)
gauge.AlwaysOnTop = true
gauge.ResetOnSpawn = false
gauge.Enabled = false
local track = Instance.new("CanvasGroup")
track.Name = "Fundo"
track.Size = UDim2.fromScale(1, 1)
track.BackgroundColor3, track.BackgroundTransparency = Color3.fromRGB(12, 20, 28), 0.3
track.GroupTransparency = 1
track.Parent = gauge
local rim = Instance.new("UIStroke")
rim.Color, rim.Thickness = Color3.fromRGB(18, 48, 92), 2
rim.Parent = track
local fill = Instance.new("Frame")
fill.Name = "Ar"
fill.AnchorPoint, fill.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -3)
fill.Size = UDim2.new(1, -6, 1, -6)
fill.BorderSizePixel = 0
fill.Parent = track
for _, frame in ipairs({ track, fill } :: { GuiObject }) do
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = frame
end
gauge.Parent = playerGui

local warn = Instance.new("ScreenGui")
warn.Name = "AvisoDeAr"
warn.IgnoreGuiInset, warn.ResetOnSpawn = true, false
warn.DisplayOrder = -5
warn.Enabled = false
local edge = Instance.new("ImageLabel")
edge.Name = "Borda"
edge.Size = UDim2.fromScale(1, 1)
edge.BackgroundTransparency = 1
edge.Image, edge.ImageColor3, edge.ImageTransparency = Config.Vignette, Color3.fromRGB(120, 10, 8), 1
edge.Parent = warn
warn.Parent = playerGui

local air, shown = 1, 0
local function lungsUi(head: BasePart?, now: number, dt: number)
	local v = player:GetAttribute("Ar")
	local real = if type(v) == "number" then v else 1
	air += (real - air) * (1 - math.exp(-6 * dt)) -- o servidor manda em degraus; a barra desliza
	shown += ((if real < 0.995 and head then 1 else 0) - shown) * (1 - math.exp(-5 * dt))
	gauge.Enabled = shown > 0.02 and head ~= nil
	local strain = math.clamp(1 - air / Config.Breath.Low, 0, 1)
	if gauge.Enabled then
		gauge.Adornee = head
		track.GroupTransparency = 1 - shown
		fill.Size = UDim2.new(1, -6, math.clamp(air, 0, 1), -6 * math.clamp(air, 0, 1))
		fill.BackgroundColor3 = Nado.color(air)
		rim.Color = Color3.fromRGB(18, 48, 92):Lerp(Config.Breath.Critical, strain * (0.5 + 0.5 * math.sin(now * 7)))
	end
	warn.Enabled = strain > 0.01 and head ~= nil
	if warn.Enabled then
		edge.ImageTransparency = 1 - strain * (0.6 + 0.15 * math.sin(now * 5)) * (0.4 + 0.6 * Ajustes.flash())
	end
end

--------------------------------------------------------------------------------
-- O NADO
--------------------------------------------------------------------------------
type Body = { model: Model, root: BasePart, hum: Humanoid, head: BasePart?, pin: Attachment, push: LinearVelocity, turn: AlignOrientation, params: RaycastParams }
local me: Body? = nil
local swim = Nado.state()
local held, leaveUntil = false, 0
local roll = 0

local function setup(model: Model)
	local hum = model:WaitForChild("Humanoid", 15)
	local root = model:WaitForChild("HumanoidRootPart", 15)
	local head = model:WaitForChild("Head", 15)
	if model ~= player.Character or not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) -- quem nada agora é este script
	for _, state in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll }) do -- o Roblox derrubava o boneco sozinho num tranco ou numa beirada
		hum:SetStateEnabled(state, false)
	end
	local pin = Instance.new("Attachment")
	pin.Name = "NadoCentro"
	pin.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Name = "NadoImpulso"
	push.Attachment0 = pin
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	push.MaxForce = Config.Move.Force
	push.Enabled = false
	push.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Name = "NadoGiro"
	turn.Attachment0 = pin
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.MaxTorque = Config.Move.Force
	turn.Responsiveness = Config.Move.Turn
	turn.Enabled = false
	turn.Parent = root
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true
	me = { model = model, root = root, hum = hum, head = if head and head:IsA("BasePart") then head else nil, pin = pin, push = push, turn = turn, params = params }
	Nado.Active, held = false, false
	swim = Nado.state()
end
player.CharacterAdded:Connect(setup)
player.CharacterRemoving:Connect(function(model: Model)
	undress(model)
	if me and me.model == model then
		me = nil
		Nado.Active = false
	end
end)
if player.Character then
	task.spawn(setup, player.Character)
end

local function splash(b: Body, top: number, size: number)
	local p = b.root.Position
	SeaSplash.at(Vector3.new(p.X, top, p.Z), size, 16)
	play("Splash")
end
local function begin(b: Body, top: number)
	Nado.Active = true
	swim = Nado.state()
	b.hum.AutoRotate = false
	b.hum:ChangeState(Enum.HumanoidStateType.Physics)
	local v = b.root.AssemblyLinearVelocity
	local fall = -v.Y
	b.root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, -Water.Plunge), v.Z)
	b.push.VectorVelocity = b.root.AssemblyLinearVelocity
	b.turn.CFrame = b.root.CFrame.Rotation
	b.push.Enabled, b.turn.Enabled = true, true
	if fall > Water.Splash then
		splash(b, top, math.clamp(fall / 16, 2.5, 6))
		burst(b.root.Position, b.root.AssemblyLinearVelocity, Bub.Entry, top)
		CameraFov.punch(Config.Camera.EntryPunch, 0.45)
	end
end
local function finish(b: Body, leap: boolean)
	Nado.Active = false
	b.push.Enabled, b.turn.Enabled = false, false
	b.hum.AutoRotate = true
	CameraFov.set("Nado", 0, 3)
	if b.hum.Health > 0 and not b.hum.SeatPart and not b.hum.PlatformStand then
		-- em pé de novo, virado para o mesmo lado
		local look = b.root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.05 and not b.root.Anchored then
			b.root.CFrame = CFrame.lookAt(b.root.Position, b.root.Position + look)
			b.root.AssemblyAngularVelocity = Vector3.zero
		end
		b.hum:ChangeState(if leap then Enum.HumanoidStateType.Jumping else Enum.HumanoidStateType.Freefall)
	end
end

-- o pulo: teclado, controle ou o botão da tela (o próprio Roblox liga Humanoid.Jump)
local function rising(hum: Humanoid): boolean
	if hum.Jump then
		return true
	end
	return UserInputService:GetFocusedTextBox() == nil and (UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA))
end

local drownAt, trailClock = 0, 0
local function effects(b: Body, r: Nado.Result, top: number, now: number, dt: number)
	local root, head = b.root, b.head
	local v = r.velocity
	trailDue += math.min(Bub.Trail.Most, Bub.Trail.Base + v.Magnitude * Bub.Trail.PerStud) * dt
	while trailDue >= 1 do
		trailDue -= 1
		bubble(root.CFrame:PointToWorldSpace(Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1.5, 1.5), rng:NextNumber(-0.6, 0.6))), v * -0.05 + rng:NextUnitVector() * 0.5, Bub.Trail.Small, Bub.Trail.Big, top)
	end
	if r.spun then
		burst(root.Position, v, Bub.Spin, top)
		CameraFov.punch(Config.Camera.SpinPunch, 0.5)
	end
	if not head or head.Position.Y > top - Config.Breath.Under then
		breathAt = 0
		return
	end
	if breathAt == 0 then
		breathAt = now + rng:NextNumber(Bub.Breath.Every[1], Bub.Breath.Every[2])
	elseif now >= breathAt then -- soltou o ar pela boca
		breathAt = now + rng:NextNumber(Bub.Breath.Every[1], Bub.Breath.Every[2])
		local mouth, look = head.CFrame:PointToWorldSpace(Vector3.new(0, -0.15, -0.6)), head.CFrame.LookVector
		for _ = 1, rng:NextInteger(Bub.Breath.Min, Bub.Breath.Max) do
			bubble(mouth + rng:NextUnitVector() * 0.2, look * rng:NextNumber(1, 2.5) + Vector3.new(0, rng:NextNumber(0.5, 2.5), 0), Bub.Breath.Small, Bub.Breath.Big, top)
		end
		play("Bubbles")
	end
	if player:GetAttribute("Ar") == 0 and now > drownAt then
		drownAt = now + 1.6
		play("Drowning")
	end
end

local function step(b: Body, now: number, dt: number)
	local root, hum = b.root, b.hum
	local top = Nado.surface(root.Position)
	local can = top ~= nil and Nado.free(root, hum, player) and not Colosso.active(player)
	if not can or not top then
		if Nado.Active then
			finish(b, false)
		end
		return
	end
	local depth = top - root.Position.Y
	if not Nado.Active then
		if depth < Water.Enter or now < leaveUntil then
			return
		end
		begin(b, top)
	end
	local up = rising(hum)
	if up ~= held then
		held = up
		if up then
			Nado.press(swim, now)
		else
			Nado.letGo(swim, now)
		end
	end
	if depth < Water.Near then -- chegou no raso: volta a andar
		local floor = workspace:Raycast(root.Position, Vector3.new(0, -4, 0), b.params)
		if floor and top - floor.Position.Y < Water.Shallow then
			finish(b, false)
			return
		end
	end
	if depth < -1.5 then -- uma onda ou um golpe jogou o corpo para fora
		finish(b, false)
		return
	end
	local stun = player:GetAttribute("StunUntil")
	local still = type(stun) == "number" and stun > workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local r = Nado.step(swim, {
		now = now, dt = dt, go = if still then Vector3.zero else hum.MoveDirection, camera = if camera then camera.CFrame else root.CFrame,
		velocity = root.AssemblyLinearVelocity, up = up and not still, depth = depth, speed = Nado.speed(hum.WalkSpeed), air = air,
	})
	if r.leap then
		leaveUntil = now + 0.25
		local v = r.velocity
		finish(b, true)
		root.AssemblyLinearVelocity = v
		splash(b, top, 3)
		return
	end
	Nado.Look = r.facing.LookVector
	b.push.VectorVelocity = r.velocity
	b.turn.CFrame, b.turn.Responsiveness = r.facing, r.turn
	local Cam = Config.Camera
	local pace = math.clamp((r.velocity.Magnitude - 5) / 16, 0, 1)
	CameraFov.set("Nado", (if up then Cam.Ascend elseif r.afloat then 0 else Cam.Speed * pace) + Cam.Strain * math.clamp(1 - air / Config.Breath.Low, 0, 1), 2.5)
	roll += ((if r.afloat then 0 else -r.strafe * Cam.Roll) - roll) * (1 - math.exp(-3.5 * dt))
	effects(b, r, top, now, dt)
end

-- a câmera deita um pouco para o lado em que se nada. Depois da câmera padrão e nunca durante uma cena
RunService:BindToRenderStep("NadoCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if math.abs(roll) > 0.001 and camera and not CameraCine.Active and not VoidTravel.Active and not Olhar.At and not Ajustes.calm() then
		camera.CFrame *= CFrame.Angles(0, 0, roll)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local b = me
	if b and b.root.Parent then
		step(b, now, dt)
	end
	if not Nado.Active then
		roll *= math.exp(-6 * dt)
	end
	drift(dt)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local over = Nado.surface(eye)
	hear(over ~= nil and eye.Y < over - 0.3, dt)
	lungsUi(if b and b.hum.Health > 0 then b.head else nil, now, dt)
	trailClock += dt
	if trailClock > 0.1 then
		trailClock = 0
		trails(eye)
	end
end)
