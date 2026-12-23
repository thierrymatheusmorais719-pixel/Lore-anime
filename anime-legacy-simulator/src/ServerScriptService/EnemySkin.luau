--!strict
-- EnemySkin (ModuleScript) — ServerScriptService > EnemySkin
-- Personagens R6 do Roblox: monta cada inimigo com itens do catálogo (cabelo, camisa, calça, acessórios) usando
-- HumanoidDescription. Os itens de cada um ficam em GameConfig.EnemySkins.
-- * Item que não carregar (removido do catálogo, por exemplo) é ignorado; os outros continuam.
-- * Sem internet/catálogo: usa um R6 com roupa e cabelo feitos de peças, para o jogo nunca ficar sem inimigos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local EnemySkin = {}

local LOAD_TIMEOUT = 20 -- segundos; depois disso usa a roupa de peças

--------------------------------------------------------------------------------
-- 1) SKIN DO CATÁLOGO
--------------------------------------------------------------------------------
type Item = { slot: string, id: number }

local function describe(skin: GameConfig.EnemySkin, items: { Item }): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = skin.SkinColor
	d.TorsoColor = skin.SkinColor
	d.LeftArmColor = skin.SkinColor
	d.RightArmColor = skin.SkinColor
	d.LeftLegColor = skin.SkinColor
	d.RightLegColor = skin.SkinColor
	for _, item in ipairs(items) do
		if item.slot == "Shirt" then
			d.Shirt = item.id
		elseif item.slot == "Pants" then
			d.Pants = item.id
		elseif item.slot == "Hair" then
			d.HairAccessory = tostring(item.id)
		elseif item.slot == "Hat" then
			d.HatAccessory = tostring(item.id)
		elseif item.slot == "FaceAccessory" then
			d.FaceAccessory = tostring(item.id)
		elseif item.slot == "Back" then
			d.BackAccessory = tostring(item.id)
		end
	end
	return d
end

local function build(skin: GameConfig.EnemySkin, items: { Item }): (Model?, string?)
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(describe(skin, items), Enum.HumanoidRigType.R6)
	end)
	if ok and result then
		return result
	end
	return nil, tostring(result)
end

local function fromCatalog(id: string, skin: GameConfig.EnemySkin): Model?
	local items: { Item } = {}
	for slot, assetId in pairs(skin.Items) do
		table.insert(items, { slot = slot, id = assetId })
	end
	local model = build(skin, items)
	if model then
		return model
	end
	-- algum item falhou: testa um por um e fica com os que funcionam
	local good: { Item } = {}
	for _, item in ipairs(items) do
		local test, err = build(skin, { item })
		if test then
			test:Destroy()
			table.insert(good, item)
		else
			warn(string.format("[EnemySkin] %s: item %s (%d) não carregou: %s", id, item.slot, item.id, err or "?"))
		end
	end
	if #good == 0 then
		return nil
	end
	return (build(skin, good))
end

local function prepare(model: Model, scale: number): Model
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("LuaSourceContainer") then
			child:Destroy() -- o script Animate do avatar não é usado: quem anima é o EnemyAnimator
		elseif child:IsA("BasePart") then
			child.Anchored = false
			if child.Parent and child.Parent:IsA("Accessory") then
				child.CanCollide = false
				child.CanTouch = false
			end
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
	end
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	return model
end

--------------------------------------------------------------------------------
-- 2) PLANO B: R6 com cabelo e roupa de peças
--------------------------------------------------------------------------------
type JointSpec = { name: string, c0: CFrame, c1: CFrame, size: Vector3 }
local JOINTS: { [string]: JointSpec } = { -- juntas padrão do R6 do Roblox
	Head = { name = "Neck", c0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), c1 = CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), size = Vector3.new(2, 1, 1) },
	["Right Arm"] = { name = "Right Shoulder", c0 = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), c1 = CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), size = Vector3.new(1, 2, 1) },
	["Left Arm"] = { name = "Left Shoulder", c0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), c1 = CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), size = Vector3.new(1, 2, 1) },
	["Right Leg"] = { name = "Right Hip", c0 = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), c1 = CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), size = Vector3.new(1, 2, 1) },
	["Left Leg"] = { name = "Left Hip", c0 = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), c1 = CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), size = Vector3.new(1, 2, 1) },
}

local function fromParts(skin: GameConfig.EnemySkin, scale: number): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * scale
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local function scaled(cf: CFrame): CFrame
		return cf.Rotation + cf.Position * scale
	end
	local function motor(name: string, a: BasePart, b: BasePart, c0: CFrame, c1: CFrame)
		b.CFrame = a.CFrame * scaled(c0) * scaled(c1):Inverse()
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = a
		m.Part1 = b
		m.C0 = scaled(c0)
		m.C1 = scaled(c1)
		m.Parent = a
	end
	local function detail(host: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3): Part
		local p = part(name, size, color)
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = host.CFrame * scaled(cf)
		local w = Instance.new("Weld")
		w.Part0 = host
		w.Part1 = p
		w.C0 = scaled(cf)
		w.Parent = p
		return p
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), skin.ShirtColor)
	root.Transparency = 1
	root.CanCollide = false
	root.CFrame = CFrame.new()
	local torso = part("Torso", Vector3.new(2, 2, 1), skin.ShirtColor)
	local rootJoint = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	motor("RootJoint", root, torso, rootJoint, rootJoint)
	local limbs: { [string]: Part } = {}
	for name, j in pairs(JOINTS) do
		local leg = string.find(name, "Leg") ~= nil
		local p = part(name, j.size, leg and skin.PantsColor or skin.SkinColor)
		p.CanCollide = name == "Head"
		motor(j.name, torso, p, j.c0, j.c1)
		limbs[name] = p
		if leg then
			detail(p, "Shoe", Vector3.new(1.06, 0.45, 1.06), CFrame.new(0, -0.8, 0), skin.TrimColor)
		elseif name ~= "Head" then
			detail(p, "Sleeve", Vector3.new(1.06, 1.1, 1.06), CFrame.new(0, 0.47, 0), skin.ShirtColor)
			detail(p, "Cuff", Vector3.new(1.1, 0.16, 1.1), CFrame.new(0, -0.1, 0), skin.TrimColor)
		end
	end
	detail(torso, "Belt", Vector3.new(2.06, 0.25, 1.06), CFrame.new(0, -0.8, 0), skin.TrimColor)
	detail(torso, "Collar", Vector3.new(1.3, 0.18, 1.08), CFrame.new(0, 0.93, 0), skin.TrimColor)
	local head = limbs.Head
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head
	-- cabelo: calota + espetos inclinados
	detail(head, "Hair", Vector3.new(1.32, 0.42, 1.32), CFrame.new(0, 0.5, 0.04), skin.HairColor)
	detail(head, "Hair", Vector3.new(1.32, 0.85, 0.3), CFrame.new(0, 0.18, 0.55), skin.HairColor)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local cf = CFrame.new(math.sin(a) * 0.38, 0.78, math.cos(a) * 0.38) * CFrame.Angles(math.cos(a) * 0.55, 0, -math.sin(a) * 0.55) * CFrame.Angles(0, a, 0)
		detail(head, "Hair", Vector3.new(0.34, 0.6, 0.3), cf, skin.HairColor)
	end
	if skin.Items.Hat then
		local crown = detail(head, "Crown", Vector3.new(1.42, 0.3, 1.42), CFrame.new(0, 0.55, 0), skin.TrimColor)
		crown.Material = Enum.Material.Metal
	end
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.RequiresNeck = false
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

--------------------------------------------------------------------------------
-- 3) API: devolve um modelo novo. A primeira chamada de cada inimigo ESPERA o catálogo; as outras clonam o molde.
--------------------------------------------------------------------------------
local molds: { [string]: Model } = {}
local loading: { [string]: boolean } = {}

-- Garante que o molde existe (espera o catálogo se preciso) e o devolve.
function EnemySkin.load(config: GameConfig.Enemy): Model
	local id = config.Id
	while loading[id] do
		task.wait()
	end
	if not molds[id] then
		loading[id] = true
		local skin = GameConfig.EnemySkins[id] or GameConfig.EnemySkins.Bandido
		local finished, mold = false, nil :: Model?
		task.spawn(function()
			local ok, model = pcall(fromCatalog, id, skin)
			if not finished and ok and model then
				local prepared, final = pcall(prepare, model, config.Scale)
				if prepared and final:FindFirstChild("HumanoidRootPart") and final:FindFirstChildOfClass("Humanoid") then
					mold = final
				end
			end
			finished = true
		end)
		local started = os.clock()
		while not finished and os.clock() - started < LOAD_TIMEOUT do
			task.wait()
		end
		finished = true
		if not mold then
			warn("[EnemySkin] " .. id .. ": catálogo indisponível, usando a roupa de peças.")
			mold = fromParts(skin, config.Scale)
		end
		molds[id] = mold :: Model
		loading[id] = nil
	end
	return molds[id]
end

function EnemySkin.create(config: GameConfig.Enemy): Model
	return EnemySkin.load(config):Clone()
end

return EnemySkin
