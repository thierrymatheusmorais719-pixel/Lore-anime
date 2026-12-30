--!strict
-- Crateras (ModuleScript) — ServerScriptService > World > Crateras
-- O buraco que o meteoro abre no chão, só na ilha em que ele cai, e a volta de tudo depois. Roda só no SERVIDOR.
--   ilhas do mar: o Terrain é cavado (guardando uma cópia) e depois devolvido igual ao que era;
--   ilhas principais e cidades: o chão é uma peça só, então ele é trocado por outro com o buraco recortado.
-- `prepare` é chamado quando o golpe começa (o recorte leva um tempo) e `open` na hora da batida.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local Cratera = require(Modules:WaitForChild("Cratera"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local CraterEffect = DataManager.remote("CraterEffect", "RemoteEvent") :: RemoteEvent

local Crateras = {}
local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local CELL = 4
local MOST = 4 -- buracos abertos ao mesmo tempo no servidor
local STEPS = 7 -- passos da volta do chão
export type Pit = { ground: Vector3, hole: number, depth: number, scenery: number, cuts: { { old: BasePart, new: BasePart } }, terrain: boolean, opened: boolean }
local open: { Pit } = {}
Crateras.Open = open

-- altura do chão no ponto, e se ele é de Terrain; nil fora das ilhas
local function groundAt(pos: Vector3): (Vector3?, boolean)
	local zone = SeaTerrain.zoneAt(pos)
	if not zone then
		return nil, false
	end
	if zone.Kind ~= "Isle" then
		return V(pos.X, zone.Center.Y, pos.Z), false
	end
	for _, isle in ipairs(SeaConfig.Isles) do
		if isle.Id == zone.Id then
			local x, z = pos.X - isle.Center.X, pos.Z - isle.Center.Z
			local y = SeaTerrain.ground(isle, x, z)
			if isle.Float and pos.Y < y - 40 then
				y = SeaTerrain.height(isle, x, z) -- estava na ilha de baixo
			end
			return if y > SeaConfig.Water + 1.5 then V(pos.X, y, pos.Z) else nil, true
		end
	end
	return nil, false
end

-- meia altura e meia largura da peça, já girada
local function extents(p: BasePart): Vector3
	local cf, s = p.CFrame, p.Size / 2
	local r, u, l = cf.RightVector * s.X, cf.UpVector * s.Y, cf.LookVector * s.Z
	return V(math.abs(r.X) + math.abs(u.X) + math.abs(l.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z))
end

-- placas largas de chão que o buraco atravessa: cada uma ganha uma cópia recortada, ainda fora do mapa
local function carve(pit: Pit)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = Cratera.roots()
	local g, r, d = pit.ground, pit.hole, pit.depth
	local ball = Instance.new("Part")
	ball.Shape, ball.Anchored = Enum.PartType.Ball, true
	local curve = (r * r + d * d) / (2 * d) -- esfera cuja calota tem a largura e a fundura do buraco
	ball.Size, ball.CFrame = Vector3.one * curve * 2, CFrame.new(g + V(0, curve - d, 0))
	for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(g - V(0, d / 2, 0)), V(r * 2, d + 2, r * 2), params)) do
		local half = extents(p)
		local top, bottom = p.Position.Y + half.Y, p.Position.Y - half.Y
		if #pit.cuts < 5 and p:IsA("Part") and p.Transparency < 1 and math.max(half.X, half.Z) > 30 and top < g.Y + 1.5 and top > g.Y - d and top - bottom < 60 then
			local ok, made = pcall(function()
				return p:SubtractAsync({ ball }, Enum.CollisionFidelity.PreciseConvexDecomposition)
			end)
			if ok and made then
				made.Name, made.Anchored, made.UsePartColor = p.Name, true, true
				made.Color, made.Material = p.Color, p.Material
				if pit.opened then
					made:Destroy() -- ficou pronto tarde demais
					break
				end
				-- já vai para o mapa, invisível: quando a batida chegar todos já baixaram a peça e o chão não pisca
				made.Transparency, made.CanCollide, made.CanQuery, made.CanTouch = 1, false, false, false
				made.Parent = p.Parent
				table.insert(pit.cuts, { old = p, new = made })
			end
		end
	end
	ball:Destroy()
end

function Crateras.prepare(center: Vector3, radius: number): Pit?
	local ground, terrain = groundAt(center)
	if not ground then
		return nil -- caiu no mar
	end
	local hole = Cratera.room(ground, radius * Cratera.Hole)
	local depth = hole * Cratera.Depth
	if terrain then
		depth = math.min(depth, ground.Y - SeaConfig.Water - 1) -- perto da praia fica raso, para não abrir um poço abaixo do mar
	end
	if hole < Cratera.Smallest or depth < 2 then
		hole, depth = 0, 0
	end
	local pit: Pit = { ground = ground, hole = hole, depth = depth, scenery = radius * Cratera.Scenery, cuts = {}, terrain = terrain, opened = false }
	if hole > 0 and not terrain then
		task.spawn(carve, pit)
		task.delay(20, function() -- o golpe não chegou a cair: joga fora o chão recortado
			if not pit.opened then
				pit.opened = true
				for _, cut in ipairs(pit.cuts) do
					cut.new:Destroy()
				end
			end
		end)
	end
	return pit
end

-- quem está no buraco sobe junto com o chão, para ninguém ficar preso
local function lift(pit: Pit)
	local function raise(model: Model?)
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			local rel = root.Position - pit.ground
			if (rel * FLAT).Magnitude < pit.hole + 2 and rel.Y < 3 and rel.Y > -pit.depth - 6 then
				model:PivotTo(model:GetPivot() + V(0, 4.5 - rel.Y, 0))
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		raise(player.Character)
	end
	local foes = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(if foes then foes:GetChildren() else {}) do
		if m:IsA("Model") then
			raise(m)
		end
	end
end

-- cava o Terrain e devolve a função que o repõe (0 = aberto, 1 = como era)
local function dig(pit: Pit): ((number) -> ())?
	local g, r = pit.ground, pit.hole
	local rim = r + 9
	local function low(v: number): number
		return math.floor(v / CELL) * CELL
	end
	local a = V(low(g.X - rim), low(g.Y - pit.depth) - CELL, low(g.Z - rim))
	local b = V(low(g.X + rim) + CELL, low(g.Y) + 40, low(g.Z + rim) + CELL)
	local region = Region3.new(a, b)
	local ok, was = pcall(function(): any
		return workspace.Terrain:ReadVoxelChannels(region, CELL, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	end)
	if not ok then
		return nil
	end
	local solid, material = was.SolidOccupancy, was.SolidMaterial
	local nx, ny, nz = #solid, #solid[1], #solid[1][1]
	local dug, look = table.create(nx) :: any, table.create(nx) :: any
	for i = 1, nx do
		dug[i], look[i] = table.create(ny), table.create(ny)
		for j = 1, ny do
			dug[i][j], look[i][j] = table.clone(solid[i][j]), table.clone(material[i][j])
		end
		for k = 1, nz do
			local dx, dz = a.X + (i - 0.5) * CELL - g.X, a.Z + (k - 0.5) * CELL - g.Z
			local t = math.sqrt(dx * dx + dz * dz) / r
			if t < 1 then
				local floor = g.Y - pit.depth * (1 - t * t)
				for j = 1, ny do
					local y = a.Y + (j - 1) * CELL
					local fill = math.min(solid[i][j][k], math.clamp((floor - y) / CELL, 0, 1))
					dug[i][j][k] = fill
					if fill == 0 then
						look[i][j][k] = Enum.Material.Air
					elseif floor - y < CELL * 2 then
						look[i][j][k] = if t < 0.34 then Enum.Material.CrackedLava elseif t < 0.62 then Enum.Material.Basalt else Enum.Material.Ground
					end
				end
			elseif t * r < rim then -- a beira levanta com a terra jogada para fora
				local bump = 3.2 * math.sin((t * r - r) / (rim - r) * math.pi)
				for j = ny, 2, -1 do
					if solid[i][j - 1][k] > 0 and solid[i][j][k] < 1 then
						local top = (j - 1 + solid[i][j][k]) * CELL + bump
						for up = j, math.min(ny, j + 1) do
							local fill = math.clamp((top - (up - 1) * CELL) / CELL, 0, 1)
							if fill > solid[i][up][k] then
								dug[i][up][k], look[i][up][k] = fill, Enum.Material.Ground
							end
						end
						break
					end
				end
			end
		end
	end
	local function write(k: number)
		local occ = solid
		if k < 1 then
			occ = table.create(nx)
			for i = 1, nx do
				occ[i] = table.create(ny)
				for j = 1, ny do
					local row, from, to = table.create(nz, 0), dug[i][j], solid[i][j]
					for n = 1, nz do
						row[n] = from[n] + (to[n] - from[n]) * k
					end
					occ[i][j] = row
				end
			end
		end
		-- a cor original só volta inteira no fim: a terra da beira não existia antes
		local mats = if k >= 1 then material else look
		if k > 0 and k < 1 then
			mats = table.create(nx)
			for i = 1, nx do
				mats[i] = table.create(ny)
				for j = 1, ny do
					local row = table.clone(look[i][j])
					for n = 1, nz do
						if row[n] == Enum.Material.Air then
							row[n] = material[i][j][n]
						end
					end
					mats[i][j] = row
				end
			end
		end
		workspace.Terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = was.LiquidOccupancy })
	end
	write(0)
	return write
end

Crateras.groundAt = groundAt

-- VARREDURA: um golpe que puxa ou empurra arranca árvores, pedras e enfeites do lugar, sem abrir buraco. Voltam junto com o resto (Cratera.Life).
-- `inward` = os pedaços vão para o centro (atração); senão, voam para fora. Devolve quantas peças caíram
function Crateras.sweep(center: Vector3, radius: number, widest: number, inward: boolean): number
	local ground = groundAt(center)
	if not ground or math.abs(center.Y - ground.Y) > 16 then
		return 0 -- no mar ou no alto
	end
	local fell: { { any } } = {}
	for _, p in ipairs(Cratera.pick(ground, radius, false, widest)) do
		if p.CanCollide or p.CanQuery then
			table.insert(fell, { p, p.CanCollide, p.CanQuery, p.CanTouch })
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		end
	end
	if #fell > 0 then
		CraterEffect:FireAllClients(ground, 0, 0, radius, widest, if inward then center else nil)
		task.delay(Cratera.Life + Cratera.Close, function()
			for _, item in ipairs(fell) do
				local p = item[1]
				if p.Parent then
					p.CanCollide, p.CanQuery, p.CanTouch = item[2], item[3], item[4]
				end
			end
		end)
	end
	return #fell
end

-- GOLPE DE GIGANTE: derruba o que está de pé em volta da batida. No máximo uma vez a cada `Rest` segundos no servidor inteiro, porque procurar as peças custa
local TRAMPLE = { Rest = 0.8, Widest = 44, Most = 30 }
local trampled = 0
function Crateras.trample(center: Vector3, radius: number)
	local now = os.clock()
	if now - trampled < TRAMPLE.Rest then
		return
	end
	trampled = now
	task.spawn(Crateras.sweep, center, math.min(radius, TRAMPLE.Most), TRAMPLE.Widest, false)
end

function Crateras.open(pit: Pit?)
	if not pit or pit.opened then
		return
	end
	pit.opened = true
	local crowded = #open >= MOST
	for _, other in ipairs(open) do
		-- já tem um buraco ali: cavar por cima estragaria a cópia guardada do chão
		crowded = crowded or ((other.ground - pit.ground) * FLAT).Magnitude < other.scenery + pit.scenery + 18
	end
	if crowded then
		for _, cut in ipairs(pit.cuts) do
			cut.new:Destroy()
		end
		return
	end
	-- a mesma placa de chão só pode ter um buraco por vez (a outra cópia, inteira ali, taparia o segundo)
	for _, other in ipairs(open) do
		for _, used in ipairs(other.cuts) do
			for i = #pit.cuts, 1, -1 do
				if pit.cuts[i].old == used.old then
					pit.cuts[i].new:Destroy()
					table.remove(pit.cuts, i)
				end
			end
		end
	end
	table.insert(open, pit)
	local fill = if pit.terrain and pit.hole > 0 then dig(pit) else nil
	if not fill and #pit.cuts == 0 then
		pit.hole, pit.depth = 0, 0 -- o recorte não saiu: a tela mostra só a marca no chão
	end
	local fell: { { any } } = {} -- peças que perderam a colisão
	local function drop(p: BasePart)
		table.insert(fell, { p, p.CanCollide, p.CanQuery, p.CanTouch })
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	end
	for _, p in ipairs(Cratera.pick(pit.ground, pit.scenery, false)) do
		drop(p)
	end
	for _, cut in ipairs(pit.cuts) do
		cut.new.CanCollide, cut.new.CanQuery, cut.new.CanTouch, cut.new.Transparency = true, true, true, 0
		drop(cut.old)
		cut.old.Transparency = 1
	end
	CraterEffect:FireAllClients(pit.ground, pit.hole, pit.depth, pit.scenery)
	task.delay(Cratera.Life, function()
		if fill then
			for i = 1, STEPS do
				lift(pit)
				fill(i / STEPS)
				task.wait(Cratera.Close / STEPS)
			end
		else
			lift(pit)
			for _, cut in ipairs(pit.cuts) do
				cut.old.Transparency = 0
				cut.new:Destroy()
			end
		end
		for _, item in ipairs(fell) do
			local p = item[1]
			if p.Parent then
				p.CanCollide, p.CanQuery, p.CanTouch = item[2], item[3], item[4]
			end
		end
		local at = table.find(open, pit)
		if at then
			table.remove(open, at)
		end
	end)
end

return Crateras
