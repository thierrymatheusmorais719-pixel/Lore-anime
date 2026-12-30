--!strict
-- VfxFaisca (ModuleScript) — ReplicatedStorage > Modules > VfxFaisca
-- O RAIO DE VERDADE: canal finíssimo em 3D que quebra em todas as escalas e solta galhos (malha "Faisca"), branco-azulado, com um halo
-- macio na cor do poder. Como a descarga real, ele pisca: a cada 0,04 s muda de caminho e de força, e no fim apaga esmaecendo.
--   bolt  um raio de um ponto a outro · star  descargas saindo de um ponto para todos os lados (a mão ou a batida)
-- Um laço só move todos, as peças são reaproveitadas e há um limite ao mesmo tempo. Sem a malha devolve false e quem chamou usa kit.bolt.
-- Só desenho, no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local TAU = math.pi * 2
local STEP = 1 / 25 -- tempo de cada caminho

local VfxFaisca = {}
VfxFaisca.Most = 56 -- raios ao mesmo tempo (uma peça e um halo cada)

export type Tints = { body: Color3, core: Color3 }
VfxFaisca.Blue = { body = Color3.fromRGB(60, 140, 255), core = Color3.fromRGB(112, 178, 255) } :: Tints

type Skin = { part: BasePart, size: Vector3, center: Vector3, halo: Beam?, a: Attachment?, b: Attachment? }
type Item = {
	name: string, skin: Skin, born: number, life: number, due: number, wide: number, power: number,
	pose: (jump: boolean) -> (CFrame, Vector3),
}
local items: { Item } = {}
local spare: { [string]: { Skin } } = {}
local running = false

local function take(name: string, tints: Tints, halo: boolean): Skin?
	local free = spare[name]
	local skin = free and table.remove(free)
	if not skin then
		local part, size, center = VfxMalha.copy(name)
		if not part then
			return nil
		end
		part.Name, part.CastShadow, part.Material = "Faisca" .. name, false, Enum.Material.Neon
		local made: Skin = { part = part, size = size, center = center }
		if halo then
			local a, b = kit.at(part), kit.at(part)
			made.a, made.b = a, b
			local soft = kit.beam(part, a, b, ColorSequence.new(tints.body), 1, 1, NumberSequence.new(0.45), kit.TEX.glow)
			soft.Segments, soft.LightEmission = 1, 1
			made.halo = soft
		end
		skin = made
	end
	local got = skin :: Skin
	got.part.Color = tints.core
	if got.halo then
		got.halo.Color = ColorSequence.new(tints.body)
	end
	return got
end
local function drop(item: Item)
	item.skin.part.Parent = nil
	local free = spare[item.name] or {}
	spare[item.name] = free
	if #free < 14 then
		table.insert(free, item.skin)
	else
		item.skin.part:Destroy()
	end
end
local function draw(item: Item, jump: boolean, k: number)
	local cf, s = item.pose(jump)
	if jump then -- a corrente nunca é igual: uns instantes mais forte, outros quase apagada
		item.power = if math.random() < 0.18 then 0.45 else 0.8 + math.random() * 0.2
	end
	local fade = math.clamp((k - 0.55) / 0.45, 0, 1)
	local on = item.power * (1 - fade * fade)
	local skin = item.skin
	local base = skin.center * s
	skin.part.Size, skin.part.CFrame = skin.size * s, cf * CF(base)
	skin.part.Transparency = 1 - math.min(1, on * 1.2)
	if skin.halo and skin.a and skin.b then
		skin.a.Position, skin.b.Position = -base, V(0, 0, -s.Z) - base
		skin.halo.Width0, skin.halo.Width1 = item.wide * on, item.wide * 0.4 * on
	end
end
local function run()
	running = true
	while #items > 0 do
		local now = os.clock()
		for i = #items, 1, -1 do
			local item = items[i]
			local k = (now - item.born) / item.life
			if k >= 1 then
				drop(item)
				items[i] = items[#items]
				items[#items] = nil
			else
				local jump = now >= item.due
				if jump then
					item.due = now + STEP
				end
				draw(item, jump, k)
			end
		end
		task.wait()
	end
	running = false
end
local function add(name: string, life: number, tints: Tints, wide: number, pose: (jump: boolean) -> (CFrame, Vector3)): Item?
	if #items >= VfxFaisca.Most * math.min(1, 0.4 + Graphics.Current.Effects * 0.6) or not VfxMalha.has("Estalo3") then
		return nil
	end
	name ..= math.random(1, 3)
	local skin = take(name, tints, wide > 0)
	if not skin then
		return nil
	end
	local now = os.clock()
	local item: Item = { name = name, skin = skin, born = now, life = life, due = now + STEP, wide = wide, power = 1, pose = pose }
	draw(item, true, 0)
	skin.part.Parent = kit.folder()
	table.insert(items, item)
	if not running then
		task.spawn(run)
	end
	return item
end

-- `a` e `b`: ponto fixo ou função (para seguir a mão). `thick` = grossura do canal (1 = normal)
type Spot = Vector3 | () -> Vector3
local function at(spot: Spot): Vector3
	return if type(spot) == "function" then spot() else spot
end
function VfxFaisca.bolt(a: Spot, b: Spot, thick: number, life: number, tints: Tints?): boolean
	local roll, open = 0, 1
	return add("Fio", life, tints or VfxFaisca.Blue, thick * 1.9, function(jump)
		if jump then
			roll, open = math.random() * TAU, 0.8 + math.random() * 0.5
		end
		local from, to = at(a), at(b)
		local long = math.max(0.1, (to - from).Magnitude)
		local dir = (to - from) / long
		local across = (5 + long * 0.45) * thick * open
		local up = if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		return CFrame.lookAt(from, to, up) * ANG(0, 0, roll), V(across, across, long)
	end) ~= nil
end
function VfxFaisca.star(p: Spot, radius: number | () -> number, life: number, tints: Tints?): (() -> ())?
	local turn, fat = CFrame.identity, 1
	local item = add("Estalo", life, tints or VfxFaisca.Blue, 0, function(jump)
		if jump then
			turn, fat = ANG(math.random() * TAU, math.random() * TAU, math.random() * TAU), 0.75 + math.random() * 0.45
		end
		local r = (if type(radius) == "function" then radius() else radius) * fat
		return CF(at(p)) * turn, V(r, r, r)
	end)
	return if item then function()
		item.life = math.min(item.life, os.clock() - item.born + 0.06)
	end else nil
end

-- todo kit.bolt do jogo passa por aqui. Com a tela cheia o raio a mais só não aparece (true), em vez de voltar ao desenho pesado
Vfx.setBolt(function(from, to, color, width, life)
	if not VfxMalha.has("Estalo3") then
		return false
	end
	local pale = math.min(color.R, color.G, color.B)
	VfxFaisca.bolt(from, to, math.clamp(width * 0.95, 0.14, 1.2), math.max(life, 0.1), { body = color, core = color:Lerp(Color3.new(1, 1, 1), if pale < 0.35 then 0.3 else 0.05) })
	return true
end)

return VfxFaisca
