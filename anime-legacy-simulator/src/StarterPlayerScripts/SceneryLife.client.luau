--!strict
-- SceneryLife (LocalScript) — StarterPlayer > StarterPlayerScripts > SceneryLife
-- Dá vida ao mapa, só na tela de cada jogador (não pesa no servidor): o dragão voa em volta do castelo, as carpas nadam,
-- a roda d'água gira, bandeiras balançam, barcos e nuvens se movem, borboletas e pássaros voam. Também troca a luz
-- e a névoa conforme a ilha em que você está. Só mexe no que está perto da câmera.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Scenery = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Scenery"))

local NEAR = 380 -- igual ao SceneryLod: além disso nada se mexe
local STEP = 1 / 30 -- 30 atualizações por segundo bastam para o cenário

local islands = workspace:WaitForChild("Islands", 60)
if not islands then
	return
end

-- espera o mapa terminar de chegar (a quantidade de peças para de crescer)
local seen = -1
while #islands:GetDescendants() ~= seen do
	seen = #islands:GetDescendants()
	task.wait(1)
end

local V, CF = Vector3.new, CFrame.new
local rgb = Color3.fromRGB

--------------------------------------------------------------------------------
-- PEÇAS QUE SE MEXEM: cada uma vira { peça, função que dá o CFrame no tempo t }
--------------------------------------------------------------------------------
type Mover = { part: BasePart, at: (t: number) -> CFrame }
type Group = { center: Vector3, movers: { Mover }, id: string }

-- pano pendurado num mastro (gira em volta do mastro, `arm` studs para o lado)
local function flag(part: BasePart, arm: number): (number) -> CFrame
	local hinge = part.CFrame * CF(-arm, 0, 0)
	local phase = part.Position.X * 0.3 + part.Position.Z * 0.2
	return function(t)
		return hinge * CFrame.Angles(0, math.sin(t * 1.5 + phase) * 0.22 + math.sin(t * 3.7 + phase) * 0.06, 0) * CF(arm, 0, 0)
	end
end

-- pano preso por cima (varal, bandeirinhas)
local function hanging(part: BasePart, strength: number): (number) -> CFrame
	local h = part.Size.Y / 2
	local top = part.CFrame * CF(0, h, 0)
	local phase = part.Position.X * 0.25 + part.Position.Z * 0.25
	return function(t)
		return top * CFrame.Angles((math.sin(t * 2.2 + phase) + 0.5) * strength, 0, 0) * CF(0, -h, 0)
	end
end

-- grupo inteiro balançando e subindo/descendo em volta de um ponto
local function floating(list: { Instance }, pivot: Vector3, lift: number, roll: number, speed: number, out: { Mover })
	local origin = CF(pivot)
	local phase = pivot.X * 0.13 + pivot.Z * 0.07
	for _, p in ipairs(list) do
		if p:IsA("BasePart") then
			local offset = origin:Inverse() * p.CFrame
			table.insert(out, { part = p, at = function(t)
				local s = t * speed + phase
				return origin * CF(0, math.sin(s) * lift, 0) * CFrame.Angles(math.sin(s * 0.8) * roll, 0, math.cos(s * 0.7) * roll) * offset
			end })
		end
	end
end

local function collectModel(m: Instance, out: { Mover })
	local center = m:GetAttribute("Center")
	local path = m:GetAttribute("Path")
	if typeof(path) == "string" and typeof(center) == "Vector3" then
		local speed = Scenery.Paths[path].Speed
		for _, p in ipairs(m:GetChildren()) do
			local studs = p:GetAttribute("PathOffset")
			if p:IsA("BasePart") and typeof(studs) == "number" then
				local offset = Scenery.pathCFrame(path, center, studs):Inverse() * p.CFrame
				table.insert(out, { part = p, at = function(t)
					return Scenery.pathCFrame(path, center, studs + t * speed) * offset
				end })
			end
		end
	elseif m.Name == "GreatHalo" and typeof(center) == "Vector3" then
		local axis = m:GetAttribute("Axis") :: Vector3
		for _, p in ipairs(m:GetChildren()) do
			local spin = p:GetAttribute("Spin")
			if p:IsA("BasePart") and typeof(spin) == "number" then
				local offset = CF(-center) * p.CFrame
				table.insert(out, { part = p, at = function(t)
					return CF(center) * CFrame.fromAxisAngle(axis, t * spin) * offset
				end })
			end
		end
	elseif m.Name == "WaterWheel" then
		local axle = m:FindFirstChild("WheelAxle") :: BasePart?
		local rim = m:FindFirstChild("WheelRim") :: BasePart?
		if axle and rim then
			local hub, axis = axle.Position, rim.CFrame.RightVector
			for _, p in ipairs(m:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "WheelStand" and p.Name ~= "WheelAxle" then
					local offset = CF(-hub) * p.CFrame
					table.insert(out, { part = p, at = function(t)
						return CF(hub) * CFrame.fromAxisAngle(axis, -t * 0.7) * offset
					end })
				end
			end
		end
	elseif m.Name == "Boat" then
		local hull = m:FindFirstChildWhichIsA("BasePart")
		if hull then
			floating(m:GetChildren(), hull.Position, 0.6, 0.05, 0.9, out)
		end
	elseif m.Name == "Cloud" then
		local puff = m:FindFirstChildWhichIsA("BasePart")
		if puff then
			floating(m:GetChildren(), puff.Position, 5, 0, 0.08, out)
		end
	elseif m.Name == "Clothesline" then
		for _, p in ipairs(m:GetChildren()) do
			if p:IsA("BasePart") and p.Name == "Cloth" then
				table.insert(out, { part = p, at = hanging(p, 0.22) })
			end
		end
	end
end

local FLAGS: { [string]: boolean } = { Banner = true, BannerTrim = true, BannerCrest = true }
local groups: { Group } = {}
for _, island in ipairs(islands:GetChildren()) do
	local deco = island:FindFirstChild("Decoration")
	local ground = island:FindFirstChild("Ground")
	if deco and ground and ground:IsA("BasePart") then
		local movers: { Mover } = {}
		local orb = deco:FindFirstChild("SpiritOrb")
		local pond = deco:FindFirstChild("PondWater")
		local koi = 0
		for _, inst in ipairs(deco:GetChildren()) do
			if inst:IsA("Model") then
				collectModel(inst, movers)
			elseif inst:IsA("BasePart") then
				if FLAGS[inst.Name] then
					table.insert(movers, { part = inst, at = flag(inst, 2) })
				elseif inst.Name == "PrayerFlag" then
					table.insert(movers, { part = inst, at = hanging(inst, 0.3) })
				elseif inst.Name == "OrbRing" and orb and orb:IsA("BasePart") then
					local middle = orb.Position
					local offset = CF(-middle) * inst.CFrame
					table.insert(movers, { part = inst, at = function(t)
						return CF(middle) * CFrame.Angles(0, t * 0.45, 0) * offset
					end })
				elseif (inst.Name == "Koi" or inst.Name == "KoiTail") and pond and pond:IsA("BasePart") then
					-- o corpo vem sempre antes da própria cauda
					local isTail = inst.Name == "KoiTail"
					if not isTail then
						koi += 1
					end
					local n = koi
					local c, r = pond.Position, pond.Size.Y / 2 * (0.4 + (n % 3) * 0.18)
					local y, way = inst.Position.Y, if n % 2 == 0 then 1 else -1
					table.insert(movers, { part = inst, at = function(t)
						local a = way * t * (0.22 + n * 0.02) + n * 1.05
						local p = V(c.X + math.cos(a) * r, y, c.Z + math.sin(a) * r)
						local body = CFrame.lookAt(p, p + V(-math.sin(a), 0, math.cos(a)) * way)
						return if isTail then body * CFrame.Angles(0, math.sin(t * 6 + n) * 0.4, 0) * CF(0, 0, 1.2) else body
					end })
				end
			end
		end
		table.insert(groups, { center = ground.Position, movers = movers, id = island.Name })
	end
end

islands:SetAttribute("SceneryReady", true) -- agora o SceneryLod já pode esconder peças

--------------------------------------------------------------------------------
-- BORBOLETAS E PÁSSAROS (criados aqui, seguem a ilha em que você está)
--------------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "SceneryLife"
folder.Parent = workspace

local function piece(size: Vector3, color: Color3, mat: Enum.Material, isWedge: boolean): BasePart
	local p: any = Instance.new(if isWedge then "WedgePart" else "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Parent = folder
	return p
end

type Flyer = { body: BasePart, left: BasePart, right: BasePart, seed: number, bird: boolean }
local flyers: { Flyer } = {}
for i = 1, 22 do
	local bird = i > 13
	if bird then
		table.insert(flyers, { body = piece(V(0.5, 0.5, 2.2), rgb(250, 250, 250), Enum.Material.SmoothPlastic, false), left = piece(V(0.12, 2.6, 1.1), rgb(250, 250, 250), Enum.Material.SmoothPlastic, true),
			right = piece(V(0.12, 2.6, 1.1), rgb(250, 250, 250), Enum.Material.SmoothPlastic, true), seed = i, bird = true })
	else
		table.insert(flyers, { body = piece(V(0.1, 0.1, 0.6), rgb(40, 34, 44), Enum.Material.SmoothPlastic, false), left = piece(V(0.7, 0.05, 0.75), rgb(255, 170, 60), Enum.Material.Neon, false),
			right = piece(V(0.7, 0.05, 0.75), rgb(255, 170, 60), Enum.Material.Neon, false), seed = i, bird = false })
	end
end
local WINGS: { [string]: { Color3 } } = {
	Vila = { rgb(255, 180, 70), rgb(255, 140, 190), rgb(250, 250, 255) },
	Floresta = { rgb(110, 240, 200), rgb(150, 220, 90) },
	Templo = { rgb(130, 200, 255), rgb(200, 180, 255) },
	Palacio = { rgb(255, 110, 60), rgb(255, 190, 80) },
}

local function moveFlyers(center: Vector3, t: number, parts: { BasePart }, cframes: { CFrame })
	local function put(p: BasePart, cf: CFrame)
		table.insert(parts, p)
		table.insert(cframes, cf)
	end
	for _, f in ipairs(flyers) do
		if f.bird then -- bando em V dando a volta na ilha
			local k = f.seed - 18
			local a = t * 0.09 - math.abs(k) * 0.035
			local r = 120 + k * 4.5
			local p = center + V(math.cos(a) * r, 62 + math.sin(t * 0.5 + k) * 2, math.sin(a) * r)
			local body = CFrame.lookAt(p, p + V(-math.sin(a), 0, math.cos(a)))
			local flap = math.sin(t * 5 + k) * 0.55
			put(f.body, body)
			put(f.left, body * CFrame.Angles(0, 0, math.rad(90) - flap) * CF(0, 1.4, 0))
			put(f.right, body * CFrame.Angles(0, 0, math.rad(-90) + flap) * CF(0, 1.4, 0))
		else -- borboleta: passeia em curvas perto do chão
			local s = f.seed
			local function spot(at: number): Vector3
				local a = s * 2.4 + math.sin(at * 0.11 + s) * 0.7
				local r = 26 + (s * 37 % 60) + math.sin(at * 0.35 + s * 2) * 7
				return center + V(math.cos(a) * r, 4.6 + math.sin(at * 1.7 + s) * 1.4, math.sin(a) * r)
			end
			local p = spot(t)
			local ahead = spot(t + 0.15)
			local body = if (ahead - p).Magnitude > 0.001 then CFrame.lookAt(p, ahead) else CF(p)
			local flap = 0.25 + math.abs(math.sin(t * 9 + s)) * 1.1
			put(f.body, body)
			put(f.left, body * CFrame.Angles(0, 0, -flap) * CF(-0.4, 0, 0))
			put(f.right, body * CFrame.Angles(0, 0, flap) * CF(0.4, 0, 0))
		end
	end
end

--------------------------------------------------------------------------------
-- CLIMA DE CADA ILHA
--------------------------------------------------------------------------------
local function setMood(id: string)
	local mood = Scenery.Moods[id]
	if not mood then
		return
	end
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local function to(inst: Instance?, goal: { [string]: any })
		if inst then
			TweenService:Create(inst, info, goal):Play()
		end
	end
	to(Lighting, { ClockTime = mood.Clock, OutdoorAmbient = mood.Shade })
	to(Lighting:FindFirstChild("AnimeAtmosphere"), { Color = mood.Haze, Decay = mood.Decay, Density = mood.Density })
	to(Lighting:FindFirstChild("AnimeGrade"), { TintColor = mood.Tint })
	to(workspace.Terrain:FindFirstChild("AnimeClouds"), { Color = mood.Cloud })
	local colors = WINGS[id]
	if colors then
		for i, f in ipairs(flyers) do
			if not f.bird then
				f.left.Color = colors[i % #colors + 1]
				f.right.Color = f.left.Color
			end
		end
	end
end

--------------------------------------------------------------------------------
-- LAÇO
--------------------------------------------------------------------------------
local clock, waited, current = 0, 0, ""
RunService.Heartbeat:Connect(function(dt: number)
	clock += dt
	waited += dt
	if waited < STEP then
		return
	end
	waited %= STEP
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local parts: { BasePart }, cframes: { CFrame } = {}, {}
	local best: Group? = nil
	local bestDistance = NEAR
	for _, g in ipairs(groups) do
		local distance = (eye - g.center).Magnitude
		if distance < NEAR then
			for _, mover in ipairs(g.movers) do
				if mover.part.Parent then
					table.insert(parts, mover.part)
					table.insert(cframes, mover.at(clock))
				end
			end
			if distance < bestDistance then
				best, bestDistance = g, distance
			end
		end
	end
	if best then
		moveFlyers(best.center, clock, parts, cframes)
		if best.id ~= current then
			current = best.id
			setMood(current)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
