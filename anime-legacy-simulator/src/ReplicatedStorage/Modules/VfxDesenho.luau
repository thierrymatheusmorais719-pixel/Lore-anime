--!strict
-- VfxDesenho (ModuleScript) — ReplicatedStorage > Modules > VfxDesenho
-- A FUMAÇA E A EXPLOSÃO EM DESENHO 2D de TODAS as habilidades: tufos esculpidos (malha "Nuvem") em duas tintas chapadas, que incham, rolam para fora,
-- esfriam do claro ao escuro e somem encolhendo até virar bolinha. Quem chama é o kit (Vfx.kit.dome, dust e puffs), então vale para qualquer golpe.
-- Um laço só move todos os tufos, as peças são reaproveitadas e há um limite ao mesmo tempo. Sem a malha, devolve false e o kit usa as partículas de antes.
-- Só desenho, no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Lighting = game:GetService("Lighting")
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local WHITE, BLACK, GRAY = Color3.new(1, 1, 1), Color3.new(0, 0, 0), Color3.fromRGB(70, 66, 76)
local TAU = math.pi * 2
local SUN = V(0.045, 0.085, 0.03) -- de onde vem a luz do desenho

local VfxDesenho = {}
VfxDesenho.Most = 70 -- tufos ao mesmo tempo; passou disso, o golpe seguinte usa menos

export type Tints = { body: { Color3 }, spot: { Color3 } } -- quente, morna e fria
type Skin = { part: BasePart, size: Vector3, center: Vector3 }
type Tuft = {
	body: Skin, spot: Skin, kind: number, tints: Tints, tone: number,
	born: number, life: number, from: Vector3, go: Vector3, rise: number, size: Vector3, turn: CFrame, spin: Vector3,
}
local tufts: { Tuft } = {}
local spare: { [string]: { Skin } } = {}
local running = false

local function take(name: string, matte: boolean): Skin?
	local free = spare[name]
	local skin = free and table.remove(free)
	if not skin or not skin.part then
		local part, size, center = VfxMalha.copy(name)
		if not part then
			return nil
		end
		part.Name, part.CastShadow = "Nuvem" .. name, false
		skin = { part = part, size = size, center = center }
	end
	local got = skin :: Skin
	got.part.Material = if matte then Enum.Material.SmoothPlastic else Enum.Material.Neon
	got.part.Transparency = 0
	return got
end
local function give(name: string, skin: Skin)
	skin.part.Parent = nil
	local free = spare[name] or {}
	spare[name] = free
	if #free < 24 then
		table.insert(free, skin)
	else
		skin.part:Destroy()
	end
end
local function place(skin: Skin, cf: CFrame, s: Vector3)
	skin.part.Size = skin.size * s
	skin.part.CFrame = cf * CF(skin.center * s)
end
local function blend(k: number, list: { Color3 }): Color3
	return if k < 0.4 then list[1]:Lerp(list[2], k / 0.4) else list[2]:Lerp(list[3], (k - 0.4) / 0.6)
end

local function draw(t: Tuft, now: number): boolean
	local k = (now - t.born) / t.life
	if k >= 1 then
		return false
	end
	k = math.max(0, k)
	local out = 1 - (1 - k) ^ 3
	local swell = math.min(1, 0.35 + k * 6) * (0.75 + 0.25 * out) * (1 - math.clamp((k - 0.45) / 0.55, 0, 1) ^ 1.7)
	local cf = CF(t.from + t.go * out + V(0, t.rise * k * k, 0)) * t.turn * ANG(t.spin.X * out, t.spin.Y * out, t.spin.Z * out)
	local s = t.size * math.max(0.01, swell)
	place(t.body, cf, s)
	place(t.spot, cf + SUN * (s.X + s.Y + s.Z) / 3, s) -- empurrada para o lado da luz: embaixo ela some dentro do corpo e sobra a sombra
	local cold = math.min(1, k * 1.5)
	t.body.part.Color = BLACK:Lerp(blend(cold, t.tints.body), t.tone)
	t.spot.part.Color = blend(cold, t.tints.spot)
	return true
end
local function run()
	running = true
	while #tufts > 0 do
		local now = os.clock()
		for i = #tufts, 1, -1 do
			local t = tufts[i]
			if not draw(t, now) then
				give("Nuvem" .. t.kind, t.body)
				give("Miolo" .. t.kind, t.spot)
				tufts[i] = tufts[#tufts]
				tufts[#tufts] = nil
			end
		end
		task.wait()
	end
	running = false
end

-- um tufo: sai de `from`, anda `go`, sobe `rise` no fim e some
local function tuft(from: Vector3, go: Vector3, rise: number, size: Vector3, tints: Tints, life: number, wait: number, matte: boolean, i: number)
	local kind = i % 3 + 1
	local body, spot = take("Nuvem" .. kind, matte), take("Miolo" .. kind, matte)
	if not body or not spot then
		return
	end
	local flat = go * V(1, 0, 1)
	local face = if flat.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, flat) else CFrame.identity
	local t: Tuft = { body = body, spot = spot, kind = kind, tints = tints, tone = 0.8 + 0.2 * (i * 5 % 4) / 3, born = os.clock() + wait, life = life, from = from, go = go, rise = rise, size = size,
		turn = face * ANG(0, (math.random() - 0.5) * 0.8, 0), spin = V(-1.1 - math.random(), 0, (math.random() - 0.5) * 0.8) }
	draw(t, os.clock())
	body.part.Parent, spot.part.Parent = kit.folder(), kit.folder()
	table.insert(tufts, t)
end
-- quantos cabem agora: menos na qualidade baixa e quando já há muitos na tela
local function room(n: number): number
	local left = VfxDesenho.Most * math.min(1, 0.4 + Graphics.Current.Effects * 0.6) - #tufts
	return math.floor(math.min(n * math.min(1, 0.5 + Graphics.Current.Effects * 0.5), left))
end
local function wake()
	if not running and #tufts > 0 then
		task.spawn(run)
	end
end

-- as tintas de um poder: do claro dele até a fumaça escura com um resto da cor
function VfxDesenho.tints(color: Color3, hot: Color3?): Tints
	if math.max(color.R, color.G, color.B) < 0.3 then
		color = color:Lerp(GRAY, 0.45) -- poder preto: um pouco mais claro, senão vira mancha
	end
	local light = (hot or color:Lerp(WHITE, 0.65)):Lerp(WHITE, 0.25)
	return {
		body = { color:Lerp(light, 0.25), color:Lerp(BLACK, 0.3), color:Lerp(GRAY, 0.35):Lerp(BLACK, 0.55) },
		spot = { light, color:Lerp(light, 0.35), color:Lerp(GRAY, 0.3):Lerp(BLACK, 0.22) },
	}
end

-- fumaça branca de clone e de quem some: não esfria para o escuro
local WHITES: Tints = {
	body = { Color3.fromRGB(196, 204, 224), Color3.fromRGB(180, 188, 210), Color3.fromRGB(166, 174, 196) },
	spot = { Color3.fromRGB(252, 253, 255), Color3.fromRGB(240, 243, 250), Color3.fromRGB(222, 227, 240) },
}
function VfxDesenho.poof(pos: Vector3, radius: number): boolean
	return VfxDesenho.boom(pos, WHITE, radius, 0.34, nil, WHITES)
end

-- EXPLOSÃO: os tufos saem do miolo. `form` diz como: nil = cúpula para todos os lados · "Espiral" = girando em volta do centro ·
-- "Coluna" = sobe em torre, como labareda · "Anel" = coroa baixa que corre pelo chão · "Jato" = leque comprido para `way`, a direção do golpe
function VfxDesenho.boom(pos: Vector3, color: Color3, radius: number, time: number, hot: Color3?, own: Tints?, form: string?, way: Vector3?): boolean
	if not VfxMalha.has("Miolo3") then
		return false
	end
	local n = room(math.clamp(5 + radius * 0.4, 6, 14))
	if n < 3 then
		return false
	end
	local bulk = if radius > 12 then 12 + (radius - 12) * 0.55 else radius -- numa explosão grande abrem-se mais, sem virar parede na frente da luta
	local tints, life, spin = own or VfxDesenho.tints(color, hot), math.clamp(time * 1.7, 0.45, 1.3), math.random() * TAU
	for i = 0, n - 1 do
		local up = -0.15 + 1.1 * (i + 0.5) / n
		local flat = math.sqrt(math.max(0, 1 - up * up))
		local a = spin + i * 2.399
		local dir = V(math.cos(a) * flat, up, math.sin(a) * flat)
		local size = bulk * (0.17 + 0.17 * ((i * 7 + 3) % 5) / 4) -- grandes e pequenos misturados
		local from, go, rise = pos + dir * radius * 0.25, dir * radius * (0.55 + 0.4 * math.random()), radius * 0.35
		local k = (i + 0.5) / n
		if form == "Espiral" then
			local out = V(math.cos(a), 0, math.sin(a))
			from = pos + out * radius * (0.15 + 0.3 * k) + V(0, (k - 0.35) * radius * 0.8, 0)
			go = out * radius * 0.45 + V(-out.Z, 0.12, out.X) * radius * (0.75 - 0.3 * k)
		elseif form == "Coluna" then
			local out = V(math.cos(a), 0, math.sin(a)) * radius * (0.38 - 0.26 * k)
			from, go, rise = pos + out * 0.5 + V(0, -radius * 0.2, 0), out + V(0, radius * (0.1 + 1.5 * k), 0), radius * 0.5
			size *= 1.15 - 0.5 * k
		elseif form == "Anel" then
			local out = V(math.cos(a), 0, math.sin(a))
			from, go, rise = pos + out * radius * 0.3, out * radius * (0.8 + 0.25 * math.random()) + V(0, radius * 0.22 * (i % 2), 0), -radius * 0.12
			size *= 0.85
		elseif form == "Jato" and way then
			local side = V(-way.Z, 0, way.X)
			local open = (k * 2 - 1) * (if i % 2 == 0 then 1 else -0.5)
			from = pos - way * radius * 0.25 + side * open * radius * 0.2
			go = way * radius * (1.25 - 0.6 * math.abs(open)) * (0.6 + 0.4 * math.random()) + side * open * radius * 0.7 + V(0, radius * 0.4 * math.random(), 0)
		end
		tuft(from, go, rise, V(0.95, 0.85, 1.3) * size, tints, life * (0.72 + 0.28 * math.random()), i % 3 * 0.02, false, i)
	end
	wake()
	return true
end
-- claridade do lugar (0,4 a 1): a tinta da poeira não recebe luz, então escurece junto com a hora do dia
local function daylight(): number
	local hour: number = (Lighting :: any).ClockTime or 12
	return if hour > 6.5 and hour < 17.5 then 1 elseif hour > 5.5 and hour < 18.5 then 0.72 else 0.42
end

-- POEIRA: rolos baixos e claros que correm rente ao chão
function VfxDesenho.dust(ground: Vector3, radius: number, tint: Color3): boolean
	if not VfxMalha.has("Miolo3") then
		return false
	end
	local n = room(math.clamp(5 + radius * 0.45, 6, 18))
	if n < 3 then
		return false
	end
	local day = daylight()
	local function shade(white: number): Color3
		return BLACK:Lerp(tint:Lerp(WHITE, white), day)
	end
	local tints: Tints = { body = { shade(0.14), shade(0.08), shade(0.03) }, spot = { shade(0.36), shade(0.26), shade(0.18) } }
	local spin, size = math.random() * TAU, math.clamp(radius * 0.15, 0.7, 1.9)
	for i = 0, n - 1 do
		local a = spin + (i + math.random() * 0.5) / n * TAU
		local out = V(math.cos(a), 0, math.sin(a))
		local s = size * (0.7 + 0.6 * math.random())
		tuft(ground + out * radius * 0.25 + V(0, s * 0.3, 0), out * radius * (0.6 + 0.35 * math.random()), s * 0.7, V(1.5, 0.62, 1.1) * s, tints, 0.55 + 0.35 * math.random(), 0, false, i)
	end
	wake()
	return true
end

-- CORTE: a meia-lua varre o arco, com a faixa clara no fio. `cf` deitado como no kit.slash (o meio do arco em +X)
local cuts = 0
function VfxDesenho.slash(cf: CFrame, color: Color3, radius: number, width: number, time: number, hot: Color3?): boolean
	if cuts >= 22 or not VfxMalha.has("FinoLuz") then
		return false
	end
	local name = if width / radius > 0.13 then "Largo" else "Fino"
	local life = math.max(0.16, time)
	local pale = color.R + color.G + color.B > 2.5
	local deep = if pale then color:Lerp(Color3.fromRGB(120, 140, 190), 0.45) else color
	local flat = Vector3.one * 0.1
	local body = VfxMalha.new(name, cf, flat, { Color = deep, Life = life + 0.2 })
	local edge = VfxMalha.new(name .. "Luz", cf, flat, { Color = hot or color:Lerp(WHITE, 0.8), Life = life + 0.2 })
	if not body or not edge then
		return false
	end
	cuts += 1
	task.spawn(function()
		local t0 = os.clock()
		repeat
			local t = math.min(1, (os.clock() - t0) / life)
			local go = 1 - (1 - t) ^ 4
			local thin = 1 - math.max(0, (t - 0.45) / 0.55) ^ 2
			local at = cf * ANG(0, 1.15 - 1.5 * go, 0)
			local big = radius * (0.8 + 0.24 * go)
			local s = V(big, big * math.max(0.02, thin), big)
			body.move(at, s)
			edge.move(at, s)
			body.part.Color = deep:Lerp(BLACK, 0.5 * (1 - thin))
			body.part.Transparency, edge.part.Transparency = (1 - thin) ^ 2, 1 - thin
			task.wait()
		until t >= 1
		cuts -= 1
		body.part:Destroy()
		edge.part:Destroy()
	end)
	return true
end
-- CORTE QUE VOA: uma meia-lua viajando de frente; `at(t)` olha para onde ela vai, `roll` deita ou levanta o corte
function VfxDesenho.fly(at: (t: number) -> CFrame, size: number, time: number, color: Color3, hot: Color3, roll: number, wide: boolean): boolean
	if cuts >= 22 or not VfxMalha.has("FinoLuz") then
		return false
	end
	local name = if wide then "Largo" else "Fino"
	local list = {}
	for i, look in ipairs({ { name, color }, { name .. "Luz", hot } }) do
		local one = VfxMalha.new(look[1] :: string, at(0), Vector3.one * 0.1, { Color = look[2] :: Color3, Life = time + 0.3 })
		if one then
			list[i] = one
		end
	end
	cuts += 1
	task.spawn(function()
		local t0 = os.clock()
		repeat
			local t = math.min(1, (os.clock() - t0) / time)
			local big = size * math.min(1, 0.45 + t * 5)
			for _, one in pairs(list) do
				one.move(at(t) * ANG(0, 0, roll) * CF(0, 0, size * 0.7) * ANG(0, math.pi / 2, 0), V(big, big, big))
			end
			task.wait()
		until t >= 1
		cuts -= 1
		for _, one in pairs(list) do
			one.part:Destroy()
		end
	end)
	return true
end

return VfxDesenho
