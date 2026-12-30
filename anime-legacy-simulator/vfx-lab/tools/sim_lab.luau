-- Simulador do laboratório (depois de roblox_mock, sim_runtime e sim_anime do jogo). Fora do Roblox Studio.
-- Acrescenta o que falta para VFX: conferência dos nomes de propriedade contra o dump oficial, valores padrão, malhas guardadas,
-- partículas de verdade (nascem, andam, envelhecem), rastros, e a exportação de quadros para tools/foto.html.
local Inst, V3 = __MOCK_INST, __MOCK_V3
LAB = { problemas = {}, geo = {}, geos = {}, particulas = 0, pico = 0 }

local function problema(txt)
	if not LAB.problemas[txt] then
		LAB.problemas[txt] = true
		print("[PROBLEMA] " .. txt)
	end
end
LAB.problema = problema

-- valores padrão que os efeitos leem antes de escrever (do Studio; ver docs/PESQUISA.md)
local W, UM = Color3.new(1, 1, 1), NumberSequence.new(1, 1)
local PADRAO = {
	ParticleEmitter = { Rate = 20, Enabled = true, Lifetime = NumberRange.new(5, 10), Speed = NumberRange.new(5, 5), Size = UM, Transparency = NumberSequence.new(0, 0), Color = ColorSequence.new(W), LightEmission = 0, LightInfluence = 1, Brightness = 1,
		Drag = 0, ZOffset = 0, TimeScale = 1, Rotation = NumberRange.new(0, 0), RotSpeed = NumberRange.new(0, 0), SpreadAngle = Vector2.new(0, 0), Acceleration = Vector3.zero, Squash = NumberSequence.new(0, 0), LockedToPart = false,
		EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Orientation = Enum.ParticleOrientation.FacingCamera,
		FlipbookLayout = Enum.ParticleFlipbookLayout.None, FlipbookMode = Enum.ParticleFlipbookMode.Loop },
	Beam = { Enabled = true, Width0 = 1, Width1 = 1, Segments = 10, CurveSize0 = 0, CurveSize1 = 0, Color = ColorSequence.new(W), Transparency = NumberSequence.new(0.5, 0.5), LightEmission = 0, LightInfluence = 0, Brightness = 1, ZOffset = 0, FaceCamera = false, Texture = "", TextureSpeed = 1, TextureLength = 1 },
	Trail = { Enabled = true, Lifetime = 2, Color = ColorSequence.new(W), Transparency = NumberSequence.new(0.5, 0.5), WidthScale = UM, LightEmission = 0, LightInfluence = 0, Brightness = 1, FaceCamera = false, Texture = "" },
	PointLight = { Enabled = true, Brightness = 1, Range = 8, Color = W, Shadows = false },
	Attachment = { CFrame = CFrame.new() },
}
local emissores, rastros = {}, {}
local novoAntes = __MOCK_ON_NEW
__MOCK_ON_NEW = function(t, cls)
	if novoAntes then
		novoAntes(t, cls)
	end
	for k, v in pairs(PADRAO[cls] or {}) do
		t._props[k] = v
	end
	if cls == "Part" or cls == "MeshPart" then
		t._props.AssemblyLinearVelocity = Vector3.zero
	elseif cls == "ParticleEmitter" then
		rawset(t, "_vivas", {})
		rawset(t, "_resto", 0)
		table.insert(emissores, t)
	elseif cls == "Trail" then
		rawset(t, "_marcas", {})
		table.insert(rastros, t)
	end
end

-- Attachment no mundo + conferência de propriedades
local leAntes, poeAntes = Inst.__index, Inst.__newindex
local function mundo(a)
	return a._props.Parent._props.CFrame * a._props.CFrame
end
Inst.__index = function(t, k)
	local cls = t._props.ClassName
	if cls == "Attachment" then
		if k == "WorldPosition" then
			return mundo(t).Position
		elseif k == "WorldCFrame" then
			return mundo(t)
		elseif k == "Position" then
			return t._props.CFrame.Position
		end
	end
	return leAntes(t, k)
end
local FAIXA = { Transparency = { 0, 1 }, LightEmission = { 0, 1 }, LightInfluence = { 0, 1 }, TimeScale = { 0, 1 }, Reflectance = { 0, 1 } }
Inst.__newindex = function(t, k, v)
	local cls = t._props.ClassName
	local tem = API_PROPS[cls]
	if tem and not tem[k] and string.sub(k, 1, 1) ~= "_" then
		problema(cls .. " não tem a propriedade '" .. tostring(k) .. "'")
	end
	if tem and tem[k] == "P" and cls ~= "Camera" then
		problema(cls .. "." .. tostring(k) .. " não pode ser escrita por script de jogo")
	end
	if type(v) == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			problema(cls .. "." .. k .. " recebeu " .. tostring(v))
		end
		local f = FAIXA[k]
		if f and (v < f[1] - 1e-6 or v > f[2] + 1e-6) then
			problema(string.format("%s.%s fora da faixa: %.3f", cls, k, v))
		end
	end
	if type(v) == "table" and (v.__type == "NumberSequence" or v.__type == "ColorSequence") and type(v[1]) == "table" and v[1].R == nil then
		local ks = v[1]
		if #ks > 20 or ks[1][1] ~= 0 or ks[#ks][1] ~= 1 then
			problema(cls .. "." .. k .. ": a sequência precisa começar em 0, terminar em 1 e ter até 20 pontos")
		end
		for i = 2, #ks do
			if ks[i][1] < ks[i - 1][1] then
				problema(cls .. "." .. k .. ": pontos fora de ordem")
			end
		end
	end
	if rawget(t, "_morta") and k ~= "Parent" then
		problema("mexeu em " .. cls .. " já destruída (" .. tostring(k) .. ")")
	end
	if cls == "Attachment" and (k == "WorldPosition" or k == "WorldCFrame" or k == "Position") then
		local pai = t._props.Parent
		if not pai and k ~= "Position" then
			problema("Attachment sem pai recebeu " .. k)
			return
		end
		if k == "WorldPosition" then
			t._props.CFrame = t._props.CFrame.Rotation + pai._props.CFrame:PointToObjectSpace(v)
		elseif k == "WorldCFrame" then
			t._props.CFrame = pai._props.CFrame:ToObjectSpace(v)
		else
			t._props.CFrame = t._props.CFrame.Rotation + v
		end
		return
	end
	local vida = if cls == "Humanoid" and k == "Health" then t._props.Health else nil
	poeAntes(t, k, v)
	if vida and vida ~= v then
		t.HealthChanged:Fire(v) -- no Roblox qualquer mudança de vida avisa
	end
end
local destroiAntes = Inst.Destroy
function Inst.Destroy(self)
	destroiAntes(self)
	rawset(self, "_morta", true)
end

-- malhas: guarda pontos e faces de verdade
local asset = game:GetService("AssetService")
function asset.CreateEditableMesh()
	if LAB.semMalhas then
		error("EditableMesh APIs are not enabled") -- é assim que o Roblox responde quando a opção está desligada
	end
	local m = { p = {}, f = {}, tris = 0, verts = 0, plano = false }
	function m.AddVertex(_, p)
		assert(getmetatable(p) == V3, "AddVertex: posição inválida")
		table.insert(m.p, p)
		m.verts += 1
		return #m.p
	end
	function m.AddTriangle(_, a, b, c)
		assert(m.p[a] and m.p[b] and m.p[c], "AddTriangle: ponto inexistente")
		assert(a ~= b and b ~= c and a ~= c, "AddTriangle: ponto repetido")
		table.insert(m.f, { a, b, c })
		m.tris += 1
		return #m.f
	end
	function m.AddNormal()
		m.plano = true
		return 1
	end
	function m.SetFaceNormals(_, f, ids)
		assert(m.f[f] and #ids == 3)
	end
	function m.Destroy() end
	return m
end
asset.CreateDataModelContentAsync = function(_, c)
	return Enum.CreateContentResult.Success, c
end
asset.CreateMeshPartAsync = function(_, conteudo)
	local m = conteudo.Object
	assert(m and #m.f > 0, "malha vazia")
	local mp = Instance.new("MeshPart")
	table.insert(LAB.geos, m)
	mp:SetAttribute("Geo", #LAB.geos)
	return mp
end

-- sinais e câmera
local RunService = game:GetService("RunService")
RunService.PreRender, RunService.PreSimulation = SIM.Signal(), SIM.Signal()
LAB.presos = {}
local UIS = game:GetService("UserInputService")
UIS.InputChanged = UIS.InputChanged or SIM.Signal()
function RunService.BindToRenderStep(_, nome, _, fn)
	LAB.presos[nome] = fn
end
function RunService.UnbindFromRenderStep(_, nome)
	LAB.presos[nome] = nil
end
function LAB.conexoes(sinal)
	local n = 0
	for _, c in ipairs(sinal._conns) do
		n += if c.connected then 1 else 0
	end
	return n
end
LAB.chao = 0
function workspace.Raycast(_, de, rumo)
	if rumo.Y < 0 and de.Y > LAB.chao and de.Y + rumo.Y < LAB.chao then
		return { Position = Vector3.new(de.X, LAB.chao, de.Z), Normal = Vector3.yAxis }
	end
	return nil
end
if not math.noise then
	error("este luau não tem math.noise")
end

---------------------------------------------------------------------------------------------------
-- partículas
---------------------------------------------------------------------------------------------------
local estado = 12345
local function rnd()
	estado = (estado * 48271) % 2147483647
	return estado / 2147483647
end
local function entre(r)
	return r[1] + ((r[2] or r[1]) - r[1]) * rnd()
end
local function chaves(s)
	if type(s[1]) == "table" and s[1].R == nil then
		return s[1]
	end
	return { { 0, s[1] }, { 1, s[2] or s[1] } }
end
local function amostra(ks, t)
	for i = 2, #ks do
		if t <= ks[i][1] then
			local a, b = ks[i - 1], ks[i]
			local f = (t - a[1]) / math.max(1e-6, b[1] - a[1])
			return if type(a[2]) == "number" then a[2] + (b[2] - a[2]) * f else a[2]:Lerp(b[2], f)
		end
	end
	return ks[#ks][2]
end
local DIR = { Top = Vector3.yAxis, Bottom = -Vector3.yAxis, Front = -Vector3.zAxis, Back = Vector3.zAxis, Right = Vector3.xAxis, Left = -Vector3.xAxis }
local function vivo(i) -- está no Workspace?
	local p = i
	while p do
		if p == workspace then
			return true
		end
		p = p._props.Parent
	end
	return false
end
local function nasce(e)
	local dono = e._props.Parent
	local cf = if dono.ClassName == "Attachment" then mundo(dono) else dono._props.CFrame
	local p, v = cf.Position, nil
	local vel = entre(e.Speed)
	if dono.ClassName ~= "Attachment" and e.Shape.Name == "Sphere" then
		local y, a = rnd() * 2 - 1, rnd() * 2 * math.pi
		local q = math.sqrt(1 - y * y)
		local d = Vector3.new(q * math.cos(a), y, q * math.sin(a))
		local raio = if e.ShapeStyle.Name == "Surface" then 1 else rnd() ^ (1 / 3)
		p += Vector3.new(d.X * dono.Size.X, d.Y * dono.Size.Y, d.Z * dono.Size.Z) * raio * 0.5
		v = d * (if e.ShapeInOut.Name == "Inward" then -vel else vel)
	else
		if dono.ClassName ~= "Attachment" then
			local z = dono.Size
			p += cf:VectorToWorldSpace(Vector3.new((rnd() - 0.5) * z.X, (rnd() - 0.5) * z.Y, (rnd() - 0.5) * z.Z))
		end
		local dir = DIR[e.EmissionDirection.Name]
		local lado = if math.abs(dir.Y) > 0.5 then Vector3.xAxis else Vector3.yAxis
		local outro = dir:Cross(lado)
		local ax, ay = math.rad(e.SpreadAngle.X) * (rnd() * 2 - 1), math.rad(e.SpreadAngle.Y) * (rnd() * 2 - 1)
		v = cf:VectorToWorldSpace(dir * math.cos(ax) * math.cos(ay) + lado * math.sin(ax) + outro * math.cos(ax) * math.sin(ay)) * vel
	end
	table.insert(e._vivas, { p = p, v = v, t = 0, vida = math.min(20, entre(e.Lifetime)), r = entre(e.Rotation), g = entre(e.RotSpeed), q = math.floor(rnd() * 64), base = cf })
end
SIM.classMethods.ParticleEmitter.Emit = function(self, n)
	if not self._props.Parent then
		problema("Emit em emissor sem pai")
		return
	end
	if vivo(self) then
		for _ = 1, n do
			nasce(self)
		end
	end
end
SIM.classMethods.ParticleEmitter.Clear = function(self)
	table.clear(self._vivas)
end
local function particulas(dt)
	local n = 0
	for i = #emissores, 1, -1 do
		local e = emissores[i]
		if rawget(e, "_morta") then
			table.remove(emissores, i)
		elseif vivo(e) then
			local d = dt * e.TimeScale
			for k = #e._vivas, 1, -1 do
				local x = e._vivas[k]
				x.t += d
				if x.t >= x.vida then
					table.remove(e._vivas, k)
				else
					x.v = x.v * (0.5 ^ (e.Drag * d)) + e.Acceleration * d
					x.p += x.v * d
					if e.LockedToPart then -- anda junto com a peça ou o ponto
						local dono = e._props.Parent
						local cf = if dono.ClassName == "Attachment" then mundo(dono) else dono._props.CFrame
						x.p, x.v = cf:PointToWorldSpace(x.base:PointToObjectSpace(x.p)), cf:VectorToWorldSpace(x.base:VectorToObjectSpace(x.v))
						x.base = cf
					end
				end
			end
			if e.Enabled then
				e._resto += math.min(e.Rate, 400) * d
				while e._resto >= 1 do
					e._resto -= 1
					nasce(e)
				end
			end
			n += #e._vivas
		end
	end
	LAB.particulas = n
	LAB.pico = math.max(LAB.pico, n)
	for i = #rastros, 1, -1 do
		local r = rastros[i]
		if rawget(r, "_morta") then
			table.remove(rastros, i)
		else
			local m = r._marcas
			for k = #m, 1, -1 do
				m[k].t += dt
				if m[k].t > r.Lifetime then
					table.remove(m, k)
				end
			end
			if r.Enabled and r.Attachment0 and r.Attachment0.Parent then
				table.insert(m, { a = r.Attachment0.WorldPosition, b = r.Attachment1.WorldPosition, t = 0 })
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- quadro: a ordem é a do Roblox (PreRender -> simulação -> juntas)
---------------------------------------------------------------------------------------------------
LAB.bonecos = {}
function LAB.resolve(m)
	local partes, cfs = __MOCK_SOLVE(m)
	for _, p in ipairs(partes) do
		if cfs[p] and p.Name ~= "HumanoidRootPart" then
			p._props.CFrame = cfs[p]
		end
	end
end
function LAB.quadro(dt)
	RunService.PreRender:Fire(dt)
	for _, fn in pairs(table.clone(LAB.presos)) do
		fn(dt)
	end
	RunService.PreSimulation:Fire(dt)
	for _, b in ipairs(LAB.bonecos) do
		if b.Parent then
			local raiz = b.HumanoidRootPart
			if raiz.AssemblyLinearVelocity.Magnitude > 0 then
				raiz._props.CFrame += raiz.AssemblyLinearVelocity * dt
			end
			LAB.resolve(b)
		end
	end
	SIM.run(dt, dt)
	particulas(dt)
end
function LAB.roda(segundos, dt)
	dt = dt or 1 / 60
	for _ = 1, math.round(segundos / dt) do
		LAB.quadro(dt)
	end
end
function LAB.boneco(tipo, lugar, cor)
	local m = if tipo == "R15" then SIM.makeR15(1) else SIM.makeR6(1)
	m.Name = "Boneco" .. tipo
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Color = if p.Name == "Head" or string.find(p.Name, "Hand") then Color3.fromRGB(214, 178, 148) elseif string.find(p.Name, "Leg") or string.find(p.Name, "Foot") or p.Name == "LowerTorso" then Color3.fromRGB(58, 62, 78) else cor or Color3.fromRGB(120, 128, 146)
		end
	end
	if tipo == "R15" then
		m:FindFirstChildOfClass("Humanoid").HipHeight = 2
	end
	m.HumanoidRootPart._props.CFrame = lugar
	m.Parent = workspace
	LAB.resolve(m)
	table.insert(LAB.bonecos, m)
	return m
end

---------------------------------------------------------------------------------------------------
-- exportação
---------------------------------------------------------------------------------------------------
local fmt = string.format
local function lista(t)
	for i, v in ipairs(t) do
		t[i] = if v == math.floor(v) then fmt("%d", v) else fmt("%.3f", v)
	end
	return "[" .. table.concat(t, ",") .. "]"
end
local function textura(s)
	return s and string.match(s, "([%w_]+)%.%a+$") or ""
end
function LAB.geosJson()
	local t = {}
	for i, g in ipairs(LAB.geos) do
		local p, f = {}, {}
		for _, v in ipairs(g.p) do
			table.insert(p, v.X)
			table.insert(p, v.Y)
			table.insert(p, v.Z)
		end
		for _, x in ipairs(g.f) do
			table.insert(f, x[1] - 1)
			table.insert(f, x[2] - 1)
			table.insert(f, x[3] - 1)
		end
		t[i] = '{"p":' .. lista(p) .. ',"f":' .. lista(f) .. ',"flat":' .. tostring(g.plano) .. "}"
	end
	return "[" .. table.concat(t, ",") .. "]"
end
function LAB.foto(nome, olho, alvo, fov, extra)
	local pecas, fx = {}, {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.995 and d.Position.Y > -200 and d.Name ~= "Chao" then
			local x = { d.CFrame:GetComponents() }
			for _, v in ipairs({ d.Size.X, d.Size.Y, d.Size.Z, d.Color.R, d.Color.G, d.Color.B, d.Transparency }) do
				table.insert(x, v)
			end
			local forma = if d:GetAttribute("Geo") then tostring(d:GetAttribute("Geo") - 1) else '"' .. (if d.Shape then d.Shape.Name else "Block") .. '"'
			table.insert(pecas, "[" .. forma .. ',"' .. (if d.Material then d.Material.Name else "Plastic") .. '",' .. lista(x) .. "]")
		elseif d.ClassName == "ParticleEmitter" then
			local ct, st, at, qt = chaves(d.Color), chaves(d.Size), chaves(d.Transparency), chaves(d.Squash)
			local grade = ({ Grid2x2 = 2, Grid4x4 = 4, Grid8x8 = 8 })[d.FlipbookLayout.Name] or 0
			for _, x in ipairs(d._vivas) do
				local u = x.t / x.vida
				local c, s, a = amostra(ct, u), amostra(st, u), 1 - amostra(at, u)
				if s > 0.02 and a > 0.01 then
					local ori = d.Orientation.Name
					local quadro = if grade > 0 then (if d.FlipbookMode.Name == "OneShot" then math.floor(u * grade * grade) else x.q % (grade * grade)) else -1
					table.insert(fx, '{"k":"p","t":"' .. textura(d.Texture) .. '","x":' .. lista({ x.p.X, x.p.Y, x.p.Z, s, amostra(qt, u), x.r + x.g * x.t, c.R, c.G, c.B, a, d.LightEmission, d.ZOffset, d.LightInfluence, quadro, grade }) .. ',"v":' .. (if ori == "VelocityParallel" and x.v.Magnitude > 0.01 then lista({ x.v.X, x.v.Y, x.v.Z }) else "null") .. "}")
				end
			end
		elseif d.ClassName == "Beam" and d.Enabled and d.Attachment0.Parent and d.Attachment1.Parent then
			local a, b = mundo(d.Attachment0), mundo(d.Attachment1)
			local ct, at = chaves(d.Color), chaves(d.Transparency)
			local x = { a.X, a.Y, a.Z, b.X, b.Y, b.Z, d.Width0, d.Width1, d.LightEmission, d.ZOffset }
			local soma = 0
			for i = 0, 4 do
				local c, t = amostra(ct, i / 4), amostra(at, i / 4)
				soma += 1 - t
				for _, v in ipairs({ c.R, c.G, c.B, 1 - t }) do
					table.insert(x, v)
				end
			end
			if soma > 0.02 then
				table.insert(fx, '{"k":"b","t":"' .. textura(d.Texture) .. '","x":' .. lista(x) .. "}")
			end
		elseif d.ClassName == "Trail" and #d._marcas > 1 then
			local ct, at, wt = chaves(d.Color), chaves(d.Transparency), chaves(d.WidthScale)
			local x = {}
			for _, m in ipairs(d._marcas) do
				local u = math.min(1, m.t / d.Lifetime)
				local c, w, meio = amostra(ct, u), amostra(wt, u), (m.a + m.b) / 2
				local a, b = meio + (m.a - meio) * w, meio + (m.b - meio) * w
				for _, v in ipairs({ a.X, a.Y, a.Z, b.X, b.Y, b.Z, c.R, c.G, c.B, 1 - amostra(at, u) }) do
					table.insert(x, v)
				end
			end
			table.insert(fx, '{"k":"r","le":' .. fmt("%.2f", d.LightEmission) .. ',"x":' .. lista(x) .. "}")
		elseif d.ClassName == "PointLight" and d.Brightness > 0.02 then
			local p = if d.Parent.ClassName == "Attachment" then mundo(d.Parent).Position else d.Parent.Position
			table.insert(fx, '{"k":"l","x":' .. lista({ p.X, p.Y, p.Z, d.Color.R, d.Color.G, d.Color.B, d.Brightness, d.Range }) .. "}")
		end
	end
	local tela = "null"
	local L = game:GetService("Lighting")
	local cor = L:FindFirstChild("VfxCor")
	local pg = game:GetService("Players").LocalPlayer and game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild("VfxTela")
	if cor and gui then
		tela = lista({ cor.Brightness or 0, cor.Contrast or 0, cor.Saturation or 0, cor.TintColor and cor.TintColor.R or 1, cor.TintColor and cor.TintColor.G or 1, cor.TintColor and cor.TintColor.B or 1, L.VfxBloom.Intensity, gui.Cima.Size.Y.Scale, 1 - gui.Clarao.BackgroundTransparency, gui.Clarao.BackgroundColor3.R, gui.Clarao.BackgroundColor3.G, gui.Clarao.BackgroundColor3.B })
	end
	print("CENA {" .. fmt('"n":"%s","cam":%s,%s"tela":%s,"pecas":[%s],"fx":[%s]}', nome, lista({ olho.X, olho.Y, olho.Z, alvo.X, alvo.Y, alvo.Z, fov or 60 }), extra or "", tela, table.concat(pecas, ","), table.concat(fx, ",")))
end
