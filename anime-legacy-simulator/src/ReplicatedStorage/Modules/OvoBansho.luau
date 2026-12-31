--!strict
-- OvoBansho (ModuleScript) — ReplicatedStorage > Modules > OvoBansho
-- A esfera da ressonância da alma, na cena do Shinra Banshoman: a casca de três cores acesas (as três almas) em S, a faixa magenta em zigue-zague que vai
-- alargando enquanto ela tomba e cresce, e a versão noite que abre como uma boca. Também são daqui os arcos brancos que orbitam e a fumaça preta em gancho.
-- Tudo é malha feita na hora (EditableMesh), raio 1. Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local TAU = math.pi * 2
local OvoBansho = {}
OvoBansho.Colors = { rgb(246, 226, 44), rgb(96, 226, 236), rgb(236, 214, 228) } -- mãe, Shinra e Sho
local CORE, LINE, NIGHT = rgb(206, 48, 130), rgb(96, 14, 62), rgb(16, 16, 70)
local WHITE = Color3.new(1, 1, 1)
local COLS, ROWS, TEETH = 84, 9, 14
OvoBansho.Gaps = { 0.03, 0.1, 0.18, 0.27, 0.37 } -- metade da largura da faixa, em cada passo da rachadura

type Shell = { top: BasePart, low: BasePart }
local molds: { stages: { Shell }, night: Shell, arc: BasePart, soul: BasePart, hooks: { BasePart } }? = nil
local baked = false

local function finish(m: any): BasePart
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(m), { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.DoubleSided, p.Color, p.Material = true, WHITE, Enum.Material.Neon -- a cor é a pintada, e acesa: sem sombra, como desenho
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	return p
end

local function half(up: boolean, gap: number, night: boolean): BasePart
	local m = assert(AssetService:CreateEditableMesh())
	local tint = {}
	for i, c in ipairs(OvoBansho.Colors) do
		tint[i] = m:AddColor(if night then NIGHT else c, 1)
	end
	local line = m:AddColor(if night then WHITE else LINE, 1)
	local side = if up then 1 else -1
	local ids: { { number } } = {}
	for r = 0, ROWS do
		ids[r] = {}
		for c = 0, COLS - 1 do
			local k = (c % (COLS / TEETH)) / (COLS / TEETH)
			local from = side * gap + (math.abs(k * 2 - 1) - 0.5) * 0.24 -- a beirada em pontas
			local pole = side * math.pi / 2 * 0.995
			local lat = if r == 0 then from elseif r == 1 then from + side * 0.028 else from + (pole - from) * ((r - 1) / (ROWS - 1))
			local lon = c / COLS * TAU + lat * math.abs(lat) * 0.62 -- as cores se torcem em S longe da faixa
			ids[r][c] = m:AddVertex(V(math.cos(lon) * math.cos(lat), math.sin(lat), math.sin(lon) * math.cos(lat)))
		end
	end
	for r = 0, ROWS - 1 do
		for c = 0, COLS - 1 do
			local n = (c + 1) % COLS
			local color = if r == 0 then line else tint[math.floor(c / (COLS / 3)) + 1]
			local a, b, d, e = ids[r][c], ids[r + 1][c], ids[r + 1][n], ids[r][n]
			for _, t in ipairs(if up then { { a, d, b }, { a, e, d } } else { { a, b, d }, { a, d, e } }) do
				m:SetFaceColors(m:AddTriangle(t[1], t[2], t[3]), { color, color, color })
			end
		end
	end
	for _, s in ipairs({ -1, 1 }) do -- dois grãos invisíveis nos cantos: assim a peça tem o meio da esfera no centro dela
		local o = V(s, s, s)
		m:SetFaceColors(m:AddTriangle(m:AddVertex(o), m:AddVertex(o - V(s * 0.002, 0, 0)), m:AddVertex(o - V(0, s * 0.002, 0))), { line, line, line })
	end
	return finish(m)
end
local function globe(): BasePart -- a pele de uma alma: branca (cada uma põe a sua cor), com claros e escuros de energia bem de leve
	local m = assert(AssetService:CreateEditableMesh())
	local cols, rows = 40, 20
	local ids: { { number } }, tints: { { number } } = {}, {}
	for r = 0, rows do
		ids[r], tints[r] = {}, {}
		local lat = (r / rows - 0.5) * math.pi
		for c = 0, cols - 1 do
			local lon = c / cols * TAU
			local at = V(math.cos(lon) * math.cos(lat), math.sin(lat), math.sin(lon) * math.cos(lat))
			local tone = 0.94 + math.clamp(math.noise(at.X * 2.1 + 3, at.Y * 2.1, at.Z * 2.1), -0.5, 0.12) * 0.42
			ids[r][c], tints[r][c] = m:AddVertex(at), m:AddColor(Color3.new(tone, tone, tone), 1)
		end
	end
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local n = (c + 1) % cols
			m:SetFaceColors(m:AddTriangle(ids[r][c], ids[r + 1][c], ids[r + 1][n]), { tints[r][c], tints[r + 1][c], tints[r + 1][n] })
			m:SetFaceColors(m:AddTriangle(ids[r][c], ids[r + 1][n], ids[r][n]), { tints[r][c], tints[r + 1][n], tints[r][n] })
		end
	end
	return finish(m)
end
-- fita que segue um caminho, larga no meio e fina nas pontas
local function ribbon(n: number, path: (number) -> (Vector3, Vector3), wide: (number) -> number, color: Color3): BasePart
	local m = assert(AssetService:CreateEditableMesh())
	local tint = m:AddColor(color, 1)
	local last: { number }? = nil
	for i = 0, n do
		local t = i / n
		local at, across = path(t)
		local w = across * math.max(wide(t), 0.001)
		local now = { m:AddVertex(at - w), m:AddVertex(at + w) }
		if last then
			m:SetFaceColors(m:AddTriangle(last[1], last[2], now[2]), { tint, tint, tint })
			m:SetFaceColors(m:AddTriangle(last[1], now[2], now[1]), { tint, tint, tint })
		end
		last = now
	end
	for _, s in ipairs({ -1, 1 }) do
		local o = V(s, s, s) * 1.1
		m:SetFaceColors(m:AddTriangle(m:AddVertex(o), m:AddVertex(o - V(s * 0.002, 0, 0)), m:AddVertex(o - V(0, s * 0.002, 0))), { tint, tint, tint })
	end
	return finish(m)
end

function OvoBansho.preload()
	if baked then
		return
	end
	baked = true
	local ok, why = pcall(function()
		local stages = {}
		for i, gap in ipairs(OvoBansho.Gaps) do
			stages[i] = { top = half(true, gap, false), low = half(false, gap, false) }
		end
		local hooks = {}
		for k = 1, 3 do -- fumaça em gancho: sobe torta e enrola na ponta
			hooks[k] = ribbon(22, function(t)
				local curl = math.max(0, t - 0.5) * 2
				local a = curl * (3.4 + k * 0.5)
				local at = V(math.sin(t * (4 + k)) * 0.16 + curl * 0.34 * math.sin(a), -0.95 + math.min(t, 0.5) * 2.5 + curl * 0.3 * math.cos(a), 0)
				return at, V(math.cos(a * 0.8), -math.sin(a * 0.8), 0)
			end, function(t)
				return 0.15 * math.sin(math.min(1, t * 1.15) * math.pi) ^ 0.7 * (0.75 + 0.25 * math.sin(t * 17 + k)) + (if t > 0.8 then 0.05 else 0)
			end, rgb(14, 14, 44))
		end
		molds = {
			stages = stages, night = { top = half(true, 0.02, true), low = half(false, 0.02, true) }, hooks = hooks, soul = globe(),
			arc = ribbon(60, function(t)
				local a = t * 4.1
				return V(math.cos(a), 0, math.sin(a)), V(math.cos(a) * 0.35, 1, math.sin(a) * 0.35)
			end, function(t)
				return 0.03 * math.sin(t * math.pi) ^ 1.4
			end, WHITE),
		}
	end)
	if not ok then
		warn("[Ovo] sem malha editável, fica uma esfera lisa: " .. tostring(why))
	end
end

-- peça solta pronta: "alma" (esfera, raio 1), "arco" (raio 1 em volta do eixo Y) ou "gancho" (de pé, 2 de altura, de frente para Z). nil se não há malha
function OvoBansho.piece(kind: string, i: number, clear: number, parent: Instance): BasePart?
	if not molds then
		return nil
	end
	local p = (if kind == "alma" then molds.soul elseif kind == "arco" then molds.arc else molds.hooks[i % 3 + 1]):Clone()
	p.Name, p.Transparency = if kind == "alma" then "AlmaBansho" elseif kind == "arco" then "ArcoAlma" else "FumacaAlma", clear
	if kind == "gancho" then
		p.Material = Enum.Material.SmoothPlastic
	end
	p.Parent = parent
	return p
end

local function smooth(keys: { { number } }, t: number, col: number): number -- curva que passa por todos os pontos, sem quina
	local n = #keys
	local i = 1
	while i < n - 1 and t > keys[i + 1][1] do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local u = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
	local before, after = keys[math.max(1, i - 1)], keys[math.min(n, i + 2)]
	local span = b[1] - a[1]
	local ma = (b[col] - before[col]) / math.max(b[1] - before[1], 0.001) * span
	local mb = (after[col] - a[col]) / math.max(after[1] - a[1], 0.001) * span
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * a[col] + (u3 - 2 * u2 + u) * ma + (3 * u2 - 2 * u3) * b[col] + (u3 - u2) * mb
end
-- o tombo: { tempo, quanto a faixa sobe, giro, inclinação, raio }. Começa com a faixa no alto, ela atravessa a frente, some de lado
-- (só as cores), volta por cima e para de frente, larga
local TUMBLE = {
	{ 0, 1, 0, 0.1, 2.5 }, { 0.1, 0.9, 0.5, 0, 1.9 }, { 0.22, 0.62, 1.1, 0.12, 2.1 }, { 0.34, 0.12, 1.9, 0.42, 2.7 }, { 0.46, -0.05, 2.7, 1.05, 3.2 },
	{ 0.58, 1.15, 3.4, 1.25, 3.8 }, { 0.7, 1.45, 4.2, 0.7, 4.35 }, { 0.82, 1.1, 5, 0.12, 4.7 }, { 0.92, 0.55, 5.6, 0, 4.85 }, { 1, 0.24, 5.9, 0, 5 },
}
function OvoBansho.tumble(t: number): (CFrame, number, number) -- de 0 a 1: rotação, raio e passo da rachadura
	local step = if t < 0.1 then 1 elseif t < 0.24 then 2 elseif t < 0.8 then 3 elseif t < 0.91 then 4 else 5
	return ANG(0, 0, smooth(TUMBLE, t, 4)) * ANG(smooth(TUMBLE, t, 2), 0, 0) * ANG(0, smooth(TUMBLE, t, 3), 0), smooth(TUMBLE, t, 5), step
end

export type Egg = { model: Model, move: (at: CFrame, radius: number, step: number) -> (), night: () -> (), part: (at: CFrame, radius: number, open: number) -> (), destroy: () -> () }
function OvoBansho.new(parent: Instance): Egg
	local model = Instance.new("Model")
	model.Name = "OvoBansho"
	local core = Instance.new("Part")
	core.Name, core.Shape, core.Material, core.Color = "Miolo", Enum.PartType.Ball, Enum.Material.Neon, CORE
	core.Anchored, core.CanCollide, core.CanTouch, core.CanQuery, core.CastShadow = true, false, false, false, false
	core.Parent = model
	local line = Instance.new("Highlight") -- traço de desenho em volta
	line.Name = "ContornoOvo"
	line.FillTransparency, line.OutlineColor, line.OutlineTransparency = 1, rgb(52, 12, 52), 0
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.Parent = model
	local top, low = nil :: BasePart?, nil :: BasePart?
	local worn = nil :: Shell?
	local function wear(shell: Shell)
		if worn == shell then
			return
		end
		worn = shell
		for _, p in ipairs({ top, low } :: { any }) do
			p:Destroy()
		end
		local a, b = shell.top:Clone(), shell.low:Clone()
		a.Name, b.Name = "CascaCima", "CascaBaixo"
		a.Parent, b.Parent = model, model
		top, low = a, b
	end
	local function place(a: CFrame, b: CFrame, radius: number)
		if top and low then
			top.Size, low.Size = V(2, 2, 2) * radius, V(2, 2, 2) * radius
			top.CFrame, low.CFrame = a, b
		end
	end
	model.Parent = parent
	return {
		model = model,
		move = function(at, radius, step)
			if molds then
				wear(molds.stages[step])
			end
			core.CFrame, core.Size = at, V(1.965, 1.965, 1.965) * radius
			place(at, at, radius)
		end,
		night = function() -- a casca vira noite, com o contorno branco, e o miolo some para mostrar quem está dentro
			core.Transparency = 1
			if molds then
				wear(molds.night)
				for _, p in ipairs({ top, low } :: { any }) do
					p.Material = Enum.Material.SmoothPlastic
				end
			end
			line.OutlineColor = WHITE
		end,
		part = function(at, radius, open) -- as metades se afastam; a de cima vira para trás, como uma boca
			place(at * CF(0, radius * open * 0.6, radius * open * 0.25) * ANG(open * 0.5, 0, 0), at * CF(0, -radius * open * 0.62, 0) * ANG(-open * 0.12, 0, 0), radius)
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return OvoBansho
