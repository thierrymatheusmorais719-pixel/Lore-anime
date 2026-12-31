--!strict
-- VfxArquivo (ModuleScript) — ReplicatedStorage > Modules > VfxArquivo
-- Toca um efeito inteiro de um arquivo do dono do jogo, do jeito que ele foi montado: cada malha cresce, gira e some, cada faixa abre e fecha e cada emissor estoura
-- na hora que o arquivo manda. O modelo fica em ReplicatedStorage > Modelos e os tempos num módulo de dados (IchigoDados), os dois feitos por tools/modelos/converter.py.
-- Nada é desenhado por cima. Os modelos são reaproveitados e se apagam sozinhos depois de um tempo sem uso. Só desenho, só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit
local V, CF = Vector3.new, CFrame.new

local VfxArquivo = {}
local MOST = 3 -- cópias de cada efeito ao mesmo tempo, somando todos os jogadores
local IDLE = 25 -- segundos sem uso até apagar as cópias guardadas
local CROWD = 36 -- cópias vivas de uma malha que se repete: acima disso a imagem já não muda

type Mesh = { part: BasePart, body: SpecialMesh?, image: Decal?, start: number, turn: Vector3, spin: number, last: number }
type Item = { e: ParticleEmitter, size: NumberSequence, speed: NumberRange, push: Vector3, z: number, last: number }
type Band = { beam: Beam, w0: number, w1: number, long: number, clear: NumberSequence, step: number }
type Rig = {
	model: Instance, homes: { { part: BasePart, home: CFrame, wide: Vector3 } }, items: { [string]: Item }, bands: { [string]: Band }, molds: { [string]: BasePart }, copies: { [string]: { Mesh } },
	pins: { { spot: Attachment, home: CFrame } }, scale: number, free: number, used: number, fresh: boolean,
}
export type Options = { size: number?, follow: boolean?, floor: boolean? } -- size = quantas vezes o tamanho do arquivo; follow = vai junto com `where` o tempo todo
local rigs: { [string]: { Rig } } = {}

-- valor de uma curva do arquivo: 13 pontos iguais no tempo; sem curva, uma reta
function VfxArquivo.curve(list: { number }?, u: number): number
	if not list then
		return u
	end
	local x = math.clamp(u, 0, 1) * (#list - 1)
	local i = math.min(math.floor(x), #list - 2)
	return list[i + 1] + (list[i + 2] - list[i + 1]) * (x - i)
end
local curve = VfxArquivo.curve
local function grown(seq: NumberSequence, k: number, top: number?): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, math.clamp(p.Value * k, 0, top or math.huge), if top then 0 else p.Envelope * k)
	end
	return NumberSequence.new(list)
end

local function build(name: string, data: any): Rig?
	local model = Modelos.copy(name, 2)
	if not model then
		return nil
	end
	local rig: Rig = { model = model, homes = {}, items = {}, bands = {}, molds = {}, copies = {}, pins = {}, scale = 1, free = 0, used = 0, fresh = true }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			if data.malhas[d.Name] then
				rig.molds[d.Name] = d
			elseif d.Name ~= "Risco" then
				table.insert(rig.homes, { part = d, home = d.CFrame, wide = d.Size })
			end
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = false
			rig.items[d.Name] = { e = d, size = d.Size, speed = d.Speed, push = d.Acceleration, z = d.ZOffset, last = d.Lifetime.Max }
		elseif d:IsA("Beam") then
			d.Enabled = false
			rig.bands[d.Name] = { beam = d, w0 = d.Width0, w1 = d.Width1, long = d.TextureLength, clear = d.Transparency, step = -1 }
		elseif d:IsA("Attachment") then
			table.insert(rig.pins, { spot = d, home = d.CFrame })
		end
	end
	for _, mold in pairs(rig.molds) do
		mold.Parent = nil -- só as cópias aparecem
	end
	model.Parent = kit.folder()
	return rig
end
local function resize(rig: Rig, k: number)
	if math.abs(rig.scale - k) < 0.02 then
		return
	end
	rig.scale = k
	for _, h in ipairs(rig.homes) do
		h.part.Size = h.wide * k
	end
	for _, i in pairs(rig.items) do
		i.e.Size, i.e.Speed = grown(i.size, k), NumberRange.new(i.speed.Min * k, i.speed.Max * k)
		i.e.Acceleration, i.e.ZOffset = i.push * k, i.z * k
	end
	for _, p in ipairs(rig.pins) do
		p.spot.CFrame = CF(p.home.Position * k) * p.home.Rotation
	end
	for _, b in pairs(rig.bands) do
		if b.beam.TextureMode ~= Enum.TextureMode.Stretch then
			b.beam.TextureLength = b.long * k
		end
	end
end
local function take(name: string, data: any): Rig?
	local list = rigs[name] or {}
	rigs[name] = list
	local now = os.clock()
	for i = #list, 1, -1 do
		if not list[i].model.Parent then
			table.remove(list, i)
		end
	end
	for _, rig in ipairs(list) do
		if now >= rig.free then
			return rig
		end
	end
	if #list >= MOST then
		return nil
	end
	local rig = build(name, data)
	if rig then
		table.insert(list, rig)
	end
	return rig
end
local function rest(rig: Rig, last: number)
	local now = os.clock()
	rig.free, rig.used = now + last, now
	task.delay(last + IDLE, function()
		if rig.used == now then
			for _, list in pairs(rig.copies) do
				for _, m in ipairs(list) do
					m.part:Destroy()
				end
			end
			for _, mold in pairs(rig.molds) do
				mold:Destroy()
			end
			rig.model:Destroy()
		end
	end)
end
local function rand3(a: Vector3, b: Vector3): Vector3
	return V(a.X + (b.X - a.X) * math.random(), a.Y + (b.Y - a.Y) * math.random(), a.Z + (b.Z - a.Z) * math.random())
end
local function sign(x: number): number
	return if x > 0 then 1 elseif x < 0 then -1 else 0
end
-- põe uma malha viva no ponto dela da vida (u de 0 a 1)
local function pose(m: Mesh, home: CFrame, base: CFrame, d: any, u: number, dt: number, k: number)
	m.part.Size = d.t0:Lerp(d.t1, curve(d.ct, u)) * k
	local go = if d.vai then CFrame.identity:Lerp(d.vai, curve(d.cv, u)) else CFrame.identity
	if d.g0 then
		m.spin += (d.v0 + (d.v1 - d.v0) * curve(d.cg, u)) * dt
		local r = V(math.rad(m.turn.X) + sign(m.turn.X) * m.spin, math.rad(m.turn.Y) + sign(m.turn.Y) * m.spin, math.rad(m.turn.Z) + sign(m.turn.Z) * m.spin)
		local rot = CFrame.fromOrientation(r.X, r.Y, r.Z)
		go = if d.volta then rot * go else go * rot
	end
	local cf = home * go
	m.part.CFrame = base * CF(cf.Position * k) * cf.Rotation
	m.part.Transparency = d.a0 + (d.a1 - d.a0) * curve(d.ca, u)
	if m.body and d.m0 then
		m.body.Scale = d.m0:Lerp(d.m1, curve(d.cm, u)) * k
	end
	if m.image and d.d0 then
		local x = curve(d.cd, u)
		m.image.Transparency = d.d0 + (d.d1 - d.d0) * x
		if d.k0 ~= d.k1 then
			local c = d.k0:Lerp(d.k1, x)
			m.image.Color3 = Color3.new(c.X, c.Y, c.Z)
		end
	end
end
local function hide(m: Mesh)
	m.start = -1
	m.part.Transparency = 1
	if m.image then
		m.image.Transparency = 1
	end
end
local function born(rig: Rig, name: string, d: any, limit: number): Mesh?
	local list = rig.copies[name] or {}
	rig.copies[name] = list
	local free: Mesh? = nil
	for _, m in ipairs(list) do
		if m.start < 0 then
			free = m
			break
		end
	end
	if not free then
		if #list >= limit then
			return nil
		end
		local part = rig.molds[name]:Clone()
		local image = part:FindFirstChildOfClass("Decal")
		free = { part = part, body = part:FindFirstChildOfClass("SpecialMesh"), image = image, start = -1, turn = Vector3.zero, spin = 0, last = 0 }
		if image and d.k0 then
			image.Color3 = Color3.new(d.k0.X, d.k0.Y, d.k0.Z)
		end
		part.Parent = rig.model
		table.insert(list, free :: Mesh)
	end
	local m = free :: Mesh
	m.spin, m.turn = 0, if d.g0 then rand3(d.g0, d.g1) else Vector3.zero
	return m
end

-- quanto dura o efeito inteiro, da primeira peça até a última partícula
local function lengthOf(rig: Rig, data: any): number
	local last = 0
	for name, d in pairs(data.malhas) do
		last = math.max(last, d.espera + (d.por or 0) + d.dura)
	end
	for name, d in pairs(data.faixas) do
		last = math.max(last, d.espera + d.dura)
	end
	for name, d in pairs(data.particulas) do
		local item = rig.items[name]
		last = math.max(last, d.espera + (d.dura or 0) + (if item then item.last else 0))
	end
	return last
end

-- TOCA o efeito `name` com os tempos de `data`. `where` = o corpo de quem usou (a frente é -Z); nil = parou de existir, o efeito fica onde está
-- Devolve uma função que encerra antes da hora (o que já saiu termina de sumir)
function VfxArquivo.play(name: string, data: any, where: () -> CFrame?, options: Options?): (() -> ())?
	local o: Options = options or {}
	local share = math.min(1, Graphics.Current.Effects)
	local first = where()
	if share <= 0 or not first or not kit.visible(first.Position) then
		return nil
	end
	local rig = take(name, data)
	if not rig then
		return nil
	end
	local k = o.size or 1
	resize(rig, k)
	local base: CFrame = first
	local total = lengthOf(rig, data) + 0.1
	rest(rig, total)
	local mark = rig.used
	local function seat()
		for _, h in ipairs(rig.homes) do
			h.part.CFrame = base * CF(h.home.Position * k) * h.home.Rotation
		end
	end
	seat()
	local wait0 = if rig.fresh then 0.03 else 0 -- o Roblox pode ignorar o estouro no mesmo quadro em que a peça nasce
	rig.fresh = false
	local started, stopped = os.clock(), false
	local shot: { [string]: number } = {}
	local link: RBXScriptConnection
	local function close()
		link:Disconnect()
		if rig.used == mark then
			for _, i in pairs(rig.items) do
				i.e.Enabled = false
			end
			for _, b in pairs(rig.bands) do
				b.beam.Enabled = false
			end
			for _, list in pairs(rig.copies) do
				for _, m in ipairs(list) do
					hide(m)
				end
			end
		end
	end
	local function frame(dt: number)
		local t = os.clock() - started
		if rig.used ~= mark or not rig.model.Parent or t > total then
			close()
			return
		end
		if o.follow then
			local now = where()
			if now and ((now.Position - base.Position).Magnitude > 0.01 or now.LookVector:Dot(base.LookVector) < 0.9999) then
				base = now
				seat()
			end
		end
		for id, d in pairs(data.particulas) do -- estoura uma vez e, se o arquivo manda, continua saindo
			local item = rig.items[id]
			if item then
				if not shot[id] and not stopped and t >= d.espera + wait0 then
					shot[id] = 1
					item.e:Emit(if d.conta <= 3 then d.conta else math.max(1, math.floor(d.conta * share + math.random())))
					item.e.Enabled = d.dura ~= nil
				elseif item.e.Enabled and (stopped or t >= d.espera + (d.dura or 0)) then
					item.e.Enabled = false
				end
			end
		end
		for id, d in pairs(data.faixas) do
			local b = rig.bands[id]
			if b then
				local u = (t - d.espera) / math.max(0.01, d.dura)
				local on = u >= 0 and u < 1 and not stopped
				if on then
					b.beam.Width0 = (d.l[1] + (d.l[2] - d.l[1]) * curve(d.c0, u)) * k
					b.beam.Width1 = (d.l[3] + (d.l[4] - d.l[3]) * curve(d.c1, u)) * k
					if d.some then
						local step = math.floor((d.some[1] + (d.some[2] - d.some[1]) * curve(d.cs, u)) * 16 + 0.5)
						if step ~= b.step then
							b.step = step
							b.beam.Transparency = grown(b.clear, step / 16, 1)
						end
					end
				end
				if b.beam.Enabled ~= on then
					b.beam.Enabled = on
				end
			end
		end
		for id, d in pairs(data.malhas) do
			if t >= d.espera then
				local beat = d.ritmo and d.ritmo * share
				local limit = if beat then math.min(CROWD, math.ceil(d.dura * beat) + 1) * d.vezes else d.vezes
				local due = if stopped then shot[id] or 0 elseif beat then math.min(math.floor((t - d.espera) * beat) + 1, math.ceil(d.por * beat)) else 1
				if (shot[id] or 0) < due then
					shot[id] = due
					for _ = 1, d.vezes do
						local m = born(rig, id, d, limit)
						if m then
							m.start, m.last = t, t
						end
					end
				end
				local home = rig.molds[id].CFrame
				for _, m in ipairs(rig.copies[id] or {}) do
					if m.start >= 0 then
						local u = (t - m.start) / math.max(0.01, d.dura)
						if u >= 1 then
							hide(m)
						else
							pose(m, home, base, d, u, dt, k)
						end
					end
				end
			end
		end
	end
	link = RunService.Heartbeat:Connect(frame)
	frame(0)
	return function()
		stopped = true
	end
end

-- RISCOS da carga: nascem na superfície de uma bola em volta de `where`, fazem uma curva e se juntam no meio
function VfxArquivo.streaks(name: string, d: any, where: () -> CFrame?)
	local shelf = Modelos.find(name, 2)
	local mold = shelf and shelf:FindFirstChild("Risco")
	local first = where()
	local share = math.min(1, Graphics.Current.Effects)
	if not mold or not first or share <= 0 or not kit.visible(first.Position) then
		return
	end
	task.spawn(function()
		local count = math.max(1, math.floor(d.ritmo * d.por * share))
		for _ = 1, count do
			local center = where()
			if not center then
				return
			end
			task.spawn(function()
				local part = mold:Clone() :: BasePart
				local out = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
				out = if out.Magnitude > 0.02 then out.Unit else V(0, 1, 0)
				local a = center.Position + out * d.raio
				local b = (CFrame.lookAt(a, a + out, if math.abs(out.Y) > 0.98 then V(1, 0, 0) else V(0, 1, 0)) * CF(d.curvo)).Position
				part.CFrame = CF(a)
				part.Parent = kit.folder()
				local life = d.dura[1] + (d.dura[2] - d.dura[1]) * math.random()
				local t = 0
				while t < life do
					t += task.wait()
					local here = where()
					if not here then
						break
					end
					local u, goal = curve(d.anda, t / life), here.Position
					local w = 1 - u
					part.CFrame = CF(a * w ^ 3 + b * (3 * w * w * u) + goal * (3 * w * u * u + u ^ 3))
				end
				task.wait(0.32) -- o rastro termina de sumir
				part:Destroy()
			end)
			task.wait(d.por / count)
		end
	end)
end

-- baixa as malhas e imagens antes do primeiro uso e deixa uma cópia pronta
local loaded: { [string]: boolean } = {}
function VfxArquivo.preload(name: string, data: any?)
	if loaded[name] then
		return
	end
	loaded[name] = true
	task.spawn(function()
		local shelf = Modelos.find(name, 10)
		if shelf then
			pcall(function()
				ContentProvider:PreloadAsync(shelf:GetDescendants())
			end)
		end
	end)
	if data then
		local rig = take(name, data)
		if rig then
			rest(rig, 0)
		end
	end
end
function VfxArquivo.count(): number -- cópias guardadas agora (usado nos testes)
	local n = 0
	for _, list in pairs(rigs) do
		for _, rig in ipairs(list) do
			n += if rig.model.Parent then 1 else 0
		end
	end
	return n
end

return VfxArquivo
