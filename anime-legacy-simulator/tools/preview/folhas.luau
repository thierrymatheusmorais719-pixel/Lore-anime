-- Usado pelas prévias: veste as árvores com o módulo Foliage do jogo e diz ao desenhista qual malha pintada é cada peça.
local function folhasDaPrevia()
	local Modules = game:GetService("ReplicatedStorage").Modules
	local SeaMesh = require(Modules.SeaMesh)
	local nameOf, shapeOf = {}, {}
	local pieces, clone = SeaMesh.pieces, SeaMesh.clone
	SeaMesh.pieces = function(name)
		local list = pieces(name)
		for key, piece in pairs(list) do
			nameOf[piece] = "Sea:" .. name .. "/" .. key
		end
		return list
	end
	SeaMesh.clone = function(piece, scale, parent)
		local p, offset = clone(piece, scale, parent)
		shapeOf[p] = nameOf[piece]
		return p, offset
	end
	local Foliage = require(Modules.Foliage)
	local TREES = { Tree = true, CherryTree = true, PineTree = true, AncientTree = true, GiantTree = true, GreatSakura = true, Treehouse = true, WildTree = true }
	SHAPE = function(d) -- forma da peça para o render.html (nil = peça comum)
		return shapeOf[d]
	end
	DRESS = function(root)
		if not Foliage.load() then
			print("ERRO: sem malhas de folha")
			return
		end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Model") and TREES[d.Name] then
				Foliage.dress(d)
			elseif d.Name == "Bush" and d:IsA("BasePart") then
				Foliage.dressBush(d)
			elseif (d.Name == "TallGrass" or d.Name == "GrassBlade") and d:IsA("BasePart") then
				Foliage.dressGrass(d)
			elseif d.Name == "Vine" and d:IsA("BasePart") then
				Foliage.dressVine(d)
			end
		end
	end
	FACES = Foliage.faces
	local done = false
	task.spawn(function() -- montar as malhas espera alguns quadros
		Foliage.load()
		SeaMesh.pieces("Guardioes")
		done = true
	end)
	while not done do
		SIM.run(0.5)
	end
end
folhasDaPrevia()

-- CENA=raposa: a clareira com a Enko desenhada pelo FoxClient do jogo; um quadro de cada golpe
RAPOSA_CENA = function(collect, terrain, list, mats, mood)
	local RS, V = game:GetService("ReplicatedStorage"), Vector3.new
	local C, SeaConfig, T = require(RS.Modules.FoxConfig), require(RS.Modules.SeaConfig), require(RS.Modules.SeaTerrain)
	local isle = SeaConfig.get("Toca")
	local yaw = CFrame.Angles(0, 0, 0)
	local at = isle.Center + V(0, 0, 60)
	local function ground(p)
		return V(p.X, T.ground(isle, p.X - isle.Center.X, p.Z - isle.Center.Z), p.Z)
	end
	local foot = ground(at)
	local model = Instance.new("Model")
	model.Name = C.Id
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Transparency = 1
	root.CFrame = CFrame.new(foot + V(0, C.BodyHeight, 0)) * CFrame.Angles(0, 0, 0)
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("EnemyId", C.Id)
	model:SetAttribute("Alive", true)
	model:SetAttribute("Fox", "Parada")
	local enemies = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	enemies.Name = "Enemies"
	model.Parent = enemies
	enemies.Parent = workspace
	local remotes = RS:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = RS
	local effect = remotes:FindFirstChild("PowerEffect") or Instance.new("RemoteEvent")
	effect.Name = "PowerEffect"
	effect.Parent = remotes
	local p = SIM.addPlayer("Jogador", 1)
	SIM.localPlayer = p
	p.Character = SIM.makeCharacter(p)
	SIM.setupClient(p, 1600, 900)
	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "LocalFx"
	fxFolder.Parent = workspace
	require(RS.Modules.Vfx).start(fxFolder)
	for _, s in ipairs(GAME.client) do
		if s.Name == "FoxClient" then
			SIM.runScript(s)
		end
	end
	local camera = workspace.CurrentCamera
	local face = root.CFrame.LookVector
	local side = root.CFrame.RightVector
	local still, light = collect({ workspace.Sea.Toca }, 0)
	local land = terrain(isle, 5)
	local function shot(name, eye, look)
		camera.CFrame = CFrame.lookAt(eye, look)
		local moving, more = collect({ workspace.FoxFx, fxFolder }, 0)
		local vfx = table.concat(SIM.exportFx({ workspace.FoxFx, fxFolder }), ",")
		print(string.format('SCENE luta_%s {' .. (SKIN_MAPS or "") .. '"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[%s],"parts":[%s],"boards":[],"fx":[%s],"cam":{"p":%s,"l":%s,"f":68},"vfx":[%s],"moods":[%s]}',
			name, list(foot.X, foot.Y, foot.Z), table.concat(mats, ","), land, still .. (if moving ~= "" then "," .. moving else ""), light .. (if more ~= "" and light ~= "" then "," else "") .. more, list(eye.X, eye.Y, eye.Z), list(look.X, look.Y, look.Z), vfx, mood("Folhas")))
	end
	local function fire(kind, pos, extra)
		effect:FireAllClients(nil, "", kind, pos, extra)
	end
	local eye = foot + face * 400 + side * 150 + V(0, 46, 0)
	camera.CFrame = CFrame.lookAt(eye, foot + V(0, 110, 0))
	for _ = 1, 40 do -- espera as malhas dela ficarem prontas
		SIM.frames(60)
		local fx = workspace:FindFirstChild("FoxFx")
		if fx and fx:FindFirstChild("Enko") then break end
	end
	SIM.frames(60)
	shot("raposa_parada", eye, foot + V(0, 110, 0))
	shot("raposa_ilha", foot + face * 640 + side * 480 + V(0, 330, 0), foot + V(0, 40, 0))
	shot("raposa_porte", foot + face * 380 - side * 60 + V(0, 12, 0), foot + V(0, 120, 0))
	local spot = ground(foot + face * C.Claw.Reach)
	fire("FoxClaw", spot, V(0, C.Claw.Radius, 1))
	SIM.frames(48)
	shot("raposa_garra1", foot + face * 330 + side * 200 + V(0, 50, 0), foot + face * 60 + V(0, 70, 0))
	SIM.frames(18)
	shot("raposa_garra2", foot + face * 330 + side * 200 + V(0, 50, 0), foot + face * 60 + V(0, 60, 0))
	SIM.frames(220)
	fire("FoxRoar", foot, V(0, C.Roar.Radius, 1.35))
	SIM.frames(97)
	shot("raposa_rugido", foot + face * 330 + side * 200 + V(0, 50, 0), foot + V(0, 90, 0))
	SIM.frames(260)
	model:SetAttribute("Enraged", true)
	SIM.frames(120)
	fire("FoxCharge", foot, V(0, C.Sphere.Core, C.Sphere.Charge))
	SIM.frames(96) -- boca para o céu, a energia preta e a branca subindo
	shot("raposa_carga", foot + face * 252 + side * 313 + V(0, 54, 0), foot + face * 61 + V(0, 125, 0))
	SIM.frames(6)
	shot("raposa_carga2", foot + face * 401 + side * 48 + V(0, 38, 0), foot + face * 68 + V(0, 131, 0))
	SIM.frames(50) -- a mira travou: esfera espremida, cabeça baixa
	shot("raposa_mira", foot + face * 286 + side * 230 + V(0, 44, 0), foot + face * 88 + V(0, 80, 0))
	SIM.frames(32)
	shot("raposa_esfera", foot + face * 286 + side * 156 + V(0, 44, 0), foot + face * 88 + V(0, 92, 0))
	fire("FoxShot", foot + face * 211 - side * 150, foot + face * -C.Mouth.Z + V(0, C.Mouth.Y, 0))
	SIM.frames(10)
	shot("raposa_tiro", foot + face * 340 + side * 136 + V(0, 38, 0), foot + face * 170 - side * 54 + V(0, 76, 0))
	SIM.frames(12)
	local goal = ground(foot + face * 211 - side * 150)
	fire("FoxBurst", goal, V(0, C.Sphere.Radius, C.Sphere.Crater))
	SIM.frames(27)
	shot("raposa_explosao", foot + face * 435 - side * 68 + V(0, 54, 0), goal + V(0, 109, 0))
	for i, n in ipairs({ 11, 27, 60 }) do
		SIM.frames(n)
		shot("raposa_explosao" .. i + 1, foot + face * 560 - side * 120 + V(0, 90, 0), goal + V(0, 120, 0))
	end
	SIM.frames(132)
	fire("FoxLeap", goal, V(0.7, C.Leap.Radius, 1.7))
	SIM.frames(76)
	shot("raposa_salto", foot + face * 252 + side * 150 + V(0, 22, 0), foot + face * 88 - side * 61 + V(0, 190, 0))
	SIM.frames(300)
	-- a rajada, a chuva e o raio
	local wide, mid = foot + face * 520 + side * 330 + V(0, 90, 0), foot + face * 190 + V(0, 70, 0)
	local mouth = foot + face * -C.Mouth.Z + V(0, C.Mouth.Y, 0)
	local spots = {}
	for i = 1, C.Volley.Count do spots[i] = ground(foot + face * (330 + i % 2 * 40) + side * (-150 + i * 50)) end
	fire("FoxGather", foot, V(C.Volley.Charge, C.Volley.Gap, C.Volley.Count))
	for i = 1, C.Volley.Count do
		task.delay(C.Volley.Charge + (i - 1) * C.Volley.Gap - C.Volley.Lock, fire, "FoxMark", spots[i], V(0, C.Volley.Radius, 1.4))
		task.delay(C.Volley.Charge + (i - 1) * C.Volley.Gap, function()
			fire("FoxSpit", spots[i], mouth)
			task.delay((spots[i] - mouth).Magnitude / C.Volley.Speed, fire, "FoxPop", spots[i], V(C.Volley.Core, C.Volley.Radius, C.Volley.Crater))
		end)
	end
	SIM.frames(120)
	shot("raposa_rajada1", wide, mid)
	SIM.frames(48)
	shot("raposa_rajada2", wide, mid)
	SIM.frames(420)
	fire("FoxSky", foot, V(0, C.Sphere.Core * 0.8, C.Rain.Charge))
	for i = 1, C.Rain.Rage do
		task.delay(C.Rain.Charge + C.Rain.Up + i * C.Rain.Gap, function()
			local g = ground(foot + face * (290 + math.cos(i * 2.4) * 30 * math.sqrt(i)) + side * math.sin(i * 2.4) * 38 * math.sqrt(i))
			fire("FoxMark", g, V(0, C.Rain.Radius, C.Rain.Fall))
			fire("FoxDrop", g, V(0, C.Rain.Core, C.Rain.Fall))
			task.delay(C.Rain.Fall, fire, "FoxPop", g, V(C.Rain.Core, C.Rain.Radius, C.Rain.Crater))
		end)
	end
	SIM.frames(120)
	shot("raposa_chuva1", foot + face * 430 + side * 260 + V(0, 40, 0), foot + face * 90 + V(0, 150, 0))
	SIM.frames(28)
	shot("raposa_chuva2", foot + face * 560 + side * 330 + V(0, 40, 0), foot + face * 120 + V(0, 190, 0))
	SIM.frames(168)
	shot("raposa_chuva3", foot + face * 640 + side * 300 + V(0, 110, 0), foot + face * 200 + V(0, 100, 0))
	SIM.frames(420)
	fire("FoxSweep", foot, V(-0.87, 0.87, 300))
	for i = 1, C.Beam.Points do
		local k = (i - 1) / (C.Beam.Points - 1)
		local g = ground(foot + CFrame.Angles(0, -0.87 + 1.74 * k, 0).LookVector * 300)
		fire("FoxMark", g, V(0, C.Beam.Radius, C.Beam.Charge + C.Beam.Sweep * k))
		task.delay(C.Beam.Charge + C.Beam.Sweep * k, fire, "FoxPop", g, V(C.Beam.Width, C.Beam.Radius, C.Beam.Crater))
	end
	SIM.frames(102)
	shot("raposa_raio1", wide, mid)
	SIM.frames(42)
	shot("raposa_raio2", wide, mid)
	SIM.frames(36)
	shot("raposa_raio3", wide, mid)
end

-- CENA=bosque: a ilha Bosque Selvagem com as feras, os mansos e as montarias desenhados pelos scripts do jogo
BOSQUE_CENA = function(collect, terrain, list, mats, mood)
	local RS, V, FLAT = game:GetService("ReplicatedStorage"), Vector3.new, Vector3.new(1, 0, 1)
	local M = RS.Modules
	local SeaConfig, T, GameConfig, MountConfig = require(M.SeaConfig), require(M.SeaTerrain), require(M.GameConfig), require(M.MountConfig)
	local Feras = require(game:GetService("ServerScriptService").Combat.Feras)
	local isle = SeaConfig.get("Bosque")
	local function ground(x, z)
		return V(isle.Center.X + x, T.ground(isle, x, z), isle.Center.Z + z)
	end
	workspace.Raycast = function(_, from, dir) -- no jogo o raio acerta o relevo; aqui, a mesma conta dele
		local y = T.ground(isle, from.X - isle.Center.X, from.Z - isle.Center.Z)
		local gap = from.Y - y
		return if dir.Y < 0 and gap >= 0 and gap <= -dir.Y then { Position = V(from.X, y, from.Z), Distance = gap, Normal = V(0, 1, 0), Material = Enum.Material.Grass, Instance = workspace.Terrain } else nil
	end
	local enemies = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	enemies.Name = "Enemies"
	enemies.Parent = workspace
	local remotes = RS:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = RS
	local ask = Instance.new("RemoteEvent")
	ask.Name = "MountRequest"
	ask.Parent = remotes
	local p = SIM.addPlayer("Jogador", 1)
	SIM.localPlayer = p
	p.Character = SIM.makeCharacter(p)
	SIM.setupClient(p, 1600, 900)
	local me = p.Character.HumanoidRootPart
	me.CFrame = CFrame.new(isle.Center + V(0, 400, 0))
	for _, s in ipairs(GAME.client) do
		if s.Name == "FerasClient" or s.Name == "RideClient" then
			SIM.runScript(s)
		end
	end
	local camera = workspace.CurrentCamera
	local still, light = collect({ workspace.Sea.Bosque, workspace.Sea.Docks.Bosque }, 0)
	local land = terrain(isle, 5)
	local dollFolder = Instance.new("Folder")
	dollFolder.Parent = workspace
	local function shot(name, eye, look, fov)
		camera.CFrame = CFrame.lookAt(eye, look)
		local moving = collect({ enemies, workspace.TameAnimals, workspace.Rides, dollFolder }, 0)
		print(string.format('SCENE bosque_%s {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[%s],"parts":[%s],"boards":[],"fx":[%s],"cam":{"p":%s,"l":%s,"f":%d},"vfx":[],"moods":[%s]}',
			name, list(look.X, look.Y, look.Z), table.concat(mats, ","), land, still .. (if moving ~= "" then "," .. moving else ""), light, list(eye.X, eye.Y, eye.Z), list(look.X, look.Y, look.Z), fov or 56, mood("Bosque")))
	end
	-- lugar plano e sem árvore nem pedra num raio de `clearing`, o mais perto possível de (x, z)
	local blocks = {}
	for _, d in ipairs(workspace.Sea.Bosque:GetDescendants()) do
		if d:IsA("BasePart") and d.Size.Magnitude > 3 then
			local c = d.Position - isle.Center
			local reach = d.Size.Magnitude / 2
			local floor = T.ground(isle, c.X, c.Z)
			if d.Position.Y + reach > floor + 1.5 and d.Position.Y - reach < floor + 14 then
				table.insert(blocks, { c.X, c.Z, math.min(reach, 14) })
			end
		end
	end
	local function open(x, z, clearing)
		local best, score = V(x, 0, z), 1e9
		for dx = -110, 110, 10 do
			for dz = -110, 110, 10 do
				local px, pz = x + dx, z + dz
				local here = T.ground(isle, px, pz)
				local slope = 0
				for a = 0, 7 do
					slope = math.max(slope, math.abs(T.ground(isle, px + math.cos(a * math.pi / 4) * clearing, pz + math.sin(a * math.pi / 4) * clearing) - here))
				end
				local worst = 0
				for _, k in ipairs(blocks) do
					worst = math.max(worst, clearing + k[3] - math.sqrt((k[1] - px) ^ 2 + (k[2] - pz) ^ 2))
				end
				local cost = math.sqrt(dx * dx + dz * dz) * 0.05 + slope * 1.5 + worst * 3 + (if here < SeaConfig.Water + 4 then 500 else 0)
				if cost < score then
					best, score = V(px, 0, pz), cost
				end
			end
		end
		return best.X, best.Z
	end
	-- fera andando de (x, z) para o lado `yaw`, com `speed` studs por segundo
	local pack = {}
	local function beast(id, x, z, yaw, speed)
		local config = GameConfig.getEnemy(id)
		local model = Feras.create(config)
		model.Name = id
		model:SetAttribute("Alive", true)
		model.Parent = enemies
		local one = { model = model, x = x, z = z, yaw = math.rad(yaw), speed = speed, up = 3 * config.Scale }
		table.insert(pack, one)
		return one
	end
	local function frames(n)
		for _ = 1, n do
			for _, one in ipairs(pack) do
				local dir = CFrame.Angles(0, one.yaw, 0).LookVector
				one.x += dir.X * one.speed / 60
				one.z += dir.Z * one.speed / 60
				one.model.HumanoidRootPart.CFrame = CFrame.new(ground(one.x, one.z) + V(0, one.up, 0)) * CFrame.Angles(0, one.yaw, 0)
			end
			SIM.frames(1)
		end
	end
	local function clear()
		for _, one in ipairs(pack) do
			one.model:Destroy()
		end
		pack = {}
	end
	local function near(x, z, dx, dy, dz, look)
		local at = ground(x, z)
		return at + V(dx, dy, dz), at + V(0, look, 0)
	end
	camera.CFrame = CFrame.lookAt(ground(80, -180) + V(0, 20, 0), ground(105, -195))

	-- a alcateia: um dá o bote, os outros vêm atrás
	local x, z = open(150, 150, 24)
	camera.CFrame = CFrame.lookAt(ground(x, z) + V(0, 14, 24), ground(x, z))
	local a = beast("LoboSelvagem", x, z, 200, 0)
	beast("LoboSelvagem", x + 11, z - 21, 205, 9)
	beast("LoboSelvagem", x - 7, z - 23, 190, 9)
	frames(90)
	a.model:SetAttribute("Windup", workspace:GetServerTimeNow() + 0.55)
	frames(30)
	shot("lobos", near(x, z, 4, 5, 18, 3))
	clear()
	x, z = open(-178, -180, 24)
	camera.CFrame = CFrame.lookAt(ground(x, z) + V(0, 14, 24), ground(x, z))
	beast("TigreListrado", x - 7, z - 11, 215, 6)
	beast("TigreListrado", x + 9, z - 7, 165, 0)
	frames(90)
	shot("tigres", near(x, z, 6, 5, 16, 3))
	clear()
	x, z = open(-210, 150, 24)
	camera.CFrame = CFrame.lookAt(ground(x, z) + V(0, 14, 24), ground(x, z))
	beast("UrsoPardo", x - 13, z - 12, 215, 5)
	local b = beast("UrsoPardo", x + 2, z, 190, 0)
	frames(90)
	b.model:SetAttribute("Windup", workspace:GetServerTimeNow() + 0.55)
	frames(26)
	shot("ursos", near(x, z, -8, 7, 21, 4))
	clear()
	-- boss na clareira mais perto da toca
	x, z = open(-280, 20, 34)
	camera.CFrame = CFrame.lookAt(ground(x, z) + V(0, 14, 40), ground(x, z))
	local boss = beast("BossUrso", x, z, 200, 0)
	frames(90)
	shot("boss", near(x, z, 7, 8, 33, 9))
	boss.model:SetAttribute("Slam", workspace:GetServerTimeNow() + 1.4)
	frames(46)
	shot("boss_pancada", near(x, z, 12, 7, 36, 13))
	clear()
	-- mansos
	local best = nil
	camera.CFrame = CFrame.lookAt(ground(0, 60) + V(0, 30, 0), ground(0, 0))
	SIM.frames(240)
	-- de cada manso, o que estiver no lugar mais aberto
	local stars = {}
	for _, home in ipairs(workspace.TameAnimals:GetChildren()) do
		local body = home:FindFirstChild("Body")
		if body then
			local c, room = body.Position - isle.Center, 1e9
			for _, k in ipairs(blocks) do
				room = math.min(room, math.sqrt((k[1] - c.X) ^ 2 + (k[2] - c.Z) ^ 2) - k[3])
			end
			if not stars[home.Name] or room > stars[home.Name].room then
				stars[home.Name] = { body = body, head = home:FindFirstChild("Head") or body, room = room }
			end
		end
	end
	for name, star in pairs(stars) do
		local reach = if name == "Coruja" then 5.5 elseif name == "Esquilo" then 6 else 9
		local face = star.body.CFrame.LookVector * FLAT * reach + star.body.CFrame.RightVector * FLAT * reach * 0.6
		camera.CFrame = CFrame.lookAt(star.body.Position + face + V(0, 3, 0), star.body.Position)
		SIM.frames(60)
		local at = star.body.Position
		face = star.head.CFrame.LookVector * FLAT * reach + star.body.CFrame.RightVector * FLAT * reach * 0.6
		shot("manso_" .. name, at + face + V(0, 2, 0), at + V(0, 0.4, 0), 44)
	end
	-- montarias: o boneco simples faz o papel do avatar do jogador
	local doll = {}
	local function limb(size, cf, color)
		local q = Instance.new("Part")
		q.Size, q.Color, q.Material = size, color, Enum.Material.SmoothPlastic
		q.Parent = dollFolder
		table.insert(doll, { q, cf })
	end
	local SKIN, SHIRT, PANTS, HAIR = Color3.fromRGB(236, 188, 150), Color3.fromRGB(206, 58, 48), Color3.fromRGB(38, 42, 62), Color3.fromRGB(40, 28, 26)
	limb(V(2, 1.7, 1), CFrame.new(0, 0.2, 0), SHIRT)
	limb(V(2, 0.4, 1), CFrame.new(0, -0.8, 0), PANTS)
	limb(V(1.2, 1.2, 1.2), CFrame.new(0, 1.65, 0), SKIN)
	limb(V(1.36, 0.6, 1.36), CFrame.new(0, 2.12, 0.05), HAIR)
	limb(V(1.36, 0.7, 0.4), CFrame.new(0, 1.7, 0.55), HAIR)
	for side = -1, 1, 2 do -- mesmas juntas do RideClient: coxa para a frente e aberta, joelho dobrado
		local hip = CFrame.new(side * 0.5, -0.85, 0) * CFrame.Angles(1.12, 0, 0) * CFrame.Angles(0, 0, side * 0.62)
		local knee = hip * CFrame.new(0, -1.15, 0) * CFrame.Angles(-1.15, 0, 0)
		limb(V(0.95, 1.3, 0.95), hip * CFrame.new(0, -0.55, 0), PANTS)
		limb(V(0.9, 1.3, 0.9), knee * CFrame.new(0, -0.6, 0), PANTS)
		limb(V(0.95, 0.35, 1.2), knee * CFrame.new(0, -1.35, -0.15), HAIR)
		local shoulder = CFrame.new(side * 1.45, 0.8, 0) * CFrame.Angles(0.72, 0, -side * 0.12)
		limb(V(0.9, 1.1, 0.9), shoulder * CFrame.new(0, -0.4, 0), SHIRT)
		limb(V(0.85, 1.1, 0.85), shoulder * CFrame.new(0, -0.9, 0) * CFrame.Angles(0.62, 0, 0) * CFrame.new(0, -0.5, 0), SKIN)
	end
	local function ride(id, name, x, z, yaw, speed, height, tilt, shots, time)
		local mount = MountConfig.get(id)
		p:SetAttribute("Mount", id)
		p.Character.Humanoid.HipHeight = MountConfig.hip(mount)
		local dir = CFrame.Angles(0, math.rad(yaw), 0).LookVector
		x, z = open(x, z, 30)
		x -= dir.X * speed * (time or 110) / 60 -- termina no meio da clareira
		z -= dir.Z * speed * (time or 110) / 60
		for i = 1, time or 110 do
			local at = ground(x + dir.X * speed * i / 60, z + dir.Z * speed * i / 60) * (if height > 0 then FLAT else V(1, 1, 1)) + V(0, height + MountConfig.hip(mount) + 1, 0)
			me.CFrame = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0) * tilt
			camera.CFrame = CFrame.lookAt(at + V(20, 10, 20), at)
			SIM.frames(1)
		end
		for _, d in ipairs(doll) do
			d[1].CFrame = me.CFrame * d[2]
		end
		for i, s in ipairs(shots) do
			local at = me.Position
			shot(name .. i, at + dir * s[1] + dir:Cross(V(0, 1, 0)) * s[2] + V(0, s[3], 0), at + V(0, s[4], 0), s[5])
		end
	end
	ride("MontariaUrso", "montar_urso", 70, 10, 100, 24, 0, CFrame.identity, { { 15, 14, 1.5, -2.5 } })
	ride("MontariaLobo", "montar_lobo", 70, 10, 100, 34, 0, CFrame.identity, { { 14, 14, 1.5, -2.5 } })
	ride("MontariaDragao", "montar_dragao_chao", 70, 10, 100, 0, 0, CFrame.identity, { { 20, 20, 3, -2 } })
	ride("MontariaDragao", "montar_dragao", 60, 60, 130, 60, 92, CFrame.Angles(0.14, 0, 0) * CFrame.Angles(0, 0, 0.16), { { 32, 26, 7, 0 }, { -44, 14, 17, 2 } }, 190)
	-- miniaturas da janela Montarias, com a mesma câmera dela
	local SeaPose, LandPose = require(M.SeaPose), require(M.LandPose)
	for _, mount in ipairs(MountConfig.Mounts) do
		local box = Instance.new("Folder")
		box.Parent = workspace
		local rig
		task.spawn(function() -- montar a malha espera alguns quadros
			rig = SeaPose.mount(mount, 1, box)
		end)
		while not rig do
			SIM.run(0.2)
		end
		for _ = 1, 40 do
			if mount.Kind == "Mar" then
				SeaPose.swim(rig, CFrame.identity, 1 / 60, 0.4)
			elseif mount.Kind == "Ceu" then
				LandPose.step(rig, CFrame.identity, 1 / 60, 30, { fly = 1, climb = 0.1 })
			else
				LandPose.step(rig, CFrame.identity, 1 / 60, 6)
			end
			SeaPose.settle()
		end
		local focus, up = mount.Focus or Vector3.zero, V(0, 500, 0)
		for _, d in ipairs(box:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CFrame += up
			end
		end
		print(string.format('SCENE mini_%s {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[],"parts":[%s],"boards":[],"fx":[],"cam":{"p":%s,"l":%s,"f":40},"vfx":[],"moods":[%s]}',
			mount.Species, list(0, 500, 0), table.concat(mats, ","), (collect({ box }, 0)), list(mount.Eye.X, mount.Eye.Y + 500, mount.Eye.Z), list(focus.X, focus.Y + 500, focus.Z), mood("Bosque")))
		box:Destroy()
	end
	for _, e in ipairs(SIM.errors) do
		print("ERRO: " .. e)
	end
end
