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
	-- a borda: traços acesos em volta, encostados no chão
	local count = math.clamp(math.floor(radius * 1.1), 14, 32)
	for i = 1, count do
		local turn = CF(spot + V(0, 0.8, 0)) * CFrame.Angles(0, i / count * 2 * math.pi, 0)
		shape(parent, "Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, 0, V(2 * math.pi * radius / count * 0.62, 0.5, math.clamp(radius * 0.04, 0.5, 1.6)), turn * CF(0, 0, -radius), time)
	end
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

-- faixa na água: pedaços que sobem e descem com a onda, para o aviso nunca ficar escondido. `surface(x, z)` = altura da água
function GroundWarn.waterLane(parent: Instance, from: Vector3, goal: Vector3, width: number, time: number, surface: (number, number) -> number)
	local rel = (goal - from) * FLAT
	local long = rel.Magnitude
	if long < 1 then
		return
	end
	local dir = rel.Unit
	local side = V(-dir.Z, 0, dir.X)
	local count = math.ceil(long / 6)
	local step = long / count
	type Strip = { part: Part, along: number, off: number }
	local strips: { Strip } = {}
	for i = 1, count do
		for _, look in ipairs({ { 0, width * 0.86, 0.6 }, { -width / 2, 1.1, 0.05 }, { width / 2, 1.1, 0.05 } }) do
			local p = shape(parent, "Warning", Enum.PartType.Block, DANGER, Enum.Material.Neon, look[3], V(look[2], 0.5, step + 0.6), CF(from), time)
			table.insert(strips, { part = p, along = (i - 0.5) * step, off = look[1] })
		end
	end
	local start = os.clock()
	task.spawn(function()
		while os.clock() - start < time and parent.Parent do
			local k = (os.clock() - start) / time
			local parts, frames = {}, {}
			for _, s in ipairs(strips) do
				local at = from + dir * s.along + side * s.off
				local h0, h1 = surface(at.X - dir.X * 3, at.Z - dir.Z * 3), surface(at.X + dir.X * 3, at.Z + dir.Z * 3)
				local a, b = V(at.X, h0 + 1, at.Z), V(at.X, h1 + 1, at.Z) + dir * 6
				table.insert(parts, s.part)
				table.insert(frames, CFrame.lookAt((a + V(b.X - dir.X * 6, b.Y, b.Z - dir.Z * 6)) / 2, (a + V(b.X - dir.X * 6, b.Y, b.Z - dir.Z * 6)) / 2 + (b - a)))
				if s.off == 0 then -- o miolo acende do tubarão para a frente; chega ao fim na hora do bote
					s.part.Color = if s.along / long <= k then FIRE else DANGER
					s.part.Transparency = if s.along / long <= k then 0.35 else 0.75
				end
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			task.wait()
		end
	end)
end

return GroundWarn
