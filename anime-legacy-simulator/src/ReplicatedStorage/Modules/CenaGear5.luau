--!strict
-- CenaGear5 (ModuleScript) — ReplicatedStorage > Modules > CenaGear5
-- A cena do despertar "Gear 5", de 7 segundos (GameConfig.Awakening.Gear5Scene). Cenas próprias deste jogo:
--   0,0 afunda no chão como numa cama elástica · 1,2 é lançado para cima · 2,0 gira no alto entre fitas e bolhas · 3,1 a roupa branca aparece
--   4,0 mergulha · 4,5 o chão inteiro ondula · 5,2 e 5,7 quica duas vezes · 6,2 pose final
-- O corpo é do PosePoderes, a cova do chão é do AnimationSystem e a roupa do Lutas; aqui ficam os efeitos e a câmera. Só no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = Vfx.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local WHITE, PEARL, GOLD = Color3.new(1, 1, 1), Color3.fromRGB(246, 248, 255), Color3.fromRGB(255, 224, 140)

local CenaGear5 = {}
CenaGear5.Time = GameConfig.Awakening.Gear5Scene
CenaGear5.Suit, CenaGear5.Land = 3.1, 4.5
CenaGear5.Sky = 11 -- altura do salto, a mesma da pose

type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }

local function bubble(p: Vector3, size: number, life: number)
	local b = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, PEARL, V(0.2, 0.2, 0.2), CF(p), life)
	b.Transparency = 0.15
	kit.tween(b, life * 0.4, { Size = V(1, 1, 1) * size }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.delay(life * 0.6, function()
		if b.Parent then
			kit.tween(b, life * 0.4, { Size = V(1, 1, 1) * size * 1.3, Transparency = 1 })
		end
	end)
end
local function rings(ground: Vector3, size: number, count: number)
	for k = 1, count do
		task.delay((k - 1) * 0.09, function()
			kit.groundRing(ground + V(0, 0.2, 0), if k % 2 == 0 then GOLD else WHITE, size * (0.5 + k * 0.25), 0.7, 0.8)
		end)
	end
end

-- `who` = jogador; `root` = corpo dele; `lens` só para quem despertou
function CenaGear5.play(who: Player, char: Model, lens: Lens?)
	local start = char:GetPivot().Position
	local ground = Formas.floor(start, start.Y - 3)
	local top = ground + V(0, CenaGear5.Sky + 3, 0)
	local function at(time: number, fn: () -> ())
		task.delay(time, function()
			if char.Parent and who.Character == char and who:GetAttribute("Awakened") then
				fn()
			end
		end)
	end
	-- afunda: poeira e bolhas saem da beirada da cova
	for k = 0, 2 do
		at(0.15 + k * 0.34, function()
			kit.groundRing(ground + V(0, 0.2, 0), PEARL, 7 + k * 2, 0.5, 0.4)
			bubble(ground + K.polar(k * 2.1, 9, 0.8), 0.9 + k * 0.2, 0.6)
		end)
	end
	for time, name in pairs({ [0.1] = "Borracha", [1.2] = "Mola", [CenaGear5.Suit] = "Impact", [CenaGear5.Land] = "Slam", [4.55] = "Borracha", [5.2] = "Mola", [5.7] = "Mola" }) do
		at(time, function()
			Audio.play(name, 0.7, 1, start)
		end)
	end
	-- lançamento: a mola estica do chão até o alto
	at(1.2, function()
		rings(ground, 13, 2)
		kit.dust(ground, 4, kit.soil(ground).color)
		Formas.thrust(ground, V(0, 1, 0), CenaGear5.Sky + 3, 2.6, WHITE, 0.5)
		for k = 0, 4 do -- argolas que sobem com ele, cada vez menores
			task.delay(k * 0.07, function()
				kit.groundRing(ground + V(0, 1 + k * 2.4, 0), if k % 2 == 0 then WHITE else GOLD, 5.5 - k * 0.7, 0.5, 0.45)
			end)
		end
		if lens then
			lens.shake(0.9, 0.35)
		end
	end)
	-- no alto: fitas de luz fecham em volta dele, com bolhas em órbita
	at(2, function()
		K.swarm({ n = 10, mesh = "Petala", size = V(0.9, 1.6, 0.9), life = 1.3, color = function(i) return if i % 3 == 0 then GOLD else WHITE end, trail = 0.9, glow = WHITE, at = function(i, t)
			local a = i / 10 * TAU + t * 13
			return CF(top) * ANG(i * 0.7, a, 0) * CF(0, 0, -(6.5 - 4.3 * t)) * ANG(0, math.rad(90), 0)
		end })
		for k = 1, K.many(8) do
			task.delay(k * 0.1, function()
				bubble(top + K.polar(k * 2.4, rand(4, 6), rand(-3, 3)), rand(0.5, 1.1), rand(0.6, 1))
			end)
		end
	end)
	-- a roupa aparece: estouro branco e redondo
	at(CenaGear5.Suit, function()
		for k = 1, K.many(9) do -- um anel de bolinhas se abre em volta dele
			bubble(top + K.polar(k / 9 * TAU, 4.5, 0), 0.9, 0.5)
		end
		K.loose(top, { mesh = "Estrela", n = 12, size = 0.6, spread = 9, up = 5, life = 1.4, color = function(i) return if i % 2 == 0 then GOLD else WHITE end, float = true, drop = 7, matte = false })
		if lens then
			lens.flash(WHITE, 0.12)
			lens.shake(0.7, 0.3)
		end
	end)
	at(4.05, function()
		Formas.thrust(top + V(0, 3, 0), V(0, -1, 0), CenaGear5.Sky + 2, 3, WHITE, 0.4)
	end)
	-- queda: o chão ondula em círculos
	at(CenaGear5.Land, function()
		rings(ground, 24, 4)
		kit.dust(ground, 7, kit.soil(ground).color)
		for k = 1, K.many(12) do
			bubble(ground + K.polar(k / 12 * TAU, 9, rand(0.8, 2)), rand(1.4, 3.2), rand(0.6, 1))
		end
		if lens then
			lens.shake(1.6, 0.5)
		end
	end)
	for k, time in ipairs({ 5.2, 5.7 }) do
		at(time, function()
			rings(ground, 13 - k * 3, 2)
		end)
	end
	-- pose final
	at(6.2, function()
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 9, 0.6, 0.6)
		K.loose(start, { mesh = "Estrela", n = 10, size = 0.5, spread = 7, up = 7, life = 1.2, color = function(i) return if i % 2 == 0 then GOLD else WHITE end, drop = 6, matte = false })
	end)
end

-- câmera, nas medidas do corpo parado (`body`)
function CenaGear5.shots(body: CFrame): { any }
	local h = CenaGear5.Sky
	local function shot(time: number, eye: Vector3, look: Vector3, fov: number, roll: number, cut: boolean?): any
		return { At = time, Eye = body * eye, Look = body * look, Fov = fov, Roll = roll, Cut = cut }
	end
	return {
		shot(0, V(-7, 2.6, -11), V(0, -1, 0), 54, -4, true), -- a cova se abrindo
		shot(1.1, V(-6, 2, -9.6), V(0, -4.4, 0), 48, -2),
		shot(1.2, V(9, 5, -19), V(0, 4, 0), 70, 5, true), -- o salto
		shot(2, V(9, 5.4, -20), V(0, h - 3, 0), 64, 3),
		shot(2.01, V(-6, h - 1, -12), V(0, h - 3, 0), 56, -4, true), -- volta em torno dele no ar
		shot(3.05, V(5, h + 0.4, -11), V(0, h - 0.4, 0), 50, 2),
		shot(3.9, V(3.4, h + 1.4, -9.5), V(0, h - 0.4, 0), 50, 0),
		shot(4, V(17, 10, -23), V(0, 5, 0), 62, -3, true), -- o mergulho e a onda, de longe
		shot(4.5, V(16, 10, -23), V(0, 0, 0), 62, -2),
		shot(5.9, V(12, 7, -18), V(0, 1, 0), 58, 0),
		shot(6, V(-4.6, 0.6, -10.5), V(0, 0.4, 0), 52, 4, true), -- pose
		shot(6.9, V(-3, 1, -9), V(0, 0.6, 0), 48, 0),
	}
end

return CenaGear5
