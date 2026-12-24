--!strict
-- FoxClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > FoxClient
-- Desenha e anima a raposa Enko: corpo com nove caudas (FoxPose), aura de fogo e fumaça, avisos no chão e os efeitos de cada golpe.
-- O dano é todo do servidor (FoxBoss); aqui só ficam o desenho e o empurrão no personagem desta tela.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))
local FoxPose = require(Modules:WaitForChild("FoxPose"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Formas = require(Modules:WaitForChild("VfxFormas"))
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent
local kit = Vfx.kit
local TEX = kit.TEX

local player = Players.LocalPlayer
local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local FLAT = V(1, 0, 1)
local FIRE, RED, DANGER, SMOKE, DUST = rgb(255, 128, 40), rgb(255, 50, 30), rgb(255, 60, 40), rgb(46, 30, 34), rgb(150, 116, 88)
local SHOW, HIDE = 620, 700

local folder = Instance.new("Folder")
folder.Name = "FoxFx"
folder.Parent = workspace

local function shape(name: string, kind: Enum.PartType, color: Color3, material: Enum.Material, transparency: number, size: Vector3, cf: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = kind
	p.Color, p.Material, p.Transparency = color, material, transparency
	p.Size, p.CFrame = size, cf
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = folder
	Debris:AddItem(p, life)
	return p
end
local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Linear), goal):Play()
end

--------------------------------------------------------------------------------
-- AVISOS NO CHÃO: a borda mostra onde vai pegar; o miolo cresce e encosta na borda na hora do golpe
--------------------------------------------------------------------------------
local LYING = CFrame.Angles(0, 0, math.rad(90))
local function warnCircle(spot: Vector3, radius: number, time: number)
	local cf = CF(spot + V(0, 0.7, 0)) * LYING
	shape("Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.ForceField, 0, V(7, radius * 2, radius * 2), cf + V(0, 2.4, 0), time)
	shape("Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.Neon, 0.86, V(0.3, radius * 2, radius * 2), cf, time)
	local core = shape("Warning", Enum.PartType.Cylinder, FIRE, Enum.Material.Neon, 0.62, V(0.44, 2, 2), cf, time)
	tween(core, time, { Size = V(0.44, radius * 2, radius * 2) })
end
local function warnLane(from: Vector3, goal: Vector3, width: number, time: number)
	local rel = (goal - from) * FLAT
	local cf = CFrame.lookAt(from + V(0, 0.8, 0), from + rel + V(0, 0.8 + goal.Y - from.Y, 0))
	shape("Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0.82, V(width, 0.3, rel.Magnitude), cf * CF(0, 0, -rel.Magnitude / 2), time)
	local core = shape("Warning", Enum.PartType.Block, FIRE, Enum.Material.Neon, 0.55, V(width * 0.86, 0.44, 1), cf, time)
	tween(core, time, { Size = V(width * 0.86, 0.44, rel.Magnitude), CFrame = cf * CF(0, 0, -rel.Magnitude / 2) })
	for side = -1, 1, 2 do
		shape("Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0.1, V(0.5, 0.6, rel.Magnitude), cf * CF(side * width / 2, 0, -rel.Magnitude / 2), time)
	end
end

-- empurrão no MEU personagem (cada cliente é dono da própria física); quem está com escudo de poder não sai do lugar
local function push(from: Vector3, radius: number, force: number, lift: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local away = root.Position - from
	if (away * FLAT).Magnitude > radius or math.abs(away.Y) > 45 or ((player:GetAttribute("ShieldUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		return
	end
	local dir = if (away * FLAT).Magnitude > 0.5 then (away * FLAT).Unit else V(1, 0, 0)
	root.AssemblyLinearVelocity = dir * force + V(0, lift, 0)
end

local function dustCloud(ground: Vector3, size: number, count: number)
	local a = kit.at(kit.anchor(CF(ground + V(0, 1.5, 0)), 4))
	kit.emitter(a, TEX.smoke, DUST, { Color = ColorSequence.new(rgb(168, 130, 98), rgb(84, 66, 54)), Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(size * 0.4, size * 1.5), SpreadAngle = Vector2.new(80, 80), EmissionDirection = Enum.NormalId.Top, Drag = 3.4,
		Size = kit.seq(0, size * 0.2, 0.3, size * 0.5, 1, size * 0.75), Transparency = kit.seq(0, 0.3, 0.5, 0.5, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(count)
end

--------------------------------------------------------------------------------
-- A RAPOSA
--------------------------------------------------------------------------------
type View = {
	model: Model, rig: FoxPose.Rig, state: FoxPose.State, goal: FoxPose.State, foot: CFrame, aura: { ParticleEmitter }, rates: { number }, light: PointLight,
	jump: { from: Vector3, to: Vector3, start: number, crouch: number, time: number }?, rush: { from: Vector3, to: Vector3, start: number }?, claw: number, roar: number, charge: number, died: number,
}
local view: View? = nil
local building = false

local function burning(host: BasePart, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	for key, value in pairs(props) do
		(e :: any)[key] = value
	end
	e.Parent = host
	return e
end

local function open(model: Model, root: BasePart): View
	local rig = FoxPose.new(FoxConfig.Size, folder)
	local aura, rates = {}, {}
	local function add(e: ParticleEmitter)
		table.insert(aura, e)
		table.insert(rates, e.Rate)
	end
	local body = rig.Parts[rig.Bones.Body.n]
	add(burning(body, "rbxasset://textures/particles/fire_main.dds", { Color = ColorSequence.new(rgb(255, 170, 70), rgb(255, 50, 20)), Rate = 16, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(4, 9), Size = NumberSequence.new(6, 1), LightEmission = 1, LightInfluence = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.72), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 9, 0), SpreadAngle = Vector2.new(180, 180) }))
	add(burning(body, "rbxasset://textures/particles/smoke_main.dds", { Color = ColorSequence.new(SMOKE), Rate = 8, Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(3, 7), Size = NumberSequence.new(5, 15), LightInfluence = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 7, 0), SpreadAngle = Vector2.new(180, 180) }))
	add(burning(body, "rbxasset://textures/particles/sparkles_main.dds", { Color = ColorSequence.new(rgb(255, 200, 90), rgb(255, 70, 20)), Rate = 22, Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(5, 14), Size = NumberSequence.new(0.7, 0), LightEmission = 1, LightInfluence = 0,
		Acceleration = V(0, 6, 0), SpreadAngle = Vector2.new(180, 180), Drag = 1 }))
	for _, tail in ipairs(rig.Tails) do -- uma chama na ponta de cada cauda
		add(burning(rig.Parts[tail.first + FoxConfig.TailSegments - 1], "rbxasset://textures/particles/fire_main.dds", { Color = ColorSequence.new(rgb(255, 190, 90), rgb(255, 40, 20)), Rate = 9, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 4), Size = NumberSequence.new(4.4, 0.6),
			LightEmission = 1, LightInfluence = 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 8, 0) }))
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = FIRE, 46, 1.2, false
	light.Parent = body
	return { model = model, rig = rig, state = FoxPose.blank(), goal = FoxPose.blank(), foot = root.CFrame * CF(0, -FoxConfig.BodyHeight, 0), aura = aura, rates = rates, light = light, jump = nil, rush = nil, claw = -9, roar = -9, charge = -9, died = 0 }
end

local EASE: { [string]: number } = { walk = 6, jaw = 14, crouch = 9, air = 12, claw = 40, roar = 10, charge = 6, dash = 14, rage = 1.5, sleep = 2.5, fall = 3, look = 6, nod = 6 }
local function draw(v: View, root: BasePart, eye: Vector3, dt: number, now: number)
	local mode = v.model:GetAttribute("Fox")
	local alive = v.model:GetAttribute("Alive") ~= false
	local rage = v.model:GetAttribute("Enraged") == true
	local g, s = v.goal, v.state
	local target = root.CFrame * CF(0, -FoxConfig.BodyHeight, 0)
	local moved = ((target.Position - v.foot.Position) * FLAT).Magnitude
	for key in pairs(EASE) do
		(g :: any)[key] = 0
	end
	g.rage = if rage then 1 else 0
	g.sleep = if mode == "Dorme" then 1 else 0
	g.walk = if mode == "Anda" then math.clamp(moved * 0.5, 0, 1) else 0
	-- salto e investida: o caminho é o mesmo do servidor, mas desenhado a cada quadro
	local jump, rush = v.jump, v.rush
	if jump then
		local t = now - jump.start
		if t < jump.crouch then
			g.crouch = 1
		elseif t < jump.time then
			local k = (t - jump.crouch) / (jump.time - jump.crouch)
			target = target.Rotation + jump.from:Lerp(jump.to, k) + V(0, 4 * k * (1 - k) * FoxConfig.Leap.Height, 0)
			v.foot = target
			g.air = 1 - k * 0.7
			g.jaw = 0.8
		elseif t < jump.time + 0.5 then
			target = target.Rotation + jump.to
			g.crouch = 1
		else
			v.jump = nil
		end
	elseif rush then
		local t = now - rush.start
		if t < FoxConfig.Dash.Warning then
			g.crouch, g.jaw = 0.8, 0.5
		elseif t < FoxConfig.Dash.Warning + FoxConfig.Dash.Time + 0.12 then
			local k = math.clamp((t - FoxConfig.Dash.Warning) / FoxConfig.Dash.Time, 0, 1)
			target = target.Rotation + rush.from:Lerp(rush.to, k)
			v.foot = target
			g.dash, g.jaw = 1, 1
		else
			v.rush = nil
		end
	end
	local since = now - v.claw
	if since < 0.8 then -- ergue devagar (tempo negativo = antes do golpe) e desce de uma vez
		g.claw = if since < -0.14 then 0.5 else 1
		g.jaw = 0.6
	end
	local howl = now - v.roar
	if howl > -0.9 and howl < 1.1 then
		g.roar = if howl < 0 then 0.25 else 1
		g.jaw = if howl < 0 then 0.3 else 1
	end
	if mode == "Furia" then
		g.roar, g.jaw = 1, 1
	end
	local load = now - v.charge
	if load < FoxConfig.Sphere.Charge + 0.5 then
		g.charge, g.jaw = 1, 1
	end
	if not alive then
		v.died += dt
		g.fall, g.jaw = 1, 0.4
	end
	-- a cabeça acompanha quem está nesta tela
	local at = v.foot:PointToObjectSpace(eye)
	if alive and mode ~= "Dorme" and at.Z < 0 then
		g.look = math.clamp(math.atan2(-at.X, -at.Z), -0.6, 0.6) * (1 - g.roar)
	end
	for key, speed in pairs(EASE) do
		(s :: any)[key] += ((g :: any)[key] - (s :: any)[key]) * math.min(1, dt * speed)
	end
	v.foot = v.foot:Lerp(target, math.min(1, dt * 9))
	s.phase += dt * (5 + moved * 0.6) * s.walk
	local parts, frames = FoxPose.pose(v.rig, v.foot, now, s)
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- aura: mais fogo na fúria; some quando ela dorme ou cai
	local power = (if rage then 2.4 else 1) * (1 - s.sleep * 0.8) * (if alive then 1 else math.max(0, 1 - v.died)) * Graphics.Current.Effects
	for i, e in ipairs(v.aura) do
		e.Rate = v.rates[i] * power
	end
	v.light.Brightness = 1.2 * power + s.charge * 2
	v.light.Color = FIRE:Lerp(RED, s.rage)
end

local function close(v: View)
	FoxPose.destroy(v.rig)
	view = nil
end

local enemies = workspace:WaitForChild("Enemies")
local function find(): (Model?, BasePart?)
	for _, m in ipairs(enemies:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("EnemyId") == FoxConfig.Id and m.PrimaryPart then
			return m, m.PrimaryPart
		end
	end
	return nil, nil
end

local searched = 0
RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, os.clock()
	local v = view
	if v then
		local root = v.model.PrimaryPart
		if not v.model.Parent or not root or (root.Position - eye).Magnitude > HIDE then
			close(v)
		else
			draw(v, root, eye, math.min(dt, 0.1), now)
		end
	elseif not building and now - searched > 0.5 then
		searched = now
		local model, root = find()
		if model and root and (root.Position - eye).Magnitude < SHOW then
			building = true
			task.spawn(function() -- a primeira vez monta a malha
				local made = open(model, root)
				if model.Parent then
					view = made
				else
					FoxPose.destroy(made.rig)
				end
				building = false
			end)
		end
	end
end)

--------------------------------------------------------------------------------
-- GOLPES
--------------------------------------------------------------------------------
local EFFECT: { [string]: (Vector3, Vector3) -> () } = {}

function EFFECT.FoxClaw(spot, extra)
	local yaw, radius, time = extra.X, extra.Y, extra.Z
	if view then
		view.claw = os.clock() + time
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	local facing = CF(spot) * CFrame.Angles(0, yaw, 0)
	for i = -1, 1 do -- três rasgos de fogo no ar e no chão
		local cut = facing * CF(i * 7, 7 - math.abs(i) * 1.5, 0) * CFrame.Angles(math.rad(62), 0, math.rad(-22))
		Formas.arc(kit.anchor(cut, 0.6), CFrame.Angles(0, 0, math.rad(90)), radius * 0.8, 0.3, 2.3, 3.4, FIRE, 0.05, 0.4)
		local scar = shape("ClawScar", Enum.PartType.Block, FIRE, Enum.Material.Neon, 0.1, V(1.5, 0.3, radius * 1.5), facing * CF(i * 6.5, 0.4, 0) * CFrame.Angles(0, math.rad(12), 0), 1.6)
		tween(scar, 1.5, { Color = SMOKE, Transparency = 1, Size = V(0.2, 0.3, radius * 1.5) })
	end
	kit.rocks(spot, 8, 9, 1.8)
	kit.embers(spot + V(0, 2, 0), FIRE, 34, 30, -8)
	dustCloud(spot, 12, 14)
	push(spot, radius, FoxConfig.Claw.Push, FoxConfig.Claw.Lift)
	Audio.play("Slam", 0.7, 1.15, spot)
end

function EFFECT.FoxRoar(spot, extra)
	local radius, time = extra.Y, extra.Z
	if view then
		view.roar = os.clock() + time
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	local up = spot + V(0, 20, 0)
	for i = 0, 2 do -- ondas de choque, uma atrás da outra
		task.delay(i * 0.14, function()
			local wave = shape("RoarWave", Enum.PartType.Ball, if i == 1 then RED else FIRE, Enum.Material.ForceField, 0, V(16, 16, 16), CF(up), 0.8)
			tween(wave, 0.7, { Size = Vector3.one * radius * 2, Transparency = 1 }, Enum.EasingStyle.Quad)
			kit.groundRing(spot + V(0, 0.5, 0), if i == 1 then RED else rgb(255, 220, 170), radius, 0.6, 1.4)
		end)
	end
	Formas.windDome(spot + V(0, 2, 0), radius * 0.9, 18, 1.6, rgb(255, 214, 170), 0.9)
	kit.cracks(spot, radius * 0.6, FIRE, 9, 2)
	dustCloud(spot, 22, 24)
	push(spot, radius, FoxConfig.Roar.Push, FoxConfig.Roar.Lift)
	Audio.play("Roar", 1, 0.62, up)
end

function EFFECT.FoxLeap(spot, extra)
	local crouch, radius, time = extra.X, extra.Y, extra.Z
	if view then
		view.jump = { from = view.foot.Position, to = spot, start = os.clock(), crouch = crouch, time = time }
		task.delay(crouch, dustCloud, view.foot.Position, 14, 14)
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	Formas.starburst(spot + V(0, 4, 0), 9, FIRE, 0.25)
	Formas.crater(spot, radius * 0.7, FIRE, 4)
	Formas.windDome(spot + V(0, 1, 0), radius * 1.1, 16, 1.4, rgb(255, 224, 190), 0.8)
	kit.groundRing(spot + V(0, 0.5, 0), rgb(255, 230, 190), radius * 1.3, 0.5, 2)
	kit.rocks(spot, 13, 16, 2.6)
	dustCloud(spot, 24, 30)
	push(spot, radius, FoxConfig.Leap.Push, FoxConfig.Leap.Lift)
	Audio.play("Blast", 0.9, 0.8, spot)
end

-- a esfera: núcleo escuro, casca de fogo e fagulhas que são sugadas para dentro
local function sphere(at: Vector3, size: number): (Part, Part, Part)
	local core = shape("SphereCore", Enum.PartType.Ball, rgb(58, 8, 16), Enum.Material.SmoothPlastic, 0, Vector3.one * size * 0.8, CF(at), 8)
	local shell = shape("SphereShell", Enum.PartType.Ball, RED, Enum.Material.Neon, 0.55, Vector3.one * size, CF(at), 8)
	local glow = shape("SphereGlow", Enum.PartType.Ball, FIRE, Enum.Material.ForceField, 0, Vector3.one * size * 1.3, CF(at), 8)
	return core, shell, glow
end
local held: { Part } = {}

function EFFECT.FoxCharge(foot, extra)
	local size, time = extra.Y, extra.Z
	local start = os.clock()
	if view then
		view.charge = start
	end
	Audio.play("Ultimate", 0.8, 0.6, foot)
	local yaw = extra.X
	local function mouth(): Vector3
		local v = view
		local head = if v then v.rig.Frames.Head else nil
		return if head then (head * V(0, -3, -20 * FoxConfig.Size)) :: Vector3 else (CF(foot) * CFrame.Angles(0, yaw, 0) * FoxConfig.Mouth) :: Vector3
	end
	local core, shell, glow = sphere(mouth(), 0.5)
	held = { core, shell, glow }
	local a = Instance.new("Attachment")
	a.Parent = core
	kit.emitter(a, TEX.glow, FIRE, { Rate = 60, Lifetime = NumberRange.new(0.45, 0.7), Speed = NumberRange.new(-34, -22), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, 1.6, 1, 0.2), Transparency = kit.seq(0, 1, 0.3, 0.1, 1, 0), LightEmission = 1 })
	kit.light(core, RED, 44, time)
	while true do -- cresce aos poucos e treme cada vez mais
		local k = math.clamp((os.clock() - start) / time, 0, 1)
		if k >= 1 or held[1] ~= core then
			break
		end
		local s = size * (0.08 + 0.92 * k * k) * (1 + math.sin(os.clock() * 40) * 0.04 * k)
		local cf = CF(mouth()) * CFrame.Angles(os.clock() * 3, os.clock() * 4, 0)
		core.Size, shell.Size, glow.Size = Vector3.one * s * 0.8, Vector3.one * s, Vector3.one * s * 1.35
		core.CFrame, shell.CFrame, glow.CFrame = cf, cf, cf
		task.wait()
	end
	task.wait(0.5)
	if held[1] == core then -- o tiro não veio (ela caiu ou ficou presa): a esfera se apaga
		held = {}
		for _, p in ipairs({ core, shell, glow }) do
			tween(p, 0.3, { Size = Vector3.one * 0.5, Transparency = 1 })
			Debris:AddItem(p, 0.35)
		end
	end
end

function EFFECT.FoxShot(goal, from)
	local parts = held
	held = {}
	if #parts == 0 then
		parts = { sphere(from, FoxConfig.Sphere.Core) }
	end
	local start = parts[1].Position
	local path = goal - start
	local time = math.max(0.05, (goal - from).Magnitude / FoxConfig.Sphere.Speed)
	if path.Magnitude > 1 then
		Formas.thrust(start, path.Unit, 40, 8, FIRE, 0.35)
	end
	Audio.play("Blast", 0.7, 1.3, start)
	for _, p in ipairs(parts) do
		tween(p, time, { CFrame = CF(goal) })
		Debris:AddItem(p, time + 0.05)
	end
	local began = os.clock()
	while os.clock() - began < time do -- rastro de fogo
		local at = start:Lerp(goal, math.min(1, (os.clock() - began) / time))
		local puff = shape("SphereTrail", Enum.PartType.Ball, FIRE, Enum.Material.Neon, 0.4, Vector3.one * FoxConfig.Sphere.Core * 0.8, CF(at), 0.5)
		tween(puff, 0.45, { Size = Vector3.one * 0.5, Transparency = 1, Color = RED })
		task.wait(0.03)
	end
end

function EFFECT.FoxBurst(ground, extra)
	local radius, life = extra.Y, extra.Z
	Formas.starburst(ground + V(0, 8, 0), 15, FIRE, 0.35)
	for i, look in ipairs({ { rgb(255, 244, 214), 0.5, 0.3 }, { FIRE, 0.86, 0.55 }, { RED, 1.12, 0.8 } }) do -- bolas de fogo uma dentro da outra
		local ball = shape("Fireball", Enum.PartType.Ball, look[1] :: Color3, Enum.Material.Neon, 0.1 + i * 0.15, V(6, 6, 6), CF(ground + V(0, 4, 0)), look[3] :: number + 0.1)
		tween(ball, look[3] :: number, { Size = Vector3.one * radius * 1.7 * (look[2] :: number), Transparency = 1 }, Enum.EasingStyle.Quart)
	end
	Formas.crater(ground, radius * 0.62, RED, life) -- fica um tempo no chão e some
	Formas.windDome(ground + V(0, 2, 0), radius * 1.4, 22, 2, rgb(255, 210, 160), 1.1)
	Formas.meteors(ground + V(0, 4, 0), FIRE, 14, 62, 1.6, ground.Y)
	for i = 0, 2 do
		task.delay(i * 0.1, kit.groundRing, ground + V(0, 0.6, 0), if i == 1 then RED else rgb(255, 226, 180), radius * (1 + i * 0.35), 0.7, 2.6)
	end
	kit.cracks(ground, radius, RED, 12, 3)
	kit.rocks(ground, 16, 22, 3)
	kit.embers(ground + V(0, 3, 0), FIRE, 90, 60, -10)
	dustCloud(ground, 34, 40)
	push(ground, radius, FoxConfig.Sphere.Push, FoxConfig.Sphere.Lift)
	Audio.play("Blast", 1, 0.55, ground)
end

function EFFECT.FoxDash(goal, extra)
	local from = V(extra.X, goal.Y, extra.Z)
	local width = extra.Y
	local c = FoxConfig.Dash
	if view then
		from = V(extra.X, view.foot.Position.Y, extra.Z)
		view.rush = { from = from, to = goal, start = os.clock() }
	end
	warnLane(from, goal, width, c.Warning)
	task.wait(c.Warning)
	local rel = goal - from
	if rel.Magnitude < 1 then
		return
	end
	local dir = rel.Unit
	Formas.thrust(from + V(0, 14, 0), dir, rel.Magnitude, 14, FIRE, 0.4)
	Audio.play("Dash", 1, 0.6, from)
	for i = 0, 5 do
		local p = from + rel * i / 5
		task.delay(c.Time * i / 5, function()
			dustCloud(p, 11, 7)
			kit.embers(p + V(0, 5, 0), FIRE, 12, 24, -6)
		end)
	end
	-- pega de raspão: o empurrão é para o lado de fora da faixa
	task.wait(c.Time * 0.5)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local flat = (root.Position - from) * FLAT
		local along = flat:Dot(dir)
		if along > -8 and along < rel.Magnitude + 10 and (flat - dir * along).Magnitude < width / 2 then
			push(from + dir * along - dir * 3, width, c.Push, c.Lift)
		end
	end
end

PowerEffect.OnClientEvent:Connect(function(_: any, _: any, kind: any, pos: any, extra: any)
	local play = if type(kind) == "string" then EFFECT[kind] else nil
	if play and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" then
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - pos).Magnitude < SHOW then
			play(pos, extra)
		end
	end
end)
