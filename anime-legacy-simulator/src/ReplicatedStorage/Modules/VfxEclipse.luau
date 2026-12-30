--!strict
-- VfxEclipse (ModuleScript) — ReplicatedStorage > Modules > VfxEclipse
-- O desenho da QUEDA DO ECLIPSE (tecla 8 do GuerraIndigo): fios de luz saem da palma e se enrolam no alvo, um disco negro com coroa de luz nasce em cima dele, o chão solta pedras
-- enquanto ele sobe, e o disco desce junto até rachar o chão. Só desenho, no CLIENTE; quem puxa, ergue e dá o dano é o ServerScriptService.ArtesGuerra.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxImpacto = require(script.Parent:WaitForChild("VfxImpacto"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, CF, rad = Vector3.new, CFrame.new, math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local QUARTER = CFrame.Angles(0, math.rad(90), 0)

local VfxEclipse = {}
VfxEclipse.Violet, VfxEclipse.Crown = Color3.fromRGB(150, 84, 255), Color3.fromRGB(255, 214, 150) -- os fios e a coroa do disco
local NIGHT = Color3.fromRGB(12, 6, 24)
local DISC = 4.6 -- raio do disco em studs
local FALL = 0.14 -- o mesmo tempo de descida do servidor

type Point = () -> Vector3?
type Show = { stop: () -> (), landed: Vector3? }
local shows: { [any]: Show } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- o alvo escapou ou quem usou caiu: os fios se partem e o disco se apaga
function VfxEclipse.stop(who: any)
	local s = shows[who]
	if s then
		s.stop()
	end
end
-- o servidor confirmou a captura e disse onde vai ser a batida
function VfxEclipse.pulled(who: any, spot: Vector3)
	local s = shows[who]
	if s then
		s.landed = spot
	end
end

-- `hand` = a palma de quem usou; `target` = o alvo; `charge` = quando os fios chegam; `pull` = segundos do puxão; `total` = do puxão até a batida
-- `heavy` = o alvo não sai do lugar: o disco se forma mais alto e cai sobre ele. `landed` é chamado na batida, com o chão
function VfxEclipse.play(who: any, hand: Point, target: Point, charge: number, pull: number, total: number, radius: number, heavy: boolean, onLand: (Vector3) -> ())
	VfxEclipse.stop(who)
	local from, first = hand(), target()
	if not from or not first or not (kit.visible(from) or kit.visible(first)) then
		return
	end
	local low = Graphics.Current.Effects < 0.6
	local violet, crown = VfxEclipse.Violet, VfxEclipse.Crown
	local alive = true
	local life = charge + total + 1.2
	local palm, prey = kit.anchor(CF(from), life), kit.anchor(CF(first), life)
	local show: Show = { landed = nil, stop = function()
		alive = false
	end }
	shows[who] = show

	-- a palma acende, e a poeira do chão corre para dentro dela
	kit.streaks(from, violet, 12, 18, 0.35)
	kit.groundRing(from + kit.GROUND, violet, 9, 0.35, 0.7)
	local ember = kit.emitter(kit.at(palm), TEX.glow, violet, { Rate = 26, Lifetime = NumberRange.new(0.14, 0.26), Speed = NumberRange.new(0, 2), LockedToPart = true, Size = kit.seq(0, 0.5, 0.4, 1.5, 1, 0.3), Transparency = kit.seq(0, 0.2, 1, 1), LightEmission = 1 })
	kit.light(palm, violet, 16, charge + pull, true)

	-- os fios: cada um dá a volta por um lado e se enrola no alvo
	local threads: { { far: Attachment, near: Attachment, list: { Beam }, turn: number } } = {}
	for i = 1, if low then 3 else 5 do
		local turn = i / (if low then 3 else 5) * TAU
		local near, far = kit.at(palm), kit.at(palm)
		local list: { Beam } = {}
		for order, layer in ipairs({ { 0.9, violet, 0.35 }, { 0.3, WHITE, 0 } }) do
			local w = layer[1] :: number
			local b = kit.beam(palm, near, far, ColorSequence.new(layer[2] :: Color3), w * 0.5, w, NumberSequence.new(layer[3] :: number))
			b.Segments, b.LightEmission, b.ZOffset = 14, 1, order * 0.1
			table.insert(list, b)
		end
		table.insert(threads, { near = near, far = far, list = list, turn = turn })
	end

	-- o disco: noite por dentro, coroa de luz por fora e quatro pontas compridas
	local disc = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, NIGHT, V(0.3, 0.1, 0.1), CF(first + V(0, 6, 0)), life)
	local ring = kit.anchor(CF(first + V(0, 6, 0)), life)
	local bright: { Beam } = {}
	local pins: { { a: Attachment, at: Vector3 } } = {}
	local SIDES = if low then 8 else 12
	local round: { Attachment } = {}
	for i = 1, SIDES do
		local a = i / SIDES * TAU
		local p = kit.at(ring)
		table.insert(round, p)
		table.insert(pins, { a = p, at = V(math.cos(a), math.sin(a), 0) * DISC })
	end
	for i = 1, SIDES do
		for order, layer in ipairs({ { 1.5, violet, 0.5 }, { 0.5, crown, 0 } }) do
			local w = layer[1] :: number
			local b = kit.beam(ring, round[i], round[i % SIDES + 1], ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.Segments, b.LightEmission, b.ZOffset = 1, 1, order * 0.15
			table.insert(bright, b)
		end
	end
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.4
		local root, tip = kit.at(ring), kit.at(ring)
		table.insert(pins, { a = root, at = V(math.cos(a), math.sin(a), 0) * DISC })
		table.insert(pins, { a = tip, at = V(math.cos(a), math.sin(a), 0) * DISC * (if i % 2 == 0 then 2.1 else 1.6) })
		local b = kit.beam(ring, root, tip, ColorSequence.new(crown), 0.8, 0, NumberSequence.new(0, 0.3))
		b.Segments, b.LightEmission = 1, 1
		table.insert(bright, b)
	end
	local pebbles: { { p: Part, at: Vector3, spin: number } } = {}

	task.spawn(function()
		local caught, freed = false, false
		local size = 0
		Formas.animate(charge + total, function(k)
			if not alive then
				return
			end
			local t = k * (charge + total)
			local at, palmAt = target(), hand()
			if palmAt then
				palm.CFrame = CF(palmAt)
			end
			local spot = at or prey.Position
			prey.CFrame = CF(spot)
			local reach = smooth((t - charge * 0.35) / (charge * 0.65))
			local loose = smooth((t - charge - total + 0.45) / 0.3) -- soltam antes da descida
			for i, th in ipairs(threads) do
				local side = V(math.cos(th.turn + t * 7), math.sin(th.turn + t * 7), 0)
				local face = if (spot - palm.Position).Magnitude > 0.5 then CFrame.lookAt(palm.Position, spot) else CF(palm.Position)
				local tip = palm.Position:Lerp(spot, reach) + face:VectorToWorldSpace(side) * 1.5
				local bow = (spot - palm.Position).Magnitude * 0.22 * (1 - smooth((t - charge) / 0.2) * 0.75)
				-- a palma não gira: basta a conta em volta dela. O giro de 90 graus põe o eixo X do ponto, que é por onde o fio sai, na direção pedida
				local out, back = face:VectorToWorldSpace(V(0, 0.01, -1) + side * 0.9), face:VectorToWorldSpace(V(0, 0.01, -1) - side * 0.9)
				local reachAt = tip - palm.Position
				th.near.CFrame = CFrame.lookAt(Vector3.zero, out) * QUARTER
				th.far.CFrame = CFrame.lookAt(reachAt, reachAt + back) * QUARTER
				for n, b in ipairs(th.list) do
					b.CurveSize0, b.CurveSize1 = bow, bow
					b.Width1 = (if n == 1 then 0.9 else 0.3) * (1 - loose)
					b.Width0 = b.Width1 * 0.5
				end
			end
			if t >= charge and not caught then -- agarrou
				caught = true
				ember.Rate = 10
				kit.flash(spot, violet, 1.8)
				kit.streaks(spot, WHITE, 14, 40, 0.4)
				kit.dust(spot + kit.GROUND, 6, kit.soil(spot + kit.GROUND).color)
			end
			-- o disco nasce em cima dele, de frente para a câmera, e desce junto no fim
			local rise = smooth((t - charge - pull * 0.6) / 0.4)
			local drop = math.clamp((t - charge - total + FALL) / FALL, 0, 1)
			size = rise
			local camera = workspace.CurrentCamera
			local high = spot + V(0, if heavy then 24 * (1 - drop * drop) else 7.5 - 5 * drop, 0)
			local face = CFrame.lookAt(high, (if camera then camera.CFrame.Position else high + V(0, 0, 9)) + V(0, 0.01, 0))
			disc.Size = V(0.3, math.max(0.1, DISC * 2 * size), math.max(0.1, DISC * 2 * size))
			disc.CFrame = face * CFrame.Angles(0, rad(90), 0)
			ring.CFrame = face * CFrame.Angles(0, 0, t * 0.9)
			for _, pin in ipairs(pins) do
				pin.a.Position = pin.at * size
			end
			if rise > 0.3 and #pebbles == 0 and not low then -- o chão em volta se solta
				local ground = V(spot.X, (show.landed or spot).Y, spot.Z) + kit.GROUND
				local soil = kit.soil(ground)
				for i = 1, 9 do
					local a, r = i / 9 * TAU, 4 + (i * 7 % 5) * 1.3
					local p = kit.solid(Enum.PartType.Block, soil.material, soil.color, Vector3.one * (0.35 + (i * 3 % 4) * 0.16), CF(ground), life)
					table.insert(pebbles, { p = p, at = ground + V(math.cos(a) * r, 0.2, math.sin(a) * r), spin = i * 1.7 })
				end
			end
			local lift = smooth((t - charge - pull) / 0.5)
			for i, stone in ipairs(pebbles) do
				stone.p.CFrame = CF(stone.at + V(0, lift * (2.5 + i % 4) * (1 - drop), 0)) * CFrame.Angles(stone.spin + t * 3, t * 2, 0)
			end
			if loose >= 1 and not freed then
				freed = true
				kit.streaks(spot, violet, 10, 26, 0.35)
			end
		end)
		ember.Enabled = false
		if shows[who] == show then
			shows[who] = nil
		end
		if alive then
			local last = show.landed or target() or prey.Position
			local ground = V(last.X, last.Y, last.Z) + kit.GROUND
			local soil = VfxImpacto.soil(ground)
			Formas.starburst(ground + V(0, 2, 0), 5, crown, 0.2)
			Formas.crater(ground, radius * 0.62, violet, 6)
			VfxImpacto.play(ground, radius, soil, low)
			kit.cracks(ground, radius * 1.05, violet, if low then 6 else 11, 5, true)
			kit.groundRing(ground, crown, radius * 1.2, 0.5, 1.6)
			onLand(ground)
		end
		for _, b in ipairs(bright) do
			kit.tween(b, 0.22, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad)
		end
		for _, th in ipairs(threads) do
			for _, b in ipairs(th.list) do
				kit.tween(b, 0.18, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad)
			end
		end
		kit.tween(disc, 0.22, { Size = V(0.1, DISC * 3.4 * size + 0.1, DISC * 3.4 * size + 0.1), Transparency = 1 }, Enum.EasingStyle.Quad)
		for _, stone in ipairs(pebbles) do
			kit.tween(stone.p, 0.3, { Size = Vector3.one * 0.05, Transparency = 1 }, Enum.EasingStyle.Quad)
		end
	end)
end

return VfxEclipse
