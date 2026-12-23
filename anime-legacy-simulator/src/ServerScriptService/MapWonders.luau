--!strict
-- MapWonders (ModuleScript) — ServerScriptService > MapWonders
-- Os marcos gigantes do mapa: dragão do Palácio, raposas guardiãs, sakura e torii colossais no mar, halo e carpas
-- espirituais do Templo, vulcão, nuvens de anime e detalhes do chão. Só Parts nativas, sem asset externo.
-- Quem se mexe leva o atributo "PathOffset" ou "Spin"; o movimento é feito no cliente pelo SceneryLife.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("MapKit"))
local Scenery = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Scenery"))

local Wonders = {}

local V = Vector3.new
local CF = CFrame.new
local M = Enum.Material
local rgb = Color3.fromRGB
local rng = Kit.rng
local block, disc, limb, blob, wedge, ghost, shade = Kit.block, Kit.disc, Kit.limb, Kit.blob, Kit.wedge, Kit.ghost, Kit.shade
local GOLD = rgb(244, 192, 72)

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- aumenta tudo que está dentro de `m`, a partir do ponto `pivot`
local function enlarge(m: Instance, pivot: Vector3, k: number)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Size *= k
			p.CFrame = CF(pivot + (p.Position - pivot) * k) * p.CFrame.Rotation
		end
	end
end

--------------------------------------------------------------------------------
-- CÉU E MAR
--------------------------------------------------------------------------------
-- Nuvem de anime: base reta e topo fofo
function Wonders.cloud(parent: Instance, pos: Vector3, s: number, color: Color3)
	local m = group(parent, "Cloud")
	local turn = CF(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	for _, b in ipairs({ { 0, 0, 0, 62, 20, 34 }, { -20, 9, 2, 32, 26, 26 }, { 2, 15, -3, 40, 36, 30 }, { 21, 8, 1, 28, 22, 24 }, { 36, 1, 3, 26, 13, 18 }, { -37, 1, -2, 28, 12, 18 } }) do
		local p = blob(m, "CloudPuff", V(b[4], b[5], b[6]) * s, turn * CF(V(b[1], b[2], b[3]) * s), shade(color, if b[2] > 5 then -0.08 else -0.2), M.Neon) -- Neon: dois tons chapados, como nuvem pintada
		ghost(p)
		p.CastShadow = false
	end
end

-- Torii colossal com os pés no mar
function Wonders.seaTorii(parent: Instance, cf: CFrame, k: number)
	local holder = group(parent, "SeaTorii")
	Kit.torii(holder, cf, rgb(214, 56, 44))
	enlarge(holder, cf.Position, k)
	for sx = -1, 1, 2 do -- pedras e espuma em volta dos pés
		local foot = cf.Position + cf.RightVector * sx * 9.4 * k
		ghost(disc(holder, "Foam", 0.4, 13 * k * 0.6, CF(foot + V(0, 0.4, 0)), rgb(240, 250, 255), M.SmoothPlastic)).Transparency = 0.5
		for i = 0, 5 do
			Kit.boulder(holder, foot + V(math.cos(i * 1.05) * 3.4 * k, -1, math.sin(i * 1.05) * 3.4 * k), 1.6, rgb(118, 116, 122), rgb(90, 150, 80))
		end
	end
end

-- Ilhota com uma cerejeira gigante e um laguinho de pétalas
function Wonders.greatSakura(parent: Instance, pos: Vector3, k: number, grass: Color3, rock: Color3, pink: Color3)
	local holder = group(parent, "GreatSakura")
	for i = 0, 2 do
		Kit.frustum(holder, "SakuraRock", CF(pos - V(0, 42, 0)) * CFrame.Angles(0, i * 0.52, 0), 46 - i * 2, 44 - i * 2, 40 + i * 0.4, 14, shade(rock, i * 0.05), M.Rock)
	end
	disc(holder, "SakuraGrass", 3, 78, CF(pos - V(0, 3, 0)), grass, M.Grass)
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		blob(holder, "SakuraGrass", V(26, 6, 22), CF(pos + V(math.cos(a) * 34, -2.6, math.sin(a) * 34)) * CFrame.Angles(0, -a, 0), shade(grass, (i % 3) * 0.04))
	end
	local tree = group(holder, "SakuraTree")
	Kit.tree(tree, pos, 1.4, pink, rgb(98, 66, 58), rgb(255, 190, 215))
	enlarge(tree, pos, k)
	for i = 0, 5 do -- galhos grossos com copas largas embaixo da copa principal
		local a = i * 1.05 + 0.4
		local out = V(math.cos(a), 0, math.sin(a))
		local tip = pos + out * (24 + (i % 2) * 7) + V(0, 40 + (i % 3) * 5, 0)
		limb(holder, "SakuraBranch", pos + V(0, 22 + (i % 3) * 4, 0), tip, 3.4, rgb(98, 66, 58), M.Wood)
		blob(holder, "SakuraLeaves", V(34, 17, 32), CF(tip + V(0, 4, 0)) * CFrame.Angles(0, -a, 0), shade(pink, -0.1 + (i % 3) * 0.07))
		blob(holder, "SakuraLeaves", V(23, 14, 23), CF(tip + V(0, 11, 0) - out * 3), shade(pink, 0.14 + (i % 2) * 0.1))
	end
	for i = 0, 11 do -- pétalas no chão
		local a, d = i * 2.4, 8 + i * 2.2
		ghost(disc(holder, "PetalBed", 0.1 + i * 0.012, rng:NextNumber(5, 11), CF(pos + V(math.cos(a) * d, 0, math.sin(a) * d)), shade(pink, rng:NextNumber(0, 0.3)), M.SmoothPlastic))
	end
end

-- Vulcão ao longe, com lava escorrendo e fumaça
function Wonders.volcano(parent: Instance, pos: Vector3, half: number, height: number)
	local m = group(parent, "Volcano")
	local rock = rgb(74, 52, 74)
	for i = 0, 2 do
		Kit.frustum(m, "VolcanoRock", CF(pos) * CFrame.Angles(0, 0.2 + i * 0.52, 0), half, half, height * (1 - i * 0.03), half * 0.8, shade(rock, i * 0.05), M.Basalt)
	end
	local top = pos + V(0, height, 0)
	disc(m, "Crater", 3, half * 0.42, CF(top - V(0, 1, 0)), rgb(255, 120, 40), M.Neon)
	for i = 0, 6 do -- rios de lava em zigue-zague descendo a encosta
		local a = i * 0.9 + 0.3
		local last = top + V(math.cos(a), 0, math.sin(a)) * half * 0.2
		for step = 1, 3 + i % 2 do
			local t = step * 0.17
			a += rng:NextNumber(-0.12, 0.12)
			local p = pos + V(math.cos(a), 0, math.sin(a)) * half * (0.24 + t * 0.85) + V(0, height * (1 - t), 0)
			limb(m, "LavaRiver", last, p, half * 0.055 * (1.25 - t), if step % 2 == 0 then rgb(255, 96, 30) else rgb(255, 140, 50), M.Neon)
			last = p
		end
	end
	for i = 0, 5 do
		local p = blob(m, "CloudPuff", V(80, 60, 80) * (1 + i * 0.25), CF(top + V(i * 34, 40 + i * 42, i * 12)), shade(rgb(120, 84, 106), i * 0.08), M.SmoothPlastic)
		ghost(p)
		p.CastShadow = false
	end
end

--------------------------------------------------------------------------------
-- CHÃO
--------------------------------------------------------------------------------
-- Manchas de tons diferentes: tiram a cara de "disco de uma cor só"
function Wonders.groundPatches(parent: Instance, center: Vector3, r: number, color: Color3, mat: Enum.Material, count: number)
	for i = 1, count do
		local a, d = i * 2.4 + rng:NextNumber(-0.3, 0.3), r * 0.86 * math.sqrt(i / count)
		local size = rng:NextNumber(16, 38)
		if d + size / 2 < r * 1.02 then
			local tone = shade(color, if i % 2 == 0 then rng:NextNumber(0.05, 0.13) else -rng:NextNumber(0.06, 0.14))
			local spot = center + V(math.cos(a) * d, 0, math.sin(a) * d)
			for k = 0, 1 do -- dois discos juntos: contorno menos redondo
				ghost(disc(parent, "GroundPatch", 0.02 + i * 0.003 + k * 0.0015, size * (1 - k * 0.35), CF(spot + V(math.cos(a * 3) * size * 0.42 * k, 0, math.sin(a * 3) * size * 0.42 * k)), tone, mat)).CastShadow = false
			end
		end
	end
end

-- Moita de capim alto
function Wonders.tallGrass(parent: Instance, pos: Vector3, s: number, color: Color3)
	for i = 0, 6 do
		local a = i * 0.9 + rng:NextNumber(-0.3, 0.3)
		local h = rng:NextNumber(1.6, 3) * s
		local cf = CF(pos + V(math.cos(a), 0, math.sin(a)) * 0.5 * s) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -rng:NextNumber(0.15, 0.5))
		ghost(wedge(parent, "TallGrass", V(0.14, h, 0.55 * s), cf * CF(0, h / 2 - 0.1, 0), shade(color, rng:NextNumber(-0.18, 0.2)), M.LeafyGrass)).CastShadow = false
	end
end

--------------------------------------------------------------------------------
-- GUARDIÕES
--------------------------------------------------------------------------------
-- Raposa guardiã de pedra branca com três caudas. Olha para -Z
function Wonders.foxGuardian(parent: Instance, cf: CFrame, k: number, glow: Color3)
	local m = group(parent, "FoxGuardian")
	local white, red = rgb(242, 238, 232), rgb(200, 48, 44)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CF(V(x, y, z) * k)
	end
	local function part(name: string, size: Vector3, spot: CFrame, color: Color3, mat: Enum.Material?): Part
		return blob(m, name, size * k, spot, color, mat or M.SmoothPlastic)
	end
	Kit.frustum(m, "FoxBase", cf, 3.1 * k, 3.7 * k, 1.7 * k, 0.5 * k, rgb(140, 136, 140), M.Slate)
	block(m, "FoxBase", V(5.7, 0.35, 6.9) * k, at(0, 1.8, 0), rgb(176, 172, 172), M.Slate)
	part("Haunch", V(4, 3.6, 4), at(0, 3.5, 1.2), white)
	part("Torso", V(3, 5.4, 2.9), at(0, 5, 0) * CFrame.Angles(math.rad(-20), 0, 0), white)
	part("Chest", V(2.5, 3, 1.9), at(0, 5.9, -1.1), shade(white, 0.4))
	for sx = -1, 1, 2 do
		part("Thigh", V(1.5, 2.9, 3), at(sx * 1.75, 3.2, 0.9), shade(white, -0.06))
		limb(m, "FoxLeg", at(sx * 0.85, 5, -1).Position, at(sx * 0.9, 2.2, -1.9).Position, 1 * k, white, M.SmoothPlastic)
		part("Paw", V(1.2, 0.8, 1.7), at(sx * 0.9, 2.3, -2.2), white)
		part("BackPaw", V(1.2, 0.8, 2), at(sx * 1.9, 2.3, -0.8), white)
		-- orelhas, bochechas, olhos e pintura vermelha
		local ear = at(sx * 0.95, 10, -0.6) * CFrame.Angles(0, 0, -sx * 0.2)
		Kit.pyramid(m, "FoxEar", ear, 0.72 * k, 2.3 * k, white, M.SmoothPlastic)
		Kit.pyramid(m, "FoxEarInside", ear * CF(0, 0.15 * k, -0.28 * k), 0.45 * k, 1.6 * k, red, M.SmoothPlastic)
		part("Cheek", V(1.2, 1.1, 1.6), at(sx * 0.9, 8.5, -1.3), white)
		ghost(block(m, "FoxEye", V(0.75, 0.16, 0.14) * k, at(sx * 0.68, 9.2, -2.03) * CFrame.Angles(0, -sx * 0.45, sx * 0.38), glow, M.Neon))
		ghost(block(m, "FoxMark", V(0.7, 0.13, 0.12) * k, at(sx * 0.72, 9.55, -1.95) * CFrame.Angles(0, -sx * 0.45, sx * 0.5), red, M.SmoothPlastic))
	end
	part("FoxHead", V(3, 2.6, 2.9), at(0, 9, -0.7), white)
	part("Snout", V(1.2, 0.95, 2.1), at(0, 8.5, -2.3), white)
	part("Nose", V(0.45, 0.35, 0.4), at(0, 8.75, -3.3), rgb(40, 32, 38))
	part("ForeheadGem", V(0.5, 0.9, 0.4), at(0, 9.9, -1.95), glow, M.Neon)
	part("Bib", V(3.1, 2.2, 2.2), at(0, 7.1, -0.9) * CFrame.Angles(math.rad(-14), 0, 0), red, M.Fabric)
	part("Bell", V(0.9, 0.9, 0.9), at(0, 6.2, -2.15), GOLD, M.Metal)
	for t = -1, 1 do -- caudas em leque, com a ponta da cor da luz
		local last = at(t * 0.6, 3, 2.7)
		for i = 1, 5 do
			local f = i / 5
			local p = at(t * (0.6 + f * 3.3), 3 + f * 7.6, 2.9 + math.sin(f * 2.6) * 1.9)
			local fat = 1.1 + math.sin(f * 2.7) * 1.4
			blob(m, "Tail", V(fat * k, fat * k, (p.Position - last.Position).Magnitude * 2.1), CFrame.lookAt(p.Position, last.Position), if i == 5 then glow else white, if i == 5 then M.Neon else M.SmoothPlastic)
			last = p
		end
	end
	Kit.pointLight(m:FindFirstChild("ForeheadGem") :: Instance, glow, 22, 1.6)
end

-- Halo gigante de luz e ouro, em pé. Gira no cliente (atributo Spin = radianos por segundo)
function Wonders.halo(parent: Instance, cf: CFrame, radius: number, glow: Color3)
	local m = group(parent, "GreatHalo")
	for ringIndex, spec in ipairs({ { radius, 28, 0.1 }, { radius * 0.8, 20, -0.16 } }) do
		local r, n, spin = spec[1], spec[2], spec[3]
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local spoke = cf * CFrame.Angles(0, 0, a) * CF(0, r, 0)
			local long = math.pi * 2 * r / n
			local neon = ringIndex == 1 and i % 2 == 0
			local p = block(m, "HaloRing", V(long * 0.94, if neon then 1.5 else 2, if neon then 1.4 else 1), spoke, if neon then glow else GOLD, if neon then M.Neon else M.Metal)
			p:SetAttribute("Spin", spin)
			ghost(p)
			if ringIndex == 1 and i % 4 == 0 then -- raios para fora
				for side = 0, 1 do
					local ray = ghost(wedge(m, "HaloRay", V(0.8, 9, 1.8), spoke * CF(0, 5.4, 0) * CFrame.Angles(0, math.rad(90) + side * math.pi, 0) * CF(0, 0, -0.9), GOLD, M.Metal))
					ray:SetAttribute("Spin", spin)
				end
			end
		end
	end
	m:SetAttribute("Axis", cf.LookVector)
	m:SetAttribute("Center", cf.Position)
end

--------------------------------------------------------------------------------
-- CRIATURAS QUE VOAM (o cliente move cada peça pelo caminho do módulo Scenery)
--------------------------------------------------------------------------------
-- devolve duas funções: `put` (elipse) e `shape` (qualquer peça), as duas presas ao caminho
local function swimmer(m: Model, path: string, center: Vector3): (any, any)
	m:SetAttribute("Path", path)
	m:SetAttribute("Center", center)
	local function mark(p: any, studs: number)
		p:SetAttribute("PathOffset", studs)
		ghost(p)
		p.CastShadow = p.Size.Magnitude > 5
	end
	local function put(name: string, studs: number, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?): Part
		local p = blob(m, name, size, Scenery.pathCFrame(path, center, studs) * offset, color, mat or M.SmoothPlastic)
		mark(p, studs)
		return p
	end
	-- para formas que não são elipse: `build` recebe o CFrame e devolve a peça
	local function shape(studs: number, offset: CFrame, build: (CFrame) -> any)
		mark(build(Scenery.pathCFrame(path, center, studs) * offset), studs)
	end
	return put, shape
end

function Wonders.dragon(parent: Instance, center: Vector3)
	local m = group(parent, "SkyDragon")
	local put, shape = swimmer(m, "Dragon", center)
	local red, belly, mane = rgb(190, 34, 44), rgb(255, 214, 128), rgb(255, 150, 50)
	local HEAD, N, GAP = 250, 54, 4.2
	for i = 1, N do -- corpo, do pescoço até a cauda
		local f = i / N
		local studs = HEAD - 5 - i * GAP
		local fat = 5.8 * math.min(1, 0.72 + i * 0.05) * (1 - math.max(0, f - 0.45) * 1.5)
		put("DragonBody", studs, V(fat, fat, GAP * 2.1), CF(), shade(red, if i % 2 == 0 then 0.06 else -0.06), M.SmoothPlastic)
		put("DragonBelly", studs, V(fat * 0.72, fat * 0.6, GAP * 1.5), CF(0, -fat * 0.28, 0), shade(belly, if i % 2 == 0 then 0.1 else -0.05), M.SmoothPlastic)
		shape(studs, CF(0, fat * 0.62, 0), function(cf: CFrame)
			return wedge(m, "DragonSpike", V(0.6, fat * 0.62, GAP * 0.9), cf, GOLD, M.Metal)
		end)
		if i == 9 or i == 30 then -- patas com garras
			for sx = -1, 1, 2 do
				put("DragonThigh", studs, V(2.6, 4.4, 3), CF(sx * fat * 0.5, -fat * 0.42, 0) * CFrame.Angles(0.5, 0, sx * 0.5), red)
				put("DragonShin", studs, V(1.5, 1.5, 5), CF(sx * fat * 0.78, -fat * 0.86, 1.6) * CFrame.Angles(0.25, 0, 0), shade(red, -0.12))
				put("LegFlame", studs, V(0.9, 3.2, 4), CF(sx * fat * 0.62, -fat * 0.2, 2.4) * CFrame.Angles(-0.5, 0, 0), mane, M.Neon)
				for c = -1, 1 do
					shape(studs, CF(sx * fat * 0.78 + c * 0.7, -fat * 0.95, -1.7) * CFrame.Angles(0, c * -0.3, 0), function(cf: CFrame)
						return wedge(m, "DragonClaw", V(0.4, 0.8, 2), cf, rgb(250, 244, 226), M.SmoothPlastic)
					end)
				end
			end
		end
	end
	for i = -2, 2 do -- leque de fogo na ponta da cauda
		put("TailFlame", HEAD - 5 - N * GAP - 3, V(1, 2.4, 10 - math.abs(i) * 1.6), CFrame.Angles(i * 0.34, 0, 0) * CF(0, 0, 4), if i % 2 == 0 then mane else rgb(255, 210, 90), M.Neon)
	end
	-- cabeça
	put("DragonHead", HEAD, V(6.4, 5.6, 8), CF(0, 0.6, 0), red)
	put("DragonSnout", HEAD, V(4.2, 2.7, 7.4), CF(0, 0.6, -5.4), red)
	put("DragonNose", HEAD, V(3.6, 1.9, 2.4), CF(0, 1.4, -8.2), shade(red, 0.1))
	put("DragonJaw", HEAD, V(3.6, 1.5, 7), CF(0, -2.3, -3.8) * CFrame.Angles(-0.28, 0, 0), shade(red, -0.12))
	put("DragonMouth", HEAD, V(2.9, 1.5, 5.4), CF(0, -1.1, -4.4) * CFrame.Angles(-0.14, 0, 0), rgb(255, 120, 60), M.Neon)
	local light = put("DragonPearl", HEAD, V(3, 3, 3), CF(0, -1.2, -13), rgb(255, 236, 170), M.Neon)
	Kit.pointLight(light, rgb(255, 170, 80), 40, 2.4)
	for sx = -1, 1, 2 do
		put("DragonBrow", HEAD, V(1.5, 1.2, 3.6), CF(sx * 1.9, 3, -2.2) * CFrame.Angles(0.35, sx * 0.3, 0), GOLD, M.Metal)
		put("DragonEye", HEAD, V(1.1, 1.3, 1.7), CF(sx * 2.45, 1.9, -2.7), rgb(255, 244, 150), M.Neon)
		put("DragonPupil", HEAD, V(0.5, 1.2, 0.6), CF(sx * 2.85, 1.9, -3.1), rgb(20, 12, 16))
		put("DragonNostril", HEAD, V(0.7, 0.5, 0.7), CF(sx * 1.1, 1.9, -9.1), rgb(60, 10, 20))
		for t = 0, 3 do -- dentes
			shape(HEAD, CF(sx * 1.45, -0.7, -7.6 + t * 1.5) * CFrame.Angles(math.pi, 0, 0), function(cf: CFrame)
				return wedge(m, "DragonTooth", V(0.45, if t == 0 then 1.8 else 1.1, 0.7), cf, rgb(255, 252, 240), M.SmoothPlastic)
			end)
		end
		for h = 0, 2 do -- chifre em três partes, curvando para trás
			put("DragonHorn", HEAD, V(1.5 - h * 0.4, 1.5 - h * 0.4, 4.6), CF(sx * (1.9 + h * 0.7), 3.8 + h * 1.6 + (if h == 2 then 0.5 else 0), 1.8 + h * 2.8) * CFrame.Angles(0.45 + h * 0.18, sx * 0.24, 0), shade(GOLD, h * 0.15), M.Metal)
		end
		put("DragonHorn", HEAD, V(0.8, 0.8, 3), CF(sx * 3.3, 5.6, 2.6) * CFrame.Angles(1.1, sx * 0.6, 0), GOLD, M.Metal)
		for i = 0, 5 do -- juba de fogo
			local a = -0.9 + i * 0.42
			put("DragonMane", HEAD, V(1.3, 2.2, 7.4 - math.abs(i - 2.5)), CF(sx * 2.7 * math.cos(a), 2.7 * math.sin(a) + 0.6, 4.6) * CFrame.Angles(math.sin(a) * 0.5, sx * 0.45 * math.cos(a), 0), if i % 2 == 0 then mane else rgb(255, 206, 84), M.Neon)
		end
		for i = 0, 5 do -- bigode comprido
			put("DragonWhisker", HEAD, V(0.42, 0.42, 3.2), CF(sx * (2 + math.sin(i * 0.55) * 3.4), 0.5 + math.sin(i * 0.9) * 0.9, -7.4 + i * 2.5) * CFrame.Angles(0, sx * (0.9 - i * 0.3), 0), GOLD, M.Metal)
		end
	end
end

-- Carpas espirituais nadando no ar em volta do orbe (uma clara, uma escura)
function Wonders.spiritKoi(parent: Instance, center: Vector3)
	for k = 0, 1 do
		local m = group(parent, "SpiritKoi")
		local put = swimmer(m, "SpiritKoi", center)
		local base = if k == 0 then rgb(236, 248, 255) else rgb(58, 88, 190)
		local mark = if k == 0 then rgb(110, 190, 255) else rgb(150, 220, 255)
		local head = 20 + k * 63
		for i, seg in ipairs({ { 0, 2.5, 3.4 }, { 1.7, 3.3, 4 }, { 3.6, 3.4, 4.2 }, { 5.6, 2.8, 4 }, { 7.4, 2.1, 3.6 }, { 9, 1.4, 3.2 } }) do
			local p = put("KoiBody", head - seg[1], V(seg[2], seg[2] * 0.95, seg[3]), CF(), base)
			p.Transparency = 0.12
			if i % 2 == 0 then
				put("KoiMark", head - seg[1], V(seg[2] * 0.8, seg[2] * 0.6, seg[3] * 0.8), CF(0, seg[2] * 0.26, 0), mark, M.Neon)
			end
		end
		for sx = -1, 1, 2 do
			put("KoiEye", head, V(0.5, 0.5, 0.5), CF(sx * 0.95, 0.4, -0.8), rgb(255, 236, 140), M.Neon)
			put("KoiFin", head - 2.4, V(3.8, 0.25, 2), CF(sx * 2.6, -0.4, 0.8) * CFrame.Angles(0, -sx * 0.6, -sx * 0.3), mark, M.Neon).Transparency = 0.3
			for t = 0, 1 do
				put("KoiTail", head - 11.4, V(0.3, 1.7, 5.6), CF(sx * 0.35, (t - 0.5) * 2.2, 1) * CFrame.Angles((t - 0.5) * -0.8, sx * 0.22, 0), mark, M.Neon).Transparency = 0.3
			end
		end
		put("KoiFin", head - 3.8, V(0.25, 2.6, 4), CF(0, 2, 0.6) * CFrame.Angles(-0.35, 0, 0), mark, M.Neon).Transparency = 0.3
	end
end

return Wonders
