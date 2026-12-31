--!strict
-- MaeBansho (ModuleScript) — ReplicatedStorage > Modules > MaeBansho
-- O corpo da mãe do Shinra na forma de chama: placas de carvão empilhadas, os ossos grandes do rosto, a faixa vinho e as duas fileiras de dentes largos.
-- Cada parte do corpo é UMA malha feita na hora (EditableMesh), com a cor pintada em cada ponto. Quem veste é o AtoresBansho. Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local TAU = math.pi * 2
local MaeBansho = {}
local COAL, EDGE, GROOVE = rgb(92, 85, 87), rgb(136, 127, 124), rgb(18, 14, 18)
local WINE, WINE_EDGE = rgb(120, 40, 52), rgb(164, 68, 78)
local BONE, BONE_DARK = rgb(214, 210, 180), rgb(134, 130, 108)
local TOOTH, GUM = rgb(244, 238, 212), rgb(120, 112, 100)

type Mold = { part: BasePart, mid: Vector3 }
local molds: { [string]: Mold } = {}
local baked = false

local function sculpt(fn: (any, (Vector3) -> number) -> ()): Mold
	local m = assert(AssetService:CreateEditableMesh()) :: any
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	fn(m, function(at)
		lo, hi = lo:Min(at), hi:Max(at)
		return m:AddVertex(at)
	end)
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(m), { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.DoubleSided, p.Color, p.Material = true, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
	p.Size = hi - lo
	return { part = p, mid = (lo + hi) / 2 }
end

type Plates = { wide: number, deep: number, top: number, low: number, n: number, seed: number, wine: ((number) -> boolean)?, shape: ((number) -> number)? }
-- pilha de placas: cada uma alarga para baixo, tem a beirada clara e um vão escuro antes da próxima
local function plates(o: Plates): Mold
	local rock = Random.new(o.seed)
	return sculpt(function(m, vertex)
		local around = 20
		local rows: { { ids: { number }, colors: { number } } } = {}
		local function row(y: number, grow: number, tilt: Vector3, color: Color3)
			local ids, colors = {}, {}
			for i = 0, around - 1 do
				local a = i / around * TAU
				local c, s = math.cos(a), math.sin(a)
				local x = math.sign(c) * math.abs(c) ^ 0.5 * o.wide / 2 * grow
				local z = math.sign(s) * math.abs(s) ^ 0.5 * o.deep / 2 * grow
				local chip = math.noise(i * 0.9, y * 5, o.seed) -- lascada: nenhuma beirada é reta
				ids[i] = vertex(V(x * (1 + chip * 0.05), y + x * tilt.X + z * tilt.Z + chip * 0.05, z * (1 + chip * 0.05)))
				colors[i] = m:AddColor(color:Lerp(GROOVE, math.clamp(chip * 0.5 + 0.08, 0, 0.35)), 1)
			end
			table.insert(rows, { ids = ids, colors = colors })
		end
		local high = (o.top - o.low) / o.n
		for k = 1, o.n do
			local t = (k - 0.5) / o.n
			local form = if o.shape then o.shape(t) else 1
			local wine = o.wine ~= nil and (o.wine :: any)(t)
			local body, edge = if wine then WINE else COAL:Lerp(GROOVE, rock:NextNumber(0, 0.22)), if wine then WINE_EDGE else EDGE
			local tilt = V(rock:NextNumber(-0.07, 0.07), 0, rock:NextNumber(-0.07, 0.07))
			local y, puff = o.top - (k - 1) * high, form * rock:NextNumber(0.97, 1.06)
			row(y, puff * 0.86, tilt, GROOVE)
			row(y - high * 0.08, puff * 0.96, tilt, body)
			row(y - high * 0.62, puff * 1.02, tilt, body)
			row(y - high * 0.82, puff * 1.06, tilt, edge)
			row(y - high * 0.94, puff * 1.03, tilt, body:Lerp(GROOVE, 0.4))
			row(y - high, puff * 0.84, tilt, GROOVE)
		end
		for r = 1, #rows - 1 do
			local a, b = rows[r], rows[r + 1]
			for i = 0, around - 1 do
				local n = (i + 1) % around
				m:SetFaceColors(m:AddTriangle(a.ids[i], a.ids[n], b.ids[n]), { a.colors[i], a.colors[n], b.colors[n] })
				m:SetFaceColors(m:AddTriangle(a.ids[i], b.ids[n], b.ids[i]), { a.colors[i], b.colors[n], b.colors[i] })
			end
		end
		for _, e in ipairs({ { rows[1], 0.1 }, { rows[#rows], -0.05 } } :: { any }) do -- as tampas
			local y = if e[2] > 0 then o.top + 0.06 else o.low - 0.03
			local middle, tint = vertex(V(0, y, 0)), m:AddColor(COAL, 1)
			for i = 0, around - 1 do
				local n = (i + 1) % around
				local f = if e[2] > 0 then m:AddTriangle(middle, e[1].ids[n], e[1].ids[i]) else m:AddTriangle(middle, e[1].ids[i], e[1].ids[n])
				m:SetFaceColors(f, { tint, tint, tint })
			end
		end
	end)
end

-- osso lascado: um caroço de faces grandes, cada face de um tom. `hollow` = tem a órbita escura na frente
local function bone(size: Vector3, seed: number, hollow: boolean): Mold
	local rock = Random.new(seed)
	return sculpt(function(m, vertex)
		local around, rows = 10, 6
		local ids: { { number } }, spots: { { Vector3 } } = {}, {}
		for r = 0, rows do
			ids[r], spots[r] = {}, {}
			local lat = r / rows * math.pi -- 0 = a frente (−Z), pi = atrás
			for i = 0, around - 1 do
				local a = i / around * TAU + r % 2 * 0.3
				local j = if r == 0 or r == rows then 1 else rock:NextNumber(0.92, 1.08)
				local deep = -math.cos(lat)
				if hollow and r <= 1 then
					deep = if r == 0 then -0.25 else -0.42 -- afunda: a órbita
				end
				local wide = if hollow and r == 1 then 0.56 elseif hollow and r == 2 then 0.8 else math.sin(lat)
				local spot = V(math.cos(a) * wide * size.X / 2 * j, math.sin(a) * wide * size.Y / 2 * j, deep * size.Z / 2)
				spots[r][i], ids[r][i] = spot, vertex(spot)
			end
		end
		for r = 0, rows - 1 do
			for i = 0, around - 1 do
				local n = (i + 1) % around
				local up = spots[r][i].Y / size.Y + 0.5
				local tone = if hollow and r == 0 then GROOVE elseif hollow and r == 1 then BONE_DARK:Lerp(GROOVE, 0.55) else BONE_DARK:Lerp(BONE, math.clamp(up * 0.75 + rock:NextNumber(0, 0.35), 0, 1))
				local c = m:AddColor(tone, 1)
				m:SetFaceColors(m:AddTriangle(ids[r][i], ids[r + 1][i], ids[r + 1][n]), { c, c, c })
				m:SetFaceColors(m:AddTriangle(ids[r][i], ids[r + 1][n], ids[r][n]), { c, c, c })
			end
		end
	end)
end

-- as duas fileiras de dentes, que dão a volta até a bochecha
local function teeth(): Mold
	local rock = Random.new(9)
	return sculpt(function(m, vertex)
		local function block(at: CFrame, size: Vector3, color: Color3)
			local face, side = m:AddColor(color, 1), m:AddColor(color:Lerp(GUM, 0.7), 1)
			local ids = {}
			for i, s in ipairs({ { 0.5, 1 }, { 0.42, -1 } }) do -- fundo inteiro e frente chanfrada
				for _, q in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
					ids[#ids + 1] = vertex(at * V(q[1] * size.X * s[1], q[2] * size.Y * s[1], s[2] * size.Z * 0.5))
				end
				if i == 2 then
					m:SetFaceColors(m:AddTriangle(ids[5], ids[7], ids[6]), { face, face, face })
					m:SetFaceColors(m:AddTriangle(ids[5], ids[8], ids[7]), { face, face, face })
				end
			end
			for k = 1, 4 do
				local n = k % 4 + 1
				m:SetFaceColors(m:AddTriangle(ids[k], ids[k + 4], ids[n + 4]), { side, side, side })
				m:SetFaceColors(m:AddTriangle(ids[k], ids[n + 4], ids[n]), { side, side, side })
			end
		end
		for i = -4, 4 do
			local a = i / 4 * 1.16
			local spot = V(math.sin(a) * 0.62, 0, -math.cos(a) ^ 0.6 * 0.68)
			local turn = CF(spot) * ANG(0, -a * 0.82, 0)
			block(turn * CF(0, 0, 0.05), V(0.21, 0.52 - math.abs(i) * 0.05, 0.1), GUM)
			for row = 0, 1 do
				local h = 0.25 - math.abs(i) * 0.022
				block(turn * CF(0, (0.5 - row) * (h + 0.012), -0.03) * ANG(0, 0, rock:NextNumber(-0.07, 0.07)), V(rock:NextNumber(0.165, 0.19), h * rock:NextNumber(0.88, 1), 0.12), TOOTH:Lerp(BONE, rock:NextNumber(0, 0.7)))
			end
		end
	end)
end

function MaeBansho.preload()
	if baked then
		return
	end
	baked = true
	local ok, why = pcall(function()
		molds.Head = plates({ wide = 1.42, deep = 1.4, top = 0.86, low = -0.66, n = 6, seed = 3, wine = function(t) return t > 0.5 and t < 0.67 end, shape = function(t) return if t < 0.2 then 0.86 elseif t > 0.8 then 0.8 else 1 end })
		molds.Torso = plates({ wide = 2.04, deep = 1.1, top = 1, low = -1, n = 6, seed = 11, shape = function(t) return 1.04 - math.sin(t * math.pi) * 0.09 end })
		molds.Arm = plates({ wide = 1.02, deep = 1.02, top = 1, low = -1.04, n = 7, seed = 21, wine = function(t) return t > 0.55 end, shape = function(t) return if t > 0.55 then 1.06 else 0.98 end })
		molds.Leg = plates({ wide = 0.98, deep = 0.98, top = 1, low = -1, n = 6, seed = 31, shape = function(t) return 0.94 + t * 0.12 end })
		molds.Lock = plates({ wide = 0.5, deep = 0.26, top = 1.2, low = -1.2, n = 6, seed = 41, shape = function(t) return 1.1 - t * 0.55 end })
		molds.Socket = bone(V(0.76, 0.86, 0.62), 5, true)
		molds.Cheek = bone(V(0.4, 0.5, 0.36), 8, false)
		molds.Teeth = teeth()
	end)
	if not ok then
		warn("[MaeBansho] sem malha editável, a mãe fica com o corpo liso: " .. tostring(why))
	end
end

local LIST: { { any } } = { -- qual malha, em que parte do corpo, onde
	{ "Head", "Head", CF() }, { "Torso", "Torso", CF() },
	{ "Arm", "Right Arm", CF() }, { "Arm", "Left Arm", ANG(0, math.pi, 0) },
	{ "Leg", "Right Leg", CF() }, { "Leg", "Left Leg", ANG(0, math.pi, 0) },
	{ "Socket", "Head", CF(0.36, 0.3, -0.55) * ANG(0, -0.2, 0.3) }, { "Socket", "Head", CF(-0.36, 0.33, -0.55) * ANG(0, 0.2, -0.38), 0.88 },
	{ "Cheek", "Head", CF(0.64, -0.02, -0.42) * ANG(0, 0, 0.5) }, { "Cheek", "Head", CF(-0.63, 0, -0.43) * ANG(0, 0, -0.4) },
	{ "Teeth", "Head", CF(0, -0.34, -0.06) },
	{ "Lock", "Head", CF(-0.72, -0.5, 0.2) * ANG(0, math.pi / 2, 0) * ANG(0.06, 0, 0) }, { "Lock", "Head", CF(0.72, -0.5, 0.2) * ANG(0, -math.pi / 2, 0) * ANG(0.06, 0, 0) },
	{ "Lock", "Head", CF(-0.5, -0.75, 0.68) * ANG(0, 0.5, 0), 1.15 }, { "Lock", "Head", CF(0, -0.85, 0.76), 1.25 }, { "Lock", "Head", CF(0.5, -0.75, 0.68) * ANG(0, -0.5, 0), 1.15 },
}
-- veste o boneco. Volta false quando não há malha (aí fica o corpo de peças simples)
function MaeBansho.dress(model: Model, parts: { [string]: BasePart }): boolean
	MaeBansho.preload()
	if not molds.Teeth then
		return false
	end
	for _, e in ipairs(LIST) do
		local mold, host, k = molds[e[1]], parts[e[2]], e[4] or 1
		local p = mold.part:Clone()
		p.Name = "Pedra" .. e[1]
		p.Size *= k
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, false, true, false
		local at = e[3] * CF(mold.mid * k)
		p.CFrame = host.CFrame * at
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = host, p, at
		w.Parent = p
		p.Parent = model
		host.Transparency = 1
	end
	return true
end

return MaeBansho
