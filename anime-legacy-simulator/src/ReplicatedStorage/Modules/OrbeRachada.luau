--!strict
-- OrbeRachada (ModuleScript) — ReplicatedStorage > Modules > OrbeRachada
-- A esfera do sopro da Enko e da Bijudama: bola lisa e redonda, roxo quase preto, com manchas macias de fumaça roxa e um contorno fino de luz. O nome ficou de quando ela era rachada.
-- A massa é desenhada duas vezes (malha "Orbe"): a de cima é meio transparente e gira para outro lado, então as manchas se misturam e correm como líquido pesado.
-- Antes de sair ela respira de leve; voando, fica firme. Só desenho; roda no cliente.
-- Uso: local o = OrbeRachada.new(pasta); o.set(posição, diâmetro, vento) a cada quadro; o.destroy().

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local CF = CFrame.new
local GLOW, DARK = Color3.fromRGB(150, 60, 255), Color3.fromRGB(30, 14, 62)

local OrbeRachada = { Glow = GLOW }
export type Orbe = { Core: BasePart, Position: Vector3, set: (at: Vector3, size: number, wind: Vector3) -> (), destroy: () -> () }

function OrbeRachada.preload()
	SeaMesh.pieces("Orbe")
end

local function dress(p: BasePart, name: string, neon: boolean, parent: Instance)
	p.Name = name
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = parent
end
local function ball(name: string, color: Color3, neon: boolean, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Color = color
	dress(p, name, neon, parent)
	return p
end

-- a peça esculpida de raio 1; nil quando o Roblox não liberou a malha
local function carved(pieces: SeaMesh.Pieces, key: string, name: string, neon: boolean, parent: Instance): (BasePart?, Vector3, Vector3)
	local piece = pieces[key]
	if not piece or not piece.part:IsA("MeshPart") then
		return nil, Vector3.zero, Vector3.zero
	end
	local p = SeaMesh.clone(piece, 1, parent)
	dress(p, name, neon, parent)
	return p, piece.size, piece.center
end

function OrbeRachada.new(parent: Instance): Orbe
	local pieces = SeaMesh.pieces("Orbe")
	local layers: { { part: BasePart, size: Vector3, mid: Vector3, scale: number, spin: number } } = {}
	local function layer(key: string, name: string, scale: number, clear: number, spin: number): BasePart?
		local p, size, mid = carved(pieces, key, name, true, parent)
		if p then
			p.Transparency = clear
			table.insert(layers, { part = p, size = size, mid = mid, scale = scale, spin = spin })
		end
		return p
	end
	local mass = layer("Massa", "SphereCore", 1, 0, 0.35) -- devagar: é pesada
	layer("Massa", "SphereMist", 1.006, 0.5, -0.5)
	layer("Borda", "SphereRim", 1, 0, 0)
	layer("Halo", "SphereHalo", 1, 0.95, 0)
	local core: BasePart = mass or ball("SphereCore", DARK, false, parent) -- sem a malha: uma bola escura lisa
	local soft = 0.016
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Shadows = GLOW, 1.6, false
	light.Parent = core
	local orb = { Core = core, Position = Vector3.zero } :: any
	function orb.set(at: Vector3, size: number, wind: Vector3)
		local t = os.clock()
		local r = size / 2
		orb.Position = at
		local flying = wind.Magnitude > 0.05
		soft += ((if flying then 0.006 else 0.016) - soft) * 0.12 -- respira parada, firme no voo
		local lean = CF(at) * CFrame.Angles(0.5 + 0.22 * math.sin(t * 0.7), 0, 0.3 + 0.2 * math.sin(t * 0.53)) -- o eixo bambeia
		local beat = r * (1 + soft * (math.sin(t * 2.3) + 0.5 * math.sin(t * 5.1))) -- respira, sempre redonda
		for i, l in ipairs(layers) do
			local s = beat * l.scale
			l.part.Size = l.size * s
			l.part.CFrame = lean * CFrame.Angles(0, t * l.spin, if i == 2 then 1.9 else 0) * CF(l.mid * s)
		end
		if not mass then
			core.Size, core.CFrame = Vector3.one * size, CF(at)
		end
		light.Range = math.min(60, 14 + size * 3)
	end
	function orb.destroy()
		core:Destroy()
		for _, l in ipairs(layers) do
			l.part:Destroy()
		end
	end
	return orb
end

return OrbeRachada
