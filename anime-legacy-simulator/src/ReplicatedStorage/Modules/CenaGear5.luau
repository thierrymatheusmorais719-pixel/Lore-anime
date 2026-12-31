--!strict
-- CenaGear5 (ModuleScript) — ReplicatedStorage > Modules > CenaGear5
-- A cena do Gear 5 (GameConfig.Awakening.Gear5Scene = 8,4 s), sem nenhum título na tela. Coreografia e desenhos próprios deste jogo:
--   0,0 caído de joelhos: quatro batidas de tambor fazem o corpo e o chão pularem · 1,75 ergue a cabeça e a nuvem sai das costas
--   2,0 a nuvem fecha nele como uma bola · 2,6 (Swap) ela estoura: roupa branca, cabelo e nuvem da forma nova · 3,3 salta
--   3,85 senta numa nuvem no céu e ri batendo as pernas · 5,2 mergulha · 5,6 cai e o chão ondula · 6,2 quica · 7,0 estica o punho até o céu
-- O corpo é do PosePoderes, a roupa do Lutas/RoupaModelo e a nuvem do pescoço do NuvemGear5; aqui ficam os efeitos e a câmera. Só no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local PisoBorracha = require(script.Parent:WaitForChild("PisoBorracha"))
local VfxNika = require(script.Parent:WaitForChild("VfxNika"))
local kit, Formas, V, CF, ANG, rand = Vfx.kit, K.Formas, K.V, K.CF, K.ANG, K.rand
local sin, cos = math.sin, math.cos
local WHITE, PEARL, SHADE, GOLD, VIOLET = Color3.new(1, 1, 1), Color3.fromRGB(238, 242, 252), Color3.fromRGB(220, 226, 242), Color3.fromRGB(255, 202, 52), Color3.fromRGB(150, 128, 236)

local CenaGear5 = {}
CenaGear5.Time = GameConfig.Awakening.Gear5Scene
CenaGear5.Beats = { 0.3, 0.6, 1.05, 1.35 }
CenaGear5.Suit, CenaGear5.Land = GameConfig.Awakening.Gear5Swap, 5.6
CenaGear5.Sky = 12 -- altura em que ele se senta, a mesma da pose

type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- `who` = jogador; `char` = corpo dele; `lens` só para quem despertou
function CenaGear5.play(who: Player, char: Model, lens: Lens?)
	local pivot = char:GetPivot()
	local start = pivot.Position
	local look = pivot.LookVector * V(1, 0, 1)
	local face = K.aim(start, if look.Magnitude > 0.05 then look.Unit else V(0, 0, -1))
	local ground = Formas.floor(start, start.Y - 3)
	local where = if lens then nil else start
	local function living(): boolean
		return char.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true
	end
	local function on(time: number, fn: () -> ())
		task.delay(time, function()
			if living() then
				fn()
			end
		end)
	end
	local function shake(power: number, time: number)
		if lens then
			lens.shake(power, time)
		end
	end
	local function wave(strength: number) -- o chão de borracha do Gear 5
		local hit = workspace:Raycast(ground + V(0, 1, 0), V(0, -6, 0))
		if hit then
			PisoBorracha.wave(hit, strength)
		end
	end
	-- as batidas: anel claro no chão, pedrinhas de luz pulam e um arco de tambor aparece nas costas
	for i, time in ipairs(CenaGear5.Beats) do
		on(time, function()
			Audio.play("Impact", 0.75, 0.42 + i * 0.03, where)
			Audio.play("Borracha", 0.35, 0.6, where)
			kit.groundRing(ground + V(0, 0.2, 0), if i % 2 == 0 then GOLD else WHITE, 6 + i * 2.4, 0.42, 0.9)
			K.loose(ground + V(0, 0.4, 0), { mesh = "Estrela", n = 5 + i, size = 0.32, spread = 5 + i, up = 3.4, life = 0.55, color = function(k) return if k % 2 == 0 then GOLD else WHITE end, drop = 4, matte = false })
			shake(0.35 + i * 0.12, 0.14)
		end)
	end
	-- ergue a cabeça: a nuvem sai das costas e sobe rodando
	on(1.72, function()
		Audio.play("Mola", 0.8, 0.7, where)
		VfxNika.puff((face * CF(0, 0.6, 1.4)).Position, 5, 1.2, 8, 0.6)
		shake(0.5, 0.2)
	end)
	on(1.7, function()
		local n, life = K.many(18), CenaGear5.Suit - 1.7 + 0.04
		K.swarm({ n = n, mesh = function(i) return "Gomo" .. i % 3 + 1 end, matte = true, life = life, color = function(i) return if i % 4 == 0 then SHADE elseif i % 2 == 0 then PEARL else WHITE end,
			size = function(i) return 1.5 + i % 3 * 0.25 end, scale = function(t, i) return K.rise(math.clamp(t * 2.2 - i / n * 0.7, 0, 1)) * (1 + 0.12 * sin(t * 30 + i)) end,
			at = function(i, t)
				local k = smooth(t * 1.7) -- de um redemoinho largo para uma bola fechada em volta dele
				local q = i * 2.399 + t * 9 * (1 - 0.4 * k)
				local y = 1 - 2 * (i - 0.5) / n
				local ring = math.sqrt(1 - y * y)
				local far = 7.5 - 5.1 * k
				return CF(start + V(cos(q) * ring * far, 0.6 + y * (2.6 + 0.6 * (1 - k)), sin(q) * ring * far)) * ANG(y * 1.4, -q, q)
			end })
	end)
	-- estouro: sai com a roupa nova
	on(CenaGear5.Suit, function()
		Audio.play("Impact", 0.9, 0.9, where)
		Audio.play("Mola", 0.9, 1.1, where)
		VfxNika.puff(start + V(0, 1, 0), 8, 2, 15, 0.7)
		for k = 1, K.many(12) do
			local way = V(cos(k * 2.4), sin(k * 1.7) * 0.6, sin(k * 2.4))
			Formas.thrust(start + V(0, 1, 0) + way.Unit * 4, way, rand(6, 11), 0.9, if k % 3 == 0 then GOLD else WHITE, rand(0.28, 0.4))
		end
		K.loose(start + V(0, 1, 0), { mesh = "Estrela", n = 14, size = 0.6, spread = 11, up = 7, life = 1.3, color = function(i) return if i % 3 == 0 then VIOLET elseif i % 3 == 1 then GOLD else WHITE end, float = true, drop = 8, matte = false })
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 15, 0.6, 1.2)
		if lens then
			lens.flash(WHITE, 0.12)
		end
		shake(1.1, 0.4)
	end)
	-- salto até a nuvem
	on(3.24, function()
		Audio.play("Dash", 0.8, 0.9, where)
		kit.dust(ground, 4, kit.soil(ground).color)
		VfxNika.puff(ground + V(0, 0.8, 0), 6, 1.4, 9, 0.5, true)
		Formas.thrust(ground, V(0, 1, 0), CenaGear5.Sky + 2, 2.6, WHITE, 0.45)
		wave(0.7)
		shake(0.8, 0.3)
	end)
	on(3.4, function() -- a nuvem do céu: cede quando ele senta, balança com a risada e desmancha quando ele mergulha
		local life = 5.45 - 3.4
		K.swarm({ n = 1, mesh = "Nuvem", matte = true, life = life, color = WHITE, size = 1, at = function() return face * CF(0, CenaGear5.Sky - 2.6, 0) end, frame = function(_, t)
			local now = t * life
			local dip = if now > 0.45 then math.exp(-(now - 0.45) * 3) * sin((now - 0.45) * 15) else 0
			local laugh = sin(now * 15.7) * 0.12
			local grow = K.rise(math.min(1, now * 4)) * (1 - smooth((now - life + 0.25) / 0.25))
			return face * CF(0, CenaGear5.Sky - 3.1 - dip + laugh, 0.3), V(5.2 * (1 + dip * 0.12), 4 * (1 - dip * 0.2), 5) * math.max(0.02, grow)
		end })
		local n = K.many(5)
		K.swarm({ n = n, mesh = "Nuvem", matte = true, life = life + 0.2, color = function(i) return if i % 2 == 0 then PEARL else WHITE end, size = function(i) return 2.6 + i * 0.7 end, scale = function(t) return smooth(t * 5) * (1 - smooth((t - 0.86) / 0.14)) end,
			at = function(i, t) return face * CF(cos(i * 1.3 + 0.4) * 17, CenaGear5.Sky - 3 + i % 3 * 4, 9 + i % 2 * 5) * CF(t * 3, 0, 0) end })
	end)
	on(3.85, function()
		Audio.play("Borracha", 0.8, 1.2, where)
		VfxNika.puff((face * CF(0, CenaGear5.Sky - 2, 0)).Position, 6, 0.9, 8, 0.5, true)
	end)
	for _, time in ipairs({ 4.05, 4.45, 4.85 }) do -- cada risada solta riscos de alegria em volta da cabeça
		on(time, function()
			Audio.play("Mola", 0.35, 1.4, where)
			local head = face * CF(0, CenaGear5.Sky + 2.4, 0)
			for k = -2, 2 do
				local way = (head * ANG(0, 0, k * 0.5)).UpVector
				Formas.thrust(head.Position + way * 2, way, 1.7, 0.3, GOLD, 0.22)
			end
		end)
	end
	on(5.28, function() -- mergulho
		Audio.play("Dash", 0.8, 0.6, where)
		Formas.thrust((face * CF(0, CenaGear5.Sky + 3, 0)).Position, V(0, -1, 0), CenaGear5.Sky + 4, 3, WHITE, 0.4)
	end)
	on(CenaGear5.Land, function()
		Audio.play("Slam", 0.95, 0.8, where)
		Audio.play("Borracha", 0.8, 0.8, where)
		wave(1)
		for k = 1, 4 do
			task.delay((k - 1) * 0.09, function()
				kit.groundRing(ground + V(0, 0.2, 0), if k % 2 == 0 then GOLD else WHITE, 24 * (0.4 + k * 0.2), 0.7, 0.9)
			end)
		end
		VfxNika.puff(ground + V(0, 1.2, 0), 17, 2.1, 16, 0.9, true)
		kit.dust(ground, 7, kit.soil(ground).color)
		shake(1.7, 0.5)
	end)
	on(6.25, function()
		Audio.play("Mola", 0.7, 0.9, where)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 10, 0.5, 0.7)
		wave(0.4)
	end)
	-- o punho vai até o céu, incha e volta num estalo
	on(6.92, function()
		Audio.play("Borracha", 0.9, 0.9, where)
		task.delay(0.16, function()
			if living() then
				local top = (face * CF(1.2, 21, 0)).Position
				VfxNika.puff(top, 8, 1.7, 11, 0.7)
				for k = 1, 5 do
					kit.bolt(top + K.polar(k * 1.26, 2, 0), top + K.polar(k * 1.26, rand(7, 11), rand(-3, 5)), if k % 2 == 0 then VIOLET else GOLD, 0.6, 0.22, 1)
				end
				shake(0.8, 0.3)
			end
		end)
		Borracha.arm(char, { limb = "Right Arm", life = 1.15, alive = living, lag = 15, slim = 0.55,
			at = function(now, from)
				local top = (face * CF(1.2, 21 + sin(now * 26) * math.exp(-now * 5) * 1.2, 0)).Position
				return if now < 0.16 then from:Lerp(top, 1 - (1 - now / 0.16) ^ 3) else top:Lerp(from, math.clamp((now - 0.9) / 0.25, 0, 1) ^ 2)
			end,
			size = function(now) return 1 + 3.6 * smooth(now / 0.2) * (1 - smooth((now - 0.85) / 0.28)) end })
	end)
	on(8.05, function()
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 9, 0.5, 0.6)
		K.loose(start + V(0, 1, 0), { mesh = "Estrela", n = 10, size = 0.5, spread = 7, up = 7, life = 1.1, color = function(i) return if i % 2 == 0 then GOLD else WHITE end, drop = 6, matte = false })
	end)
end

-- câmera, nas medidas do corpo parado (`body`)
function CenaGear5.shots(body: CFrame): { any }
	local h = CenaGear5.Sky
	local function shot(time: number, eye: Vector3, look: Vector3, fov: number, roll: number, cut: boolean?): any
		return { At = time, Eye = body * eye, Look = body * look, Fov = fov, Roll = roll, Cut = cut }
	end
	return {
		shot(0, V(-3.2, -2, -7.4), V(0, -0.6, 0), 46, -5, true), -- rente ao chão: ele caído
		shot(0.9, V(-2.4, -1.9, -6.2), V(0, -0.4, 0), 42, -3),
		shot(0.92, V(4.4, 5.6, -5.4), V(0, -1, 0), 50, 7, true), -- de cima: os anéis das batidas
		shot(1.66, V(3.6, 6.6, -4.8), V(0, -1, 0), 54, 10),
		shot(1.68, V(0.6, -1.4, -5.4), V(0, 0.8, 0), 44, 0, true), -- a cabeça sobe
		shot(2, V(0.4, -1, -9), V(0, 0.8, 0), 50, 0),
		shot(2.55, V(-7, 1.6, -15), V(0, 1, 0), 56, -5), -- a nuvem fecha
		shot(2.75, V(-8, 1, -18), V(0, 2, 0), 64, -4), -- estoura
		shot(3.1, V(-4.6, 0.6, -12), V(0, 2.4, 0), 48, 3),
		shot(3.22, V(7, -1.6, -14), V(0, 4, 0), 70, 5, true), -- o salto
		shot(3.7, V(7, 0, -16), V(0, h, 0), 64, 2),
		shot(3.72, V(5.4, h + 2.2, -10.6), V(0, h - 0.4, 0), 50, -4, true), -- sentado na nuvem
		shot(5.1, V(-4.6, h + 1.4, -9), V(0, h, 0), 46, 3),
		shot(5.16, V(16, 9, -22), V(0, 6, 0), 62, -3, true), -- o mergulho e a onda, de longe
		shot(5.6, V(15, 8, -22), V(0, 0, 0), 62, -2),
		shot(6.7, V(10, 4, -16), V(0, 1, 0), 58, 0),
		shot(6.72, V(-5.4, -1.8, -9.6), V(0.6, 3.4, 0), 66, 6, true), -- de baixo: o punho vai até o céu
		shot(7.7, V(-4.8, -1.6, -8.8), V(0.4, 3, 0), 62, 3),
		shot(8.4, V(-2.6, 0.8, -8.2), V(0, 0.9, 0), 50, 0),
	}
end

return CenaGear5
