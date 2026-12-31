--!strict
-- SkinTexture (ModuleScript) — ReplicatedStorage > Modules > SkinTexture
-- Desenha, por conta, imagens de superfície que se repetem sem emenda: Couro (rugas e poros), Pano (trama de fios), Cabelo (fios compridos),
-- Escama (células claras com a beira roxa, das asas de energia), Pelo (tracinhos curvos entalhados), Fera (fios compridos e finos, escuros entre um e outro) e Aco (riscos de lixa e gastos). São claras e quase sem cor: a cor vem da pintura da malha e a imagem só põe o relevo por cima.
-- Roda no CLIENTE; cada imagem é feita uma vez. Se o Roblox não liberar a criação de imagens, devolve nil e a malha fica só com a pintura.

local AssetService = game:GetService("AssetService")
local FoamTexture = require(script.Parent:WaitForChild("FoamTexture"))

local SkinTexture = {}
SkinTexture.Calm = Vector2.new(0.004, 0.004) -- cantinho liso da imagem Pelo: as partes sem pelo usam só ele
local PIXELS = 256
local FINE: { [string]: number } = { Pelo = 512, Pele = 512, Fera = 512 } -- pontos por lado das que precisam de traço fino
local EDGE: { [string]: Color3 } = { Escama = Color3.fromRGB(156, 70, 244) } -- imagem de duas cores: branca no meio e esta na beira
local WARM: { [string]: boolean } = { Pelo = true, Pele = true } -- a sombra dos traços puxa para o marrom, em vez do cinza
export type Look = "Wano" | "Couro" | "Pano" | "Cabelo" | "Aco" | "Pelo" | "Fera" | "Pele" | "Escama"
type Field = (number, number) -> number

local made: { [string]: Content } = {}
local state: { [string]: string } = {} -- "fazendo", "pronta" ou "falhou"

-- faixas de fios ao longo de V: `count` fios de altura sorteada
local function strands(count: number, seed: number): Field
	local random = Random.new(seed)
	local list = table.create(count, 0)
	for i = 1, count do
		list[i] = random:NextNumber()
	end
	return function(u: number, _v: number): number
		local x = u * count
		local i = x // 1
		local f = x - i
		return list[i % count + 1] * (0.35 + 0.65 * math.sin(f * math.pi)) -- cada fio é redondo
	end
end

-- pelo entalhado: tracinhos curvos riscados na pele, cada um com um sulco fundo e uma beirada que acende, em grupos que correm juntos
local function strokes(count: number, long: number, wide: number, seed: number, into: buffer, size: number)
	local random = Random.new(seed)
	local side = math.ceil(math.sqrt(count))
	for i = 0, side * side - 1 do
		local x, y = (i % side + random:NextNumber()) / side, (i // side + random:NextNumber()) / side
		local flow = math.sin(x * 6.283 * 2 + math.sin(y * 6.283) * 1.4) * 0.55 + math.cos(y * 6.283 * 2) * 0.35 -- os vizinhos viram para o mesmo lado
		local angle, bend = flow + random:NextNumber(-0.35, 0.35), random:NextNumber(0.5, 1.3) * (if random:NextNumber() < 0.7 then 1 else -1)
		local reach, thick, deep = long * random:NextNumber(0.6, 1.35), wide * random:NextNumber(0.7, 1.3), random:NextNumber(0.35, 1)
		local steps = math.ceil(reach * size * 1.4)
		local px, py = x * size, y * size
		for s = 0, steps do
			local t = s / steps
			local a = angle + bend * (t - 0.5) * 1.5
			px += math.sin(a) * reach * size / steps
			py += math.cos(a) * reach * size / steps
			local body = math.sin(t * math.pi) ^ 0.6 * (1 - 0.35 * t)
			local r = thick * size * body
			if r > 0.3 then
				for k = -math.ceil(r), math.ceil(r * 3) do -- atravessa o traço: de um lado o sulco, do outro a beirada
					local d = k / r
					local add = if d < 1 then -(1 - d * d) else math.sin((d - 1) / 2 * math.pi) * 0.42
					local at = ((py - math.sin(a) * k) // 1 % size * size + (px + math.cos(a) * k) // 1 % size) * 4
					local old = buffer.readf32(into, at)
					local new = add * deep * body
					if d < 1 then
						buffer.writef32(into, at, math.min(old, new))
					elseif d < 3 and old >= 0 then
						buffer.writef32(into, at, math.max(old, new))
					end
				end
			end
		end
	end
end

-- relevo de 0 (fundo) a 1 (alto) e quanto a luz lateral aparece
local FIELD: { [string]: () -> (Field, number, number) } = {
	Couro = function()
		local big, small, wide, fine, grain = FoamTexture.bubbles(9, 5), FoamTexture.bubbles(24, 8), FoamTexture.blotches(4, 2), FoamTexture.blotches(12, 6), FoamTexture.blotches(96, 4)
		return function(u, v)
			local a, b = fine(u, v) - 0.5, fine(v, u) - 0.5
			local x, y = (u + a * 0.05) % 1, (v + b * 0.05) % 1 -- rugas tortas
			local crease = math.clamp(big(x, y) / 0.2, 0, 1)
			local pore = math.clamp(small(x, y) / 0.28, 0, 1)
			return crease ^ 0.6 * 0.5 + pore ^ 0.7 * 0.26 + wide(u, v) * 0.12 + grain(u, v) * 0.12
		end, 2.4, 0.52
	end,
	Pano = function()
		local slub, wear, grain = FoamTexture.blotches(9, 12), FoamTexture.blotches(5, 14), FoamTexture.blotches(110, 16)
		local THREADS = 40
		return function(u, v)
			local x, y = u * THREADS, v * THREADS
			local over = (x // 1 + y // 1) % 2 == 0 -- o fio de pé passa por cima e por baixo do deitado
			local fx, fy = x % 1, y % 1
			local along, across = if over then fy else fx, if over then fx else fy
			local thread = math.sin(across * math.pi) ^ 0.7 * (0.55 + 0.45 * math.sin(along * math.pi))
			return thread * (0.5 + 0.2 * slub(u, v)) + wear(u, v) * 0.18 + grain(u, v) * 0.14
		end, 1.5, 0.56
	end,
	Cabelo = function()
		local thick, thin, hair, bend, tone = strands(14, 21), strands(37, 22), strands(90, 23), FoamTexture.blotches(3, 24), FoamTexture.blotches(6, 25)
		return function(u, v)
			local x = (u + (bend(u, v) - 0.5) * 0.09) % 1 -- os fios ondulam
			return thick(x, v) * 0.42 + thin(x, v) * 0.3 + hair(x, v) * 0.16 + tone(u, v) * 0.12
		end, 2, 0.5
	end,
	Pelo = function()
		local size = FINE.Pelo
		local carved = buffer.create(size * size * 4)
		strokes(196, 0.1, 0.0062, 42, carved, size) -- os miúdos primeiro, os grandes por cima
		task.wait()
		strokes(100, 0.19, 0.0115, 41, carved, size)
		task.wait()
		local tone, wide = FoamTexture.blotches(6, 44), FoamTexture.blotches(3, 43)
		return function(u, v)
			if u < 0.02 and v < 0.02 then
				return 0.62
			end
			local cut = buffer.readf32(carved, (v * size // 1 % size * size + u * size // 1 % size) * 4)
			return 0.6 + cut * 0.85 + (tone(u, v) - 0.5) * 0.2 + (wide(u, v) - 0.5) * 0.16
		end, 0.9, 0.56
	end,
	Fera = function() -- fios de pincel: quase tudo corre no mesmo sentido, com vãos escuros entre as mechas
		local size = FINE.Fera
		local carved = buffer.create(size * size * 4)
		strokes(484, 0.2, 0.0036, 71, carved, size)
		task.wait()
		strokes(196, 0.3, 0.0068, 72, carved, size)
		task.wait()
		local wide = FoamTexture.blotches(5, 73)
		return function(u, v)
			local cut = buffer.readf32(carved, (v * size // 1 % size * size + u * size // 1 % size) * 4)
			return 1.3 + (if cut < 0 then cut * 1.5 else cut * 1.7) + (wide(u, v) - 0.5) * 0.5
		end, 0.35, 0.12
	end,
	Pele = function() -- rosto e mãos: poros, manchas suaves e uns poucos riscos de pelo
		local size = FINE.Pele
		local carved = buffer.create(size * size * 4)
		strokes(49, 0.07, 0.004, 51, carved, size)
		strokes(25, 0.12, 0.006, 52, carved, size)
		task.wait()
		local pore, wrinkle, tone, wide = FoamTexture.bubbles(34, 53), FoamTexture.bubbles(11, 54), FoamTexture.blotches(9, 55), FoamTexture.blotches(3, 56)
		return function(u, v)
			if u < 0.02 and v < 0.02 then
				return 0.62
			end
			local cut = buffer.readf32(carved, (v * size // 1 % size * size + u * size // 1 % size) * 4)
			return 0.6 + cut * 0.34 + (math.clamp(pore(u, v) / 0.3, 0, 1) - 0.8) * 0.12 + (math.clamp(wrinkle(u, v) / 0.12, 0, 1) - 0.9) * 0.14 + (tone(u, v) - 0.5) * 0.22 + (wide(u, v) - 0.5) * 0.2
		end, 1.1, 0.56
	end,
	Escama = function()
		local cell, bend, tone = FoamTexture.bubbles(9, 61), FoamTexture.blotches(8, 62), FoamTexture.blotches(5, 63)
		return function(u, v)
			local x, y = (u + (bend(u, v) - 0.5) * 0.03) % 1, (v + (bend(v, u) - 0.5) * 0.03) % 1
			return math.clamp((cell(x, y) - 0.05) / (0.12 + 0.12 * tone(u, v)), 0, 1)
		end, 0, 0
	end,
	Aco = function()
		local line, fine, stain, chip = strands(60, 31), strands(120, 32), FoamTexture.blotches(6, 33), FoamTexture.blotches(26, 34)
		return function(u, v)
			local worn = math.clamp((chip(u, v) * 0.6 + stain(u, v) * 0.4 - 0.56) * 6, 0, 1) -- manchas gastas
			return 0.44 + line(u, v) * 0.2 + fine(u, v) * 0.16 + stain(u, v) * 0.2 - worn * 0.3
		end, 1.1, 0.66
	end,
}

-- o desenho do mapa de Wano já vem pronto (WanoPintura), em cinza
local function ready(): Content
	local art = require(script.Parent:WaitForChild("WanoPintura"))
	local raw = require(script.Parent:WaitForChild("CarMesh")).decode(art.Data)
	local pixels = buffer.create(art.Side * art.Side * 4)
	for i = 0, art.Side * art.Side - 1 do
		buffer.writeu32(pixels, i * 4, buffer.readu8(raw, i) * 0x010101 + 0xFF000000)
		if i % 20000 == 19999 then
			task.wait()
		end
	end
	local size = Vector2.new(art.Side, art.Side)
	local image = AssetService:CreateEditableImage({ Size = size })
	if not image then
		error("sem memória para a imagem")
	end
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end

local function draw(look: string): Content
	if look == "Wano" then
		return ready()
	end
	local PIXELS = FINE[look] or PIXELS
	local warm, edge = WARM[look], EDGE[look]
	local field, relief, base = FIELD[look]()
	local height = table.create(PIXELS * PIXELS, 0)
	for y = 0, PIXELS - 1 do
		for x = 0, PIXELS - 1 do
			height[y * PIXELS + x + 1] = field(x / PIXELS, y / PIXELS)
		end
		if y % (1536 // PIXELS) == 0 then
			task.wait() -- divide o trabalho em vários quadros
		end
	end
	local size = Vector2.new(PIXELS, PIXELS)
	local pixels = buffer.create(PIXELS * PIXELS * 4)
	for y = 0, PIXELS - 1 do
		local row, below = y * PIXELS, (y + 1) % PIXELS * PIXELS
		for x = 0, PIXELS - 1 do
			local h = height[row + x + 1]
			local slope = (h - height[row + (x + 1) % PIXELS + 1]) + (h - height[below + x + 1]) -- luz de lado: um lado da ruga acende, o outro apaga
			local k = math.clamp(base + h * 0.46 + slope * relief * 0.5, 0.1, 1) ^ 0.62 * 255 -- clara: a imagem multiplica a pintura
			local at = (row + x) * 4
			if edge then
				local c = edge:Lerp(Color3.new(1, 1, 1), h)
				buffer.writeu32(pixels, at, c.R * 255 // 1 + c.G * 255 // 1 * 256 + c.B * 255 // 1 * 65536 + 0xFF000000)
				continue
			end
			buffer.writeu8(pixels, at, k // 1)
			local dark = if warm then 1 - k / 255 else 0
			buffer.writeu8(pixels, at + 1, k * (0.97 - dark * 0.35) // 1)
			buffer.writeu8(pixels, at + 2, k * (1 - dark * 0.7) // 1)
			buffer.writeu8(pixels, at + 3, 255)
		end
	end
	task.wait()
	local image = AssetService:CreateEditableImage({ Size = size })
	if not image then
		error("sem memória para a imagem")
	end
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end

-- a imagem pronta, ou nil. Espera se outro script já estiver desenhando a mesma
function SkinTexture.get(look: Look): Content?
	while state[look] == "fazendo" do
		task.wait()
	end
	if state[look] == nil then
		state[look] = "fazendo"
		local ok, result = pcall(draw, look)
		if ok then
			made[look] = result
		end
		state[look] = if ok then "pronta" else "falhou"
	end
	return made[look]
end

return SkinTexture
