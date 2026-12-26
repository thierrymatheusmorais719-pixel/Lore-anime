--!strict
-- OrbeRachada (ModuleScript) — ReplicatedStorage > Modules > OrbeRachada
-- O sopro da raposa Enko: bola preta com rachaduras roxas e fogo roxo próprio. Tudo esculpido (malha "Orbe"): a casca preta gira em volta de uma
-- bola acesa, que só aparece nas rachaduras, e as chamas em volume crescem, tremem e deitam para trás de quem voa. Só desenho; roda no cliente.
-- Uso: local o = OrbeRachada.new(pasta); o.set(posição, diâmetro, vento) a cada quadro; o.destroy().

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local V, CF = Vector3.new, CFrame.new
local GLOW, BLACK = Color3.fromRGB(176, 60, 255), Color3.fromRGB(14, 10, 20)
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
	local shell, shellSize, shellMid = carved(pieces, "Casca", "SphereCore", false, parent)
	local heart = ball("SphereHeart", GLOW, true, parent)
	local core: BasePart = shell or ball("SphereCore", BLACK, false, parent)
	local flames: { { part: BasePart, size: Vector3, mid: Vector3, dir: Vector3, seed: number, tall: number } } = {}
	for i = 1, FLAMES do
		local p, size, mid = carved(pieces, "Chama" .. ((i - 1) % 3 + 1), "SphereFlame", true, parent)
		if p then
			local z = 1 - 2 * (i - 0.5) / FLAMES
			local a, r = i * 2.39996, math.sqrt(1 - z * z)
			table.insert(flames, { part = p, size = size, mid = mid, dir = V(math.cos(a) * r, z, math.sin(a) * r), seed = i * 1.7, tall = 0.75 + (i * 7 % 5) * 0.12 })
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
		local spin = CF(at) * CFrame.Angles(t * 0.9, t * 1.4, t * 0.5)
		if shell then
			core.Size = shellSize * r
			core.CFrame = spin * CF(shellMid * r)
		else
			core.Size = Vector3.one * size
			core.CFrame = spin
		end
		heart.Size = Vector3.one * size * (0.9 + 0.012 * math.sin(t * 17)) -- por baixo da casca: a luz pulsa
		heart.CFrame = spin
		light.Range = math.min(60, 14 + size * 3)
		for _, f in ipairs(flames) do
			local beat = 0.5 + 0.5 * math.sin(t * 9 + f.seed * 3)
			local out = CFrame.Angles(0, t * 0.8, 0) * f.dir
			local up = out * 0.8 + V(0, 0.75, 0) + out:Cross(V(0, 1, 0)) * 0.35 + wind * 1.5 -- sobe, torce para o lado e deita com o vento
			up = if up.Magnitude > 0.05 then up.Unit else V(0, 1, 0)
			local tall = r * f.tall * (0.75 + 0.45 * beat) * (1 + wind.Magnitude * 0.9)
			local wide = r * (1 + 0.2 * math.sin(t * 13 + f.seed))
			local x = up:Cross(V(0.31, 0.2, 0.93)).Unit
			local base = at + out * r * 0.84
			f.part.Size = V(f.size.X * wide, f.size.Y * tall, f.size.Z * wide)
			f.part.CFrame = CFrame.fromMatrix(base, x, up) * CFrame.Angles(0, t * 3 + f.seed, 0) * CF(f.mid.X * wide, f.mid.Y * tall, f.mid.Z * wide)
		end
	end
	function orb.destroy()
		core:Destroy()
		heart:Destroy()
		for _, f in ipairs(flames) do
			f.part:Destroy()
		end
	end
	return orb
end

return OrbeRachada
