--!strict
-- Hitbox (ModuleScript) — ServerScriptService > Combat > Hitbox
-- Área de acerto conferida no SERVIDOR com OverlapParams + GetPartBoundsInBox. Devolve os modelos tocados, sem repetir.
-- Para enxergar as caixas no Studio: Workspace > Properties > Attributes > MostrarHitboxes = true.

local Debris = game:GetService("Debris")
local Hitbox = {}

local folder = workspace:FindFirstChild("Hitboxes")
if not folder then
	local f = Instance.new("Folder")
	f.Name = "Hitboxes"
	f.Parent = workspace
	folder = f
end

local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.MaxParts = 200

local function show(cf: CFrame, size: Vector3)
	local p = Instance.new("Part")
	p.Name = "Hitbox"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.ForceField
	p.Color = Color3.fromRGB(255, 60, 60)
	p.Transparency = 0.5
	p.Size, p.CFrame = size, cf
	p.Parent = folder
	Debris:AddItem(p, 0.25)
end

-- modelos que são filhos diretos de `parent` e encostam na caixa
function Hitbox.box(cf: CFrame, size: Vector3, parent: Instance): { Model }
	if workspace:GetAttribute("MostrarHitboxes") == true then
		show(cf, size)
	end
	params.FilterDescendantsInstances = { parent }
	local seen: { [Model]: boolean } = {}
	local list: { Model } = {}
	for _, part in ipairs(workspace:GetPartBoundsInBox(cf, size, params)) do
		local top: Instance? = part
		while top and top.Parent ~= parent do
			top = top.Parent
		end
		if top and top:IsA("Model") and not seen[top] then
			seen[top] = true
			table.insert(list, top)
		end
	end
	return list
end

return Hitbox
