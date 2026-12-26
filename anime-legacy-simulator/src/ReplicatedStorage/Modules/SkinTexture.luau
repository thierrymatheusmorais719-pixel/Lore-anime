--!strict
-- SkinTexture (ModuleScript) — ReplicatedStorage > Modules > SkinTexture
-- Desenha, por conta, imagens de superfície que se repetem sem emenda: Couro (rugas e poros), Pano (trama de fios), Cabelo (fios compridos),
-- Pelo (mechas curtas de bicho) e Aco (riscos de lixa e gastos). São claras e quase sem cor: a cor vem da pintura da malha e a imagem só põe o relevo por cima.
-- Roda no CLIENTE; cada imagem é feita uma vez. Se o Roblox não liberar a criação de imagens, devolve nil e a malha fica só com a pintura.

local AssetService = game:GetService("AssetService")
local FoamTexture = require(script.Parent:WaitForChild("FoamTexture"))

local SkinTexture = {}
local PIXELS = 256
export type Look = "Couro" | "Pano" | "Cabelo" | "Pelo" | "Aco"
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

-- mechas curtas: cada fio de `strands` é cortado em `rows` pedaços desencontrados, altos na raiz e finos na ponta
local function coat(count: number, rows: number, seed: number): Field
	local random = Random.new(seed)
	local high, shift = table.create(count, 0), table.create(count, 0)
	for i = 1, count do
		high[i], shift[i] = random:NextNumber(0.35, 1), random:NextNumber()
	end
	return function(u: number, v: number): number
		local x = u * count
		local i = x // 1
		local k = i % count + 1
		local along = (v * rows + shift[k]) % 1
		return high[k] * math.sin((x - i) * math.pi) ^ 0.7 * math.sin(math.min(1, along * 2.6) * math.pi / 2) * (1 - along) ^ 0.8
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
		local lock, thin, hair, bend, tone = coat(15, 3, 41), coat(37, 5, 42), coat(84, 7, 43), FoamTexture.blotches(3, 44), FoamTexture.blotches(5, 45)
		return function(u, v)
			local x = (u + (bend(u, v) - 0.5) * 0.1) % 1
			return lock(x, v) * 0.3 + thin(x, v) * 0.4 + hair(x, v) * 0.3 + tone(u, v) * 0.16
		end, 1.7, 0.6
	end,
	Aco = function()
		local line, fine, stain, chip = strands(60, 31), strands(120, 32), FoamTexture.blotches(6, 33), FoamTexture.blotches(26, 34)
		return function(u, v)
			local worn = math.clamp((chip(u, v) * 0.6 + stain(u, v) * 0.4 - 0.56) * 6, 0, 1) -- manchas gastas
			return 0.44 + line(u, v) * 0.2 + fine(u, v) * 0.16 + stain(u, v) * 0.2 - worn * 0.3
		end, 1.1, 0.66
	end,
}

local function draw(look: string): Content
	local field, relief, base = FIELD[look]()
	local height = table.create(PIXELS * PIXELS, 0)
	for y = 0, PIXELS - 1 do
		for x = 0, PIXELS - 1 do
			height[y * PIXELS + x + 1] = field(x / PIXELS, y / PIXELS)
		end
		if y % 6 == 0 then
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
			buffer.writeu8(pixels, at, k // 1)
			buffer.writeu8(pixels, at + 1, k * 0.97 // 1)
			buffer.writeu8(pixels, at + 2, k // 1)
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
