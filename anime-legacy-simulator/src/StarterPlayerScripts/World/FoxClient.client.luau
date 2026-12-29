--!strict
-- FoxClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > FoxClient
-- Desenha e anima a raposa Enko: corpo com nove caudas (FoxPose), aura de fogo e fumaça, avisos no chão e os efeitos de cada golpe.
-- O dano é todo do servidor (FoxBoss); aqui só ficam o desenho e o empurrão no personagem desta tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local Fogo = require(Modules:WaitForChild("Fogo"))
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))
local FoxPose = require(Modules:WaitForChild("FoxPose"))
local GroundWarn = require(Modules:WaitForChild("GroundWarn"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Formas = require(Modules:WaitForChild("VfxFormas"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local OrbeRachada = require(Modules:WaitForChild("OrbeRachada"))
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent
local kit = Vfx.kit
local TEX = kit.TEX

local player = Players.LocalPlayer
local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local FLAT = V(1, 0, 1)
local FIRE, RED, SMOKE, DUST = rgb(255, 128, 40), rgb(255, 50, 30), rgb(46, 30, 34), rgb(150, 116, 88)
local SHOW, HIDE = 1500, 1650

local folder = Instance.new("Folder")
folder.Name = "FoxFx"
folder.Parent = workspace

local function shape(name: string, kind: Enum.PartType, color: Color3, material: Enum.Material, transparency: number, size: Vector3, cf: CFrame, life: number): Part
	return GroundWarn.shape(folder, name, kind, color, material, transparency, size, cf, life)
end
local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Linear), goal):Play()
end

local function warnCircle(spot: Vector3, radius: number, time: number)
	GroundWarn.circle(folder, spot, radius, time)
end

-- empurrão no MEU personagem (cada cliente é dono da própria física); quem está com escudo de poder não sai do lugar
local function push(from: Vector3, radius: number, force: number, lift: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local away = root.Position - from
	if (away * FLAT).Magnitude > radius or math.abs(away.Y) > 60 or ((player:GetAttribute("ShieldUntil") or 0) :: number) > workspace:GetServerTimeNow() then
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
	model: Model, rig: FoxPose.Rig, state: FoxPose.State, goal: FoxPose.State, foot: CFrame, aura: { ParticleEmitter }, rates: { number }, light: PointLight, shadow: Part,
	jump: { from: Vector3, to: Vector3, start: number, crouch: number, time: number }?, rush: { from: Vector3, to: Vector3, start: number }?, claw: number, pound: number, roar: number, charge: number, died: number, howled: number,
	volley: { start: number, charge: number, gap: number, count: number }?, sky: number, sweep: { start: number, from: number, to: number }?, -- a rajada, a chuva e o raio
}
local view: View? = nil
local building = false

local function burning(host: BasePart, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	for key, value in pairs(props) do
		(e :: any)[key] = value
	end
	if Fogo.is(texture) then
		Fogo.dress(e)
	end
	e.Parent = host
	return e
end

local function open(model: Model, root: BasePart): View
	task.spawn(OrbeRachada.preload)
	local rig = FoxPose.new(FoxConfig.Size, folder)
	local aura, rates = {}, {}
	local function add(e: ParticleEmitter)
		table.insert(aura, e)
		table.insert(rates, e.Rate)
	end
	local body = rig.Parts[rig.Bones.Body.n]
	add(burning(body, Fogo.Lick, { Color = ColorSequence.new(rgb(255, 170, 70), rgb(255, 50, 20)), Rate = 16, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(4, 9), Size = NumberSequence.new(16, 3), LightEmission = 1, LightInfluence = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.72), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 9, 0), SpreadAngle = Vector2.new(180, 180) }))
	add(burning(body, "rbxasset://textures/particles/smoke_main.dds", { Color = ColorSequence.new(SMOKE), Rate = 8, Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(3, 7), Size = NumberSequence.new(12, 34), LightInfluence = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 7, 0), SpreadAngle = Vector2.new(180, 180) }))
	add(burning(body, "rbxasset://textures/particles/sparkles_main.dds", { Color = ColorSequence.new(rgb(255, 200, 90), rgb(255, 70, 20)), Rate = 22, Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(5, 14), Size = NumberSequence.new(1.6, 0), LightEmission = 1, LightInfluence = 0,
		Acceleration = V(0, 6, 0), SpreadAngle = Vector2.new(180, 180), Drag = 1 }))
	for _, tail in ipairs(rig.Tails) do -- uma chama na ponta de cada cauda
		add(burning(rig.Parts[tail.first + FoxConfig.TailSegments - 1], Fogo.Lick, { Color = ColorSequence.new(rgb(255, 190, 90), rgb(255, 40, 20)), Rate = 9, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 4), Size = NumberSequence.new(12, 2),
			LightEmission = 1, LightInfluence = 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }), Acceleration = V(0, 8, 0) }))
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = FIRE, 60, 1.2, false
	light.Parent = body
	local shadow = Instance.new("Part") -- a sombra dela no chão: um disco escuro que encolhe quando ela pula
	shadow.Name = "FoxShadow"
	shadow.Shape = Enum.PartType.Cylinder
	shadow.Color, shadow.Material, shadow.Transparency = rgb(14, 10, 18), Enum.Material.SmoothPlastic, 0.6
	shadow.Anchored, shadow.CanCollide, shadow.CanTouch, shadow.CanQuery, shadow.CastShadow = true, false, false, false, false
	shadow.Parent = rig.Folder -- some junto com ela
	return { shadow = shadow, model = model, rig = rig, state = FoxPose.blank(), goal = FoxPose.blank(), foot = root.CFrame * CF(0, -FoxConfig.BodyHeight, 0), aura = aura, rates = rates, light = light, jump = nil, rush = nil, claw = -9, pound = 1, roar = -9, charge = -9, died = 0, howled = -9, volley = nil, sky = -9, sweep = nil }
end

-- O RUGIDO saindo da boca: anéis de som que abrem para a frente, saliva, brasas e a câmera tremendo para quem está perto
local function bellow(seconds: number)
	local start, n = os.clock(), 0
	while os.clock() - start < seconds do
		local v = view
		local head = v and v.rig.Frames.Head
		if not head then
			return
		end
		n += 1
		local size = FoxConfig.Size
		local gape = CF(FoxPose.mouth(v.rig) or head.Position) * head.Rotation * CFrame.Angles(math.rad(-10), 0, 0)
		local way = gape.LookVector
		local ring = kit.anchor(gape * CFrame.Angles(math.rad(90), 0, 0), 0.5)
		Formas.arc(ring, CFrame.identity, 9 * size, 0, math.pi * 1.96, 2.6, if n % 2 == 0 then rgb(255, 226, 190) else rgb(255, 160, 90), 0.35, 0.45)
		tween(ring, 0.45, { CFrame = ring.CFrame + way * 150 }, Enum.EasingStyle.Quad)
		if n % 2 == 1 then
			Formas.windDome(gape.Position + way * 30, 14 * size, 9, 2, rgb(255, 224, 196), 0.4)
			kit.embers(gape.Position, FIRE, 8, 46, -6)
		end
		local camera = workspace.CurrentCamera
		local far = camera and (camera.CFrame.Position - gape.Position).Magnitude or 999
		if far < 620 then
			CameraCine.shake(1.5 * (1 - far / 620), 0.3)
		end
		task.wait(0.13)
	end
end
local EASE: { [string]: number } = { walk = 6, jaw = 14, crouch = 9, air = 12, rear = 60, slam = 60, gulp = 7, roar = 16, charge = 3.4, spit = 15, dash = 14, rage = 1.5, sleep = 2.5, fall = 3, look = 6, nod = 6, aim = 5, kick = 40 }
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
	local jump, rush, lift = v.jump, v.rush, 0
	if jump then
		local t = now - jump.start
		if t < jump.crouch then
			g.crouch = 1
		elseif t < jump.time then
			local k = (t - jump.crouch) / (jump.time - jump.crouch)
			lift = 4 * k * (1 - k) * FoxConfig.Leap.Height
			target = target.Rotation + jump.from:Lerp(jump.to, k) + V(0, lift, 0)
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
	if since < 0.95 then -- ergue as duas patas (tempo negativo = antes do golpe), segura um instante no alto e desce de uma vez
		local rise = math.clamp((since + v.pound) / math.max(0.1, v.pound - 0.32), 0, 1)
		local fall = math.clamp((since + 0.15) / 0.15, 0, 1)
		g.rear = rise * rise * (3 - 2 * rise) * (1 - fall * fall)
		local back = math.clamp((since - 0.4) / 0.55, 0, 1)
		g.slam = fall * fall * (1 - back * back * (3 - 2 * back))
		g.jaw = if since < -0.15 then 0.35 else 1
	end
	local howl = now - v.roar
	if howl > -1.1 and howl < 1.45 then -- encolhe puxando o ar e solta tudo com a cabeça para a frente
		if howl < -0.1 then
			g.gulp, g.jaw = 1, 0
		else
			g.roar, g.jaw = 1, 1
		end
	end
	if mode == "Furia" then
		if now - v.howled > 4 then
			v.howled = now
			task.spawn(bellow, FoxConfig.RageTime - 0.3)
		end
		g.roar, g.jaw = 1, 1
	end
	local load = now - v.charge
	if load < FoxConfig.Sphere.Lock then -- boca para o céu, as nove caudas alimentando a esfera
		g.charge, g.jaw = 1, 1
	elseif load < FoxConfig.Sphere.Charge - 0.12 then -- a mira travou: baixa a cabeça, recolhe o pescoço e segura a esfera
		g.aim, g.jaw = 1, 1.1
	elseif load < FoxConfig.Sphere.Charge + 0.7 then -- joga o corpo para a frente e cospe; o tranco empurra ela para trás
		g.spit, g.jaw = 1, 1.25
		local after = load - FoxConfig.Sphere.Charge - 0.05
		g.kick = if after > 0 then math.exp(-after * 5) * 1.2 else 0
	end
	local volley = v.volley
	if volley then -- a rajada: junta depressa e cospe uma atrás da outra; cada tiro dá um tranco
		local t = now - volley.start
		if t < volley.charge - 0.3 then
			g.charge, g.jaw = 0.6, 0.9
		elseif t < volley.charge + (volley.count - 1) * volley.gap + 0.45 then
			local after = (t - volley.charge) % volley.gap
			g.aim, g.jaw = 0.55, 1.1
			if t > volley.charge - 0.05 then
				g.spit, g.kick = 0.75 * math.exp(-after * 5), 0.5 * math.exp(-after * 9)
			end
		else
			v.volley = nil
		end
	end
	local up = now - v.sky
	if up < FoxConfig.Rain.Charge then -- a chuva: a boca aponta para o céu e fica lá
		g.charge, g.jaw = 1.15, 1
	elseif up < FoxConfig.Rain.Charge + 0.9 then
		g.charge, g.jaw = 1.35, 1.25
		g.kick = 0.8 * math.exp(-(up - FoxConfig.Rain.Charge) * 5)
	end
	local sweep = v.sweep
	local turned: number? = nil
	if sweep then -- o raio: segura a boca aberta e varre com o pescoço
		local c = FoxConfig.Beam
		local t = now - sweep.start
		if t < c.Charge then
			g.aim, g.jaw = 1, 0.9
		elseif t < c.Charge + c.Sweep + 0.15 then
			g.spit, g.jaw = 0.8, 1.25
		else
			v.sweep = nil
		end
		local k = math.clamp((t - c.Charge) / c.Sweep, 0, 1)
		turned = (sweep.to - sweep.from) * (k - 0.5) * 0.5 * math.clamp(t / 0.8, 0, 1)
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
	g.look = turned or g.look
	for key, speed in pairs(EASE) do
		local pace = if (key == "charge" or key == "aim") and g.spit > 0 then 15 else speed -- a cabeça desce muito mais rápido do que subiu
		;(s :: any)[key] += ((g :: any)[key] - (s :: any)[key]) * math.min(1, dt * pace)
	end
	v.foot = v.foot:Lerp(target, math.min(1, dt * 9))
	local parts, frames = FoxPose.pose(v.rig, v.foot, now, s)
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, trod in ipairs(v.rig.Landed) do -- cada pata que pisa levanta poeira e o chão sente
		dustCloud(trod, 15, 5)
		Audio.play("Slam", 0.4, 0.55, trod)
		local far = (eye - trod).Magnitude
		if far < 460 then
			CameraCine.shake(0.45 * (1 - far / 460), 0.22)
		end
	end
	local wide = 50 * FoxConfig.Size * (1 - 0.35 * lift / FoxConfig.Leap.Height)
	v.shadow.Size = V(0.12, wide, wide)
	v.shadow.CFrame = CF(v.foot.Position + V(0, 0.4 - lift, 0)) * CFrame.Angles(0, 0, math.rad(90))
	-- aura: mais fogo na fúria; some quando ela dorme ou cai
	local power = (if rage then 2.4 else 1) * (1 - s.sleep * 0.8) * (if alive then 1 else math.max(0, 1 - v.died)) * Graphics.Current.Effects
	for i, e in ipairs(v.aura) do -- calma, só as fagulhas do arquivo (a terceira); o fogo é da fúria
		e.Rate = v.rates[i] * power * (if i == 3 then 1 else s.rage)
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
		view.claw, view.pound = os.clock() + time, time
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	local m = radius / 25 -- as medidas abaixo foram feitas para um golpe de 25 studs
	local facing = CF(spot) * CFrame.Angles(0, yaw, 0)
	Formas.starburst(spot + V(0, 3 * m, 0), 7 * m, FIRE, 0.22) -- as duas patas cravam: o chão racha e a onda corre
	kit.groundRing(spot + V(0, 0.5, 0), rgb(255, 230, 190), radius * 1.25, 0.5, 1.8)
	kit.cracks(spot, radius * 0.95, FIRE, 9, 1.8)
	for side = -1, 1, 2 do
		Formas.crater((facing * CF(side * 9 * m, 0, 0)).Position, 8 * m, FIRE, 2.4)
	end
	if (workspace.CurrentCamera.CFrame.Position - spot).Magnitude < 420 then
		CameraCine.shake(1.4, 0.4)
	end
	for i = -1, 1 do -- três rasgos de fogo no ar e no chão
		local cut = facing * CF(i * 7 * m, (7 - math.abs(i) * 1.5) * m, 0) * CFrame.Angles(math.rad(62), 0, math.rad(-22))
		Formas.arc(kit.anchor(cut, 0.6), CFrame.Angles(0, 0, math.rad(90)), radius * 0.8, 0.3, 2.3, 3.4, FIRE, 0.05, 0.4)
		local scar = shape("ClawScar", Enum.PartType.Block, FIRE, Enum.Material.Neon, 0.1, V(1.5 * m, 0.3, radius * 1.5), facing * CF(i * 6.5 * m, 0.4, 0) * CFrame.Angles(0, math.rad(12), 0), 1.6)
		tween(scar, 1.5, { Color = SMOKE, Transparency = 1, Size = V(0.2, 0.3, radius * 1.5) })
	end
	kit.rocks(spot, 8, 9, 1.8)
	kit.embers(spot + V(0, 2, 0), FIRE, 34, 30, -8)
	dustCloud(spot, 12 * m, 16)
	push(spot, radius, FoxConfig.Claw.Push, FoxConfig.Claw.Lift)
	Audio.play("Slam", 1, 0.75, spot)
end

function EFFECT.FoxRoar(spot, extra)
	local radius, time = extra.Y, extra.Z
	if view then
		view.roar = os.clock() + time
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	local up = spot + V(0, 60, 0)
	task.spawn(bellow, 1.2)
	for i = 0, 2 do -- ondas de choque, uma atrás da outra
		task.delay(i * 0.14, function()
			kit.groundRing(spot + V(0, 0.5, 0), if i == 1 then RED else rgb(255, 220, 170), radius, 0.6, 1.4)
		end)
	end
	Formas.windDome(spot + V(0, 2, 0), radius * 0.9, 18, 1.6, rgb(255, 214, 170), 0.9)
	kit.cracks(spot, radius * 0.6, FIRE, 9, 2)
	dustCloud(spot, 60, 30)
	push(spot, radius, FoxConfig.Roar.Push, FoxConfig.Roar.Lift)
	Audio.play("Roar", 1, 0.62, up)
end

function EFFECT.FoxLeap(spot, extra)
	local crouch, radius, time = extra.X, extra.Y, extra.Z
	if view then
		view.jump = { from = view.foot.Position, to = spot, start = os.clock(), crouch = crouch, time = time }
		task.delay(crouch, dustCloud, view.foot.Position, 40, 18)
	end
	warnCircle(spot, radius, time)
	task.wait(time)
	Formas.starburst(spot + V(0, 10, 0), 26, FIRE, 0.25)
	Formas.crater(spot, radius * 0.7, FIRE, 4)
	Formas.windDome(spot + V(0, 1, 0), radius * 1.1, 16, 1.4, rgb(255, 224, 190), 0.8)
	kit.groundRing(spot + V(0, 0.5, 0), rgb(255, 230, 190), radius * 1.3, 0.5, 2)
	kit.rocks(spot, 13, 16, 2.6)
	dustCloud(spot, 60, 34)
	push(spot, radius, FoxConfig.Leap.Push, FoxConfig.Leap.Lift)
	Audio.play("Blast", 0.9, 0.8, spot)
end

-- O SOPRO: bola preta de rachaduras roxas (OrbeRachada). Cresce na boca dela, voa com o fogo deitado para trás e estoura no chão.
local VIOLET, PALE, SOOT = rgb(168, 60, 255), rgb(232, 190, 255), rgb(26, 14, 38)
local held: OrbeRachada.Orbe? = nil

local function violetFire(host: Instance, size: number, rate: number, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = Fogo.Lick
	e.Color = ColorSequence.new(rgb(206, 110, 255), rgb(96, 20, 210))
	e.LightInfluence, e.LightEmission = 0, 0.2
	e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = rate, NumberRange.new(0.35, 0.65), NumberRange.new(2, 8), Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	for key, value in pairs(props) do
		(e :: any)[key] = value
	end
	Fogo.dress(e)
	e.Parent = host
	return e
end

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
		local at = if v then FoxPose.mouth(v.rig) else nil
		return if at then at else (CF(foot) * CFrame.Angles(0, yaw, 0) * FoxConfig.Mouth) :: Vector3
	end
	if held then
		held.destroy()
	end
	local orb = OrbeRachada.new(folder)
	held = orb
	local a = Instance.new("Attachment")
	a.Parent = orb.Core
	-- a energia é puxada para dentro: fagulhas e fiapos de fogo roxo
	kit.emitter(a, TEX.glow, VIOLET, { Rate = 60, Lifetime = NumberRange.new(0.45, 0.7), Speed = NumberRange.new(-40, -26), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, 1.5, 1, 0.2), Transparency = kit.seq(0, 1, 0.3, 0.1, 1, 0), LightEmission = 1 })
	-- cada cauda manda energia pela ponta: um fio de luz e uma bolinha escura que corre até a esfera
	local threads: { { from: Attachment, bead: Part, seed: number } } = {}
	local rig = if view then view.rig else nil
	if rig then
		for i = 1, FoxConfig.Tails do
			local from = Instance.new("Attachment")
			from.Parent = orb.Core
			local beam = kit.beam(orb.Core, from, a, ColorSequence.new(if i % 2 == 0 then rgb(255, 70, 60) else VIOLET, PALE), 1.1, 0.3, NumberSequence.new(1))
			beam.LightEmission = 0.9
			kit.tween(beam, 0.1, { Width0 = 4 })
			table.insert(threads, { from = from, bead = shape("SphereBead", Enum.PartType.Ball, if i % 2 == 0 then rgb(190, 24, 40) else rgb(40, 10, 70), Enum.Material.Neon, 1, Vector3.one * 2, CF(foot), time + 0.7), seed = i * 0.37 })
			task.delay(0.9 + i * 0.05, function()
				if beam.Parent then
					beam.Transparency = NumberSequence.new(0.35)
				end
			end)
		end
	end
	local function feed(k: number, center: Vector3)
		if not rig or not rig.Folder.Parent then
			return
		end
		local on = k > 0.28 and k < 0.9
		for i, one in ipairs(threads) do
			local tip = FoxPose.tip(rig, i)
			one.from.WorldPosition = if on then tip else center
			local u = (os.clock() * 1.7 + one.seed) % 1
			one.bead.Transparency = if on then 0.05 else 1
			one.bead.Size = Vector3.one * (8 - 5 * u)
			one.bead.CFrame = CF(tip:Lerp(center, u * u))
		end
	end
	-- a energia preta e a branca (oito para duas) saem do corpo e do chão em volta e sobem em espiral até a boca
	local motes: { { part: Part, seed: number, turn: number, wide: number } } = {}
	for i = 1, math.max(8, math.floor(30 * Graphics.Current.Effects)) do
		local white = i % 5 == 0
		table.insert(motes, { part = shape("SphereMote", Enum.PartType.Ball, if white then rgb(240, 244, 255) else rgb(16, 8, 26), if white then Enum.Material.Neon else Enum.Material.SmoothPlastic, 1, Vector3.one, CF(foot), time + 0.7),
			seed = i * 0.618 % 1, turn = i * i * 1.13, wide = 60 + i * 37 % 90 })
	end
	local function gather(k: number, center: Vector3)
		local on = k < 0.9
		for _, m in ipairs(motes) do
			local u = ((os.clock() - start) * (0.55 + 0.7 * k) + m.seed) % 1
			local far, a = m.wide * (1 - u) ^ 1.3, m.turn + u * 5
			local low = foot.Y + 6 + (center.Y - foot.Y - 6) * u ^ 0.7
			m.part.Transparency = if on and u > 0.04 then 0 else 1
			m.part.Size = Vector3.one * (2 + 7 * math.sin(math.pi * u ^ 0.7))
			m.part.CFrame = CF(center.X + math.cos(a) * far, low + math.sin(a * 2) * 5 * (1 - u), center.Z + math.sin(a) * far)
		end
	end
	task.delay(FoxConfig.Sphere.Lock, function() -- comprime: anéis fecham em volta dela
		for i = 0, 2 do
			if held ~= orb then
				return
			end
			local ring = kit.anchor(CF(orb.Position) * CFrame.Angles(i * 1.1, i * 2, 0), 0.5)
			Formas.arc(ring, CFrame.identity, size * (2.3 - i * 0.3), 0, math.pi * 1.96, 2.2, if i == 1 then PALE else VIOLET, 0.2, 0.34)
			CameraCine.shake(0.4, 0.2)
			task.wait(0.24)
		end
	end)
	local flat = math.floor(time / 0.5)
	for i = 1, flat do -- a cada meio segundo o chão embaixo sente
		task.delay(i * 0.5, function()
			if held == orb then
				kit.groundRing(foot + V(0, 0.6, 0) + (CFrame.Angles(0, yaw, 0) * V(0, 0, -150)), VIOLET, 34 + i * 14, 0.4, 0.7)
			end
		end)
	end
	while held == orb and os.clock() - start < time + 0.5 do -- cresce aos poucos e treme cada vez mais
		local k = math.clamp((os.clock() - start) / time, 0, 1)
		local center = mouth()
		feed(k, center)
		gather(k, center)
		local lock = FoxConfig.Sphere.Lock / time
		local squeeze = math.clamp((k - lock) / math.max(0.05, 0.9 - lock), 0, 1) -- cresce além da conta e depois é espremida até ficar densa
		local grown = 0.06 + 1.24 * math.min(1, k / lock) ^ 1.6
		orb.set(center, size * (grown + (0.72 - grown) * squeeze * squeeze * (3 - 2 * squeeze)) * (1 + math.sin(os.clock() * 40) * 0.035 * k), Vector3.zero)
		task.wait()
	end
	for _, one in ipairs(threads) do
		one.bead:Destroy()
	end
	for _, m in ipairs(motes) do
		m.part:Destroy()
	end
	if held == orb then -- o tiro não veio (ela caiu ou ficou presa): a esfera se apaga
		held = nil
		local at = orb.Position
		Formas.animate(0.3, function(k)
			orb.set(at, size * (1 - k) + 0.05, Vector3.zero)
		end)
		orb.destroy()
	end
end

-- a mira travou: o chão avisa até onde a explosão chega
function EFFECT.FoxMark(ground, extra)
	warnCircle(ground, extra.Y, extra.Z)
end

function EFFECT.FoxShot(goal, from)
	local orb = held or OrbeRachada.new(folder)
	held = nil
	local start = if orb.Position.Magnitude > 0 then orb.Position else from
	local path = goal - start
	local time = math.max(0.05, (goal - from).Magnitude / FoxConfig.Sphere.Speed)
	local dir = if path.Magnitude > 1 then path.Unit else V(0, 0, 1)
	Formas.thrust(start, dir, 130, 26, VIOLET, 0.35)
	Formas.windDome(start, 70, 16, 1.4, PALE, 0.5)
	local paws = view
	if paws then -- o tranco: as patas da frente rasgam o chão
		local ground = (paws.foot * CF(0, 0, -20 * FoxConfig.Size)).Position
		kit.groundRing(ground + V(0, 0.6, 0), PALE, 120, 0.5, 2)
		kit.cracks(ground, 60, VIOLET, 9, 2.4)
		dustCloud(ground, 60, 26)
		if (workspace.CurrentCamera.CFrame.Position - ground).Magnitude < 620 then
			CameraCine.shake(1.6, 0.5)
		end
	end
	Audio.play("Blast", 0.7, 1.3, start)
	local tail = shape("SphereTrail", Enum.PartType.Ball, VIOLET, Enum.Material.Neon, 1, Vector3.one * FoxConfig.Sphere.Core * 0.7, CF(start), time + 1.4) -- invisível: solta o rastro de fogo
	local fire = violetFire(tail, FoxConfig.Sphere.Core * 0.95, 90, {})
	local soot = kit.emitter(tail, TEX.smoke, SOOT, { Rate = 26, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 3, 1, 9), Transparency = kit.seq(0, 0.45, 1, 1), LightEmission = 0, LightInfluence = 1 })
	local began = os.clock()
	while os.clock() - began < time do
		local at = start:Lerp(goal, math.min(1, (os.clock() - began) / time))
		orb.set(at, FoxConfig.Sphere.Core, -dir)
		tail.CFrame = CF(at)
		task.wait()
	end
	fire.Enabled, soot.Enabled = false, false
	-- no chão ela incha, racha de vez e some no clarão (FoxBurst)
	Formas.animate(0.16, function(k)
		orb.set(goal, FoxConfig.Sphere.Core * (1 + k * 1.6), Vector3.zero)
	end)
	orb.destroy()
end

function EFFECT.FoxBurst(ground, extra)
	local radius, life = extra.Y, extra.Z
	Audio.play("Blast", 1, 0.45, ground)
	push(ground, radius, FoxConfig.Sphere.Push, FoxConfig.Sphere.Lift)
	task.wait(0.12)
	Formas.starburst(ground + V(0, 10, 0), radius * 0.42, VIOLET, 0.35)
	Formas.crater(ground, radius * 0.55, VIOLET, life) -- fica um tempo no chão e some
	kit.cracks(ground, radius * 0.95, VIOLET, 14, 6)
	Formas.windDome(ground + V(0, 2, 0), radius * 1.5, 18, 1.1, PALE, 0.9)
	for i = 0, 2 do
		task.delay(i * 0.12, kit.groundRing, ground + V(0, 0.6, 0), if i == 1 then VIOLET else PALE, radius * (1 + i * 0.4), 0.8, 2.8)
	end
	kit.rocks(ground, radius * 0.45, 24, 3.6)
	kit.debris(ground, radius * 0.4, 26, 80, 2.4)
	kit.embers(ground + V(0, 6, 0), VIOLET, 90, 80, -8)
	dustCloud(ground, radius * 0.75, 40)
	-- o fogo do pacote do dono, tingido de roxo: miolo, coroa em volta e a coluna que sobe
	local function boom(at: Vector3, size: number, color: Color3?)
		kit.pack("Explosao", at, { Scale = size / 10, Color = color or VIOLET, Hot = PALE })
	end
	boom(ground + V(0, radius * 0.3, 0), radius * 0.95, rgb(226, 140, 255))
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		task.delay(0.07 + i * 0.015, boom, ground + V(math.cos(a) * radius * 0.62, radius * 0.16, math.sin(a) * radius * 0.62), radius * 0.52, if i % 2 == 0 then rgb(104, 26, 200) else nil)
	end
	for i = 1, 3 do
		task.delay(0.1 + i * 0.09, boom, ground + V(0, radius * (0.3 + i * 0.42), 0), radius * (0.78 - i * 0.08), if i == 1 then rgb(206, 104, 255) else nil)
	end
	kit.light(kit.anchor(CF(ground + V(0, 14, 0)), 1.2), VIOLET, 60, 1)
	-- sobra fogo roxo no chão por alguns segundos
	local burn = shape("SphereFire", Enum.PartType.Block, VIOLET, Enum.Material.SmoothPlastic, 1, V(radius * 0.95, 1, radius * 0.95), CF(ground + V(0, 1.4, 0)), 6)
	local fire = violetFire(burn, 6.5, 46, { SpreadAngle = Vector2.new(12, 12), EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(5, 12), Lifetime = NumberRange.new(0.5, 0.95) })
	task.wait(3.6)
	fire.Enabled = false
end

function EFFECT.FoxDash(goal, extra)
	local from = V(extra.X, goal.Y, extra.Z)
	local width = extra.Y
	local c = FoxConfig.Dash
	if view then
		from = V(extra.X, view.foot.Position.Y, extra.Z)
		view.rush = { from = from, to = goal, start = os.clock() }
	end
	GroundWarn.lane(folder, from, goal, width, c.Warning)
	task.wait(c.Warning)
	local rel = goal - from
	if rel.Magnitude < 1 then
		return
	end
	local dir = rel.Unit
	Formas.thrust(from + V(0, 45, 0), dir, rel.Magnitude, 40, FIRE, 0.4)
	Audio.play("Dash", 1, 0.6, from)
	for i = 0, 5 do
		local p = from + rel * i / 5
		task.delay(c.Time * i / 5, function()
			dustCloud(p, 34, 8)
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
		if along > -20 and along < rel.Magnitude + 150 and (flat - dir * along).Magnitude < width / 2 then
			push(from + dir * along - dir * 3, width, c.Push, c.Lift)
		end
	end
end

-- AS BIJUDAMAS MENORES: a mesma esfera rachada em tamanho pequeno; no gráfico baixo, só a bola preta com a chama roxa, porque caem várias juntas
local function small(): OrbeRachada.Orbe?
	return if Graphics.Current.Effects >= 0.6 then OrbeRachada.new(folder) else nil
end
local function bolt(from: Vector3, goal: Vector3, time: number, core: number)
	local ball = shape("SmallSphere", Enum.PartType.Ball, SOOT, Enum.Material.SmoothPlastic, 0, Vector3.one * core, CF(from), time + 1)
	local fire = violetFire(ball, core * 0.95, 46, { ZOffset = -1 })
	local began, orb, way = os.clock(), small(), (goal - from).Unit
	ball.Transparency = if orb then 1 else 0
	while os.clock() - began < time and ball.Parent do
		ball.CFrame = CF(from:Lerp(goal, (os.clock() - began) / time))
		if orb then
			orb.set(ball.Position, core * 1.15, -way)
		end
		task.wait()
	end
	if orb then
		orb.destroy()
	end
	fire.Enabled = false
	ball.Transparency = 1
end

function EFFECT.FoxGather(foot, extra)
	local v = view
	if not v then
		return
	end
	local start = os.clock()
	v.volley = { start = start, charge = extra.X, gap = extra.Y, count = extra.Z }
	Audio.play("Ultimate", 0.6, 0.95, foot)
	local ball = shape("SmallSphere", Enum.PartType.Ball, SOOT, Enum.Material.SmoothPlastic, 0, Vector3.one, CF(FoxPose.mouth(v.rig) or foot), extra.X + extra.Y * extra.Z + 1)
	local fire = violetFire(ball, 9, 40, { ZOffset = -1 })
	local length = extra.X + extra.Y * (extra.Z - 1)
	local orb = small()
	ball.Transparency = if orb then 1 else 0
	while os.clock() - start < length and ball.Parent and view == v do -- enche, sai, enche de novo
		local t = os.clock() - start
		local k = if t < extra.X then t / extra.X else ((t - extra.X) % extra.Y) / extra.Y
		ball.Size = Vector3.one * (1 + FoxConfig.Volley.Core * k)
		ball.CFrame = CF(FoxPose.mouth(v.rig) or foot)
		if orb then
			orb.set(ball.Position, ball.Size.X, Vector3.zero)
		end
		task.wait()
	end
	if orb then
		orb.destroy()
	end
	fire.Enabled = false
	ball.Transparency = 1
end

function EFFECT.FoxSpit(goal, from)
	local c = FoxConfig.Volley
	local start = if view then FoxPose.mouth(view.rig) or from else from
	local way = goal - start
	Audio.play("Blast", 0.45, 1.7, start)
	Formas.thrust(start, way.Unit, 60, 12, VIOLET, 0.22)
	kit.groundRing(V(start.X, goal.Y + 0.6, start.Z), VIOLET, 46, 0.35, 1.2)
	bolt(start, goal, math.max(0.05, (goal - from).Magnitude / c.Speed), c.Core)
end

function EFFECT.FoxPop(ground, extra)
	local radius = extra.Y
	Audio.play("Blast", 0.6, 0.8, ground)
	push(ground, radius, FoxConfig.Volley.Push, FoxConfig.Volley.Lift)
	Formas.starburst(ground + V(0, 6, 0), radius * 0.4, VIOLET, 0.25)
	kit.pack("Explosao", ground + V(0, radius * 0.3, 0), { Scale = radius / 11, Color = VIOLET, Hot = PALE })
	kit.groundRing(ground + V(0, 0.6, 0), PALE, radius * 1.2, 0.5, 1.8)
	kit.cracks(ground, radius * 0.85, VIOLET, 7, 3)
	Formas.crater(ground, radius * 0.4, VIOLET, extra.Z)
	kit.debris(ground, radius * 0.35, 8, 60, 1.6)
	dustCloud(ground, radius * 0.6, 10)
	local far = (workspace.CurrentCamera.CFrame.Position - ground).Magnitude
	if far < 320 then
		CameraCine.shake(0.7 * (1 - far / 320), 0.25)
	end
end

-- a chuva: a esfera cresce com a boca para o céu, sobe e estoura lá em cima
function EFFECT.FoxSky(foot, extra)
	local size, time = extra.Y, extra.Z
	local start = os.clock()
	local v = view
	if v then
		v.sky = start
	end
	Audio.play("Ultimate", 0.7, 0.75, foot)
	local function mouth(): Vector3
		return (if v then FoxPose.mouth(v.rig) else nil) or (CF(foot) * CFrame.Angles(0, extra.X, 0) * FoxConfig.Mouth) :: Vector3
	end
	local orb = OrbeRachada.new(folder)
	while os.clock() - start < time do
		local k = (os.clock() - start) / time
		orb.set(mouth(), size * (0.05 + 0.95 * k ^ 1.4) * (1 + math.sin(os.clock() * 40) * 0.03 * k), Vector3.zero)
		task.wait()
	end
	local from = orb.Position
	local top = from + V(0, 360, 0)
	Audio.play("Blast", 0.7, 1.2, from)
	Formas.thrust(from, V(0, 1, 0), 160, 26, VIOLET, 0.35)
	Formas.windDome(from, 60, 14, 1.4, PALE, 0.45)
	kit.groundRing(foot + V(0, 0.6, 0), PALE, 130, 0.5, 2)
	Formas.animate(FoxConfig.Rain.Up, function(k)
		orb.set(from:Lerp(top, 1 - (1 - k) ^ 2), size, V(0, -1, 0))
	end)
	orb.destroy()
	Audio.play("Blast", 0.8, 0.7, top)
	Formas.starburst(top, 60, VIOLET, 0.4)
	kit.pack("Explosao", top, { Scale = 7, Color = VIOLET, Hot = PALE })
end

function EFFECT.FoxDrop(spot, extra)
	local fall = math.min(0.8, extra.Z)
	task.wait(extra.Z - fall)
	local tilt = (spot.X * 0.37 + spot.Z * 0.21) % (math.pi * 2)
	bolt(spot + V(math.cos(tilt) * 70, 330, math.sin(tilt) * 70), spot, fall, extra.Y)
end

-- o raio: um jato grosso da boca até o chão, correndo pelo arco avisado
function EFFECT.FoxSweep(foot, extra)
	local c = FoxConfig.Beam
	local start = os.clock()
	local v = view
	if v then
		v.sweep = { start = start, from = extra.X, to = extra.Y }
	end
	local function mouth(): Vector3
		return (if v then FoxPose.mouth(v.rig) else nil) or (CF(foot) * CFrame.Angles(0, (extra.X + extra.Y) / 2, 0) * FoxConfig.Mouth) :: Vector3
	end
	Audio.play("Ultimate", 0.7, 1.1, foot)
	local orb = OrbeRachada.new(folder)
	while os.clock() - start < c.Charge do
		local k = (os.clock() - start) / c.Charge
		orb.set(mouth(), c.Width * 1.5 * (0.05 + 0.95 * k), Vector3.zero)
		task.wait()
	end
	Audio.play("Blast", 0.8, 1.05, foot)
	local outer = shape("SweepBeam", Enum.PartType.Cylinder, rgb(120, 30, 214), Enum.Material.Neon, 0.35, Vector3.one, CF(foot), c.Sweep + 1)
	local inner = shape("SweepBeam", Enum.PartType.Cylinder, PALE, Enum.Material.Neon, 0, Vector3.one, CF(foot), c.Sweep + 1)
	local tip = shape("SweepTip", Enum.PartType.Ball, VIOLET, Enum.Material.Neon, 1, Vector3.one * 8, CF(foot), c.Sweep + 1.6) -- invisível: solta o fogo onde o raio toca
	local fire = violetFire(tip, 22, 80, { Speed = NumberRange.new(20, 50), Acceleration = V(0, 30, 0) })
	local fade = 0.18
	while outer.Parent and os.clock() - start < c.Charge + c.Sweep + fade do
		local t = os.clock() - start - c.Charge
		local a = extra.X + (extra.Y - extra.X) * math.clamp(t / c.Sweep, 0, 1)
		local from = mouth()
		local goal = foot + CFrame.Angles(0, a, 0).LookVector * extra.Z
		local reach = math.min(1, t / 0.1) -- o jato sai da boca e só então encosta no chão
		local long = (goal - from).Magnitude * reach
		local wide = c.Width * (1 + 0.12 * math.sin(t * 60)) * math.clamp((c.Sweep + fade - t) / fade, 0, 1)
		local at = CFrame.lookAt(from, goal) * CF(0, 0, -long / 2) * CFrame.Angles(0, math.rad(90), 0)
		outer.Size, inner.Size = V(long, wide, wide), V(long, wide * 0.5, wide * 0.5)
		outer.CFrame, inner.CFrame = at, at
		tip.CFrame = CF(goal)
		orb.set(from, c.Width * 1.5 * math.clamp((c.Sweep + fade - t) / fade, 0.05, 1), Vector3.zero)
		task.wait()
	end
	fire.Enabled = false
	outer:Destroy()
	inner:Destroy()
	orb.destroy()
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
