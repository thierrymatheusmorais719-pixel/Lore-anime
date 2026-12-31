-- Complementos do simulador para o Anime Legacy Simulator (carregado depois de sim_runtime.luau).
-- Monta a árvore do jogo (ReplicatedStorage.Modules, ServerScriptService, StarterPlayerScripts) com os
-- scripts REAIS de src/ e oferece require(ModuleScript), WaitForChild com espera, FindFirstChild recursivo etc.

local Inst = __MOCK_INST

-- WaitForChild: espera no relógio virtual (como no Roblox); com timeout devolve nil
function Inst.WaitForChild(self, name, timeout)
	local c = self._childByName[name]
	if c then
		return c
	end
	local co = coroutine.running()
	if not co or not coroutine.isyieldable() then
		error("WaitForChild travaria (fora de corrotina): " .. tostring(self._props.Name) .. "." .. name)
	end
	local limit = timeout or 15
	local waited = 0
	while waited < limit do
		SIM.task.wait(0.1)
		waited += 0.1
		c = self._childByName[name]
		if c then
			return c
		end
	end
	if timeout then
		return nil
	end
	error("WaitForChild esperou demais (no Roblox seria infinito): " .. tostring(self._props.Name) .. "." .. name)
end

local origFind = Inst.FindFirstChild
function Inst.FindFirstChild(self, name, recursive)
	local c = origFind(self, name)
	if c or not recursive then
		return c
	end
	for _, d in ipairs(self:GetDescendants()) do
		if d.Name == name then
			return d
		end
	end
	return nil
end

function Inst.GetFullName(self)
	local names = {}
	local p = self
	while p and p ~= game do
		table.insert(names, 1, p.Name)
		p = p.Parent
	end
	return table.concat(names, ".")
end

-- serviços usados pelo cliente/servidor
local Debris = game:GetService("Debris")
SIM.debris = {}
Debris.AddItem = function(_, inst, life)
	SIM.task.delay(life or 10, function()
		inst:Destroy()
	end)
end
game:GetService("Lighting").GetSunDirection = function()
	return Vector3.new(0.5, 0.6, 0.62).Unit
end
local SoundService = game:GetService("SoundService")
SIM.sounds = {}
SoundService.PlayLocalSound = function(_, s)
	table.insert(SIM.sounds, s.SoundId)
end
workspace.FallenPartsDestroyHeight = -500
local Players = game:GetService("Players")
Players.Name = "Players"
Players.RespawnTime = 5 -- padrão do Roblox

-- Humanoid:LoadCharacter usa o personagem simples do simulador
Players.CharacterAutoLoads = true

-- require de ModuleScript (instância com _moduleFn)
local cache = {}
local baseRequire = require
require = function(x)
	if type(x) == "table" and rawget(x, "_moduleFn") then
		if cache[x] == nil then
			cache[x] = rawget(x, "_moduleFn")(x)
			assert(cache[x] ~= nil, "ModuleScript não retornou nada: " .. x.Name)
		end
		return cache[x]
	end
	return baseRequire(x)
end

-- cria instâncias de script com a função do código fonte
function SIM.module(parent, name, fn)
	local m = Instance.new("ModuleScript")
	m.Name = name
	rawset(m, "_moduleFn", fn)
	m.Parent = parent
	return m
end
function SIM.script(parent, className, name, fn)
	local s = Instance.new(className)
	s.Name = name
	rawset(s, "_scriptFn", fn)
	s.Parent = parent
	return s
end
function SIM.runScript(s)
	if s.Name == "LevelService" and SIM.tough ~= false then
		return -- ele põe a vida certa do nível; o jogador resistente dos outros testes precisa da vida enorme (ver sim_niveis)
	end
	SIM.task.spawn(rawget(s, "_scriptFn"), s)
end

-- jogador: personagem padrão do simulador ao entrar (o jogo usa CharacterAutoLoads)
local baseAdd = SIM.addPlayer
function SIM.addPlayer(name, userId)
	local p = baseAdd(name, userId)
	if not p.Character then
		p:LoadCharacter()
	end
	return p
end

-- Ativa o cliente para um jogador: PlayerGui, LocalPlayer, câmera e RenderStepped
function SIM.setupClient(p, vw, vh)
	SIM.localPlayer = p
	Players.LocalPlayer = p
	local pg = Instance.new("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = p
	local cam = Instance.new("Camera")
	cam.CFrame = CFrame.new(0, 50, 0)
	cam.ViewportSize = Vector2.new(vw or 1600, vh or 900)
	cam.FieldOfView = 70 -- padrão do Roblox
	workspace.CurrentCamera = cam
	local bar = if (vh or 900) < 500 then 48 else 58
	game:GetService("GuiService").TopbarInset = { Min = Vector2.new(if bar == 48 then 96 else 116, 0), Max = Vector2.new((vw or 1600) - 12, bar), Width = (vw or 1600) - 128, Height = bar }
	SIM.classMethods.Camera = SIM.classMethods.Camera or {}
	SIM.classMethods.Camera.WorldToViewportPoint = function(self, point)
		local q = self.CFrame:PointToObjectSpace(point)
		local size, depth = self.ViewportSize, math.max(0.01, -q.Z)
		local f = size.Y / 2 / math.tan(math.rad(self.FieldOfView / 2))
		return Vector3.new(size.X / 2 + q.X / depth * f, size.Y / 2 - q.Y / depth * f, -q.Z), q.Z < 0
	end
	local rs = game:GetService("RunService")
	rs.RenderStepped = SIM.Signal()
	rs.Heartbeat = SIM.Signal()
	rs.Stepped = SIM.Signal()
	return pg
end
function SIM.frames(n, dt) -- dt maior = espera rápida
	dt = dt or 1 / 60
	local rs = game:GetService("RunService")
	for _ = 1, n do
		if rs.RenderStepped and rs.RenderStepped.Fire then
			rs.RenderStepped:Fire(dt)
		end
		if rs.Stepped and rs.Stepped.Fire then
			rs.Stepped:Fire(0, dt)
		end
		if rs.Heartbeat and rs.Heartbeat.Fire then
			rs.Heartbeat:Fire(dt)
		end
		SIM.run(dt, dt)
	end
end

-- elementos de GUI: o Roblox sempre tem AbsolutePosition/AbsoluteSize (o simulador não calcula layout aqui;
-- a prévia da HUD calcula de verdade em tools/preview/export_ui.luau)
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true }
local baseOnNew = __MOCK_ON_NEW
__MOCK_ON_NEW = function(t, cls)
	baseOnNew(t, cls)
	if cls == "Part" or cls == "MeshPart" or cls == "WedgePart" or cls == "SpawnLocation" or cls == "CornerWedgePart" then
		t._props.LocalTransparencyModifier = 0
		t._props.AssemblyLinearVelocity = Vector3.zero -- no Roblox nunca é nil
	end
	if GUI[cls] then
		t._props.AbsolutePosition = Vector2.new(0, 0)
		t._props.AbsoluteSize = Vector2.new(100, 30)
		t._props.Visible = true
	end
end

function Players.GetPlayerFromCharacter(_, char)
	for _, p in ipairs(SIM.players) do
		if p.Character == char then
			return p
		end
	end
	return nil
end

-- TweenService com interpolação no relógio virtual (Quad Out), para a prévia capturar efeitos no meio
local TweenService = game:GetService("TweenService")
local function lerp(a, b, t)
	local ta = SIM.typeof(a)
	if type(a) == "number" then
		return a + (b - a) * t
	elseif ta == "Vector3" then
		return a + (b - a) * t
	elseif type(a) == "table" and a.__type == "UDim2" then
		return UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t,
			a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t)
	elseif type(a) == "table" and a.R ~= nil and b.R ~= nil then
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end
	if ta == "CFrame" then
		return a:Lerp(b, t)
	end
	return t >= 1 and b or a
end
local EASE = {
	Linear = function(t) return t end,
	Quad = function(t) return t * t end,
	Quart = function(t) return t ^ 4 end,
	Back = function(t) return t * t * (2.70158 * t - 1.70158) end,
}
local function ease(info, t)
	local style = info[2] and EASE[info[2].Name] or EASE.Quad
	if info[3] and info[3].Name == "In" then
		return style(t)
	end
	return 1 - style(1 - t)
end
TweenService.Create = function(_, inst, info, goal)
	local duration = (type(info) == "table" and info[1]) or 1
	local tw = { Completed = SIM.Signal(), _cancel = false }
	function tw.Play()
		local from = {}
		for k in pairs(goal) do
			from[k] = inst[k]
			if k == "Position" and inst.ClassName == "Attachment" then
				from[k] = inst.CFrame and inst.CFrame.Position or from[k]
			end
		end
		SIM.task.spawn(function()
			local start = SIM.now
			while not tw._cancel do
				local t = duration > 0 and math.min(1, (SIM.now - start) / duration) or 1
				local e = t >= 1 and 1 or ease(type(info) == "table" and info or {}, t)
				for k, v in pairs(goal) do
					if from[k] ~= nil then
						inst[k] = lerp(from[k], v, e)
					else
						inst[k] = v
					end
				end
				if t >= 1 then
					break
				end
				SIM.task.wait(1 / 60)
			end
			tw.Completed:Fire(Enum.PlaybackState.Completed)
		end)
	end
	function tw.Cancel()
		tw._cancel = true
	end
	return tw
end


-- Avatar R15 SIMULADO: caixas cinza com os nomes e tamanhos do R15, no lugar do que o Roblox monta com os itens do catálogo.
-- (roupa, cabelo e rosto só existem no Roblox)
do
	local LIMBS = {
		{ "LowerTorso", 2, 0.4, 1, 0, -0.8 }, { "UpperTorso", 2, 1.6, 1, 0, 0.2 }, { "Head", 1.2, 1.2, 1.2, 0, 1.6 },
		{ "LeftUpperArm", 1, 0.9, 1, -1.5, 0.55 }, { "LeftLowerArm", 1, 0.8, 1, -1.5, -0.3 }, { "LeftHand", 1, 0.3, 1, -1.5, -0.85 },
		{ "RightUpperArm", 1, 0.9, 1, 1.5, 0.55 }, { "RightLowerArm", 1, 0.8, 1, 1.5, -0.3 }, { "RightHand", 1, 0.3, 1, 1.5, -0.85 },
		{ "LeftUpperLeg", 1, 0.9, 1, -0.5, -1.45 }, { "LeftLowerLeg", 1, 0.8, 1, -0.5, -2.3 }, { "LeftFoot", 1, 0.3, 1, -0.5, -2.85 },
		{ "RightUpperLeg", 1, 0.9, 1, 0.5, -1.45 }, { "RightLowerLeg", 1, 0.8, 1, 0.5, -2.3 }, { "RightFoot", 1, 0.3, 1, 0.5, -2.85 },
	}
	function SIM.makeR15(scale)
		local m = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = Vector3.new(2, 2, 1) * scale
		root.Transparency = 1
		root.CanCollide = false
		root.Parent = m
		for _, l in ipairs(LIMBS) do
			local p = Instance.new("Part")
			p.Name = l[1]
			p.Size = Vector3.new(l[2], l[3], l[4]) * scale
			p.CFrame = CFrame.new(Vector3.new(l[5], l[6], 0) * scale)
			p.Color = Color3.fromRGB(205, 205, 200)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = m
		end
		-- juntas do R15 (posições aproximadas): { junta, de, para, ponto }
		for _, j in ipairs({ { "Root", "HumanoidRootPart", "LowerTorso", 0, -0.9 }, { "Waist", "LowerTorso", "UpperTorso", 0, -0.6 }, { "Neck", "UpperTorso", "Head", 0, 1 },
			{ "RightShoulder", "UpperTorso", "RightUpperArm", 1.1, 0.7 }, { "RightElbow", "RightUpperArm", "RightLowerArm", 1.5, 0.1 }, { "RightWrist", "RightLowerArm", "RightHand", 1.5, -0.7 },
			{ "LeftShoulder", "UpperTorso", "LeftUpperArm", -1.1, 0.7 }, { "LeftElbow", "LeftUpperArm", "LeftLowerArm", -1.5, 0.1 }, { "LeftWrist", "LeftLowerArm", "LeftHand", -1.5, -0.7 },
			{ "RightHip", "LowerTorso", "RightUpperLeg", 0.5, -1 }, { "RightKnee", "RightUpperLeg", "RightLowerLeg", 0.5, -1.9 }, { "RightAnkle", "RightLowerLeg", "RightFoot", 0.5, -2.7 },
			{ "LeftHip", "LowerTorso", "LeftUpperLeg", -0.5, -1 }, { "LeftKnee", "LeftUpperLeg", "LeftLowerLeg", -0.5, -1.9 }, { "LeftAnkle", "LeftLowerLeg", "LeftFoot", -0.5, -2.7 } }) do
			local joint, a, b, at = Instance.new("Motor6D"), m[j[2]], m[j[3]], Vector3.new(j[4], j[5], 0) * scale
			joint.Name, joint.Part0, joint.Part1 = j[1], a, b
			joint.C0, joint.C1 = CFrame.new(at - a.CFrame.Position), CFrame.new(at - b.CFrame.Position)
			joint.Transform = CFrame.new()
			joint.Parent = b
		end
		local face = Instance.new("FaceControls")
		for _, muscle in ipairs({ "LeftEyeClosed", "RightEyeClosed", "JawDrop", "LeftBrowLowerer", "RightBrowLowerer" }) do
			face[muscle] = 0 -- no Roblox todos começam em 0
		end
		face.Parent = m.Head
		local hum = Instance.new("Humanoid")
		hum.RigType = Enum.HumanoidRigType.R15
		hum.Parent = m
		Instance.new("Animator").Parent = hum
		m.PrimaryPart = root
		return m
	end
	-- Avatar R6 SIMULADO: seis peças e as juntas com os mesmos C0/C1 (girados) do R6 de verdade
	function SIM.makeR6(scale)
		scale = scale or 1
		local m = Instance.new("Model")
		local function part(name, sx, sy, sz, x, y)
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame = name, Vector3.new(sx, sy, sz) * scale, CFrame.new(Vector3.new(x, y, 0) * scale)
			p.Color, p.Material = Color3.fromRGB(205, 205, 200), Enum.Material.SmoothPlastic
			p.Parent = m
			return p
		end
		local root = part("HumanoidRootPart", 2, 2, 1, 0, 0)
		root.Transparency, root.CanCollide = 1, false
		local torso = part("Torso", 2, 2, 1, 0, 0)
		local flip, right, left = CFrame.Angles(-math.pi / 2, 0, math.pi), CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, -math.pi / 2, 0)
		local function join(name, a, b, c0, c1, turn)
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1 = name, a, b
			j.C0, j.C1, j.Transform = CFrame.new(c0 * scale) * turn, CFrame.new(c1 * scale) * turn, CFrame.new()
			j.Parent = a
		end
		join("RootJoint", root, torso, Vector3.new(0, 0, 0), Vector3.new(0, 0, 0), flip)
		join("Neck", torso, part("Head", 2, 1, 1, 0, 1.5), Vector3.new(0, 1, 0), Vector3.new(0, -0.5, 0), flip)
		join("Right Shoulder", torso, part("Right Arm", 1, 2, 1, 1.5, 0), Vector3.new(1, 0.5, 0), Vector3.new(-0.5, 0.5, 0), right)
		join("Left Shoulder", torso, part("Left Arm", 1, 2, 1, -1.5, 0), Vector3.new(-1, 0.5, 0), Vector3.new(0.5, 0.5, 0), left)
		join("Right Hip", torso, part("Right Leg", 1, 2, 1, 0.5, -2), Vector3.new(1, -1, 0), Vector3.new(0.5, 1, 0), right)
		join("Left Hip", torso, part("Left Leg", 1, 2, 1, -0.5, -2), Vector3.new(-1, -1, 0), Vector3.new(-0.5, 1, 0), left)
		local hum = Instance.new("Humanoid")
		hum.RigType, hum.HipHeight = Enum.HumanoidRigType.R6, 0
		hum.Parent = m
		Instance.new("Animator").Parent = hum
		m.PrimaryPart = root
		return m
	end
	Players.CreateHumanoidModelFromDescriptionAsync = function(_, d)
		return SIM.makeR15(d.HeightScale or 1)
	end
	SIM.tracks = {} -- toda animação carregada, para os testes
	SIM.classMethods.Animator = {
		GetPlayingAnimationTracks = function(self)
			local list = {}
			for _, t in ipairs(SIM.tracks) do
				if t.IsPlaying and t.humanoid == self.Parent then
					table.insert(list, t)
				end
			end
			return list
		end,
		LoadAnimation = function(self, animation)
			local t = { id = animation.AnimationId, humanoid = self.Parent, IsPlaying = false, plays = 0, speed = 1, Speed = 1 }
			function t.Play()
				t.IsPlaying = true
				t.plays += 1
			end
			function t.Stop()
				t.IsPlaying = false
			end
			function t.AdjustSpeed(_, v)
				t.speed, t.Speed = v, v
			end
			table.insert(SIM.tracks, t)
			return t
		end,
	}
end

NumberRange = { new = function(a, b)
	return { a, b or a, Min = a, Max = b or a }
end }
SIM.classMethods.Sound = SIM.classMethods.Sound or {}
SIM.classMethods.Sound.Resume = function(self)
	self:Play()
end
SIM.classMethods.Sound.Pause = function(self)
	self.IsPlaying = false
end
SIM.classMethods.Sound.Play = SIM.classMethods.Sound.Play or function(self)
	self.IsPlaying = true
end
SIM.classMethods.Sound.Stop = SIM.classMethods.Sound.Stop or function(self)
	self.IsPlaying = false
end

-- Exporta partículas (Emit e Rate) e Beams para a prévia em three.js. Aproxima as regras do Roblox: velocidade, espalhamento,
-- arrasto, aceleração, tamanho/transparência ao longo da vida e curva de Bézier dos Beams.
do
	SIM.classMethods.ParticleEmitter.Emit = function(self, n)
		local list = rawget(self, "_bursts") or {}
		rawset(self, "_bursts", list)
		table.insert(list, { n = n, t = SIM.now })
	end
	local function keys(s, default) -- sequência do simulador -> { {tempo, valor}, ... }
		if type(s) ~= "table" then
			return { { 0, s or default }, { 1, s or default } }
		end
		if type(s[1]) == "table" and s[1].R == nil then
			return s[1]
		end
		return { { 0, s[1] }, { 1, s[2] or s[1] } }
	end
	local function sample(ks, t)
		for i = 2, #ks do
			if t <= ks[i][1] then
				local a, b = ks[i - 1], ks[i]
				local f = (t - a[1]) / math.max(1e-6, b[1] - a[1])
				if type(a[2]) == "number" then
					return a[2] + (b[2] - a[2]) * f
				end
				return a[2]:Lerp(b[2], f)
			end
		end
		return ks[#ks][2]
	end
	-- SIM.steady (vídeo): cada partícula tem a sua sorte guardada, senão tudo pularia de lugar a cada quadro
	local state: number? = nil
	local ids, count = {}, 0
	local function seed(d, key)
		if key then
			if not ids[d] then
				count += 1
				ids[d] = count
			end
			state = (key * 48271 + ids[d] * 69621 + 11) % 2147483647
		else
			state = nil
		end
	end
	local function rnd()
		if not state then
			return math.random()
		end
		state = (state * 48271 + 12345) % 2147483647
		return state / 2147483647
	end
	local function range(r, default)
		if type(r) ~= "table" then
			return default
		end
		local a, b = r[1], r[2] or r[1]
		return a + (b - a) * rnd()
	end
	local function f(...)
		local t = { ... }
		for i, v in ipairs(t) do
			t[i] = string.format("%.3f", v)
		end
		return table.concat(t, ",")
	end
	local function tex(s)
		local id = s and string.match(s, "^rbxassetid://(%d+)$") -- imagem do catálogo: a prévia usa data/tex/id_<número>.png
		return id and "id_" .. id or s and string.match(s, "([%w_]+)%.%a+$") or ""
	end
	local function world(att)
		local host = att.Parent
		if host and host.ClassName == "Attachment" and not att:IsA("BasePart") then -- ponto dentro de ponto
			return world(host) * (att.CFrame or CFrame.new())
		end
		return att:IsA("BasePart") and att.CFrame or host.CFrame * (att.CFrame or CFrame.new(att.Position or Vector3.zero))
	end
	local DIR = { Top = Vector3.yAxis, Bottom = -Vector3.yAxis, Front = -Vector3.zAxis, Back = Vector3.zAxis, Right = Vector3.xAxis, Left = -Vector3.xAxis }
	function SIM.cloudJson(id, weather) -- cor, cobertura e densidade das nuvens que o Scenery usaria
		local mods = game:GetService("ReplicatedStorage").Modules
		local w = require(mods.WeatherConfig).get(weather or "Sol")
		local c, cover, density = require(mods.Scenery).clouds(id, w)
		return string.format('"clouds":[%d,%d,%d,%.3f,%.3f]', c.R * 255, c.G * 255, c.B * 255, cover, density)
	end
	function SIM.exportFx(roots)
		local out = {}
		for _, root in ipairs(roots) do
			for _, d in ipairs(root:GetDescendants()) do
				if d.ClassName == "Beam" and d.Attachment0 and d.Attachment1 and d.Enabled ~= false and (d.Width0 > 0.02 or d.Width1 > 0.02) then
					local a, b = world(d.Attachment0), world(d.Attachment1)
					local p1 = a.Position + a.RightVector * (d.CurveSize0 or 0)
					local p2 = b.Position - b.RightVector * (d.CurveSize1 or 0)
					local c, al = keys(d.Color), keys(d.Transparency, 0)
					local cols = {}
					for i = 0, 4 do
						local k, t = sample(c, i / 4), sample(al, i / 4)
						table.insert(cols, "[" .. f(k.R, k.G, k.B, 1 - t) .. "]")
					end
					table.insert(out, string.format('{"k":"beam","b":[%s],"w":[%s],"c":[%s],"br":%s,"tex":"%s","le":%s,"z":%s,"rep":%s,"off":%s}',
						f(a.X, a.Y, a.Z, p1.X, p1.Y, p1.Z, p2.X, p2.Y, p2.Z, b.X, b.Y, b.Z), f(d.Width0, d.Width1), table.concat(cols, ","), f(d.Brightness or 1),
						tex(d.Texture), f(d.LightEmission or 0), f(d.ZOffset or 0), f(d.TextureMode == Enum.TextureMode.Wrap and (a.Position - b.Position).Magnitude / (d.TextureLength or 1) or d.TextureLength or 0), f((d.TextureSpeed or 0) * SIM.now % 1)))
				elseif d.ClassName == "SurfaceGui" and d.Parent.Name == "GarraFolha" and d.Enabled then -- imagens na frente de uma peça fina (VfxGarra)
					local cf, z = world(d.Parent), d.Parent.Size
					for _, l in ipairs(d:GetChildren()) do
						if l.ClassName == "ImageLabel" and l.ImageTransparency < 0.99 then
							table.insert(out, string.format('{"k":"folha","m":[%s],"s":%s,"r":%s,"c":[%s],"br":%s,"tex":"%s","z":%s}', f(cf:GetComponents()), f(z.X * l.Size.X.Scale), f(l.Rotation), f(l.ImageColor3.R, l.ImageColor3.G, l.ImageColor3.B, 1 - l.ImageTransparency), f(d.Brightness), tex(l.Image), f(l.ZIndex)))
						end
					end
				elseif d.ClassName == "BillboardGui" and d.Name == "Quadro" and d.Enabled then -- efeito desenhado quadro a quadro
					local p, b, c = world(d.Adornee).Position, d:GetChildren()[1], d:GetChildren()[2]
					local cell = b.ImageRectSize.Y -- X negativo = espelhado
					local mirror = b.ImageRectSize.X < 0
					local wide = d:GetAttribute("Folha") == "Aura"
					table.insert(out, string.format('{"k":"flip","tex":"%s","p":[%s],"s":%s,"q":[%s],"c":[%s],"hot":[%s],"a":%s,"r":%s,"z":%s,"lit":%s,"h":%s,"off":[%s],"rows":%d,"mir":%s,"v":[0,0,0]}', d:GetAttribute("Folha"), f(p.X, p.Y, p.Z), f(d.Size.X.Scale),
						f(b.ImageRectOffset.X / cell - (if mirror then 1 else 0), b.ImageRectOffset.Y / cell), f(b.ImageColor3.R, b.ImageColor3.G, b.ImageColor3.B), f(c.ImageColor3.R, c.ImageColor3.G, c.ImageColor3.B), f(1 - b.ImageTransparency), f(b.Rotation), f(d.StudsOffset.Z), if d.LightInfluence > 0.5 then "true" else "false", f(d.Size.Y.Scale), f(d.StudsOffset.X, d.StudsOffset.Y), if wide then 2 else 4, if mirror then "true" else "false"))
				elseif d.ClassName == "PointLight" and d.Enabled ~= false and (d.Brightness or 0) > 0.05 then
					local p = world(d.Parent).Position
					table.insert(out, string.format('{"k":"light","p":[%s],"c":[%s],"br":%s,"range":%s}', f(p.X, p.Y, p.Z), f(d.Color.R, d.Color.G, d.Color.B), f(d.Brightness), f(d.Range)))
				elseif d.ClassName == "ParticleEmitter" and (d.Enabled ~= false or rawget(d, "_bursts")) then
					local base = world(d.Parent)
					local ages = {}
					for _, burst in ipairs(rawget(d, "_bursts") or {}) do
						for n = 1, burst.n do
							local key = if SIM.steady then math.floor(burst.t * 997) * 131 + n * 7919 else nil
							seed(d, key)
							local life = range(d.Lifetime, 5)
							if SIM.now - burst.t < life then
								table.insert(ages, { SIM.now - burst.t, life, key })
							end
						end
					end
					seed(d, if SIM.steady then 5 else nil)
					for n = 1, if d.Enabled == false then 0 else math.min(200, (d.Rate or 0) * range(d.Lifetime, 1)) do
						local key = if SIM.steady then n * 104729 + 3 else nil
						seed(d, key)
						local life = range(d.Lifetime, 5)
						local turn = rnd() + (if key then SIM.now / life else 0) -- no vídeo cada partícula envelhece e renasce
						table.insert(ages, { turn % 1 * life, life, key and key + math.floor(turn) * 31 })
					end
					local dir = DIR[d.EmissionDirection and d.EmissionDirection.Name or "Top"]
					local spread = d.SpreadAngle or { X = 0, Y = 0 }
					local drag, acc = d.Drag or 0, d.Acceleration or Vector3.zero
					for _, x in ipairs(ages) do
						local age, life = x[1], x[2]
						seed(d, x[3])
						local t = age / life
						local side = math.abs(dir.Y) > 0.5 and Vector3.xAxis or Vector3.yAxis
						local other = dir:Cross(side)
						local ax, ay = math.rad(spread.X) * (rnd() * 2 - 1), math.rad(spread.Y) * (rnd() * 2 - 1)
						local v = dir * math.cos(ax) * math.cos(ay) + side * math.sin(ax) + other * math.cos(ax) * math.sin(ay)
						v = base.Rotation * v
						local vel = v * range(d.Speed, 5)
						local travel = drag > 0 and (1 - 0.5 ^ (drag * age)) / (drag * math.log(2)) or age
						local p = base.Position + vel * travel + acc * age * age * 0.5
						if d.Parent:IsA("BasePart") then
							local z = d.Parent.Size
							p += base.Rotation * Vector3.new((rnd() - 0.5) * z.X, (rnd() - 0.5) * z.Y, (rnd() - 0.5) * z.Z)
						end
						local c = sample(keys(d.Color), t)
						local size = sample(keys(d.Size, 1), t)
						local alpha = 1 - sample(keys(d.Transparency, 0), t)
						local lying = d.Orientation == Enum.ParticleOrientation.VelocityPerpendicular
						local along = lying or d.Orientation == Enum.ParticleOrientation.VelocityParallel
						local layout = d.FlipbookLayout and d.FlipbookLayout.Name
						local grid = if layout == "Grid4x4" then 4 elseif layout == "Grid2x2" then 2 elseif layout == "Grid8x8" then 8 else 0 -- quadro da vez (OneShot)
						local cells = math.max(1, grid * grid)
						local frame = if grid > 0 then (math.floor(t * cells) + (if d.FlipbookStartRandom then math.floor(rnd() * cells) else 0)) % cells else -1
						if size > 0.03 and alpha > 0.01 then
							table.insert(out, string.format('{"k":"p","p":[%s],"s":%s,"sq":%s,"r":%s,"c":[%s],"br":%s,"tex":"%s","le":%s,"z":%s,"v":[%s],"fl":%d,"fr":%d,"g":%d}', f(p.X, p.Y, p.Z), f(size),
								f(d.Squash and sample(keys(d.Squash, 0), t) or 0), f(range(d.Rotation, 0) + range(d.RotSpeed, 0) * age), f(c.R, c.G, c.B, alpha), f(d.Brightness or 1), tex(d.Texture),
								f(d.LightEmission or 0), f(d.ZOffset or 0), along and f(v.X, v.Y, v.Z) or "0,0,0", if lying then 1 else 0, frame, grid))
						end
					end
				end
			end
		end
		return out
	end
end
game:GetService("ReplicatedStorage"):SetAttribute("PularMenu", true) -- os cenários começam jogando; sim_lobby liga a tela inicial
