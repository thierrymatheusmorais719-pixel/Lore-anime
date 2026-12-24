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

-- peças do cenário dentro do círculo. `all` = também as que não têm colisão nem raio (folhas, grama), usadas só na tela
function Cratera.pick(ground: Vector3, radius: number, all: boolean): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = roots()
	params.MaxParts = 1500
	params.BruteForceAllSlow = all
	local wide = (radius + 8) * 2
	local list: { BasePart } = {}
	for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(ground + Vector3.new(0, 42, 0)), Vector3.new(wide, 110, wide), params)) do
		local size, at = p.Size, p.Position
		local reach = if LEAF[p.Name] then radius + 8 else radius
		if math.max(size.X, size.Y, size.Z) <= BIG and (at.X - ground.X) ^ 2 + (at.Z - ground.Z) ^ 2 <= reach * reach and not Cratera.keeps(p) then
			table.insert(list, p)
		end
	end
	return list
end

return Cratera
