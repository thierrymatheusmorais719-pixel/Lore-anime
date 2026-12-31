--!strict
-- CeuBansho (ModuleScript) — ReplicatedStorage > Modules > CeuBansho
-- Os céus da cena do Shinra Banshoman, que cobrem o mapa em volta só para quem está na cena:
--   Aurora — azul-noite com cortinas de luz e o chão de neblina lilás   ·   Alma — creme e dourado, atrás das três almas   ·   Fala — faixas amarelas e azul-claras, atrás do rosto
-- Cada um é UMA peça (EditableMesh com a cor misturada de ponto em ponto), feita na hora. Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local V = Vector3.new
local rgb = Color3.fromRGB
local CeuBansho = {}
CeuBansho.Radius = { Aurora = 95, Alma = 30, Fala = 17 } :: { [string]: number }
local COLS, ROWS = 120, 22
local NIGHT, HAZE, TOP = rgb(38, 36, 122), rgb(168, 172, 236), rgb(16, 16, 66)
local LIGHTS = { rgb(30, 214, 226), rgb(222, 60, 206), rgb(26, 160, 140), rgb(50, 130, 250), rgb(236, 90, 190), rgb(40, 200, 170) }
local molds: { [string]: BasePart } = {}
local baked = false

local function curtain(c: number, r: number): Color3 -- a cor de um ponto: neblina clara embaixo, cortinas de luz no meio, noite no alto
	local a = c / COLS * math.pi * 2
	local up = r / ROWS
	local base = if up < 0.22 then HAZE:Lerp(NIGHT, (up / 0.22) ^ 1.3) else NIGHT:Lerp(TOP, (up - 0.22) / 0.78)
	local wave = math.sin(a * 3) * 0.07 + math.sin(a * 7 + 1) * 0.045
	local low = 0.24 + wave -- onde a cortina começa; daí para cima ela vai sumindo
	local glow = if up < low then math.max(0, 1 - (low - up) / 0.05) else math.max(0, 1 - (up - low) / (0.42 + math.sin(a * 5) * 0.12))
	local streak = 0.55 + 0.45 * math.noise(c * 0.73, up * 1.3, 4.2) * 2 -- os fios em pé
	local k = (math.noise(a * 1.9, 2.5, 0.3) + 0.5) * #LIGHTS + a * 0.95
	local i = math.floor(k)
	local tint = LIGHTS[i % #LIGHTS + 1]:Lerp(LIGHTS[(i + 1) % #LIGHTS + 1], k - i)
	return base:Lerp(tint, math.clamp(glow * streak, 0, 0.95))
end

local function warm(c: number, r: number): Color3 -- creme com fios dourados em pé
	local up = r / ROWS
	local k = math.noise(c * 0.31, up * 0.6, 7.7) + 0.5
	local thin = math.noise(c * 1.1, up * 0.5, 2.1)
	local color = rgb(250, 218, 172):Lerp(rgb(250, 206, 92), math.clamp(k * 1.3 - 0.2, 0, 1)):Lerp(rgb(252, 240, 214), math.clamp(thin * 1.6, 0, 0.8))
	return color:Lerp(rgb(214, 168, 104), math.clamp(up * 1.2 - 0.45, 0, 0.5))
end
local function loud(c: number, r: number): Color3 -- amarelo forte com rasgos azul-claros e brancos
	local k = math.noise(c * 0.23, r * 0.02, 1.7)
	local thin = math.noise(c * 0.9, r * 0.05, 5.3)
	local color = rgb(246, 232, 40):Lerp(rgb(150, 238, 246), math.clamp((k - 0.12) * 7, 0, 1))
	return color:Lerp(rgb(252, 250, 222), math.clamp((thin - 0.12) * 5, 0, 0.9))
end
local floors: { [string]: { Color3 } } = { Aurora = { rgb(196, 198, 246), HAZE }, Alma = { rgb(250, 232, 196), rgb(246, 214, 160) }, Fala = { rgb(244, 226, 90), rgb(240, 226, 60) } }

local function dome(name: string, paint: (number, number) -> Color3)
	local m = assert(AssetService:CreateEditableMesh())
	local ids: { { number } }, tints: { { number } } = {}, {}
	for r = 0, ROWS do
		ids[r], tints[r] = {}, {}
		local lat = (r / ROWS) ^ 1.15 * math.pi / 2 * 0.995
		for c = 0, COLS - 1 do
			local a = c / COLS * math.pi * 2
			ids[r][c] = m:AddVertex(V(math.cos(a) * math.cos(lat), math.sin(lat), math.sin(a) * math.cos(lat)))
			tints[r][c] = m:AddColor(paint(c, r), 1)
		end
	end
	local middle, near = m:AddVertex(Vector3.zero), m:AddColor(floors[name][1], 1)
	local far = m:AddColor(floors[name][2], 1)
	for c = 0, COLS - 1 do
		local n = (c + 1) % COLS
		m:SetFaceColors(m:AddTriangle(middle, ids[0][n], ids[0][c]), { near, far, far }) -- o chão
		for r = 0, ROWS - 1 do
			for _, t in ipairs({ { { r, c }, { r + 1, n }, { r + 1, c } }, { { r, c }, { r, n }, { r + 1, n } } }) do -- viradas para dentro
				local f = m:AddTriangle(ids[t[1][1]][t[1][2]], ids[t[2][1]][t[2][2]], ids[t[3][1]][t[3][2]])
				m:SetFaceColors(f, { tints[t[1][1]][t[1][2]], tints[t[2][1]][t[2][2]], tints[t[3][1]][t[3][2]] })
			end
		end
	end
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(m), { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.Name, p.Material, p.Color, p.DoubleSided = "CeuBansho", Enum.Material.Neon, Color3.fromRGB(236, 236, 236), true -- aceso: a luz do dia não o deixa cinza
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	molds[name] = p
end
function CeuBansho.preload()
	if baked then
		return
	end
	baked = true
	local ok, why = pcall(function()
		dome("Aurora", curtain)
		dome("Alma", warm)
		dome("Fala", loud)
	end)
	if not ok then
		warn("[CeuBansho] sem malha editável, a cena fica com o céu do mapa: " .. tostring(why))
	end
end

-- `at` = o chão no meio; `spin` = radianos por segundo. Devolve como tirar o céu
function CeuBansho.open(name: string, at: Vector3, parent: Instance, spin: number): () -> ()
	local mold = molds[name]
	if not mold then
		return function() end
	end
	local sky = mold:Clone()
	local wide = CeuBansho.Radius[name]
	sky.Size = V(wide * 2, wide, wide * 2)
	local rest = CFrame.new(at + V(0, wide / 2, 0))
	sky.CFrame = rest
	sky.Parent = parent
	local open = true
	task.spawn(function()
		local born = os.clock()
		while open and sky.Parent do
			sky.CFrame = rest * CFrame.Angles(0, (os.clock() - born) * spin, 0)
			task.wait()
		end
	end)
	return function()
		open = false
		sky:Destroy()
	end
end

return CeuBansho
