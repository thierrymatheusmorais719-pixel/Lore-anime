--!strict
-- SeaProps (ModuleScript) — ServerScriptService > World > Sea > SeaProps
-- Peças das ilhas do Mar 1: cais, palmeira, cacto, naufrágio, canhão, farol, coliseu, pirâmide, arco de pedra e elevador de luz.

local ServerScriptService = game:GetService("ServerScriptService")
local Kit = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapKit"))

local SeaProps = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local rng = Kit.rng
local WOOD, DARK, ROPE = rgb(142, 102, 66), rgb(92, 62, 42), rgb(214, 190, 140)

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- cf: começo do cais na altura do piso, olhando (-Z) para o mar
function SeaProps.pier(parent: Instance, cf: CFrame, length: number, water: number)
	local m = group(parent, "Pier")
	local w = 14
	Kit.block(m, "PierBase", V(w - 1, 0.5, length), cf * CF(0, -0.85, -length / 2), DARK, M.Wood)
	local z = 1.5
	while z < length do -- tábuas de tons diferentes
		Kit.block(m, "PierPlank", V(w + rng:NextNumber(-0.6, 0.6), 0.6, 2.7), cf * CF(0, -0.3, -z) * CFrame.Angles(0, rng:NextNumber(-0.015, 0.015), 0), Kit.shade(WOOD, rng:NextNumber(-0.14, 0.12)), M.WoodPlanks)
		z += 3
	end
	local drop = cf.Position.Y - water + 34
	for i = 0, math.floor(length / 14) do
		local at = math.min(i * 14 + 1, length - 1)
		for side = -1, 1, 2 do
			local top = (cf * CF(side * w / 2, 0, -at)).Position
			Kit.limb(m, "PierPost", top + V(0, 2.6, 0), top - V(0, drop, 0), 1.3, DARK, M.Wood)
			Kit.disc(m, "PostRope", 0.7, 1.6, CF(top + V(0, 1.2, 0)), ROPE, M.Fabric)
			if i % 2 == 1 then
				Kit.limb(m, "LampPole", top + V(0, 2.4, 0), top + V(0, 8, 0), 0.4, DARK, M.Wood)
				Kit.paperLantern(m, top + V(0, 8.6, 0), rgb(255, 200, 120), 1)
			end
		end
	end
	for side = -1, 1, 2 do -- escada para quem caiu na água
		local ladder = Instance.new("TrussPart")
		ladder.Name = "Ladder"
		ladder.Anchored = true
		ladder.Size = V(2, 12, 2)
		ladder.CFrame = cf * CF(side * (w / 2 + 1), -5.4, -length * 0.45)
		ladder.Color = DARK
		ladder.Parent = m
	end
end

-- rampa de madeira entre dois pontos, com corrimão
function SeaProps.ramp(parent: Instance, a: Vector3, b: Vector3)
	local m = group(parent, "Ramp")
	local cf = CFrame.lookAt((a + b) / 2, b)
	local length = (b - a).Magnitude
	Kit.block(m, "RampFloor", V(12, 0.8, length), cf * CF(0, -0.4, 0), WOOD, M.WoodPlanks)
	for i = 0, math.floor(length / 2.6) do
		Kit.block(m, "RampStep", V(12.3, 0.22, 0.5), cf * CF(0, 0.05, length / 2 - 1 - i * 2.6), Kit.shade(WOOD, -0.25), M.Wood)
	end
	for side = -1, 1, 2 do
		Kit.block(m, "RampRail", V(0.5, 0.5, length), cf * CF(side * 6, 3.2, 0), DARK, M.Wood)
		for i = 0, 5 do
			local p = (cf * CF(side * 6, 0, length / 2 - i * length / 5)).Position
			Kit.limb(m, "RampPost", p + V(0, 3.4, 0), p - V(0, 12, 0), 0.9, DARK, M.Wood)
		end
	end
end

function SeaProps.palm(parent: Instance, pos: Vector3, s: number)
	local m = group(parent, "Palm")
	local lean, turn = rng:NextNumber(2, 5) * s, rng:NextNumber(0, 6.28)
	local dir = V(math.cos(turn), 0, math.sin(turn))
	local last = pos - V(0, 1, 0)
	for i = 1, 3 do
		local t = i / 3
		local p = pos + V(0, 17 * s * t, 0) + dir * lean * t * t
		Kit.limb(m, "PalmTrunk", last, p, (2 - t * 0.8) * s, Kit.shade(rgb(158, 122, 84), if i % 2 == 0 then -0.08 else 0.06), M.Wood)
		last = p
	end
	local green = Kit.shade(rgb(72, 158, 74), rng:NextNumber(-0.1, 0.12))
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + turn
		local out = V(math.cos(a), 0, math.sin(a))
		local mid = last + out * 4.6 * s + V(0, 1.7 * s, 0)
		local tip = mid + out * 4.4 * s - V(0, (3.2 + i % 2) * s, 0)
		for k, pair in ipairs({ { last, mid }, { mid, tip } }) do
			local from, to = pair[1], pair[2]
			local leaf = Kit.blob(m, "PalmLeaf", V(2.5 * s, 0.5 * s, (to - from).Magnitude + 1.4 * s), CFrame.lookAt((from + to) / 2, to), Kit.shade(green, if k == 1 then 0.06 else -0.06), M.SmoothPlastic)
			Kit.ghost(leaf)
		end
	end
	for i = 0, 1 do
		local nut = Kit.block(m, "Coconut", V(1.2, 1.2, 1.2) * s, CF(last + V(math.cos(i * 2.1) * s, -0.8 * s, math.sin(i * 2.1) * s)), rgb(110, 76, 48), M.Wood)
		nut.Shape = Enum.PartType.Ball
	end
end

-- pinheiro redondo de anime: copas macias, cada uma com a sua camada de neve
function SeaProps.snowPine(parent: Instance, pos: Vector3, s: number, green: Color3)
	local m = group(parent, "SnowPine")
	Kit.limb(m, "PineTrunk", pos - V(0, 1, 0), pos + V(0, 5 * s, 0), 1.5 * s, rgb(104, 76, 58), M.Wood)
	for i = 0, 3 do
		local w, y = (9.4 - i * 2.1) * s, (4.4 + i * 3.1) * s
		local at = CF(pos + V(0, y, 0)) * CFrame.Angles(0, i, 0)
		Kit.blob(m, "PineLeaf", V(w, 4.6 * s, w), at, Kit.shade(green, i * 0.05), M.SmoothPlastic)
		Kit.ghost(Kit.blob(m, "PineSnow", V(w * 0.9, 3.4 * s, w * 0.9), at * CF(0, 0.95 * s, 0), rgb(240, 246, 255), M.SmoothPlastic))
	end
	Kit.ghost(Kit.blob(m, "PineTip", V(1.7, 3.4, 1.7) * s, CF(pos + V(0, 16 * s, 0)), rgb(240, 246, 255), M.SmoothPlastic))
end

function SeaProps.cactus(parent: Instance, pos: Vector3, s: number)
	local m = group(parent, "Cactus")
	local green = rgb(84, 146, 88)
	local turn = CF(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	local function part(a: Vector3, b: Vector3, d: number)
		Kit.limb(m, "CactusArm", (turn * CF(a * s)).Position, (turn * CF(b * s)).Position, d * s, green, M.SmoothPlastic)
		Kit.blob(m, "CactusTip", V(d, d, d) * s, turn * CF(b * s), green, M.SmoothPlastic)
	end
	part(V(0, -1, 0), V(0, 11, 0), 2.6)
	part(V(0, 4.5, 0), V(3.4, 4.8, 0), 1.7)
	part(V(3.4, 4.8, 0), V(3.4, 8.6, 0), 1.7)
	part(V(0, 6.4, 0), V(-3, 6.6, 0), 1.5)
	part(V(-3, 6.6, 0), V(-3, 9.4, 0), 1.5)
	Kit.blob(m, "CactusFlower", V(1.6, 1, 1.6) * s, turn * CF(0, 12.4 * s, 0), rgb(255, 120, 160), M.SmoothPlastic)
end

-- Navio partido na praia. cf: meio da quilha, proa para -Z
function SeaProps.shipwreck(parent: Instance, cf: CFrame)
	local m = group(parent, "Shipwreck")
	local L = 92
	local function at(x: number, y: number, z: number): Vector3
		return (cf * CF(x, y, z)).Position
	end
	local function half(z: number): number -- largura do casco ao longo do navio
		local t = (z + L / 2) / L
		return 15 * math.sin(math.clamp(t * 1.12 + 0.05, 0, 1) * math.pi) ^ 0.55 * (if t > 0.8 then 1.05 else 1)
	end
	Kit.limb(m, "Keel", at(0, 0, L / 2), at(0, 0, -L / 2), 2.6, DARK, M.Wood)
	Kit.limb(m, "Prow", at(0, 0, -L / 2), at(0, 22, -L / 2 - 13), 2.4, DARK, M.Wood)
	Kit.limb(m, "Bowsprit", at(0, 21, -L / 2 - 12), at(0, 28, -L / 2 - 34), 1.4, WOOD, M.Wood)
	for i = 0, 12 do -- costelas curvas e pranchas; o meio está aberto
		local z = -L / 2 + 4 + i * 7
		local w = math.max(half(z), 2)
		local nextW = math.max(half(z + 7), 2)
		for side = -1, 1, 2 do
			local broken = (side == 1 and i >= 5 and i <= 8) or (side == -1 and i == 9)
			local points = { V(0, 0, z), V(side * w * 0.72, 3.5, z), V(side * w, 10, z), V(side * w * 0.96, 19, z) }
			for k = 1, if broken then 2 else 3 do
				Kit.limb(m, "Rib", at(points[k].X, points[k].Y, z), at(points[k + 1].X, points[k + 1].Y, z), 1.3, DARK, M.Wood)
			end
			if i < 12 then
				for row = 0, 4 do
					if not (broken and row > 0) and (i + row * 3 + side) % 9 ~= 0 then
						local y = 4.4 + row * 3.4
						local bulge = if row == 0 then 0.8 else 1
						local a, b = at(side * (w * bulge + 0.5), y, z), at(side * (nextW * bulge + 0.5), y, z + 7)
						Kit.block(m, "HullPlank", V(0.7, 3.2, (b - a).Magnitude + 0.6), CFrame.lookAt((a + b) / 2, b), Kit.shade(WOOD, -0.2 + (i * 7 + row * 5) % 6 * 0.04), M.WoodPlanks)
					end
				end
			end
		end
		if i >= 8 then
			Kit.block(m, "ShipDeck", V(w * 1.9, 0.6, 6.8), cf * CF(0, 14, z + 3), Kit.shade(WOOD, (i % 3) * 0.05 - 0.1), M.WoodPlanks)
		end
	end
	-- castelo de popa com janelas
	Kit.block(m, "SternCabin", V(25, 9, 15), cf * CF(0, 18.8, L / 2 - 8), Kit.shade(WOOD, -0.12), M.WoodPlanks)
	Kit.block(m, "CabinRoof", V(28, 1, 18), cf * CF(0, 23.8, L / 2 - 8), rgb(132, 44, 42), M.WoodPlanks)
	for i = -1, 1 do
		Kit.block(m, "CabinWindow", V(4, 4.6, 0.4), cf * CF(i * 7.4, 19, L / 2 - 0.4), rgb(255, 204, 110), M.Neon)
	end
	-- mastros quebrados e vela rasgada
	Kit.limb(m, "Mast", at(0, 0, 2), at(-4, 48, 6), 2.2, WOOD, M.Wood)
	Kit.limb(m, "Yard", at(-20, 36, 3), at(16, 40, 6), 1.1, WOOD, M.Wood)
	Kit.limb(m, "BrokenMast", at(0, 0, -22), at(3, 17, -23), 2.2, WOOD, M.Wood)
	Kit.limb(m, "FallenMast", at(9, 4, -24), at(44, -1, -6), 2, WOOD, M.Wood)
	for i = 0, 5 do
		local h = 20 - (i * 7) % 9
		local strip = Kit.block(m, "TornSail", V(4.9, h, 0.25), cf * CF(-14.6 + i * 5, 37.4 + i * 0.5 - h / 2, 4.2) * CFrame.Angles(math.rad(8 - i * 3), 0, math.rad(-4)), if i % 2 == 0 then rgb(236, 226, 200) else rgb(190, 62, 56), M.Fabric)
		Kit.ghost(strip)
	end
end

function SeaProps.cannon(parent: Instance, cf: CFrame)
	local m = group(parent, "Cannon")
	Kit.block(m, "CannonBed", V(2.6, 1.1, 5), cf * CF(0, 1.5, 0.6), DARK, M.Wood)
	for side = -1, 1, 2 do
		for z = -1, 1, 2 do
			Kit.disc(m, "CannonWheel", 0.6, 1.9, cf * CF(side * 1.9, 0.95, z * 1.6 + 0.6) * CFrame.Angles(0, 0, math.rad(90)), WOOD, M.Wood)
		end
	end
	Kit.limb(m, "Barrel", (cf * CF(0, 2.5, 2.8)).Position, (cf * CF(0, 3.3, -4.4)).Position, 1.9, rgb(44, 46, 54), M.Metal)
	Kit.limb(m, "Muzzle", (cf * CF(0, 3.2, -3.6)).Position, (cf * CF(0, 3.35, -4.8)).Position, 2.4, rgb(44, 46, 54), M.Metal)
end

function SeaProps.lighthouse(parent: Instance, pos: Vector3)
	local m = group(parent, "Lighthouse")
	Kit.disc(m, "LightBase", 4, 26, CF(pos - V(0, 1.5, 0)), rgb(150, 146, 150), M.Cobblestone)
	for i = 0, 6 do -- faixas vermelhas e brancas, afinando
		Kit.disc(m, "LightTower", 8, 17 - i * 1.1, CF(pos + V(0, 2.5 + i * 8, 0)), if i % 2 == 0 then rgb(240, 238, 232) else rgb(196, 54, 48), M.Plaster)
	end
	Kit.disc(m, "LightBalcony", 1, 15, CF(pos + V(0, 58.5, 0)), rgb(52, 56, 70), M.Metal)
	local lamp = Kit.disc(m, "LightLamp", 6.5, 5, CF(pos + V(0, 59.5, 0)), rgb(255, 226, 150), M.Neon)
	Kit.pointLight(lamp, rgb(255, 220, 150), 60, 3)
	local glass = Kit.disc(m, "LightGlass", 7, 9, CF(pos + V(0, 59.5, 0)), rgb(200, 230, 255), M.Glass)
	glass.Transparency = 0.6
	Kit.pyramid(m, "LightRoof", CF(pos + V(0, 66.5, 0)), 5.6, 6, rgb(196, 54, 48), M.Metal)
	Kit.block(m, "LightDoor", V(4, 7, 1), CF(pos + V(0, 6, -8.3)), DARK, M.Wood)
end

-- Coliseu de dois andares, com duas entradas (nos lados +X e -X de cf) e uma parte em ruínas
function SeaProps.colosseum(parent: Instance, cf: CFrame, radius: number)
	local m = group(parent, "Colosseum")
	local stone, trim = rgb(226, 206, 170), rgb(196, 170, 130)
	Kit.disc(m, "ArenaSand", 0.6, radius * 1.62, cf, rgb(232, 206, 150), M.Sand)
	Kit.disc(m, "ArenaRing", 0.65, 20, cf, rgb(176, 62, 48), M.Marble)
	Kit.disc(m, "ArenaRing", 0.7, 17, cf, rgb(232, 206, 150), M.Sand)
	local n = 28
	local width = 2 * radius * math.sin(math.pi / n)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local face = cf * CFrame.Angles(0, a, 0) * CF(radius, 0, 0)
		if i % 14 ~= 0 then
			for k = 0, 2 do -- arquibancada
				Kit.block(m, "Seats", V(4.2, 3 + k * 3, width * (0.97 - (2 - k) * 0.06)), face * CF(-10.5 + k * 4, 1.5 + k * 1.5, 0), Kit.shade(stone, -0.05 * (2 - k)), M.Limestone)
			end
		end
		for tier = 0, if i >= 17 and i <= 21 then 0 else 1 do
			local y = tier * 17
			local open = tier == 0 and i % 14 == 0
			for side = -1, 1, 2 do
				Kit.block(m, "ArchPillar", V(5, 12.5, 2.8), face * CF(1, y + 6.2, side * (width / 2 - 1)), stone, M.Limestone)
			end
			Kit.block(m, "ArchTop", V(5, 4, width + 0.6), face * CF(1, y + 14.4, 0), Kit.shade(stone, 0.04), M.Limestone)
			Kit.block(m, "ArchTrim", V(6.4, 0.9, width + 1), face * CF(1, y + 16.6, 0), trim, M.Marble)
			if not open and tier == 0 then
				Kit.block(m, "ArchBack", V(1, 12, width - 2.6), face * CF(-1.2, y + 6, 0), rgb(120, 92, 74), M.Limestone)
			end
		end
		if i % 4 == 2 and (i < 17 or i > 21) then
			Kit.banner(m, face * CF(4.4, 17, 0) * CFrame.Angles(0, math.rad(90), 0), rgb(176, 44, 46), rgb(236, 186, 70))
		end
	end
end

-- Pirâmide de degraus com escadaria na frente (-Z) e templo no topo
function SeaProps.stepPyramid(parent: Instance, cf: CFrame, half: number, steps: number, height: number, stone: Color3, mat: Enum.Material, glow: Color3)
	local m = group(parent, "StepPyramid")
	local h = height / steps
	for i = 0, steps - 1 do
		local w = half * 2 * (1 - i / steps * 0.78)
		Kit.block(m, "PyramidStep", V(w, h, w), cf * CF(0, h * (i + 0.5) - 0.5, 0), Kit.shade(stone, if i % 2 == 0 then 0 else -0.07), mat)
		Kit.block(m, "PyramidEdge", V(w + 1.2, 0.8, w + 1.2), cf * CF(0, h * (i + 1) - 0.8, 0), Kit.shade(stone, 0.1), mat)
	end
	-- escadaria: rampa lisa embaixo dos degraus, para subir andando
	local topHalf = half * (1 - (steps - 1) / steps * 0.78)
	local foot, top = (cf * CF(0, -0.6, -half - height * 0.45)).Position, (cf * CF(0, height - 0.2, -topHalf + 2)).Position
	local slope = CFrame.lookAt((foot + top) / 2, top)
	local length = (top - foot).Magnitude
	Kit.block(m, "StairRamp", V(half * 0.34, 3, length), slope * CF(0, -1.5, 0), Kit.shade(stone, 0.05), mat)
	for i = 0, math.floor(length / 4) do
		Kit.block(m, "Stair", V(half * 0.34, 0.3, 0.8), slope * CF(0, 0.05, length / 2 - 1 - i * 4), Kit.shade(stone, -0.16), mat)
	end
	for side = -1, 1, 2 do
		Kit.block(m, "StairWall", V(2.4, 5, length), slope * CF(side * half * 0.2, -0.8, 0), Kit.shade(stone, -0.1), mat)
	end
	local peak = cf * CF(0, height - 0.4, 0)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			Kit.block(m, "TemplePillar", V(2.4, 10, 2.4), peak * CF(x * topHalf * 0.55, 5, z * topHalf * 0.55), stone, mat)
		end
	end
	Kit.block(m, "TempleRoof", V(topHalf * 1.6, 1.8, topHalf * 1.6), peak * CF(0, 10.8, 0), Kit.shade(stone, 0.08), mat)
	Kit.pyramid(m, "TempleTip", peak * CF(0, 11.6, 0), topHalf * 0.72, 7, Kit.shade(stone, 0.02), mat)
	local orb = Kit.block(m, "TempleOrb", V(4, 4, 4), peak * CF(0, 5, 0), glow, M.Neon)
	orb.Shape = Enum.PartType.Ball
	Kit.pointLight(orb, glow, 34, 2)
end

-- Arco natural de pedra
function SeaProps.rockArch(parent: Instance, cf: CFrame, s: number, rock: Color3)
	local m = group(parent, "RockArch")
	local last: Vector3? = nil
	for i = 0, 9 do
		local a = i / 9 * math.pi
		local p = (cf * CF(math.cos(a) * 20 * s, math.sin(a) * 23 * s - 3, math.sin(a * 3) * 2 * s)).Position
		if last then
			Kit.limb(m, "ArchRock", last, p, (9.5 - math.sin(a) * 3.6) * s, Kit.shade(rock, (i % 3) * 0.05 - 0.05), M.Rock)
		end
		Kit.blob(m, "ArchJoint", V(9, 9, 9) * s * (1.06 - math.sin(a) * 0.36), CF(p), Kit.shade(rock, (i % 3) * 0.05 - 0.05), M.Rock)
		last = p
	end
end

-- Coluna de luz que leva o jogador até `target` (o servidor faz a viagem: ver SeaService)
function SeaProps.lift(parent: Instance, pos: Vector3, target: Vector3, color: Color3, height: number)
	local m = group(parent, "LightLift")
	Kit.disc(m, "LiftBase", 1, 18, CF(pos), rgb(230, 230, 240), M.Marble)
	Kit.disc(m, "LiftRing", 1.15, 14, CF(pos), color, M.Neon)
	Kit.disc(m, "LiftCore", 1.3, 12.4, CF(pos), rgb(230, 230, 240), M.Marble)
	local beam = Kit.disc(m, "LiftBeam", height, 9, CF(pos), color, M.Neon)
	Kit.ghost(beam)
	beam.Transparency = 0.8
	beam.CastShadow = false
	local pad = Kit.disc(m, "LiftPad", 7, 9, CF(pos + V(0, 1, 0)), color, M.SmoothPlastic)
	pad.Transparency = 1
	pad.CanCollide = false
	pad:SetAttribute("LiftTo", target)
	Kit.pointLight(pad, color, 30, 2)
end

-- placa de texto que flutua sobre uma peça
function SeaProps.sign(host: BasePart, text: string, color: Color3, height: number, distance: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 56)
	bb.StudsOffset = V(0, height, 0)
	bb.MaxDistance = distance
	bb.Parent = host
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fondamento
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = bb
end

--------------------------------------------------------------------------------
-- BEIRA DA PRAIA: conchas, estrelas-do-mar, galhos secos, pedrinhas, algas e capim de duna
--------------------------------------------------------------------------------
local SHELLS = { rgb(250, 232, 214), rgb(244, 190, 176), rgb(236, 214, 240), rgb(255, 244, 226) }
local function small(p: any): any
	p.CastShadow = false
	return Kit.ghost(p)
end
function SeaProps.shell(parent: Instance, cf: CFrame, s: number)
	local color = SHELLS[rng:NextInteger(1, #SHELLS)]
	if rng:NextNumber() < 0.5 then -- leque: gomos abertos
		for i = -2, 2 do
			small(Kit.blob(parent, "Shell", V(0.3, 0.2, 1.05) * s, cf * CFrame.Angles(0.22, i * 0.3, 0) * CF(0, 0.1 * s, -0.42 * s), Kit.shade(color, if i % 2 == 0 then 0.05 else -0.12), M.SmoothPlastic))
		end
	else -- caracol: voltas que diminuem
		for i = 0, 3 do
			small(Kit.blob(parent, "Shell", V(0.62, 0.56, 0.5) * s * (1 - i * 0.2), cf * CF(0, 0.2 * s, -i * 0.3 * s), Kit.shade(color, -0.07 * i), M.SmoothPlastic))
		end
	end
end
function SeaProps.starfish(parent: Instance, cf: CFrame, s: number)
	local color = if rng:NextNumber() < 0.5 then rgb(236, 112, 72) else rgb(214, 84, 108)
	for i = 0, 4 do
		small(Kit.blob(parent, "Starfish", V(0.42, 0.24, 1.15) * s, cf * CFrame.Angles(0, i / 5 * math.pi * 2, 0) * CF(0, 0.08 * s, -0.5 * s), color, M.Sand))
	end
end
function SeaProps.driftwood(parent: Instance, cf: CFrame, s: number)
	local wood = rgb(176, 160, 140)
	local bend = cf * CF(1.8 * s, 0.7 * s, 0.5 * s)
	Kit.limb(parent, "Driftwood", (cf * CF(-3.4 * s, 0.2 * s, 0)).Position, bend.Position, 0.95 * s, wood, M.Wood)
	Kit.limb(parent, "Driftwood", bend.Position, (cf * CF(4.4 * s, 0.35 * s, -0.7 * s)).Position, 0.68 * s, Kit.shade(wood, 0.06), M.Wood)
	small(Kit.limb(parent, "Driftwood", bend.Position, (cf * CF(2.7 * s, 2.3 * s, 1.5 * s)).Position, 0.34 * s, Kit.shade(wood, -0.08), M.Wood))
	small(Kit.limb(parent, "Driftwood", (cf * CF(-1.4 * s, 0.45 * s, 0.1 * s)).Position, (cf * CF(-2.1 * s, 1.5 * s, -1.2 * s)).Position, 0.28 * s, wood, M.Wood))
end
function SeaProps.pebbles(parent: Instance, cf: CFrame, rock: Color3)
	for i = 1, 5 do
		local a, d = i * 1.3, 0.4 + i * 0.42
		local w = rng:NextNumber(0.5, 1.3)
		small(Kit.blob(parent, "Pebble", V(w, w * 0.55, w * 0.8), cf * CF(math.cos(a) * d, w * 0.12, math.sin(a) * d) * CFrame.Angles(0, a, 0), Kit.shade(rock, rng:NextNumber(-0.18, 0.18)), M.Slate))
	end
end
function SeaProps.weed(parent: Instance, cf: CFrame) -- algas que a maré deixou
	for i = -1, 1 do
		small(Kit.blob(parent, "Seaweed", V(0.5, 0.12, 2.6), cf * CFrame.Angles(0, i * 0.7, 0) * CF(i * 0.5, 0.04, 0), rgb(66, 88, 48), M.LeafyGrass))
	end
end

return SeaProps
