--!strict
-- FitasBansho (ModuleScript) — ReplicatedStorage > Modules > FitasBansho
-- As quatro fitas pretas e vermelhas das costas do Shinra Banshoman, com FÍSICA: cada uma é uma corrente de pontos presa atrás da gola. O peso puxa para baixo, o ar
-- segura (por isso ficam para trás quando ele corre, sobem quando ele cai e chicoteiam na virada), o vento balança, e elas não atravessam o corpo nem o chão.
-- As da loja do Roblox são uma peça dura só e não balançam; por isso as daqui são feitas na hora. Um laço só para todos os jogadores. Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local V, CF = Vector3.new, CFrame.new
local rgb = Color3.fromRGB

local FitasBansho = {}
FitasBansho.Links = 9 -- pedaços de cada fita
FitasBansho.Link = 0.66 -- comprimento de cada pedaço (a fita inteira passa um pouco dos pés, como uma cauda)
FitasBansho.Far = 170 -- studs: mais longe que isto elas ficam paradas no corpo
local BLACK, RED = rgb(16, 13, 16), rgb(224, 22, 34)
local STEP = 1 / 60 -- a conta é feita sempre neste passo: com FPS baixo ou alto elas balançam igual
-- onde nasce cada fita (no tronco) e para que lado ela abre
local ROOTS = { { V(-0.86, 0.92, 0.56), -0.62 }, { V(-0.34, 0.86, 0.62), -0.2 }, { V(0.34, 0.86, 0.62), 0.2 }, { V(0.86, 0.92, 0.56), 0.62 } }
local WIDTH = { 0.34, 0.44, 0.54, 0.62, 0.68, 0.7, 0.66, 0.52, 0.36 }

type Band = { p: { Vector3 }, old: { Vector3 }, parts: { BasePart }, wide: { number }, base: Vector3, open: number }
type Set = { char: Model, torso: BasePart, folder: Model, bands: { Band }, spare: number, clock: number, near: boolean }
local sets: { [Model]: Set } = {}

--------------------------------------------------------------------------------
-- PEÇAS: chapa preta com pinceladas vermelhas em relevo dos dois lados. Quatro desenhos de miolo e uma ponta
--------------------------------------------------------------------------------
-- cada pincelada: polígono convexo em x (-0,5 a 0,5) e y (-0,5 em cima a 0,5 embaixo)
local MARKS: { { { Vector2 } } } = {
	{ { Vector2.new(-0.34, -0.36), Vector2.new(0.34, -0.42), Vector2.new(0.3, -0.24), Vector2.new(-0.3, -0.18) }, { Vector2.new(-0.1, -0.3), Vector2.new(0.08, -0.3), Vector2.new(0.14, 0.42), Vector2.new(-0.12, 0.36) }, { Vector2.new(-0.36, 0.12), Vector2.new(0.36, 0.04), Vector2.new(0.34, 0.18), Vector2.new(-0.3, 0.26) } },
	{ { Vector2.new(-0.36, -0.4), Vector2.new(-0.18, -0.44), Vector2.new(0.36, 0.3), Vector2.new(0.2, 0.4) }, { Vector2.new(0.18, -0.4), Vector2.new(0.36, -0.34), Vector2.new(-0.18, 0.42), Vector2.new(-0.36, 0.34) } },
	{ { Vector2.new(-0.36, -0.42), Vector2.new(-0.2, -0.42), Vector2.new(-0.22, 0.4), Vector2.new(-0.34, 0.34) }, { Vector2.new(0.2, -0.38), Vector2.new(0.36, -0.42), Vector2.new(0.34, 0.4), Vector2.new(0.22, 0.42) }, { Vector2.new(-0.24, -0.2), Vector2.new(0.24, -0.26), Vector2.new(0.24, -0.08), Vector2.new(-0.24, -0.04) }, { Vector2.new(-0.24, 0.16), Vector2.new(0.24, 0.1), Vector2.new(0.24, 0.26), Vector2.new(-0.24, 0.32) } },
	{ { Vector2.new(0, -0.44), Vector2.new(0.34, 0), Vector2.new(0, 0.12), Vector2.new(-0.34, 0) }, { Vector2.new(-0.36, 0.2), Vector2.new(0.36, 0.16), Vector2.new(0.28, 0.34), Vector2.new(-0.26, 0.42) } },
}
local molds: { BasePart } = {}
local tip: BasePart? = nil
local baked = false
local function plate(marks: { { Vector2 } }, point: boolean): BasePart
	local m = assert(AssetService:CreateEditableMesh())
	local function face(list: { Vector3 }, color: Color3, back: boolean)
		local ids, tint = {}, m:AddColor(color, 1)
		for i, p in ipairs(list) do
			ids[i] = m:AddVertex(p)
		end
		for i = 2, #ids - 1 do
			local f = if back then m:AddTriangle(ids[1], ids[i + 1], ids[i]) else m:AddTriangle(ids[1], ids[i], ids[i + 1])
			m:SetFaceColors(f, { tint, tint, tint })
		end
	end
	-- a chapa: contorno um pouco rasgado, para as emendas não parecerem uma escada
	local rim = if point then { V(-0.5, 0.5, 0), V(0.5, 0.5, 0), V(0.42, 0.1, 0), V(0.2, -0.2, 0), V(0.06, -0.56, 0), V(-0.12, -0.24, 0), V(-0.44, 0.04, 0) }
		else { V(-0.5, 0.56, 0), V(0.5, 0.56, 0), V(0.53, 0.1, 0), V(0.49, -0.56, 0), V(-0.5, -0.56, 0), V(-0.47, -0.08, 0) }
	for _, z in ipairs({ -0.5, 0.5 }) do
		local list = {}
		for i, p in ipairs(rim) do
			list[i] = V(p.X, p.Y, z)
		end
		face(list, BLACK, z < 0)
		for _, mark in ipairs(marks) do
			local red = {}
			for i, q in ipairs(mark) do
				red[#mark + 1 - i] = V(q.X, -q.Y, z * 1.3)
			end
			face(red, RED, z < 0)
		end
	end
	for i, p in ipairs(rim) do
		local q = rim[i % #rim + 1]
		face({ V(p.X, p.Y, -0.5), V(q.X, q.Y, -0.5), V(q.X, q.Y, 0.5), V(p.X, p.Y, 0.5) }, BLACK, false)
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(m), { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.DoubleSided = true
	return part
end
local function bake()
	if baked then
		return
	end
	baked = true
	local ok, why = pcall(function()
		for i, marks in ipairs(MARKS) do
			molds[i] = plate(marks, false)
		end
		tip = plate({ { Vector2.new(-0.26, -0.36), Vector2.new(0.26, -0.4), Vector2.new(0.04, 0.2) } }, true)
	end)
	if not ok then -- sem malha: chapas simples, uma sim e outra não com o vermelho por cima
		warn("[Fitas] sem malha editável, ficam lisas: " .. tostring(why))
		table.clear(molds)
		tip = nil
	end
end
local function tidy(p: BasePart, parent: Instance)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = true, false, false, false, false, true
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
end
local function piece(k: number, i: number, parent: Instance): BasePart
	local mold = if i == FitasBansho.Links then tip else molds[(k * 3 + i) % math.max(1, #molds) + 1]
	local p: BasePart
	if mold then
		p = mold:Clone()
		p.Color = Color3.new(1, 1, 1)
	else
		p = Instance.new("Part")
		p.Color = if i % 2 == 0 then RED else BLACK
	end
	p.Name = "Fita" .. k .. "_" .. i
	p.Size = V(WIDTH[i] or 0.5, FitasBansho.Link * 1.14, 0.05)
	tidy(p, parent)
	return p
end

--------------------------------------------------------------------------------
-- FÍSICA
--------------------------------------------------------------------------------
-- para onde cada ponto quer ir quando está parado: sai da gola para trás, abre em leque e cai
local function rest(frame: CFrame, band: Band, i: number): Vector3
	local k = i / FitasBansho.Links
	local down = FitasBansho.Link * i
	return frame * (band.base + V(band.open * down * (0.95 - 0.2 * k), -down * (0.42 + 0.26 * k), down * 0.45 * (1 - 0.3 * k) + 0.25))
end
local function solve(s: Set, frame: CFrame, floor: number, dt: number)
	local links, long = FitasBansho.Links, FitasBansho.Link
	s.clock += dt
	local wind = frame:VectorToWorldSpace(V(math.noise(s.clock * 0.7, 3.1) * 9, 0, 3 + math.noise(s.clock * 0.9, 8.4) * 6))
	for k, band in ipairs(s.bands) do
		local p, old = band.p, band.old
		p[0], old[0] = frame * band.base, frame * band.base
		for i = 1, links do
			local here = p[i]
			local speed = (here - old[i]) / dt
			local flap = frame.RightVector * math.sin(s.clock * (2.1 + k * 0.23) - i * 0.62 + k * 1.7) * (1.6 + i * 0.75) -- a onda que desce pela fita
			local pull = V(0, -20, 0) + (wind + flap - speed) * 2.3 + (rest(frame, band, i) - here) * (24 - i * 1.5)
			old[i] = here
			p[i] = here + speed * dt * 0.985 + pull * dt * dt
		end
		for _ = 1, 4 do -- o tecido não estica
			for i = 1, links do
				local a, b = p[i - 1], p[i]
				local gap = b - a
				local far = math.max(gap.Magnitude, 0.001)
				local fix = gap * ((far - long) / far)
				if i == 1 then
					p[i] = b - fix
				else
					p[i - 1], p[i] = a + fix * 0.5, b - fix * 0.5
				end
			end
		end
		for i = 1, links do -- nem entra no corpo nem no chão
			local at = frame:PointToObjectSpace(p[i])
			if math.abs(at.X) < 1.3 and at.Y > -3 and at.Y < 1.4 and at.Z < 0.62 and at.Z > -1.4 then
				p[i] = frame * V(at.X, at.Y, 0.62)
			end
			if p[i].Y < floor then
				p[i] = V(p[i].X, floor, p[i].Z)
				old[i] = p[i]:Lerp(old[i], 0.6)
			end
		end
	end
end
local function draw(s: Set, frame: CFrame)
	for k, band in ipairs(s.bands) do
		for i, part in ipairs(band.parts) do
			local a, b = band.p[i - 1], band.p[i]
			local down = (b - a).Unit
			local across = frame.RightVector * math.cos(band.open * 0.7) + frame.LookVector * math.sin(band.open * 0.7)
			across -= down * across:Dot(down)
			if across.Magnitude > 0.05 and down == down then
				across = across.Unit
				part.CFrame = CFrame.fromMatrix((a + b) / 2, across, -down) * CF(0, 0, (k + i) % 2 * 0.006)
			end
		end
	end
end
FitasBansho.solve, FitasBansho.draw = solve, draw

local function floorOf(s: Set, frame: CFrame): number
	local hum = s.char:FindFirstChildOfClass("Humanoid")
	return if hum and hum.FloorMaterial == Enum.Material.Air then -1e6 else frame.Position.Y - 2.92
end

function FitasBansho.off(char: Model)
	local s = sets[char]
	if s then
		sets[char] = nil
		s.folder:Destroy()
	end
end
-- veste. `burst` = elas nascem num chicote para cima, como no meio da cena
function FitasBansho.on(char: Model, burst: boolean?)
	if sets[char] then
		return
	end
	local torso = char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	bake()
	if sets[char] or not char.Parent then -- a malha demora um instante: alguém pode ter vestido antes
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "FitasBansho"
	local s: Set = { char = char, torso = torso, folder = folder, bands = {}, spare = 0, clock = math.random() * 20, near = true }
	local frame = torso.CFrame
	for k, r in ipairs(ROOTS) do
		local band: Band = { p = {}, old = {}, parts = {}, wide = WIDTH, base = r[1] :: Vector3, open = r[2] :: number }
		band.p[0] = frame * band.base
		band.old[0] = band.p[0]
		for i = 1, FitasBansho.Links do
			band.p[i] = rest(frame, band, i)
			band.old[i] = band.p[i] - (if burst then (V(0, 0.32, 0) + frame:VectorToWorldSpace(V(band.open * 0.5, 0, 0.22))) * (i / FitasBansho.Links) else Vector3.zero)
			band.parts[i] = piece(k, i, folder)
		end
		s.bands[k] = band
	end
	folder.Parent = char
	sets[char] = s
	draw(s, frame)
end
function FitasBansho.has(char: Model): boolean
	return sets[char] ~= nil
end
function FitasBansho.points(char: Model): { { Vector3 } }? -- para os testes
	local s = sets[char]
	local list = {}
	for k, band in ipairs(if s then s.bands else {}) do
		list[k] = band.p
	end
	return if s then list else nil
end

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	for char, s in pairs(sets) do
		if not char.Parent or not s.torso.Parent then
			FitasBansho.off(char)
			continue
		end
		local frame = s.torso.CFrame
		local far = camera ~= nil and (camera.CFrame.Position - frame.Position).Magnitude or 0
		local seen = far < FitasBansho.Far and not (far < 1.6)
		if seen ~= s.near then
			s.near = seen
			for _, band in ipairs(s.bands) do
				for i, part in ipairs(band.parts) do
					part.LocalTransparencyModifier = if seen then 0 else 1
					band.p[i] = rest(frame, band, i)
					band.old[i] = band.p[i]
				end
			end
		end
		if not seen then
			continue
		end
		if (s.bands[1].p[0] - frame * s.bands[1].base).Magnitude > 14 then -- teleporte: elas vão junto, sem esticar pelo mapa
			for _, band in ipairs(s.bands) do
				for i = 1, FitasBansho.Links do
					band.p[i] = rest(frame, band, i)
					band.old[i] = band.p[i]
				end
			end
		end
		s.spare = math.min(s.spare + dt, STEP * 4)
		local floor = floorOf(s, frame)
		while s.spare >= STEP do
			s.spare -= STEP
			solve(s, frame, floor, STEP)
		end
		for _, band in ipairs(s.bands) do
			band.p[0] = frame * band.base
		end
		draw(s, frame)
	end
end)

return FitasBansho
