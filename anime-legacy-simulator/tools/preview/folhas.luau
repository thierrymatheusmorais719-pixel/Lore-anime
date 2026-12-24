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
	local TREES = { Tree = true, CherryTree = true, PineTree = true, AncientTree = true, GiantTree = true, GreatSakura = true, Treehouse = true }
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
	local isle = SeaConfig.get("Folhas")
	local yaw = CFrame.Angles(0, math.rad(68), 0)
	local at = isle.Center + V(352, 0, 45) - yaw.LookVector * 24 -- no fundo da clareira
	local function ground(p)
		return V(p.X, T.ground(isle, p.X - isle.Center.X, p.Z - isle.Center.Z), p.Z)
	end
	local foot = ground(at)
	local model = Instance.new("Model")
	model.Name = C.Id
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Transparency = 1
	root.CFrame = CFrame.new(foot + V(0, C.BodyHeight, 0)) * CFrame.Angles(0, math.rad(68), 0)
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
	local still, light = collect({ workspace.Sea.Folhas }, 0)
	local land = terrain(isle, 5)
	local function shot(name, eye, look)
		camera.CFrame = CFrame.lookAt(eye, look)
		local moving, more = collect({ workspace.FoxFx, fxFolder }, 0)
		local vfx = table.concat(SIM.exportFx({ workspace.FoxFx, fxFolder }), ",")
		print(string.format('SCENE %s {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[%s],"parts":[%s],"boards":[],"fx":[%s],"cam":{"p":%s,"l":%s,"f":58},"vfx":[%s],"moods":[%s]}',
			name, list(foot.X, foot.Y, foot.Z), table.concat(mats, ","), land, still .. (if moving ~= "" then "," .. moving else ""), light .. (if more ~= "" and light ~= "" then "," else "") .. more, list(eye.X, eye.Y, eye.Z), list(look.X, look.Y, look.Z), vfx, mood("Folhas")))
	end
	local function fire(kind, pos, extra)
		effect:FireAllClients(nil, "", kind, pos, extra)
	end
	local eye = foot + face * 66 + side * 26 + V(0, 14, 0)
	camera.CFrame = CFrame.lookAt(eye, foot + V(0, 24, 0))
	SIM.frames(150)
	shot("raposa_parada", eye, foot + V(0, 27, 0))
	local spot = ground(foot + face * C.Claw.Reach)
	fire("FoxClaw", spot, V(math.rad(68), C.Claw.Radius, 1))
	SIM.frames(48)
	shot("raposa_garra1", foot + face * 60 + side * 62 + V(0, 30, 0), foot + face * 14 + V(0, 18, 0))
	SIM.frames(18)
	shot("raposa_garra2", foot + face * 60 + side * 62 + V(0, 30, 0), foot + face * 14 + V(0, 14, 0))
	SIM.frames(220)
	fire("FoxRoar", foot, V(0, C.Roar.Radius, 1.35))
	SIM.frames(97)
	shot("raposa_rugido", foot + face * 74 + side * 30 + V(0, 20, 0), foot + V(0, 22, 0))
	SIM.frames(260)
	model:SetAttribute("Enraged", true)
	SIM.frames(120)
	fire("FoxCharge", foot, V(math.rad(68), C.Sphere.Core, C.Sphere.Charge))
	SIM.frames(132)
	shot("raposa_esfera", foot + face * 66 + side * 52 + V(0, 22, 0), foot + face * 10 + V(0, 30, 0))
	fire("FoxShot", foot + face * 30 - side * 34, foot + face * 29 + V(0, 28, 0))
	SIM.frames(60)
	local goal = ground(foot + face * 30 - side * 34)
	fire("FoxBurst", goal, V(0, C.Sphere.Radius, C.Sphere.Crater))
	SIM.frames(14)
	shot("raposa_explosao", foot + face * 60 + side * 38 + V(0, 22, 0), goal + V(0, 12, 0))
	SIM.frames(230)
	fire("FoxLeap", goal, V(0.7, C.Leap.Radius, 1.7))
	SIM.frames(76)
	shot("raposa_salto", foot + face * 72 + side * 34 + V(0, 8, 0), foot + face * 20 - side * 12 + V(0, 52, 0))
end
