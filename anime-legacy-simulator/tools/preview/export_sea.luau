-- Prévia do Mar 1 SEM o Roblox Studio: sobe as ilhas com os scripts REAIS e exporta uma cena por ilha, a vista aérea e o barco.
-- O relevo é a mesma conta do SeaTerrain, desenhada como malha. Uso: CENA=mar python3 tools/preview/make_preview.py ...
local RS = game:GetService("ReplicatedStorage")
workspace:SetAttribute("SeaTerrainBuilt", true) -- a foto desenha o relevo pela conta do SeaTerrain: não precisa esperar a água nem escrever o terreno
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" or s.Name == "MapService" or s.Name == "LightingSetup" or s.Name == "SeaService" or s.Name == "BoatService" then
		SIM.runScript(s)
	end
end
for _ = 1, 60 do
	SIM.run(1)
	if #SIM.errors > 0 then print("ERRO DO MAR: " .. tostring(SIM.errors[1])) break end
	if workspace:FindFirstChild("Boats") and workspace:FindFirstChild("Sea") then
		break
	end
end
local SeaConfig = require(RS.Modules.SeaConfig)
local T = require(RS.Modules.SeaTerrain)
local GameConfig = require(RS.Modules.GameConfig)
local Scenery = require(RS.Modules.Scenery)
local V = Vector3.new

local function num(x)
	return string.format("%.2f", x)
end
local function list(...)
	local t = { ... }
	for i, v in ipairs(t) do
		t[i] = string.format("%.3f", v)
	end
	return "[" .. table.concat(t, ",") .. "]"
end
local function c3(c)
	return string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end
local function mood(id)
	local m = Scenery.Moods[id]
	return string.format('{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%s}', c3(m.Haze), c3(m.Decay), c3(m.Shade), c3(m.Tint), num(m.Clock))
end
local mats, index = {}, {}
for m, c in pairs(T.Colors) do
	table.insert(mats, c3(c))
	index[m] = #mats - 1
end
-- grade de alturas; -9999 = nada ali
local function grid(isle, reach, step, height, material)
	local n = math.floor(reach * 2 / step) + 1
	local h, m = {}, {}
	for k = 0, n - 1 do
		for i = 0, n - 1 do
			local x, z = -reach + i * step, -reach + k * step
			local y = height(x, z)
			table.insert(h, y and string.format("%.1f", y) or "-9999")
			table.insert(m, y and index[material(x, z, y)] or 0)
		end
	end
	return string.format('{"x":%s,"z":%s,"step":%d,"n":%d,"h":[%s],"m":[%s]}', num(isle.Center.X - reach), num(isle.Center.Z - reach), step, n, table.concat(h, ","), table.concat(m, ","))
end
local function terrain(isle, step)
	local out = { grid(isle, isle.Radius * 1.2 + 60, step, function(x, z)
		return T.height(isle, x, z)
	end, function(x, z, y)
		local slope = math.max(math.abs(T.height(isle, x + 4, z) - T.height(isle, x - 4, z)), math.abs(T.height(isle, x, z + 4) - T.height(isle, x, z - 4))) / 8
		return T.material(isle, x, z, y, slope)
	end) }
	if isle.Float then
		for side = 1, 2 do
			table.insert(out, grid(isle, isle.Float.R * 1.2, step, function(x, z)
				return (select(side, T.floating(isle, x, z)))
			end, function()
				return if side == 1 then Enum.Material.Grass else Enum.Material.Rock
			end))
		end
	end
	return table.concat(out, ",")
end
local function effectShape(name) -- malha de efeito (EnergiaCorte, RochasLasca...): "Sea:<família>/<peça>"
	for _, family in ipairs({ "Energia", "Glaciar", "Lutas", "Fera", "Borracha", "Sabre", "Nuvem", "Cupula", "Santuario", "Templo", "Rochas", "Lua", "Meteoro", "Explosao", "Duelos", "Rastro", "Nika", "Corte", "Faisca", "Sopro", "Estouro", "EstouroLuz" }) do
		if string.sub(name, 1, #family) == family then
			return "Sea:" .. family .. "/" .. string.sub(name, #family + 1)
		end
	end
	return "Block"
end
local function collect(roots, small)
	local parts, fx = {}, {}
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") and (d.Transparency or 0) < 1 and d.Size.Magnitude > small then
				local shape = SHAPE(d) or if d.ClassName == "MeshPart" and not d.Parent.Parent:GetAttribute("VehicleId") then effectShape(d.Name) elseif d.ClassName == "MeshPart" then "Mesh:" .. d.Parent.Parent:GetAttribute("VehicleId") .. "/" .. d.Name elseif d.ClassName == "WedgePart" then "Wedge" elseif d.ClassName == "CornerWedgePart" then "CornerWedge" elseif d:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid" elseif d.Shape then d.Shape.Name else "Block"
				local cf = d.CFrame
				table.insert(parts, string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":%s,"m":"%s","t":%s}', shape, list(d.Size.X, d.Size.Y, d.Size.Z),
					list(cf.p.X, cf.p.Y, cf.p.Z), list(table.unpack(cf.r)), c3(d.Color), d.Material and d.Material.Name or "Plastic", num(d.Transparency or 0)))
			elseif d.ClassName == "PointLight" and small == 0 then
				local p = d.Parent.Position
				table.insert(fx, string.format('{"k":"light","p":%s,"c":%s,"r":%s,"b":%s}', list(p.X, p.Y, p.Z), c3(d.Color), num(d.Range), num(d.Brightness)))
			end
		end
	end
	return table.concat(parts, ","), table.concat(fx, ",")
end
local function scene(name, at, style, roots, ground, small)
	local parts, fx = collect(roots, small)
	print(string.format('SCENE %s {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[%s],"parts":[%s],"boards":[],"fx":[%s],"vfx":[],"moods":[%s]}',
		name, list(at.X, at.Y, at.Z), table.concat(mats, ","), ground, parts, fx, mood(style)))
end

local sea = workspace.Sea
if not sea then
	print("ERRO: o mar não subiu", #SIM.errors, SIM.errors[1], workspace:FindFirstChild("Islands"), workspace:FindFirstChild("Boats"))
end
if ILHA == "Principais" then -- só as 4 ilhas de terra, com as fotos da cena "mapa"
	DRESS(workspace.Islands)
	for _, x in ipairs(GAME.server) do
		if x.Name == "Pousadas" then
			SIM.runScript(x)
		end
	end
	SIM.run(2)
	for _, inn in ipairs(require(RS.Modules.PousadaConfig).Inns) do -- o simulador não carrega as roupas do catálogo: cores lisas no lugar
		for _, x in ipairs(workspace.Pousadas[inn.Host]:GetChildren()) do
			if x:IsA("BasePart") then
				x.Color = if string.find(x.Name, "Torso") or string.find(x.Name, "Arm") then inn.Roof elseif string.find(x.Name, "Leg") then Color3.fromRGB(56, 48, 52) else inn.Skin.SkinColor
			end
		end
	end
	scene("mapa", V(0, 0, 0), "Vila", { workspace.Islands, workspace.Pousadas, workspace.Quebraveis }, "", 0)
	scene("pousada", workspace.Pousadas.Vila.Floor.Position, "Vila", { workspace.Islands.Vila, workspace.Pousadas.Vila, workspace.Pousadas.Mika, workspace.Quebraveis }, "", 0)
	return
end
DRESS(sea)
FACES(sea.Folhas)
if RAPOSA then
	RAPOSA_CENA(collect, terrain, list, mats, mood)
	return
end
if BOSQUE then
	BOSQUE_CENA(collect, terrain, list, mats, mood)
	return
end
for _, isle in ipairs(SeaConfig.Isles) do
	if ILHA ~= "" and not string.find(ILHA, isle.Id) then
		continue
	end
	if isle.Id == "Bosque" and ILHA == "Bosque" then -- gramado 3D do GrassClient em volta de cada foto
		local Grama = require(RS.Modules.Grama)
		local sky = workspace.Raycast
		workspace.Raycast = function(_, from) -- no jogo o raio acerta o relevo; aqui, a mesma conta dele
			local x, z = from.X - isle.Center.X, from.Z - isle.Center.Z
			local h = T.ground(isle, x, z)
			local dx, dz = T.ground(isle, x + 2, z) - T.ground(isle, x - 2, z), T.ground(isle, x, z + 2) - T.ground(isle, x, z - 2)
			local mat = T.material(isle, x, z, h, math.max(math.abs(dx), math.abs(dz)) / 4)
			return { Position = V(from.X, h, from.Z), Normal = V(-dx / 4, 1, -dz / 4).Unit, Material = mat, Instance = { IsA = function(_, c) return c == "Terrain" end } }
		end
		local lawn = Instance.new("Folder")
		lawn.Parent = workspace
		local field
		for _, f in ipairs(Grama.Fields) do
			field = if f.id == "Bosque" then f else field
		end
		local land = T.landing(isle)
		local spots = { mata1 = { { land.X * 0.62, land.Z * 0.62 }, { 58, 30 } }, mata2 = { { -128, 12 }, { -250, 14 } }, mata3 = { { 36, 120 }, { 150, 90 } } }
		local n = math.ceil(field.radius / Grama.Cell)
		for ix = math.floor(isle.Center.X / Grama.Cell) - n, math.floor(isle.Center.X / Grama.Cell) + n do
			for iz = math.floor(isle.Center.Z / Grama.Cell) - n, math.floor(isle.Center.Z / Grama.Cell) + n do
				local tile = Grama.tile(ix, iz, field, nil)
				if tile then
					Grama.make(tile, lawn)
					for _, s in pairs(spots) do
						if ((tile.frame.Position - isle.Center - V(s[1][1], 0, s[1][2])) * V(1, 0, 1)).Magnitude < 58 then
							local fine, offset = Grama.fine(tile, lawn)
							fine.CFrame = tile.frame * offset
							break
						end
					end
				end
			end
		end
		workspace.Raycast = sky
		local parts, fx = collect({ sea.Bosque, lawn }, 0)
		local ground = terrain(isle, 5)
		for name, s in pairs(spots) do
			local function at(q, up)
				return V(isle.Center.X + q[1], T.ground(isle, q[1], q[2]) + up, isle.Center.Z + q[2])
			end
			local eye, look = at(s[1], 6.5), at(s[2], 13)
			print(string.format('SCENE %s {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"mats":[%s],"terrain":[%s],"parts":[%s],"boards":[],"fx":[%s],"cam":{"p":%s,"l":%s,"f":66},"vfx":[],"moods":[%s]}',
				name, list(look.X, look.Y, look.Z), table.concat(mats, ","), ground, parts, fx, list(eye.X, eye.Y, eye.Z), list(look.X, look.Y, look.Z), mood("Bosque")))
		end
	end
	scene("mar_" .. isle.Id, V(isle.Center.X, SeaConfig.Water, isle.Center.Z), isle.Style, { sea[isle.Id], sea.Docks[isle.Id] }, terrain(isle, 5), 0)
end
if ILHA ~= "" then
	return
end
local all = {}
for _, isle in ipairs(SeaConfig.Isles) do
	table.insert(all, terrain(isle, 14))
end
scene("mar_aereo", V(0, 0, 0), "Mar", { sea, workspace.Islands, workspace.Maps }, table.concat(all, ","), 11)

-- barco navegando perto da Enseada, com o modelo 3D posto pelo script real do cliente
local p = SIM.addPlayer("Jogador", 1)
SIM.localPlayer = p
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
local isle = SeaConfig.get("Naufragio")
local a = math.rad(isle.Dock)
local at = isle.Center * V(1, 0, 1) + V(math.cos(a), 0, math.sin(a)) * 520
local BoatConfig = require(RS.Modules.BoatConfig)
local boat = require(game:GetService("ServerScriptService").World.Boats.BoatFactory).build(BoatConfig.get(CENA_BARCO or "Navio"), CFrame.lookAt(V(at.X, SeaConfig.Water, at.Z), V(isle.Center.X + 60, SeaConfig.Water, isle.Center.Z + 420)), BoatConfig.Colors[1])
boat.Parent = workspace.Boats
workspace.CurrentCamera.CFrame = CFrame.new(at)
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" then
		SIM.runScript(s)
	end
end
SIM.frames(150)
scene("mar_barco", V(at.X, SeaConfig.Water, at.Z), "Mar", { sea.Naufragio, sea.Docks.Naufragio, boat }, terrain(isle, 5), 0)
-- cais de uma ilha principal
local vila = workspace.Islands.Vila
scene("mar_vila", V(vila.Ground.Position.X, 0, vila.Ground.Position.Z), "Vila", { vila, sea.Docks }, "", 0)
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
