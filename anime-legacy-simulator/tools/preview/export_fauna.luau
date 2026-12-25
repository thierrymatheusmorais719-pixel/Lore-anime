-- Prévia da vida marinha e do Boss Kraken SEM o Roblox Studio: os scripts REAIS do cliente desenham os bichos e o mar, e
-- cada quadro é exportado. O servidor é trocado por avisos iguais aos dele. Uso: CENA=fauna python3 tools/preview/make_preview.py ...
local RS = game:GetService("ReplicatedStorage")
local Modules = RS.Modules
local SeaConfig, Life, BoatConfig = require(Modules.SeaConfig), require(Modules.SeaLifeConfig), require(Modules.BoatConfig)
local SeaMesh, SeaSplash, Waves, Scenery = require(Modules.SeaMesh), require(Modules.SeaSplash), require(Modules.SeaWaves), require(Modules.Scenery)
local V, WATER, K = Vector3.new, SeaConfig.Water, Life.Kraken
workspace:SetAttribute("OceanReady", true)
workspace:SetAttribute("Weather", "Sol")
workspace:SetAttribute("WaveFrom", 1)
workspace:SetAttribute("WaveTo", 1)
workspace:SetAttribute("WaveAt", 0)
local function folderOf(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
folderOf("Maps", workspace)
local boats, enemies = folderOf("Boats", workspace), folderOf("Enemies", workspace)
local remotes = RS:FindFirstChild("Remotes") or folderOf("Remotes", RS)
local effect = Instance.new("RemoteEvent")
effect.Name = "PowerEffect"
effect.Parent = remotes

-- anota de que espécie é cada peça e cada jato de água
local species, meshOf, splashes = {}, {}, {}
local pieces, clone, at = SeaMesh.pieces, SeaMesh.clone, SeaSplash.at
SeaMesh.pieces = function(name)
	local list = pieces(name)
	for key, piece in pairs(list) do
		species[piece] = { name, "Sea:" .. name .. "/" .. key }
	end
	return list
end
SeaMesh.clone = function(piece, scale, parent)
	local p, offset = clone(piece, scale, parent)
	meshOf[p] = species[piece]
	return p, offset
end
SeaSplash.at = function(pos, size, count, color)
	table.insert(splashes, { pos, size, count, color or Color3.new(0.94, 0.98, 1) })
	return at(pos, size, count, color)
end

local p = SIM.addPlayer("Jogador", 1)
SIM.localPlayer = p
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
do -- no jogo quem liga os efeitos é o ClientController
	local fx = Instance.new("Folder")
	fx.Name = "LocalFx"
	fx.Parent = workspace
	require(Modules.Vfx).start(fx)
end
local ship = require(game:GetService("ServerScriptService").World.Boats.BoatFactory).build(BoatConfig.get("Navio"),
	CFrame.lookAt(K.Lair + V(92, 0, 62), K.Lair + V(140, 0, 190)), BoatConfig.Colors[1])
ship.Parent = boats
local chassis = ship.Chassis
local camera = workspace.CurrentCamera
local function look(eye, target)
	camera.CFrame = CFrame.lookAt(eye, target)
end
look(K.Lair + V(120, 40, 170), K.Lair)
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" or s.Name == "OceanClient" or s.Name == "BoatClient" or s.Name == "SeaLifeClient" or s.Name == "ReefClient" or s.Name == "KrakenClient" then
		SIM.runScript(s)
	end
end
SIM.frames(200)

local foam
task.spawn(function()
	foam = require(Modules.FoamTexture).get()
end)
while not foam do
	SIM.frames(10)
end

local function join(t, fmt)
	local out = {}
	for i, v in ipairs(t) do
		out[i] = string.format(fmt, v)
	end
	return "[" .. table.concat(out, ",") .. "]"
end
local function c3(c)
	return string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end
local function shipParts()
	local parts = {}
	for _, d in ipairs(ship:GetDescendants()) do
		if d:IsA("BasePart") and (d.Transparency or 0) < 1 then
			local weld = d:FindFirstChildOfClass("Weld")
			local cf = weld and weld.C0 or CFrame.new()
			table.insert(parts, string.format('{"b":1,"s":"%s","z":%s,"p":%s,"r":%s,"c":%s,"m":"%s","t":0}', if d.ClassName == "MeshPart" then "Mesh:Navio/" .. d.Name else "Block",
				join({ d.Size.X, d.Size.Y, d.Size.Z }, "%.3f"), join({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), join({ table.unpack(cf.r) }, "%.4f"), c3(d.Color), d.Material and d.Material.Name or "Plastic"))
		end
	end
	return parts
end
local function hex(content, alpha)
	local img, out = content.Object, {}
	for i = 0, buffer.len(img.pixels) - 1, 4 do
		table.insert(out, if alpha then string.format("%02x", buffer.readu8(img.pixels, i + 3)) else string.format("%02x%02x%02x", buffer.readu8(img.pixels, i), buffer.readu8(img.pixels, i + 1), buffer.readu8(img.pixels, i + 2)))
	end
	return table.concat(out)
end
local maps = string.format('"tint":"%s","relief":"%s","foam":"%s"', hex(SIM.lastMaps.ColorMap), hex(SIM.lastMaps.NormalMap), hex(foam, true))

-- filma `count` quadros (30 por segundo). `each(i)` mexe na câmera antes de cada quadro
local function film(name, count, options, each, real)
	local colorIds, colors, frames, axis = {}, {}, {}, nil
	local ids, movers = {}, {}
	table.clear(splashes)
	for i = 1, count do
		local eye, target = each(i)
		look(eye, target)
		SIM.frames(2)
		local m, o = SIM.lastMesh.batch, workspace.OceanSurface.Position
		local h, nx, nz, c, al = {}, {}, {}, {}, {}
		for j, q in ipairs(m.points) do
			h[j], nx[j], nz[j] = q.Y, m.normals[j].X, m.normals[j].Z
			local color = m.colors[j]
			if not colorIds[color] then
				table.insert(colors, c3(color))
				colorIds[color] = #colors - 1
			end
			c[j], al[j] = colorIds[color], m.alphas[j]
		end
		if not axis then
			axis = {}
			for j = 1, math.sqrt(#m.points) do
				axis[j] = m.points[j].X
			end
		end
		local moving = {}
		for _, root in ipairs({ workspace.SeaLife, workspace.KrakenFx, workspace:FindFirstChild("LocalFx") or Instance.new("Folder"), workspace:FindFirstChild("Mounts") or Instance.new("Folder"), workspace:FindFirstChild("Reef") }) do
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("BasePart") and (d.Transparency or 0) < 1 and (d.LocalTransparencyModifier or 0) < 0.6 and (d.Position - target).Magnitude < 400 then
					if not ids[d] then
						local shape = if meshOf[d] then meshOf[d][2] elseif string.match(d.Name, "^Energia%u") then "Sea:Energia/" .. string.sub(d.Name, 8) elseif string.match(d.Name, "^Lutas%u") then "Sea:Lutas/" .. string.sub(d.Name, 6) else d.Shape and d.Shape.Name or "Block"
						table.insert(movers, string.format('{"s":"%s","c":%s,"m":"%s","t":%.2f}', shape, c3(d.Color), d.Material.Name, d.Transparency or 0))
						ids[d] = #movers - 1
					end
					local cf = d.CFrame
					table.insert(moving, string.format("%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,", ids[d], d.Size.X, d.Size.Y, d.Size.Z, cf.p.X, cf.p.Y, cf.p.Z) .. join({ table.unpack(cf.r) }, "%.3f"):sub(2, -2))
				end
			end
		end
		local jets = {}
		for _, s in ipairs(if real then {} else splashes) do -- `real`: em vez da água aproximada, exporta as partículas do jogo
			table.insert(jets, string.format("[%.1f,%.1f,%.1f,%.1f,%d,%d,%d,%d]", s[1].X, s[1].Y, s[1].Z, s[2], s[3], s[4].R * 255, s[4].G * 255, s[4].B * 255))
		end
		table.clear(splashes)
		local cf = chassis.CFrame
		table.insert(frames, string.format('{"o":%s,"b":%s,"r":%s,"h":%s,"nx":%s,"nz":%s,"c":%s,"a":%s,"w":null,"m":[%s],"s":[%s],"cam":%s}', join({ o.X, o.Y, o.Z }, "%.1f"), join({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"),
			join({ table.unpack(cf.r) }, "%.4f"), join(h, "%.2f"), join(nx, "%.2f"), join(nz, "%.2f"), join(c, "%d"), join(al, "%.2f"), table.concat(moving, ","), table.concat(jets, ","), join({ eye.X, eye.Y, eye.Z, target.X, target.Y, target.Z }, "%.2f")))
	end
	local mood = Scenery.Moods.Mar
	local near = camera.CFrame.Position
	if options ~= "" then
		options ..= string.format('"bed":%.1f,"dark":%.2f,', SeaConfig.Bed, math.clamp((WATER - near.Y) / SeaConfig.Depth, 0, if PART == "nado" then 0.12 else 1))
	end
	local eye, cam = camera.CFrame, ""
	local vfx = if real then table.concat(SIM.exportFx({ workspace }), ",") else ""
	if real then
		local far2 = eye.Position + eye.LookVector * 60
		cam = string.format('"cam":{"p":%s,"l":%s,"f":60},', join({ eye.X, eye.Y, eye.Z }, "%.2f"), join({ far2.X, far2.Y, far2.Z }, "%.2f"))
	end
	print(string.format('SCENE %s {"player":{"p":[%.1f,%.1f,%.1f],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[%s],%s"waves":{"axis":%s,"colors":[%s],"tile":96,%s,"still":true,%s"movers":[%s],"frames":[%s]},"moods":[{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%.2f,%s}]}',
		name, near.X, WATER, near.Z, table.concat(if options == "" then shipParts() else {}, ","), vfx, cam, join(axis, "%.2f"), table.concat(colors, ","), maps, options, table.concat(movers, ","), table.concat(frames, ","), c3(mood.Haze), c3(mood.Decay), c3(mood.Shade), c3(mood.Tint), mood.Clock, SIM.cloudJson("Mar")))
end

--------------------------------------------------------------------------------
-- BICHOS MANSOS: a câmera chega perto de cada um
--------------------------------------------------------------------------------
local function center(kind) -- centro do bicho (ou do cardume) mais perto
	local sum, n = Vector3.zero, 0
	local first
	for _, d in ipairs(workspace.SeaLife:GetDescendants()) do
		if meshOf[d] and meshOf[d][1] == kind then
			first = first or d.Position
			if (d.Position - first).Magnitude < 45 then
				sum += d.Position
				n += 1
			end
		end
	end
	return n > 0 and sum / n or nil
end
local PART = PART or "bichos" -- make_preview roda as três partes ao mesmo tempo
local far = V(1700, WATER + 20, 900) -- mar aberto
local function visit(kind, name, offset, count, options, ready, face)
	local c = center(kind)
	for _ = 1, 1500 do
		if c and (not ready or ready(c)) then
			break
		end
		SIM.frames(1, 0.07)
		c = center(kind) or c
		if c then
			look(V(c.X, WATER + 20, c.Z) + offset, c)
		end
	end
	if not c then
		print("ERRO: sem " .. kind)
		return
	end
	film(name, count, options, function()
		c = center(kind) or c
		local base = V(c.X, WATER, c.Z)
		local eye = base + offset
		for _, d in ipairs(face and workspace.SeaLife:GetDescendants() or {}) do -- de frente para o bicho
			if meshOf[d] and meshOf[d][1] == kind and d.Name == face and (d.Position - c).Magnitude < 30 then
				local f = d.CFrame.LookVector
				eye = base + CFrame.Angles(0, math.atan2(-f.X, -f.Z), 0):VectorToWorldSpace(offset)
			end
		end
		if offset.Y > 0 then -- câmera sempre acima da onda
			eye += V(0, Waves.height(eye.X, eye.Z, workspace:GetServerTimeNow()) + Waves.height(c.X, c.Z, workspace:GetServerTimeNow()) * 0.5, 0)
		end
		return eye, c
	end)
end
local OPEN, UNDER = '"noboat":true,', '"noboat":true,"under":true,'
if PART == "nado" then -- natação livre: as poses, as bolhas e a barra de ar são as do jogo; a posição do corpo é fixa para a foto
	local Nado = require(Modules.Nado)
	local M = SIM.makeR6(1)
	M.Name = p.Name
	M.Parent = workspace
	p.Character = M
	p.CharacterAdded, p.CharacterRemoving = SIM.Signal(), SIM.Signal()
	M.Humanoid.WalkSpeed, M.Humanoid.MaxHealth, M.Humanoid.Health = 16, 100, 100
	for _, s in ipairs(GAME.client) do
		if s.Name == "NadoClient" or s.Name == "AnimacaoR6" then
			SIM.runScript(s)
		end
	end
	local show = folderOf("Mounts", workspace)
	local LOOK = { Torso = Color3.fromRGB(44, 49, 68), Head = Color3.fromRGB(234, 188, 152) }
	local LIMB = { ["Right Arm"] = { Color3.fromRGB(38, 42, 58), Color3.fromRGB(234, 188, 152) }, ["Left Arm"] = { Color3.fromRGB(38, 42, 58), Color3.fromRGB(234, 188, 152) }, ["Right Leg"] = { Color3.fromRGB(30, 32, 44), Color3.fromRGB(74, 80, 100) }, ["Left Leg"] = { Color3.fromRGB(30, 32, 44), Color3.fromRGB(74, 80, 100) } }
	local function put(shape, size, cf, color, material, clear)
		local q = Instance.new("Part")
		q.Name = shape
		meshOf[q] = { "Boneco", shape }
		q.Size, q.CFrame, q.Color, q.Material, q.Transparency = size, cf, color, material or Enum.Material.Fabric, clear or 0
		q.Parent = show
	end
	local function draw(eye)
		show:ClearAllChildren()
		local all, cfs = __MOCK_SOLVE(M)
		for _, d in ipairs(all) do
			local cf = cfs[d]
			if cf and LIMB[d.Name] then
				put("Rounded", V(1, 1.42, 1), cf * CFrame.new(0, 0.29, 0), LIMB[d.Name][1])
				put("Rounded", V(0.96, 0.64, 0.96), cf * CFrame.new(0, -0.68, 0), LIMB[d.Name][2])
			elseif cf and LOOK[d.Name] then
				put("Rounded", if d.Name == "Head" then V(1.2, 1.2, 1.2) else d.Size, cf, LOOK[d.Name])
				if d.Name == "Head" then -- cabelo simples (no jogo é o avatar da pessoa)
					put("Rounded", V(1.34, 0.55, 1.34), cf * CFrame.new(0, 0.45, 0.04), Color3.fromRGB(40, 28, 26))
					put("Rounded", V(1.34, 1, 0.45), cf * CFrame.new(0, 0.15, 0.5), Color3.fromRGB(40, 28, 26))
				end
			end
		end
		for _, b in ipairs(workspace.BolhasDoNado:GetChildren()) do
			if b.Transparency < 1 then
				put("Ball", b.Size, b.CFrame, b.Color, b.Material, b.Transparency)
			end
		end
		local gui = p.PlayerGui.BarraDeAr
		if gui.Enabled then -- no jogo é um desenho por cima da tela, ao lado da cabeça
			local head = cfs[M.Head].Position
			local at = CFrame.lookAt(head, eye) * CFrame.new(-3.6, -0.7, 0)
			at = CFrame.lookAt(at.Position:Lerp(eye, 0.6), eye) -- mais perto da câmera e menor: fica por cima, do mesmo tamanho na tela
			local air, k = p:GetAttribute("Ar"), 0.4 * (head - eye).Magnitude / 11
			put("Rounded", V(0.26, 1.9, 0.03) * k, at, Color3.fromRGB(12, 26, 44), Enum.Material.Neon)
			put("Rounded", V(0.16, 1.78 * air, 0.03) * k, at * CFrame.new(0, -0.89 * (1 - air) * k, -0.02), Nado.color(air), Enum.Material.Neon)
		end
	end
	local root, hum = M.HumanoidRootPart, M.Humanoid
	local states = setmetatable({}, { __mode = "k" })
	SIM.classMethods.Humanoid.ChangeState = function(self, s) states[self] = s end
	SIM.classMethods.Humanoid.GetState = function(self) return states[self] or Enum.HumanoidStateType.Freefall end
	local function shot(name, from, way, seconds, air, offset, aim, options)
		M:PivotTo(CFrame.new(from))
		root.AssemblyLinearVelocity = V(0, -20, 0)
		p:SetAttribute("Ar", air)
		local still = way.Magnitude == 0
		hum.MoveDirection = if still then V(0, 0, 0) else (way * V(1, 0, 1)).Unit
		local heading = if still then V(0, 0, -1) else way.Unit
		for _ = 1, math.floor(seconds * 30) do
			look(root.Position - heading * 12, root.Position)
			SIM.frames(2)
			local v = root.NadoImpulso.VectorVelocity
			root.AssemblyLinearVelocity = v
			M:PivotTo(CFrame.new(root.Position + v / 30) * root.NadoGiro.CFrame.Rotation)
		end
		local eye, target = root.Position + offset, root.Position + aim
		look(eye, target)
		SIM.frames(1)
		draw(eye)
		for _, d in ipairs(if workspace:FindFirstChild("Reef") then workspace.Reef:GetDescendants() else {}) do -- tira da frente a alga alta (só na foto)
			if d:IsA("BasePart") and ((d.Position - eye) * V(1, 0, 1)).Magnitude < 24 and d.Name ~= "Duna" and d.Size.Y > 6 then
				d.LocalTransparencyModifier = 1
			end
		end
		film(name, 1, options, function()
			return eye, target
		end)
	end
	local reef = V(far.X, SeaConfig.Bed + 26, far.Z)
	look(reef + V(30, 0, 30), reef)
	SIM.frames(60, 0.1)
	shot("nado_fundo", reef + V(0, 34, 26), V(0.25, -0.42, -1), 2.3, 0.72, V(-8, 3, -6), V(0.6, -0.4, 0), UNDER)
	shot("nado_lado", reef + V(-16, 22, 0), V(1, 0.05, 0), 1.75, 0.2, V(2.5, 1.5, -9), V(0.5, 0, 0), UNDER)
	shot("nado_boia", V(far.X, WATER - 1, far.Z), V(0, 0, 0), 5, 1, V(-6, 4, -8), V(0, 0.8, 0), OPEN)
end
if PART == "montaria" then
	for _, s in ipairs(GAME.client) do
		if s.Name == "MountClient" then
			SIM.runScript(s)
		end
	end
	local cfg = BoatConfig.find("MontariaBaleia")
	local spot = V(far.X, WATER, far.Z)
	local whale = require(game:GetService("ServerScriptService").World.Boats.BoatFactory).build(cfg, CFrame.new(spot), Color3.new(1, 1, 1))
	whale.Parent = boats
	look(spot + V(-40, 20, -30), spot)
	SIM.frames(120)
	-- quem monta: um boneco simples sentado na sela (no jogo é o avatar do jogador)
	local rider = {}
	local function limb(size, cf, color)
		local q = Instance.new("Part")
		q.Name = "Rider"
		q.Size = size
		q.Color = color
		q.Material = Enum.Material.SmoothPlastic
		q.Parent = workspace.Mounts
		table.insert(rider, { q, cf })
	end
	local SKIN, SHIRT, PANTS, HAIR = Color3.fromRGB(236, 188, 150), Color3.fromRGB(206, 58, 48), Color3.fromRGB(38, 42, 62), Color3.fromRGB(40, 28, 26)
	limb(V(2, 1.7, 1), CFrame.new(0, 1.2, 0), SHIRT)
	limb(V(2, 0.4, 1), CFrame.new(0, 0.25, 0), PANTS)
	limb(V(1.2, 1.2, 1.2), CFrame.new(0, 2.65, 0), SKIN)
	limb(V(1.36, 0.6, 1.36), CFrame.new(0, 3.12, 0.05), HAIR)
	limb(V(1.36, 0.7, 0.4), CFrame.new(0, 2.7, 0.55), HAIR)
	for side = -1, 1, 2 do
		local hip = CFrame.new(side * 0.55, 0.25, 0) * CFrame.Angles(0, -side * math.rad(24), 0)
		limb(V(0.95, 0.95, 1.5), hip * CFrame.new(0, 0, -0.75), PANTS)
		limb(V(0.9, 1.5, 0.9), hip * CFrame.new(0, -0.8, -1.3), PANTS)
		limb(V(0.95, 0.35, 1.2), hip * CFrame.new(0, -1.6, -1.45), HAIR)
		limb(V(0.9, 0.9, 1.9), CFrame.new(side * 1.4, 1.35, -0.75) * CFrame.Angles(math.rad(-14), side * math.rad(18), 0), SKIN)
	end
	local clock = 0
	local function pose(height, pitch, bank)
		clock += 1 / 30
		local at = spot + V(0, cfg.Float + height, -clock * 60)
		local flat = Waves.height(at.X, at.Z, workspace:GetServerTimeNow())
		local cf = CFrame.new(at + V(0, flat, 0)) * CFrame.Angles(pitch, 0, bank)
		whale.Chassis.CFrame = cf
		whale.Chassis.Anchored = false
		whale.Chassis.Position = cf.Position
		local seat = cf * CFrame.new(cfg.Seats[1].At - V(0, cfg.Float, 0)) * CFrame.new(0, 0.25, 0)
		for _, r in ipairs(rider) do
			r[1].CFrame = seat * r[2]
		end
		return cf.Position
	end
	-- o OceanClient assenta os cascos parados: aqui quem manda é a prévia
	whale:SetAttribute("Creature", "Baleia")
	whale.Parent = workspace.Boats
	local function shot(name, height, pitch, bank, eye, aim)
		for _ = 1, 40 do
			local at = pose(height, pitch, bank)
			look(at + eye, at + aim)
			SIM.frames(2)
		end
		film(name, 2, OPEN, function()
			local at = pose(height, pitch, bank)
			return at + eye, at + aim
		end)
	end
	shot("montaria_baleia", 0, 0.03, 0, V(33, 11, -36), V(0, 3, -6))
	shot("montaria_sela", 0, 0.03, 0, V(14, 12, -18), V(0, 5, -4))
	shot("montaria_salto", 22, 0.5, 0.1, V(50, -14, -30), V(0, 0, 0))
end
if PART == "novos" then -- golfinhos, cavalos-marinhos e tubarão-martelo
	look(far, far + V(1, 0, 0))
	SIM.frames(120, 0.1)
	-- segue um bicho só: `at` = câmera nas medidas do corpo dele (direita, cima, frente)
	local function star(kind, piece, ready)
		for _ = 1, 4000 do
			for _, home in ipairs(workspace.SeaLife:GetChildren()) do
				local body = home.Name == kind and home:FindFirstChild(piece)
				if body and (not ready or ready(body)) then
					return body
				end
			end
			local c = center(kind)
			if c then
				look(V(c.X - 40, WATER + 14, c.Z - 30), c)
			end
			SIM.frames(1, 0.05)
		end
		return nil
	end
	local function follow(name, body, at, options, lift)
		film(name, 2, options, function()
			local cf = body.CFrame
			local flat = CFrame.lookAt(cf.Position, cf.Position + cf.LookVector * V(1, 0, 1))
			return (flat * CFrame.new(at.X, at.Y, -at.Z)).Position, cf.Position + V(0, lift, 0)
		end)
	end
	local horse = star("CavaloMarinho", "Body")
	if horse then
		look(horse.Position + V(8, 2, 8), horse.Position)
		SIM.frames(90)
		follow("cavalo", horse, V(12, 2, 13), UNDER, 0)
	end
	local dolphin = star("Golfinho", "S3", function(body)
		return body.Position.Y > WATER + 6.5
	end)
	if dolphin then
		follow("golfinho", dolphin, V(-15, 1.5, 9), OPEN, 0)
	end
	local shark = Instance.new("Model")
	shark.Name = "Tubarao"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Transparency = 1
	root.Parent = shark
	shark.PrimaryPart = root
	shark:SetAttribute("EnemyId", "Tubarao")
	shark:SetAttribute("Alive", true)
	shark:SetAttribute("Skin", "TubaraoMartelo")
	shark.Parent = enemies
	local a = 0
	local function round()
		a += 0.0045
		root.CFrame = CFrame.new(far.X + math.cos(a) * 60, WATER - 16, far.Z + math.sin(a) * 60) * CFrame.Angles(0, -a + math.pi, 0)
		return root.Position
	end
	for _ = 1, 160 do
		local at = round()
		look(at + V(20, 5, 20), at)
		SIM.frames(1)
	end
	follow("martelo", star("TubaraoMartelo", "Body"), V(17, -7, 24), UNDER, 0)
end
if PART == "bichos" then
	look(far, far + V(1, 0, 0))
	SIM.frames(120, 0.1)
	visit("Palhaco", "peixes", V(-13, -11, 13), 2, UNDER)
	visit("Tartaruga", "tartaruga", V(-8, 6, -11), 4, OPEN, nil, "Body")
	visit("ArraiaManta", "manta", V(-24, -13, -40), 2, UNDER, function(c)
		return c.Y < WATER - 22
	end, "Body")
	do -- orca no alto do salto, vista de lado e com o sol nas costas da câmera
		local star
		for _ = 1, 4000 do
			local c = center("Orca")
			if c then
				look(V(c.X + 40, WATER + 20, c.Z + 40), c)
			end
			SIM.frames(1, 0.04)
			for _, home in ipairs(workspace.SeaLife:GetChildren()) do
				if home.Name == "Orca" and home.S3.Position.Y > WATER + 14 + Waves.height(home.S3.Position.X, home.S3.Position.Z, workspace:GetServerTimeNow()) then
					star = home.S3
				end
			end
			if star then
				break
			end
		end
		if star then
			local f = star.CFrame.RightVector * V(1, 0, 1)
			local out = f.Unit * (if f:Dot(V(240, 0, 120)) > 0 then 1 else -1)
			film("orca", 2, OPEN, function()
				local at = star.Position
				return V(at.X, WATER + 9, at.Z) + out * 40 + star.CFrame.LookVector * V(14, 0, 14), at - V(0, 6, 0)
			end)
		else
			print("ERRO: nenhuma orca saltou")
		end
	end
	visit("Polvo", "polvo", V(10, SeaConfig.Bed - WATER + 12, -27), 4, UNDER, nil, "Body")
	visit("Baleia", "baleia", V(-62, 14, 40), 24, OPEN, function(c)
		return c.Y > WATER + 16
	end)
	do -- o tombo: espera a água voar e segue mais 0,5 s
		local big, hit = SeaSplash.big, nil
		SeaSplash.big = function(pos, size, yaw, force)
			if force == 1 then
				hit = pos
			end
			return big(pos, size, yaw, force)
		end
		for _ = 1, 6000 do
			if hit then
				break
			end
			local c = center("Baleia")
			look(if c then V(c.X - 80, WATER + 30, c.Z + 60) else far, c or far + V(1, 0, 0))
			SIM.frames(1)
		end
		SeaSplash.big = big
		if hit then
			local eye, aim = hit + V(-96, 20, 78), hit + V(0, 24, 0)
			for i, wait in ipairs({ 18, 26, 50 }) do
				look(eye, aim)
				SIM.frames(wait)
				film("baleia_tombo" .. i, 2, OPEN, function()
					return eye, aim
				end, true)
			end
		else
			print("ERRO: a baleia não caiu")
		end
	end
	visit("Cirurgiao", "fundo", V(-24, -9, 22), 2, UNDER)
	do -- um recife visto de perto
		local eye = V(far.X + 60, SeaConfig.Bed + 20, far.Z + 40)
		look(eye, eye + V(-30, -8, -30))
		SIM.frames(60, 0.1)
		local best, count = nil, 0
		for _, home in ipairs(workspace.Reef:GetChildren()) do
			local dune = home:FindFirstChild("Duna")
			if dune and #home:GetChildren() > count then
				best, count = dune.Position, #home:GetChildren()
			end
		end
		film("recife_longe", 2, UNDER, function()
			return V(eye.X, SeaConfig.Bed + 34, eye.Z), V(eye.X - 100, SeaConfig.Bed + 4, eye.Z - 90)
		end)
		look(eye, eye + V(-30, -8, -30))
		SIM.frames(60, 0.1)
		film("recife", 2, UNDER, function()
			return V(best.X - 34, SeaConfig.Bed + 11, best.Z + 40), V(best.X + 4, SeaConfig.Bed + 9, best.Z - 4)
		end)
	end
end

--------------------------------------------------------------------------------
-- TUBARÃO no bote
--------------------------------------------------------------------------------
local function beast(id, cf)
	local m = Instance.new("Model")
	m.Name = id
	local r = Instance.new("Part")
	r.Name = "HumanoidRootPart"
	r.Transparency = 1
	r.CFrame = cf
	r.Parent = m
	m.PrimaryPart = r
	m:SetAttribute("EnemyId", id)
	m:SetAttribute("Alive", true)
	m.Parent = enemies
	return m
end
if PART == "ataque" then
	local spot = far + V(150, -22, 80)
	local shark = beast("Tubarao", CFrame.lookAt(spot, spot + V(-1, 0, 0.35)))
	shark:SetAttribute("Bites", 0)
	shark:SetAttribute("Chase", true)
	shark:SetAttribute("Skin", "TubaraoBranco")
	look(spot + V(-24, 9, 17), spot)
	SIM.frames(12, 0.1)
	do -- o aviso: faixa vermelha na água antes do bote
		local from, goal = V(spot.X, WATER, spot.Z), V(spot.X - 58, WATER, spot.Z + 20)
		shark:SetAttribute("Bites", 1)
		effect:FireAllClients(nil, "", "SharkCharge", goal, V(from.X, 15, from.Z))
		SIM.frames(40)
		film("tubarao_aviso", 1, OPEN, function()
			return V(spot.X - 40, WATER + 26, spot.Z - 46), V(spot.X - 26, WATER + 2, spot.Z + 9)
		end)
		SIM.frames(160)
		shark:SetAttribute("Bites", 2)
		SIM.frames(58)
	end
	film("tubarao", 11, OPEN, function()
		local eye = spot + V(-27, 0, 21)
		return V(eye.X, WATER + 7 + Waves.height(eye.X, eye.Z, workspace:GetServerTimeNow()), eye.Z), V(spot.X - 4, WATER + 3 + Waves.height(spot.X, spot.Z, workspace:GetServerTimeNow()), spot.Z)
	end)
	shark:Destroy()
end

--------------------------------------------------------------------------------
-- KRAKEN: emerge, bate com o tentáculo e ruge
--------------------------------------------------------------------------------
if PART ~= "bichos" then
	local kraken = beast("BossKraken", CFrame.new(K.Lair))
	kraken:SetAttribute("Risen", 0)
	kraken:SetAttribute("Life", 1)
	local eye0, aim = K.Lair + V(196, 44, 40), K.Lair + V(30, 28, 14)
	look(eye0, aim)
	SIM.frames(12, 0.1)
	kraken:SetAttribute("Risen", workspace:GetServerTimeNow())
	local function fire(kind, pos, extra)
		effect:FireAllClients(nil, "", kind, pos, extra)
	end
	local target = K.Lair + V(82, 0, 58)
	local function shot(i)
		if i == 125 then
			fire("KrakenSlam", K.Lair + V(98, 0, -30), V(1, K.Slam.Radius, K.Slam.Warning))
		elseif i == 200 then
			fire("KrakenInk", target, V(1, K.Ink.Radius, K.Ink.Warning))
		end
		local a = i / 270 * 0.35
		local rel = eye0 - K.Lair
		return K.Lair + V(rel.X * math.cos(a) - rel.Z * math.sin(a), rel.Y, rel.X * math.sin(a) + rel.Z * math.cos(a)), aim
	end
	if PART == "kraken" then -- o rosto e um instante de cada golpe
		local L = K.Lair
		local function still(name, eye, target)
			film(name, 1, "", function()
				return eye, target
			end, true)
		end
		ship:PivotTo(CFrame.lookAt(L + V(-74, 0, 104), L + V(-190, 0, 20)))
		local spot = L + V(6, 0, 96)
		look(L + V(6, 30, 120), L + V(0, 44, 0))
		SIM.frames(620)
		still("kr_pisca", L + V(4, 34, 104), L + V(0, 42, 0))
		SIM.frames(45)
		still("kr_rosto", L + V(4, 34, 104), L + V(0, 42, 0))
		still("kr_longe", L + V(70, 34, 200), L + V(0, 42, 0))
		fire("KrakenSlam", L + V(56, 0, 74), V(1, K.Slam.Radius, K.Slam.Warning))
		SIM.frames(math.floor(K.Slam.Warning * 0.8 * 60))
		print("LINHA malhas " .. tostring(require(Modules.VfxMalha).ready()))
		still("kr_golpe1", L + V(10, 40, 190), L + V(20, 40, 0))
		SIM.frames(math.floor(K.Slam.Warning * 0.2 * 60) + 16)
		still("kr_golpe2", L + V(10, 40, 190), L + V(20, 34, 0))
		SIM.frames(150)
		fire("KrakenSweep", L, V(math.pi, 1, K.Sweep.Warning))
		SIM.frames(math.floor(K.Sweep.Warning * 0.8 * 60))
		still("kr_varre1", L + V(30, 70, 200), L + V(0, 26, 20))
		SIM.frames(math.floor((K.Sweep.Warning * 0.2 + K.Sweep.Time * 0.5) * 60))
		still("kr_varre2", L + V(30, 70, 200), L + V(0, 26, 20))
		SIM.frames(170)
		for i = 1, 3 do
			fire("KrakenInk", L + V(-40 + i * 24, 0, 100 + i * 8), V(i, K.Ink.Radius, K.Ink.Warning + (i - 1) * K.Ink.Gap))
		end
		SIM.frames(math.floor((K.Ink.Warning - K.Ink.Flight + 0.16) * 60))
		still("kr_tinta1", L + V(60, 34, 150), L + V(0, 36, 20))
		SIM.frames(64)
		still("kr_tinta2", L + V(60, 44, 190), L + V(0, 26, 40))
		SIM.frames(400)
		fire("KrakenGulp", L, V(K.Gulp.Reach, K.Gulp.Radius, K.Gulp.Warning))
		SIM.frames(math.floor(K.Gulp.Warning * 0.7 * 60))
		still("kr_puxa1", L + V(40, 66, 190), L + V(0, 26, 0))
		still("kr_puxa2", L + V(20, 24, 100), L + V(0, 36, 0))
		SIM.frames(math.floor(K.Gulp.Warning * 0.3 * 60) + 16)
		still("kr_morde", L + V(40, 46, 190), L + V(0, 30, 0))
		SIM.frames(200)
		fire("KrakenRoar", L, V(K.Roar.Radius, K.Roar.Push, K.Roar.Warning))
		SIM.frames(math.floor(K.Roar.Warning * 60) + 14)
		still("kr_ruge", L + V(34, 30, 130), L + V(0, 40, 0))
	elseif PART == "video" then
		film("kraken", 270, "", shot)
	else
		SIM.frames(90, 0.05)
		fire("KrakenSlam", K.Lair + V(98, 0, -30), V(1, K.Slam.Radius, K.Slam.Warning))
		SIM.frames(math.floor(K.Slam.Warning * 0.72 * 60))
		film("kraken_foto", 1, "", function()
			return eye0, aim
		end)
		film("kraken_golpe", 21, "", function()
			return K.Lair + V(176, 40, 14), K.Lair + V(30, 26, 0)
		end)
	end
end
for _, e in ipairs({ SIM.errors[1], SIM.errors[2] }) do
	print("ERRO: " .. e)
end
