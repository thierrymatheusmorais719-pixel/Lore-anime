--!strict
-- GroundWarn (ModuleScript) — ReplicatedStorage > Modules > GroundWarn
-- Avisos vermelhos no chão ou na água (só desenho, no CLIENTE). A borda mostra onde o golpe vai pegar; o miolo cresce e
-- encosta na borda exatamente na hora do golpe. Usado pela raposa Enko e pelos tubarões.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local GroundWarn = {}
local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local FLAT = V(1, 0, 1)
local FIRE, DANGER = rgb(255, 128, 40), rgb(255, 60, 40)
local LYING = CFrame.Angles(0, 0, math.rad(90)) -- cilindro deitado

function GroundWarn.shape(parent: Instance, name: string, kind: Enum.PartType, color: Color3, material: Enum.Material, transparency: number, size: Vector3, cf: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = kind
	p.Color, p.Material, p.Transparency = color, material, transparency
	p.Size, p.CFrame = size, cf
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = parent
	Debris:AddItem(p, life)
	return p
end
local shape = GroundWarn.shape

local function grow(p: BasePart, time: number, goal: { [string]: any })
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Linear), goal):Play()
end

function GroundWarn.circle(parent: Instance, spot: Vector3, radius: number, time: number)
	local cf = CF(spot + V(0, 0.7, 0)) * LYING
	shape(parent, "Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.ForceField, 0, V(7, radius * 2, radius * 2), cf + V(0, 2.4, 0), time)
	shape(parent, "Warning", Enum.PartType.Cylinder, DANGER, Enum.Material.Neon, 0.86, V(0.3, radius * 2, radius * 2), cf, time)
	local core = shape(parent, "Warning", Enum.PartType.Cylinder, FIRE, Enum.Material.Neon, 0.62, V(0.44, 2, 2), cf, time)
	grow(core, time, { Size = V(0.44, radius * 2, radius * 2) })
end

-- faixa reta de `from` até `goal`
function GroundWarn.lane(parent: Instance, from: Vector3, goal: Vector3, width: number, time: number)
	local long = ((goal - from) * FLAT).Magnitude
	if long < 1 then
		return
	end
	local cf = CFrame.lookAt(from + V(0, 0.8, 0), goal + V(0, 0.8, 0))
	shape(parent, "Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0.82, V(width, 0.3, long), cf * CF(0, 0, -long / 2), time)
	local core = shape(parent, "Warning", Enum.PartType.Block, FIRE, Enum.Material.Neon, 0.55, V(width * 0.86, 0.44, 1), cf, time)
	grow(core, time, { Size = V(width * 0.86, 0.44, long), CFrame = cf * CF(0, 0, -long / 2) })
	for side = -1, 1, 2 do
		shape(parent, "Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0.1, V(0.5, 0.6, long), cf * CF(side * width / 2, 0, -long / 2), time)
	end
end

return GroundWarn
