--!strict
-- VfxSukuna (ModuleScript) — ReplicatedStorage > Modules > VfxSukuna
-- OS GOLPES DO SUKUNA, com os efeitos e as animações dos arquivos do dono do jogo (ReplicatedStorage > Modelos > SukunaChute, SukunaCleave e SukunaFuga, feitos por
-- tools/modelos; AnimationSystem > SukunaPack, feito por tools/anim). TODOS os cortes (clique, Cleave, Dismantle, combos e os do domínio) são só as partículas de SukunaCleaveVFX.rbxm, com as cores,
-- as imagens e os tempos do arquivo: nada é desenhado por cima. O Dismantle é o salto do arquivo dismantlejump.rbxm, que veio sem efeito. A flecha de fogo nasce entre as mãos, voa e queima o chão. As peças são reaproveitadas e se apagam sozinhas
-- depois de um tempo sem uso. Só desenho: dano, alcance e tempo são do servidor. Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local kit, V, CF, ANG, rand = K.kit, K.V, K.CF, K.ANG, K.rand
local rad = math.rad

local VfxSukuna = {}
-- animação de cada golpe da sequência: dois socos, o corte com cada mão, a rajada de cortes e o chute
VfxSukuna.Clips = { "Punch1", "Punch2", "SukunaCorte", "SukunaRajada", "SukunaCorteB", "SukunaChute" }
VfxSukuna.Poses = { RupturaBaseZ = "SukunaDesmantelar", RupturaBaseX = "SukunaCleave", RupturaBaseC = "SukunaComboLento", RupturaAltaZ = "SukunaCleaveRapido", RupturaAltaX = "SukunaCombo" } -- animação de cada habilidade

local WHITE, BLOOD, COAL = Color3.new(1, 1, 1), Color3.fromRGB(196, 12, 24), Color3.fromRGB(40, 8, 12)
local FIRE, WARM = Color3.fromRGB(255, 84, 24), Color3.fromRGB(255, 208, 120)
local MOST = 8 -- cópias de cada peça ao mesmo tempo, somando todos os jogadores
local FEW: { [string]: number } = { Coluna = 3, Raios = 3, Preparo = 14 } -- o pilar de fogo é o mais pesado: menos cópias
local IDLE = 20 -- segundos sem uso até apagar as peças guardadas
local QUICK = 0.45 -- no clique só entram as partículas que duram menos que isto: a luta continua visível

--------------------------------------------------------------------------------
-- AS PEÇAS DOS ARQUIVOS
--------------------------------------------------------------------------------
type Item = { e: ParticleEmitter, count: number, size: NumberSequence, speed: NumberRange, push: Vector3, z: number, last: number }
type Rig = {
	part: BasePart, wide: Vector3, home: CFrame, items: { Item }, pins: { { spot: Attachment, home: CFrame } }, bands: { { beam: Beam, w0: number, w1: number, long: number } },
	scale: number, free: number, used: number, fresh: boolean,
}
local rigs: { [string]: { Rig } } = {}

local function grown(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end
local function build(model: string, piece: string): Rig?
	local shelf = Modelos.find(model, 2)
	local found = shelf and shelf:FindFirstChild(piece)
	if not found then
		return nil
	end
	local part = found:Clone() :: BasePart
	part.Name = "Sukuna" .. piece
	local rig: Rig = { part = part, wide = part.Size, home = part.CFrame, items = {}, pins = {}, bands = {}, scale = 1, free = 0, used = 0, fresh = true }
	for _, d in ipairs(part:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			d.Enabled = false
			table.insert(rig.items, { e = d, count = d.Rate, size = d.Size, speed = d.Speed, push = d.Acceleration, z = d.ZOffset, last = d.Lifetime.Max })
		elseif d:IsA("Attachment") then
			table.insert(rig.pins, { spot = d, home = d.CFrame })
		elseif d:IsA("Beam") then
			d.Enabled = false
			table.insert(rig.bands, { beam = d, w0 = d.Width0, w1 = d.Width1, long = d.TextureLength })
		end
	end
	return rig
end
local function resize(rig: Rig, k: number)
	if math.abs(rig.scale - k) < 0.02 then
		return
	end
	rig.scale = k
	rig.part.Size = rig.wide * k
	for _, i in ipairs(rig.items) do
		i.e.Size, i.e.Speed = grown(i.size, k), NumberRange.new(i.speed.Min * k, i.speed.Max * k)
		i.e.Acceleration, i.e.ZOffset = i.push * k, i.z * k
	end
	for _, p in ipairs(rig.pins) do
		p.spot.CFrame = CF(p.home.Position * k) * p.home.Rotation
	end
	for _, b in ipairs(rig.bands) do
		b.beam.Width0, b.beam.Width1 = b.w0 * k, b.w1 * k
		if b.beam.TextureMode ~= Enum.TextureMode.Stretch then -- esticada, a imagem já acompanha o tamanho
			b.beam.TextureLength = b.long * k
		end
	end
end
local function put(rig: Rig, at: CFrame)
	rig.part.CFrame = at * CF(rig.home.Position * rig.scale) * rig.home.Rotation
end
local function take(model: string, piece: string): Rig?
	local list = rigs[piece] or {}
	rigs[piece] = list
	local now = os.clock()
	for i = #list, 1, -1 do
		if not list[i].part.Parent then
			table.remove(list, i)
		end
	end
	for _, rig in ipairs(list) do
		if now >= rig.free then
			return rig
		end
	end
	if #list >= (FEW[piece] or MOST) then
		return nil -- briga cheia: este golpe fica só com o resto do desenho
	end
	local rig = build(model, piece)
	if rig then
		rig.part.Parent = kit.folder()
		table.insert(list, rig)
	end
	return rig
end
local function rest(rig: Rig, last: number) -- ocupada até a última partícula; muito tempo parada, vai embora
	local now = os.clock()
	rig.free, rig.used = now + last, now
	task.delay(last + IDLE, function()
		if rig.used == now then
			rig.part:Destroy()
		end
	end)
end

-- ESTOURA uma peça do arquivo em `at`, `k` vezes o tamanho dela. `longest` = deixa de fora as partículas que duram mais que isto. `follow` = lugar a cada quadro, por `ride` segundos
function VfxSukuna.fire(model: string, piece: string, at: CFrame, k: number, longest: number?, follow: (() -> CFrame?)?, ride: number?): boolean
	local share = math.min(1, Graphics.Current.Effects)
	if share <= 0 or not kit.visible(at.Position) then
		return false
	end
	local rig = take(model, piece)
	if not rig then
		return false
	end
	resize(rig, k)
	put(rig, at)
	local last = 0
	for _, i in ipairs(rig.items) do
		last = if i.last <= (longest or math.huge) then math.max(last, i.last) else last
	end
	local function burst()
		for _, i in ipairs(rig.items) do
			if i.last <= (longest or math.huge) then
				local n = if i.count <= 3 then i.count else math.floor(i.count * share + math.random())
				i.e:Emit(math.max(1, n))
			end
		end
	end
	if rig.fresh then -- o Roblox pode ignorar o estouro no mesmo quadro em que a peça nasce
		rig.fresh = false
		task.delay(0.03, burst)
	else
		burst()
	end
	rest(rig, math.max(last, ride or 0) + 0.05)
	if follow then
		local mark = rig.used
		task.spawn(function()
			K.Formas.animate(ride or 0.3, function()
				local spot = follow()
				if spot and rig.used == mark and rig.part.Parent then
					put(rig, spot)
				end
			end)
		end)
	end
	return true
end
local fire = VfxSukuna.fire

-- deixa uma de cada pronta, para o primeiro golpe não atrasar
local loaded = false
function VfxSukuna.preload()
	if not loaded then -- várias partículas duram menos de 0,1 s: sem a imagem baixada antes, o corte não aparece
		loaded = true
		task.spawn(function()
			for _, name in ipairs({ "SukunaCleave", "SukunaChute", "SukunaFuga", "SukunaPilar" }) do
				local shelf = Modelos.find(name, 10)
				if shelf then
					pcall(function()
						ContentProvider:PreloadAsync(shelf:GetDescendants())
					end)
				end
			end
		end)
	end
	for _, p in ipairs({ { "SukunaChute", "Corpo" }, { "SukunaChute", "Acerto" }, { "SukunaCleave", "Preparo" }, { "SukunaCleave", "Solta" }, { "SukunaCleave", "Neblina" }, { "SukunaCleave", "Braco" }, { "SukunaFuga", "Flecha" }, { "SukunaFuga", "Chao" }, { "SukunaPilar", "Coluna" }, { "SukunaPilar", "Raios" } }) do
		local rig = take(p[1], p[2])
		if rig then
			rest(rig, 0)
		end
	end
end
function VfxSukuna.count(): number -- peças guardadas agora (usado nos testes)
	local n = 0
	for _, list in pairs(rigs) do
		for _, rig in ipairs(list) do
			n += if rig.part.Parent then 1 else 0
		end
	end
	return n
end

--------------------------------------------------------------------------------
-- OS CORTES DO ARQUIVO (SukunaCleaveVFX.rbxm). O arquivo tem dois momentos, e aqui eles saem iguais: `slash` = "Prepare", os cortes finos que piscam 7 studs à
-- frente; `release` = "Release" com a névoa dela, o estouro que varre tudo para a frente. Tamanho 1 = o do arquivo
--------------------------------------------------------------------------------
local function limb(model: Model?, name: string): BasePart?
	local part = model and model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end
local AHEAD = 7
-- os cortes finos com o meio em `p`
function VfxSukuna.slash(p: Vector3, dir: Vector3, k: number, longest: number?, roll: number?)
	fire("SukunaCleave", "Preparo", K.aim(p - dir * AHEAD * k, dir) * ANG(0, 0, rad(roll or 0)), k, longest)
end
-- o estouro inteiro saindo de `from` para `dir`; `bare` = sem a névoa
function VfxSukuna.release(from: Vector3, dir: Vector3, k: number, bare: boolean?)
	fire("SukunaCleave", "Solta", K.aim(from, dir), k)
	if not bare then
		fire("SukunaCleave", "Neblina", K.aim(from, dir), k)
	end
end
local slash, release = VfxSukuna.slash, VfxSukuna.release
local LEAD = 0.115 -- no arquivo o estouro sai este tanto depois dos cortes finos

--------------------------------------------------------------------------------
-- CLIQUE
--------------------------------------------------------------------------------
local ROLL = { 24, -32, 58, 0, -56 }
-- mesma assinatura dos outros jeitos de lutar (Lutas.Style.Draw)
function VfxSukuna.draw(where: () -> Vector3?, target: Vector3, step: number, color: Color3, _landed: boolean, onBoom: (center: Vector3) -> ())
	local from, move = where(), GameConfig.Chain[step]
	if not from or not move then
		return
	end
	local dir = (target - from) * V(1, 0, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
	local function body(): CFrame?
		local here = where()
		return if here then K.aim(here, dir) else nil
	end
	if move.Radius > 0 then -- O CHUTE: o vento gira com o corpo e o calcanhar desce
		for _, at in ipairs({ 0.08, 0.27 }) do
			task.delay(at, function()
				local cf = body()
				if cf then
					fire("SukunaChute", "Corpo", cf, 1.05, nil, body, 0.2)
				end
			end)
		end
		task.delay(move.Delay, function()
			local here = where()
			if not here then
				return
			end
			local center = here + dir * 3.2
			onBoom(center)
			if not kit.visible(center) then
				return
			end
			local ground = K.floor(center)
			fire("SukunaChute", "Acerto", K.aim(ground, dir), 0.95)
			Audio.play("Slam", 0.5, 1.15, center)
			kit.cracks(ground, move.Radius * 0.7, BLOOD, 9, 1.8)
			kit.groundRing(ground, WHITE, move.Radius, 0.35, 0.8)
			kit.debris(ground, 4, 9, 34, 0.9)
			ImpactoSolo.play({ Position = ground, Radius = move.Radius * 0.6, Intensity = 1.1, Duration = 2, Glow = color })
		end)
	elseif not kit.visible(from) then
		return
	elseif move.Hits > 1 then
		for i = 1, move.Hits do
			task.delay((i - 1) * move.Interval + 0.04, function()
				local here = where()
				if here then
					local p = here + dir * 3.6 + K.side(dir) * rand(-1, 1) + V(0, rand(-0.6, 1.2), 0)
					slash(p, dir, 0.24, QUICK, i * 67 % 180)
				end
			end)
		end
	else
		task.delay(0.09, function()
			local here = where() or from
			local p = here + dir * 3.6 + V(0, 0.5, 0)
			slash(p, dir, if step >= 3 then 0.34 else 0.2, QUICK, ROLL[step])
		end)
	end
end

--------------------------------------------------------------------------------
-- HABILIDADES
--------------------------------------------------------------------------------
local function arm(s: K.Scene, k: number, time: number) -- a mão acende enquanto prepara o corte
	local part = limb(s.model, "Right Arm")
	if part then
		local function at(): CFrame?
			return if part.Parent then K.limb(part) else nil
		end
		fire("SukunaCleave", "Braco", at() :: CFrame, k, nil, at, time)
	end
end
local function sound(s: K.Scene, name: string, volume: number, pitch: number)
	Audio.play(name, volume, pitch, if s.mine then nil else s.pos)
end

-- CLEAVE (X): a mão acende, os cortes finos piscam e o ar da frente abre de uma vez
local CLEAVE: K.Draw = K.burst({
	clean = true,
	cast = function(s, _ground, _radius, time)
		local feet = s.pos - s.dir * s.ability.Range
		task.delay(time * 0.35, arm, s, 1, time * 0.65)
		task.delay(math.max(0, time - LEAD), slash, feet + s.dir * AHEAD, s.dir, 1)
	end,
	hit = function(s)
		release(s.pos - s.dir * s.ability.Range, s.dir, 1)
		sound(s, "Slam", 0.6, 1.2)
	end,
})

-- os cortes correm pela faixa: a cada 9 studs piscam os cortes finos do arquivo, bem onde a onda está passando; no fim ela estoura
local function running(cast: ((s: K.Scene, time: number) -> ())?): K.Draw
	return K.lane({
		clean = true,
		cast = function(s, _ground, _width, time)
			task.delay(time * 0.45, arm, s, 1, time * 0.55)
			task.delay(math.max(0, time - LEAD), slash, s.pos + s.dir * AHEAD, s.dir, 1)
			if cast then
				cast(s, time)
			end
		end,
		launch = function(s, along, _width, time)
			sound(s, "SusanooCorte", 0.7, 1.15)
			release(s.pos, s.dir, 1)
			local n = math.max(3, math.floor(s.ability.Range / 9))
			for i = 1, n do
				task.delay(time * i / n, function()
					slash(along(i / n).Position + V(0, 0.6, 0), s.dir, 1)
				end)
			end
		end,
		step = function() end,
		finish = function(s, goal)
			release(goal - s.dir * 6, s.dir, 1, true)
		end,
	})
end
-- DISMANTLE (Z): o salto do arquivo; de cabeça para baixo, a mão solta os cortes. ENHANCED CLEAVE (Z desperto): o mesmo, em pé
local DISMANTLE: K.Draw = running(function(s)
	kit.dust(K.floor(s.pos), 5, kit.soil(K.floor(s.pos)).color)
end)
local GREAT: K.Draw = running()

-- CURSED COMBO (C) e CURSED BARRAGE (X desperto): cinco cortes seguidos, cada um num ângulo; o último é o estouro inteiro
local function combo(big: number): K.Draw
	return K.burst({
		clean = true,
		cast = function(s, _ground, _radius, time)
			arm(s, 0.7, time)
		end,
		hit = function(s, _ground, _radius, i)
			local p = s.pos + s.dir * rand(-0.5, 2) + K.side(s.dir) * rand(-1.6, 1.6) + V(0, rand(0, 1.4), 0)
			sound(s, "Lamina", 0.4, 0.9 + i * 0.07)
			if i == s.ability.Hits then
				slash(p, s.dir, 1)
				release(s.pos - s.dir * s.ability.Range, s.dir, 1)
			else
				slash(p, s.dir, 0.5 * big, QUICK, (i * 71) % 170 - 85)
			end
		end,
	})
end

--------------------------------------------------------------------------------
-- A FLECHA DE FOGO
--------------------------------------------------------------------------------
local function lit(rig: Rig, on: boolean)
	local share = math.clamp(Graphics.Current.Effects, 0.3, 1)
	for _, i in ipairs(rig.items) do
		i.e.Rate, i.e.Enabled = i.count * share, on
	end
	for _, b in ipairs(rig.bands) do
		b.beam.Enabled = on
	end
end
-- acesa por `time` segundos: `at` diz o lugar e o tamanho em cada instante (t de 0 a 1)
local function burn(piece: string, time: number, at: (t: number) -> (CFrame, number))
	local cf, k = at(0)
	if Graphics.Current.Effects <= 0 or not kit.visible(cf.Position) then
		return
	end
	local rig = take("SukunaFuga", piece)
	if not rig then
		return
	end
	resize(rig, k)
	put(rig, cf)
	rest(rig, time + 1.1)
	lit(rig, true)
	task.spawn(function()
		local step = -1
		K.Formas.animate(time, function(t)
			local spot, size = at(t)
			if math.floor(t * 8) ~= step then -- o tamanho muda em oito degraus: refazer tudo a cada quadro pesa
				step = math.floor(t * 8)
				resize(rig, size)
			end
			put(rig, spot)
		end)
		lit(rig, false)
	end)
end
-- PILAR DE FOGO (arquivo do dono): sobe do chão, fica `time` segundos e afina até sumir. `radius` = raio da explosão no servidor
local PILLAR = 3 -- segundos (no arquivo são 4: aqui a luta continua em volta)
local GROW = 1.7 -- quanto o pilar é maior que o alcance pediria (o dano não muda)
local function swell(ground: Vector3, radius: number, color: Color3, clear: number) -- a onda em cúpula que o arquivo solta junto
	local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color, V(1, 1, 1) * radius * 0.45, CF(ground), 0.6)
	ball.Transparency = clear
	kit.tween(ball, 0.5, { Size = V(1, 0.9, 1) * radius * 2, Transparency = 1 })
end
local function pillar(ground: Vector3, radius: number, time: number)
	if Graphics.Current.Effects <= 0 or not kit.visible(ground) then
		return
	end
	local k = radius / 100 * GROW
	local rig, storm = take("SukunaPilar", "Coluna"), take("SukunaPilar", "Raios")
	if storm then
		resize(storm, k)
		put(storm, CF(ground))
		rest(storm, time + 1)
		lit(storm, true)
		task.delay(time, lit, storm, false)
	end
	if rig then
		resize(rig, k)
		put(rig, CF(ground))
		rest(rig, time + 1.2)
		lit(rig, true)
		if Graphics.Current.Effects < 0.6 then -- gráfico baixo: metade das faixas
			for i, b in ipairs(rig.bands) do
				b.beam.Enabled = i % 2 == 1
			end
		end
		local function shape(tall: number, thick: number) -- no arquivo o pilar está deitado no eixo X da peça
			for _, p in ipairs(rig.pins) do
				local at = p.home.Position * k
				p.spot.CFrame = CF(-rig.wide.X / 2 * k + (at.X + rig.wide.X / 2 * k) * tall, at.Y * thick, at.Z * thick) * p.home.Rotation
			end
			for _, b in ipairs(rig.bands) do
				b.beam.Width0, b.beam.Width1 = b.w0 * k * thick, b.w1 * k * thick
			end
		end
		task.spawn(function()
			K.Formas.animate(0.22, function(t)
				shape(0.05 + 0.95 * t, 1.35 - 0.35 * t)
			end)
			shape(1, 1)
			task.wait(math.max(0, time - 0.22 - 0.4))
			K.Formas.animate(0.4, function(t)
				shape(1, math.max(0.02, 1 - t * t))
			end)
			lit(rig, false)
			shape(1, 1)
		end)
	end
	task.spawn(function()
		for i = 1, K.many(math.floor((time - 0.6) / 0.35)) do
			swell(ground, radius, if i % 2 == 1 then FIRE else COAL, if i % 2 == 1 then 0.75 else 0.5)
			task.wait(0.35)
		end
	end)
end
local function fuga(size: number): K.Draw
	return K.orb({
		hold = function(s, spot, time) -- nasce entre as mãos e cresce até a soltura
			local left, right = limb(s.model, "Left Arm"), limb(s.model, "Right Arm")
			local ground = K.floor(s.pos)
			burn("Flecha", time, function(t)
				local tip = if left and left.Parent then (K.limb(left) * CF(0, -1.2, 0)).Position else spot.Position + s.dir * 2
				local tail = if right and right.Parent then (K.limb(right) * CF(0, -1.1, 0)).Position else spot.Position
				local k = 0.16 + 0.28 * size * math.min(1, t * 1.4)
				return K.aim(tip:Lerp(tail, 0.15) + s.dir * 7 * k, s.dir), k
			end)
			burn("Chao", time, function() return CF(ground + V(0, 0.1, 0)), 0.8 * size end)
			kit.light(kit.anchor(CF(s.pos + s.dir * 2), time + 0.1), FIRE, 26, time, true)
			task.spawn(function() -- o fogo é puxado do chão para as mãos
				for i = 1, math.floor(time / 0.12) do
					kit.tongue(ground + K.polar(i * 2.4, rand(2, 4.5) * size), 1 + i * 0.12, V(0, 0, 0), FIRE, WARM, 0.8, 0.3)
					task.wait(0.12)
				end
			end)
		end,
		fly = function(s, along, time)
			sound(s, "SusanooCorte", 0.6, 0.8)
			local host = kit.anchor(along(0), time + 0.2)
			kit.light(host, FIRE, 40, time, true)
			fire("SukunaChute", "Corpo", K.aim(s.pos + s.dir * 2, s.dir), 1.1 * size)
			burn("Flecha", time, function(t)
				host.CFrame = along(t)
				return along(t) * CF(0, 0, -2), 0.95 * size
			end)
			task.spawn(function() -- o chão fica queimando por onde ela passa
				local n = math.max(2, math.floor(time / 0.07))
				for i = 1, n do
					local ground = K.floor(along(i / n).Position)
					kit.scorch(ground, 3 * size, 3)
					kit.tongue(ground, 2.4 * size, V(0, 0, 0), FIRE, WARM, 1.2, 0.8)
					task.wait(time / n)
				end
			end)
		end,
		boom = function(_s, goal, ground, radius) -- o pilar de fogo do arquivo do dono; o chão racha e fica queimado
			pillar(ground, radius, PILLAR)
			kit.light(kit.anchor(CF(goal + V(0, 6, 0)), PILLAR + 0.1), FIRE, 60, PILLAR)
			kit.groundRing(ground + V(0, 0.3, 0), WARM, radius * 1.25, 0.5, 1.6)
			kit.scorch(ground, radius * 0.85, 7)
			kit.cracks(ground, radius * 0.8, FIRE, 11, 2.6)
			kit.debris(ground, radius * 0.4, 14, 48, 1.2)
			kit.dust(ground, radius * 0.9, kit.soil(ground).color)
			kit.embers(ground + V(0, 3, 0), FIRE, 40, 40, 10)
		end,
	})
end

--------------------------------------------------------------------------------
-- DISMANTLE DUPLO (tecla G, GameConfig.CorteDuplo): a animação do Blender do dono (SukunaCortePack) e os cortes finos e o estouro do arquivo dele, na hora de cada corte
--------------------------------------------------------------------------------
function VfxSukuna.twin(model: Model?, where: () -> Vector3?, pos: Vector3, dir: Vector3, tech: GameConfig.Technique, onCut: (i: number) -> ())
	if model then
		HeroMoves.clip(model, "SukunaDuplo", nil, true, PRIORITY.Habilidade)
	end
	local function alive(): Vector3?
		local here = where()
		local human = model and model:FindFirstChildOfClass("Humanoid")
		return if here and (not human or human.Health > 0) then here else nil
	end
	local hand = limb(model, "Right Arm")
	for i, cut in ipairs(tech.Cuts or {}) do
		local before = if i == 1 then 0 else (tech.Cuts :: { GameConfig.Cut })[i - 1].At
		local glow = math.min(0.4, (cut.At - before) * 0.6)
		task.delay(cut.At - glow, function() -- a mão acende antes do corte
			if hand and hand.Parent and alive() then
				local function at(): CFrame?
					return if hand.Parent then K.limb(hand) else nil
				end
				fire("SukunaCleave", "Braco", at() :: CFrame, 0.6, nil, at, glow)
			end
		end)
		task.delay(math.max(0, cut.At - LEAD), function()
			local here = alive()
			if not here then
				return
			end
			if cut.Arc then -- o que gira: os cortes finos deitados, abertos em leque
				for n = -1, 1 do
					local side = ANG(0, rad(n * cut.Arc / 3), 0):VectorToWorldSpace(dir)
					slash(here + side * AHEAD, side, 1, nil, n * 12)
				end
			else
				slash(here + dir * AHEAD, dir, 1, nil, 90)
			end
		end)
		task.delay(cut.At, function()
			local here = alive()
			if not here then
				return
			end
			onCut(i)
			Audio.play(if cut.Arc then "SusanooCorte" else "Lamina", 0.7, if cut.Arc then 1.1 else 0.85, pos)
			release(here, dir, if cut.Arc then 1.2 else 0.8, not cut.Arc) -- o primeiro sem a névoa: ele precisa continuar visível para o segundo
			if cut.Arc then
				return
			end
			local n = math.max(3, math.floor(cut.Range / 11)) -- o que desce corre pelo chão até o fim do alcance
			for step = 1, n do
				task.delay(step * 0.03, function()
					local spot = here + dir * (cut.Range * step / n)
					slash(spot + V(0, 0.6, 0), dir, 1, nil, 90)
				end)
			end
		end)
	end
end

VfxSukuna.Draw = {
	RupturaBaseZ = DISMANTLE, RupturaBaseX = CLEAVE, RupturaBaseC = combo(1), RupturaBaseV = fuga(1),
	RupturaAltaZ = GREAT, RupturaAltaX = combo(1.25), RupturaAltaC = fuga(0.8),
	RupturaAltaV = function() end, -- a expansão de domínio é uma cena do ClientController (VfxCeifa.domain)
} :: { [string]: K.Draw }

return VfxSukuna
