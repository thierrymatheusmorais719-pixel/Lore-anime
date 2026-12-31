-- COM PODERES APOSENTADOS
-- Prévia do Vazio Roxo e dos golpes de combate (CENA=combate): efeitos, poses e câmera REAIS do jogo, num chão liso.
-- O corpo é um boneco simples no lugar do avatar. PART = "vazio", "socos", "sinal" ou "guerra" (escolhido pelo make_preview.py).
local LOOK_AIZEN = false
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local rgb, V = Color3.fromRGB, Vector3.new
local p = SIM.addPlayer("Jogador", 1)
SIM.setupClient(p, 1600, 900)
if p.Character then
	p.Character:Destroy()
end
local land = Instance.new("Folder")
land.Name = "Islands"
land.Parent = workspace
local ground = Instance.new("Part")
ground.Size, ground.CFrame, ground.Color, ground.Material = V(1400, 2, 1400), CFrame.new(0, -1, 0), rgb(104, 112, 104), Enum.Material.Slate
ground.Parent = land
local me = SIM.makeR6(1) -- o jogador é R6; os inimigos (FOE) continuam R15
me.Name = p.Name
me.Parent = workspace
me:PivotTo(CFrame.new(0, 3, 0))
p.Character = me
local fxFolder = Instance.new("Folder")
local REAL = PART == "aura" or PART == "sinal" or PART == "onda" or PART == "guerra" or PART == "elem" or PART == "quadro" or PART == "regente" or PART == "luta" or PART == "shinra" or PART == "zangetsu" or PART == "segurar" or PART == "pacote" or PART == "dash" or PART == "kame" or PART == "clique" or PART == "orbes" or PART == "esfera" or PART == "golpes" or PART == "gear5" or PART == "nika" or PART == "fogo" or PART == "roupa" or PART == "vigia" or PART == "imperfeito" or PART == "armadura" or PART == "animaossos" or PART == "animaarmadura" or PART == "animamadara" or PART == "vigiagolpes" or PART == "pisada" or PART == "olhar" or PART == "olharmadara" or PART == "nasce" or PART == "nasce2" or PART == "destroco" or PART == "neve" or PART == "eclipse" or PART == "raposa" or PART == "guardioes" or PART == "sabio" or PART == "rikudou" or PART == "quatro" or PART == "vento" or PART == "animakakashi" or PART == "animashisui" or PART == "animaituchi" or PART == "animagamabunta" or PART == "animadourada" or PART == "animakurama" -- roda o ClientController de verdade
fxFolder.Name = if REAL then "Antiga" else "LocalFx" -- no sinal, quem cria a pasta é o ClientController
fxFolder.Parent = workspace
require(RS.Modules.Vfx).start(fxFolder)
local HeroMoves, HeroPose = require(RS.Modules.HeroMoves), require(RS.Modules.HeroPose)
local ORIGIN, AHEAD = V(0, 3, 0), V(0, 0, -1)
local camera = workspace.CurrentCamera
camera.CFrame = CFrame.lookAt(V(5, 7, 14), V(0, 3, -4))

--#ROSTO
local function j(t, f)
	local o = {}
	for i, v in ipairs(t) do
		o[i] = string.format(f, v)
	end
	return "[" .. table.concat(o, ",") .. "]"
end
local function part(shape, size, cf, c, mat, t)
	return string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":[%d,%d,%d],"m":"%s","t":%.3f}', shape, j({ size.X, size.Y, size.Z }, "%.3f"), j({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), j({ table.unpack(cf.r) }, "%.4f"), c.R * 255, c.G * 255, c.B * 255, mat, t)
end
HOLE, FOE = nil, nil
SOLID = { Block = "Block", Ball = "Ball", Cylinder = "Cylinder", Wedge = "Wedge" } -- peças simples da roupa dos lutadores
local function cloth(d, cf) -- peça da roupa
	local name = string.sub(d.Name, 6)
	return part(if SOLID[name] then name else (if string.sub(name, 1, 5) == "Vento" then "Sea:Vento/" else "Sea:Lutas/") .. name, d.Size, cf, d.Color, d.Material.Name, d.Transparency or 0)
end
local function export(name, eye, look, fov)
	local chosen = eye
	local list = if (ground.LocalTransparencyModifier or 0) >= 1 then {} else { part("Block", ground.Size, ground.CFrame, ground.Color, "Slate", 0) }
	if HOLE and #list > 0 then -- o chão aberto: quatro placas em volta e uma grade com o fundo do buraco
		local c, r, depth, q = HOLE.at, HOLE.r, HOLE.depth, 44
		list = {}
		for _, b in ipairs({ { -350 - q / 2, 0, 700 - q, 1400 }, { 350 + q / 2, 0, 700 - q, 1400 }, { 0, -350 - q / 2, q * 2, 700 - q }, { 0, 350 + q / 2, q * 2, 700 - q } }) do
			table.insert(list, part("Block", V(b[3], 2, b[4]), CFrame.new(c.X + b[1], -1, c.Z + b[2]), ground.Color, "Slate", 0))
		end
		for x = -q + 1, q - 1, 2 do
			for z = -q + 1, q - 1, 2 do
				local t = math.sqrt(x * x + z * z) / r
				local y = if t < 1 then -depth * (1 - t * t) elseif t < 1.25 then 2.4 * math.sin((t - 1) / 0.25 * math.pi) else 0
				local tone = if t < 0.62 then rgb(66, 56, 56) elseif t < 1.25 then rgb(104, 82, 62) else ground.Color
				table.insert(list, part("Block", V(2, 16, 2), CFrame.new(c.X + x, y - 8, c.Z + z), tone, "Slate", 0))
			end
		end
	end
	for i = 1, if #list > 0 then 90 else 0 do -- pedrinhas no chão, para dar noção de tamanho e de movimento
		local a, r = i * 2.4, 12 + i * 1.7
		local s = 0.5 + i * 7 % 5 * 0.35
		table.insert(list, part("Block", V(s * 1.6, s, s), CFrame.new(math.cos(a) * r, s * 0.2, math.sin(a) * r - 30) * CFrame.Angles(a, a * 2, 0), rgb(88, 92, 90), "Slate", 0))
	end
	local function owned(d, cf) -- malha dos arquivos do Ichigo: forma aproximada (cascos.json), do tamanho e com a transparência de agora
		local mesh, image = d:FindFirstChildOfClass("SpecialMesh"), d:FindFirstChildOfClass("Decal")
		local id = string.match(if mesh then mesh.MeshId else d.MeshId or "", "%d+$")
		local clear = if image and image.Transparency < 1 then math.max(math.min(d.Transparency, image.Transparency), 0.35) else d.Transparency
		if not id or clear >= 0.98 then return nil end
		local wide = if not mesh then d.Size elseif id == "8501563708" then mesh.Scale * V(23, 30, 31) elseif id == "122638957149603" then mesh.Scale * V(4, 4, 4) else mesh.Scale
		return part("Dono:" .. id, V(math.max(0.01, math.abs(wide.X)), math.max(0.01, math.abs(wide.Y)), math.max(0.01, math.abs(wide.Z))), cf, if d.Name == "Lamina" and d.Parent.Name ~= "Espada" and (mesh or d.TextureID ~= "") then rgb(255, 255, 255) elseif image and image.Transparency < 1 then image.Color3 else d.Color, d.Material.Name, clear)
	end
	for _, d in ipairs(fxFolder:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "RealAxe" then -- o machado da Saber (malha 49846828 da loja): cabo e duas lâminas, só para dar a silhueta
			if d.Transparency < 0.9 then
				local weld = d:FindFirstChildOfClass("Weld")
				local _, solved = __MOCK_SOLVE(me)
				local cf = if weld and weld.Part0 then (solved[weld.Part0] or weld.Part0.CFrame) * weld.C0 else d.CFrame
				table.insert(list, part("Block", V(0.22, 0.22, 5.8), cf, d.Color, d.Material.Name, d.Transparency))
				table.insert(list, part("Block", V(0.12, 2.2, 1.5), cf * CFrame.new(0, 0, -2), d.Color, d.Material.Name, d.Transparency))
			end
		elseif d:IsA("BasePart") and (string.sub(d.Parent.Name, 1, 6) == "Ichigo" or string.sub(d.Parent.Name, 1, 4) == "Guts") then
			table.insert(list, (owned(d, d.CFrame)))
		elseif d:IsA("BasePart") and (d.Name == "OlhosFechados" or d.Name == "OlhosAbertos") then -- a cabeça do arquivo do Tanjiro: a clássica com o desenho dela na frente
			local _, solved = __MOCK_SOLVE(me)
			table.insert(list, part("Head", V(1.27, 1.27, 1.27), solved[me.Head] or me.Head.CFrame, rgb(230, 184, 144), "SmoothPlastic", 0))
			table.insert(list, part(if d.Name == "OlhosFechados" then "Rosto:9000001" else "Rosto:9000002", V(1.31, 1.2, 1.31), solved[me.Head] or me.Head.CFrame, rgb(255, 255, 255), "SmoothPlastic", 0))
		elseif d:IsA("BasePart") and (d.Name == "CorteFogo" or d.Name == "CorteBrasa") then -- a malha do corte é um cone raso: aqui um igual, com o desenho do instante
			local mesh, image = d:FindFirstChildOfClass("SpecialMesh"), d:FindFirstChildOfClass("Decal")
			table.insert(list, part("Leque:" .. string.match(image.Texture, "%d+$"), mesh.Scale * V(2, 0.5, 2), d.CFrame, image.Color3, "Neon", image.Transparency))
		elseif d:IsA("BasePart") and d.Name == "Estrelas" then -- o céu do arquivo: aqui só as partículas dele
		elseif d:IsA("BasePart") and d.Name == "Hogyoku" then
			if (d.LocalTransparencyModifier or 0) < 1 then table.insert(list, part("Ball", V(0.8, 0.8, 0.8), d.CFrame, rgb(120, 60, 220), "Neon", 0.2)) end
		elseif d:IsA("BasePart") and d:GetAttribute("MalhaFoto") then -- desenhada como malha no fim
		elseif d:IsA("BasePart") and d.Parent and string.sub(d.Parent.Name, 1, 4) == "Ator" and d:FindFirstChildOfClass("SpecialMesh") then -- caroço oval e cabeça dos atores da cena do Shinra
			if d.Transparency < 1 then
				local head = d.Name == "Head"
				table.insert(list, part(if head then "Head" else "Ball", if head then V(1.2, 1.2, 1.2) else d.Size, d.CFrame, d.Color, d.Material.Name, 0))
			end
		elseif d:IsA("BasePart") and (d.Transparency or 0) < 1 then
			local giant = d.Parent and d.Parent.Name == "Colosso"
			local own = if d.Parent and (d.Parent.Name == "QuatroCaudas" or d.Parent.Name == "CaudaSolta") then "Sea:QuatroCaudas/" .. d.Name elseif d.Parent and d.Parent.Name == "FeraGolpe" then "Sea:FeraGolpes/" .. d.Name elseif d.Parent and ({ GuardiaoKakashi = 1, GuardiaoShisui = 1, GuardiaoItuchi = 1, Gamabunta = 1, Kurama = 1 })[d.Parent.Name] then "Sea:" .. d.Parent.Name .. "/" .. d.Name elseif d.Parent and d.Parent.Name == "Desperto" then "Sea:Desperto/" .. d.Name elseif d.Parent and d.Parent.Name == "Enko" then "Sea:Raposa/" .. d.Name elseif d.Parent and d.Parent.Name == "Vigia" and d.Name ~= "Brilho" then "Sea:Vigia/" .. (if ({ Raio = 1, Nucleo = 1, Cabo = 1 })[string.sub(d.Name, 2)] then string.sub(d.Name, 2) else d.Name) elseif d.Parent and d.Parent.Name == "Imperfeito" then "Sea:Imperfeito/" .. d.Name elseif d.Parent and d.Parent.Name == "Armadura" then (if string.sub(d.Name, 1, 5) == "Corda" then "Block" else "Sea:Armadura/" .. (if string.sub(d.Name, 1, 6) == "Flecha" then "Flecha" else d.Name)) elseif string.sub(d.Name, 1, 7) == "Regente" then "Sea:Regente/" .. string.sub(d.Name, 8) elseif d.Parent and string.sub(d.Parent.Name, 1, 6) == "Legiao" then "Sea:" .. d.Parent.Name .. "/" .. d.Name else nil
			local weld = d:FindFirstChildOfClass("Weld")
			if own and weld and weld.Part0 and d.Parent.Name == "TrajeRegente" then -- preso no avatar: a pose do corpo decide o lugar
				local _, solved = __MOCK_SOLVE(me)
				d.CFrame = (solved[weld.Part0] or weld.Part0.CFrame) * weld.C0 * weld.C1:Inverse()
			end
			table.insert(list, part(if own then own elseif d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "ExplosaoRosa" and d.ClassName == "MeshPart" then "Dono:" .. string.match(d.MeshId, "%d+$") elseif string.sub(d.Name, 1, 10) == "EstouroLuz" then "Sea:EstouroLuz/" .. string.sub(d.Name, 11) elseif d.Name == "Head" and d.Parent.Name == "Clone" then "Head" elseif d.Name == "SphereCore" then "Sea:Orbe/Massa" elseif d.Name == "SphereMist" then "Sea:Orbe/Massa" elseif d.Name == "SphereRim" then "Sea:Orbe/Borda" elseif d.Name == "SphereHalo" then "Sea:Orbe/Halo" elseif string.sub(d.Name, 1, 7) == "Energia" then "Sea:Energia/" .. string.sub(d.Name, 8) elseif string.sub(d.Name, 1, 7) == "Glaciar" then "Sea:Glaciar/" .. string.sub(d.Name, 8) elseif string.sub(d.Name, 1, 6) == "Rastro" then "Sea:Rastro/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 4) == "Nika" then "Sea:Nika/" .. string.sub(d.Name, 5) elseif string.sub(d.Name, 1, 6) == "Duelos" then "Sea:Duelos/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 5) == "Lutas" and not SOLID[string.sub(d.Name, 6)] then "Sea:Lutas/" .. string.sub(d.Name, 6) elseif string.sub(d.Name, 1, 4) == "Fera" then "Sea:Fera/" .. string.sub(d.Name, 5) elseif string.sub(d.Name, 1, 8) == "Borracha" then "Sea:Borracha/" .. string.sub(d.Name, 9) elseif string.sub(d.Name, 1, 7) == "Reflexo" then "Sea:Reflexo/" .. string.sub(d.Name, 8) elseif string.sub(d.Name, 1, 6) == "Templo" then "Sea:Templo/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 5) == "Corte" then "Sea:Corte/" .. string.sub(d.Name, 6) elseif string.sub(d.Name, 1, 7) == "Estouro" then "Sea:Estouro/" .. string.sub(d.Name, 8) elseif string.sub(d.Name, 1, 5) == "Sopro" then "Sea:Sopro/" .. string.sub(d.Name, 6) elseif string.sub(d.Name, 1, 6) == "Faisca" then "Sea:Faisca/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 5) == "Nuvem" then "Sea:Nuvem/" .. string.sub(d.Name, 6) elseif string.sub(d.Name, 1, 6) == "Cupula" then "Sea:Cupula/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 9) == "Santuario" then "Sea:Santuario/" .. string.sub(d.Name, 10) elseif string.sub(d.Name, 1, 6) == "Rochas" then "Sea:Rochas/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 3) == "Lua" then "Sea:Lua/" .. string.sub(d.Name, 4) elseif string.sub(d.Name, 1, 7) == "Meteoro" then "Sea:Meteoro/" .. string.sub(d.Name, 8) elseif string.sub(d.Name, 1, 6) == "Zenite" and (d.Name == "ZeniteRock" or d.Name == "ZeniteGlow") then "Sea:Meteoro/" .. string.sub(d.Name, 7) elseif string.sub(d.Name, 1, 8) == "Explosao" then "Sea:Explosao/" .. string.sub(d.Name, 9) elseif giant then "Sea:Colosso/" .. (if string.find(d.Name, "Sword") then "Sword" else d.Name) else d.Shape and d.Shape.Name or "Block", d.Size, d.CFrame, d.Color, if d.Material.Name ~= "Neon" and d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "ExplosaoRosa" then "Vento" else d.Material.Name, d.Transparency or 0))
		end
	end
	local waves = workspace:FindFirstChild("OndasGear5")
	for i, d in ipairs(waves and waves:GetChildren() or {}) do -- chão de borracha montado com peças
		table.insert(list, part("Block", d.Size, d.CFrame, if i % 2 == 0 then rgb(98, 100, 108) else rgb(116, 119, 127), "Slate", 0))
	end
	local all, cfs = __MOCK_SOLVE(me)
	local mask = me:FindFirstChild("Head") and me.Head:FindFirstChild("OlharRosto") -- a luz dos olhos sai de onde a cabeça está na pose, não de onde estava antes dela
	if mask and cfs[mask] then mask.CFrame = CFrame.new(cfs[mask].p.X, cfs[mask].p.Y, cfs[mask].p.Z, table.unpack(cfs[mask].r)) end
	if FOE then -- o inimigo ao lado, para as fotos de golpe
		local more, spots = __MOCK_SOLVE(FOE)
		for _, d in ipairs(more) do
			table.insert(all, d)
			cfs[d] = spots[d]
		end
	end
	local sleeve, skin, pants, boot = rgb(38, 42, 58), rgb(234, 188, 152), rgb(30, 32, 44), rgb(74, 80, 100)
	local BICOLOR = { ["Right Arm"] = { sleeve, skin }, ["Left Arm"] = { sleeve, skin }, ["Right Leg"] = { pants, boot }, ["Left Leg"] = { pants, boot } }
	local LOOK = { Torso = rgb(44, 49, 68), UpperTorso = rgb(38, 42, 58), LowerTorso = rgb(30, 32, 44), RightUpperArm = rgb(38, 42, 58), LeftUpperArm = rgb(38, 42, 58), RightUpperLeg = rgb(30, 32, 44), LeftUpperLeg = rgb(30, 32, 44), RightLowerLeg = rgb(30, 32, 44), LeftLowerLeg = rgb(30, 32, 44) }
	if LOOK_AIZEN then -- Aizen: o haori branco e a calça preta, no lugar da roupa da loja
		for _, limb in ipairs({ "Right Arm", "Left Arm" }) do BICOLOR[limb] = { rgb(232, 230, 236), skin } end
		LOOK.Torso = rgb(232, 230, 236)
	end
	if NIKA then -- Gear 5: branco no lugar da roupa da loja
		for _, limb in ipairs({ "Right Arm", "Left Arm" }) do BICOLOR[limb] = { NIKA[1], skin } end
		for _, limb in ipairs({ "Right Leg", "Left Leg" }) do BICOLOR[limb] = { NIKA[2], NIKA[2] } end
		LOOK.Torso = NIKA[1]
	end
	for _, d in ipairs(all) do
		if d.Parent and d.Parent.Name == "NuvemGear5" and d.Parent.Parent == me then
			if (d.LocalTransparencyModifier or 0) < 1 then table.insert(list, part("Sea:Nika/" .. string.sub(d.Name, 5), d.Size, if d.Anchored then d.CFrame else cfs[d], d.Color, "SmoothPlastic", 0)) end
		elseif d.Name == "OculosDaCena" then
			if d.Transparency < 1 then for side = -1, 1, 2 do table.insert(list, part("Block", V(0.46, 0.3, 0.06), d.CFrame * CFrame.new(side * 0.3, 0, 0), rgb(30, 28, 32), "SmoothPlastic", 0)) end end
		elseif d.Parent and d.Parent.Name == "ElmoBerserker" and d.ClassName == "MeshPart" then -- capacete do Guts, na cabeça da pose
			table.insert(list, part("Dono:" .. string.match(d.MeshId, "%d+$"), d.Size, cfs[d] or d.CFrame, rgb(52, 50, 56), "Metal", 0))
		elseif cfs[d] and d.Parent and (d.Parent.Name == "EspadaDaCena" or d.Name == "Lamina" and (d:FindFirstChildOfClass("SpecialMesh") or d.ClassName == "MeshPart")) then
			table.insert(list, (owned(d, cfs[d])))
		elseif string.sub(d.Name, 1, 4) == "Sign" and cfs[d] then
			table.insert(list, part("Sea:Dedos/" .. (if d.Name == "SignFinger" then "Falange" else "Palma"), d.Size, cfs[d], d.Color, "SmoothPlastic", 0))
		elseif string.sub(d.Name, 1, 5) == "Lutas" and cfs[d] then
			table.insert(list, cloth(d, cfs[d]))
		elseif d.Parent and d.Parent.Name == "CorpoRikudou" and cfs[d] then -- calça 3D e pele acesa do Modo Rikudou
			table.insert(list, part("Sea:Rikudou/" .. d.Name, d.Size, cfs[d], d.Color, "Neon", 0))
		elseif d.Parent == me and me:FindFirstChild("CorpoRikudou") and (d.Name == "Left Arm" or d.Name == "Right Arm") then -- no jogo a manga é o acessório 3D da loja; na foto, só a cor dela
			table.insert(list, part("Rounded", d.Size * V(1.02, 1, 1.02), cfs[d], rgb(255, 248, 178), "Fabric", 0))
		elseif (d.Parent == me or d.Parent and d.Parent.Name == "Clone") and BICOLOR[d.Name] and (d.Transparency or 0) < 1 and (d.LocalTransparencyModifier or 0) < 1 then -- manga e mão, calça e bota
			local tone, tip = BICOLOR[d.Name][1], BICOLOR[d.Name][2]
			table.insert(list, part("Rounded", V(1, 1.42, 1), cfs[d] * CFrame.new(0, 0.29, 0), tone, "Fabric", 0))
			table.insert(list, part("Rounded", V(0.96, 0.64, 0.96), cfs[d] * CFrame.new(0, -0.68, 0), tip, "Fabric", 0))
		elseif d.GetAttribute and d:GetAttribute("MalhaFoto") then -- desenhada como malha no fim
		elseif d.Parent and d.Parent.Name == "Katana" then
			if cfs[d] and (d.Transparency or 0) < 1 then
				table.insert(list, part(if string.sub(d.Name, 1, 5) == "Sabre" then "Sea:Sabre/" .. d.Name else "Block", d.Size, cfs[d], d.Color, d.Material.Name, d.Transparency or 0))
			end
		elseif d.Parent and d.Parent.Name == "Traje" and d.ClassName == "MeshPart" and type(d.MeshId) == "string" and d.MeshId ~= "" and cfs[d] then -- modelo do dono: forma aproximada (cascos.json)
			table.insert(list, part("Dono:" .. string.match(d.MeshId, "%d+$"), d.Size, cfs[d], d.Color, "SmoothPlastic", 0))
		elseif d.Parent and d.Parent.Name == "Traje" and d.Name == "Part" and cfs[d] then
			table.insert(list, part("Rounded", d.Size, cfs[d], d.Color, "SmoothPlastic", 0))
		elseif string.sub(d.Name, 1, 4) == "Tufo" and cfs[d] then
			table.insert(list, part("Ball", d.Size, cfs[d], d.Color, "SmoothPlastic", 0))
		elseif d.Name ~= "HumanoidRootPart" and cfs[d] and (d.Transparency or 0) < 1 and (d.LocalTransparencyModifier or 0) < 1 then
			table.insert(list, part(if d.Name == "Head" or d.Name == "OlharRosto" then "Head" else "Rounded", if d.Name == "OlharRosto" or d.Name == "Head" and (d.Parent == me or d.Parent.Name == "Clone") then V(1.2, 1.2, 1.2) else d.Size, cfs[d], LOOK[if d.Name == "OlharRosto" then "Head" else d.Name] or (if REAL then rgb(234, 188, 152) else rgb(214, 208, 204)), "Fabric", 0))
		end
	end
	if not eye then
		local cf = camera.CFrame
		eye, look, fov = cf.Position, cf.Position + cf.LookVector * 20, camera.FieldOfView
	end
	local g = game:GetService("Lighting"):FindFirstChild("VazioRoxoLuz") or game:GetService("Lighting"):FindFirstChild("NikaLuz") or game:GetService("Lighting"):FindFirstChild("VigiaCrepusculo") or camera:FindFirstChild("ZeniteTons") or camera:FindFirstChild("RegenteTons") or camera:FindFirstChild("LuaVermelhaTons")
	g = game:GetService("Lighting"):FindFirstChild("ClaraoBijudama") or game:GetService("Lighting"):FindFirstChild("CenaQuatroCaudas") or g
	local sun = game:GetService("Lighting"):FindFirstChild("CorDoTanjiro")
	g = if sun and sun.Enabled then sun else g
	local grade = if g and g.TintColor then string.format('"grade":[%d,%d,%d,%.3f,%.3f],', g.TintColor.R * 255, g.TintColor.G * 255, g.TintColor.B * 255, g.Brightness or 0, g.Contrast or 0) else ""
	local gui = p.PlayerGui:FindFirstChild("ImpactFrames")
	local panel = gui and gui.Enabled and gui:FindFirstChild("ImpactPanel")
	if panel then -- quadro de impacto: só o fundo, os riscos e as silhuetas
		local lines, tone, mark = {}, panel.BackgroundColor3, gui:FindFirstChild("Silhueta")
		for _, l in ipairs(panel:GetChildren()) do
			table.insert(lines, j({ l.Position.X.Offset, l.Position.Y.Offset, l.Size.X.Offset, l.Size.Y.Offset, l.Rotation }, "%.1f"))
		end
		local c = if mark then mark.FillColor else panel:GetChildren()[1].BackgroundColor3
		grade ..= string.format('"ink":{"back":[%d,%d,%d],"ink":[%d,%d,%d],"size":[%.1f,%.1f],"lines":[%s]},', tone.R * 255, tone.G * 255, tone.B * 255, c.R * 255, c.G * 255, c.B * 255, gui.CanvasSize.X, gui.CanvasSize.Y, table.concat(lines, ","))
	end
	grade ..= if RUBBER_MESH then RUBBER_MESH() else ""
	grade ..= SKIN_MAPS or "" -- imagens de superfície do gigante (SkinTexture), as mesmas do jogo
	local ghost = workspace:FindFirstChild("VigiaVulto", true)
	if ghost and (ghost.FillTransparency or 0) < 0.5 then grade ..= '"vulto":true,' end
	local faceHost = me:FindFirstChild("Head") and me.Head:FindFirstChild("OlharFolha", true) -- a casca de tiras; todas mostram pedaços da mesma imagem
	grade ..= litFace(faceHost, cfs[me.Head], j)
	local marks, pics = {}, {}
	for _, d in ipairs(fxFolder:GetDescendants()) do -- as manchas no chao
		if d:IsA("Decal") and d.Parent.Parent.Name == "OlharMancha" and d.TextureContent then
			local o, at = d.TextureContent.Object, table.find(pics, d.TextureContent.Object)
			if not at then table.insert(pics, o); at = #pics end
			table.insert(marks, string.format('{"i":%d,"w":%.2f,"cf":%s}', at - 1, d.Parent.Size.X, j({ (cfs[d.Parent] or d.Parent.CFrame):GetComponents() }, "%.3f")))
		end
	end
	if marks[1] then
		for i, o in ipairs(pics) do
			local hex = {}
			for k = 0, buffer.len(o.pixels) - 1 do hex[k + 1] = string.format("%02x", buffer.readu8(o.pixels, k)) end
			pics[i] = '"' .. table.concat(hex) .. '"'
		end
		grade ..= '"manchas":{"im":[' .. table.concat(pics, ",") .. '],"at":[' .. table.concat(marks, ",") .. ']},'
	end
	local boards = {}
	for _, d in ipairs(fxFolder:GetDescendants()) do -- a palavra de gibi do golpe final
		if d:IsA("BillboardGui") and d.Name == "Onomatopeia" then
			local at, all = d.Parent.Position, d:FindFirstChildOfClass("Frame")
			table.insert(boards, string.format('{"k":"gibi","p":[%.2f,%.2f,%.2f],"w":%.2f,"r":%.1f,"tx":"%s"}', at.X, at.Y, at.Z, d.Size.X.Scale * all.Size.X.Scale, all.Rotation, all:FindFirstChildOfClass("TextLabel").Text))
		end
	end
	if not chosen and math.abs(camera.CFrame.RightVector.Y) > 0.001 then -- a câmera do jogo está inclinada
		grade ..= string.format('"up":%s,', j({ camera.CFrame.UpVector.X, camera.CFrame.UpVector.Y, camera.CFrame.UpVector.Z }, "%.4f"))
	end
	print(string.format('SCENE %s {%s"cam":{"p":%s,"l":%s,"f":%.1f},"player":{"p":[0,3,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[%s],"fx":[],"vfx":[%s],"moods":[{"haze":[196,206,236],"decay":[110,120,170],"shade":[120,126,160],"tint":[245,244,255],"clock":15.4,' .. (if require(RS.Modules.Scenery).held() then '"clouds":[58,64,88,0.94,0.9],"storm":{"sun":0.3,"gray":0.8}' else SIM.cloudJson("Vila")) .. '}]}',
		name, grade, j({ eye.X, eye.Y, eye.Z }, "%.2f"), j({ look.X, look.Y, look.Z }, "%.2f"), fov, table.concat(list, ","), table.concat(boards, ","), table.concat(SIM.exportFx({ fxFolder, me, workspace:FindFirstChild("Quadros") or fxFolder }), ",")))
end

-- A AURA DE CADA LUTADOR (PART = "auras-jogo", ou "auras-jogo<poder>"): a do pacote, pelo módulo do jogo, com a roupa dele
if PART == "auras" and string.sub(GUERRA, 1, 4) == "jogo" then
	local Pack, Lutas = require(RS.Modules.VfxAuraPack), require(RS.Modules.Lutas)
	for _, mold in ipairs(RS.Modelos.Auras:GetChildren()) do
		if GUERRA == "jogo" or GUERRA == "jogo" .. mold.Name then
			pcall(Lutas.dress, me, mold.Name)
			local a = Pack.new(me, me.HumanoidRootPart, mold.Name, fxFolder)
			camera.CFrame = CFrame.lookAt(V(4, 5.5, -13), V(0, 3.4, 0))
			for _ = 1, 100 do
				Pack.step(a, 1 / 60, camera, false)
				SIM.frames(1)
			end
			export("luta_aura_J" .. mold.Name, V(4, 5.5, -13), V(0, 3.4, 0), 50)
			Pack.destroy(a)
			SIM.frames(5)
		end
	end
	return
end

-- FOLHA DE AURAS (PART = "auras-<começo do nome>", com MODELOS_EXTRA): cada candidata em volta do corpo, de frente
if PART == "auras" then
	for _, mold in ipairs(RS.Modelos:GetChildren()) do
		if mold:IsA("Model") and string.match(mold.Name, "^" .. GUERRA) then
			local m = mold:Clone()
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then d.CFrame, d.Transparency = me.HumanoidRootPart.CFrame * d.CFrame, 1 end
			end
			m.Parent = fxFolder
			SIM.frames(100)
			export("luta_aura_" .. mold.Name, V(4, 5.5, -13), V(0, 3.4, 0), 50)
			m:Destroy()
			SIM.frames(5)
		end
	end
	return
end

-- A ROUPA DE UM LUTADOR (PART = "roupa-<poder>"): parado, de frente, de lado, de costas, e o rosto de perto
if PART == "roupa" then
	local Adapter, Library, Lutas = require(RS.Modules.AnimationSystem.R6RigAdapter), require(RS.Modules.AnimationSystem.ProceduralPoseLibrary), require(RS.Modules.Lutas)
	local rig = Adapter.find(me)
	for _ = 1, 60 do -- as malhas chegam aos poucos
		SIM.frames(20)
		if require(RS.Modules.VfxMalha).has("VentoJaqueta") then
			break
		end
	end
	Lutas.dress(me, GUERRA)
	for i, o in ipairs({ { "Idle", 0.2, 25, 11, 3.8, 3.2 }, { "Run", 0.3, 60, 12, 3.8, 3 }, { "Idle", 0.5, 205, 11, 4, 3.2 }, { "Idle", 0.2, 30, 6, 5, 4.7 } }) do
		me:PivotTo(CFrame.new(0, 3, 0))
		Adapter.apply(rig, Library.body(o[1], o[2], Adapter.body()))
		local dir = CFrame.Angles(0, math.rad(o[3]), 0).LookVector
		export("luta_roupa_" .. GUERRA .. i, V(0, o[5], 0) + dir * o[4], V(0, o[6], 0), 38)
	end
	return
end

-- FOLHA DE POSES (PART = "poses-<poder>" ou "poses-Queda"): um boneco por momento, lado a lado; cada linha é um golpe
if PART == "poses" then
	local rows = {}
	local Adapter, Library = require(RS.Modules.AnimationSystem.R6RigAdapter), require(RS.Modules.AnimationSystem.ProceduralPoseLibrary)
	local rig = Adapter.find(me)
	if GUERRA == "Animacao" then -- os clipes do Blender, lidos pelos módulos do jogo
		for _, name in ipairs({ "Idle", "CombatIdle", "Walk", "Run", "RunStart", "RunStop", "Jump", "LandHard", "DashF", "DashR", "DashB", "Punch1", "Punch2", "Punch3", "Punch4" }) do
			table.insert(rows, { function(u)
				return Library.sample(name, u, Library.new())
			end, { 0, 0.16, 0.32, 0.5, 0.68, 0.84 }, true })
			print("LINHA " .. name)
		end
	elseif GUERRA == "Queda" then
		local Queda = require(RS.Modules.Queda)
		for _, name in ipairs({ "Costas", "Giro", "Joelhos", "Arremesso", "Chefe" }) do
			local keys = Queda.Falls[name].Keys
			local times = {}
			for i = 1, 6 do
				times[i] = (keys[#keys][1] + 0.1) * i / 6
			end
			table.insert(rows, { Queda.pose(name), times })
		end
	else
		local Poses, PowerConfig = require(RS.Modules.PosePoderes), require(RS.Modules.PowerConfig)
		local power = GameConfig.getPower(GUERRA)
		local list = {}
		for id in pairs(Poses.Moves[GUERRA] or {}) do
			local a = PowerConfig.ability(GUERRA, id)
			local tech
			for _, t in ipairs(power.Techniques or {}) do
				tech = if t.Id == id then t else tech
			end
			local cast = if a then (if a.Shape == "Dash" then a.Range / a.Speed elseif a.Shape == "Blink" then 0.16 else a.CastTime) elseif tech then tech.Charge elseif id == "Ultimate" then 0.25 elseif id == "Merge" then power.Projectile.Charge elseif power.Pull then power.Pull.Time else 0
			table.insert(list, { id, cast, a or {} })
		end
		for _, a in ipairs((PowerConfig.kit(GUERRA) or { Abilities = {} }).Abilities) do
			if not (Poses.Moves[GUERRA] or {})[a.Id] and Poses.get(GUERRA, a.Id, a.CastTime, a) then
				table.insert(list, { a.Id, a.CastTime, a })
			end
		end
		table.sort(list, function(a, b) return a[1] < b[1] end)
		for _, l in ipairs(list) do
			local sample, total = Poses.get(GUERRA, l[1], l[2], l[3])
			local wait, times = math.max(l[2], 0.1), {}
			for i, u in ipairs({ 0.45, 0.88 }) do
				times[i] = wait * u
			end
			table.insert(times, wait + 0.03)
			local rest = total - 0.32 - wait
			table.insert(times, wait + rest * 0.45)
			table.insert(times, wait + rest * 0.95)
			table.insert(rows, { sample, times })
			print("LINHA " .. l[1])
		end
	end
	local Lutas = require(RS.Modules.Lutas)
	if Lutas.Arts[GUERRA] then -- lutador: a roupa e a sequência de cliques dele
		SIM.frames(60)
		Lutas.dress(me, GUERRA)
		local Espada, style = require(RS.Modules.Espada), Lutas.Arts[GUERRA].Luta
		for step, move in ipairs(GameConfig.Chain) do
			local span = if move.Radius > 0 then move.Delay elseif move.Hits > 1 then move.Interval * 3 else Espada.CutTime
			table.insert(rows, { Espada.golpe(move, step, style), if move.Radius > 0 then { span * 0.3, span * 0.75, span * 0.93, span + 0.02, span + 0.4 } elseif move.Hits > 1 then { 0.01, move.Interval + 0.01, move.Interval * 2 + 0.01, move.Interval * 3 + 0.01, move.Interval * 4 + 0.01 } else { span * 0.17, span * 0.33, span * 0.45, span * 0.7, span } })
			print("LINHA golpe" .. step)
		end
	end
	if GUERRA == "LaminaVentania" then -- os seis golpes da sequência com a espada
		local Espada = require(RS.Modules.Espada)
		for step, move in ipairs(GameConfig.Chain) do
			local span = if move.Radius > 0 then move.Delay else Espada.CutTime
			table.insert(rows, { Espada.golpe(move, step), if move.Radius > 0 then { span * 0.3, span * 0.75, span * 0.93, span + 0.02, span + 0.4 } else { span * 0.17, span * 0.33, span * 0.45, span * 0.7, span } })
			print("LINHA golpe" .. step)
		end
	end
	for r, row in ipairs(rows) do
		local low_text = "" -- ponto mais baixo do corpo em cada momento: perto de 0 = encostado no chão
		local list = { part("Block", V(60, 2, 40), CFrame.new(0, -1, 0), rgb(120, 126, 122), "Slate", 0) }
		for c, t in ipairs(row[2]) do
			local x = (c - (#row[2] + 1) / 2) * 4.9
			me:PivotTo(CFrame.new(x, 3, 0) * CFrame.Angles(0, math.rad(-55), 0))
			local pose = row[1](t)
			Adapter.apply(rig, if row[3] then Adapter.solve(pose, Adapter.body()) else Adapter.fromR15(pose, Adapter.body()))
			local all, cfs = __MOCK_SOLVE(me)
			local low, who = 99, ""
			for _, d in ipairs(all) do
				if string.sub(d.Name, 1, 5) == "Lutas" and cfs[d] then
					table.insert(list, cloth(d, cfs[d]))
				elseif d.Name ~= "HumanoidRootPart" and cfs[d] and (d.Transparency or 0) < 1 then
					local m, h = cfs[d].r, d.Size / 2
					local y = cfs[d].p.Y - math.abs(m[4]) * h.X - math.abs(m[5]) * h.Y - math.abs(m[6]) * h.Z
					if y < low then
						low, who = y, d.Name
					end
					local tone = if d.Name == "Head" then rgb(234, 188, 152) elseif string.find(d.Name, "Right") then rgb(214, 96, 60) elseif string.find(d.Name, "Left") then rgb(60, 120, 214) else rgb(52, 58, 80)
					table.insert(list, part(if d.Name == "Head" then "Head" else "Rounded", if d.Name == "Head" and (d.Parent == me or d.Parent.Name == "Clone") then V(1.2, 1.2, 1.2) else d.Size, cfs[d], tone, "Fabric", 0))
				end
			end
			if GUERRA == "LaminaVentania" then
				table.insert(list, part("Block", V(0.1, 0.34, 4.4), cfs[me.RightHand] * require(RS.Modules.Espada).Grip * CFrame.new(0, 0, -2.8), rgb(210, 226, 240), "Metal", 0))
				table.insert(list, part("Block", V(0.22, 0.3, 1.5), cfs[me.RightHand] * require(RS.Modules.Espada).Grip * CFrame.new(0, 0, 0.35), rgb(30, 32, 44), "Fabric", 0))
			end
			low_text ..= string.format("  %.2f %s", low, who)
		end
		print("PE " .. r .. low_text)
		print(string.format('SCENE poses_%s%d {"cam":{"p":[0,6,27],"l":[0,2.8,0],"f":36},"player":{"p":[0,3,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[],"moods":[{"haze":[196,206,236],"decay":[110,120,170],"shade":[120,126,160],"tint":[245,244,255],"clock":15.4,' .. SIM.cloudJson("Vila") .. '}]}', string.lower(GUERRA), r, table.concat(list, ",")))
	end
	for _, e in ipairs(SIM.errors) do
		print("ERRO: " .. e)
	end
	return
end

local now = 0
local function to(frame)
	SIM.frames(frame - now)
	now = frame
end
if REAL then -- expansão de domínio com o ClientController real: sinal de mão e, no Infinito, a viagem
	for _, name in ipairs({ "RightHand", "LeftHand", "Head", "RightLowerArm", "LeftLowerArm" }) do
		if me:FindFirstChild(name) then
			me[name].Color = rgb(234, 188, 152)
		end
	end
	local foes = Instance.new("Folder")
	foes.Name = "Enemies"
	foes.Parent = workspace
	DMremote = require(game:GetService("ServerScriptService").Core.DataManager).remote
	for _, n in ipairs({ "TrainRequest", "AttackRequest", "SkillRequest", "SetAutoTrain", "SetAutoFarm", "DamageIndicator", "PowerEffect", "AwakenRequest", "UltimateRequest", "TechniqueRequest", "TeleportRequest", "SprintRequest", "DashRequest", "AirJumpRequest", "BlockRequest", "CrewRequest", "ChargeRequest" }) do
		DMremote(n, "RemoteEvent")
	end
	for _, n in ipairs({ "RequestRebirth", "SpinGacha", "UnlockIsland" }) do
		DMremote(n, "RemoteFunction")
	end
	for _, s in ipairs(GAME.client) do
		if s.Name == "ClientController" then
			SIM.runScript(s)
		end
	end
	SIM.frames(700)
	fxFolder = workspace:FindFirstChild("LocalFx")
	if PART == "aura" then -- antes e durante o Despertar, em três poderes, parado e correndo
		for _, s in ipairs(GAME.client) do
			if s.Name == "AuraClient" then
				SIM.runScript(s)
			end
		end
		fxFolder = workspace.Auras
		for i, id in ipairs({ "InfinitoCeleste", "ImperadorChamas", "RegenteCrepusculo" }) do
			local power = GameConfig.getPower(id) or GameConfig.Powers[i * 2]
			p:SetAttribute("EquippedPower", power.Id)
			local eye, look = V(4.5, 4.6, -13), V(0, 3.9, 0)
			camera.CFrame = CFrame.lookAt(eye, look)
			SIM.frames(40)
			if i == 1 then
				export("aura_0", eye, look, 50)
			end
			p:SetAttribute("Awakened", true)
			SIM.frames(40)
			camera.CFrame = CFrame.lookAt(eye, look)
			SIM.frames(1)
			export("aura_" .. i, eye, look, 50)
			if i == 1 then
				eye = V(-13, 5, 1)
				camera.CFrame = CFrame.lookAt(eye, look)
				me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -34)
				for _ = 1, 40 do
					me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -34)
					camera.CFrame = CFrame.lookAt(eye, look)
					SIM.frames(1)
				end
				export("aura_4", eye, look, 50)
				me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, 0)
			end
			p:SetAttribute("Awakened", false)
			SIM.frames(60)
		end
	end
	if PART == "onda" then -- a onda de choque de todos os golpes, em três tamanhos e dois momentos
		local kit = require(RS.Modules.Vfx).kit
		for i, wave in ipairs({ { 10, 0.8, 0.45 }, { 26, 1.2, 0.5 }, { 48, 2, 0.7 } }) do
			for k, wait in ipairs({ 9, 24 }) do
				kit.groundRing(ORIGIN + kit.GROUND, Color3.fromRGB(110, 160, 255), wave[1], wave[3], wave[2])
				SIM.frames(wait)
				export("onda_" .. i .. k, V(-6, 9, 20) * (wave[1] / 18 + 0.35), V(0, 2, 0), 62)
				SIM.frames(300)
			end
		end
	end
	if PART == "pacote" then -- os cinco efeitos do VfxPacote sozinhos, e a versão com a cor de outro poder
		local kit = require(RS.Modules.Vfx).kit
		local BLUE, ICE = rgb(60, 130, 255), rgb(200, 230, 255)
		for n, shot in ipairs({ { "Explosao", 3, 14 }, { "Tornado", 0.3, 40 }, { "Raio", 0.3, 9 }, { "Rachadura", 0.3, 16 }, { "Bola", 4, 40 }, { "Explosao", 3, 14, BLUE, ICE }, { "Tornado", 0.3, 40, rgb(255, 104, 28), rgb(255, 214, 90) }, { "Bola", 4, 40, BLUE, ICE } } :: { { any } }) do
			if shot[1] == "Bola" then
				require(RS.Modules.VfxPacote).trail(kit.anchor(CFrame.lookAt(V(0, shot[2], -10), V(-20, shot[2], -10)), 1.2), "Bola", { Scale = 1, Color = shot[4], Hot = shot[5] })
			else
				kit.pack(shot[1], V(0, shot[2], -10), { Scale = 1, Color = shot[4], Hot = shot[5] })
			end
			SIM.frames(shot[3])
			export("pacote_" .. n, V(10, 9, 14), V(0, 5, -10), 60)
			SIM.frames(400)
		end
	end
	if PART == "kame" then -- o feixe do Goku: juntando, soltando, cheio e no fim, de lado e pela câmera de quem usa. GUERRA = "alta": o do desperto
		p:SetAttribute("EquippedPower", "Zenite")
		SIM.frames(90)
		local high = GUERRA == "alta"
		local a = require(RS.Modules.PowerConfig).ability("Zenite", if high then "ZeniteAltaZ" else "ZeniteBaseV")
		local side, back = { V(27, 9, 12), V(0, 5, -14), 60 }, { V(7, 9, 19), V(0, 5, -22), 70 }
		local gone = 0
		RS.Remotes.PowerEffect:FireClient(p, p, "Zenite", a.Id, ORIGIN, AHEAD, a.Size, a.CastTime)
		for n, shot in ipairs(if high then { { 0.36, back }, { 0.55, side } } else { { 0.55, { V(9, 5, -9), V(0, 3.4, 0), 50 } }, { 1.4, { V(9, 5, -9), V(0, 3.4, 0), 50 } }, { 1.75, back }, { 2.2, back }, { 2.35, side }, { 2.5, { V(24, 14, -128), V(0, 4, -100), 60 } } }) do
			local f = math.round(shot[1] * 60)
			SIM.frames(f - gone)
			gone = f
			export((if high then "kamealta_" else "kame_") .. n, shot[2][1] :: any, shot[2][2] :: any, shot[2][3] :: any)
		end
	end
	if PART == "esfera" then -- a esfera da Bijudama sozinha: mole antes de sair (de três lados) e esticada no voo
		local orb: any = nil
		task.spawn(function() orb = require(RS.Modules.OrbeRachada).new(require(RS.Modules.Vfx).kit.folder()) end)
		for _ = 1, 900 do if orb then break end SIM.frames(1) end
		local at, n = ORIGIN + V(0, 16, 0), 0
		local function shot(wind, eye)
			for _ = 1, 50 do
				SIM.frames(1)
				orb.set(at, 20, wind)
			end
			n += 1
			export("esfera_" .. n, at + eye, at, 50)
		end
		shot(V(0, 0, 0), V(0, 2, -32))
		shot(V(0, 0, 0), V(-26, 12, -16))
		shot(V(0, 0, 0), V(30, -6, 6))
		shot(V(0, 0, -1), V(-32, 4, -6))
		orb.destroy()
		return
	end
	if PART == "orbes" then -- as esferas dos arquivos do dono (OrbeModelo). GUERRA = "naruto" ou "gojo"
		local PC = require(RS.Modules.PowerConfig)
		local who = if GUERRA == "naruto" then "Vendaval" else "Paralaxe"
		p:SetAttribute("EquippedPower", who)
		SIM.frames(240)
		local gone = 0
		local function shot(name, sec, eye, look, fov)
			local f = math.round(sec * 60)
			SIM.frames(f - gone)
			gone = f
			export("orbes_" .. name, eye, look, fov)
		end
		local function cast(id, at, size, time)
			gone = 0
			local a = PC.ability(who, id)
			RS.Remotes.PowerEffect:FireClient(p, p, who, id, at or (ORIGIN + AHEAD * a.Range), AHEAD, size or a.Size, time or a.CastTime)
			return a
		end
		if GUERRA == "naruto" then
			cast("VendavalBaseZ", ORIGIN, 5)
			shot("rasengan1", 0.6, V(4, 3.4, -5), V(1.2, 2.6, 0), 46)
			shot("rasengan2", 0.9, V(-7, 5, 8), V(0, 3, 0), 55)
		else
			cast("ParalaxeBaseZ")
			shot("azul1", 0.12, V(9, 5, -9), V(0, 4, -6), 56)
			shot("azul2", 0.42, V(-20, 10, 8), V(0, 5, -16), 60)
			shot("azul3", 0.75, V(-20, 10, 8), V(0, 5, -16), 60)
			SIM.frames(900)
			cast("ParalaxeBaseX")
			shot("vermelho1", 0.24, V(9, 5, -9), V(0, 4, -3), 56)
			shot("vermelho2", 0.42, V(-22, 10, 8), V(0, 5, -10), 60)
			SIM.frames(900)
			cast("ParalaxeAltaC", ORIGIN)
			shot("roxo1", 1.1, V(5, 4, -13), V(0, 4, -2), 56)
			shot("roxo2", 1.85, V(5, 4, -13), V(0, 4, -2), 56)
			shot("roxo3", 2.45, V(-34, 16, 14), V(0, 7, -36), 62)
			shot("roxo4", 2.8, V(12, 12, 22), V(0, 8, -50), 66)
		end
	end
	if PART == "clique" then -- a sequência de cliques de um espadachim (GUERRA = Id), cada golpe em dois momentos. FILTRO = "quadros": todos os quadros, para vídeo
		p:SetAttribute("EquippedPower", GUERRA)
		SIM.frames(240)
		local tag, n = "luta_clique_" .. string.lower(GUERRA) .. "_", 0
		if FILTRO == "quadros" then
			SIM.frames(30)
			for step, move in ipairs(GameConfig.Chain) do
				RS.Remotes.PowerEffect:FireClient(p, p, "", "Hit", V(0, 3, -6), step, true)
				for _ = 1, if move.Radius > 0 then 40 else math.round(math.max(0.42, move.Time) * 30) do
					SIM.frames(2)
					n += 1
					export(string.format("%sq%03d", tag, n), V(-10, 6, -7), V(0, 3.2, -1.5), 56)
				end
			end
			return
		end
		for step, move in ipairs(GameConfig.Chain) do
			RS.Remotes.PowerEffect:FireClient(p, p, "", "Hit", V(0, 3, -6), step, true)
			local first = if move.Radius > 0 then 24 elseif move.Hits > 1 then 12 else 6
			SIM.frames(first)
			export(tag .. step .. "a", V(-9, 6, -7), V(0, 3, -1), 56)
			SIM.frames(if move.Radius > 0 then 10 else 5)
			export(tag .. step .. "b", V(-9, 6, -7), V(0, 3, -1), 56)
			if move.Radius > 0 then -- depois do quadro de impacto
				SIM.frames(8)
				export(tag .. step .. "c", V(-13, 8, -9), V(0, 3, -4), 58)
			end
			SIM.frames(260)
		end
	end
	if PART == "dash" then -- o vento do dash (DashVento + VfxMovimento.dash), de lado e de trás, no começo e no meio
		local root = me.HumanoidRootPart
		local rest = root.CFrame
		for n, shot in ipairs({ { 0, V(17, 5, 4), 5 }, { 0, V(17, 5, 4), 14 }, { 0, V(5, 6, 20), 9 }, { -90, V(6, 6, 18), 9 } }) do
			require(RS.Modules.VfxMovimento).dash(me, root.Position, shot[1], 0.5, 0.045)
			local way = CFrame.Angles(0, math.rad(shot[1]), 0) * V(0, 0, -92 / 60)
			for _ = 1, shot[3] do
				me:PivotTo(me:GetPivot() + way)
				SIM.frames(1)
			end
			local at = root.Position
			export("dash_" .. n, at + shot[2], at, 55)
			me:PivotTo(rest)
			SIM.frames(300)
		end
	end
	if PART == "golpes" then -- os 13 efeitos do VfxCombate, cada um sozinho, em dois momentos e numa cor de poder
		local kit = require(RS.Modules.Vfx).kit
		local TINT = { Golpe = rgb(120, 190, 255), Forte = rgb(255, 90, 50), Critico = rgb(255, 206, 80), Clarao = rgb(150, 110, 255), Corte = rgb(255, 50, 60), Giro = rgb(90, 220, 190), Impacto = rgb(130, 150, 255), Cratera = rgb(255, 160, 60), Vento = rgb(170, 240, 220), Faisca = rgb(110, 130, 255), Sombra = rgb(220, 30, 50), Supremo = rgb(160, 80, 255), Energia = rgb(190, 90, 255) }
		for name, c in pairs(TINT) do
			local flat = name == "Impacto" or name == "Cratera" or name == "Vento"
			for n, when in ipairs({ 3, 12 }) do
				kit.combat(name, CFrame.new(0, if flat then 0.4 else 5, -10) * (if name == "Corte" then CFrame.Angles(0, 0, math.rad(35)) else CFrame.identity), { Size = if flat then 18 else 11, Color = c, Hot = c:Lerp(Color3.new(1, 1, 1), 0.65) })
				SIM.frames(when)
				export("pacote_g" .. name .. n, V(9, 9, 11), V(0, 4, -10), 60)
				SIM.frames(300)
			end
		end
	end
	if PART == "golpes" then -- os golpes de verdade, com os efeitos misturados ao resto do desenho do jogo
		local Socos, Move, Espada = require(RS.Modules.VfxSocos), require(RS.Modules.VfxMovimento), require(RS.Modules.Espada)
		local Vfx = require(RS.Modules.Vfx)
		local here, none = function() return V(0, 3, 0) end, function() end
		local RED, BLUE, GOLD = rgb(255, 70, 60), rgb(110, 180, 255), rgb(255, 190, 70)
		for name, shot in pairs({
			soco = { function() Socos.golpe(here, V(0, 3, -5), 2, BLUE, true, none) end, 4 },
			ascendente = { function() Socos.golpe(here, V(0, 3, -5), 5, RED, true, none) end, 4 },
			punho = { function() Socos.golpe(here, V(0, 3, -5), 6, BLUE, true, none) end, 42, V(20, 16, 20) },
			queda = { function() Socos.queda(here, V(0, 0, -9), 0.1, GOLD, none) end, 12, V(16, 12, 14) },
			finalizar = { function() Socos.finalizar(here, V(0, 3, -5), RED, none) end, 24 },
			espada = { function() Espada.efeito(here, V(0, 3, -5), 3, RED, true, none) end, 11 },
			rajada = { function() Espada.efeito(here, V(0, 3, -5), 4, BLUE, true, none) end, 38 },
			defesa = { function() Move.parry(V(0, 3.4, -2.4)) end, 4 },
			chefe = { function() Vfx.bossSlam(V(0, 0, -20), 18) end, 8, V(26, 18, 22) },
		}) do
			shot[1]()
			SIM.frames(shot[2])
			export("pacote_z" .. name, shot[3] or V(9, 7, 9), V(0, 3, -6), 60)
			SIM.frames(400)
		end
	end
	if PART == "fogo" then -- o fogo do jogo (Fogo) em cada tipo de golpe, nas explosões e no cenário
		local Artes, Ceifa, Guerra = require(RS.Modules.VfxArtes), require(RS.Modules.VfxCeifa), require(RS.Modules.VfxGuerra)
		local kit = require(RS.Modules.Vfx).kit
		local far, wide = V(-30, 16, 26), V(-52, 30, 40)
		for name, shot in pairs({
			chamas = { function() Guerra.skill(V(0, 3, -26), 18) end, 14, wide },
			flecha = { function() Ceifa.repel(V(0, 3, 0), V(0, 0, -40), 22, 0.3, 80) end, 74, V(-70, 34, 40) },
			cogumelo = { function() Ceifa.repel(V(0, 3, 0), V(0, 0, -40), 22, 0.3, 80) end, 135, V(-70, 34, 40) },
			resto = { function() require(RS.Modules.VfxResto).play({ Position = V(0, 6, -30), Ground = V(0, 0, -30), Radius = 18, Color = rgb(255, 150, 50), Hot = rgb(255, 214, 120), Time = 11, Form = "Fogo" }) end, 90, V(-40, 22, 20) },
			voo = { function() Ceifa.repel(V(0, 3, 0), V(0, 0, -40), 22, 0.3, 80) end, 32, V(-20, 9, 10) },
			muralha = { function() Artes.wall(V(0, 3, 0), V(0, 0, -1), 26, 50, 40, 0.1) end, 40, V(-40, 26, 40) },
			sopro = { function() Artes.breath(function() return CFrame.new(0, 4.5, -1) end, 34, 1) end, 44, V(-28, 9, 8) },
			explosao = { function() kit.puffs(V(0, 5, -16), 8, 5, rgb(255, 214, 90), rgb(255, 104, 28), 12, 0.8) end, 9, far },
			azul = { function() kit.puffs(V(0, 5, -16), 8, 5, rgb(170, 220, 255), rgb(50, 120, 255), 12, 0.8) kit.fireRing(V(0, 0.2, -16), 9, 9, 9, rgb(50, 120, 255), rgb(170, 220, 255), 0.8) end, 11, far },
			fogueira = { function() local b = Instance.new("Part") b.Anchored = true b.Material = Enum.Material.Neon b.Color = rgb(255, 120, 40) b.Size = V(2.6, 0.4, 2.6) b.CFrame = CFrame.new(3, 0.4, -4) b.Parent = workspace.LocalFx require(RS.Modules.Fogo).burn(b, 5, rgb(255, 140, 50)) end, 40, V(9, 6, 9) },
		} :: { [string]: { any } }) do
			task.spawn(shot[1])
			SIM.frames(shot[2])
			export("pacote_f" .. name, shot[3], V(0, 5, if name == "fogueira" then -4 else -18), 62)
			for _, d in ipairs(workspace.LocalFx:GetChildren()) do
				if name == "fogueira" and d.Material == Enum.Material.Neon then
					d:Destroy()
				end
			end
			SIM.frames(600)
		end
	end
	if PART == "elem" then -- habilidades por tecla: cada uma no seu melhor momento
		local PowerConfig = require(RS.Modules.PowerConfig)
		local fire = RS.Remotes.PowerEffect
		local side, high, back = { V(-24, 12, 14), V(0, 5, -14), 64 }, { V(-52, 30, 34), V(0, 12, -14), 66 }, { V(9, 8, 17), V(-1, 4, -14), 66 }
		local SHOTS: { [string]: { any } } = {
			CoracaoSombrio = { { "CorteSombrio", 8, 0.16, 26, back }, { "ImpactoAmaldicoado", 9, 0.26, 30, side, 7 }, { "SequenciaDestrutiva", 13, 0.15, 40, back, 8 }, { "Ruptura", 34, 1.1, 82, high } },
			LaminaVentania = { { "CorteVeloz", 28, 0.158, 12, side }, { "InvestidaVento", 50, 0.36, 21, side }, { "DancaLaminas", 14, 0.18, 34, back, 7 }, { "OndaLamina", 14, 0.75, 72, back } },
			FogoNovo = { { "PunhoIncandescente", 9, 0.28, 29, side, 7, "ImperadorChamas" }, { "ChuteExplosivo", 13, 0.34, 33, side, 8, "ImperadorChamas" } },
			ImperadorChamas = { { "BalaFogo", 60, 3, 27, back }, { "ArranqueIgneo", 46, 0.354, 19, side }, { "PilarFogo", 14, 0.55, 60, high, 22 }, { "Supernova", 44, 1.3, 70, { V(-34, 12, 34), V(0, 10, 0), 62 } }, { "Supernova", 44, 1.3, 88, { V(-70, 40, 60), V(0, 8, 0), 66 } }, { "AsasBrasa", 7, nil, 60, { V(7, 6, 13), V(0, 4, 0), 58 } } },
			ZeroAbsoluto = { { "LancasGelo", 60, 4, 24, back }, { "TrilhaGlacial", 50, 0.417, 25, side }, { "CampoCongelante", 27, 0.5, 58, high, 0 }, { "EraGlacial", 18, 1.1, 114, { V(-44, 34, 26), V(4, 6, -48), 68 } }, { "ArmaduraGelo", 5, nil, 60, { V(8, 6, 13), V(0, 3, 0), 58 } } },
			SenhorTrovao = { { "FaiscaCadeia", "raio", nil, 20, back }, { "PassoRelampago", 48, nil, 6, side }, { "ChuvaRaios", 30, 0.45, 50, high, 18 }, { "JulgamentoCeu", 30, 1.2, 90, { V(-60, 26, 40), V(0, 26, -34), 70 }, 34 }, { "ContraChoque", 1.3, nil, 30, { V(8, 6, 13), V(0, 3, 0), 58 } } },
			BestaInterior = { { "CorteDistancia", 9, 0.12, 17, back }, { "InvestidaBesta", 55, 0.367, 22, side }, { "RugidoBesta", 44, 0.5, 46, high }, { "EsferaBesta", 38, 2, 112, { V(-20, 8, 24), V(0, 9, 0), 62 } }, { "EsferaBesta", "tiro", 90, 58, { V(-64, 34, 10), V(0, 10, -78), 70 } }, { "MantoBesta", 6, nil, 70, { V(9, 6, -14), V(0, 3, 0), 58 } } },
		}
		for id, shots in pairs(SHOTS) do
			if not GUERRA or GUERRA == "" or GUERRA == id then
				for n, shot in ipairs(shots) do
					local more: any = if shot[2] == "raio" then { V(-6, 3, -22), V(9, 3, -34), V(-10, 3, -46), V(6, 3, -58) } else shot[2]
					p:SetAttribute("EquippedPower", shot[7] or id)
					SIM.frames(4)
					fire:FireClient(p, p, shot[7] or id, shot[1], ORIGIN + AHEAD * (shot[6] or 0), AHEAD, more, shot[3])
					if shot[1] == "ChuvaRaios" then
						SIM.frames(30)
						for k = 1, 5 do
							fire:FireClient(p, p, id, shot[1], ORIGIN + V(math.cos(k * 2.3) * 16, 0, -18 + math.sin(k * 2.3) * 16), AHEAD, "golpe")
							SIM.frames(4)
						end
						SIM.frames(1)
					else
						SIM.frames(shot[4])
					end
					local c = shot[5]
					export("elem_" .. string.lower(id) .. n, c[1], c[2], c[3])
					SIM.frames(500)
				end
			end
		end
	end
	if PART == "gear5" then -- a cena do Gear 5 e o chão de borracha (GUERRA = "pecas": sem malha editável)
		local fire, Asset = RS.Remotes.PowerEffect, game:GetService("AssetService")
		local create, mesh = Asset.CreateEditableMesh, nil
		ground.Shape, ground.Transparency, ground.LocalTransparencyModifier, ground.Anchored = Enum.PartType.Block, 0, 0, true
		workspace.Raycast = function(_, from, dir)
			if dir.Y < 0 and from.Y >= -0.1 and from.Y + dir.Y <= 0 then
				return { Distance = from.Y, Position = V(from.X, 0, from.Z), Normal = V(0, 1, 0), Instance = ground, Material = Enum.Material.Slate }
			end
			return nil
		end
		Asset.CreateEditableMesh = function(...)
			if GUERRA == "pecas" then error("sem permissão") end
			local mesh0 = create(...)
			local mesh1 = mesh0
			local at, tris, add, face = {}, {}, mesh1.AddVertex, mesh1.AddTriangle
			mesh1.at, mesh1.tris3 = at, tris
			mesh1.AddVertex = function(self, v) local id = add(self, v) at[id] = v return id end
			mesh1.AddTriangle = function(self, a, b, c) table.insert(tris, { a, b, c }) return face(self, a, b, c) end
			mesh1.GetPosition = function(_, id) return at[id] end
			mesh1.SetPosition = function(_, id, v) at[id] = v end
			local paint, face4 = mesh1.AddColor, mesh1.SetFaceColors
			local colors, faces = {}, {}
			mesh1.colors3, mesh1.faces3 = colors, faces
			mesh1.AddColor = function(self, c, a) local id = paint(self, c, a) colors[id] = c return id end
			mesh1.SetFaceColors = function(self, f, ids) faces[f] = ids return face4(self, f, ids) end
			return mesh1
		end
		local bake, MADE = Asset.CreateMeshPartAsync, {}
		Asset.CreateMeshPartAsync = function(self, content, ...)
			local out = bake(self, content, ...)
			table.insert(MADE, content.Object)
			out:SetAttribute("MalhaFoto", #MADE)
			mesh = content.Object
			return out
		end
		require(RS.Modules.AnimationSystem.R6AnimationController).attach(me, p, true)
		local OUT = nil
		RUBBER_MESH = function()
			local part = workspace:FindFirstChild("PisoElastico")
			local suits = {}
			local _, spots = __MOCK_SOLVE(me)
			for _, d in ipairs(me:GetDescendants()) do -- a roupa do Gear 5: malha com cor por ponto
				local m = d:IsA("BasePart") and MADE[d:GetAttribute("MalhaFoto") or 0]
				if m and spots[d] then
					local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9) -- no Roblox a malha fica centrada na peça
					for _, q in ipairs(m.at) do lo, hi = V(math.min(lo.X, q.X), math.min(lo.Y, q.Y), math.min(lo.Z, q.Z)), V(math.max(hi.X, q.X), math.max(hi.Y, q.Y), math.max(hi.Z, q.Z)) end
					local mid = (lo + hi) / 2
					local v, c = {}, {}
					for f, t in ipairs(m.tris3) do
						for k = 1, 3 do
							local w = spots[d]:PointToWorldSpace(m.at[t[k]] - mid)
							local q = m.faces3[f] and m.colors3[m.faces3[f][k]] or Color3.new(1, 1, 1)
							table.insert(v, string.format("%.3f,%.3f,%.3f", w.X, w.Y, w.Z))
							table.insert(c, string.format("%.2f,%.2f,%.2f", q.R, q.G, q.B))
						end
					end
					table.insert(suits, string.format('{"v":[%s],"c":[%s]}', table.concat(v, ","), table.concat(c, ",")))
				end
			end
			OUT = '"suits":[' .. table.concat(suits, ",") .. "],"
			local mesh = part and MADE[part:GetAttribute("MalhaFoto") or 0]
			if not mesh then return OUT end
			local v, f = {}, {}
			for i, q in ipairs(mesh.at) do local w = part.CFrame:PointToWorldSpace(q) table.insert(v, string.format("%.2f,%.3f,%.2f", w.X, w.Y, w.Z)) end
			for _, t in ipairs(mesh.tris3) do table.insert(f, string.format("%d,%d,%d", t[1] - 1, t[2] - 1, t[3] - 1)) end
			return OUT .. string.format('"rubber":{"v":[%s],"i":[%s]},', table.concat(v, ","), table.concat(f, ","))
		end
		local tag = "luta_gear5" .. (if GUERRA == "pecas" then "p" else "") .. "_"
		local root = me.HumanoidRootPart
		me:FindFirstChildOfClass("Humanoid").Health = 100
		p:SetAttribute("EquippedPower", "MolaRubra")
		SIM.frames(60)
		export(tag .. "00", V(3.6, 4.6, -7.5), V(0, 3.1, 0), 46)
		p:SetAttribute("Awakened", true)
		p:SetAttribute("AwakenUntil", workspace:GetServerTimeNow() + GameConfig.Awakening.Gear5Duration)
		fire:FireClient(p, p, "MolaRubra", "Awaken", ORIGIN)
		local now = 0
		for i, t in ipairs({ 0.9, 1.45, 2.5, 3.2, 4.25, 4.62, 5.0, 6.6 }) do
			SIM.frames(math.round((t - now) * 60)) now = t
			export(tag .. "c" .. i) -- a câmera da própria cena
		end
		SIM.frames(120)
		export(tag .. "20", V(3.6, 4.6, -7.5), V(0, 3.1, 0), 46)
		export(tag .. "21", V(-3.6, 4.8, 7.5), V(0, 3.1, 0), 46)
		local function fly(seconds, y, rise)
			for _ = 1, math.round(seconds * 60) do
				me:PivotTo(CFrame.new(0, y, 0))
				root.AssemblyLinearVelocity = V(0, rise, 0)
				SIM.frames(1)
			end
		end
		fly(0.1, 6, 30) fly(0.5, 15, 5) fly(0.4, 7, -40)
		local far = { V(20, 17, 32), V(0, 0, 0), 58 }
		local passed = 0
		for i, t in ipairs({ 0.08, 0.2, 0.38, 0.55, 0.75, 1.0 }) do
			fly(t - passed, 3, 0) passed = t
			export(tag .. "3" .. i, far[1], far[2], far[3])
		end
	end
	if PART == "segurar" then -- GUERRA = Id: cada golpe sendo segurado, no começo e com a carga cheia
		local PowerConfig, Carga, Config = require(RS.Modules.PowerConfig), require(RS.Modules.CargaClient), require(RS.Modules.CargaConfig)
		local id = GUERRA
		p:SetAttribute("EquippedPower", id)
		SIM.frames(240)
		local n = 0
		for _, awake in ipairs({ false, true }) do
			p:SetAttribute("Awakened", awake)
			for _, a in ipairs(if awake then PowerConfig.kit(id).Awake else PowerConfig.kit(id).Abilities) do
				if Config.allows(id, a.Id, awake) and (FILTRO == nil or string.find(FILTRO, a.Id, 1, true)) then
					n += 1
					Carga.press(a.Id)
					SIM.frames(16)
					p:SetAttribute("ChargeId", a.Id)
					SIM.frames(30)
					local name = string.format("segurar_%s_%02d%s", string.lower(id), n, a.Slot)
					export(name .. "a", V(-7, 5.4, -9), V(0, 3.4, -0.6), 50)
					SIM.frames(78)
					export(name .. "b", V(-7, 5.4, -9), V(0, 3.4, -0.6), 50)
					p:SetAttribute("ChargeId", "")
					SIM.frames(200)
				end
			end
		end
	end
	if PART == "raposa" then -- a Enko sozinha: de todos os lados e em cada movimento (FoxPose)
		local C, FoxPose = require(RS.Modules.FoxConfig), require(RS.Modules.FoxPose)
		task.spawn(require(RS.Modules.SeaMesh).pieces, "Raposa")
		SIM.frames(300)
		local rig = FoxPose.new(C.Size, fxFolder)
		local k = C.Size
		local function shot(name, set, eye, look, fov, t)
			local s = FoxPose.blank()
			for key, v in pairs(set) do s[key] = v end
			for i = 0, 40 do
				local parts, frames = FoxPose.pose(rig, CFrame.new(0, 0, 0), (t or 3) + i / 60, s)
				for n, part in ipairs(parts) do part.CFrame = frames[n] end
			end
			export("luta_enko_" .. name, eye * k, look * k, fov)
		end
		shot("folha", {}, V(-62, 20, -112), V(0, 26, 0), 52, 1)
		shot("lado", {}, V(-190, 34, 6), V(0, 34, 6), 42)
		shot("cara", { jaw = 1 }, V(-16, 16, -92), V(0, 15, -36), 30)
		shot("costas", {}, V(-90, 60, 150), V(0, 36, 20), 52)
		shot("garra", { rear = 1, jaw = 1 }, V(120, 20, -96), V(0, 26, -4), 52)
		return
	end
	if PART == "vigiagolpes" then -- os golpes próprios dele: preparo, batida e logo depois
		local Vigia, GameConfig = require(RS.Modules.VigiaAlado), require(RS.Modules.GameConfig)
		p:SetAttribute("EquippedPower", "ArcoVoltaico")
		task.spawn(Vigia.preload)
		SIM.frames(240)
		skinMaps("Vigia", { "Aco", "Escama" })
		p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 150)
		SIM.frames(180)
		local k = Vigia.Scale
		local function at(x, y, z) return V(x * k, y * k, z * k) end
		local list = {}
		for _, a in ipairs(GameConfig.VigiaArsenal) do if not GUERRA or GUERRA == "" or a.Id == GUERRA then table.insert(list, a) end end
		for _, a in ipairs(list) do
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "VigiaArte", ORIGIN, AHEAD, a.Id)
			local gone, tag = 0, "luta_vigolpe_" .. string.lower(a.Id) .. "_"
			for i, t in ipairs(if a.Shape == "Supreme" then { 1.5, 2.6, 4.1, 4.5 } elseif a.Shape == "Lane" then { 0.95, 1.6, 2.2, 2.6 } else { a.Charge * 0.6, a.Charge + 0.02, a.Charge + 0.16, a.Charge + 0.4 }) do
				SIM.frames(math.round(t * 60) - gone)
				gone = math.round(t * 60)
				if a.Shape == "Supreme" and i < 4 then
					export(tag .. i)
				elseif a.Shape == "Lane" and i > 2 then
					export(tag .. i, V(-150, 90, -330), V(0, 20, -520), 66)
				else
					export(tag .. i, at(if a.Shape == "Lane" then 12 else -11, 4.6, -15), at(0, 4.8, -4), 58)
				end
			end
			SIM.frames(300)
		end
		return
	end
	if PART == "olhar" or PART == "olharmadara" then -- a habilidade dos olhos, vista pela câmera do jogo
		local war = PART == "olharmadara"
		local tag = if war then "luta_olharm_" else "luta_olhar_"
		p:SetAttribute("EquippedPower", if war then "GuerraIndigo" else "ArcoVoltaico")
		workspace.Raycast = function(_, from, dir) -- a arena plana desta foto
			if dir.Y > -1 or from.Y < -0.1 or from.Y + dir.Y > 0 or math.abs(dir.X) + math.abs(dir.Z) > 0.01 then
				return nil
			end
			return { Distance = from.Y, Position = V(from.X, 0, from.Z), Normal = Vector3.yAxis, Material = Enum.Material.Grass, Instance = workspace }
		end
		task.spawn(require(RS.Modules.OlharTempestade).preload, true)
		SIM.frames(400)
		if not war then -- a espada: na bainha e na mão
			local Espada = require(RS.Modules.Espada)
			SIM.frames(200)
			export(tag .. "espada1", V(-3.2, 4.4, 6.2), V(0.2, 2.6, 0.4), 44)
			Espada.swing(p.Character, 2)
			SIM.frames(6)
			export(tag .. "espada2", V(7.6, 3.6, -3.4), V(1.2, 2.2, -2), 44)
			SIM.frames(400)
		end
		local textured = Instance.new("SpecialMesh") -- as fases, de perto, numa skin de rosto na textura
		textured.MeshType, textured.Parent = Enum.MeshType.FileMesh, p.Character.Head
		for n = 1, 3 do
			require(RS.Modules.OlharTempestade).mask(p.Character, false, n)
			SIM.frames(20)
			assert(p.Character.Head:FindFirstChild("OlharRosto"), "a cabeça nova não entrou")
			export(tag .. "2" .. n, V(1.1, 5.2, -5.6), V(0, 4.55, 0), 46)
		end
		require(RS.Modules.OlharTempestade).unmask(p.Character)
		textured:Destroy()
		p:SetAttribute("Olho", true)
		RS.Remotes.PowerEffect:FireClient(p, p, if war then "GuerraIndigo" else "ArcoVoltaico", if war then "OlhoEterno" else "OlharTempestade", ORIGIN, AHEAD)
		local gone = 0
		for i, t in ipairs({ 0.42, 1.5, 2.2, 2.8, 3.4, 4.3, 4.72, 5.75, 6.12, 7.05, 8.15, 8.7, 11 }) do
			SIM.frames(math.round(t * 60) - gone)
			gone = math.round(t * 60)
			if i < 13 then
				export(string.format(tag .. "%02d", i))
			else
				export(tag .. "perto", V(0.5, 4.9, -3.6), V(0, 4.5, 0), 40)
				export(tag .. "chao", V(3.4, 4.6, -8.4), V(0, 1.6, -0.6), 52)
			end
		end
		for _, e in ipairs(SIM.errors) do
			print("ERRO: " .. e)
		end
		return
	end
	if PART == "vento" then -- os golpes do Vendaval. GUERRA = "base", "alta" ou "rikudou"
		local fire, PC = RS.Remotes.PowerEffect, require(RS.Modules.PowerConfig)
		local kit = PC.kit("Vendaval")
		p:SetAttribute("EquippedPower", "Vendaval")
		for name, c in pairs({ Torso = rgb(44, 49, 68), ["Right Arm"] = rgb(38, 42, 58), ["Left Arm"] = rgb(38, 42, 58), ["Right Leg"] = rgb(30, 32, 44), ["Left Leg"] = rgb(30, 32, 44), Head = rgb(234, 188, 152) }) do
			if me:FindFirstChild(name) then me[name].Color = c end -- os clones copiam a cor do corpo
		end
		if GUERRA == "rikudou" then p:SetAttribute("Rikudou", true) end
		if GUERRA == "alta" then p:SetAttribute("Awakened", true) end
		SIM.frames(700)
		for _, a in ipairs(if GUERRA == "base" then kit.Abilities elseif GUERRA == "alta" then kit.Awake else { PC.SunKits.Vendaval[4], PC.SunKits.Vendaval[5] }) do
			if a.Corre then -- junta, corre e bate
				fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, a.Corre.Time, a.CastTime)
				SIM.frames(17)
				export("luta_vento_base_Z1", V(-8, 4, -8), V(0, 2.5, 0), 60)
				local home = me:GetPivot()
				for f = 1, 50 do me:PivotTo(home + AHEAD * f * 0.83) SIM.frames(1) end
				export("luta_vento_base_Z2", AHEAD * 41 + V(-11, 5, -7), AHEAD * 41 + V(0, 3, 0), 60)
				fire:FireClient(p, p, "Vendaval", a.Id, me:GetPivot().Position + AHEAD * 4, AHEAD, "bate", a.Size)
				SIM.frames(20)
				export("luta_vento_base_Z3", AHEAD * 41 + V(-20, 9, 7), AHEAD * 45 + V(0, 3, 0), 60)
				SIM.frames(300)
				me:PivotTo(home)
				continue
			end
			local at = ORIGIN + AHEAD * (if a.Shape == "Burst" then a.Range else 0)
			local guard = a.Shape == "Counter" or a.Shape == "Shield"
			fire:FireClient(p, p, "Vendaval", a.Id, at, AHEAD, if guard then a.Duration elseif a.Shape == "Dash" then a.Range else a.Size, if a.Shape == "Dash" then a.Range / a.Speed else a.CastTime)
			local wait = if a.Shape == "Orb" then { a.CastTime * 0.8, a.CastTime + 0.2, a.CastTime + 0.55, a.CastTime + 0.95 } elseif guard then { 0.6, 1.1, 1.3 } elseif a.Shape == "Dash" then { 0.18, 0.42 }
				else { a.CastTime * 0.75, a.CastTime + a.Interval * a.Hits * 0.5, a.CastTime + a.Interval * a.Hits + 0.08 }
			local gone, shot = 0, false
			for k, t in ipairs(wait) do
				local goal = math.round(t * 60)
				local mark = if a.Shape == "Orb" then math.round(a.CastTime * 60) else 60
				if not shot and goal > mark and (guard or a.Shape == "Orb") then
					SIM.frames(mark - gone) gone, shot = mark, true
					fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, if guard then "quebra" else "tiro", if guard then a.Size else 45)
				end
				SIM.frames(goal - gone) gone = goal
				local view = if GUERRA == "alta" and a.Slot == "V" and k == 1 then 12 else 0
				local far = if a.Slot == "V" or a.Shape == "Orb" then 1.7 else 1
				export("luta_vento_" .. GUERRA .. "_" .. a.Slot .. k, V(-20 * far, 9 * far, 6 * far), V(0, 3 * far + view, if a.Shape == "Orb" then -22 else -7), 60)
			end
			SIM.frames(300)
		end
		if GUERRA == "rikudou" then -- o clarão da Bijudama no chão, de longe
			local a = PC.SunKits.Vendaval[3]
			fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, a.Size, 0.45, 0.5)
			SIM.frames(28)
			fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, "tiro", 130, 0.5)
			local last = 0
			for i, f in ipairs({ 50, 66, 84, 110, 150, 195, 245, 295 }) do
				SIM.frames(f - last) last = f
				export("luta_vento_rikudou_bomba" .. i, V(-300, 80, 120), V(0, 60, -110), 66)
			end
		end
		return
	end
	if PART == "nika" then -- o Gear 5. GUERRA = uma tecla ("Z", "X", "C", "V", "F"), "clique", "cena" ou "nuvem" (a física). A roupa da loja não aparece aqui: só a cor
		local fire = RS.Remotes.PowerEffect
		p:SetAttribute("EquippedPower", "MolaRubra")
		local function pale() NIKA = { rgb(244, 245, 250), rgb(240, 241, 247) } end
		NIKA = { rgb(206, 44, 44), rgb(64, 96, 180) }
		for n, c in pairs({ Head = 1, ["Right Arm"] = 1, ["Left Arm"] = 1, ["Right Leg"] = 2, ["Left Leg"] = 2 }) do me[n].Color = if c == 1 then rgb(234, 188, 152) else rgb(244, 245, 250) end
		SIM.frames(240)
		p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + 150) p:SetAttribute("AwakenedDuration", 150)
		p:SetAttribute("Awakened", true)
		if GUERRA == "cena" then
			fire:FireClient(p, p, "MolaRubra", "Awaken", ORIGIN)
			local list = { 20, 37, 64, 84, 106, 128, 150, 160, 176, 200, 212, 236, 246, 262, 300, 316, 330, 338, 352, 380, 420, 428, 450, 490 }
			for f = 1, list[#list] do
				SIM.frames(1)
				if f == 157 then pale() end
				if table.find(list, f) then export(string.format("luta_nika_cena_%03d", f)) end
			end
			return
		end
		SIM.frames(400) pale() SIM.frames(120)
		if GUERRA == "nuvem" then -- parado (três lados), correndo, freando, virando e caindo
			local Ani = require(RS.Modules.AnimationSystem.R6AnimationController)
			Ani.detach(me) Ani.attach(me, p, true)
			me.Humanoid.FloorMaterial = Enum.Material.Grass
			SIM.frames(200)
			local n = 0
			local function snap(x, y, z) n += 1 local o = me:GetPivot().Position - ORIGIN export("luta_nika_nuvem_" .. n, o + V(x, y, z), o + V(0, 3.2, 0), 46) end
			snap(-4, 4.4, -10) snap(5, 5, 10) snap(-11, 4.4, 0)
			for f = 1, 90 do
				me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -24)
				me:PivotTo(me:GetPivot() + V(0, 0, -0.4)) SIM.frames(1)
			end
			snap(-11, 4.4, 1)
			me.HumanoidRootPart.AssemblyLinearVelocity = V()
			SIM.frames(9) snap(-11, 4.4, 0)
			me.Humanoid.FloorMaterial = Enum.Material.Air
			for f = 1, 30 do me:PivotTo(me:GetPivot() + V(0, 0.5, 0)) SIM.frames(1) end
			for f = 1, 24 do me:PivotTo(me:GetPivot() - V(0, 0.6, 0)) SIM.frames(1) end
			snap(-4, 4.4, -10)
			return
		end
		local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
		folder.Name, folder.Parent = "Enemies", workspace
		FOE = SIM.makeR15(1)
		FOE.Name, FOE.Parent = "Bandido", folder
		if GUERRA == "clique" then
			FOE:PivotTo(CFrame.lookAt(V(0, 3, -9), V(0, 3, 0)))
			local Nika = require(RS.Modules.VfxNika)
			for step = 1, 5 do
				Nika.blow(me, ORIGIN, AHEAD, step)
				SIM.frames(8)
				export("luta_nika_clique_" .. step, V(-13, 7, -11), V(0, 3, -4), 52)
				SIM.frames(60)
			end
			return
		end
		local a = require(RS.Modules.PowerConfig).slot("MolaRubra", GUERRA, true)
		FOE:PivotTo(CFrame.lookAt(V(0, 3, -({ Z = 24, X = 9, C = 26, V = 24, F = 7 })[GUERRA]), V(0, 3, 0)))
		local at = ORIGIN + AHEAD * (if a.Shape == "Burst" then a.Range else 0)
		fire:FireClient(p, p, "MolaRubra", a.Id, at, AHEAD, if a.Shape == "Shield" then a.Duration else a.Size, a.CastTime)
		local list = ({ Z = { 10, 20, 27, 34, 38, 44, 60, 76, 84, 90, 96, 106 }, X = { 14, 22, 28, 34, 46, 58, 63, 70 }, C = { 2, 5, 9, 13, 17, 20, 28 }, V = { 16, 40, 58, 76, 100, 116, 128, 150, 180, 214, 236, 250, 258, 264, 276, 300, 330 }, F = { 14, 40, 47, 54, 62, 72 } })[GUERRA]
		local views = { Z = { V(-34, 16, 6), V(0, 9, -14) }, X = { V(-15, 8, -14), V(0, 3.5, -5) }, C = { V(-32, 13, -8), V(0, 3, -22) }, V = { V(-46, 20, 14), V(0, 12, -14) }, F = { V(-14, 9, -14), V(0, 3, 0) } }
		local n = 0
		for f = 1, list[#list] do
			if GUERRA == "F" and f == 44 then fire:FireClient(p, p, "MolaRubra", a.Id, ORIGIN, AHEAD, "quebra", a.Size) end
			SIM.frames(1)
			if GUERRA == "C" then me:PivotTo(CFrame.lookAt(V(0, 3, -math.min(a.Range, a.Speed * f / 60)), V(0, 3, -200))) end
			if table.find(list, f) then
				local name = string.format("luta_nika_%s_%03d", GUERRA, f)
				if GUERRA == "V" then export(name) else export(name, views[GUERRA][1], views[GUERRA][2], 60) end
			end
		end
		return
	end
	if PART == "zangetsu" then -- o Ichigo sem a Bankai. GUERRA = uma tecla ("Z", "X", "C", "V", "F") ou "clique"
		local fire = RS.Remotes.PowerEffect
		p:SetAttribute("EquippedPower", "Umbral")
		for _, n in ipairs({ "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }) do me[n].Color = rgb(24, 24, 30) end
		SIM.frames(300)
		local a = require(RS.Modules.PowerConfig).slot("Umbral", GUERRA, false)
		local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
		folder.Name, folder.Parent = "Enemies", workspace
		FOE = SIM.makeR15(1)
		FOE.Name, FOE.Parent = "Bandido", folder
		local far = if GUERRA == "Z" then 40 elseif GUERRA == "V" then 60 elseif GUERRA == "C" then 20 else 7
		FOE:PivotTo(CFrame.lookAt(V(0, 3, -far), V(0, 3, 0)))
		local at = ORIGIN + AHEAD * (if a.Shape == "Burst" then a.Range else 0)
		fire:FireClient(p, p, "Umbral", a.Id, at, AHEAD, if a.Shape == "Counter" then a.Duration elseif a.Shape == "Blink" then a.Range else a.Size, a.CastTime)
		if GUERRA == "C" then me:PivotTo(CFrame.lookAt(V(0, 3, -a.Range), V(0, 3, -a.Range - 5))) end
		local list = ({ Z = { 24, 48, 56, 62, 68, 76, 84, 96 }, X = { 14, 25, 39, 54, 68, 84, 97, 104, 112 }, C = { 3, 8, 14, 19, 24, 32 }, V = { 20, 55, 84, 97, 104, 114, 128, 144, 156 }, F = { 14, 40, 48, 54, 62 } })[GUERRA]
		local views = { Z = { V(-19, 9, 7), V(0, 5, -13) }, X = { V(-14, 8, -13), V(0, 3.5, -3) }, C = { V(-26, 11, -4), V(0, 3, -17) }, V = { V(-40, 17, 16), V(0, 10, -26) }, F = { V(-13, 8, -13), V(0, 3, 0) } }
		for f = 1, list[#list] do
			if GUERRA == "F" and f == 44 then fire:FireClient(p, p, "Umbral", a.Id, ORIGIN, AHEAD, "quebra", a.Size) end
			SIM.frames(1)
			if table.find(list, f) then
				export(string.format("luta_zang_%s_%03d", GUERRA, f), views[GUERRA][1], views[GUERRA][2], 60)
				if GUERRA == "Z" and f == 68 then export("luta_zang_Z_frente", V(-13, 6, -46), V(0, 5, -14), 60) end
				if GUERRA == "V" and f == 114 then export("luta_zang_V_frente", V(-20, 8, -84), V(0, 11, -26), 60) end
			end
		end
		return
	end
	if PART == "shinra" then -- os golpes do Shinra. GUERRA = "base", "alta", "bansho", "azul", "cena" ou "fitas". A roupa da loja não aparece aqui: só a cor da pele e da calça
		local fire, PC, Asset = RS.Remotes.PowerEffect, require(RS.Modules.PowerConfig), game:GetService("AssetService")
		local create, bake, MADE = Asset.CreateEditableMesh, Asset.CreateMeshPartAsync, {}
		Asset.CreateEditableMesh = function(...)
			local m = create(...)
			local add, face, paint, tint = m.AddVertex, m.AddTriangle, m.AddColor, m.SetFaceColors
			m.at3, m.tris3, m.colors3, m.faces3 = {}, {}, {}, {}
			m.AddVertex = function(self, v) local id = add(self, v) m.at3[id] = v return id end
			m.AddTriangle = function(self, a, b, c) local id = face(self, a, b, c) m.tris3[id] = { a, b, c } return id end
			m.AddColor = function(self, c, a) local id = paint(self, c, a) m.colors3[id] = c return id end
			m.SetFaceColors = function(self, f, ids) m.faces3[f] = ids return tint(self, f, ids) end
			return m
		end
		Asset.CreateMeshPartAsync = function(self, content, ...)
			local out = bake(self, content, ...)
			table.insert(MADE, content.Object)
			out:SetAttribute("MalhaFoto", #MADE)
			return out
		end
		RUBBER_MESH = function()
			local suits = {}
			local list = {}
			for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("BasePart") and d:GetAttribute("MalhaFoto") and d.Transparency < 1 then table.insert(list, d) end end
			for _, d in ipairs(list) do
				local m = MADE[d:GetAttribute("MalhaFoto") or 0]
				if m then
					local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
					for _, q in pairs(m.at3) do lo, hi = lo:Min(q), hi:Max(q) end
					local mid, size, v, c = (lo + hi) / 2, hi - lo, {}, {}
					for f, t in pairs(m.tris3) do
						for k = 1, 3 do
							local q = m.at3[t[k]] - mid
							local w = d.CFrame:PointToWorldSpace(V(q.X * d.Size.X / size.X, q.Y * d.Size.Y / size.Y, q.Z * d.Size.Z / size.Z))
							local col = m.colors3[m.faces3[f][k]]
							table.insert(v, string.format("%.3f,%.3f,%.3f", w.X, w.Y, w.Z))
							table.insert(c, string.format("%.2f,%.2f,%.2f", col.R * d.Color.R, col.G * d.Color.G, col.B * d.Color.B))
						end
					end
					table.insert(suits, string.format('{%s"v":[%s],"c":[%s]}', (if d.Name == "CeuBansho" then '"sky":1,' elseif d.Material == Enum.Material.Neon then '"lit":1,' else "") .. string.format('"o":%.2f,', 1 - d.Transparency), table.concat(v, ","), table.concat(c, ",")))
				end
			end
			return '"suits":[' .. table.concat(suits, ",") .. "],"
		end
		p:SetAttribute("EquippedPower", "RastroSolar")
		local function skin(limbs, body, legs) for _, n in ipairs(limbs) do me[n].Color = body end me["Right Leg"].Color, me["Left Leg"].Color = legs, legs end
		skin({ "Torso", "Right Arm", "Left Arm" }, rgb(34, 38, 48), rgb(26, 28, 36))
		local function grey() skin({ "Head", "Torso", "Right Arm", "Left Arm" }, GameConfig.PeleDesperta.RastroSolar, rgb(20, 20, 24)) end
		SIM.frames(240)
		local function wake(second)
			p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + 90) p:SetAttribute("AwakenedDuration", 90)
			p:SetAttribute("Awakened", true)
			if second then p:SetAttribute("BanshomanAt", workspace:GetServerTimeNow()) p:SetAttribute("Banshoman", true) end
		end
		local function settle() -- o simulador não resolve juntas nem soldas: monta os bonecos da cena como o Roblox faria
			for _, m in ipairs(workspace:GetDescendants()) do
				if m:IsA("Model") and string.sub(m.Name, 1, 4) == "Ator" then
					for pass = 1, 3 do for _, j in ipairs(m:GetDescendants()) do
						if (j:IsA("Motor6D") or j:IsA("Weld")) and j.Part0 and j.Part1 then j.Part1.CFrame = j.Part0.CFrame * j.C0 * (j.C1 or CFrame.new()):Inverse() end
					end end
				end
			end
		end
		if GUERRA == "azul" or GUERRA == "cena" then
			local cena = GUERRA == "cena"
			wake(cena)
			fire:FireClient(p, p, "RastroSolar", if cena then "Awaken2" else "Awaken", ORIGIN)
			local list = if cena then { 40, 66, 90, 130, 150, 170, 200, 358, 370, 384, 400, 414, 424, 434, 446, 460, 475, 490, 505, 520, 535, 550, 565, 580, 596, 615, 635, 710, 800, 850, 880, 920, 950, 980, 1022, 1040 } else { 15, 36, 44, 50, 62, 80, 100, 120 }
			for f = 1, list[#list] do
				SIM.frames(1)
				if cena and f == 590 then grey() end
				if table.find(list, f) then settle() export(string.format("luta_shinra_%s_%03d", GUERRA, f)) end
			end
			return
		end
		if GUERRA == "rostos" then -- as três janelas da tela dividida (TelaBansho), sem as roupas da loja
			local Atores, Tela = require(RS.Modules.AtoresBansho), require(RS.Modules.TelaBansho)
			me:PivotTo(CFrame.new(0, 3, 400))
			for _, who in ipairs({ "Sho", "Shinra", "Mae" }) do
				local actor, lens = Atores[string.lower(who)](require(RS.Modules.Vfx).kit.folder()), Tela.Lens[who]
				local move = CFrame.new(0, 40, 0)
				for _, d in ipairs(actor.model:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true d.CFrame = move * d.CFrame end end
				local at, turn = actor.model.Head.Position + lens[2], math.rad(lens[1])
				export("luta_shinra_rostos_" .. who, at + V(math.sin(turn), 0.03, -math.cos(turn)) * 5, at, math.deg(2 * math.atan(lens[3] / 10)))
				if who == "Mae" then export("luta_shinra_rostos_MaeCorpo", V(-4, 41, -9), V(0, 40, 0), 34) export("luta_shinra_rostos_MaeCabeca", V(-1.6, 42.2, -5), V(0, 41.4, 0), 32) end
				actor.destroy()
			end
			return
		end
		if GUERRA == "fitas" then -- paradas, correndo, freando e caindo
			wake(true) grey()
			SIM.frames(300)
			local Ani = require(RS.Modules.AnimationSystem.R6AnimationController)
			Ani.detach(me) Ani.attach(me, p, true)
			me.Humanoid.FloorMaterial = Enum.Material.Grass
			SIM.frames(200)
			local n = 0
			local function snap() n += 1 local o = me:GetPivot().Position - ORIGIN export("luta_shinra_fitas_" .. n, o + V(10, 5, 8), o + V(0, 2.6, 0), 50) end
			snap() SIM.frames(50) snap()
			for f = 1, 90 do
				me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -24)
				me:PivotTo(me:GetPivot() + V(0, 0, -0.4)) SIM.frames(1)
				if f == 20 or f == 50 or f == 88 then snap() end
			end
			me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, 0)
			SIM.frames(9) snap() SIM.frames(20) snap() SIM.frames(70) snap()
			return
		end
		if GUERRA ~= "base" then wake(GUERRA == "bansho") end
		if GUERRA == "bansho" then grey() end
		SIM.frames(330)
		local kit = PC.kit("RastroSolar")
		local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
		folder.Name, folder.Parent = "Enemies", workspace
		FOE = SIM.makeR15(1)
		FOE.Name, FOE.Parent = "Bandido", folder
		for _, a in ipairs(if GUERRA == "base" then kit.Abilities elseif GUERRA == "alta" then kit.Awake else PC.BanshoKits.RastroSolar) do
			if a.Shape == "Fly" then continue end
			local far = if a.Shape == "Surra" then 14 elseif a.Shape == "Dash" then a.Range else math.max(a.Range, 6)
			FOE:PivotTo(CFrame.lookAt(V(0, 3, -far), V(0, 3, 0)))
			local whole = if a.Shape == "Dash" then a.Range / a.Speed elseif a.Shape == "Lane" then a.CastTime + a.Range / a.Speed else a.CastTime + a.Hits * a.Interval
			local at = ORIGIN + AHEAD * (if a.Shape == "Burst" or a.Shape == "Strikes" then a.Range else 0)
			fire:FireClient(p, p, "RastroSolar", a.Id, at, AHEAD, if a.Shape == "Surra" then FOE elseif a.Shape == "Dash" then a.Range else a.Size, if a.Shape == "Dash" then whole else a.CastTime)
			if a.Shape == "Surra" then me:PivotTo(CFrame.new(0, 3, -far + 5)) end -- o servidor leva ele até o alvo
			local gone, last = 0, 0
			local times = if a.Shape == "Dash" then { 0.12, 0.2, whole + 0.06, whole + 0.16 } else { a.CastTime * 0.7, a.CastTime + (whole - a.CastTime) * 0.35, whole - 0.02, whole + 0.12, whole + 0.35 }
			for k, t in ipairs(times) do
				local goal = math.max(gone + 1, math.round(t * 60))
				for f = gone + 1, goal do
					if a.Shape == "Strikes" and f / 60 > a.CastTime and f / 60 < whole and (f - last) >= a.Interval * 60 then
						last = f
						fire:FireClient(p, p, "RastroSolar", a.Id, at + V(math.cos(f * 2.3) * a.Size * 0.6 * (f % 5) / 5, 0, math.sin(f * 2.3) * a.Size * 0.6), AHEAD, "golpe")
					end
					if a.Shape == "Surra" then -- o servidor joga o alvo para cima e manda a batida no fim
						local up = math.clamp((f / 60 - a.CastTime) / 0.3, 0, 1) * 12
						FOE:PivotTo(CFrame.lookAt(V(0, 3 + (if f / 60 > whole + 0.02 then 0 else up), -far), V(0, 3, 0)))
						if f == math.round((whole + 0.02) * 60) then fire:FireClient(p, p, "RastroSolar", a.Id, V(0, 0, -far), AHEAD, "crava") end
					end
					SIM.frames(1)
				end
				gone = goal
				local w = if a.Slot == "V" or a.Id == "RastroSolarBanshoC" then 1.7 elseif GUERRA == "bansho" then 1.5 else 1.1
				local mid = if a.Shape == "Dash" then -a.Range * 0.55 elseif a.Shape == "Lane" then -30 elseif a.Shape == "Surra" then -far * 0.6 else -a.Range * 0.7
				export(string.format("luta_shinra_%s_%s%d", GUERRA, a.Slot, k), V(-24 * w, 10 * w, 12 * w + mid * 0.4), V(0, 4 * w, mid), 60)
				if a.Shape == "Lane" and k == 2 then export("luta_shinra_" .. GUERRA .. "_Zfrente", V(-20, 7, -72), V(0, 8, -24), 60) end
			end
			SIM.frames(420)
			me:PivotTo(CFrame.new(0, 3, 0))
		end
		return
	end
	if PART == "quatro" then -- a forma de Quatro Caudas do Vendaval. GUERRA = "corpo", "golpes" ou "bijudama"
		local fire, now = RS.Remotes.PowerEffect, function() return workspace:GetServerTimeNow() end
		local kit = require(RS.Modules.PowerConfig).TailKits.Vendaval
		local cam, root = workspace.CurrentCamera, me.HumanoidRootPart
		local eyeAt = V(-9, 6, -13)
		local function run(n) for _ = 1, n do cam.CFrame = CFrame.lookAt(eyeAt, V(0, 2, 0)) SIM.frames(1) end cam.CFrame = CFrame.lookAt(eyeAt, V(0, 2, 0)) end
		local function look(name, at, to, fov) export("luta_quatro_" .. name, at, to, fov or 50) end
		p:SetAttribute("EquippedPower", "Vendaval")
		SIM.frames(700)
		skinMaps("QuatroCaudas", { "Fera" })
		if GUERRA == "corpo" then
			p:SetAttribute("QuatroCaudas", true)
			run(12)
			run(120)
			look("c_frente", V(-7, 4.6, -11), V(0, 3, 0))
			look("d_lado", V(-15, 5, 1), V(0, 3.2, 1))
			look("e_rosto", V(-1.8, 2.6, -6), V(0, 2, -1.5), 40)
			look("f_costas", V(7, 7, 13), V(0, 3, 0))
			look("f_caudas", V(4, 6.5, 9), V(-0.5, 5, 1.5), 50)
			local at = root.CFrame
			for i = 1, 70 do -- correndo
				at = at * CFrame.new(0, 0, -22 / 60)
				root.CFrame, root.AssemblyLinearVelocity = at, at.LookVector * 22
				eyeAt = at.Position + V(-14, 3, -3)
				cam.CFrame = CFrame.lookAt(eyeAt, at.Position)
				SIM.frames(1)
				if i == 50 or i == 58 or i == 66 then look("g_corre" .. i, at.Position + V(-15, 3, -4), at.Position + V(0, 0, 0)) end
			end
			return
		end
		if GUERRA == "filme" then -- a cena inteira quadro a quadro, 15 por segundo (FILTRO "A", "B" ou "C" = um terço cada), e o galope (FILTRO "G")
			SIM.steady = true
			local function snap(name)
				local c = cam.CFrame
				look(name, c.Position, c.Position + c.LookVector * 10, cam.FieldOfView)
			end
			if FILTRO == "G" then
				p:SetAttribute("QuatroCaudas", true)
				run(80)
				local at, yaw = root.CFrame, 0
				for i = 1, 300 do
					local speed = if i < 50 then 0 elseif i < 120 then 8 else 24
					yaw = if i > 220 then 0.03 else 0
					at = at * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -speed / 60)
					root.CFrame, root.AssemblyLinearVelocity = at, at.LookVector * speed
					cam.CFrame = CFrame.lookAt(at.Position + V(-14, 5, -5), at.Position + V(0, 0.5, 0))
					cam.FieldOfView = 55
					SIM.frames(1)
					cam.CFrame = CFrame.lookAt(at.Position + V(-14, 5, -5), at.Position + V(0, 0.5, 0))
					if i % 5 == 0 then snap(string.format("vg_%03d", i // 5)) end
				end
				return
			end
			p:SetAttribute("QuatroCaudasCarga", now() + 8.6)
			for i = 1, 132 do -- 15 por segundo; FILTRO "A", "B" ou "C" = um terço cada
				SIM.frames(4)
				if (if i <= 44 then "A" elseif i <= 88 then "B" else "C") == FILTRO then snap(string.format("vc_%03d", i)) end
			end
			return
		end
		if GUERRA == "cena" then -- a transformação, pela câmera dela
			p:SetAttribute("QuatroCaudasCarga", now() + 8.6)
			local gone = 0
			for i, t in ipairs({ 0.35, 1.25, 1.6, 2, 2.3, 2.85, 3.15, 3.55, 4, 4.55, 4.78, 5.4, 5.8, 6.25, 6.6, 6.96, 7.2, 7.46, 7.62, 8.1 }) do
				while gone < t do gone += 1 / 60 SIM.frames(1) end
				local c = cam.CFrame
				look(string.format("n_%02d", i), c.Position, c.Position + c.LookVector * 10, cam.FieldOfView)
			end
			return
		end
		p:SetAttribute("QuatroCaudas", true)
		run(90)
		if GUERRA == "andar" then -- o jeito de andar, quadro a quadro: parada, andando, galopando, na curva e no pulo
			local n = 0
			local function shot(kind) n += 1 local at = root.Position look(string.format("w_%s%02d", kind, n), at + V(-15, 4.5, -5), at + V(0, 1.4, 0), 46) end
			for _ = 1, 4 do run(26) shot("a_parada") end
			local at = root.CFrame
			local function go(frames, speed, every, kind, turn)
				for i = 1, frames do
					at = at * CFrame.Angles(0, turn or 0, 0) * CFrame.new(0, 0, -speed / 60)
					root.CFrame, root.AssemblyLinearVelocity = at, at.LookVector * speed
					eyeAt = at.Position + V(-14, 3, -3)
					cam.CFrame = CFrame.lookAt(eyeAt, at.Position)
					SIM.frames(1)
					if kind and i % every == 0 then shot(kind) end
				end
			end
			go(40, 9) go(40, 9, 10, "b_andando")
			go(70, 24) go(32, 24, 4, "c_correndo")
			go(24, 24, 12, "d_curva", 0.055)
			return
		end
		if GUERRA == "golpes" then
			local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
			folder.Name, folder.Parent = "Enemies", workspace
			FOE = SIM.makeR15(1)
			FOE.Name, FOE.Parent = "Bandido", folder
			local function foe(at) FOE:PivotTo(CFrame.lookAt(at, V(0, at.Y, 0))) end
			local function go(a, at, more, time) fire:FireClient(p, p, "Vendaval", a.Id, at, AHEAD, more, time) end
			-- {quadro, câmera, alvo, abertura}
			local function film(name, list, each)
				local gone = 0
				for i, f in ipairs(list) do
					while gone < f[1] do gone += 1 if each then each(gone) end run(1) end
					look(name .. i, f[2], f[3], f[4])
				end
				run(200)
			end
			local side, wide = V(-15, 7, -9), V(-25, 10, 3)
			if not FILTRO or FILTRO == "M" then
				foe(ORIGIN + AHEAD * 6)
				eyeAt = ORIGIN + V(11, 8, 3) -- as garras viram a frente para a câmera de quem joga
				run(3)
				for _, k in ipairs({ 1, 2, 3, 5, 4, 6 }) do
					fire:FireClient(p, p, "Vendaval", "Hit", ORIGIN + AHEAD * 6, k, true)
					film("l_M" .. k, if k <= 3 then { { 7, V(11, 8, 3), V(0, 3, -5), 52 }, { 11, V(11, 8, 3), V(0, 3, -5), 52 } } else { { ({ [5] = 9, [4] = 25, [6] = 50 })[k], V(11, 8, 3), V(0, 3, -5), 52 } })
				end
			end
			if not FILTRO or FILTRO == "Z" then
				foe(ORIGIN + AHEAD * 30)
				go(kit[1], ORIGIN, 9, kit[1].CastTime)
				film("l_Z", { { 21, wide, V(0, 4, -12), 60 }, { 34, V(-22, 10, -14), V(0, 4, -26), 56 }, { 46, V(-22, 10, -14), V(0, 4, -26), 56 } }, function(n) if n == 27 then go(kit[1], ORIGIN + AHEAD * 30, "esmaga") end end)
			end
			if not FILTRO or FILTRO == "X" then
				foe(ORIGIN + AHEAD * 13)
				go(kit[2], ORIGIN + AHEAD * 13, 12, kit[2].CastTime)
				local cam = V(-31, 13, -4)
				film("l_X", { { 22, cam, V(0, 7, -6), 56 }, { 34, cam, V(0, 9, -6), 56 }, { 56, cam, V(0, 9, -6), 56 }, { 67, cam, V(0, 7, -8), 56 }, { 86, cam, V(0, 9, -8), 56 }, { 142, cam, V(0, 6, -9), 56 }, { 158, cam, V(0, 6, -9), 56 } })
			end
			if not FILTRO or FILTRO == "V" then
				local a = kit[4]
				foe(ORIGIN + AHEAD * 20)
				go(a, ORIGIN, FOE, a.CastTime)
				local cam = V(-26, 14, -12)
				film("l_V", { { 16, cam, V(0, 6, -13), 60 }, { 40, cam, V(0, 12, -20), 56 }, { 62, cam, V(0, 12, -20), 56 }, { 84, cam, V(0, 12, -20), 56 }, { 112, cam, V(0, 6, -20), 56 }, { 132, cam, V(0, 6, -20), 56 } }, function(n)
					if n > 20 and n < 106 then foe(ORIGIN + AHEAD * 20 + V(0, math.min(12, (n - 20) * 0.6), 0)) end
					if n == 106 then go(a, ORIGIN + AHEAD * 20, "crava") end
					if n == 112 then foe(ORIGIN + AHEAD * 20) end
				end)
			end
			if not FILTRO or FILTRO == "F" then
				foe(ORIGIN + V(-9, 0, -4))
				go(kit[5], ORIGIN, 14, kit[5].CastTime)
				film("l_F", { { 20, V(-17, 10, -19), V(0, 4, 0), 56 }, { 48, V(-17, 10, -19), V(0, 4, 0), 56 }, { 74, V(-17, 10, -19), V(0, 4, 0), 56 }, { 96, V(-19, 13, -21), V(0, 3, 0), 60 }, { 108, V(-19, 13, -21), V(0, 3, 0), 60 } })
			end
			FOE = nil
			return
		end
		local a = kit[3] -- a Bijudama: segura, solta, voa e estoura
		require(RS.Modules.CargaClient).press(a.Id)
		run(16)
		p:SetAttribute("ChargeId", a.Id)
		run(66)
		look("i_carga1", V(-10, 5, -14), V(0, 3, -2.5), 50)
		run(170)
		look("i_carga2", V(-17, 7, -11), V(0, 5, -3.5), 58)
		look("i_carga3", V(-24, 8, 4), V(0, 5, -4), 54)
		p:SetAttribute("ChargeId", "")
		local big = require(RS.Modules.CargaConfig).grown(a, 1)
		fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, big.Size, 0.45, 1)
		run(20)
		look("i_segura", V(-24, 8, 4), V(0, 5, -4), 54)
		run(7)
		fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, "tiro", 150, 1)
		run(14)
		look("j_tiro", V(-34, 12, 16), V(0, 6, -20), 62)
		local gone = 0
		for i, f in ipairs({ 40, 58, 72, 90, 120, 170, 260, 430 }) do -- o estouro dela, do clarão aos blocos afundando
			while gone < f do gone += 1 run(1) end
			look("k_" .. i .. "estouro", V(-250, 90, 170), V(0, 50, -130), 62)
		end
		return
	end
	if PART == "rikudou" then -- o Modo Rikudou do Vendaval e a Kurama. GUERRA = "rosto", "golpes" ou "kurama"
		local fire, now = RS.Remotes.PowerEffect, function() return workspace:GetServerTimeNow() end
		local kit = require(RS.Modules.PowerConfig).SunKits.Vendaval
		p:SetAttribute("EquippedPower", "Vendaval")
		SIM.frames(700)
		if GUERRA == "rosto" then
			p:SetAttribute("RikudouCarga", now() + 2.6)
			SIM.frames(95)
			export("luta_rikudou_a_junta", V(-7, 5, -13), V(0, 3, 0), 52)
			SIM.frames(60)
			p:SetAttribute("RikudouCarga", 0)
			p:SetAttribute("RikudouUntil", now() + 100)
			p:SetAttribute("Rikudou", true)
			SIM.frames(12)
			export("luta_rikudou_b_liga", V(-10, 7, -17), V(0, 3, 0), 56)
			SIM.frames(120)
			export("luta_rikudou_c_rosto", V(1.6, 4.9, -5.4), V(0, 4.4, 0), 42)
			export("luta_rikudou_d_frente", V(-4, 4.4, -10), V(0, 3.4, 0), 50)
			export("luta_rikudou_e_costas", V(5, 6, 11), V(0, 3.4, 0), 50)
		elseif GUERRA == "golpes" then
			p:SetAttribute("Rikudou", true)
			SIM.frames(60)
			for _, a in ipairs(kit) do
				local far = a.Shape == "Strikes"
				local at = if far then ORIGIN + AHEAD * a.Range else ORIGIN
				fire:FireClient(p, p, "Vendaval", a.Id, at, AHEAD, a.Size, a.CastTime)
				local gone = 0
				for k, t in ipairs(if a.Slot == "Z" then { a.CastTime + 0.12, a.CastTime + 0.35 } elseif far then { 0.35, 0.9 } else { 1.2, 1.52, 2.1 }) do
					SIM.frames(math.round(t * 60) - gone)
					gone = math.round(t * 60)
					if far and k == 2 then
						for n = 1, 4 do
							fire:FireClient(p, p, "Vendaval", a.Id, at + V(n * 9 - 22, 0, (n % 2) * 12 - 6), AHEAD, "golpe")
							SIM.frames(5)
							gone += 5
						end
						SIM.frames(7)
						gone += 7
					end
					if a.Slot == "C" and k == 2 then
						fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, "tiro", 60)
						SIM.frames(15)
						gone += 15
					end
					export("luta_rikudou_g_" .. a.Slot .. k, if far then V(-46, 26, 6) else V(-34, 14, 16), V(0, 7, if far then -30 else -26), 62)
				end
				SIM.frames(300)
			end
		else
			if GUERRA == "rugido" then -- a chegada rugindo, de lado e como o dono vê (PARTES=rikudou-rugido)
				local cam = workspace.CurrentCamera
				local own = CFrame.lookAt(V(0, 92 + 160, 440), V(0, 92, 0))
				p:SetAttribute("Rikudou", true)
				cam.CFrame = own
				SIM.frames(300)
				p:SetAttribute("Guardiao", "Kurama")
				p:SetAttribute("GuardiaoTempo", 75)
				p:SetAttribute("GuardiaoUntil", now() + 75)
				local gone = 0
				for i, t in ipairs({ 1.2, 1.9, 2.3, 2.7, 3.2, 4.4 }) do
					SIM.frames(math.round(t * 60) - gone)
					gone = math.round(t * 60)
					cam.CFrame = own
					export("luta_rug_lado" .. i, V(-270, 70, -210), V(0, 70, -70), 58)
					export("luta_rug_dono" .. i, own.Position, V(0, 92, 0), cam.FieldOfView)
					print("LINHA FOV", t, cam.FieldOfView)
				end
				return
			end
			local eye = CFrame.lookAt(V(-300, 110, -330), V(0, 80, 0))
			local function run(n) for _ = 1, n do workspace.CurrentCamera.CFrame = eye SIM.frames(1) workspace.CurrentCamera.CFrame = eye end end
			local function look(name, x, y, z, ty) export("luta_rikudou_k_" .. name, V(x, y, z), V(0, ty or 78, 0), 56) end
			p:SetAttribute("Rikudou", true)
			p:SetAttribute("Guardiao", "Kurama")
			p:SetAttribute("GuardiaoTempo", 75)
			p:SetAttribute("GuardiaoUntil", now() + 75)
			run(260)
			look("1frente", -170, 90, -330, 90)
			for n, d in ipairs({ 250, 470, 620 }) do -- como quem joga vê: atrás e acima do dono, perto, no padrão e longe
				eye = CFrame.lookAt(V(0, 92 + d * 0.34, d * 0.94), V(0, 92, 0))
				run(40)
				export("luta_rikudou_k_2dono" .. n, eye.Position, V(0, 92, 0), 70)
			end
			-- a Bijudama: segura (três tamanhos), solta e estoura
			local a, Carga = kit[3], require(RS.Modules.CargaClient)
			local function side(name) export("luta_rikudou_k_" .. name, V(-380, 130, -260), V(0, 90, 0), 58) end
			eye = CFrame.lookAt(V(-380, 130, -260), V(0, 90, 0))
			Carga.press(a.Id)
			run(16)
			p:SetAttribute("ChargeId", a.Id)
			run(30)
			side("3segura")
			run(130)
			side("4cresce")
			run(150)
			side("5cheia")
			p:SetAttribute("ChargeId", "")
			fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, a.Size * 4, 0.45, 1)
			run(28)
			fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, "tiro", 480, 1)
			local last = 0
			if FILTRO == "filme" then -- quadro a quadro, para vídeo (PARTES=rikudou-kurama-filme)
				for i = 1, 88 do
					run(4)
					export(string.format("luta_filme_bj%02d", i), V(-680, 190, -40), V(0, 95, -300), 66)
				end
				return
			end
			run(62)
			last = 62
			export("luta_rikudou_k_6voo", V(-560, 170, -80), V(0, 90, -230), 62)
			for i, f in ipairs({ 142, 172, 208, 256, 304, 346, 406, 466, 526 }) do
				run(f - last)
				last = f
				export("luta_rikudou_k_7estouro" .. i, V(-680, 190, -40), V(0, 95, -300), 66)
			end
		end
		return
	end
	if PART == "sabio" then -- o Modo Sábio do Vendaval e o Gamabunta. GUERRA = "rosto", "golpes" ou "sapo"
		local rule, Olhar = GameConfig.Guardioes.Gamabunta, require(RS.Modules.OlharTempestade)
		local fire, now = RS.Remotes.PowerEffect, function() return workspace:GetServerTimeNow() end
		p:SetAttribute("EquippedPower", "Vendaval")
		SIM.frames(700)
		if GUERRA == "rosto" then
			p:SetAttribute("SabioCarga", now() + 3)
			SIM.frames(100)
			export("luta_sabio_a_junta", V(-6, 5, -11), V(0, 2.6, 0), 52)
			SIM.frames(80)
			p:SetAttribute("SabioCarga", 0)
			p:SetAttribute("SabioUntil", now() + 80)
			p:SetAttribute("Sabio", true)
			SIM.frames(8)
			export("luta_sabio_b_liga", V(-8, 6, -14), V(0, 3, 0), 56)
			SIM.frames(90)
			export("luta_sabio_c_rosto", V(1.2, 4.8, -4.6), V(0, 4.55, 0), 40)
			export("luta_sabio_d_frente", V(-3, 4.6, -7.4), V(0, 3.2, 0), 46)
			for _ = 1, 600 do
				SIM.frames(1)
				local done = false
				for _, d in ipairs(p.Character.Head:GetDescendants()) do
					if d.Name == "OlharIrisD" and d.Visible and d.ImageContent == Olhar.image("Sabio3D") then done = true end
				end
				if done then break end
			end
			export("luta_sabio_e_pisca", V(1.2, 4.8, -4.6), V(0, 4.55, 0), 40)
			assert(Olhar.stage(p.Character) == Olhar.Sage, "sem os olhos")
		elseif GUERRA == "golpes" then
			p:SetAttribute("Sabio", true)
			SIM.frames(60)
			for _, a in ipairs(require(RS.Modules.PowerConfig).SageKits.Vendaval) do
				if a.Corre then -- corre com a esfera e estoura
					fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, a.Corre.Time, a.CastTime)
					SIM.frames(20)
					export("luta_sabio_g_Z1", V(-11, 6, -9), V(0, 3, 0), 60)
					local home = me:GetPivot()
					for f = 1, 50 do me:PivotTo(home + AHEAD * f * 0.9) SIM.frames(1) end
					export("luta_sabio_g_Z2", AHEAD * 45 + V(-15, 7, -9), AHEAD * 45 + V(0, 4, 0), 60)
					fire:FireClient(p, p, "Vendaval", a.Id, me:GetPivot().Position + AHEAD * 4, AHEAD, "bate", a.Size)
					SIM.frames(22)
					export("luta_sabio_g_Z3", AHEAD * 45 + V(-34, 14, 10), AHEAD * 50 + V(0, 4, 0), 60)
					SIM.frames(300)
					me:PivotTo(home)
					continue
				end
				local far = a.Shape == "Burst"
				local at = if far then ORIGIN + AHEAD * a.Range else ORIGIN
				fire:FireClient(p, p, "Vendaval", a.Id, at, AHEAD, a.Size, a.CastTime)
				local gone = 0
				local shot = false
				for k, t in ipairs(if a.Slot == "X" then { 0.62, 0.74, 0.86 } elseif a.Slot == "C" then { 0.7, 1.15, 1.6 } elseif a.Slot == "V" then { 0.6, 1.12, 1.35 } else { 0.5, 0.95, 1.5 }) do
					if a.Slot == "C" and not shot and t > a.CastTime then
						SIM.frames(math.round(a.CastTime * 60) - gone)
						gone, shot = math.round(a.CastTime * 60), true
						fire:FireClient(p, p, "Vendaval", a.Id, ORIGIN, AHEAD, "tiro", 60)
					end
					SIM.frames(math.round(t * 60) - gone)
					gone = math.round(t * 60)
					export("luta_sabio_g_" .. a.Slot .. k, if a.Slot == "X" then V(-17, 7, 7) elseif a.Slot == "F" then V(-44, 24, 34) else V(-44, 20, 24), V(0, 4, if a.Slot == "X" then -7 elseif a.Slot == "F" then 0 else -30), 62)
				end
				SIM.frames(400)
			end
		else
			local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -3, 0)
			local eye = CFrame.lookAt(V(0, 50, 70), V(0, 20, 0))
			local function run(n) for _ = 1, n do workspace.CurrentCamera.CFrame = eye SIM.frames(1) workspace.CurrentCamera.CFrame = eye end end
			local function look(name, x, y, z, ty) export("luta_sabio_s_" .. name, V(x, y, z), V(0, ty or 17, 2), 56) end
			p:SetAttribute("Sabio", true)
			p:SetAttribute("Guardiao", "Gamabunta")
			p:SetAttribute("GuardiaoUntil", now() + 45)
			run(46)
			look("1cai", -40, 14, -62, 26)
			run(24)
			look("2pousa", -40, 14, -62)
			run(200)
			look("3frente", -14, 20, -66)
			look("4lado", -66, 20, 0)
			look("5dono", -9, 48, -24, 36)
			look("6costas", 22, 34, 66)
			for step = 1, 2 do
				fire:FireClient(p, p, "Vendaval", "DonoSoco", ORIGIN, AHEAD, step)
				run(15)
				look("7arma" .. step, -52, 22, -50)
				run(19)
				look("8bate" .. step, -52, 22, -50)
				run(120)
			end
		end
		return
	end
	if PART == "guardioes" then -- os guardiões do Despertar (GUERRA = Id): parado, golpes e a câmera do dono
		local rule = GameConfig.Guardioes[GUERRA]
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -3, 0)
		p:SetAttribute("EquippedPower", GUERRA)
		SIM.frames(400)
		local H, B = rule.Height, rule.Back
		local eye = CFrame.lookAt((base * CFrame.new(0, H * 0.9, B + H * 1.5)).Position, (base * CFrame.new(0, H * 0.5, 0)).Position)
		workspace.CurrentCamera.CFrame = eye
		p:SetAttribute("Awakened", true)
		p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + 100)
		p:SetAttribute("Guardiao", GUERRA)
		p:SetAttribute("GuardiaoUntil", workspace:GetServerTimeNow() + 100)
		RS.Remotes.PowerEffect:FireClient(p, p, GUERRA, "Awaken", ORIGIN)
		local function run(n) for _ = 1, n do workspace.CurrentCamera.CFrame = eye SIM.frames(1) workspace.CurrentCamera.CFrame = eye end end
		local tag = "luta_guardiao_" .. string.lower(GUERRA) .. "_"
		local function look(name, x, y, z, ty, tz) export(tag .. name, (base * CFrame.new(x * H, y * H, z * H + B)).Position, (base * CFrame.new(0, (ty or 0.48) * H, (tz or 0) * H)).Position, 56) end
		run(50)
		look("a_chega", -0.7, 0.35, -1.35)
		run(260)
		look("b_frente", -0.25, 0.42, -1.55)
		look("c_lado", -1.5, 0.5, -0.1)
		look("d_costas", 0.5, 0.7, 1.5)
		look("e_dono", -0.12, 0.92, -0.62, 0.86)
		for step = 1, 2 do
			RS.Remotes.PowerEffect:FireClient(p, p, GUERRA, "DonoSoco", ORIGIN, AHEAD, step)
			run(math.round(rule.Hit * 60 * 0.5))
			look("f_arma" .. step, -1.3, 0.55, -1.0, 0.42, -0.2)
			run(math.round(rule.Hit * 60 * 0.5) + 5)
			look("g_bate" .. step, -1.3, 0.55, -1.0, 0.42, -0.2)
			run(100)
		end
		for _, a in ipairs(require(RS.Modules.PowerConfig).kit(GUERRA).Awake) do
			if a.Slot == "C" or a.Slot == "V" then
				local at = if a.Shape == "Burst" or a.Shape == "Strikes" then ORIGIN + AHEAD * a.Range else ORIGIN
				local more: any, time: any = a.Size, a.CastTime
				if a.Shape == "Bolt" then more, time = 60, a.Hits elseif a.Shape == "Dash" then more, time = a.Range, a.Range / a.Speed end
				RS.Remotes.PowerEffect:FireClient(p, p, GUERRA, a.Id, at, AHEAD, more, time)
				run(math.round(a.CastTime * 60 * 0.6))
				look("h_" .. a.Slot .. "1", -1.3, 0.55, -1.1, 0.42, -0.3)
				local function scene(n) -- a câmera de cinema do jogo
					SIM.frames(1)
					local c = workspace.CurrentCamera
					if a.Slot == "V" then export(tag .. "h_cena" .. n, c.CFrame.Position, c.CFrame.Position + c.CFrame.LookVector * 50, c.FieldOfView) end
				end
				scene(1)
				run(math.round(a.CastTime * 60 * 0.4) + 9)
				look("h_" .. a.Slot .. "2", -1.3, 0.55, -1.1, 0.42, -0.3)
				scene(2)
				run(200)
			end
		end
		return
	end
	if PART == "neve" then -- rajadas e véu rente ao chão, com o clima de verdade
		ground.Color, ground.Material = rgb(232, 238, 248), Enum.Material.Snow
		workspace.Raycast = function(_, from, dir)
			return if dir.Y < 0 then { Distance = from.Y, Position = V(from.X, 0, from.Z), Normal = V(0, 1, 0), Instance = ground, Material = Enum.Material.Snow } else nil
		end
		require(RS.Modules.Scenery).applyMood("Neve")
		for _, s in ipairs(GAME.client) do
			if s.Name == "WeatherClient" then SIM.runScript(s) end
		end
		local eye = CFrame.lookAt(V(9, 6, 16), V(0, 4, -20))
		workspace.CurrentCamera.CFrame = eye
		fxFolder = workspace.WeatherFx
		for n, wait in ipairs({ 360, 240 }) do
			for _ = 1, wait do workspace.CurrentCamera.CFrame = eye SIM.frames(1) end
			local streak = fxFolder:FindFirstChild("Streak", true)
			for _ = 1, 2400 do -- 1 = calmaria, 2 = pico da rajada
				if (n == 1) == ((streak.Rate or 0) < 12) and (n == 1 or streak.Rate > 36) then break end
				workspace.CurrentCamera.CFrame = eye
				SIM.frames(1)
			end
			print("rajada", n, streak.Rate)
			export("luta_neve_" .. n, eye.Position, eye.Position + eye.LookVector * 40, 62)
		end
		return
	end
	if PART == "destroco" then -- o estrago do golpe de gigante
		local D = require(RS.Modules.VfxDestroco)
		local ground = ORIGIN + V(0, -3, 0) + AHEAD * 30
		local eye = CFrame.lookAt(ground + V(-52, 22, 40), ground + V(0, 8, 0))
		workspace.CurrentCamera.CFrame = eye
		SIM.frames(60)
		D.smash(ground, 34, 1.4)
		local before = 0
		for n, at in ipairs({ 0.15, 0.5, 1.2, 3 }) do
			for _ = 1, math.round((at - before) * 60) do workspace.CurrentCamera.CFrame = eye SIM.frames(1) end
			before = at
			export("luta_destroco_" .. n, eye.Position, eye.Position + eye.LookVector * 40, 60)
		end
		return
	end
	if PART == "nasce" then -- os guardiões se formando peça a peça (GuardiaoForma): os ossos, a armadura e o Desperto
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -3, 0)
		local Osso = require(RS.Modules.GuardiaoOsso)
		task.spawn(Osso.preload)
		task.spawn(Osso.preloadPlate)
		SIM.frames(300)
		local span = 1.6 -- segundos da chegada
		local eye = CFrame.lookAt((base * CFrame.new(0, 25, 80)).Position, base.Position)
		for _, stage in ipairs({ { 1, "ossos", 40, 13 }, { 3, "desperto", 62, 17 } }) do
			p:SetAttribute("ImperfeitoFase", stage[1])
			p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + 28)
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "GuardiaoImperfeito", ORIGIN, AHEAD)
			local before = 0
			for n, at in ipairs({ 0.22, 0.42, 0.62, 0.9, 1.5 }) do
				for _ = 1, math.round((at - before) * span * 60) do
					workspace.CurrentCamera.CFrame = eye
					SIM.frames(1)
					workspace.CurrentCamera.CFrame = eye
				end
				before = at
				export("luta_nasce_" .. stage[2] .. n, (base * CFrame.new(-stage[3] * 0.45, stage[4], -stage[3])).Position, (base * CFrame.new(0, stage[4] * 0.8, 0)).Position, 50)
			end
			p:SetAttribute("ImperfeitoUntil", 0)
			p:SetAttribute("ImperfeitoFase", 0)
			for _ = 1, 240 do workspace.CurrentCamera.CFrame = eye SIM.frames(1) end
		end
		return
	end
	if PART == "nasce2" then -- os dois gigantes se formando dentro do casulo
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -3, 0)
		local at = function() return CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) end
		local Vigia, Colosso = require(RS.Modules.VigiaAlado), require(RS.Modules.Colosso)
		task.spawn(Vigia.preload)
		task.spawn(Colosso.preload)
		SIM.frames(400)
		for _, g in ipairs({ { "sasuke", 1.7, 160, function() Vigia.summon(me, at, 40, nil, 1.7, 4.2, 0.01) end }, { "madara", 1.9, 214, function() Vigia.finish(me) SIM.frames(120) Colosso.summon(p, at, 40, nil, true) end } }) do
			local far = g[3]
			local eye = CFrame.lookAt((base * CFrame.new(-far * 0.5, far * 0.3, -far * 1.35)).Position, (base * CFrame.new(0, far * 0.5, 0)).Position)
			g[4]()
			local before = 0
			for n, t in ipairs({ 0.2, 0.42, 0.62, 0.95, 1.2, 1.7 }) do
				for _ = 1, math.round((t - before) * g[2] * 60) do workspace.CurrentCamera.CFrame = eye SIM.frames(1) end
				before = t
				export("luta_nasce2_" .. g[1] .. n, eye.Position, eye.Position + eye.LookVector * 40, 55)
			end
		end
		return
	end
	if PART == "eclipse" then -- a Queda do Eclipse, passo a passo
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -3, 0)
		local tech
		for _, t in ipairs(GameConfig.getPower("GuerraIndigo").Techniques) do if t.Id == "QuedaEclipse" then tech = t end end
		p:SetAttribute("EquippedPower", "GuerraIndigo")
		SIM.frames(300)
		local start = ORIGIN + AHEAD * 34
		local prey = { Character = p.Character:Clone() }
		prey.Character.Name = "Alvo"
		prey.Character.Parent = workspace
		local eye = CFrame.lookAt((base * CFrame.new(-34, 9, 2)).Position, (base * CFrame.new(0, 10, -15)).Position)
		local function put(at)
			prey.Character:PivotTo(prey.Character:GetPivot() + (at - prey.Character.HumanoidRootPart.Position))
			workspace.CurrentCamera.CFrame = eye
		end
		put(start)
		RS.Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "QuedaEclipse", ORIGIN, start - ORIGIN, prey.Character, false)
		local land, before = ORIGIN + AHEAD * 13, 0
		local shots = { [0.4] = 1, [0.75] = 2, [1.15] = 3, [1.55] = 4, [1.88] = 5, [2.3] = 6 }
		for i = 1, 140 do
			local t = i / 60 - tech.Charge
			if math.abs(t) < 0.009 then RS.Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "EclipsePuxa", land, AHEAD, prey.Character) end
			local come, up, drop = math.clamp(t / tech.Speed, 0, 1), math.clamp((t - tech.Speed * 0.7) / ((tech.Duration - 0.14 - tech.Speed) * 0.6), 0, 1), math.clamp((t - tech.Duration + 0.14) / 0.14, 0, 1)
			put(start:Lerp(land, come * come * (3 - 2 * come)) + V(0, 15 * (1 - (1 - up) ^ 2) * (1 - drop * drop), 0))
			SIM.frames(1)
			for at, n in pairs(shots) do
				if math.abs(i / 60 - at) < 0.009 then export("luta_eclipse_" .. n, eye.Position, eye.Position + eye.LookVector * 30, 68) end
			end
		end
		return
	end
	if PART == "imperfeito" then -- a forma imperfeita, na medida da chegada
		local Osso = require(RS.Modules.GuardiaoOsso)
		task.spawn(Osso.preload)
		SIM.frames(240)
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -2.9, 0)
		Osso.show(base * CFrame.new(0, 0, Osso.back()), 1.35, 0.9, 6)
		local function look(name, x, y, z, ty) export("luta_imperfeito_" .. name, (base * CFrame.new(x, y, z)).Position, (base * CFrame.new(0, ty or 9, 0)).Position, 50) end
		SIM.frames(34)
		look("abre", -5, 8, -31)
		SIM.frames(30)
		look("grito", 5, 8, -28)
		SIM.frames(110)
		look("frente", 0, 8, -31)
		look("lado", -31, 9, -2)
		look("costas", 5, 11, 31)
		look("rosto", 3, 14, -13, 14.5)
		SIM.frames(260)
		-- a tecla G no jogo: ossos em volta do dono e os dois socos
		p:SetAttribute("EquippedPower", "ArcoVoltaico")
		p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + 25)
		RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "GuardiaoImperfeito", ORIGIN, AHEAD)
		SIM.frames(130)
		look("campo", -14, 9, -25)
		for step = 1, 2 do
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "ImperfeitoSoco", ORIGIN, AHEAD, step)
			SIM.frames(9)
			look("puxa" .. step, -24, 10, -16)
			SIM.frames(10)
			look("soco" .. step, -24, 10, -16)
			SIM.frames(60)
		end
		task.spawn(require(RS.Modules.GuardiaoDesperto).preload)
		SIM.frames(200)
		p:SetAttribute("ImperfeitoFase", 3) -- o Desperto, no segundo toque
		p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + 28)
		RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "GuardiaoImperfeito", ORIGIN, AHEAD)
		for _ = 1, 200 do -- a câmera do dono fica de fora: de dentro do corpo ele fica translúcido
			workspace.CurrentCamera.CFrame = CFrame.lookAt((base * CFrame.new(0, 25, 80)).Position, base.Position)
			SIM.frames(1)
			workspace.CurrentCamera.CFrame = CFrame.lookAt((base * CFrame.new(0, 25, 80)).Position, base.Position)
		end
		look("desperto_frente", -8, 13, -46, 11)
		look("desperto_lado", -44, 14, -16, 11)
		return
	end
	if PART == "animakurama" then -- a Enko quadro a quadro: parada, andando, correndo, rugido, garra e a esfera
		local C, FoxPose = require(RS.Modules.FoxConfig), require(RS.Modules.FoxPose)
		task.spawn(require(RS.Modules.SeaMesh).pieces, "Raposa")
		SIM.frames(300)
		local rig, k = FoxPose.new(C.Size, fxFolder), C.Size
		local function numbers(cf) local r = {} for _, v in ipairs({ cf:GetComponents() }) do table.insert(r, string.format("%.3f", v)) end return table.concat(r, ",") end
		for _, d in ipairs(rig.Parts) do print("TAMANHO " .. d.Name .. " " .. string.format("%.3f,%.3f,%.3f", d.Size.X, d.Size.Y, d.Size.Z)) end
		local EASE = { walk = 6, jaw = 14, crouch = 9, air = 12, rear = 60, slam = 60, gulp = 7, roar = 16, charge = 3.4, spit = 15, dash = 14, rage = 1.5, sleep = 2.5, fall = 3, look = 6, nod = 6, aim = 5, kick = 40 }
		local s, foot, yaw, f = FoxPose.blank(), CFrame.new(0, 0, 0), 0, 0
		local orb = 0
		local function go(count, speed, turn, set)
			for q = 1, count do
				local g = if type(set) == "function" then set(q / 60) else set
				yaw += math.rad(turn) / 60
				foot = CFrame.new(foot.Position) * CFrame.Angles(0, yaw, 0)
				foot += foot.LookVector * speed / 60
				if g.speed then foot += foot.LookVector * g.speed / 60 end
				for key, pace in pairs(EASE) do
					if (key == "charge" or key == "aim") and (g.spit or 0) > 0 then pace = 15 end
					s[key] += ((g[key] or 0) - s[key]) * math.min(1, pace / 60)
				end
				local parts, frames = FoxPose.pose(rig, foot * CFrame.new(0, g.lift or 0, 0), 3 + f / 60, s)
				f += 1
				if f % 2 == 0 then
					local out = {}
					for n, part in ipairs(parts) do table.insert(out, part.Name .. ":" .. numbers(frames[n]) .. ",0") end
					if (g.orb or 0) > 0.05 then table.insert(out, "@Orbe:" .. numbers(CFrame.new(FoxPose.mouth(rig))) .. string.format(",%.2f,%.2f,%.2f", g.orb, g.orb, g.orb)) end
					local c = foot.Position
					print("QUADRO " .. string.format("%.2f,%.2f,%.2f", c.X, 3, c.Z) .. " " .. table.concat(out, ";"))
				end
			end
		end
		go(150, 0, 0, {})
		go(420, C.Walk, 0, {})
		go(180, C.Walk, 28, {})
		go(100, 0, 0, {})
		go(200, 0, 0, function(t) -- a esfera
			local c, load = C.Sphere, t
			local lock = c.Lock / c.Charge
			local n = math.min(1, t / c.Charge)
			local size = c.Core * (0.06 + 1.24 * math.min(1, n / lock) ^ 1.6)
			if n > lock then size += (c.Core * 0.72 - size) * math.min(1, (n - lock) / (0.9 - lock)) end
			return if load < c.Lock then { charge = 1, jaw = 1, orb = size } elseif load < c.Charge - 0.12 then { aim = 1, jaw = 1.1, orb = size } else { spit = 1, jaw = 1.25, orb = if t < c.Charge then size else 0, kick = if t > c.Charge + 0.05 then math.exp(-(t - c.Charge - 0.05) * 5) * 1.2 else 0 }
		end)
		go(30, 0, 0, function(t) return { spit = 1, jaw = 1.25, kick = math.exp(-(t + 0.09) * 5) * 1.2 } end)
		go(110, 0, 0, {})
		go(66, 0, 0, { gulp = 1 })
		go(84, 0, 0, { roar = 1, jaw = 1 })
		go(60, 0, 0, {})
		go(300, C.Run, 0, { rage = 1 })
		go(54, 0, 0, { rage = 1, crouch = 0.8, jaw = 0.5 })
		go(34, 470, 0, { rage = 1, dash = 1, jaw = 1 })
		go(70, 0, 0, { rage = 1 })
		go(170, 0, 0, function(t) -- a garra
			local since = t - 1.5
			local rise = math.clamp((since + 1.5) / 1.18, 0, 1)
			local fall = math.clamp((since + 0.15) / 0.15, 0, 1)
			local back = math.clamp((since - 0.4) / 0.55, 0, 1)
			return { rage = 1, rear = rise * rise * (3 - 2 * rise) * (1 - fall * fall), slam = fall * fall * (1 - back * back * (3 - 2 * back)), jaw = if since < 0.9 then 1 else 0 }
		end)
		return
	end
	if PART == "animaossos" or PART == "animaarmadura" or PART == "animamadara" or PART == "animakakashi" or PART == "animashisui" or PART == "animaituchi" or PART == "animagamabunta" or PART == "animadourada" then -- o movimento dos guardiões, quadro a quadro, para o guardiao_video.py
		local Osso, armored, giant = require(RS.Modules.GuardiaoOsso), PART == "animaarmadura", PART == "animamadara"
		local who = ({ animakakashi = { "GuardiaoKakashi", "Trovoada" }, animashisui = { "GuardiaoShisui", "Miragem" }, animaituchi = { "GuardiaoItuchi", "Corvos" }, animagamabunta = { "Gamabunta", "Vendaval" }, animadourada = { "Kurama", "Vendaval" } })[PART]
		local tall = who ~= nil
		task.spawn(if tall then function() require(RS.Modules.GuardiaoDono).preload(who[1]) end elseif armored then Osso.preloadPlate else Osso.preload)
		SIM.frames(420)
		local char, name = p.Character, if who then who[1] elseif giant then "Colosso" elseif armored then "Armadura" else "Imperfeito"
		local hrp, floor = char.HumanoidRootPart, ORIGIN
		p:SetAttribute("EquippedPower", if who then who[2] elseif giant then "GuerraIndigo" else "ArcoVoltaico")
		workspace.CurrentCamera.CFrame = CFrame.lookAt(ORIGIN + (if tall then V(0, 300, 1500) else V(0, 41, 60)), ORIGIN)
		if tall then
			p:SetAttribute("Awakened", true)
			if who[2] == "Vendaval" then p:SetAttribute(if who[1] == "Kurama" then "Rikudou" else "Sabio", true) end
			p:SetAttribute("Guardiao", if who[2] == "Vendaval" then who[1] else who[2])
			p:SetAttribute("GuardiaoUntil", workspace:GetServerTimeNow() + 100)
		elseif giant then
			p:SetAttribute("TitanUntil", workspace:GetServerTimeNow() + 60)
			RS.Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", ORIGIN, AHEAD)
			SIM.frames(300)
		else
			p:SetAttribute("ImperfeitoFase", if armored then 2 else 1)
			p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + 60)
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "GuardiaoImperfeito", ORIGIN, AHEAD)
		end
		local pos, yaw, f = ORIGIN, math.atan2(-AHEAD.X, -AHEAD.Z), 0
		local function numbers(cf) local r = {} for _, v in ipairs({ cf:GetComponents() }) do table.insert(r, string.format("%.3f", v)) end return table.concat(r, ",") end
		local first = true
		local function go(count, speed, side, turn) -- anda `count` quadros nesta velocidade (studs/s), virando `turn` graus por segundo
			for _ = 1, count do
				yaw += math.rad(turn) / 60
				local cf = CFrame.Angles(0, yaw, 0)
				pos += (cf.LookVector * speed + cf.RightVector * side) / 60
				char:PivotTo(CFrame.new(pos) * cf)
				SIM.frames(1)
				f += 1
				if f % 2 == 0 then
					local model, out = workspace:FindFirstChild(name, true), {}
					if model then
						for _, d in ipairs(model:GetChildren()) do
							if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Corda" then
								if d.Transparency < 0.9 then table.insert(out, "@" .. d.Name .. ":" .. numbers(d.CFrame) .. "," .. string.format("%.2f,%.2f,%.2f", d.Size.X, d.Size.Y, d.Size.Z)) end
							elseif d:IsA("BasePart") then table.insert(out, d.Name .. ":" .. numbers(d.CFrame) .. "," .. string.format("%.2f", d.Transparency) .. (if tall then string.format(",%.3f,%.3f,%.3f", d.Size.X, d.Size.Y, d.Size.Z) else "")) end
							if d:IsA("BasePart") and first then print("TAMANHO " .. d.Name .. " " .. string.format("%.3f,%.3f,%.3f", d.Size.X, d.Size.Y, d.Size.Z)) end
						end
						first = false
					end
					for _, d in ipairs(char:GetChildren()) do
						if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then table.insert(out, "@" .. d.Name .. ":" .. numbers(d.CFrame) .. "," .. string.format("%.2f,%.2f,%.2f", d.Size.X, d.Size.Y, d.Size.Z)) end
					end
					print("QUADRO " .. string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z) .. " " .. table.concat(out, ";"))
				end
			end
		end
		if PART == "animadourada" then -- nasce, respira, anda reto e virando, corre, para, quatro garras, as nove caudas e a Bijudama
			go(300, 0, 0, 0)
			go(330, 24, 0, 0)
			go(180, 24, 0, 40)
			go(210, 60, 0, 0)
			go(240, 0, 0, 0)
			local dir = (CFrame.Angles(0, yaw, 0)).LookVector
			for i = 1, 4 do
				RS.Remotes.PowerEffect:FireClient(p, p, who[2], "DonoSoco", pos, dir, (i - 1) % 2 + 1)
				go(84, 0, 0, 0)
			end
			for k = 2, 3 do
				local a = require(RS.Modules.PowerConfig).SunKits.Vendaval[k]
				RS.Remotes.PowerEffect:FireClient(p, p, who[2], a.Id, pos, dir, a.Size, a.CastTime)
				go(if k == 2 then 170 else 210, 0, 0, 0)
			end
			return
		end
		if PART == "animagamabunta" then -- cai do céu, respira, salta reto e virando, para, quatro golpes e o salto enorme
			go(330, 0, 0, 0)
			go(240, 22, 0, 0)
			go(120, 22, 0, 45)
			go(120, 0, 0, 0)
			for i = 1, 4 do
				RS.Remotes.PowerEffect:FireClient(p, p, who[2], "DonoSoco", pos, (CFrame.Angles(0, yaw, 0)).LookVector, (i - 1) % 2 + 1)
				go(100, 0, 0, 0)
			end
			local a = require(RS.Modules.PowerConfig).ToadKits.Vendaval[3]
			RS.Remotes.PowerEffect:FireClient(p, p, who[2], a.Id, pos, (CFrame.Angles(0, yaw, 0)).LookVector, a.Size, a.CastTime)
			go(170, 0, 0, 0)
			return
		end
		if who and who[2] ~= "Trovoada" then -- chega, respira, anda, vira, para, seis golpes e as duas habilidades
			go(270, 0, 0, 0)
			go(90, 18, 0, 0)
			go(60, 18, 0, 80)
			go(60, 0, 0, -80)
			go(60, 0, 0, 0)
			for i = 1, 6 do
				RS.Remotes.PowerEffect:FireClient(p, p, who[2], "DonoSoco", pos, (CFrame.Angles(0, yaw, 0)).LookVector, (i - 1) % 2 + 1)
				go(if i >= 4 then 100 else 56, 0, 0, 0)
			end
			for _, id in ipairs({ who[2] .. "AltaC", who[2] .. "AltaV" }) do
				local a = require(RS.Modules.PowerConfig).ability(who[2], id)
				RS.Remotes.PowerEffect:FireClient(p, p, who[2], id, pos, (CFrame.Angles(0, yaw, 0)).LookVector, a.Size, a.CastTime)
				go(150, 0, 0, 0)
			end
			return
		end
		if tall then -- chega, respira, anda, vira, corre voando, para e luta
			go(330, 0, 0, 0)
			go(330, 24, 0, 0)
			go(150, 24, 0, 45)
			go(100, 0, 0, 0)
			go(130, 85, 0, -20)
			go(130, 0, 0, 0)
			for i = 1, 4 do
				local dir = (CFrame.Angles(0, yaw, 0)).LookVector
				RS.Remotes.PowerEffect:FireClient(p, p, "Trovoada", "DonoSoco", pos, dir, (i - 1) % 2 + 1)
				go(if i == 4 then 110 else 76, 0, 0, 0)
			end
			for _, id in ipairs({ "TrovoadaAltaC", "TrovoadaAltaV" }) do
				local a = require(RS.Modules.PowerConfig).ability("Trovoada", id)
				RS.Remotes.PowerEffect:FireClient(p, p, "Trovoada", id, pos, (CFrame.Angles(0, yaw, 0)).LookVector, a.Size, a.CastTime)
				go(150, 0, 0, 0)
			end
			return
		end
		if giant then -- parado, andando, virando, correndo e freando
			go(60, 0, 0, 0)
			go(420, 16, 0, 0)
			go(120, 16, 0, 40)
			go(200, 27, 0, 0)
			go(100, 0, 0, 0)
			return
		end
		go(270, 0, 0, 0)
		go(80, 16, 0, 0)
		go(50, 16, 0, 95)
		go(40, 0, 16, 0)
		go(50, 16, 0, -70)
		go(50, 0, 0, 0)
		for i = 1, 8 do
			local dir = (CFrame.Angles(0, yaw, 0)).LookVector
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "ImperfeitoSoco", pos, dir, (i - 1) % 2 + 1)
			go(if i == 4 or i == 8 then 105 elseif armored then 60 else 48, 0, 0, 0)
		end
		char.Humanoid.Health -= char.Humanoid.MaxHealth * 0.1
		go(75, 0, 0, 0)
		p:SetAttribute("ImperfeitoUntil", 0)
		go(50, 0, 0, 0)
		return
	end
	if PART == "armadura" then -- o segundo toque da tecla G: a armadura em volta do dono, os golpes e a câmera dele
		local Osso = require(RS.Modules.GuardiaoOsso)
		task.spawn(Osso.preloadPlate)
		SIM.frames(420)
		assert(Osso.plateReady(), "a armadura não montou")
		local base = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD) + V(0, -2.9, 0)
		local function look(name, x, y, z, ty, tz) export("luta_armadura_" .. name, (base * CFrame.new(x, y, z)).Position, (base * CFrame.new(0, ty or 11, tz or 5)).Position, 50) end
		p:SetAttribute("EquippedPower", "ArcoVoltaico")
		p:SetAttribute("ImperfeitoFase", 2)
		p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + 30)
		workspace.CurrentCamera.CFrame = CFrame.lookAt((base * CFrame.new(0, 41, 45)).Position, ORIGIN)
		RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "GuardiaoImperfeito", ORIGIN, AHEAD)
		SIM.frames(32)
		look("chega", -9, 9, -44)
		SIM.frames(150)
		look("frente", -3, 11, -42)
		look("lado", -44, 14, -8)
		look("costas", 9, 18, 48)
		look("rosto", -8, 17, -20, 17)
		look("camera", 0, 41, 45, 24, 0)
		for blow = 1, 4 do -- os quatro golpes, de lado: armando e logo depois da batida
			RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", "ImperfeitoSoco", ORIGIN, AHEAD, (blow - 1) % 2 + 1)
			SIM.frames(20)
			look("puxa" .. blow, 66, 17, -20, 10, -18)
			SIM.frames(if blow == 2 then 11 else 21)
			look("solta" .. blow, 66, 17, -20, 10, -18)
			SIM.frames(110)
		end
		return
	end
	if PART == "pisada" then -- o guardião alado andando: a pegada rachada e queimada, logo depois do passo e dois segundos mais tarde
		local Vigia, Artes = require(RS.Modules.VigiaAlado), require(RS.Modules.VigiaArtes)
		local root = p.Character.HumanoidRootPart
		p:SetAttribute("EquippedPower", "ArcoVoltaico")
		task.spawn(Vigia.preload)
		SIM.frames(240)
		p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 150)
		SIM.frames(150)
		local count, spot, tread = 0, ORIGIN, Artes.tread
		Artes.tread = function(pos, ...) count += 1 spot = pos tread(pos, ...) end
		local function walk(goal) for _ = 1, 400 do if count >= goal then return end root.CFrame = root.CFrame + V(0, 0, -18 / 60) SIM.frames(1) end end
		walk(3)
		for _ = 1, 20 do root.CFrame = root.CFrame + V(0, 0, -18 / 60) SIM.frames(1) end
		export("luta_pisada_perto", spot + V(-130, 60, -120), spot + V(0, 10, 0), 50)
		export("luta_pisada_longe", spot + V(-330, 90, -360), spot + V(0, 130, 0), 60)
		walk(5)
		for _ = 1, 45 do root.CFrame = root.CFrame + V(0, 0, -18 / 60) SIM.frames(1) end
		export("luta_pisada_rastro", spot + V(-190, 130, -100), spot + V(20, 0, 40), 60)
		return
	end
	if PART == "vigia" then -- o guardião alado do Sasuke: o golpe quadro a quadro e o retrato
		local PowerConfig = require(RS.Modules.PowerConfig)
		local Vigia = require(RS.Modules.VigiaAlado)
		p:SetAttribute("EquippedPower", "ArcoVoltaico")
		task.spawn(Vigia.preload)
		SIM.frames(240)
		skinMaps("Vigia", { "Aco", "Escama" })
		local a
		for _, one in ipairs(PowerConfig.kit("ArcoVoltaico").Awake) do if one.Slot == "C" then a = one end end
		local cast = require(RS.Modules.GameConfig).Vigia.Arrive
		p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 150)
		RS.Remotes.PowerEffect:FireClient(p, p, "ArcoVoltaico", a.Id, ORIGIN + AHEAD * a.Range, AHEAD, a.Size, cast)
		local gone = 0
		local k = Vigia.Scale -- o gigante tem 45 metros: as fotos usam as medidas dele
		local function at(x, y, z) return V(x * k, y * k, z * k) end
		for i, t in ipairs({ 0.45, 1.1, 1.7, 2.3, 3.35, 3.85, 4.35, 4.95, 5.64, 6.24, 9 }) do -- 1 a 10: a chegada vista pela câmera do jogo
			SIM.frames(math.round(t * 60) - gone)
			gone = math.round(t * 60)
			if i < 11 then
				export(string.format("luta_vigia_%02d", i))
			else
				export("luta_vigia_retrato", at(2.4, 2.6, -16), at(0, 5.6, 0), 56)
				export("luta_vigia_costas", at(-8, 6, 15), at(0, 5.6, 0), 56)
				local head = Vigia.face(me)
				export("luta_vigia_rosto", (head * CFrame.new(0.9 * k, 0, -5.4 * k)).Position, head.Position, 40)
				export("luta_vigia_chao", V(4, 5, -46), at(0, 6.2, 0), 80)
			end
		end
		-- EM CAMPO: parado, andando, os três cortes do clique e o que o jogador vê com a câmera normal
		local root = me.HumanoidRootPart
		local function at(x, y, z) return V(root.Position.X + x * k, y * k, root.Position.Z + z * k) end
		SIM.frames(120)
		export("luta_vigia_livre", at(-5, 4.2, -17), at(0, 5.2, 0), 54) -- de mãos vazias
		export("luta_vigia_frente", at(1, 1.6, -15), at(0, 5, 0), 56)
		for step = 1, 3 do
			Vigia.slash(me, step, AHEAD, 0.62, function(_, tip) require(RS.Modules.VigiaArtes).punch(tip, root.Position + V(0, -2.9, 0), AHEAD, step, require(RS.Modules.VigiaCliente).crash) end, true)
			SIM.frames(20)
			export("luta_vigia_soco" .. step .. "a", at(-13, 4.4, -13), at(0, 4.6, -2.5), 58)
			SIM.frames(21)
			export("luta_vigia_soco" .. step .. "b", at(-13, 4.4, -13), at(0, 4.6, -2.5), 58)
			SIM.frames(90)
		end
		p:SetAttribute("VigiaLaminas", true) -- tecla 7
		SIM.frames(38)
		export("luta_vigia_pega1", at(-5, 4.2, -17), at(0, 6, 0), 54)
		SIM.frames(17)
		export("luta_vigia_pega2", at(-5, 4.2, -17), at(0, 6, 0), 54)
		SIM.frames(13)
		export("luta_vigia_pega3", at(-5, 4.2, -17), at(0, 6, 0), 54)
		SIM.frames(120)
		export("luta_vigia_parado", at(1, 1.6, -15), at(0, 5.6, 0), 60)
		SIM.frames(82)
		export("luta_vigia_parado2", at(1, 1.6, -15), at(0, 5.6, 0), 60)
		p:SetAttribute("Blocking", true)
		SIM.frames(40)
		export("luta_vigia_guarda", at(-5, 4.2, -17), at(0, 5.2, 0), 54)
		p:SetAttribute("Blocking", nil)
		SIM.frames(60)
		export("luta_vigia_jogador", at(0.9, 8.6, -3.4), at(0.1, 8.5, 0), 52)
		for f = 1, 330 do
			root.CFrame = root.CFrame + V(0, 0, -18 / 60)
			SIM.frames(1)
			if f == 200 or f == 240 or f == 290 then export("luta_vigia_anda" .. f, at(-15, 3.6, -7), at(0, 5, -0.5), 54) end
		end
		SIM.frames(60)
		for step = 1, 3 do
			Vigia.slash(me, step, AHEAD, 0.62, function(_, tip) require(RS.Modules.VigiaCliente).crash(tip, root.Position + V(0, -2.9, 0), 26, step == 3) end)
			SIM.frames(if step == 3 then 18 else 13)
			export("luta_vigia_corte" .. step .. "0", at(-13, 4.4, -13), at(0, 4.6, -2.5), 58)
			SIM.frames(if step == 3 then 6 else 12)
			export("luta_vigia_corte" .. step .. "a", at(-13, 4.4, -13), at(0, 4.6, -2.5), 58)
			SIM.frames(19)
			export("luta_vigia_corte" .. step .. "b", at(-13, 4.4, -13), at(0, 4.6, -2.5), 58)
			SIM.frames(60)
		end
	end
	if PART == "luta" then -- lutador (GUERRA = Id): cada golpe em dois momentos, a sequência de cliques e a roupa
		local PowerConfig = require(RS.Modules.PowerConfig)
		local fire, id = RS.Remotes.PowerEffect, GUERRA
		p:SetAttribute("EquippedPower", id)
		SIM.frames(240)
		local tag = "luta_" .. string.lower(id) .. "_"
		if FILTRO == "gojo" then -- o Azul, o Vermelho e o Vazio Roxo inteiros, 15 quadros por segundo, para vídeo (PARTES=luta-Paralaxe-gojo)
			local n = 0
			for _, q in ipairs({ { PowerConfig.kit(id).Awake[1], 20 }, { PowerConfig.kit(id).Awake[2], 20 }, { PowerConfig.kit(id).Awake[3], 62 } }) do
				local a = q[1] :: any
				fire:FireClient(p, p, id, a.Id, if a.Shape == "Burst" then ORIGIN + AHEAD * a.Range else ORIGIN, AHEAD, a.Size, a.CastTime)
				for _ = 1, q[2] :: any do
					n += 1
					SIM.frames(4)
					export(string.format("luta_gojo_%03d", n), if a.Shape == "Burst" then V(-34, 15, 14) else V(-24, 13, 20), if a.Shape == "Burst" then V(0, 4, -14) else V(6, 5, -30), 64)
				end
				SIM.frames(150)
			end
			return
		end
		if FILTRO == "zangetsufilme" then -- o mesmo em vídeo (15 quadros por segundo): saca, para, anda, corre e para
			local Ani = require(RS.Modules.AnimationSystem.R6AnimationController)
			Ani.detach(me)
			Ani.attach(me, p, true)
			me.Humanoid.FloorMaterial = Enum.Material.Grass
			SIM.frames(60)
			require(RS.Modules.HeroMoves).clip(me, "ZangetsuSaca", nil, false, 2)
			for f = 1, 440 do
				me.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, if f < 110 or f > 390 then 0 elseif f < 250 then -4 else -16)
				SIM.frames(1)
				if f % 4 == 0 then export(string.format("luta_ichi_zan_%03d", f / 4), V(9, 5.5, -9), V(0, 4, 0), 50) end
			end
			return
		end
		if FILTRO == "zangetsu" then -- PARTES=luta-Umbral-zangetsu: segurando a espada (sacar, parado, andar, correr, de lado)
			local Ani = require(RS.Modules.AnimationSystem.R6AnimationController)
			Ani.detach(me)
			Ani.attach(me, p, true)
			local root = me.HumanoidRootPart
			me.Humanoid.FloorMaterial = Enum.Material.Grass
			SIM.frames(60)
			require(RS.Modules.HeroMoves).clip(me, "ZangetsuSaca", nil, false, 2)
			for f = 1, 52 do
				SIM.frames(1)
				if f % 7 == 1 then export(string.format("luta_ichi_saca_%02d", f), V(6, 5, -10), V(0, 3, 0), 50) end
			end
			SIM.frames(60)
			export("luta_ichi_parado_a", V(6, 5, -10), V(0, 3, 0), 50)
			export("luta_ichi_parado_b", V(11, 4, 1), V(0, 3, 0), 50)
			export("luta_ichi_parado_c", V(-6, 5, 10), V(0, 3, 0), 50)
			for _, go in ipairs({ { "anda", 4, 0 }, { "corre", 16, 0 }, { "disparada", 26, 0 }, { "lado", 0, 10 } }) do
				local v = root.CFrame:VectorToWorldSpace(V(go[3], 0, -go[2]))
				local function step(n) for _ = 1, n do root.AssemblyLinearVelocity = v SIM.frames(1) end end
				step(70)
				for n = 1, 4 do
					step(if go[1] == "anda" then 16 else 10)
					export("luta_ichi_" .. go[1] .. "_" .. n, if n <= 2 then V(11, 5, -5) else V(-9, 5, -8), V(0, 3, 0), 50)
				end
			end
			return
		end
		if FILTRO == "tanjirocena" then -- PARTES=luta-Estuario-tanjirocena: a cena do Despertar, pela câmera do arquivo
			p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime(id))
			p:SetAttribute("AwakenedDuration", GameConfig.awakenTime(id))
			p:SetAttribute("Awakened", true)
			fire:FireClient(p, p, id, "Awaken", ORIGIN)
			for f = 1, 300 do
				SIM.frames(1)
				local _, solved = __MOCK_SOLVE(me)
				for limb, cf in pairs(solved) do if limb.Parent == me then limb.CFrame = cf end end
				if table.find({ 12, 30, 52, 62, 66, 70, 80, 96, 112, 122, 126, 130, 136, 144, 170, 220 }, f) then
					export(string.format("luta_tanjiro_cena_%03d", f))
				end
				if table.find({ 126, 132, 142 }, f) then
					export(string.format("luta_tanjiro_fora_%03d", f), V(-13, 6, -15), V(0, 2, 0), 60)
				end
			end
			export("luta_tanjiro_depois", V(-1.5, 4.6, -6), V(0, 3.6, 0), 45)
			return
		end
		if FILTRO and (string.sub(FILTRO, 1, 5) == "saber" or string.sub(FILTRO, 1, 4) == "guts" or string.sub(FILTRO, 1, 5) == "aizen") then -- PARTES=luta-Cavaleira-saber (tiras) ou -saberfilme<tecla>: o corpo anda pela conta do Coreo, como no jogo
			local film, kit, Coreo = string.match(FILTRO, "filme(.*)"), PowerConfig.kit(id), require(RS.Modules.Coreo)
			local root = me.HumanoidRootPart
			local start = root.CFrame
			if string.sub(FILTRO, 1, 5) == "aizen" then LOOK_AIZEN = true end
			if not film and FILTRO ~= "gutscena" and FILTRO ~= "aizencena" then
				export((if string.sub(FILTRO, 1, 4) == "guts" then "luta_guts" elseif LOOK_AIZEN then "luta_aizen" else "luta_saber") .. "_mao1", V(5, 4.6, -7.5), V(0.4, 2.8, -1), 50)
				export((if string.sub(FILTRO, 1, 4) == "guts" then "luta_guts" elseif LOOK_AIZEN then "luta_aizen" else "luta_saber") .. "_mao2", V(10, 4, -2), V(0, 2.8, -2), 50)
			end
			local n = 0
			local function use(tag2, a, eye, look, fov, total, at)
				if film and film ~= "" and film ~= tag2 then return end
				fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, Coreo.far(a), a.CastTime)
				n = 0
				for f = 1, total do
					SIM.frames(1)
					local ahead, up = Coreo.at(a, f / 60)
					root.CFrame = start.Rotation + start.Position + AHEAD * ahead + V(0, up, 0)
					local _, solved = __MOCK_SOLVE(me) -- o simulador não resolve as juntas: as partes do corpo e o que está preso nelas vão para o lugar da pose
					for limb, cf in pairs(solved) do if limb.Parent == me then limb.CFrame = cf end end
					for _, d in ipairs(workspace:FindFirstChild("LocalFx"):GetDescendants()) do
						local weld = d:FindFirstChildOfClass("Weld")
						if weld and weld.Part0 then d.CFrame = weld.Part0.CFrame * weld.C0 end
					end
					local go = AHEAD * ahead * 0.75 -- a câmera vai junto
					if film and f % 4 == 0 or not film and table.find(at, f) then
						n += 1
						export(string.format("luta_%s_%s_%03d", if string.sub(FILTRO, 1, 4) == "guts" then "guts" elseif LOOK_AIZEN then "aizen" else "saber", tag2, if film then n else f), eye + go, look + go, fov)
					end
				end
				root.CFrame = start
				SIM.frames(260)
			end
			if LOOK_AIZEN then
				if film == "cena" or FILTRO == "aizencena" then -- a cena do Despertar, pela câmera do arquivo. Os óculos da loja não chegam aqui: duas lentes simples no lugar
					local suit = me:FindFirstChild("Traje") or Instance.new("Model")
					suit.Name, suit.Parent = "Traje", me
					local lens = Instance.new("Part")
					lens.Name, lens.Size, lens.Color, lens.CFrame, lens.Parent = "Oculos", V(1.1, 0.3, 0.08), Color3.fromRGB(30, 28, 32), me.Head.CFrame * CFrame.new(0, 0.12, -0.62), suit
					p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime(id))
					p:SetAttribute("AwakenedDuration", GameConfig.awakenTime(id))
					p:SetAttribute("Awakened", true)
					fire:FireClient(p, p, id, "Awaken", ORIGIN)
					local k = 0
					for f = 1, 450 do
						SIM.frames(1)
						local _, solved = __MOCK_SOLVE(me)
						for limb, cf in pairs(solved) do if limb.Parent == me then limb.CFrame = cf end end
						local glass = me:FindFirstChild("OculosDaCena")
						if glass then glass.CFrame = me.Head.CFrame * glass:FindFirstChildOfClass("Weld").C0 end
						if film and f % 4 == 0 or not film and table.find({ 24, 50, 66, 80, 96, 112, 130, 150, 172, 208, 222, 240, 262, 290, 330, 400 }, f) then
							k += 1
							export(string.format("luta_aizen_cena_%03d", if film then k else f))
						end
					end
					return
				end
				local A = kit.Abilities
				use("z", A[1], V(-18, 8, 6), V(0, 3, -8), 60, 60, { 6, 14, 21, 23, 26, 32 })
				use("x", A[2], V(-26, 12, 4), V(0, 3, -18), 66, 80, { 12, 28, 35, 38, 42, 48, 56 })
				use("c", A[3], V(-24, 13, 4), V(0, 7, -16), 62, 110, { 14, 28, 44, 54, 60, 86, 89, 94, 100 })
				use("v", A[4], V(-26, 20, 24), V(0, 5, 0), 66, 150, { 14, 28, 44, 59, 74, 89, 104, 133, 137, 144 })
				use("f", A[5], V(-10, 6, -13), V(0, 3.4, 0), 60, 100, { 20, 34, 40, 60, 90 })
				return
			end
			if FILTRO and string.sub(FILTRO, 1, 4) == "guts" then
				if film == "cena" or FILTRO == "gutscena" then -- a cena do Despertar, pela câmera do arquivo
					p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime(id))
					p:SetAttribute("AwakenedDuration", GameConfig.awakenTime(id))
					p:SetAttribute("Awakened", true)
					fire:FireClient(p, p, id, "Awaken", ORIGIN)
					local k = 0
					for f = 1, 400 do
						SIM.frames(1)
						local _, solved = __MOCK_SOLVE(me)
						for limb, cf in pairs(solved) do if limb.Parent == me then limb.CFrame = cf end end
						local helm = me:FindFirstChild("ElmoBerserker")
						for _, d in ipairs(if helm then helm:GetChildren() else {}) do
							local weld = d:FindFirstChildOfClass("Weld")
							if weld then d.CFrame = weld.Part0.CFrame * weld.C0 end
						end
						if film and f % 4 == 0 or not film and table.find({ 6, 20, 34, 46, 70, 100, 124, 150, 180, 200, 230, 262, 284, 310, 340, 368 }, f) then
							k += 1
							export(string.format("luta_guts_cena_%03d", if film then k else f))
						end
					end
					return
				end
				local A = kit.Abilities
				use("z", A[1], V(-17, 8, 7), V(0, 3, -8), 60, 60, { 12, 24, 27, 30, 34, 42 })
				use("x", A[2], V(-17, 8, 7), V(0, 3, -8), 60, 96, { 16, 21, 24, 45, 48, 72, 75, 82 })
				use("c", A[3], V(-26, 12, 4), V(0, 3, -20), 66, 90, { 14, 28, 31, 38, 46, 50, 58, 70 })
				use("v", A[4], V(-22, 9, 8), V(0, 4, -8), 64, 100, { 5, 9, 14, 24, 40, 52, 54, 56, 60, 68, 80 })
				use("f", A[5], V(-10, 6, -13), V(0, 3.4, 0), 60, 80, { 14, 30, 46, 50, 56, 66 })
				return
			end
			local A = kit.Abilities
			use("z", A[1], V(-19, 8, 9), V(0, 5, -8), 60, 90, { 12, 24, 36, 48, 53, 56, 60, 66 })
			use("x", A[2], V(-17, 8, 4), V(0, 4, -6), 60, 150, { 8, 14, 17, 28, 35, 42, 56, 70, 84, 136 })
			use("c", A[3], V(-10, 6, -10), V(0, 4, 0), 60, 110, { 20, 40, 60, 74, 77, 80, 88, 100 })
			use("v", A[4], V(-20, 9, 5), V(0, 6, -7), 64, 150, { 9, 14, 30, 50, 62, 72, 82, 88, 94, 106 })
			use("f", A[5], V(-13, 6, -12), V(0, 6, 0), 64, 170, { 20, 50, 80, 90, 94, 100, 120, 160 })
			return
		end
		if FILTRO == "v2" then -- PARTES=luta-Vendaval-v2: o movimento V2 (as posições saem das mesmas contas do jogo)
			local C2, HM = require(RS.Modules.MovimentoV2), require(RS.Modules.HeroMoves)
			local me = p.Character
			local function wall(size, at)
				local w = Instance.new("Part")
				w.Anchored, w.Size, w.CFrame, w.Color, w.Material = true, size, CFrame.new(at), Color3.fromRGB(150, 142, 130), Enum.Material.Concrete
				w.Parent = workspace:FindFirstChild("LocalFx") or workspace
				return w
			end
			local function shot(name, clips, list, eye, look, path, face)
				for i, f in ipairs(list) do
					local spot = path(f / 60)
					task.spawn(HM.clip, me, clips, if #clips > 1 then 9 else nil, true, 9)
					for n = 1, f + 1 do
						me:PivotTo(CFrame.lookAt(path(n / 60), path(n / 60) + (face or V(0, 0, -1))))
						SIM.frames(1)
					end
					export("luta_v2_" .. name .. "_" .. i, spot + eye, spot + look, 50)
					HM.stop(me)
					SIM.frames(20)
				end
			end
			local function still() return V(0, 3, 0) end
			shot("desliza", { "V2DeslizaEntra", "V2Desliza" }, { 8, 40 }, V(-7, 2, -7), V(0, -0.6, 0), still)
			local w = wall(V(16, 3, 1), V(0, 1.5, -4))
			local v = { top = 3, over = V(0, 3, -4), land = V(0, 0, -6.1), height = 3 }
			for k = 1, 3 do
				shot("passa" .. k, { "V2Passa" .. k }, { 7, 15 }, V(-9, 2.5, -5), V(0, -0.5, 0), function(s) return C2.over(V(0, 3, 0), v, math.min(1, s / 0.38), 3) end)
			end
			w:Destroy()
			w = wall(V(16, 9, 8), V(0, 4.5, -7))
			local l = { edge = V(0, 9, -3), normal = V(0, 0, 1), stand = V(0, 12, -4.3) }
			shot("beira", { "V2Beira" }, { 6, 22, 34 }, V(-9, 3.5, 6), V(0, 0, 0), function(s) return C2.hang(l, C2.Subidas.Normal, s) end)
			w:Destroy()
			w = wall(V(2, 24, 40), V(3.3, 12, 0))
			shot("parede", { "V2ParedeD", "V2ParedeD" }, { 10, 26 }, V(-8, 1.5, -7), V(0, 0, 0), function() return V(0, 8, 0) end)
			shot("salta", { "V2SaltaD" }, { 14 }, V(-8, 1.5, -8), V(0, 0, 0), function(s) return V(-s * 14, 8 + s * 14, 0) end)
			w:Destroy()
			shot("longo", { "V2PuloLongo" }, { 24, 50 }, V(-9, -1, -6), V(0, 0, 0), function() return V(0, 9, 0) end)
			shot("rola", { "V2Rola" }, { 5, 12 }, V(-8, 2, -5), V(0, -0.8, 0), still)
			return
		end
		if FILTRO == "duplo" then -- PARTES=luta-Ruptura-duplo: a tecla G do Sukuna
			local tech = GameConfig.CorteDuplo
			fire:FireClient(p, p, id, tech.Id, ORIGIN, AHEAD)
			for f = 1, 150 do
				SIM.frames(1)
				if table.find({ 10, 20, 27, 31, 34, 38, 48, 80, 100, 107, 111, 116, 124, 140 }, f) then export(string.format("luta_suk_duplo_%03d", f), V(-13, 7, 9), V(0, 3, -9), 60) end
				if table.find({ 14, 31, 109, 118 }, f) then export(string.format("luta_suk_duplof_%03d", f), V(5, 4.5, -9), V(0, 3, 0), 54) end
			end
			return
		end
		if FILTRO == "final" then -- PARTES=luta-Umbral-final: o ataque da Bankai (câmera da cena e uma de fora no corte)
			local tech = GameConfig.GetsugaFinal
			p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + 60)
			p:SetAttribute("Awakened", true)
			SIM.frames(260)
			fire:FireClient(p, p, id, tech.Id, ORIGIN, AHEAD)
			for f = 1, 860 do
				SIM.frames(1)
				if table.find({ 40, 200, 330, 470, 560, 640, 716, 727, 732, 740, 760, 800 }, f) then export(string.format("luta_final_%03d", f)) end
				if table.find({ 640, 727, 735, 745, 760 }, f) then export(string.format("luta_final_fora_%03d", f), V(-34, 16, 20), V(0, 5, -26), 64) end
			end
			return
		end
		if FILTRO and string.sub(FILTRO, 1, 6) == "ichigo" then -- PARTES=luta-Umbral-ichigo (tiras) ou -ichigofilme<parte> (15 quadros por segundo, para vídeo)
			local film, kit = string.match(FILTRO, "filme(.*)"), PowerConfig.kit(id)
			local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
			folder.Name, folder.Parent = "Enemies", workspace
			FOE = SIM.makeR15(1)
			FOE.Name, FOE.Parent = "Bandido", folder
			FOE:PivotTo(CFrame.lookAt(V(0, 3, -16), V(0, 3, 0)))
			SIM.frames(30)
			local function use(tag2, a, eye, look, fov, total, at)
				if film and film ~= "" and film ~= tag2 then return end
				fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, a.Size, a.CastTime)
				local n = 0
				for f = 1, total do
					SIM.frames(1)
					if film and f % 4 == 0 or not film and table.find(at, f) then
						n += 1
						export(string.format("luta_ichi_%s_%03d", tag2, if film then n else f), eye, look, fov)
					end
				end
				SIM.frames(200)
			end
			if not film then
				export("luta_ichi_mao1", V(4, 4.6, -7.5), V(0.4, 2.8, 0), 46)
				export("luta_ichi_mao2", V(8, 4, 1), V(0, 2.8, -1), 46)
			end
			local A = kit.Abilities
			use("z", A[1], V(-22, 9, 14), V(0, 4, -12), 62, 100, { 14, 30, 44, 56, 60, 64, 72, 84 })
			use("x", A[2], V(-26, 13, 18), V(0, 5, 0), 62, 250, { 30, 60, 70, 80, 110, 150, 200, 225 })
			use("v", A[4], V(-34, 15, 24), V(0, 7, -26), 66, 290, { 30, 70, 100, 110, 116, 140, 200, 262 })
			if not film or film == "" or film == "bankai" then
				p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime(id))
				p:SetAttribute("AwakenedDuration", GameConfig.awakenTime(id))
				p:SetAttribute("Awakened", true)
				fire:FireClient(p, p, id, "Awaken", ORIGIN)
				local n = 0
				for f = 1, 600 do
					SIM.frames(1)
					if film and f % 4 == 0 or not film and table.find({ 20, 70, 100, 112, 135, 150, 164, 172, 190, 204, 212, 240, 300, 380, 440, 490, 500, 530, 570, 590 }, f) then
						n += 1
						export(string.format("luta_ichi_bankai_%03d", if film then n else f))
					end
				end
				SIM.frames(120)
				if not film then export("luta_ichi_mao3", V(4, 4.6, -7.5), V(0.4, 2.8, 0), 46) end
			end
			return
		end
		if FILTRO and string.sub(FILTRO, 1, 6) == "sukuna" then -- PARTES=luta-Ruptura-sukuna (tiras) ou -sukunafilme<parte> (15 quadros por segundo, para vídeo)
			local film, kit = string.match(FILTRO, "filme(.*)"), PowerConfig.kit(id)
			local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
			folder.Name, folder.Parent = "Enemies", workspace
			FOE = SIM.makeR15(1)
			FOE.Name, FOE.Parent = "Bandido", folder
			FOE:PivotTo(CFrame.lookAt(V(0, 3, -6), V(0, 3, 0)))
			SIM.frames(30)
			local n = 0
			local function shoot(tag2, eye, look, fov, total, at, during) -- `at` = quadros (a 60 por segundo) das fotos
				n = 0
				for f = 1, total do
					if during then during(f) end
					SIM.frames(1)
					if film and f % 4 == 0 or not film and table.find(at, f) then
						n += 1
						export(string.format("luta_suk_%s_%03d", tag2, if film then n else f), eye, look, fov)
					end
				end
				SIM.frames(150)
			end
			local function use(tag2, a, eye, look, fov, total, at, dist)
				if film and film ~= "" and film ~= tag2 then return end
				fire:FireClient(p, p, id, a.Id, if a.Shape == "Burst" then ORIGIN + AHEAD * a.Range else ORIGIN, AHEAD, a.Size, a.CastTime)
				shoot(tag2, eye, look, fov, total, at, function(f)
					if a.Shape == "Orb" and f == math.round(a.CastTime * 60) then fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, "tiro", dist or 60) end
				end)
			end
			if not film or film == "" or film == "m1" then
				for step, move in ipairs(GameConfig.Chain) do
					fire:FireClient(p, p, "", "Hit", V(0, 3, -6), step, true)
					shoot("m" .. step, V(-10, 5.5, 5), V(0, 3.2, -3), 58, if film then math.round(move.Time * 60) else 70, if step == 6 then { 6, 14, 20, 27, 31, 34, 40, 50 } elseif step == 4 then { 8, 16, 24, 36 } else { 6, 9, 14 })
				end
			end
			local A, B = kit.Abilities, kit.Awake
			use("z", A[1], V(-20, 9, 13), V(2, 5, -14), 62, 78, { 10, 20, 28, 33, 36, 42, 50, 62 })
			use("x", A[2], V(-24, 13, 14), V(0, 4, -5), 60, 66, { 10, 20, 26, 28, 31, 36, 46, 60 })
			use("c", A[3], V(-14, 7, 7), V(0, 3.4, -5), 58, 78, { 14, 26, 29, 36, 44, 52, 58, 66 })
			use("v", A[4], V(-17, 7, 9), V(0, 4, -9), 62, 68, { 20, 45, 66 })
			use("v2", A[4], V(-104, 30, 26), V(0, 44, -52), 70, 300, { 100, 104, 110, 118, 140, 200, 262, 278, 290 })
			use("az", B[1], V(-22, 10, 14), V(2, 5, -16), 62, 78, { 12, 20, 23, 28, 36, 44, 50, 60 })
			use("ax", B[2], V(-14, 7, 7), V(0, 3.4, -5), 58, 70, { 14, 20, 26, 34, 42, 50, 54 })
			use("ac", B[3], V(-50, 17, 10), V(0, 14, -50), 64, 250, { 58, 62, 80, 120, 200, 230 })
			if not film or film == "" or film == "dom" then
				FOE:PivotTo(CFrame.lookAt(V(6, 3, -10), V(0, 3, 0)))
				for _, arm in ipairs({ "Right Arm", "Left Arm" }) do me[arm].Color = Color3.fromRGB(234, 188, 152) end -- os dedos usam a cor do braço
				fire:FireClient(p, p, id, B[4].Id, ORIGIN, AHEAD, B[4].Size, B[4].CastTime)
				n = 0
				for f = 1, 440 do
					if not film and (f == 12 or f == 58) then -- as mãos do sinal, de perto
						export("luta_suk_sinal_" .. f .. "a", V(0.4, 4.6, -7), V(0, 3.4, 0), 40)
						export("luta_suk_sinal_" .. f .. "b", V(-5, 5.2, -4.6), V(0, 3.4, -0.4), 40)
					end
					if f >= 100 then workspace.CurrentCamera.CFrame = CFrame.lookAt(V(3, 7, 21), V(0, 10, -24)) end -- o reflexo na água é feito para a câmera
					SIM.frames(1)
					if f >= 100 then workspace.CurrentCamera.CFrame = CFrame.lookAt(V(3, 7, 21), V(0, 10, -24)) end
					if film and f % 4 == 0 or not film and table.find({ 30, 60, 110, 125, 160, 240, 400 }, f) then
						n += 1
						if f < 110 then export(string.format("luta_suk_dom_%03d", if film then n else f)) else export(string.format("luta_suk_dom_%03d", if film then n else f), V(3, 7, 21), V(0, 10, -24), 72) end
					end
				end
			end
			return
		end
		if FILTRO == "bola" then -- a Bola de Fogo inteira, 15 quadros por segundo, para vídeo (PARTES=luta-ArcoVoltaico-bola)
			local a = PowerConfig.kit(id).Abilities[2]
			fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, a.Size, a.CastTime)
			local go = math.round(a.CastTime * 15)
			for n = 1, go + 28 do
				if n == go + 1 then
					fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, "tiro", 60)
				end
				SIM.frames(4)
				export(string.format("luta_bola_%02d", n), V(-30, 11, 6), V(4, 5, -32), 66)
			end
			return
		end
		export(tag .. "00", V(3.6, 4.6, -7.5), V(0, 3.1, 0), 46)
		export(tag .. "01", V(-3.6, 4.8, 7.5), V(0, 3.1, 0), 46)
		local side, high, back, near, far = { V(-20, 9, 8), V(0, 4, -13), 62 }, { V(-31, 19, 14), V(0, 5, -14), 62 }, { V(9, 7, 13), V(-1, 4, -18), 60 }, { V(8, 5.4, -11), V(0, 3.4, 0), 56 }, { V(-40, 20, 22), V(0, 6, -34), 62 }
		local shots = {}
		for n, a in ipairs((function()
			local list = table.clone(PowerConfig.kit(id).Abilities)
			for _, a in ipairs(PowerConfig.kit(id).Awake) do table.insert(list, a) end
			return list
		end)()) do
			local at, more, time, t1, t2, cam = ORIGIN, a.Size, a.CastTime, a.CastTime * 0.7, a.CastTime + 0.12, side
			if a.Shape == "Bolt" then more, time, t1, t2, cam = 46, a.Hits, a.CastTime + 46 / a.Speed * 0.75 + a.Interval, a.CastTime + 46 / a.Speed + a.Interval * 2 + 0.08, back
			elseif a.Shape == "Dash" then more, time, t1, t2 = a.Range, a.Range / a.Speed, a.Range / a.Speed * 0.6, a.Range / a.Speed + 0.1
			elseif a.Shape == "Blink" then more, time, t1, t2 = a.Range, nil, 0.1, 0.32
			elseif a.Shape == "Burst" then at = ORIGIN + AHEAD * a.Range cam = if a.Size > 16 then high elseif a.Range > 0 then back else high t2 = a.CastTime + (a.Hits - 1) * a.Interval * 0.6 + 0.12
			elseif a.Shape == "Lane" then cam = if a.Slot == "V" then far else back t2 = a.CastTime + a.Range / a.Speed * 0.8
			elseif a.Shape == "Strikes" then at, cam = ORIGIN + AHEAD * a.Range, high t1, t2 = a.CastTime * 0.9, a.CastTime + a.Hits * 0.06 + 0.16
			elseif a.Shape == "Chain" then more, time, t1, t2, cam = { V(-6, 3, -22), V(9, 3, -34), V(-10, 3, -46), V(6, 3, -58) }, nil, 0.16, 0.36, back
			elseif a.Shape == "Shield" or a.Shape == "Counter" or a.Shape == "Fly" then more, time, t1, t2, cam = a.Duration, nil, 0.5, 0.2, near end
			if a.Dominio then cam, t1, t2 = { V(3, 7, 21), V(0, 14, -24), 74 }, 0.8, a.CastTime + 4.2 end -- por dentro, depois da viagem
			table.insert(shots, { a, at, more, time, t1, t2, cam, n })
		end
		for _, o in ipairs(shots) do
			if FILTRO == nil or string.find(FILTRO, o[1].Id, 1, true) then
				local a, at, cam = o[1], o[2], o[7]
				local name = string.format("%s%02d%s", tag, o[8] + 1, a.Slot)
				if a.Cena and a.Shape == "Strikes" then -- KIRIN: a cena pela câmera do jogo, nos momentos que importam
					camera.CFrame = CFrame.lookAt(V(6, 8, 14), at)
					fire:FireClient(p, p, id, a.Id, at, AHEAD, o[3], a.CastTime)
					local gone = 0
					for k, t in ipairs({ 1.6, 4.6, 7.4, 9.6, 11.4, 13.2, 14.6, 16.2, 17.9, 19, 19.6, 20.2, 20.6, 21.2 }) do
						SIM.frames(math.round(t * 60) - gone)
						gone = math.round(t * 60)
						export(string.format("%sk%02d", tag, k))
					end
					SIM.frames(600)
					continue
				end
				if a.Corre then -- CHIDORI: junta, corre e bate
					fire:FireClient(p, p, id, a.Id, at, AHEAD, a.Corre.Time, a.CastTime)
					SIM.frames(22)
					export(name .. "a", V(-6, 4.6, -7), V(0, 2.6, 0), 52)
					local root = p.Character.HumanoidRootPart
					for f = 1, 60 do
						root.CFrame = root.CFrame + V(0, 0, -a.Speed / 60)
						SIM.frames(1)
						if f == 30 or f == 52 then
							local r = root.Position
							export(name .. "r" .. f, r + (if f == 30 then V(-9, 1.4, -4) else V(6, 3, 10)), r + V(0, -0.6, if f == 30 then 3 else -4), 58)
						end
					end
					local r = root.Position
					fire:FireClient(p, p, id, a.Id, r + AHEAD * 4, AHEAD, "bate", a.Size)
					SIM.frames(6)
					export(name .. "b1", r + V(-13, 4, 4), r + V(0, 0, -4), 60)
					SIM.frames(8)
					export(name .. "b2", r + V(-13, 4, 4), r + V(0, 0, -4), 60)
					SIM.frames(9)
					export(name .. "b", r + V(-13, 4, 4), r + V(0, 0, -4), 60)
					root.CFrame = CFrame.lookAt(ORIGIN, ORIGIN + AHEAD)
					SIM.frames(420)
					continue
				end
				fire:FireClient(p, p, id, a.Id, at, AHEAD, o[3], o[4])
				local first = math.max(1, math.round(o[5] * 60))
				SIM.frames(first)
				export(name .. "a", cam[1], cam[2], cam[3])
				if a.Shape == "Strikes" then
					SIM.frames(math.max(1, math.round(a.CastTime * 6)))
					for k = 1, 6 do
						fire:FireClient(p, p, id, a.Id, at + V(math.cos(k * 2.3) * a.Size * 0.55, 0, math.sin(k * 2.3) * a.Size * 0.55), AHEAD, "golpe")
						SIM.frames(5)
					end
					SIM.frames(6)
				elseif a.Shape == "Orb" then
					SIM.frames(math.max(1, math.round(a.CastTime * 60) - first))
					fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, "tiro", 60)
					local mid = math.round(60 / a.Speed * 24)
					SIM.frames(mid)
					export(name .. "v", V(-24, 9, -8), V(0, 5, -24), 60) -- no meio do voo
					SIM.frames(math.round(60 / a.Speed * 60 + 9) - mid)
				elseif a.Shape == "Shield" or a.Shape == "Counter" then
					fire:FireClient(p, p, id, a.Id, ORIGIN, AHEAD, "quebra", a.Size)
					SIM.frames(12)
				else
					SIM.frames(math.max(1, math.round(o[6] * 60) - first))
				end
				export(name .. "b", if a.Shape == "Shield" or a.Shape == "Counter" then side[1] elseif a.Shape == "Orb" then far[1] else cam[1], if a.Shape == "Orb" then far[2] else cam[2], cam[3])
				if a.Shape == "Orb" then -- a explosão de perto, já aberta
					SIM.frames(9)
					export(name .. "w", V(-34, 16, -30), V(0, 7, -60), 60)
				end
				SIM.frames(420)
			end
		end
		if FILTRO == nil or FILTRO == "M1" then
			for step, move in ipairs(GameConfig.Chain) do
				fire:FireClient(p, p, "", "Hit", V(0, 3, -6), step, true)
				SIM.frames(if move.Radius > 0 then 34 elseif move.Hits > 1 then 20 else 10)
				export(tag .. "20m" .. step, V(-9, 6, 8), V(0, 3.4, -3), 60)
				SIM.frames(260)
			end
		end
	end
	if PART == "quadro" then -- quadros de impacto: roda até a tela virar desenho e fotografa cada painel; depois o golpe já solto
		local fire = RS.Remotes.PowerEffect
		local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
		folder.Name, folder.Parent = "Enemies", workspace
		FOE = SIM.makeR15(1)
		FOE.Name = "Bandido"
		FOE.Parent = folder
		FOE:PivotTo(CFrame.lookAt(V(0, 3, -5), V(0, 3, 0)))
		SIM.frames(60)
		local function run(name, eye, look, fov, after)
			camera.CFrame, camera.FieldOfView = CFrame.lookAt(eye, look), fov
			local gui, seen, last = p.PlayerGui, 0, nil
			for i = 1, 260 do
				SIM.frames(1)
				local g = gui:FindFirstChild("ImpactFrames")
				local panel = g and g.Enabled and g:FindFirstChild("ImpactPanel")
				if panel and panel ~= last then
					last = panel
					seen += 1
					export(name .. "_q" .. seen, eye, look, fov)
				elseif seen > 0 and not (g and g.Enabled) then
					break
				end
			end
			SIM.frames(after)
			export(name .. "_z", eye, look, fov)
			SIM.frames(12)
			export(name .. "_z2", eye, look, fov) -- o fogo e a poeira já abertos
			SIM.frames(500)
		end
		if GUERRA == "carga" then -- segurar: a energia cresce; depois o Vermelho normal e o carregado, lado a lado
			local UIS = game:GetService("UserInputService")
			p:SetAttribute("EquippedPower", "InfinitoCeleste")
			require(RS.Modules.CargaClient).press("Repulsao")
			for i, frame in ipairs({ 34, 60, 50 }) do
				SIM.frames(frame)
				p:SetAttribute("ChargeId", "Repulsao")
				export("quadro_carga_" .. i, V(11, 7, -13), V(0, 4, 0), 60)
			end
			UIS.WindowFocusReleased:Fire()
			SIM.frames(200)
			for i, k in ipairs({ 0, 1 }) do
				fire:FireClient(p, p, "InfinitoCeleste", "Repulsao", V(0, 3, 0), V(0, 0, -30), nil, nil, k)
				SIM.frames(75)
				export("quadro_carga_" .. (3 + i), V(26, 14, 24), V(0, 8, -24), 62)
				SIM.frames(1100)
			end
			return
		end
		if GUERRA == "resto" or GUERRA == "cupula" then -- explosões que evaporam e domínios que quebram de uma vez
			local list = if GUERRA == "resto" then {
				{ "InfinitoCeleste", "Repulsao", V(0, 0, -30), "vermelho", { 60, 240, 480, 700 }, V(17, 9, 15), V(0, 6, -20), 62 },
				{ "InfinitoCeleste", "Pull", nil, "azul", { 75, 240, 480, 700 }, V(19, 10, 26), V(0, 5, -4), 62 },
				{ "CeifaLunar", "Lanterna", V(0, 0, -30), "fuga", { 80, 300 }, V(17, 9, 15), V(0, 6, -20), 62 },
				{ "InfinitoCeleste", "Merge", V(0, 0, -1), "roxo", { 300, 660, 960 }, V(44, 26, -46), V(0, 10, -120), 62 },
			} else {
				{ "CeifaLunar", "Colheita", AHEAD, "santuario", { 200, 330, 700, 999, 1026, 1043, 1062, 1085 }, V(3, 7, 21), V(0, 14, -24), 74 },
				{ "InfinitoCeleste", "Dominio", AHEAD, "vazio", { 500, 1026, 1043, 1062 }, V(3, 7, 21), V(0, 14, -24), 74 },
			}
			for _, d in ipairs(list) do
				fire:FireClient(p, p, d[1], d[2], if d[2] == "Pull" then V(0, 3, -8) else V(0, 3, 0), d[3])
				local at = 0
				for i, frame in ipairs(d[5]) do
					SIM.frames(frame - at)
					at = frame
					local out = GUERRA == "cupula" and frame > 600
					export("quadro_" .. d[4] .. "_" .. i, if out then V(70, 34, 104) else d[6], if out then V(0, 18, 0) else d[7], if out then 58 else d[8])
				end
				SIM.frames(1100)
			end
			return
		end
		local blow = V(9, 5, 5)
		fire:FireClient(p, p, "ImperadorChamas", "Finish", V(0, 3, -5), FOE)
		run("quadro_final", blow, V(0, 3, -3), 60, 1)
		fire:FireClient(p, p, "SenhorTrovao", "Hit", V(0, 3, -5), 3, true)
		SIM.frames(6)
		RS.Remotes.DamageIndicator:FireClient(p, V(0, 5, -5), 120, "hit", true, FOE, V(0, 3.4, -4.4), "Heavy")
		SIM.frames(5)
		export("quadro_acerto", blow, V(0, 3, -3), 60)
		SIM.frames(300)
		fire:FireClient(p, p, "InfinitoCeleste", "Repulsao", V(0, 3, 0), V(0, 0, -30))
		run("quadro_vermelho", V(14, 7, 13), V(0, 5, -16), 64, 2)
		fire:FireClient(p, p, "ImperadorChamas", "Supernova", V(0, 3, 0), AHEAD, 44, 1.3)
		run("quadro_supernova", V(-34, 12, 34), V(0, 10, 0), 62, 2)
	end
	if PART == "regente" then -- Regente do Crepúsculo: cada grupo é uma parte independente
		local Config = require(RS.Modules.LegiaoConfig)
		local legion = Instance.new("Folder")
		legion.Name = "Legiao"
		legion.Parent = workspace
		task.spawn(require(RS.Modules.LegiaoCorpo).preload)
		SIM.frames(120)
		SIM.steady = true
		local function send(kind, extra, at)
			RS.Remotes.PowerEffect:FireClient(p, p, "RegenteCrepusculo", kind, at or me.HumanoidRootPart.Position, extra or AHEAD)
		end
		local function unit(kind, x, z, look, age)
			local u = Instance.new("Part")
			u.Name, u.Anchored, u.Transparency, u.Size = kind, true, 1, Vector3.one
			u.CFrame = CFrame.lookAt(V(x, 0, z), V(x, 0, z) + (look or AHEAD))
			u:SetAttribute("Owner", p.UserId)
			u:SetAttribute("Born", workspace:GetServerTimeNow() - (age or 0))
			u.Parent = legion
			return u
		end
		local function act(u, move, aim)
			u:SetAttribute("Act", string.format("%d;%.3f;%.1f;%.1f;%.1f", move, workspace:GetServerTimeNow(), aim.X, aim.Y, aim.Z))
		end
		if GUERRA == "soberania" then
			send("Soberania")
			local all = false
			local done = 0
			for _, f in ipairs({ 40, 62, 90, 112, 134, 144, 176, 208, 226, 262, 300 }) do
				if f > 138 and not all then
					SIM.frames(138 - done)
					done, all = 138, true
					for i, kind in ipairs(Config.Court) do
						local a = i / 6 * math.pi * 2
						if kind == "Vesper" then
							unit(kind, 0, -10, -AHEAD)
						else
							unit(kind, math.cos(a) * 17, math.sin(a) * 17, V(math.cos(a), 0, math.sin(a)))
						end
					end
				end
				SIM.frames(f - done)
				done = f
				export(string.format("reg_sob_%03d", f))
			end
			SIM.frames(130)
			send("SoberaniaHora", { V(20, 1, -14), V(-16, 1, -20) })
			SIM.frames(8)
			export("reg_sob_hora", V(-26, 16, 40), V(0, 7, -8), 72)
			export("reg_sob_traje", V(5, 4, -10), V(0, 3.4, 0), 48)
			export("reg_sob_costas", V(-6, 6, 10), V(0, 3.4, 0), 48)
		elseif GUERRA == "legiao" then
			send("Legiao")
			SIM.frames(45)
			export("reg_leg_1", V(9, 6, -18), V(0, 3, -4), 62)
			for i, kind in ipairs(Config.Squad) do
				unit(kind, (i - 2.5) * 6, -8, AHEAD)
			end
			SIM.frames(24)
			export("reg_leg_2", V(9, 5, -28), V(0, 3, -6), 58)
			SIM.frames(20)
			export("reg_leg_3", V(9, 5, -28), V(0, 3, -6), 58)
			SIM.frames(120)
			export("reg_leg_4", V(4, 4.5, -27), V(0, 3.6, -6), 52)
			for _, u in ipairs(legion:GetChildren()) do
				u:Destroy()
			end
			SIM.frames(30)
			for i, x in ipairs({ -10.5, -4.5, 0.5, 6, 11.5 }) do -- a tropa inteira de frente, com o comandante no meio
				local kind = ({ "Augure", "Punho", "Vesper", "Baluarte", "Sentinela" })[i]
				unit(kind, x, if kind == "Vesper" then -18 else -14.5 - math.abs(x) * 0.12, V(-x * 0.03, 0, 1).Unit, 9)
			end
			SIM.frames(60)
			export("reg_leg_5", V(0.5, 1.9, -1.6), V(0.5, 5.6, -16), 84)
			export("reg_leg_6", V(1.5, 4, -8), V(0.5, 6.4, -18), 62)
		elseif GUERRA == "teclas" then
			send("CortePoente")
			SIM.frames(22)
			export("reg_z", V(17, 9, 8), V(0, 3, -14), 62)
			SIM.frames(500)
			send("QuedaMeioDia", AHEAD, V(0, 3, -22))
			SIM.frames(58)
			export("reg_v1", V(34, 14, 26), V(0, 12, -18), 70)
			SIM.frames(13)
			export("reg_v2", V(34, 14, 26), V(0, 12, -18), 70)
			SIM.frames(500)
			local u = unit("Punho", 6, -20, AHEAD, 9)
			SIM.frames(60)
			send("Cerco", AHEAD, V(0, 3, -26))
			SIM.frames(24)
			export("reg_cerco", V(18, 10, -6), V(0, 2, -26), 60)
			u:Destroy()
		else -- golpes de um guerreiro: um quadro no preparo e um na batida
			for m, move in ipairs(Config.Units[GUERRA].Moves) do
				local u = unit(GUERRA, 0, -20, -AHEAD, 9)
				SIM.frames(30)
				act(u, m, V(0, 3, -10))
				local a = math.floor(move.Hits[1] * 60)
				SIM.frames(math.max(1, a - 14))
				export(string.format("reg_%s_%d_a", GUERRA, m), V(11, 5.5, -9), V(0, 4.2, -18), 58)
				SIM.frames(17)
				export(string.format("reg_%s_%d_b", GUERRA, m), V(11, 5.5, -9), V(0, 4.2, -18), 58)
				u:Destroy()
				SIM.frames(260)
			end
		end
		return
	end
	if PART == "guerra" then
		local fire = RS.Remotes.PowerEffect
		local function send(kind, extra, step)
			fire:FireClient(p, p, "GuerraIndigo", kind, me.HumanoidRootPart.Position, extra, step)
		end
		task.spawn(require(RS.Modules.Colosso).preload)
		task.spawn(require(RS.Modules.VfxArtes).preload)
		task.spawn(require(RS.Modules.VfxExplosao).preload)
		task.spawn(require(RS.Modules.HandSign).preload)
		SIM.frames(300) -- no jogo ele já está pronto quando o poder é equipado
		local function away(kind, extra, more, time)
			fire:FireClient(p, p, "GuerraIndigo", kind, me.HumanoidRootPart.Position, extra, more, time)
		end
		local GROUP = GUERRA or "artes"
		if GROUP == "video" then -- o meteoro inteiro, do primeiro sinal de mão ao fim do cogumelo, com a câmera do jogo (meteoro_video.py)
			SIM.steady = true
			away("Estrela", AHEAD * 80)
			for i = 0, 314 do
				export(string.format("met_%04d", i))
				SIM.frames(2)
			end
		elseif GROUP == "impacto" then -- só a batida do meteoro
			SIM.steady = true
			away("Estrela", AHEAD * 80)
			DMremote("CraterEffect", "RemoteEvent")
			for _, s in ipairs(GAME.client) do
				if s.Name == "CraterClient" then
					SIM.runScript(s)
				end
			end
			SIM.frames(330)
			export("met_9000")
			SIM.frames(62)
			HOLE = { at = AHEAD * 80, r = 60 * 0.58, depth = 60 * 0.58 * 0.34 }
			DMremote("CraterEffect", "RemoteEvent"):FireClient(p, HOLE.at, HOLE.r, HOLE.depth, 44)
			for i, f in ipairs({ 1, 7, 14, 34, 50, 40 }) do
				SIM.frames(f)
				export("met_90" .. i .. "0", V(-110, 74, 60), V(0, 22, -80), 60)
				export("met_90" .. i .. "1")
			end
		elseif GROUP == "novo" then -- Katon pela boca, lua vermelha e o gigante parado e andando
			SIM.steady = true
			send("Skill", V(0, 0, 0))
			SIM.frames(34)
			export("nov_e1", V(3.4, 4, -6.4), V(0, 3.8, 0), 48)
			SIM.frames(22)
			export("nov_e2", V(5.5, 4.6, -5), V(0, 3.6, -0.6), 50)
			SIM.frames(20)
			export("nov_e3", V(-20, 9, 8), V(0, 4, -7), 60)
			SIM.frames(400)
			away("Muralha", AHEAD)
			SIM.frames(82)
			export("nov_m1", V(-17, 6, -6), V(0, 4, -11), 58)
			export("nov_m2", V(4.6, 4.8, -5.4), V(0, 4, -2), 50)
			SIM.frames(400)
			away("Mare", AHEAD)
			SIM.frames(92)
			export("nov_t1", V(-22, 12, 20), V(0, 4, -14), 60)
			SIM.frames(500)
			away("Olhar", AHEAD * 22, nil, 3)
			SIM.frames(60)
			export("nov_l1", V(0, 8, 17), V(0, 16, -40), 64)
			SIM.frames(70)
			export("nov_l2", V(0, 8, 17), V(0, 18, -40), 64)
			export("nov_l3", V(-12, 5, 9), V(1, 13, -30), 66)
		elseif GROUP == "gigante" then
			SIM.steady = true
			send("Colosso", AHEAD)
			SIM.frames(330)
			for i = 1, 4 do -- parado: respira, olha em volta e ajeita a espada
				export("nov_p" .. i, V(if i == 4 then 60 else -34, 20, -84), V(0, 29, 0), 52)
				SIM.frames(130)
			end
			for _, pace in ipairs({ { "a", 16, 13, 6 }, { "c", 27, 13, 3 } }) do
				local function go(n)
					for _ = 1, n do
						me:PivotTo(me:GetPivot() + V(0, 0, -pace[2] / 60))
						SIM.frames(1)
					end
				end
				go(100)
				for i = 1, pace[4] do
					go(pace[3])
					local at = me.HumanoidRootPart.Position
					export("nov_" .. pace[1] .. i, at + V(-70, 22, -34), at + V(0, 27, 0), 52)
				end
			end
		elseif GROUP == "artes" then
			send("Skill", V(0, 0, 0))
			SIM.frames(26)
			export("gue_chamas", V(-30, 20, 38), V(0, 5, 0), 66)
			SIM.frames(400)
			away("Estrela", AHEAD * 80)
			SIM.frames(236)
			export("gue_estrela", V(-26, 9, 40), V(4, 46, -68), 78)
			SIM.frames(46)
			for i, f in ipairs({ 4, 8, 14, 30, 60, 60, 60 }) do -- a explosão em sete momentos
				SIM.frames(f)
				export("gue_explosao" .. i, V(-96, 40, 70), V(0, 34, -80), 62)
			end
			SIM.frames(600)
			away("Muralha", AHEAD)
			SIM.frames(24)
			export("gue_muralha0", V(4, 4.5, -9), V(0, 3, 0), 56)
			SIM.frames(62)
			export("gue_muralha", V(-34, 14, 24), V(4, 8, -26), 66)
			SIM.frames(600)
			away("Mare", AHEAD)
			SIM.frames(92)
			export("gue_mare", V(-36, 30, 34), V(0, 2, -22), 66)
			SIM.frames(700)
			away("Queda", AHEAD * 80)
			SIM.frames(190)
			export("gue_queda1")
			SIM.frames(82)
			export("gue_queda2")
			SIM.frames(30)
			export("gue_queda3")
			SIM.frames(800)
		elseif GROUP == "artes2" then
			away("Espelho", AHEAD)
			SIM.frames(30)
			export("gue_espelho1", V(-8, 6, -14), V(0, 3, 0), 56)
			away("EspelhoOnda", AHEAD, true)
			SIM.frames(9)
			export("gue_espelho2", V(-22, 14, -34), V(0, 4, 0), 62)
			SIM.frames(400)
			away("Sombras", AHEAD)
			SIM.frames(110)
			export("gue_sombras1", V(-9, 6, -17), V(0, 3.4, 0), 60)
			for n = 1, 3 do
				fire:FireClient(p, p, "GuerraIndigo", "SombraGolpe", V(n * 7 - 14, 3, -20), AHEAD, n)
				SIM.frames(5)
			end
			SIM.frames(4)
			export("gue_sombras2", V(-20, 12, 8), V(0, 3, -18), 60)
			SIM.frames(900)
			away("Olhar", AHEAD * 22, nil, 3)
			SIM.frames(110)
			export("gue_olhar", V(-7, 5, 10), V(1, 8, -22), 62)
			SIM.frames(600)
			local prey = Instance.new("Model")
			prey.Name = "Alvo"
			local pr = Instance.new("Part")
			pr.Name, pr.Anchored, pr.CFrame, pr.Transparency, pr.Size = "HumanoidRootPart", true, CFrame.new(8, 3, -16), 1, V(2, 2, 1)
			pr.Parent = prey
			local prey2 = prey:Clone()
			prey2.HumanoidRootPart.CFrame = CFrame.new(-9, 3, -13)
			for _, m in ipairs({ prey, prey2 }) do
				m:SetAttribute("EnemyId", GameConfig.Enemies[1].Id)
				m:SetAttribute("Alive", true)
				m.Parent = foes
			end
			away("Dreno", AHEAD)
			SIM.frames(120)
			export("gue_dreno", V(-14, 9, 13), V(0, 3, -7), 62)
			prey:Destroy()
			prey2:Destroy()
			SIM.frames(600)
			send("Merge", AHEAD)
			SIM.frames(70)
			export("gue_corte1", V(-44, 12, -62), V(0, 34, 0), 70)
			SIM.frames(36)
			export("gue_corte2", V(-92, 44, -34), V(0, 12, -72), 66)
			SIM.frames(16)
			export("gue_corte3", V(-92, 44, -60), V(0, 12, -100), 66)
			SIM.frames(30)
			export("gue_corte4", V(-92, 44, -80), V(0, 12, -130), 66)
			SIM.frames(400)
		else
			send("Colosso", AHEAD)
			SIM.frames(140)
			export("gue_chegada")
			SIM.frames(42)
			export("gue_peito")
			SIM.frames(120)
			local BIG = require(RS.Modules.Colosso).Grow
			export("gue_rosto", V(-6, 48, -24) * BIG, V(0, 50.6, 0) * BIG, 40)
			export("gue_perto", V(-13, 40, -36) * BIG, V(0, 42, 0) * BIG, 46)
			export("gue_colosso", V(-34, 16, -78) * BIG, V(0, 30, 0) * BIG, 56)
			export("gue_costas", V(30, 40, 84) * BIG, V(0, 30, 0) * BIG, 60)
			if GROUP ~= "passos" then
				p:SetAttribute("Blocking", true)
				SIM.frames(50)
				require(RS.Modules.Colosso).struck(p, 1)
				SIM.frames(6)
				export("gue_defesa", V(-34, 20, -78) * BIG, V(0, 30, 0) * BIG, 56)
				p:SetAttribute("Blocking", false)
				SIM.frames(60)
			end
			if GROUP == "passos" then -- seis momentos de uma passada, andando e correndo
				local home = me:GetPivot()
				for _, pace in ipairs({ { "andar", 16, 43 }, { "correr", 27, 36 } }) do
					me:PivotTo(home)
					SIM.frames(60)
					local function go(n)
						for _ = 1, n do
							me:PivotTo(me:GetPivot() + V(0, 0, -pace[2] / 60))
							SIM.frames(1)
						end
					end
					go(100)
					for i = 1, 6 do
						go(pace[3])
						local at = me.HumanoidRootPart.Position
						export("gue_" .. pace[1] .. i, at + V(-76, 24, -10) * BIG, at + V(0, 27, 0) * BIG, 50)
					end
				end
			else
				for step = 1, 3 do
					send("TitanSlash", AHEAD, step)
					SIM.frames(36)
					export("gue_golpe" .. step, V(-62, 30, -50) * BIG, V(0, 22, -14) * BIG, 64)
					SIM.frames(110)
				end
				for _, a in ipairs({ { "CorteColossal", 46, 14, V(-70, 40, -64) }, { "ImpactoTerrestre", 57, 16, V(-66, 34, -72) }, { "CorteHorizontal", 43, 36, V(-60, 40, 36) }, { "CorteVertical", 51, 16, V(-74, 30, -50) } }) do
					away("Arsenal", AHEAD, a[1])
					SIM.frames(a[2])
					export("gue_" .. a[1] .. "1", a[4] * BIG, V(0, 24, -10) * BIG, 64)
					SIM.frames(a[3])
					export("gue_" .. a[1] .. "2", a[4] * BIG, V(0, 18, -20) * BIG, 70)
					SIM.frames(230)
				end
				away("Arsenal", AHEAD, "Investida")
				SIM.frames(39)
				for _ = 1, 30 do
					me:PivotTo(me:GetPivot() + V(0, 0, -100 / 60))
					SIM.frames(1)
				end
				export("gue_Investida1", V(-70, 24, -70) * BIG, V(0, 24, -36) * BIG, 64)
				for _ = 1, 6 do
					me:PivotTo(me:GetPivot() + V(0, 0, -100 / 60))
					SIM.frames(1)
				end
				SIM.frames(10)
				export("gue_Investida2", V(-70, 30, -124) * BIG, V(0, 22, -70) * BIG, 66)
				me:PivotTo(CFrame.new(0, 3, 0))
				SIM.frames(260)
				send("TitanEnd")
				SIM.frames(120)
				send("Colosso", AHEAD) -- chama de novo: o tempo do primeiro acabou nas fotos acima
				SIM.frames(260)
				away("Arsenal", AHEAD, "GolpeSupremo")
				local done = 0
				for i, f in ipairs({ 60, 98, 138, 226, 252 }) do
					SIM.frames(f - done)
					done = f
					export("gue_supremo" .. i)
				end
			end
			send("TitanEnd")
			SIM.frames(300)
		end
	end
	for _, d in ipairs(if PART == "guerra" or PART == "onda" or PART == "elem" then {} else { { "CeifaLunar", "Colheita", "Selo", { 62 } }, { "InfinitoCeleste", "Dominio", "Cruzados", { 62, 150, 200, 226, 260, 330 } } }) do
		SIGN = d[3]
		RS.Remotes.PowerEffect:FireClient(p, p, d[1], d[2], ORIGIN, AHEAD)
		local at = 0
		for i, frame in ipairs(d[4]) do
			SIM.frames(frame - at)
			at = frame
			export("sinal_" .. SIGN .. "_" .. i)
		end
		RS.Remotes.PowerEffect:FireClient(p, p, d[1], "DomainEnd", ORIGIN)
		SIM.frames(400)
	end
elseif PART ~= "socos" then
	local power = GameConfig.getPower("InfinitoCeleste")
	local charge = power.Projectile.Charge
	HeroMoves.play(me, function(t)
		return HeroPose.void(if t < charge then t / charge else 1 + (t - charge))
	end, charge + 1, true)
	require(RS.Modules.VfxInfinito).merge(ORIGIN, AHEAD, power.UltimateLength, power.UltimateWidth, charge, power.Projectile.Speed, { sound = function() end, flash = function() end })
	local go, hit = math.floor(charge * 60), math.floor((charge + power.UltimateLength / power.Projectile.Speed) * 60)
	for i, frame in ipairs({ 38, 82, 122, 143, 160, go + 9, go + 40, hit + 8, hit + 24, hit + 60, hit + 120 }) do
		to(frame)
		if i <= 9 then
			export("vazio_" .. i)
		elseif i == 10 then
			export("vazio_10", V(16, 15, 24), V(0, 6, -80), 60)
		else
			export("vazio_11", V(20, 26, -62), V(0, 0, -92), 60)
		end
	end
else
	local Socos = require(RS.Modules.VfxSocos)
	local side, look = V(-13, 5.5, -1.5), V(0, 3.4, -5)
	local function where()
		return ORIGIN
	end
	local far = { V(-31, 11, 13), V(0, 6, -6), 66 }
	local shots = { { 5 }, { 5 }, { 5 }, { 20, 34 }, { 5 }, { 20, 36, 52 } } -- quadros de cada golpe
	for step, move in ipairs(GameConfig.Chain) do
		HeroMoves.play(me, function(t)
			return HeroPose.golpe(move, step, t)
		end, HeroPose.golpeTime(move), move.Radius > 0)
		SIM.frames(4)
		Socos.golpe(where, ORIGIN + AHEAD * 7, step, rgb(150, 200, 255), true, function() end)
		local at = 0
		for i, frame in ipairs(shots[step]) do
			SIM.frames(frame - at)
			at = frame
			if step == 6 and i > 1 then
				export("golpe_6_" .. i, far[1], far[2], far[3])
			else
				export("golpe_" .. step .. "_" .. i, side, look, if step == 6 then 66 else 55)
			end
		end
		SIM.frames(200)
	end
	-- queda do alto: o corpo desce de verdade no jogo; aqui ele é levado quadro a quadro
	local top, spot, time = V(0, 27, 5), V(0, 0, 0), 0.22
	local wide = { V(-11, 7, 11), V(0, 6, 0), 66 }
	me:PivotTo(CFrame.new(top))
	HeroMoves.play(me, function(t)
		return HeroPose.dive(if t < time then t / time else 1 + (t - time) / 0.5)
	end, time + 0.5, true)
	Socos.queda(function() return top end, spot, time, rgb(150, 200, 255), function() end)
	for frame = 1, 34 do
		me:PivotTo(CFrame.new(top:Lerp(spot + V(0, 3, 0), math.min(1, frame / 60 / time))))
		SIM.frames(1)
		if frame == 9 or frame == 17 or frame == 28 then
			export("queda_" .. frame, wide[1], wide[2], wide[3])
		end
	end
	SIM.frames(200)
	-- finalização: os dois tempos, contra um boneco parado
	me:PivotTo(CFrame.new(ORIGIN))
	local foe = Instance.new("Part")
	foe.Size, foe.CFrame, foe.Color, foe.Material = V(2, 5, 1), CFrame.new(0, 2.5, -6), rgb(150, 92, 74), Enum.Material.SmoothPlastic
	foe.Parent = fxFolder
	local delay = GameConfig.Finisher.Delay
	HeroMoves.play(me, function(t)
		return HeroPose.finish(if t < delay then t / delay else 1 + (t - delay) / 0.45)
	end, delay + 0.5, true)
	Socos.finalizar(where, V(0, 3, -6), rgb(150, 200, 255), function() end)
	for frame = 1, 44 do
		SIM.frames(1)
		if frame == 13 or frame == 25 or frame == 36 then
			export("final_" .. frame, if frame == 25 then V(-9, 5, 5) else V(-15, 6, 1), V(0, 3, -6), 58)
		end
	end
end
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
