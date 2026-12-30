--!strict
-- VfxVaria (ModuleScript) — ReplicatedStorage > Modules > VfxVaria
-- O mesmo golpe nunca sai igual duas vezes seguidas. Aqui ficam o sorteio que não repete, a pequena mudança de tom e o DESENHO DO ACERTO:
-- cada personagem tem três formas 3D próprias (estrela, coroa, redemoinho, corte que atravessa, onda de ar ou raio) que se revezam.
-- Roda só no CLIENTE.

local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxFaisca = require(script.Parent:WaitForChild("VfxFaisca"))
local rand = Formas.rand
local CF, ANG, V = CFrame.new, CFrame.Angles, Vector3.new
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local VfxVaria = {}
VfxVaria.Most = 10 -- formas ao mesmo tempo; acima disto o golpe fica só com o resto do desenho

-- sorteia de 1 a `count` sem repetir o último sorteio desta chave
local last: { [any]: number } = {}
function VfxVaria.turn(key: any, count: number): number
	if count < 2 then
		return 1
	end
	local old = last[key]
	local now = if old then (old + math.random(1, count - 1) - 1) % count + 1 else math.random(1, count)
	last[key] = now
	return now
end

-- a mesma cor, um nada mais quente ou mais fria, mais clara ou mais escura
function VfxVaria.tint(c: Color3): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV((h + rand(-0.018, 0.018)) % 1, math.clamp(s * rand(0.9, 1.06), 0, 1), math.clamp(v * rand(0.93, 1.05), 0, 1))
end

local live = 0
local function out(t: number): number
	return 1 - (1 - t) ^ 4
end
-- uma forma que estoura: cresce de um tranco, gira um pouco e acaba afinando
local function shape(name: string, cf: CFrame, size: Vector3, color: Color3, life: number, spin: number, wait: number?, alpha: number?, matte: boolean?)
	if live >= VfxVaria.Most then
		return
	end
	live += 1
	task.spawn(function()
		if wait then
			task.wait(wait)
		end
		local a = alpha or 0
		local one = VfxMalha.new(name, cf, size * 0.15, { Color = color, Life = life + 0.3, Alpha = a, Matte = matte })
		if one then
			local dim = color:Lerp(BLACK, 0.5)
			Formas.animate(life, function(t)
				local grow, thin = 0.2 + 0.8 * out(math.min(1, t * 1.8)), math.max(0, (t - 0.35) / 0.65)
				local s = size * grow
				one.move(cf * ANG(0, spin * out(t), 0), if name == "EstouroRacha1" then V(s.X * (1 + 0.3 * thin), s.Y * (1 - 0.8 * thin), s.Z * (1 - 0.8 * thin)) else s * (1 + 0.12 * thin))
				one.part.Color = color:Lerp(dim, thin)
				one.part.Transparency = a + (1 - a) * thin * thin
			end)
			one.part:Destroy()
		end
		live -= 1
	end)
end

type Blow = { p: Vector3, ground: Vector3, dir: Vector3, r: number, c: Color3, hot: Color3, life: number, low: boolean }
local ANY = function(): CFrame
	return ANG(rand(0, 6.28), rand(0, 6.28), rand(0, 6.28))
end
local FORMS: { [string]: (b: Blow) -> () } = {
	-- estrela irregular: a de fora na cor do golpe, a de dentro quase branca
	Ponta = function(b)
		local n, turn = math.random(1, 2), ANY()
		shape("EstouroPonta" .. n, CF(b.p) * turn, V(1, 1, 1) * b.r * 0.95, b.c:Lerp(b.hot, 0.12), b.life, 0.4)
		shape("EstouroPonta" .. (3 - n), CF(b.p) * turn * ANG(0.6, 0, 0), V(1, 1, 1) * b.r * 0.6, b.hot, b.life * 0.8, -0.5)
	end,
	-- línguas que abrem do chão (ou de trás do alvo, se ele estiver no alto)
	Coroa = function(b)
		local at = if b.low then CF(b.ground + V(0, b.r * 0.04, 0)) * ANG(rand(-0.12, 0.12), rand(0, 6.28), rand(-0.12, 0.12)) else CFrame.lookAt(b.p, b.p + b.dir) * ANG(-math.pi / 2, 0, 0) * ANG(0, rand(0, 6.28), 0)
		local n = math.random(1, 2)
		shape("EstouroCoroa" .. n, at, V(0.86, 0.92, 0.86) * b.r, b.c:Lerp(b.hot, 0.12), b.life, 0.5)
		shape("EstouroCoroa" .. (3 - n), at * ANG(0, 0.4, 0), V(0.55, 0.62, 0.55) * b.r, b.hot, b.life * 0.85, -0.6)
	end,
	-- pás girando, deitadas ou de frente para o golpe
	Giro = function(b)
		local face = CFrame.lookAt(b.p, b.p + b.dir) * ANG(-math.pi / 2 + rand(-0.35, 0.35), 0, rand(-0.35, 0.35))
		local side = if math.random() < 0.5 then -1 else 1
		shape("EstouroGiro1", face * ANG(if side < 0 then math.pi else 0, 0, 0), V(1, 1.4, 1) * b.r * 1.05, b.c:Lerp(b.hot, 0.12), b.life * 1.1, 3.4)
		shape("EstouroGiro1", face * ANG(if side < 0 then math.pi else 0, 1, 0), V(1, 1.4, 1) * b.r * 0.62, b.hot, b.life * 0.9, 4.6)
	end,
	-- o corte que atravessa: dois leques em sentidos opostos, num ângulo sorteado
	Racha = function(b)
		local face = CFrame.lookAt(b.p, b.p + b.dir) * ANG(0, 0, rand(0.35, 1.1) * (if math.random() < 0.5 then -1 else 1))
		shape("EstouroRacha1", face, V(1.35, 0.9, 0.5) * b.r, b.c, b.life, 0)
		shape("EstouroRacha1", face, V(1, 0.5, 0.28) * b.r, b.hot, b.life * 0.85, 0)
	end,
	-- dois cortes em X
	Cruz = function(b)
		local face = CFrame.lookAt(b.p, b.p + b.dir) * ANG(0, 0, rand(-0.25, 0.25))
		for i = -1, 1, 2 do
			shape("EstouroRacha1", face * ANG(0, 0, 0.78 * i), V(1.15, 0.8, 0.4) * b.r, if i < 0 then b.c else b.hot, b.life, 0, if i > 0 then 0.05 else nil)
		end
	end,
	-- o ar empurrado na direção do golpe
	Sopro = function(b)
		for i = 0, 1 do
			local face = CFrame.lookAt(b.p + b.dir * b.r * (0.25 + 0.45 * i), b.p + b.dir * b.r * 4) * ANG(0, 0, rand(0, 6.28))
			shape("Sopro" .. (i + 1), face, V(0.8 - 0.25 * i, 0.8 - 0.25 * i, 0.9) * b.r, b.hot:Lerp(WHITE, 0.35), b.life * 1.2, 0, i * 0.05, 0.35, true)
		end
		shape("EstouroPonta1", CF(b.p) * ANY(), V(1, 1, 1) * b.r * 0.5, b.hot, b.life * 0.7, 0.4)
	end,
	-- descarga: raios de verdade saindo do ponto do acerto
	Raio = function(b)
		if not VfxMalha.has("Estalo3") then
			return
		end
		VfxFaisca.star(b.p, b.r * 0.85, b.life + 0.1, { body = b.c, core = b.hot })
		if b.low then
			for i = 1, 3 do
				local a = i / 3 * 6.28 + rand(-0.6, 0.6)
				VfxFaisca.bolt(b.p, b.ground + V(math.cos(a), 0, math.sin(a)) * b.r * rand(0.8, 1.2), 0.3, b.life, { body = b.c, core = b.hot })
			end
		end
	end,
	-- um raio que cai do alto no lugar do acerto
	Queda = function(b)
		if not VfxMalha.has("Estalo3") then
			return
		end
		local top = b.p + V(rand(-0.4, 0.4), 1.9, rand(-0.4, 0.4)) * b.r
		VfxFaisca.bolt(top, if b.low then b.ground else b.p, 0.55, b.life + 0.05, { body = b.c, core = b.hot })
		VfxFaisca.star(b.p, b.r * 0.5, b.life, { body = b.c, core = b.hot })
	end,
}
-- as três formas de cada personagem (número da ficha; os nomes são os materiais de VfxElementos)
local LOOKS: { [any]: { string } } = {
	{ "Giro", "Sopro", "Ponta" }, { "Raio", "Queda", "Ponta" }, { "Racha", "Ponta", "Cruz" }, { "Racha", "Cruz", "Giro" }, { "Sopro", "Ponta" },
	{ "Coroa", "Ponta", "Sopro" }, { "Coroa", "Giro", "Ponta" }, { "Ponta", "Sopro", "Coroa" }, { "Coroa", "Giro", "Racha" }, { "Ponta", "Giro", "Sopro" },
	{ "Racha", "Cruz" }, { "Coroa", "Racha", "Ponta" }, { "Raio", "Queda", "Racha" }, { "Giro", "Racha", "Sopro" }, { "Coroa", "Giro", "Racha" }, { "Coroa", "Sopro", "Giro" },
	Fogo = { "Coroa", "Ponta", "Giro" }, Gelo = { "Coroa", "Ponta" }, Raio = { "Raio", "Queda" }, Sombra = { "Coroa", "Racha", "Ponta" }, Vento = { "Giro", "Racha", "Sopro" }, Energia = { "Ponta", "Coroa", "Sopro" },
}
VfxVaria.Looks, VfxVaria.Forms = LOOKS, FORMS

-- desenha o acerto no lugar `p`. `kind` = número do personagem ou nome do material. Devolve o nome da forma que saiu
function VfxVaria.impact(kind: any, p: Vector3, ground: Vector3, dir: Vector3, r: number, big: boolean, c: Color3, hot: Color3): string?
	local list = LOOKS[kind]
	if not list or r <= 0 or live >= VfxVaria.Most or not VfxMalha.has("EstouroPonta1") then
		return nil
	end
	local name = list[VfxVaria.turn(kind, #list)]
	local flat = if dir.Magnitude > 0.01 then dir.Unit else V(0, 0, -1)
	if math.abs(flat.Y) > 0.98 then
		flat = V(0.2, flat.Y, 0).Unit
	end
	if math.max(c.R, c.G, c.B) < 0.35 then
		c = c:Lerp(hot, 0.35) -- poder preto: forma escura demais vira mancha
	end
	FORMS[name]({ p = p, ground = ground, dir = flat, r = math.clamp(r * (if big then 0.72 else 0.68), 2, 17), c = VfxVaria.tint(c), hot = VfxVaria.tint(hot), life = if big then 0.46 else 0.3, low = p.Y - ground.Y < r * 0.8 + 4 })
	return name
end
function VfxVaria.alive(): number
	return live
end

return VfxVaria
