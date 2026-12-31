--!strict
-- OrbeRachada (ModuleScript) — ReplicatedStorage > Modules > OrbeRachada
-- A esfera do sopro da Enko e da Bijudama: massa preta e branca (80% e 20%), densa e líquida, com um núcleo roxo aceso no meio. O nome ficou de quando ela era rachada.
-- Tudo esculpido (malha "Orbe") e virado para dentro: de qualquer lado se vê o fundo preto, os filetes soltos dele e o núcleo na frente.
-- Os filetes correm todos em volta do mesmo eixo e as duas paredes, onduladas, giram ao contrário: a borda incha e murcha como líquido pesado. Antes de sair ela balança mole; voando, fica esticada e firme.
-- Voando, ganha línguas de fogo roxo deitadas para trás. Só desenho; roda no cliente.
-- Uso: local o = OrbeRachada.new(pasta); o.set(posição, diâmetro, vento) a cada quadro; o.destroy().

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local V, CF = Vector3.new, CFrame.new
local GLOW, BLACK = Color3.fromRGB(176, 60, 255), Color3.fromRGB(14, 10, 20)
local HEART = Color3.fromRGB(142, 58, 255)
local FLAMES = 18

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
	local wall = layer("Parede", "SphereCore", 1, 0, 0.35) -- devagar: é pesada
	layer("Parede", "SphereCore", 1.035, 0, -0.28)
	layer("Fios", "SphereThread", 1, 0, 0.8)
	layer("Fios", "SphereThread", 0.82, 0, 1.25) -- mais perto do núcleo corre mais depressa, como num ralo
	layer("Brilho", "SphereGlow", 1, 0.86, 0)
	layer("Halo", "SphereHalo", 1, 0.95, 0)
	local heart = ball("SphereHeart", HEART, true, parent)
	local core: BasePart = wall or ball("SphereCore", BLACK, false, parent)
	if not wall then
		core.Transparency = 0.35 -- sem a malha: uma bola escura que deixa ver o núcleo
	end
	local flames: { { part: BasePart, size: Vector3, mid: Vector3, dir: Vector3, seed: number, tall: number } } = {}
	local lit, soft = false, 0.055
	local function ignite() -- só quem voa tem fogo: parada, a esfera é lisa
		lit = true
		for i = 1, FLAMES do
			local p, size, mid = carved(pieces, "Chama" .. ((i - 1) % 3 + 1), "SphereFlame", true, parent)
			if p then
				local z = 1 - 2 * (i - 0.5) / FLAMES
				local a, r = i * 2.39996, math.sqrt(1 - z * z)
				table.insert(flames, { part = p, size = size, mid = mid, dir = V(math.cos(a) * r, z, math.sin(a) * r), seed = i * 1.7, tall = 0.75 + (i * 7 % 5) * 0.12 })
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Shadows = GLOW, 1.6, false
	light.Parent = core
	local orb = { Core = core, Position = Vector3.zero } :: any
	function orb.set(at: Vector3, size: number, wind: Vector3)
		local t = os.clock()
		local r = size / 2
		orb.Position = at
		local flying = wind.Magnitude > 0.05
		soft += ((if flying then 0.012 else 0.055) - soft) * 0.12 -- mole parada, firme no voo
		local lean = CF(at) * CFrame.Angles(0.5 + 0.22 * math.sin(t * 0.7), 0, 0.3 + 0.2 * math.sin(t * 0.53)) -- o eixo do redemoinho bambeia
		for i, l in ipairs(layers) do
			local s = r * l.scale
			local bend = Vector3.one -- incha de um lado e aperta do outro, sem mudar de volume
			if l.part.Transparency == 0 then
				local a, b = soft * math.sin(t * 2.3 + i), soft * math.sin(t * 1.7 + i * 2.1)
				bend = V(1 + a, 1 + b, 1 - a - b)
			end
			l.part.Size = l.size * bend * s
			l.part.CFrame = lean * CFrame.Angles(0, t * l.spin + i * 2, 0) * CF(l.mid * bend * s)
		end
		if not wall then
			core.Size, core.CFrame = Vector3.one * size, CF(at)
		end
		heart.Size = Vector3.one * size * (0.15 + 0.01 * math.sin(t * 17)) -- o núcleo pulsa
		heart.CFrame = CF(at)
		light.Range = math.min(60, 14 + size * 3)
		if flying and not lit then
			ignite()
		end
		for _, f in ipairs(flames) do
			local beat = 0.5 + 0.5 * math.sin(t * 9 + f.seed * 3)
			local out = CFrame.Angles(0, t * 0.8, 0) * f.dir
			if flying then -- o fogo nasce só atrás: a frente e os lados da esfera ficam à vista
				local ahead = out:Dot(wind)
				out = ((if ahead < 0 then out - wind * (2 * ahead) else out) * 0.75 + wind * 0.8).Unit
			end
			local up = out * 0.8 + V(0, 0.75, 0) + out:Cross(V(0, 1, 0)) * 0.35 + wind * 1.5 -- sobe, torce para o lado e deita com o vento
			up = if up.Magnitude > 0.05 then up.Unit else V(0, 1, 0)
			local tall = r * f.tall * (0.75 + 0.45 * beat) * (1 + wind.Magnitude * 0.5)
			local wide = r * (0.7 + 0.2 * math.sin(t * 13 + f.seed))
			local x = up:Cross(V(0.31, 0.2, 0.93)).Unit
			local base = at + out * r * 1.02
			f.part.Transparency = if flying then 0 else 1
			f.part.Size = V(f.size.X * wide, f.size.Y * tall, f.size.Z * wide)
			f.part.CFrame = CFrame.fromMatrix(base, x, up) * CFrame.Angles(0, t * 3 + f.seed, 0) * CF(f.mid.X * wide, f.mid.Y * tall, f.mid.Z * wide)
		end
	end
	function orb.destroy()
		core:Destroy()
		heart:Destroy()
		for _, l in ipairs(layers) do
			l.part:Destroy()
		end
		for _, f in ipairs(flames) do
			f.part:Destroy()
		end
	end
	return orb
end

return OrbeRachada
