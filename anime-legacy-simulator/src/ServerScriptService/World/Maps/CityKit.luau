--!strict
-- CityKit (ModuleScript) — ServerScriptService > World > Maps > CityKit
-- Construções da cidade: torre, prédio de tijolinho, casa, loja, muro e barreira. A FRENTE é o lado -Z do CFrame,
-- e o CFrame é o centro da base. Toda peça sai Anchored; só o que segura o jogador tem CanCollide.

local Kit = require(script.Parent.Parent:WaitForChild("MapKit"))

local CityKit = {}

local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local block, ghost, shade = Kit.block, Kit.ghost, Kit.shade
local GLASS, METAL, WARM = rgb(84, 122, 152), rgb(112, 118, 128), rgb(255, 214, 150)

export type Style = { wall: Color3, mat: Enum.Material, trim: Color3, accent: Color3, column: number, band: number }

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- entrada: porta de vidro acesa, moldura, toldo e letreiro
local function entrance(m: Instance, cf: CFrame, width: number, accent: Color3)
	ghost(block(m, "ShopWindow", V(width, 7.5, 0.3), cf * CF(0, 4.75, -0.2), WARM, M.Neon)).Transparency = 0.15
	for i = 0, 4 do
		ghost(block(m, "ShopFrame", V(0.35, 7.8, 0.5), cf * CF(-width / 2 + width * i / 4, 4.7, -0.35), rgb(36, 36, 42), M.Metal))
	end
	ghost(block(m, "ShopSill", V(width + 0.6, 1, 0.8), cf * CF(0, 0.6, -0.4), rgb(120, 116, 112), M.Granite))
	ghost(block(m, "Awning", V(width + 1.4, 0.35, 4), cf * CF(0, 9.3, -2) * CFrame.Angles(math.rad(-14), 0, 0), accent, M.Fabric))
	ghost(block(m, "SignBoard", V(width * 0.6, 1.7, 0.4), cf * CF(0, 11.4, -0.4), rgb(34, 34, 42), M.Metal))
	ghost(block(m, "SignGlow", V(width * 0.52, 0.35, 0.2), cf * CF(0, 11.4, -0.7), shade(accent, 0.3), M.Neon))
end

-- Prédio de vários andares: miolo de vidro + lajes + colunas. Colunas grossas e lajes altas = tijolinho
function CityKit.tower(parent: Instance, cf: CFrame, w: number, d: number, floors: number, s: Style, rng: Random): Model
	local m = model(parent, "Building")
	local FLOOR, GROUND = 10, 13
	local h = GROUND + floors * FLOOR
	local core = block(m, "Core", V(w - 1.6, h, d - 1.6), cf * CF(0, h / 2, 0), GLASS, M.SmoothPlastic)
	core.Reflectance = 0.18
	block(m, "Plinth", V(w + 0.4, 1.2, d + 0.4), cf * CF(0, 0.6, 0), shade(s.wall, -0.35), M.Granite)
	for f = 0, floors do
		local y = GROUND + f * FLOOR
		ghost(block(m, "Slab", V(w, s.band, d), cf * CF(0, y - s.band / 2, 0), if f == 0 or f == floors then s.trim else s.wall, s.mat))
	end
	-- colunas nas 4 fachadas
	for side = 0, 3 do
		local turn = cf * CFrame.Angles(0, side * math.pi / 2, 0)
		local len, out = if side % 2 == 0 then w else d, if side % 2 == 0 then d / 2 else w / 2
		local bays = math.max(2, math.floor(len / 8))
		local step = len / bays
		for i = 0, bays - 1 do -- cada lado faz uma quina e o meio
			local corner = i == 0
			local size = if corner then s.column * 1.3 else s.column
			local from = if corner or side ~= 0 then 0 else GROUND - s.band -- na frente, o térreo é a loja
			ghost(block(m, "Column", V(size, h - from, size * 0.6 + 0.4), turn * CF(-len / 2 + i * step + (if corner then size / 2 else 0), (h + from) / 2, -out + 0.4), s.wall, s.mat))
		end
		for _ = 1, math.max(2, math.floor(floors * 0.6)) do -- janelas acesas
			local bay, f = rng:NextInteger(0, bays - 1), rng:NextInteger(0, floors - 1)
			local lit = ghost(block(m, "WindowLit", V(step - s.column - 1, FLOOR - s.band - 1.4, 0.15), turn * CF(-len / 2 + (bay + 0.5) * step, GROUND + (f + 0.5) * FLOOR - s.band / 2, -out + 0.74), WARM, M.Neon))
			lit.Transparency = rng:NextNumber(0.1, 0.45)
		end
	end
	-- cobertura: platibanda, casa de máquinas, ar-condicionado e antena
	for side = 0, 3 do
		local len, out = if side % 2 == 0 then w else d, if side % 2 == 0 then d / 2 else w / 2
		block(m, "Parapet", V(len, 2.4, 0.9), cf * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, h + 1.2, -out + 0.45), s.trim, s.mat)
	end
	block(m, "RoofRoom", V(w * 0.3, 6, d * 0.3), cf * CF(w * 0.18, h + 3, d * 0.16), shade(s.wall, -0.15), M.Concrete)
	for i = -1, 1, 2 do
		block(m, "AirUnit", V(4, 2.6, 3), cf * CF(-w * 0.22, h + 1.4, i * d * 0.2), rgb(176, 180, 184), M.Metal)
		ghost(Kit.disc(m, "AirFan", 0.2, 2.2, cf * CF(-w * 0.22, h + 2.7, i * d * 0.2), rgb(40, 42, 46), M.Metal))
	end
	if floors >= 8 then
		ghost(block(m, "Antenna", V(0.5, 18, 0.5), cf * CF(w * 0.18, h + 15, d * 0.16), METAL, M.Metal))
		ghost(block(m, "Beacon", V(1, 1, 1), cf * CF(w * 0.18, h + 24.4, d * 0.16), rgb(255, 60, 50), M.Neon))
	end
	entrance(m, cf * CF(0, 0, -d / 2), w * 0.62, s.accent)
	return m
end

-- Casa de dois andares, com telhado de duas águas, varanda e chaminé
function CityKit.house(parent: Instance, cf: CFrame, wall: Color3, roof: Color3): Model
	local m = model(parent, "House")
	local w, d, h = 24, 20, 17
	block(m, "Foundation", V(w + 1, 1.4, d + 1), cf * CF(0, 0.7, 0), rgb(128, 124, 120), M.Cobblestone)
	block(m, "Walls", V(w, h, d), cf * CF(0, h / 2 + 1, 0), wall, M.WoodPlanks)
	for side = 0, 1 do -- as duas águas do telhado
		Kit.wedge(m, "Roof", V(w + 2.4, 8, d / 2 + 1.6), cf * CFrame.Angles(0, side * math.pi, 0) * CF(0, h + 5, -(d / 2 + 1.6) / 2), roof, M.Slate)
	end
	ghost(block(m, "Ridge", V(w + 2.8, 0.6, 0.9), cf * CF(0, h + 9.1, 0), shade(roof, -0.25), M.Slate))
	block(m, "Chimney", V(2.6, 9, 2.6), cf * CF(w * 0.3, h + 7, d * 0.2), rgb(140, 78, 62), M.Brick)
	for side = 0, 1 do
		local turn = cf * CFrame.Angles(0, side * math.pi, 0)
		for _, y in ipairs({ 6, 13.4 }) do
			for _, x in ipairs({ -7.6, 7.6 }) do
				ghost(block(m, "WindowFrame", V(5, 5, 0.3), turn * CF(x, y, -d / 2 - 0.1), rgb(240, 238, 232), M.Wood))
				ghost(block(m, "WindowLit", V(4, 4, 0.2), turn * CF(x, y, -d / 2 - 0.25), WARM, M.Neon)).Transparency = 0.2
				ghost(block(m, "WindowBar", V(0.3, 4, 0.2), turn * CF(x, y, -d / 2 - 0.4), rgb(240, 238, 232), M.Wood))
			end
		end
	end
	ghost(block(m, "Door", V(3.8, 7.4, 0.3), cf * CF(0, 5.1, -d / 2 - 0.15), shade(roof, -0.1), M.Wood))
	ghost(block(m, "Knob", V(0.35, 0.35, 0.35), cf * CF(1.2, 5, -d / 2 - 0.4), rgb(230, 190, 90), M.Metal))
	block(m, "Porch", V(11, 1, 5), cf * CF(0, 0.5, -d / 2 - 2.5), rgb(150, 116, 84), M.WoodPlanks)
	ghost(block(m, "PorchRoof", V(12, 0.5, 5.8), cf * CF(0, 10, -d / 2 - 2.6) * CFrame.Angles(math.rad(-10), 0, 0), roof, M.Slate))
	for x = -1, 1, 2 do
		block(m, "PorchPost", V(0.6, 9, 0.6), cf * CF(x * 5, 5, -d / 2 - 4.6), rgb(240, 238, 232), M.Wood)
	end
	return m
end

-- Barraca do mercado: balcão, toldo listrado e caixas
function CityKit.stall(parent: Instance, cf: CFrame, cloth: Color3, goods: Color3): Model
	local m = model(parent, "MarketStall")
	block(m, "Counter", V(12, 3.4, 3), cf * CF(0, 1.7, -2), rgb(146, 104, 68), M.WoodPlanks)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			block(m, "Post", V(0.5, 9, 0.5), cf * CF(x * 5.8, 4.5, z * 3.4), rgb(108, 76, 52), M.Wood)
		end
	end
	for i = 0, 5 do
		ghost(block(m, "ClothStripe", V(2.2, 0.3, 9), cf * CF(-5.5 + i * 2.2, 9.2, -0.4) * CFrame.Angles(math.rad(-9), 0, 0), if i % 2 == 0 then cloth else rgb(246, 242, 232), M.Fabric))
	end
	for i = -1, 1 do
		ghost(block(m, "Crate", V(3, 1.1, 2), cf * CF(i * 3.7, 3.9, -2), rgb(176, 134, 88), M.Wood))
		Kit.blob(m, "Goods", V(2.6, 1.3, 1.7), cf * CF(i * 3.7, 4.6, -2), shade(goods, i * 0.12), M.SmoothPlastic)
	end
	return m
end

-- Muro com pilares e chapéu de concreto, de um ponto a outro
function CityKit.wall(parent: Instance, a: Vector3, b: Vector3, height: number, color: Color3)
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	block(parent, "Wall", V(length, height, 1.4), cf * CF(0, height / 2, 0), color, M.Brick)
	block(parent, "WallCap", V(length + 0.4, 0.5, 2), cf * CF(0, height + 0.25, 0), rgb(186, 182, 176), M.Concrete)
	local n = math.max(1, math.floor(length / 18))
	for i = 0, n do
		block(parent, "WallPillar", V(2, height + 1.2, 2), cf * CF(-length / 2 + length * i / n, (height + 1.2) / 2, 0), shade(color, -0.12), M.Brick)
	end
end

-- Barreira de concreto da orla: base larga, topo fino e faixa refletiva
function CityKit.barrier(parent: Instance, a: Vector3, b: Vector3)
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	block(parent, "BarrierBase", V(length, 1.6, 3), cf * CF(0, 0.8, 0), rgb(168, 166, 162), M.Concrete)
	block(parent, "BarrierTop", V(length, 3, 1.4), cf * CF(0, 3, 0), rgb(186, 184, 180), M.Concrete)
	ghost(block(parent, "BarrierRail", V(length, 0.4, 0.5), cf * CF(0, 5.4, 0), METAL, M.Metal))
	local n = math.floor(length / 20)
	for i = 0, n do
		ghost(block(parent, "BarrierPost", V(0.4, 1.2, 0.4), cf * CF(-length / 2 + length * i / n, 4.9, 0), METAL, M.Metal))
		ghost(block(parent, "Reflector", V(1.6, 0.4, 1.6), cf * CF(-length / 2 + length * i / n, 3.4, 0), rgb(255, 150, 60), M.Neon))
	end
end

-- Garagem aberta: cobertura metálica sobre as vagas
function CityKit.garage(parent: Instance, cf: CFrame, w: number, d: number): Model
	local m = model(parent, "Garage")
	for x = -1, 1 do
		for z = -1, 1, 2 do
			block(m, "Pillar", V(1.6, 15, 1.6), cf * CF(x * (w / 2 - 1.5), 7.5, z * (d / 2 - 1.5)), rgb(70, 76, 88), M.Metal)
		end
	end
	block(m, "Canopy", V(w + 4, 1.2, d + 4), cf * CF(0, 15.6, 0), rgb(214, 216, 220), M.Metal)
	ghost(block(m, "CanopyEdge", V(w + 4.6, 1.8, 0.6), cf * CF(0, 15.6, -d / 2 - 2.2), rgb(255, 130, 60), M.Metal))
	for i = -1, 1 do
		local tube = ghost(block(m, "CeilingLight", V(w * 0.24, 0.3, 1), cf * CF(i * w * 0.32, 14.8, 0), rgb(255, 246, 226), M.Neon))
		Kit.pointLight(tube, rgb(255, 240, 214), 30, 1.1)
	end
	return m
end

return CityKit
