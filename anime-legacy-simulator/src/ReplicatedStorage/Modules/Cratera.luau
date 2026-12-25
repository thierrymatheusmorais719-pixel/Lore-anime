--!strict
-- Cratera (ModuleScript) — ReplicatedStorage > Modules > Cratera
-- Medidas do buraco do meteoro e a escolha do cenário que ele leva junto. O servidor (Crateras) e a tela (CraterClient)
-- usam a mesma escolha: o servidor tira a colisão das peças e a tela as esconde.

local Cratera = {}
Cratera.Life = 14 -- segundos até o chão e o cenário voltarem
Cratera.Close = 2.2 -- quanto dura a volta do chão
Cratera.Hole = 0.58 -- raio do buraco em relação ao raio do golpe
Cratera.Scenery = 0.74 -- raio em que as peças do cenário somem
Cratera.Depth = 0.34 -- fundura em relação ao raio do buraco
Cratera.Smallest = 13 -- buraco menor que isto não vale a pena: fica só a marca no chão
local LEAF: { [string]: boolean } = { LeafMesh = true, Leaves = true, Copa = true }
local BIG = 60 -- peça maior que isto é chão, muro ou prédio inteiro: não some
local WHOLE = 104 -- casa, árvore ou barraca até este tamanho cai inteira; maior que isso (castelo, coliseu) fica de pé
local HIGH = 46 -- o que está mais alto que isto no céu não é do chão que quebrou

local function roots(): { Instance }
	local list: { Instance } = {}
	for _, name in ipairs({ "Islands", "Sea", "Maps", "Gramado" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end
Cratera.roots = roots

-- quem fala com o jogador (loja, missão, portal) e o lugar de nascer ficam inteiros
function Cratera.keeps(part: BasePart): boolean
	if part:IsA("SpawnLocation") or part.Name == "Spawn" or part:FindFirstChildWhichIsA("ProximityPrompt", true) then
		return true
	end
	local up = part.Parent
	for _ = 1, 3 do
		if not up or up == workspace then
			return false
		end
		if up:IsA("Model") and up:FindFirstChildOfClass("Humanoid") then
			return true
		end
		up = up.Parent
	end
	return false
end

-- meia medida da peça já girada, alinhada com o mundo
local function half(p: BasePart): Vector3
	local cf, s = p.CFrame, p.Size / 2
	local r, u, l = cf.RightVector * s.X, cf.UpVector * s.Y, cf.LookVector * s.Z
	return Vector3.new(math.abs(r.X) + math.abs(u.X) + math.abs(l.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z))
end
-- distância no plano do centro da batida até o ponto mais perto da peça
local function gap(p: BasePart, ground: Vector3): number
	local at = p.CFrame:PointToObjectSpace(Vector3.new(ground.X, p.Position.Y, ground.Z))
	local s = p.Size / 2
	return (at - Vector3.new(math.clamp(at.X, -s.X, s.X), math.clamp(at.Y, -s.Y, s.Y), math.clamp(at.Z, -s.Z, s.Z))).Magnitude
end

-- o objeto inteiro a que a peça pertence (casa, árvore, lanterna), ou nil se ela é solta
local function owner(p: BasePart): Model?
	local best: Model? = nil
	local up = p.Parent
	while up and up ~= workspace and up.Name ~= "Decoration" and up.Name ~= "Gramado" do
		local above = up.Parent
		if up:IsA("Model") and above and above ~= workspace and above.Parent ~= workspace then -- a ilha em si não conta
			best = up
		end
		up = above
	end
	return best
end

type Unit = { parts: { BasePart }, big: boolean, kept: boolean }
local function measure(m: Model, widest: number?): Unit
	local parts: { BasePart } = {}
	local low, high, kept = Vector3.one * math.huge, Vector3.one * -math.huge, false
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			local h = half(d)
			low, high = low:Min(d.Position - h), high:Max(d.Position + h)
			kept = kept or Cratera.keeps(d)
		end
	end
	local size = high - low
	return { parts = parts, big = math.max(size.X, size.Z) > (widest or WHOLE), kept = kept }
end

local function around(ground: Vector3, wide: number, all: boolean): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = roots()
	params.MaxParts = 9000
	params.BruteForceAllSlow = all
	return workspace:GetPartBoundsInBox(CFrame.new(ground + Vector3.new(0, 36, 0)), Vector3.new(wide * 2, 104, wide * 2), params)
end

-- raio livre para o buraco: ele encolhe para não engolir loja, missão nem deixar um prédio grande boiando
function Cratera.room(ground: Vector3, hole: number): number
	local units: { [Model]: Unit } = {}
	for _, p in ipairs(around(ground, hole + 6, false)) do
		local m = owner(p)
		local unit = m and (units[m] or measure(m))
		if m and unit then
			units[m] = unit
		end
		if Cratera.keeps(p) or (unit and unit.kept) or (unit and unit.big and p.Position.Y - half(p).Y < ground.Y + 5)
			or (not m and math.max(p.Size.X, p.Size.Y, p.Size.Z) > BIG and p.Position.Y + half(p).Y > ground.Y + 8) then -- encosta de montanha
			hole = math.min(hole, gap(p, ground) - 5)
		end
	end
	return hole
end

-- peças do cenário que caem com a batida. Cada objeto cai INTEIRO ou fica inteiro, e o que estava apoiado no que caiu cai junto:
-- nada fica boiando. `all` = também as que não têm colisão nem raio (folhas, grama), usadas só na tela
-- `widest` = varredura leve, sem buraco (golpe que arrasta): só o que é menor que isto e fica de pé acima do chão
function Cratera.pick(ground: Vector3, radius: number, all: boolean, widest: number?): { BasePart }
	local most = widest or BIG
	local margin = if widest then 12 else 28
	local list: { BasePart } = {}
	local units: { [Model]: Unit } = {}
	local fallen: { [Model]: boolean } = {}
	local loose: { BasePart } = {} -- soltas que ficaram de pé na primeira passada
	local CELL = 10
	local grid: { [string]: { { low: Vector3, high: Vector3, size: number } } } = {}
	local function take(p: BasePart)
		table.insert(list, p)
		local h = half(p)
		local low, high = p.Position - h, p.Position + h
		for x = math.floor(low.X / CELL), math.floor(high.X / CELL) do
			for z = math.floor(low.Z / CELL), math.floor(high.Z / CELL) do
				local key = x .. "," .. z
				grid[key] = grid[key] or {}
				table.insert(grid[key], { low = low, high = high, size = p.Size.Magnitude })
			end
		end
	end
	for _, p in ipairs(around(ground, radius + margin, all)) do
		local size = p.Size
		if p.Name == "Grama" then
			if gap(p, ground) < radius - 2 then
				table.insert(list, p)
			end
			continue
		end
		local m = owner(p)
		if m then
			local unit = units[m] or measure(m, widest)
			units[m] = unit
			if not fallen[m] and not unit.big and not unit.kept and not LEAF[p.Name] and p.Position.Y < ground.Y + HIGH and gap(p, ground) <= radius then
				fallen[m] = true
				for _, d in ipairs(unit.parts) do
					if all or d.CanCollide or d.CanQuery then
						take(d)
					end
				end
			end
		elseif math.max(size.X, size.Y, size.Z) <= most and not Cratera.keeps(p) and (not widest or p.Position.Y + half(p).Y > ground.Y + 0.9) then
			if p.Position.Y < ground.Y + HIGH and gap(p, ground) <= radius - 2 then
				take(p)
			else
				table.insert(loose, p)
			end
		end
	end
	for _ = 1, 4 do -- o que se apoiava no que caiu (flor no caule, neve na pedra, caixa em cima de caixa)
		local still: { BasePart } = {}
		local more = false
		for _, p in ipairs(loose) do
			local h = half(p)
			local low, high = p.Position - h - Vector3.one * 0.25, p.Position + h
			local rests = false
			for _, b in ipairs(grid[math.floor(p.Position.X / CELL) .. "," .. math.floor(p.Position.Z / CELL)] or {}) do
				if low.X < b.high.X and high.X > b.low.X and low.Z < b.high.Z and high.Z > b.low.Z and low.Y < b.high.Y and (p.Position.Y > (b.low.Y + b.high.Y) / 2 or p.Size.Magnitude < b.size * 0.5) then
					rests = true
					break
				end
			end
			if rests then
				take(p)
				more = true
			else
				table.insert(still, p)
			end
		end
		loose = still
		if not more then
			break
		end
	end
	return list
end

return Cratera
