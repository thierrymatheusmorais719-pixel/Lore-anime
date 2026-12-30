--!strict
-- VfxInfinito (ModuleScript) — ReplicatedStorage > Modules > VfxInfinito
-- Efeitos do poder Infinito Celeste (roda só no cliente):
--   barrier  Véu Infinito: ondas no ponto em que algo para antes de encostar em você
--   pull     Azul: esfera azul que suga tudo e implode
--   repel    Vermelho: esfera vermelha que voa e explode para fora
--   merge    Vazio Roxo (tecla R): a azul e a vermelha se juntam numa esfera roxa que apaga o caminho — módulo VfxVazio
--   domain   Expansão de Domínio: Vazio Infindo: cúpula de espaço com estrelas, nebulosas e um buraco negro

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local VfxVazio = require(script.Parent:WaitForChild("VfxVazio"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxCupula = require(script.Parent:WaitForChild("VfxCupula"))
local VfxResto = require(script.Parent:WaitForChild("VfxResto"))
local kit = Vfx.kit
local TEX = kit.TEX
local halo = kit.halo
local V = Vector3.new

local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))

local VfxInfinito = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local BLUE, ICE = Color3.fromRGB(20, 100, 255), Color3.fromRGB(120, 215, 255)
local RED, ORANGE = Color3.fromRGB(255, 30, 45), Color3.fromRGB(255, 130, 70)
local PURPLE, PINK = Color3.fromRGB(150, 40, 255), Color3.fromRGB(235, 120, 255)
local GOLD = Color3.fromRGB(255, 200, 120)
local DUST = Color3.fromRGB(190, 180, 170)

-- esfera de energia em camadas (módulo VfxOrbe)
local function orb(color: Color3, second: Color3, size: number, cf: CFrame, life: number, model: string): VfxOrbe.Orb
	return VfxOrbe.new(cf, { Color = color, Hot = second:Lerp(WHITE, 0.35), Size = size * 0.85, Life = life, Model = model })
end

-- chama fn(0..1) a cada quadro durante `time` segundos; quem chama fica esperando
local function animate(time: number, fn: (t: number) -> ())
	local t0 = os.clock()
	while true do
		local t = math.clamp((os.clock() - t0) / time, 0, 1)
		fn(t)
		if t >= 1 then
			return
		end
		task.wait()
	end
end

-- riscos de luz que correm para dentro do ponto
local function inflow(center: Vector3, radius: number, count: number, time: number, color: Color3)
	for _ = 1, count do
		local a, e = math.random() * math.pi * 2, (math.random() - 0.25) * 1.6
		local from = center + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius * (0.55 + math.random() * 0.45)
		task.delay(math.random() * time * 0.5, function()
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Neon, color:Lerp(WHITE, math.random() * 0.5), Vector3.new(0.18, 0.18, 0.6), CFrame.lookAt(from, center), time * 0.6)
			kit.tween(p, time * 0.5, { CFrame = CFrame.lookAt(from:Lerp(center, 0.97), center), Size = Vector3.new(0.08, 0.08, radius * 0.22) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

--------------------------------------------------------------------------------
-- VÉU INFINITO (passivo)
--------------------------------------------------------------------------------
-- `outward` aponta de você para o que foi parado; `strong` = segurou a pancada do boss
function VfxInfinito.barrier(center: Vector3, outward: Vector3, radius: number, strong: boolean)
	if not kit.visible(center) then
		return
	end
	local dir = outward.Magnitude > 0.05 and outward.Unit or Vector3.new(0, 0, -1)
	local spot = center + dir * radius
	local up = math.abs(dir.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis
	local face = CFrame.lookAt(spot, spot + dir, up) * CFrame.Angles(math.rad(90), 0, 0)
	for i = 0, strong and 4 or 2 do
		task.delay(i * 0.09, function()
			kit.ring(face, i % 2 == 0 and ICE or BLUE, 0.2, (strong and 5 or 2) + i * 1.1, 0.6, strong and 0.22 or 0.1)
		end)
	end
	VfxMalha.burst("Onda", face, { Color = ICE, Life = if strong then 0.7 else 0.45, From = V(0.4, 0.4, 0.4), To = V(1, 1.6, 1) * (if strong then 7 else 3), Turn = 1.4, Shade = strong })
	if strong then
		VfxMalha.burst("Vortice", face, { Color = BLUE, Life = 0.6, From = V(1, 1, 1), To = V(5, 7, 5), Turn = -2.5 })
		kit.flash(spot, ICE, 4)
		kit.streaks(spot, ICE, 26, 60, 0.7) -- o golpe se desfaz em riscos de luz antes de encostar
		kit.ring(CFrame.new(center), ICE, radius * 0.6, radius * 1.2, 0.7, 0.3)
	end
end

--------------------------------------------------------------------------------
-- ATRAÇÃO AZUL
--------------------------------------------------------------------------------
-- `rest` = segundos que a nuvem da explosão fica no ar (padrão 13); `palm` e `lead` = a esfera sai deste ponto e leva `lead` segundos até o centro;
-- `pack` = o redemoinho e a explosão são os efeitos do pacote do dono do jogo, no lugar das bolhas e da fumaça
function VfxInfinito.pull(center: Vector3, radius: number, time: number, rest: number?, palm: Vector3?, lead: number?, pack: boolean?)
	if not kit.visible(center) then
		return
	end
	local ground = center + kit.GROUND
	local spot = center + Vector3.new(0, 3, 0)
	local blue = orb(BLUE, ICE, math.clamp(radius * 0.42, 6, 10), CFrame.new(palm or spot), time + 0.3, "OrbeAzul")
	inflow(spot, radius, if pack then 26 else 60, time * 1.3, ICE)
	local here = palm or spot
	if pack then
		VfxGolpes.ride("Redemoinho", function() return CFrame.new(here) end, math.clamp(radius * 1.15, 10, 26), time)
	end
	for i = 0, 3 do -- anéis que fecham no chão e no ar
		task.delay(i * time * 0.2, function()
			kit.ring(CFrame.new(ground + Vector3.new(0, 0.4, 0)), i % 2 == 0 and BLUE or ICE, radius, 2, time * 0.7, 0.5)
			kit.ring(CFrame.new(spot) * CFrame.Angles(0.5 * i, 0, 0.7), ICE, radius * 0.6, 2, time * 0.6, 0.25)
		end)
	end
	for i = 1, 14 do -- pedaços do chão são arrancados e sugados
		local a = i / 14 * math.pi * 2
		local from = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.35 + math.random() * 0.4)
		local s = 0.7 + math.random() * 1.1
		local chunk = kit.solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(95, 85, 80), Vector3.new(s, s * 0.8, s * 1.1), CFrame.new(from), time)
		kit.tween(chunk, time * (0.7 + math.random() * 0.3), { CFrame = CFrame.new(spot) * CFrame.Angles(i, i * 2, 0), Size = Vector3.one * 0.15 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.spawn(function()
		animate(time, function(t)
			local near = if palm and lead then math.clamp(t * time / lead, 0, 1) else 1
			local at = if palm then palm:Lerp(spot, near * near) else spot
			here = at
			blue.move(CFrame.new(at), t < 0.85 and math.min(1, 0.25 + t * 2) or (1 - t) / 0.15)
		end)
		kit.flash(spot, BLUE, 7)
		if VfxMalha.ready() then
			VfxMalha.burst("Coroa", CFrame.new(spot), { Color = ICE, Life = 0.4, From = V(1, 1, 1) * radius * 0.7, To = V(1, 1, 1) * 0.5, Hold = 0.8, Shade = true }) -- implosão: as pontas voltam para o centro
			task.delay(0.16, VfxMalha.burst, "Onda", CFrame.new(spot) * CFrame.Angles(0.25, 0, 0.15), { Color = BLUE, Life = 0.6, From = V(1, 1, 1), To = V(radius * 0.8, radius * 0.5, radius * 0.8), Turn = -1.8, Shade = true })
		else
			kit.dome(spot, BLUE, radius * 0.7, 0.55)
		end
		if pack and VfxGolpes.hit("Azul", CFrame.new(spot), radius * 1.9) then
			VfxGolpes.hit("Bolha", CFrame.new(spot), radius * 2.2)
			kit.streaks(spot, ICE, 30, radius * 5, 0.8)
			kit.cracks(ground, radius * 0.6, ICE, 8, 1.2)
			kit.scorch(ground, radius * 0.45, 2)
			kit.dust(ground, radius * 0.6, DUST)
			return
		end
		kit.burst(spot, BLUE, 18, radius * 0.75, 2, 0.6, -0.5)
		kit.burst(spot, ICE, 10, radius * 0.5, 1.2, 0.5, -0.5)
		kit.streaks(spot, ICE, 50, radius * 5, 0.8)
		kit.energy(spot, BLUE, 22, radius * 2, 6, 0)
		kit.ring(CFrame.new(spot) * CFrame.Angles(0.3, 0, 0.2), ICE, 1, radius * 0.7, 0.5, 0.5)
		kit.cracks(ground, radius * 0.6, ICE, 8, 1.2)
		kit.scorch(ground, radius * 0.45, 2)
		kit.puffs(spot, radius * 0.4, radius * 0.18, ICE, BLUE, 10, 0.6)
		kit.dust(ground, radius * 0.6, DUST)
		VfxResto.play({ Position = spot, Ground = ground, Radius = radius * 0.5, Color = BLUE, Hot = ICE, Time = rest or 13, Form = "Espiral" }) -- fica no ar e evapora
	end)
end

--------------------------------------------------------------------------------
-- REPULSÃO VERMELHA
--------------------------------------------------------------------------------
-- `path` = direção x distância até a explosão; `pack` = como no azul
function VfxInfinito.repel(origin: Vector3, path: Vector3, radius: number, charge: number, speed: number, rest: number?, pack: boolean?)
	if not kit.visible(origin) or path.Magnitude < 0.1 then
		return
	end
	local dir, dist = path.Unit, path.Magnitude
	local start = origin + dir * 3 + Vector3.new(0, 0.8, 0)
	local face = CFrame.lookAt(start, start + dir)
	local travel = dist / speed
	local red = orb(RED, ORANGE, 4.4, face, charge + travel + 0.1, "OrbeVermelho")
	inflow(start, 7, 16, charge * 1.4, ORANGE)
	local here = face
	if pack then
		VfxGolpes.ride("Puxao", function() return here end, 9, charge + travel)
	end
	kit.ring(face * CFrame.Angles(math.rad(90), 0, 0), RED, 5, 0.6, charge, 0.25)
	task.spawn(function()
		animate(charge, function(t)
			red.move(face * CFrame.Angles(0, 0, t * 8), t)
		end)
		kit.flash(start, RED, 3)
		-- rastro preso na esfera
		local tail = kit.anchor(face, travel + 0.6)
		local tailAtt, headAtt = kit.at(tail), kit.at(red.host)
		for order, layer in ipairs({ { 3.4, RED, 0.6 }, { 1.8, RED, 0.1 }, { 0.7, WHITE, 0 } }) do
			local b = kit.beam(tail, tailAtt, headAtt, ColorSequence.new(layer[2] :: Color3), 0, layer[1] :: number, kit.seq(0, 1, 1, layer[3] :: number))
			b.ZOffset = order * 0.1
		end
		local nextRing = 8
		animate(travel, function(t)
			here = face * CFrame.new(0, 0, -dist * t)
			red.move(face * CFrame.new(0, 0, -dist * t) * CFrame.Angles(0, 0, t * 20), 1)
			if dist * t >= nextRing then
				kit.ring(face * CFrame.new(0, 0, -nextRing) * CFrame.Angles(math.rad(90), 0, 0), RED, 0.8, 4, 0.35, 0.2)
				nextRing += 9
			end
		end)
		local hit = start + dir * dist
		local ground = origin + dir * dist + kit.GROUND
		kit.flash(hit, RED, 8)
		if VfxMalha.ready() then -- repulsão: coroa de pontas que rasga o ar e dois aros partidos cruzados
			VfxMalha.burst("Coroa", CFrame.new(hit), { Color = RED, Life = 0.75, From = V(1, 1, 1) * 2, To = V(1, 1, 1) * radius * 1.45, Turn = 0.5, Shade = true })
			VfxMalha.burst("Coroa", CFrame.new(hit) * CFrame.Angles(1, 0, 2), { Color = Color3.fromRGB(255, 190, 150), Life = 0.45, From = V(1, 1, 1), To = V(1, 1, 1) * radius * 0.85, Turn = -0.6 })
			VfxMalha.burst("Onda", face * CFrame.new(0, 0, -dist) * CFrame.Angles(math.rad(90), 0, 0), { Color = ORANGE, Life = 0.7, From = V(1, 1, 1), To = V(radius * 1.25, radius, radius * 1.25), Turn = 1.5, Shade = true })
			task.delay(0.07, VfxMalha.burst, "Onda", CFrame.new(ground + V(0, 1, 0)), { Color = RED, Life = 0.8, From = V(1, 1, 1), To = V(radius * 1.7, radius * 1.2, radius * 1.7), Turn = -1.2 })
		else
			kit.dome(hit, RED, radius * 1.2, 0.6)
		end
		if pack and VfxGolpes.hit("Estilhaco", CFrame.lookAt(hit, hit + dir), radius * 4) then
			VfxGolpes.hit("Bolha", CFrame.new(hit), radius * 3, RED)
			kit.streaks(hit, ORANGE, 50, radius * 11, 1.1)
			kit.scorch(ground, radius, 2.2)
			kit.groundRing(ground, RED, radius * 1.5, 0.6, 1)
			kit.dust(ground, radius, DUST)
			kit.cracks(ground, radius, ORANGE, 10, 1.4)
			kit.rocks(ground, radius * 0.6, 12, 2.2)
			return
		end
		kit.burst(hit, RED, 22, radius * 1.4, 2.8, 0.75, -0.35)
		kit.burst(hit, ORANGE, 12, radius * 0.9, 1.8, 0.6, -0.35)
		kit.scorch(ground, radius, 2.2)
		kit.puffs(hit, radius * 0.85, radius * 0.42, ORANGE, RED, 14, 0.8)
		local a = kit.at(kit.anchor(CFrame.new(hit), 1.6))
		kit.emitter(a, TEX.fireball, WHITE, { Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(15, 55), Drag = 4, Size = kit.seq(0, 4, 0.4, 9, 1, 12),
			RotSpeed = NumberRange.new(-60, 60), Transparency = kit.seq(0, 0, 0.5, 0.3, 1, 1), Brightness = 2 }):Emit(16)
		kit.energy(hit, RED, 34, radius * 5, 7, 4)
		kit.streaks(hit, ORANGE, 80, radius * 11, 1.1)
		kit.embers(hit, ORANGE, 50, 70, -8)
		for i = 0, 2 do
			kit.ring(CFrame.new(hit) * CFrame.Angles(i * 1.1, 0, i * 0.8), i == 1 and ORANGE or RED, 1.5, radius * (1 + i * 0.15), 0.55, 0.6)
		end
		kit.groundRing(ground, RED, radius * 1.5, 0.6, 1)
		kit.dust(ground, radius, DUST)
		kit.cracks(ground, radius, ORANGE, 10, 1.4)
		kit.rocks(ground, radius * 0.6, 12, 2.2)
		VfxResto.play({ Position = hit, Ground = ground, Radius = radius, Color = RED, Hot = ORANGE, Time = rest or 13, Form = "Coroa" }) -- fica no ar e evapora
	end)
end

--------------------------------------------------------------------------------
-- VAZIO ROXO (azul + vermelha): a cena inteira fica no módulo VfxVazio
--------------------------------------------------------------------------------
VfxInfinito.merge = VfxVazio.play

--------------------------------------------------------------------------------
-- DOMÍNIO: COSMOS SEM FIM
--------------------------------------------------------------------------------
type Domain = { stop: () -> () }
local domains: { [any]: Domain } = {}

-- some (só na sua tela) com as árvores e casas dentro da cúpula; devolve a função que mostra tudo de novo
local function hideScenery(center: Vector3, radius: number): () -> ()
	local parts: { BasePart } = {}
	local others: { any } = {}
	local islands = workspace:FindFirstChild("Islands")
	for _, d in ipairs(islands and islands:GetDescendants() or {}) do
		if d:IsA("BasePart") then
			-- o chão da ilha é grande e fica: o piso do domínio cobre
			if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 60 and (d.Position - center).Magnitude < radius + 6 and d.LocalTransparencyModifier < 1 then
				d.LocalTransparencyModifier = 1
				table.insert(parts, d)
			end
		elseif d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") then
			local host = d:FindFirstAncestorWhichIsA("BasePart")
			local effect = d :: any
			-- placas aparecem através de paredes: some também com as que estão perto da cúpula
			if host and effect.Enabled and (host.Position - center).Magnitude < (d:IsA("BillboardGui") and radius * 4 or radius + 6) then
				effect.Enabled = false
				table.insert(others, effect)
			end
		end
	end
	return function()
		for _, p in ipairs(parts) do
			p.LocalTransparencyModifier = 0
		end
		for _, e in ipairs(others) do
			e.Enabled = true
		end
	end
end

local OPEN = 0.55 -- segundos até a cúpula fechar

function VfxInfinito.endDomain(key: any)
	local d = domains[key]
	if d then
		domains[key] = nil
		d.stop()
	end
end

function VfxInfinito.domain(key: any, center: Vector3, facing: Vector3, radius: number, duration: number)
	VfxInfinito.endDomain(key)
	if not kit.visible(center) then
		return
	end
	local life = duration + 2
	local ground = center + kit.GROUND
	local ended = false
	local sky: { BasePart } = {} -- some junto com a casca
	local pieces: { BasePart } = {}
	local effects: { any } = {}
	local restore: () -> () = function() end

	-- por fora: uma esfera preta que engole tudo (de dentro ela não aparece)
	local shell = VfxCupula.new(ground, radius, { Color = Color3.fromRGB(6, 4, 16), Glow = PINK, Open = OPEN, Life = life })
	kit.flash(center, PURPLE, 9)
	kit.groundRing(ground, ICE, radius, OPEN, 1.4)
	kit.streaks(center, ICE, 60, 120, 1)

	task.delay(OPEN, function()
		if ended then
			return
		end
		restore = hideScenery(center, radius)
		kit.flash(center, WHITE, 14)
		-- piso espelhado
		local floor = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.fromRGB(12, 8, 30), Vector3.new(0.3, radius * 2, radius * 2),
			CFrame.new(ground + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), life)
		floor.Reflectance = 0.25
		table.insert(sky, floor)
		-- céu: painéis virados para dentro, do violeta no horizonte ao preto no alto
		local cosmos = VfxMalha.new("Cosmo", CFrame.new(ground), V(1, 1, 1) * radius, { Color = WHITE, Life = life }) -- céu esculpido: nebulosas pintadas numa peça só
		local starry = VfxMalha.new("Estrelas", CFrame.new(ground), V(1, 1, 1) * radius, { Color = WHITE, Life = life })
		if cosmos and starry then
			table.insert(sky, cosmos.part)
			table.insert(sky, starry.part)
			task.spawn(function() -- o céu gira devagar
				local t0 = os.clock()
				while not ended and starry.part.Parent do
					local turn = CFrame.new(ground) * CFrame.Angles(0, (os.clock() - t0) * 0.045, 0)
					cosmos.move(turn, V(1, 1, 1) * radius)
					starry.move(turn * CFrame.Angles(0, (os.clock() - t0) * 0.03, 0), V(1, 1, 1) * radius)
					task.wait()
				end
			end)
		end
		local BANDS, SIDES = if cosmos then 0 else 7, 20
		local step = math.rad(98) / BANDS
		for band = 0, BANDS - 1 do
			local e = math.rad(-6) + (band + 0.5) * step
			local w = 2 * radius * math.cos(math.max(0, e - step / 2)) * math.tan(math.pi / SIDES) * 1.08
			local h = 2 * radius * math.tan(step / 2) * 1.08
			local tint = Color3.fromRGB(44, 18, 92):Lerp(Color3.fromRGB(5, 4, 16), math.min(1, band / (BANDS - 3)))
			for i = 1, SIDES do
				local a = i / SIDES * math.pi * 2
				local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius
				table.insert(sky, kit.solid(Enum.PartType.Block, Enum.Material.Neon, tint, Vector3.new(w, h, 0.4), CFrame.lookAt(p, ground), life))
			end
		end
		-- estrelas
		for i = 1, if starry then 0 else 130 do
			local a, e = math.random() * math.pi * 2, math.asin(math.random())
			local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * (radius - 3)
			local s = 0.12 + math.random() ^ 3 * 0.5
			table.insert(pieces, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, i % 5 == 0 and GOLD or i % 3 == 0 and ICE or WHITE, Vector3.one * s, CFrame.new(p), life))
		end
		-- nebulosas
		local flat = Vector3.new(facing.X, 0, facing.Z)
		local ahead = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
		local base = math.atan2(ahead.Z, ahead.X)
		for i = 1, if cosmos then 4 else 12 do
			local a, e = base + (i / 12) * math.pi * 2 + math.random() * 0.3, 0.2 + math.random() * 0.7
			local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius * 0.86
			-- a peça é comprida e inclinada: as manchas se espalham nela e a nuvem fica irregular, não uma bola
			local host = kit.anchor(CFrame.lookAt(p, center) * CFrame.Angles(0, 0, math.random() - 0.5), life, Vector3.new(radius * 0.8, radius * 0.16, 0.2))
			local color = ({ PURPLE, BLUE, PINK })[i % 3 + 1]
			local cloud = kit.emitter(host, TEX.glow, color, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0, 0.3), Size = kit.seq(0, radius * 0.35, 1, radius * 0.5),
				Transparency = kit.seq(0, 1, 0.08, 0.8, 0.9, 0.82, 1, 1), RotSpeed = NumberRange.new(-6, 6), LightEmission = 1 })
			cloud:Emit(4)
			local wisps = kit.emitter(host, TEX.energy, color:Lerp(WHITE, 0.2), { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0, 0.4), Size = kit.seq(0, radius * 0.22, 1, radius * 0.4),
				Transparency = kit.seq(0, 1, 0.08, 0.5, 0.9, 0.55, 1, 1), RotSpeed = NumberRange.new(-10, 10), Brightness = 2 })
			wisps:Emit(7)
			table.insert(effects, cloud)
			table.insert(effects, wisps)
		end
		-- buraco negro na frente de quem abriu o domínio
		local hole = CFrame.lookAt(ground + ahead * radius * 0.68 + Vector3.new(0, radius * 0.42, 0), center)
		local size = radius * 0.3
		local back = kit.anchor(hole * CFrame.new(0, 0, size * 0.6), life)
		local glow = kit.emitter(kit.at(back), TEX.glow, GOLD, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0), Size = kit.seq(0, size * 3, 1, size * 3.4), Transparency = kit.seq(0, 0.55, 0.9, 0.55, 1, 1), LightEmission = 1 })
		glow:Emit(2)
		table.insert(effects, glow)
		table.insert(pieces, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, BLACK, Vector3.one * size, hole, life))
		local disk = kit.anchor(hole, life)
		table.insert(pieces, disk)
		halo(disk, CFrame.Angles(math.rad(90), 0, 0), GOLD, size * 0.52, size * 0.02) -- luz dobrada em volta da sombra
		for i = 0, 2 do -- disco de matéria inclinado
			halo(disk, CFrame.Angles(0.28, 0, 0.18), if i == 0 then WHITE elseif i == 1 then GOLD else PINK, size * (0.66 + i * 0.2), size * (0.03 + i * 0.02))
		end
		local matter = {}
		for i, tone in ipairs({ Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 130, 215) }) do
			local shape = VfxMalha.new("Disco", hole, V(1, 1, 1), { Color = tone, Life = life })
			if shape then
				table.insert(pieces, shape.part)
				table.insert(matter, { shape = shape, size = size * (0.9 + i * 0.32), speed = 1.5 - i * 0.45 })
			end
		end
		task.spawn(function()
			local t0 = os.clock()
			while not ended and #matter > 0 and matter[1].shape.part.Parent do
				for i, q in ipairs(matter) do
					q.shape.move(hole * CFrame.Angles(0.28, 0, 0.18) * CFrame.Angles(0, (os.clock() - t0) * q.speed + i, 0), V(q.size, q.size * 0.4, q.size))
				end
				task.wait()
			end
		end)
		-- plasma girando no disco: três camadas deitadas nele, cada uma numa velocidade
		local plane = kit.at(disk)
		plane.CFrame = CFrame.Angles(0.28, 0, 0.18)
		for i, tone in ipairs({ WHITE, GOLD, PINK }) do
			local swirl = kit.emitter(plane, if i == 1 then TEX.vortex else TEX.energy, tone, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = kit.seq(0, size * (1.9 + i * 0.5), 1, size * (2 + i * 0.5)), Transparency = kit.seq(0, 1, 0.05, 0.15 + i * 0.12, 0.9, 0.3, 1, 1), RotSpeed = NumberRange.new(150 - i * 30), Brightness = 3, LightEmission = 1 })
			swirl:Emit(2)
			table.insert(effects, swirl)
		end
		-- fios de luz que sobem do piso e ondas no chão, enquanto durar
		task.spawn(function()
			local t0 = os.clock()
			while not ended and os.clock() - t0 < duration - 0.8 do
				kit.ring(CFrame.new(ground + Vector3.new(0, 0.5, 0)), math.random() < 0.5 and PURPLE or ICE, 2, radius * 0.8, 1.6, 0.3)
				for _ = 1, 6 do
					local p = kit.around(ground, radius * 0.8)
					local thread = kit.solid(Enum.PartType.Block, Enum.Material.Neon, math.random() < 0.5 and ICE or PINK, Vector3.new(0.09, 3, 0.09), CFrame.new(p), 1.5)
					kit.tween(thread, 1.4, { CFrame = CFrame.new(p + Vector3.new(0, 26, 0)), Size = Vector3.new(0.03, 10, 0.03) })
				end
				task.wait(0.7)
			end
		end)
	end)

	local function stop()
		if ended then
			return
		end
		ended = true
		restore()
		shell.shatter() -- a casca inteira, no mesmo instante
		for _, p in ipairs(sky) do
			p:Destroy()
		end
		for _, e in ipairs(effects) do -- a peça invisível que segura o efeito vai junto
			local host = if e:IsA("BasePart") then e else e:FindFirstAncestorWhichIsA("BasePart")
			local whole = host or e
			whole:Destroy()
		end
		-- o que flutuava lá dentro é jogado para fora
		for _, p in ipairs(pieces) do
			if p.Parent then
				local away = p.Position - center
				local out = away.Magnitude > 0.1 and away.Unit or Vector3.yAxis
				kit.tween(p, 0.5 + math.random() * 0.4, { CFrame = (p.CFrame + out * (4 + math.random() * 10)) * CFrame.Angles(math.random() * 2, math.random() * 2, 0), Size = p.Size * 0.02, Transparency = 0.6 })
				kit.expire(p, 0.95)
			end
		end
		kit.flash(center, WHITE, 12)
		kit.groundRing(ground, PURPLE, radius, 0.7, 1.2)
		kit.streaks(center, PINK, 70, 130, 1)
	end
	local record = { stop = stop }
	domains[key] = record
	task.delay(duration - VfxCupula.Crack, function()
		if domains[key] == record then
			shell.crack()
		end
	end)
	task.delay(duration, function()
		if domains[key] == record then
			VfxInfinito.endDomain(key)
		end
	end)
end

-- também usados pelo VfxCeifa
VfxInfinito.animate = animate
VfxInfinito.hideScenery = hideScenery

return VfxInfinito
