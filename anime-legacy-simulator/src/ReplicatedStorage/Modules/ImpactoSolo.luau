--!strict
-- ImpactoSolo (ModuleScript) — ReplicatedStorage > Modules > ImpactoSolo
-- Impacto no chão, igual para todos os golpes fortes: placas do próprio piso que se erguem num anel, rachaduras, pedras e poeira.
-- Só visual e só na tela de cada um: nada do mapa é alterado, tudo afunda e some sozinho. Vale em ladeira e em parede (Normal).
--
-- ImpactoSolo.play({ Position = onde bateu, Radius = raio em studs, ... opcionais:
--   Normal = lado de fora da superfície, Intensity = 0 a 2 (altura das placas), Material e Color = do piso (padrão: os do lugar),
--   Duration = segundos até começar a sumir, Quality = 0 a 1 (padrão: a escolhida nos Gráficos), Glow = cor do calor nas rachaduras })

local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit

local ImpactoSolo = {}
export type Hit = {
	Position: Vector3, Radius: number, Normal: Vector3?, Intensity: number?, Material: Enum.Material?, Color: Color3?,
	Duration: number?, Quality: number?, Glow: Color3?,
}
ImpactoSolo.Max = 130 -- placas ao mesmo tempo na tela; no gráfico baixo, metade
local V, BLACK = Vector3.new, Color3.new(0, 0, 0)
local alive = 0
local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- acha a superfície perto de `at`, ignorando personagens, inimigos e efeitos. Devolve nil se não há chão perto (golpe no ar)
function ImpactoSolo.surface(at: Vector3, down: Vector3?): RaycastResult?
	local dir = (down or V(0, -1, 0)).Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, name in ipairs({ "Enemies", "LocalFx" }) do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(skip, folder)
		end
	end
	for _ = 1, 4 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(at - dir * 2, dir * 10, params)
		local body = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		if not hit then
			return nil
		elseif body and body:FindFirstChildOfClass("Humanoid") then
			table.insert(skip, body)
		else
			return hit
		end
	end
	return nil
end

-- placa do piso: nasce enterrada, salta para fora inclinada e no fim afunda de volta
local function slab(frame: CFrame, angle: number, out: number, size: Vector3, lean: number, material: Enum.Material, color: Color3, hold: number, wait: number)
	alive += 1
	local spin = CFrame.Angles(0, angle, 0)
	local up = frame * spin * CFrame.new(0, size.Z * math.sin(lean) * 0.32, -out) * CFrame.Angles(lean, rand(-0.22, 0.22), rand(-0.16, 0.16))
	local under = up - frame.UpVector * (size.Z * 1.1 + 0.4)
	task.delay(wait, function()
		local p = Instance.new("Part") -- placa de quinas vivas, como piso quebrado
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = size.X > 1.6
		p.Material, p.Color, p.Size, p.CFrame = material, color, size, under
		p.Parent = workspace:FindFirstChild("LocalFx") or workspace
		kit.tween(p, 0.13, { CFrame = up + frame.UpVector * size.Z * 0.12 }, Enum.EasingStyle.Quart)
		task.delay(0.13, kit.tween, p, 0.12, { CFrame = up }, Enum.EasingStyle.Quad)
		task.delay(hold, kit.tween, p, 0.7, { CFrame = under }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(hold + 0.75, function()
			alive -= 1
			p:Destroy()
		end)
	end)
end

-- rachadura em zigue-zague, colada na superfície, que afina até a ponta
local function crack(frame: CFrame, angle: number, from: number, to: number, width: number, color: Color3, glow: Color3?, hold: number)
	local p = V(math.cos(angle), 0, math.sin(angle)) * from
	local steps = math.clamp(math.ceil((to - from) / 2.6), 2, 5)
	for i = 1, steps do
		angle += rand(-0.38, 0.38)
		local len = (to - from) / steps
		local q = p + V(math.cos(angle), 0, math.sin(angle)) * len
		local wide = width * (1 - (i - 1) / steps * 0.75)
		local spot = frame * CFrame.lookAt((p + q) / 2 + V(0, 0.05, 0), q + V(0, 0.05, 0))
		local bed = kit.solid(Enum.PartType.Block, Enum.Material.Slate, color, V(wide, 0.06, len * 1.12), spot, hold + 0.9)
		task.delay(hold, kit.tween, bed, 0.8, { Transparency = 1 })
		if glow and i < steps then
			local heat = kit.solid(Enum.PartType.Block, Enum.Material.Neon, glow, V(wide * 0.34, 0.09, len), spot, hold)
			kit.tween(heat, hold * 0.7, { Color = glow:Lerp(BLACK, 0.8), Size = V(0.04, 0.09, len) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		p = q
	end
end

function ImpactoSolo.play(hit: Hit): boolean
	if not kit.visible(hit.Position) then
		return false
	end
	local found = ImpactoSolo.surface(hit.Position, if hit.Normal then -hit.Normal else nil)
	if not found then
		return false -- no ar ou em cima d'água funda: não inventa chão
	end
	if found.Material == Enum.Material.Water then
		return false
	end
	local quality = math.clamp(hit.Quality or Graphics.Current.Effects, 0.2, 1)
	local power = math.clamp(hit.Intensity or 1, 0.2, 2)
	local radius, hold = math.clamp(hit.Radius, 2, 40), math.clamp(hit.Duration or 2, 0.4, 8)
	local floor = kit.soil(found.Position)
	local material, color = hit.Material or floor.material, hit.Color or floor.color
	local normal = found.Normal
	local side = if math.abs(normal.Y) > 0.99 then V(1, 0, 0) else normal:Cross(V(0, 1, 0)).Unit
	local frame = CFrame.fromMatrix(found.Position, side, normal) * CFrame.Angles(0, math.random() * 6.28, 0)
	local room = math.floor(ImpactoSolo.Max * math.max(quality, 0.5)) - alive
	-- dois anéis: o de dentro com placas pequenas, o de fora com as grandes, abertas como pétalas
	for order, ring in ipairs({ { 0.58, 0.72, 0.34 }, { 1, 1, 0.66 } }) do
		local count = math.min(math.ceil(math.clamp(6 + radius * 0.55, 8, 18) * ring[2] * quality), room)
		room -= count
		for i = 1, count do
			local angle = (i + rand(-0.3, 0.3)) / count * math.pi * 2
			local wide = radius * 6.28 * ring[1] / count * rand(0.55, 1)
			local tall = math.clamp(radius * 0.26 * power * ring[2] * rand(0.6, 1.25), 0.6, 7)
			slab(frame, angle, radius * ring[1] * rand(0.92, 1.08), V(wide, math.clamp(tall * 0.32, 0.3, 1.6), tall), ring[3] * rand(0.75, 1.3), material,
				color:Lerp(BLACK, rand(0.08, 0.34)), hold + rand(0, 0.35), (order - 1) * 0.04 + rand(0, 0.03))
		end
	end
	local count = math.ceil(math.clamp(5 + radius * 0.25, 6, 11) * quality)
	for i = 1, count do
		crack(frame, (i + rand(-0.3, 0.3)) / count * math.pi * 2, radius * 0.1, radius * rand(1.1, 1.65), math.clamp(radius * 0.05, 0.25, 1.1), color:Lerp(BLACK, 0.74), hit.Glow, hold)
	end
	if normal.Y > 0.7 then -- pedras soltas e poeira só onde elas podem cair
		kit.debris(found.Position, radius * 0.5, math.ceil(5 + radius * 0.6), 20 + 14 * power, math.clamp(radius * 0.08, 0.5, 1.8))
		kit.dust(found.Position, radius * 0.8, color)
	else
		kit.smoke(kit.at(kit.anchor(CFrame.new(found.Position + normal * 1.5), 2.6)), radius * 0.5, radius * 0.3, math.ceil(6 * quality), 1.8, color) -- parede solta pó, não fogo
	end
	return true
end

function ImpactoSolo.active(): number
	return alive
end

return ImpactoSolo
