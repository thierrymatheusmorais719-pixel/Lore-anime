--!strict
-- KrakenClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > KrakenClient
-- Desenha e anima o Boss Kraken: rosto vivo (pisca, segue você com os olhos, abre e fecha a boca), os oito tentáculos e os golpes:
-- tentáculo, varredura, rajada de tinta, redemoinho com mordida e rugido. O dano é todo do servidor (SeaCreatures); aqui ficam o
-- desenho e o empurrão, porque cada cliente é dono da física do próprio personagem e do próprio barco.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local Blink = require(Modules:WaitForChild("Blink"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local LutaKit = require(Modules:WaitForChild("LutaKit"))
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
local Kraken = SeaLifeConfig.Kraken
local WATER = SeaConfig.Water
local FLAT = Vector3.new(1, 0, 1)
local INK, INK_LIGHT = Color3.fromRGB(20, 10, 26), Color3.fromRGB(92, 44, 110)
local AMBER, DANGER = Color3.fromRGB(255, 176, 60), Color3.fromRGB(255, 44, 32)
local FOAM = Color3.fromRGB(226, 242, 248)
local TAU = 2 * math.pi
local SHOW = 1500 -- além disto não desenha

local folder = Instance.new("Folder")
folder.Name = "KrakenFx"
folder.Parent = workspace

local Audio = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Audio"))
local function sound(name: string, volume: number, pitch: number)
	Audio.play(name, volume, pitch)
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

local function surface(x: number, z: number, lift: number): Vector3
	return Vector3.new(x, waterAt(x, z) + lift, z)
end

--------------------------------------------------------------------------------
-- AVISO: a borda da área em luz por cima das ondas e uma segunda linha que cresce até ela na hora do golpe
--------------------------------------------------------------------------------
type Mark = { center: Vector3, points: { Vector3 }, edge: { Part }, fill: { Part }, start: number, time: number }
local marks: { Mark } = {}
local function mark(center: Vector3, points: { Vector3 }, time: number)
	local m: Mark = { center = center, points = points, edge = {}, fill = {}, start = os.clock(), time = time }
	for i = 1, #points do
		m.edge[i] = shape("Warning", Enum.PartType.Block, AMBER, Enum.Material.Neon, 0.1)
		if i % 2 == 0 then
			table.insert(m.fill, shape("Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0.35))
		end
	end
	table.insert(marks, m)
end
local function ring(center: Vector3, radius: number, count: number): { Vector3 }
	local list = {}
	for i = 1, count do
		local a = i / count * TAU
		list[i] = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
	end
	return list
end
local function strip(part: Part, a: Vector3, b: Vector3, wide: number)
	local long = (b - a).Magnitude
	if long > 0.1 then
		part.Size = Vector3.new(wide, 1.1, long + wide * 0.6)
		SeaPose.place(part, CFrame.lookAt((a + b) / 2, b))
	end
end
local function drawMarks(now: number)
	for i = #marks, 1, -1 do
		local m = marks[i]
		local k = (now - m.start) / m.time
		if k >= 1 then
			for _, list in ipairs({ m.edge, m.fill }) do
				for _, part in ipairs(list) do
					part:Destroy()
				end
			end
			table.remove(marks, i)
			continue
		end
		local n = #m.points
		local heat = AMBER:Lerp(DANGER, k)
		local wide = 1.5 + 0.7 * math.sin(now * (8 + 14 * k)) ^ 2
		local floor = {}
		for j, p in ipairs(m.points) do
			floor[j] = surface(p.X, p.Z, 1)
		end
		for j, part in ipairs(m.edge) do
			part.Color = heat
			strip(part, floor[j], floor[j % n + 1], wide)
		end
		for j, part in ipairs(m.fill) do
			local a, b = m.center:Lerp(m.points[j * 2 - 1], k), m.center:Lerp(m.points[(j * 2) % n + 1], k)
			strip(part, surface(a.X, a.Z, 0.8), surface(b.X, b.Z, 0.8), 1)
		end
	end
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
type Attack = { yaw: number, start: number, warning: number, way: number } -- way: 0 = batida; -1 ou 1 = varredura para aquele lado
type Move = { kind: string, start: number, time: number } -- o que o rosto está fazendo
type View = { rig: SeaPose.Rig, model: Model, arms: { SeaPose.ArmState }, attacks: { Attack }, moves: { Move }, yaw: number, sink: number, up: number, foam: number, life: number, hurt: number, open: number, pitch: number, blow: number, rage: boolean, wet: boolean }
local view: View? = nil
local building = false

local function reset(model: Model, rig: SeaPose.Rig): View
	local arms = {}
	for i = 1, Kraken.Arms do
		arms[i] = { raise = 0, slam = 0, yaw = 0, drag = 0 }
	end
	return { rig = rig, model = model, arms = arms, attacks = {}, moves = {}, yaw = 0, sink = 0, up = 0, foam = 0, life = 1, hurt = -10, open = 0, pitch = 0, blow = 0, rage = false, wet = false }
end

local SWEEP_AT = 85 -- raio em que o desenho do arrasto coincide com a conta do servidor
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- ROSTO: junta a respiração com o que ele está fazendo agora. Devolve boca, cabeça, humor da pálpebra, olho fechado e sopro
local function face(v: View, now: number, alive: boolean): (number, number, number, number, number)
	local open, pitch, mood, lock, blow = 0.1 + 0.07 * math.sin(now * 1.25), 0, if v.rage then 0.12 else 0, 0, 0
	for i = #v.moves, 1, -1 do
		local m = v.moves[i]
		local t, last = now - m.start, m.time
		if t > last + 2 then
			table.remove(v.moves, i)
			continue
		end
		if m.kind == "Slam" or m.kind == "Sweep" then -- rosna enquanto ergue o braço e grita quando bate
			if t < last then
				open, mood, pitch = math.max(open, 0.3), 0.3, 0.07 * smooth(t / last)
			elseif t < last + 0.45 then
				open, pitch = math.max(open, 0.7), -0.08
			end
		elseif m.kind == "Ink" then -- puxa o ar e cospe
			local spit = t - (last - Kraken.Ink.Flight)
			if spit > -0.5 and spit < 0 then
				open, pitch, mood = math.max(open, 0.22), 0.15, 0.35
			elseif spit >= 0 and spit < 0.24 then
				open, pitch, blow = 1, -0.12, 0.7
			end
		elseif m.kind == "Gulp" then -- escancara, engole a água e morde
			if t < last - 0.1 then
				local k = smooth(t / Kraken.Gulp.Start)
				open, pitch, mood = 0.3 + 0.7 * k + (if k >= 1 then 0.04 * math.sin(now * 23) else 0), 0.06 * k, -0.2
			elseif t < last + 0.35 then
				open, pitch, lock = 0, -0.24, 1
			else -- mastiga
				open = 0.3 * math.abs(math.sin((t - last) * 7))
			end
		elseif m.kind == "Roar" then
			if t < last - 0.2 then
				open, pitch, mood = 0.12, 0.16 * smooth(t / last), 0.5
			elseif t < last + 1.1 then
				open, pitch, mood, blow = 1 + 0.05 * math.sin(now * 38), -0.1, -0.3, 1
			end
		end
	end
	local pain = now - v.hurt
	if pain < 0.3 then -- apanhou: fecha os olhos
		open, lock = math.max(open, 0.5), if pain < 0.17 then 1 else 0
	end
	if not alive then -- a boca cai e os olhos se fecham devagar
		open, mood, lock, blow = 0.85 * math.exp(-v.sink * 0.25), 0, math.clamp(v.sink / 2.6, 0, 1), 0
	end
	return math.clamp(open, 0, 1.05), pitch, mood, lock, blow
end

local HOT = Color3.fromRGB(255, 70, 40) -- manchas de luz na fúria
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
		SeaPose.kraken(v.rig, CFrame.new(lair.X, WATER - Kraken.Depth, lair.Z), now, v.arms, { open = 0, pitch = 0, anger = 0, look = nil })
		SeaPose.beard(v.rig, now, 0)
		v.wet = false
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
		arm.raise, arm.slam, arm.drag = 0, 0, 0
	end
	for i = #v.attacks, 1, -1 do
		local a = v.attacks[i]
		local t = now - a.start
		local swipe = if a.way ~= 0 then Kraken.Sweep.Time else 0
		if t > a.warning + swipe + 2.2 then
			table.remove(v.attacks, i)
			continue
		end
		-- qual tentáculo desenhado aponta agora para o alvo (o corpo pode ter girado)
		local turn = (a.yaw - v.yaw) % (2 * math.pi)
		local index = math.floor(turn / (math.pi / 4)) % 8 + 1
		local arm = v.arms[index]
		arm.yaw = turn - (index - 0.5) * math.pi / 4
		local fall = a.warning - 0.28
		if a.way ~= 0 then -- varredura: ergue no começo do arco, deita na água e arrasta até o fim
			local at = SeaLifeConfig.sweep(t - a.warning)
			local angle = arm.yaw + at * Kraken.Sweep.Half * a.way
			arm.yaw = math.atan2(SWEEP_AT * math.sin(angle), SWEEP_AT * math.cos(angle) - Kraken.ArmStart)
			if t > a.warning and t < a.warning + swipe then
				local pace = (t - a.warning) / swipe
				arm.drag = a.way * 4 * pace * (1 - pace) * 3
				for _, other in ipairs(v.arms) do -- os outros saem do caminho
					if other ~= arm then
						other.raise = math.max(other.raise, 0.45)
					end
				end
			end
			t -= math.clamp(t - a.warning, 0, swipe) -- o arrasto conta como um instante só
		end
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
	if rage ~= v.rage then
		v.rage = rage
		for i, name in ipairs(v.rig.Names) do
			if name == "Glow" then
				v.rig.Parts[i].Color = if rage then HOT else Color3.new(1, 1, 1)
			elseif name == "EyeL" or name == "EyeR" then -- os olhos acendem
				v.rig.Parts[i].Material = if rage then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
		if rage then
			table.insert(v.moves, { kind = "Roar", start = now, time = 0.5 })
		end
	end
	local life = v.model:GetAttribute("Life")
	if type(life) == "number" then
		if life < v.life - 0.004 and now - v.hurt > 1.4 then
			v.hurt = now
		end
		v.life = if now - v.hurt > 1.4 or life > v.life then life else v.life
	end
	local open, pitch, mood, lock, blow = face(v, now, alive)
	v.open += (open - v.open) * (1 - math.exp(-dt * (if open < v.open then 26 else 13))) -- fecha mais depressa do que abre
	v.pitch += (pitch - v.pitch) * (1 - math.exp(-dt * 9))
	v.blow += (blow - v.blow) * (1 - math.exp(-dt * 8))
	if v.rig.Eyes then
		Blink.step(v.rig.Eyes, dt, mood, lock)
	end
	local y = WATER + Kraken.Lift - Kraken.Depth * (1 - v.up) - v.sink * v.sink * 9
	local base = CFrame.new(lair.X + v.blow * math.sin(now * 40) * 0.6, y, lair.Z) * CFrame.Angles(0, v.yaw, 0) * CFrame.Angles(0, 0, math.min(v.sink * 0.12, 0.5))
	SeaPose.kraken(v.rig, base, now, v.arms, { open = v.open, pitch = v.pitch, anger = if rage then 1 else v.blow, look = eye })
	SeaPose.beard(v.rig, now, v.blow)
	if not v.wet and v.up > 0.35 then -- a cabeça rompe a água
		v.wet = true
		SeaSplash.big(surface(lair.X, lair.Z, 0), 2.2, v.yaw, 1)
		sound("Roar", 0.8, 0.5)
	end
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
		drawMarks(now)
		SeaPose.flush()
	elseif near and not building then
		for _, model in ipairs(enemies:GetChildren()) do
			local risen = model:GetAttribute("Risen")
			if model:IsA("Model") and type(risen) == "number" and risen > 0 then
				building = true
				task.spawn(function() -- a primeira vez monta a malha
					local rig = SeaPose.new("Kraken", Kraken.Size, folder)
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
local function mouth(): CFrame
	local v = view
	return if v then SeaPose.mouth(v.rig) else CFrame.new(Kraken.Lair + Vector3.new(0, 34, 0))
end
local function play(kind: string, time: number)
	if view then
		table.insert(view.moves, { kind = kind, start = os.clock(), time = time })
	end
end
-- pontos invisíveis que andam sobre as ondas soltando espuma: servem ao anel das pancadas e ao redemoinho
local function foamers(count: number, size: number): { Part }
	local list = {}
	for i = 1, count do
		local p = shape("Foam", Enum.PartType.Ball, FOAM, Enum.Material.SmoothPlastic, 1)
		p.Size = Vector3.one
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(FOAM)
		e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.4, size), NumberSequenceKeypoint.new(1, size * 1.3) })
		e.Squash = NumberSequence.new(-0.9) -- achatada: espuma deitada na água, não nuvem
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.55, 1)
		e.Speed = NumberRange.new(0.5, 3)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Rate = 26 * Graphics.Current.Effects
		e.Parent = p
		list[i] = p
	end
	return list
end
local function settle(list: { Part }) -- para de soltar e deixa a última espuma sumir sozinha
	for _, p in ipairs(list) do
		local e = p:FindFirstChildOfClass("ParticleEmitter")
		if e then
			e.Enabled = false
		end
		Debris:AddItem(p, 1.1)
	end
end
local function ripple(at: Vector3, from: number, to: number, life: number, size: number)
	local list = foamers(16, size)
	task.spawn(function()
		local began = os.clock()
		while true do
			local t = math.min(1, (os.clock() - began) / life)
			local r = from + (to - from) * (1 - (1 - t) ^ 2.2)
			for i, p in ipairs(list) do
				local a = i / #list * TAU
				p.CFrame = CFrame.new(surface(at.X + math.cos(a) * r, at.Z + math.sin(a) * r, 0.4))
			end
			if t >= 1 then
				break
			end
			task.wait()
		end
		settle(list)
	end)
end
local function burst(at: Vector3, size: number)
	ripple(at, size * 0.3, size * 1.4, 0.7, math.clamp(size * 0.3, 5, 11))
end

local function slam(pos: Vector3, radius: number, time: number)
	local rel = (pos - Kraken.Lair) * FLAT
	if view then
		table.insert(view.attacks, { yaw = math.atan2(-rel.X, -rel.Z), start = os.clock(), warning = time, way = 0 })
	end
	play("Slam", time)
	mark(pos, ring(pos, radius, 16), time)
	task.wait(time)
	local dir = rel.Unit
	for i = 1, 5 do -- o tentáculo inteiro bate: a água sobe ao longo dele, da raiz até a ponta
		local p = Kraken.Lair + dir * (30 + i * 17)
		task.delay(i * 0.025, SeaSplash.at, surface(p.X, p.Z, 0), if i == 5 then 22 else 13, 16)
	end
	burst(surface(pos.X, pos.Z, 0), radius)
	push(pos, radius, Kraken.Slam.Push, 55)
	sound("Slam", 1, 0.55)
end

local function sweep(middle: number, way: number, time: number)
	local c, lair = Kraken.Sweep, Kraken.Lair
	if view then
		table.insert(view.attacks, { yaw = middle, start = os.clock(), warning = time, way = way })
	end
	play("Sweep", time)
	local function out(angle: number, d: number): Vector3
		return lair + Vector3.new(-math.sin(angle) * d, 0, -math.cos(angle) * d)
	end
	local points = {}
	for i = 0, 9 do
		table.insert(points, out(middle + (i / 4.5 - 1) * c.Half * way, c.Outer))
	end
	for i = 5, 0, -1 do
		table.insert(points, out(middle + (i / 2.5 - 1) * c.Half * way, c.Inner))
	end
	mark(out(middle - c.Half * way, 80), points, time) -- o preenchimento cresce do lado em que o braço começa
	task.wait(time)
	sound("Vento", 1, 0.5)
	local began, hit, foam = os.clock(), false, 0
	while true do
		local t = os.clock() - began
		local angle = middle + SeaLifeConfig.sweep(t) * c.Half * way
		if t >= foam then
			foam = t + 0.07
			for _, d in ipairs({ 60, 88, 114 }) do
				local p = out(angle, d)
				SeaSplash.at(surface(p.X, p.Z, 0), d * 0.13, 10)
			end
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hit and root and root:IsA("BasePart") then
			local rel = (root.Position - lair) * FLAT
			local off = (math.atan2(-rel.X, -rel.Z) - angle + math.pi) % TAU - math.pi
			if rel.Magnitude > c.Inner and rel.Magnitude < c.Outer and math.abs(off) < c.Thick * 1.4 and root.Position.Y < WATER + c.Over then
				hit = true
				local side = Vector3.new(-math.cos(angle), 0, math.sin(angle)) * way -- para onde o braço está indo
				push(root.Position - (side * 6 + rel.Unit * 2), 30, c.Push, 50)
				sound("Impact", 1, 0.6)
			end
		end
		if t >= c.Time then
			break
		end
		task.wait()
	end
end

-- mancha de tinta que boia nas ondas enquanto queima
local function stain(spot: Vector3, radius: number)
	local blots = {}
	for i = 1, 9 do
		local a, d = i * 2.4, radius * 0.8 * math.sqrt((i - 0.5) / 9)
		local p = shape("InkStain", Enum.PartType.Cylinder, if i % 3 == 0 then INK_LIGHT else INK, Enum.Material.SmoothPlastic, 0.12)
		blots[i] = { part = p, x = spot.X + math.cos(a) * d, z = spot.Z + math.sin(a) * d, r = radius * (0.5 + 0.22 * math.sin(i * 1.7)) }
	end
	local began = os.clock()
	local bubble = 0
	while true do
		local t = os.clock() - began
		if t >= Kraken.Ink.Stain then
			break
		end
		local grow = math.min(1, t / 0.25) * math.min(1, (Kraken.Ink.Stain - t) / 0.8)
		for i, b in ipairs(blots) do
			local wide = math.max(0.1, b.r * 2 * grow * (1 + 0.06 * math.sin(t * 3 + i)))
			b.part.Size = Vector3.new(1.4, wide, wide)
			b.part.CFrame = CFrame.new(surface(b.x, b.z, 0.2 + (i % 3) * 0.12)) * CFrame.Angles(0, 0, math.pi / 2)
		end
		if t > bubble then
			bubble = t + 0.7
			SeaSplash.at(surface(spot.X + math.random(-8, 8), spot.Z + math.random(-8, 8), 0), 4, 5, INK_LIGHT)
		end
		task.wait()
	end
	for _, b in ipairs(blots) do
		b.part:Destroy()
	end
end

local function ink(spot: Vector3, radius: number, time: number)
	play("Ink", time)
	mark(spot, ring(spot, radius, 12), time)
	task.wait(time - Kraken.Ink.Flight)
	local from = mouth()
	SeaSplash.at(from.Position, 9, 14, INK) -- o jato que sai da boca
	sound("Skill", 0.6, 0.5)
	local ball = shape("InkBall", Enum.PartType.Ball, INK, Enum.Material.Glass, 0)
	ball.Size = Vector3.new(10, 10, 10)
	local trail = Instance.new("ParticleEmitter")
	trail.Texture = "rbxasset://textures/particles/smoke_main.dds"
	trail.Color = ColorSequence.new(INK, INK_LIGHT)
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 1) })
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = NumberRange.new(0.5, 0.8)
	trail.Speed = NumberRange.new(0, 2)
	trail.Rate = 45
	trail.Parent = ball
	local drops = {}
	for i = 1, 4 do
		drops[i] = shape("InkBall", Enum.PartType.Ball, if i % 2 == 0 then INK_LIGHT else INK, Enum.Material.Glass, 0)
		drops[i].Size = Vector3.one * (4.6 - i * 0.7)
	end
	local start, goal = from.Position, Vector3.new(spot.X, WATER + 2, spot.Z)
	local top = 7 + (goal - start).Magnitude * 0.13 -- arco baixo: não tapa o rosto
	local function path(k: number): Vector3
		return start:Lerp(goal, k) + Vector3.new(0, 4 * k * (1 - k) * top, 0)
	end
	local began = os.clock()
	while true do
		local k = math.min(1, (os.clock() - began) / Kraken.Ink.Flight)
		ball.CFrame = CFrame.new(path(k))
		ball.Size = Vector3.one * (4 + 6 * math.min(1, k * 3))
		for i, drop in ipairs(drops) do -- pingos que se soltam e vêm atrás
			local a = k * 9 + i * 1.6
			drop.CFrame = CFrame.new(path(math.max(0, k - i * 0.035)) + Vector3.new(math.cos(a), math.sin(a), math.sin(a * 0.7)) * (3 + i))
		end
		if k >= 1 then
			break
		end
		task.wait()
	end
	ball.Transparency = 1
	trail.Rate = 0
	Debris:AddItem(ball, 1)
	for _, drop in ipairs(drops) do
		drop:Destroy()
	end
	SeaSplash.at(surface(spot.X, spot.Z, 0), radius, 22, INK)
	SeaSplash.at(surface(spot.X, spot.Z, 0), radius * 0.6, 10)
	push(spot, radius, Kraken.Ink.Push, 40)
	sound("Impact", 0.9, 0.6)
	stain(spot, radius)
end

-- redemoinho: a água gira para dentro da boca, puxa barcos e nadadores, e no fim ele morde
local function gulp(home: Vector3, reach: number, radius: number, time: number)
	local c = Kraken.Gulp
	play("Gulp", time)
	mark(home, ring(home, radius, 24), time)
	sound("Vento", 1, 0.4)
	local began = os.clock()
	-- quatro braços de espuma em espiral, colados nas ondas, girando para dentro
	local ARMS, LINKS = 4, 6
	local wheel = foamers(ARMS * LINKS, 8)
	LutaKit.swarm({ n = LutaKit.many(30), mesh = "Gota", size = function(i)
		return 2.2 + (i % 4) * 0.8
	end, color = FOAM, matte = true, alpha = 0.15, life = time - c.Start, at = function(i, t) -- água que sobe da superfície para a boca
		local k = (t * 2.6 + i * 0.37) % 1
		local a = i * 2.4 - k * 7
		local d = (1 - k) ^ 1.4 * reach * 0.42 + 4
		local goal = mouth().Position
		local p = Vector3.new(home.X + math.cos(a) * d, WATER + 1, home.Z + math.sin(a) * d):Lerp(goal, k ^ 3)
		return CFrame.lookAt(p, goal + Vector3.new(0, 0.1, 0))
	end, scale = function(t, i)
		local k = (t * 2.6 + i * 0.37) % 1
		return math.min(1, k * 5) * (1 - k * 0.5) * math.min(1, t * 6)
	end })
	local foam = 0
	while true do
		local t = os.clock() - began
		if t >= time or not view then
			break
		end
		local force = smooth(t / c.Start)
		for i, p in ipairs(wheel) do
			local out = ((i - 1) % LINKS + 0.5) / LINKS
			local d = (26 + (reach * 0.75 - 26) * out) * (0.5 + 0.5 * force)
			local a = (i - 1) // LINKS / ARMS * TAU + t * (1.4 + 1.6 * force) + out * 2.6
			p.CFrame = CFrame.new(surface(home.X + math.cos(a) * d, home.Z + math.sin(a) * d, 0.4))
		end
		if t > foam then
			foam = t + 0.09
			local a = math.random() * TAU
			local d = radius + math.random() * (reach - radius)
			SeaSplash.at(surface(home.X + math.cos(a) * d, home.Z + math.sin(a) * d, 0), 7, 5)
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local current: Vector3? = nil
		local dt = task.wait()
		if t > c.Start and root and root:IsA("BasePart") and humanoid then
			local rel = (home - root.Position) * FLAT
			if rel.Magnitude < reach and rel.Magnitude > 30 and root.Position.Y < WATER + 45 then
				local swirl = (rel.Unit + Vector3.new(-rel.Unit.Z, 0, rel.Unit.X) * 0.45) * (1.15 - 0.45 * rel.Magnitude / reach)
				if humanoid.SeatPart then
					current = swirl * c.Pull
				elseif not root.Anchored then
					root.CFrame += swirl * c.Swim * dt
				end
			end
		end
		player:SetAttribute("Current", current)
	end
	player:SetAttribute("Current", nil)
	settle(wheel)
	if not view then
		return
	end
	burst(surface(home.X, home.Z, 0), radius) -- a mordida
	SeaSplash.big(surface(home.X, home.Z, 0) + mouth().LookVector * FLAT * 30, 1.5, view.yaw, 0.75)
	push(home, radius, c.Push, 60)
	sound("Slam", 1, 0.45)
	sound("Break", 0.7, 0.5)
end

local function roar(pos: Vector3, reach: number, force: number, time: number)
	play("Roar", time)
	mark(pos, ring(pos, reach, 28), time)
	task.wait(time)
	sound("Roar", 1, 0.55)
	local from = mouth()
	LutaKit.swarm({ n = LutaKit.many(36), mesh = "Gota", size = function(i) -- baba e água que voam da boca com o grito
		return 1.4 + (i % 5) * 0.6
	end, color = FOAM, matte = true, alpha = 0.2, life = 0.95, at = function(i, t)
		local side, up = math.sin(i * 2.4) * 0.55, math.cos(i * 1.7) * 0.3
		local dir = from:VectorToWorldSpace(Vector3.new(side, up + 0.05, -1).Unit)
		local p = from.Position + dir * (70 + (i % 7) * 9) * t + Vector3.new(0, -34 * t * t, 0)
		return CFrame.lookAt(p, p + dir - Vector3.new(0, t, 0))
	end, scale = function(t)
		return math.min(1, t * 9) * (1 - (t / 0.95) ^ 3)
	end })
	burst(surface(pos.X, pos.Z, 0), reach * 0.75)
	for i = 1, 14 do -- anel de água
		local a = i / 14 * TAU
		SeaSplash.at(surface(pos.X + math.cos(a) * reach * 0.7, pos.Z + math.sin(a) * reach * 0.7, 0), 14, 12)
	end
	push(pos, reach, force, 45)
end

PowerEffect.OnClientEvent:Connect(function(_: any, _: any, kind: any, pos: any, extra: any)
	if type(kind) ~= "string" or string.sub(kind, 1, 6) ~= "Kraken" or typeof(pos) ~= "Vector3" or typeof(extra) ~= "Vector3" then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - Kraken.Lair).Magnitude > SHOW then
		return -- longe demais para ver: não gasta nada
	end
	if kind == "KrakenSlam" then
		slam(pos, extra.Y, extra.Z)
	elseif kind == "KrakenSweep" then
		sweep(extra.X, extra.Y, extra.Z)
	elseif kind == "KrakenInk" then
		ink(pos, extra.Y, extra.Z)
	elseif kind == "KrakenGulp" then
		gulp(pos, extra.X, extra.Y, extra.Z)
	elseif kind == "KrakenRoar" then
		roar(pos, extra.X, extra.Y, extra.Z)
	end
end)
