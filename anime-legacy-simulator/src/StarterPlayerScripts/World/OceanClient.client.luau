--!strict
--!optimize 2
-- OceanClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > OceanClient
-- Mar com ondas 3D em volta da câmera: uma malha que sobe e desce (conta do SeaWaves), espuma nas cristas e na
-- arrebentação, borrifo e barcos parados balançando. Placas iguais continuam o mar até o horizonte: uma cor só. São duas camadas da mesma malha: água com relevo fino (imagem feita
-- aqui mesmo, por conta) e, por cima, a cor das cristas e a espuma. Sem permissão de malhas, usa a água do Roblox com ondas mais fortes.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaContact = require(Modules:WaitForChild("SeaContact"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SandConfig = require(Modules:WaitForChild("SandConfig"))
local FoamTexture = require(Modules:WaitForChild("FoamTexture"))
local Visao = require(Modules:WaitForChild("Visao"))

local player = Players.LocalPlayer
local WATER = SeaConfig.Water
local WAVES = SeaWaves.List
local rgb = Color3.fromRGB

--------------------------------------------------------------------------------
-- GRADE: quadrados pequenos perto da câmera e grandes longe
--------------------------------------------------------------------------------
local CELL, NEAR_CELLS, FAR_CELLS, GROW = 8, 14, 22, 1.122
local BOX = 30 -- metade da altura da caixa da malha (cabe a onda da tempestade)
local axis: { number } = { 0 }
local spacing: { number } = { CELL }
do
	local at, step = 0, CELL
	for i = 1, NEAR_CELLS + FAR_CELLS do
		if i > NEAR_CELLS then
			step *= GROW
		end
		at += step
		table.insert(axis, at)
		table.insert(spacing, step)
		table.insert(axis, 1, -at)
		table.insert(spacing, 1, step)
	end
end
local SIDE = #axis
local COUNT = SIDE * SIDE
local REACH = axis[SIDE]

-- onda curta não cabe em quadrado grande: some aos poucos com a distância (em cada eixo)
local detail: { { number } } = {}
for w, wave in ipairs(WAVES) do
	detail[w] = {}
	for i = 1, SIDE do
		detail[w][i] = math.clamp((wave.Length / spacing[i] - 2.5) / 2.5, 0, 1)
	end
end
-- no fim da malha as ondas baixam até encontrar a água do Terrain
local edge: { number } = {}
for i = 1, SIDE do
	edge[i] = math.clamp((REACH - math.abs(axis[i])) / (REACH * 0.3), 0, 1)
end

-- a mesma malha em passos iguais, para o SeaWaves saber a altura da água que está na tela
local screen: SeaWaves.Screen = { X = 0, Z = 0, Reach = REACH, Step = CELL, Count = math.ceil(2 * REACH / CELL) + 2, Fade = {}, Edge = {} }
do
	local i = 1
	for b = 1, screen.Count do
		local at = math.min((b - 1) * CELL - REACH, REACH)
		while i < SIDE - 1 and axis[i + 1] < at do
			i += 1
		end
		local k = (at - axis[i]) / (axis[i + 1] - axis[i])
		screen.Edge[b] = edge[i] + (edge[i + 1] - edge[i]) * k
		for w in ipairs(WAVES) do
			screen.Fade[w] = screen.Fade[w] or {}
			screen.Fade[w][b] = detail[w][i] + (detail[w][i + 1] - detail[w][i]) * k
		end
	end
end

-- cores prontas: do vale escuro à crista clara, e da água à espuma
local TONES, FOAMS = 14, 8
local SHALLOW = SandConfig.Shallow
local DEEP, MID, CREST, FOAM = SeaConfig.Deep, SeaConfig.Mid, rgb(22, 68, 114), rgb(232, 244, 252)
local palette: { Color3 } = {}
local paletteAlpha: { number } = {} -- com relevo fino, a camada de cima só desenha a espuma
for t = 0, TONES - 1 do
	local k = t / (TONES - 1)
	local water = if k < 0.5 then DEEP:Lerp(MID, k * 2) else MID:Lerp(CREST, (k - 0.5) * 2)
	for f = 0, FOAMS - 1 do
		local foam = f / (FOAMS - 1)
		palette[t * FOAMS + f + 1] = water:Lerp(FOAM, foam)
		paletteAlpha[t * FOAMS + f + 1] = foam
	end
end

--------------------------------------------------------------------------------
-- MALHA
--------------------------------------------------------------------------------
local points: { Vector3 }, normals: { Vector3 }, colors: { Color3 } = table.create(COUNT), table.create(COUNT), table.create(COUNT)
local pointIds: { number }, normalIds: { number }, colorIds: { number } = table.create(COUNT), table.create(COUNT), table.create(COUNT)
local alphas: { number } = table.create(COUNT, 1)
local mesh: any = nil
local surface: MeshPart? = nil -- água
local cover: MeshPart? = nil -- cristas e espuma (só existe com o relevo fino)

-- RELEVO FINO: marolas em uma imagem que se repete a cada TILE studs sem emenda (números de onda inteiros)
local TILE = CELL * 12
local PIXELS = 512
local function rippleImages(): (Content, Content, Content)
	local size = Vector2.new(PIXELS, PIXELS)
	local random = Random.new(7)
	local turn = 2 * math.pi / PIXELS
	local waves = {}
	for i = 1, 30 do
		local n = 2 + i * i * 0.055 + i * 0.6 -- quantas ondinhas cabem na imagem
		local a = math.rad(24 + random:NextNumber(-80, 80))
		local x, z = math.round(math.cos(a) * n), math.round(math.sin(a) * n)
		if x == 0 and z == 0 then
			x = 1
		end
		local len = math.sqrt(x * x + z * z)
		local gain = 0.55 / n ^ 0.45
		-- seno e cosseno de cada coluna prontos: a conta por ponto vira só soma e multiplicação
		local s, c = table.create(PIXELS, 0), table.create(PIXELS, 0)
		local phase = random:NextNumber(0, 6.28)
		for p = 1, PIXELS do
			local t = (p - 1) * x * turn + phase
			s[p], c[p] = math.sin(t), math.cos(t)
		end
		waves[i] = { z = z, s = s, c = c, gain = gain, gx = gain * x / len, gz = gain * z / len }
	end
	local relief, tint = buffer.create(PIXELS * PIXELS * 4), buffer.create(PIXELS * PIXELS * 4)
	local height, slopeX, slopeZ = table.create(PIXELS, 0), table.create(PIXELS, 0), table.create(PIXELS, 0)
	for z = 0, PIXELS - 1 do
		for x = 1, PIXELS do
			height[x], slopeX[x], slopeZ[x] = 0, 0, 0
		end
		for _, r in ipairs(waves) do
			local sz, cz = math.sin(z * r.z * turn), math.cos(z * r.z * turn)
			local s, c, gain, gx, gz = r.s, r.c, r.gain, r.gx, r.gz
			for x = 1, PIXELS do
				local up = 0.5 + 0.5 * (s[x] * cz + c[x] * sz)
				local d = up * (c[x] * cz - s[x] * sz)
				height[x] += gain * up * up
				slopeX[x] += gx * d
				slopeZ[x] += gz * d
			end
		end
		for x = 1, PIXELS do
			local at = (z * PIXELS + x - 1) * 4
			local n = Vector3.new(-slopeX[x], slopeZ[x], 2.3).Unit -- verde aponta para o topo da imagem (-Z)
			buffer.writeu8(relief, at, (n.X * 0.5 + 0.5) * 255 // 1)
			buffer.writeu8(relief, at + 1, (n.Y * 0.5 + 0.5) * 255 // 1)
			buffer.writeu8(relief, at + 2, (n.Z * 0.5 + 0.5) * 255 // 1)
			buffer.writeu8(relief, at + 3, 255)
			local c = DEEP:Lerp(MID, math.clamp(height[x] * 0.42 - 0.45, 0, 1))
			buffer.writeu8(tint, at, c.R * 255 // 1)
			buffer.writeu8(tint, at + 1, c.G * 255 // 1)
			buffer.writeu8(tint, at + 2, c.B * 255 // 1)
			buffer.writeu8(tint, at + 3, 255)
		end
		if z % 6 == 0 then
			task.wait()
		end
	end
	local smooth = buffer.create(16 * 16 * 4)
	buffer.fill(smooth, 0, 30) -- pouca aspereza: água brilha
	local function image(pixels: buffer, s: Vector2): Content
		local img = AssetService:CreateEditableImage({ Size = s })
		if not img then
			error("sem memória para a imagem do mar")
		end
		img:WritePixelsBuffer(Vector2.zero, s, pixels)
		return Content.fromObject(img)
	end
	return image(tint, size), image(relief, size), image(smooth, Vector2.new(16, 16))
end

-- MAR LONGE: oito placas com a mesma água em volta da malha. Sem elas apareceria um quadrado de outra cor no horizonte.
local FAR_AT, FAR_SIZE = TILE * 20, 2048
local plates: { { part: MeshPart, x: number, z: number } } = {}
local function farSea(look: SurfaceAppearance)
	local plate: any = AssetService:CreateEditableMesh()
	if not plate then
		return
	end
	local up, n = plate:AddNormal(Vector3.yAxis), 8
	local ids, uvs = {}, {}
	for k = 0, n do
		for i = 0, n do
			local x, z = (i / n - 0.5) * FAR_SIZE, (k / n - 0.5) * FAR_SIZE
			-- dois cantos escondidos embaixo dão espessura à caixa da placa
			table.insert(ids, plate:AddVertex(Vector3.new(x, if i == 0 and k == 0 then -1 else 0, z)))
			table.insert(uvs, plate:AddUV(Vector2.new(x / TILE, z / TILE)))
		end
	end
	for k = 0, n - 1 do
		for i = 0, n - 1 do
			local a = k * (n + 1) + i + 1
			for _, t in ipairs({ { a, a + n + 1, a + 1 }, { a + 1, a + n + 1, a + n + 2 } }) do
				local id = plate:AddTriangle(ids[t[1]], ids[t[2]], ids[t[3]])
				plate:SetFaceNormals(id, { up, up, up })
				plate:SetFaceUVs(id, { uvs[t[1]], uvs[t[2]], uvs[t[3]] })
			end
		end
	end
	local first = AssetService:CreateMeshPartAsync(Content.fromObject(plate), { CollisionFidelity = Enum.CollisionFidelity.Box })
	first.Name = "OceanFar"
	first.Material = Enum.Material.SmoothPlastic
	first.Reflectance = 0.06
	first.Anchored, first.CastShadow = true, false
	first.CanCollide, first.CanTouch, first.CanQuery = false, false, false
	look:Clone().Parent = first
	for x = -1, 1 do
		for z = -1, 1 do
			if x ~= 0 or z ~= 0 then
				table.insert(plates, { part = first:Clone(), x = x * FAR_AT, z = z * FAR_AT })
			end
		end
	end
end

local function build()
	local uvIds: { number } = table.create(COUNT)
	mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("o Roblox não liberou a criação de malhas")
	end
	for k = 1, SIDE do
		for i = 1, SIDE do
			local n = (k - 1) * SIDE + i
			-- a borda fica no fundo da caixa e o meio no topo: assim a caixa nasce centrada e cabe qualquer onda
			points[n] = Vector3.new(axis[i], if i == 1 or k == 1 or i == SIDE or k == SIDE then -BOX elseif n == (COUNT + 1) / 2 then BOX else 0, axis[k])
			normals[n] = Vector3.yAxis
			colors[n] = palette[1]
			pointIds[n], normalIds[n], colorIds[n] = mesh:AddVertex(points[n]), mesh:AddNormal(normals[n]), mesh:AddColor(colors[n], 1)
			uvIds[n] = mesh:AddUV(Vector2.new(axis[i] / TILE, axis[k] / TILE))
		end
		if k % 12 == 0 then
			task.wait()
		end
	end
	local function face(a: number, b: number, c: number)
		local id = mesh:AddTriangle(pointIds[a], pointIds[b], pointIds[c])
		mesh:SetFaceNormals(id, { normalIds[a], normalIds[b], normalIds[c] })
		mesh:SetFaceColors(id, { colorIds[a], colorIds[b], colorIds[c] })
		mesh:SetFaceUVs(id, { uvIds[a], uvIds[b], uvIds[c] })
	end
	for k = 1, SIDE - 1 do
		for i = 1, SIDE - 1 do
			local a = (k - 1) * SIDE + i
			local b, c, d = a + 1, a + SIDE, a + SIDE + 1
			if (i + k) % 2 == 0 then -- diagonais alternadas: a onda não fica com "dentes" para um lado só
				face(a, c, d)
				face(a, d, b)
			else
				face(a, c, b)
				face(b, c, d)
			end
		end
		if k % 8 == 0 then
			task.wait()
		end
	end
	local function layer(name: string): MeshPart
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		if not part then
			error("o Roblox não criou a MeshPart")
		end
		part.Name = name
		part.Size = Vector3.new(REACH * 2, BOX * 2, REACH * 2)
		part.Color = Color3.new(1, 1, 1)
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0.06
		part.Anchored, part.CastShadow = true, false
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		return part
	end
	local water = layer("OceanSurface")
	-- a SurfaceAppearance não usa as cores dos vértices; por isso a espuma vai em outra camada
	local rich, problem = pcall(function()
		local color, relief, rough = rippleImages()
		local look = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = color, NormalMap = relief, RoughnessMap = rough })
		local top = layer("OceanFoam")
		top.Transparency = 0.02 -- liga a mistura suave da transparência dos vértices
		top.Reflectance = 0
		look.Parent = water
		top.TextureContent = FoamTexture.get()
		-- esta camada só tem espuma: a cor é sempre a mesma e o que muda é a transparência
		for i = 1, COUNT do
			colors[i] = FOAM
		end
		mesh:BatchSetValues(colorIds, colors)
		cover = top
		farSea(look)
	end)
	if not rich then
		warn("Mar sem relevo fino: " .. tostring(problem))
	end
	surface = water
end

--------------------------------------------------------------------------------
-- CONTA DAS ONDAS: dividida em fatias, uma por quadro; no fim a malha inteira muda de uma vez
--------------------------------------------------------------------------------
local strength: { number } = table.create(COUNT, 0)
local coast: { number } = table.create(COUNT, 1e3) -- studs até a beira da ilha mais próxima (arrebentação)
local shallow: { number } = table.create(COUNT, 0) -- quanto a água é rasa ali (turquesa), 0 a SandConfig.ShallowAlpha
local shallowNear = false
local seaAround = false -- há ondas perto da câmera?
local originX, originZ = 0, 0
local knownX, knownZ = math.huge, math.huge -- onde a força das ondas foi calculada
local sinX: { { number } }, cosX: { { number } } = {}, {}
for w = 1, #WAVES do
	sinX[w], cosX[w] = table.create(SIDE, 0), table.create(SIDE, 0)
end
local calm = SeaWaves.Calm -- nadando: a água acalma em volta do jogador, para não cobrir a tela

local whole = 2 -- quantas voltas ainda contam todos os pontos
local function moveTo(x: number, z: number)
	knownX, knownZ = x, z
	whole = math.max(whole, 1)
	local near = SeaWaves.zonesNear(x, z, REACH)
	local shores = SeaTerrain.shoresNear(x, z, REACH)
	seaAround = false
	local before = shallowNear
	shallowNear = false
	for k = 1, SIDE do
		for i = 1, SIDE do
			local s = SeaWaves.strength(x + axis[i], z + axis[k], near)
			strength[(k - 1) * SIDE + i] = s
			coast[(k - 1) * SIDE + i] = if s < 0.5 and #shores > 0 then SeaTerrain.coastDistance(x + axis[i], z + axis[k], shores) else 1e3
			seaAround = seaAround or s > 0.02
			local n = (k - 1) * SIDE + i
			local near2 = math.clamp(1 - math.max(coast[n], 0) / SandConfig.ShallowReach, 0, 1)
			shallow[n] = if coast[n] < 1e3 and #shores > 0 then near2 * near2 * (3 - 2 * near2) * SandConfig.ShallowAlpha else 0
			shallowNear = shallowNear or shallow[n] > 0
		end
	end
	if before and not shallowNear and cover then -- saiu da costa: a camada volta a ser só espuma
		for n = 1, COUNT do
			colors[n] = FOAM
		end
		mesh:BatchSetValues(colorIds, colors)
	end
end

-- O que está atrás da câmera não é contado: o ponto guarda a última altura e volta a andar bem antes de entrar na tela (35 graus de
-- folga). O miolo da malha, em volta de quem joga, é sempre contado, e depois de um pulo da malha conta-se tudo.
local CORE = NEAR_CELLS * CELL + CELL
local BLIND = 0.6
local sideA, sideB, slack = table.create(SIDE, 0), table.create(SIDE, 0), table.create(SIDE, 0)
local rowA, rowB = table.create(SIDE, 0), table.create(SIDE, 0)
local culling = false
local function aim()
	local camera = workspace.CurrentCamera
	culling = false
	if whole > 0 or not camera then
		whole -= 1
		return
	end
	Visao.look(camera, BLIND)
	local a, b, eye = Visao.sides()
	if not a or not b or not eye then
		return
	end
	culling = true
	local ha, hb = a.Y * (WATER - eye.Y), b.Y * (WATER - eye.Y)
	for i = 1, SIDE do
		local x, z = originX + axis[i] - eye.X, originZ + axis[i] - eye.Z
		sideA[i], sideB[i] = a.X * x, b.X * x
		rowA[i], rowB[i] = a.Z * z + ha, b.Z * z + hb
		slack[i] = 30 + 2 * math.abs(axis[math.min(SIDE, i + 1)] - axis[math.max(1, i - 1)]) -- altura da onda e quadrados vizinhos
	end
end

local frameTime = 0
local function begin(now: number)
	frameTime = now
	aim()
	for w, wave in ipairs(WAVES) do
		local s, c = sinX[w], cosX[w]
		for i = 1, SIDE do
			local a = wave.X * (originX + axis[i])
			s[i], c[i] = math.sin(a), math.cos(a)
		end
	end
end

local waveCount = #WAVES
local rowSin, rowCos, rowGain = table.create(waveCount, 0), table.create(waveCount, 0), table.create(waveCount, 0)
local function compute(first: number, last: number)
	local swell = SeaWaves.Max
	local storm = SeaWaves.power(frameTime)
	local rise = SeaWaves.Rise
	for k = first, last do
		local z = originZ + axis[k]
		local edgeK = edge[k]
		local far, ra, rb = culling and math.abs(axis[k]) > CORE, rowA[k], rowB[k]
		for w, wave in ipairs(WAVES) do
			local a = wave.Z * z - wave.Speed * frameTime
			rowSin[w], rowCos[w], rowGain[w] = math.sin(a), math.cos(a), wave.Height * detail[w][k]
		end
		for i = 2, SIDE - 1 do
			if culling and (far or math.abs(axis[i]) > CORE) then
				local room = math.max(slack[i], slack[k])
				if sideA[i] + ra > room or sideB[i] + rb > room then
					continue
				end
			end
			local n = (k - 1) * SIDE + i
			local shore = coast[n]
			if shore < -60 then -- debaixo da ilha: ninguém vê
				points[n] = Vector3.new(axis[i], -3, axis[k])
				normals[n] = Vector3.yAxis
				alphas[n] = 0
				continue
			end
			local power = math.max(strength[n] * storm, 0.05) -- perto do cais sobra uma marola
			local x = originX + axis[i]
			local h, dx, dz = 0, 0, 0
			for w = 1, waveCount do
				local sx, cx, sz, cz = sinX[w][i], cosX[w][i], rowSin[w], rowCos[w]
				local wave = WAVES[w]
				local s = 0.5 + 0.5 * (sx * cz + cx * sz)
				local gain = rowGain[w] * detail[w][i]
				h += gain * s * s
				local d = gain * s * (cx * cz - sx * sz) -- derivada de s² é s·cos(fase)
				dx += d * wave.X
				dz += d * wave.Z
			end
			local all = power * edge[i] * edgeK
			if calm.Amount > 0 then
				all *= SeaWaves.calmAt(x, z)
			end
			-- marola fina: só na luz (normal), sem mexer na altura
			local ripple = math.sin(x * 0.17 + z * 0.05 - frameTime * 2.3) * 0.045
			local ripple2 = math.sin(z * 0.15 - x * 0.07 - frameTime * 1.9) * 0.045
			points[n] = Vector3.new(axis[i], rise + h * all, axis[k])
			normals[n] = Vector3.new(-dx * all * 1.35 + ripple, 1, -dz * all * 1.35 + ripple2).Unit
			-- espuma: em cima das cristas altas, quebrada em manchas que andam devagar
			local tall = h * all / swell
			local patch = 0.5 + 0.27 * math.sin(x * 0.061 + z * 0.023 + frameTime * 0.21) + 0.23 * math.sin(z * 0.083 - x * 0.037 - frameTime * 0.17)
			local foam = math.clamp((tall - 0.74 + 0.34 * patch) * 2.6, 0, 1)
			if shore < 46 then -- arrebentação: faixas de espuma que correm para a praia
				local run = 0.5 + 0.5 * math.sin(shore * 0.2 + frameTime * 1.05 + 1.4 * math.sin(x * 0.045 + z * 0.038))
				foam = math.max(foam, run * run * math.clamp((46 - shore) / 40, 0, 1) * 0.95, math.clamp(1 - math.abs(shore - 1) / 9, 0, 1) * 0.9)
			end
			local tone = math.clamp(tall * 1.25, 0, 1)
			local pick = (tone * (TONES - 1) + 0.5) // 1 * FOAMS + (foam * (FOAMS - 1) + 0.5) // 1 + 1
			if not cover then
				colors[n] = palette[pick]
			end
			alphas[n] = paletteAlpha[pick]
			local turquoise = shallow[n]
			if turquoise > 0 then -- raso: turquesa por baixo da espuma
				local white = paletteAlpha[pick]
				if cover then
					colors[n] = SHALLOW:Lerp(FOAM, white)
					alphas[n] = math.max(white, turquoise)
				else
					colors[n] = palette[pick]:Lerp(SHALLOW, turquoise * (1 - white))
				end
			end
		end
	end
end

-- a água se afasta de cascos e bichos que cortam a superfície e sobe um pouco na frente de quem vai depressa
local NEAR = NEAR_CELLS * CELL -- só onde os quadrados são pequenos
local MIDDLE = (SIDE + 1) / 2
local function makeRoom()
	for _, b in pairs(SeaWaves.Bodies) do
		local x, z = b.X - originX, b.Z - originZ
		local reach = b.Length * 0.75 + CELL
		if math.abs(x) + reach < NEAR and math.abs(z) + reach < NEAR then
			for k = (z - reach) // CELL + MIDDLE, (z + reach) // CELL + 1 + MIDDLE do
				for i = (x - reach) // CELL + MIDDLE, (x + reach) // CELL + 1 + MIDDLE do
					local n = (k - 1) * SIDE + i
					local dx, dz = axis[i] - x, axis[k] - z
					local along, across = (dx * b.LookX + dz * b.LookZ) / (b.Length * 0.5 + 3), (dx * b.LookZ - dz * b.LookX) / (b.Width * 0.5 + 4)
					local inside = 1 - along * along - across * across
					local front = math.exp(-((along - 1.05) ^ 2) * 7 - across * across * 0.9)
					points[n] += Vector3.new(0, 1.5 * b.Bow * front - b.Depth * math.clamp(inside * 1.6, 0, 1), 0)
					alphas[n] = math.max(alphas[n], 0.75 * b.Bow * math.max(front, math.exp(-inside * inside * 5)))
				end
			end
		end
	end
end

local function commit()
	makeRoom()
	screen.X, screen.Z = originX, originZ
	SeaWaves.Screen = screen
	mesh:BatchSetValues(pointIds, points)
	mesh:BatchSetValues(normalIds, normals)
	if not cover then
		mesh:BatchSetValues(colorIds, colors)
	end
	if surface then
		surface.CFrame = CFrame.new(originX, WATER, originZ)
		surface.Parent = workspace
	end
	if cover then
		if shallowNear then
			mesh:BatchSetValues(colorIds, colors)
		end
		mesh:BatchSetValues(colorIds, alphas)
		cover.CFrame = CFrame.new(originX, WATER + 0.06, originZ)
		cover.Parent = workspace
	end
	for _, plate in ipairs(plates) do
		plate.part.CFrame = CFrame.new(originX + plate.x, WATER + SeaWaves.Rise - 0.55, originZ + plate.z)
		plate.part.Parent = workspace
	end
end

--------------------------------------------------------------------------------
-- BORRIFO nas cristas e água jogada pelos barcos (o rastro em V é do WakeClient)
--------------------------------------------------------------------------------
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- já vem no Roblox
local function emitter(parent: Instance, name: string, size: number, life: number, alpha: number, speed: NumberRange, fall: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SMOKE
	e.Color = ColorSequence.new(rgb(244, 251, 255))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, alpha), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = speed
	e.SpreadAngle = Vector2.new(28, 28)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Acceleration = Vector3.new(0, -fall, 0)
	e.LightInfluence = 1
	e.Rate = 0
	e.Parent = parent
	return e
end

local spray: { { part: BasePart, emitter: ParticleEmitter } } = {}
local function makeSpray()
	for i = 1, 6 do
		local p = Instance.new("Part")
		p.Name = "CrestSpray"
		p.Size = Vector3.new(14, 0.5, 5)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Parent = workspace
		spray[i] = { part = p, emitter = emitter(p, "Spray", 7, 1.3, 0.55, NumberRange.new(6, 13), 14) }
	end
end
local random = Random.new()
local nextSpray = 1
local function sprayCrest(camera: Vector3)
	-- sorteia pontos perto da câmera e borrifa onde a onda está no alto
	for _ = 1, 5 do
		local a, d = random:NextNumber(0, 2 * math.pi), random:NextNumber(30, 190)
		local x, z = camera.X + math.cos(a) * d, camera.Z + math.sin(a) * d
		local h = SeaWaves.height(x, z, frameTime)
		if h > SeaWaves.Max * 0.7 * math.max(0.7, SeaWaves.power(frameTime) * 0.8) then
			local item = spray[nextSpray]
			nextSpray = nextSpray % #spray + 1
			item.part.Position = Vector3.new(x, WATER + h, z)
			item.emitter:Emit(7)
			return
		end
	end
end

-- quem está de pé num barco parado sobe e desce junto com ele
local function carry(boat: Instance, from: CFrame, to: CFrame)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.SeatPart or (root.Position - from.Position).Magnitude > 60 then
		return
	end
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { boat }
	if workspace:Raycast(root.Position, Vector3.new(0, -5, 0), only) then
		root.CFrame += (to * from:Inverse()) * root.Position - root.Position
	end
end

type Wake = { cfg: BoatConfig.Boat, chassis: BasePart, stern: ParticleEmitter, bow: { ParticleEmitter }, last: Vector3, rest: number }
local wakes: { [Instance]: Wake } = {}
local function wakeOf(boat: Instance): Wake?
	local found = wakes[boat]
	if found then
		return found
	end
	local chassis = boat:FindFirstChild("Chassis")
	if not chassis or not chassis:IsA("BasePart") then
		return nil
	end
	local function at(offset: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = "Foam"
		a.Position = offset
		a.Parent = chassis
		return a
	end
	local cfg = BoatConfig.get(boat)
	local L, W = cfg.Length, cfg.Width
	local big = math.sqrt(W / 8.4)
	local wake: Wake = { cfg = cfg, chassis = chassis, last = chassis.Position, bow = {}, rest = 9,
		stern = emitter(at(Vector3.new(0, -0.5, L * 0.4)), "Wake", 9 * big, 1.6, 0.45, NumberRange.new(0.2, 0.4), 0) }
	wake.stern.Orientation = Enum.ParticleOrientation.VelocityPerpendicular -- deitada sobre a água
	wake.stern.SpreadAngle = Vector2.new(6, 6)
	for side = -1, 1, 2 do
		table.insert(wake.bow, emitter(at(Vector3.new(side * W * 0.36, -0.3, -L * 0.36)), "BowSpray", 4.4 * big, 0.95, 0.42, NumberRange.new(9 * big, 17 * big), 32))
	end
	wakes[boat] = wake
	return wake
end

local function updateBoats(dt: number, now: number, camera: Vector3)
	local folder = workspace:FindFirstChild("Boats")
	for boat in pairs(wakes) do
		if not boat.Parent then
			wakes[boat] = nil
			SeaContact.drop(boat)
		end
	end
	for _, boat in ipairs(folder and folder:GetChildren() or {}) do
		local wake = wakeOf(boat)
		if not wake then
			continue
		end
		local chassis = wake.chassis
		local p = chassis.Position
		if (p - camera).Magnitude > 900 then
			wake.stern.Rate = 0
			wake.bow[1].Rate, wake.bow[2].Rate = 0, 0
			SeaContact.drop(boat)
			continue
		end
		local speed = ((p - wake.last) * Vector3.new(1, 0, 1)).Magnitude / math.max(dt, 1 / 240)
		wake.last = p
		local k = if chassis.Anchored then 0 else math.clamp((speed - 8) / wake.cfg.TurboSpeed, 0, 1)
		wake.stern.Rate = k * 34
		wake.bow[1].Rate, wake.bow[2].Rate = k * 30, k * 30
		-- barco parado: sobe e desce com a onda (só na tela; no servidor ele continua preso no lugar)
		if chassis.Anchored and SeaWaves.On then
			local flat = chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
			local look = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
			local h, pitch, roll = SeaWaves.float(p, look, wake.cfg.Length, wake.cfg.Width, now)
			local spot = Vector3.new(p.X, WATER + wake.cfg.Float + h, p.Z)
			local goal = CFrame.lookAt(spot, spot + look) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
			-- quem pilotava acabou de sair: o casco assenta na água em vez de dar um pulo
			wake.rest += dt
			local before = chassis.CFrame
			local cf = if wake.rest < 1.5 then before:Lerp(goal, 1 - math.exp(-dt * (4 + 22 * wake.rest))) else goal
			chassis.CFrame = cf
			carry(boat, before, cf)
		elseif not chassis.Anchored then
			wake.rest = 0
		end
		if SeaWaves.On and not wake.cfg.Creature then
			SeaContact.touch(boat, chassis.CFrame, wake.cfg.Length, wake.cfg.Width, wake.cfg.Float + 2, 3, WATER + SeaWaves.height(p.X, p.Z, now), dt)
		end
	end
end

--------------------------------------------------------------------------------
-- LIGA
--------------------------------------------------------------------------------
local ok, problem = pcall(build)
if not ok then
	warn("Mar 3D desligado (ligue Allow Mesh / Image APIs em Experience Settings > Security): " .. tostring(problem))
	workspace.Terrain.WaterWaveSize = 0.8
	workspace.Terrain.WaterWaveSpeed = 16
else
	SeaWaves.On = true
	makeSpray()
end

-- a malha segue a câmera aos pulos de uma imagem inteira (não se nota) e desliza devagar com o vento, levando as marolas
local WIND_X, WIND_Z = 5.2, 2.3
local slice, slices = 0, 2
local smoothDt, sprayClock = 1 / 60, 0
RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camera = cam.CFrame.Position
	local now = workspace:GetServerTimeNow()
	updateBoats(dt, now, camera)
	if not SeaWaves.On then
		return
	end
	-- aparelho lento: divide a conta em mais quadros
	smoothDt += (math.min(dt, 0.2) - smoothDt) * 0.03
	if slice == 0 then
		slices = if smoothDt > 1 / 28 then 5 elseif smoothDt > 1 / 45 then 3 else 2
		local driftX, driftZ = now * WIND_X % TILE, now * WIND_Z % TILE
		originX = math.round((camera.X - driftX) / TILE) * TILE + driftX
		originZ = math.round((camera.Z - driftZ) / TILE) * TILE + driftZ
		if math.abs(originX - knownX) + math.abs(originZ - knownZ) > CELL then
			moveTo(originX, originZ)
		end
		if not seaAround then
			slices = 6 -- longe do mar aberto a água quase não mexe: conta bem mais devagar
		end
		local inland = -coast[(COUNT + 1) / 2] -- studs terra adentro: do meio da ilha as ondas são só um fundo distante
		if inland > 60 and inland < 1e3 then
			slices = math.max(slices, if inland > 180 then 8 else 4)
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local swimming = root and root:IsA("BasePart") and humanoid and not humanoid.SeatPart and (humanoid:GetState() == Enum.HumanoidStateType.Swimming or root.Position.Y < WATER + 1)
		if swimming and root and root:IsA("BasePart") then
			calm.X, calm.Z = root.Position.X, root.Position.Z
		end
		calm.Amount = math.clamp(calm.Amount + (if swimming then 1 else -1) * dt * slices * 1.2, 0, 0.92)
		begin(now + smoothDt * (slices - 1)) -- a malha aparece só no fim da conta: já calcula para aquele instante
	end
	-- a primeira e a última linha são a borda, que não se mexe
	compute(math.max(2, slice * SIDE // slices + 1), math.min(SIDE - 1, (slice + 1) * SIDE // slices))
	slice += 1
	if slice >= slices then
		slice = 0
		commit()
	end
	sprayClock += dt
	if sprayClock > 0.16 then
		sprayClock = 0
		sprayCrest(camera)
	end
end)
