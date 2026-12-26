--!strict
-- FoamTexture (ModuleScript) — ReplicatedStorage > Modules > FoamTexture
-- Desenha, por conta, a imagem da espuma do mar: manchas macias, rendadas e cheias de bolhinhas, que se repetem sem emenda. Usada nas cristas, na
-- arrebentação e no rastro dos barcos. Roda no CLIENTE; a imagem é feita uma vez só.

local AssetService = game:GetService("AssetService")

local FoamTexture = {}
local PIXELS = 512
local made: Content? = nil
local busy = false

-- distância até a fronteira das bolhas (diferença entre as duas sementes mais próximas), em uma grade que se repete
local function bubbles(cells: number, seed: number): (number, number) -> number
	local random = Random.new(seed)
	local px, pz = table.create(cells * cells, 0), table.create(cells * cells, 0)
	for i = 1, cells * cells do
		px[i], pz[i] = random:NextNumber(0.1, 0.9), random:NextNumber(0.1, 0.9)
	end
	return function(u: number, v: number): number
		local x, z = u * cells, v * cells
		local ix, iz = x // 1, z // 1
		local first, second = 9, 9
		for dz = -1, 1 do
			local row = (iz + dz) % cells * cells
			for dx = -1, 1 do
				local i = row + (ix + dx) % cells + 1
				local ex, ez = ix + dx + px[i] - x, iz + dz + pz[i] - z
				local d = ex * ex + ez * ez
				if d < first then
					first, second = d, first
				elseif d < second then
					second = d
				end
			end
		end
		return math.sqrt(second) - math.sqrt(first)
	end
end

-- manchas suaves (ruído em uma grade que se repete), de 0 a 1
local function blotches(cells: number, seed: number): (number, number) -> number
	local random = Random.new(seed)
	local grid = table.create(cells * cells, 0)
	for i = 1, cells * cells do
		grid[i] = random:NextNumber()
	end
	return function(u: number, v: number): number
		local x, z = u * cells, v * cells
		local ix, iz = x // 1, z // 1
		local fx, fz = x - ix, z - iz
		fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
		local x0, x1 = ix % cells + 1, (ix + 1) % cells + 1
		local z0, z1 = iz % cells * cells, (iz + 1) % cells * cells
		local a = grid[z0 + x0] + (grid[z0 + x1] - grid[z0 + x0]) * fx
		local b = grid[z1 + x0] + (grid[z1 + x1] - grid[z1 + x0]) * fx
		return a + (b - a) * fz
	end
end

FoamTexture.bubbles, FoamTexture.blotches = bubbles, blotches -- o SkinTexture desenha com os mesmos ruídos

function FoamTexture.get(): Content
	while busy do
		task.wait()
	end
	if made then
		return made
	end
	busy = true
	local ok, result = pcall(function(): Content
		local size = Vector2.new(PIXELS, PIXELS)
		local pixels = buffer.create(PIXELS * PIXELS * 4)
		local cells, fizz = bubbles(26, 11), bubbles(74, 23)
		local n1, n2, n3, n4, n5 = blotches(5, 3), blotches(13, 5), blotches(31, 7), blotches(83, 9), blotches(190, 13)
		for z = 0, PIXELS - 1 do
			for x = 0, PIXELS - 1 do
				local u, v = x / PIXELS, z / PIXELS
				local a, b, c = n1(u, v), n2(u, v), n3(u, v)
				-- entorta bastante: a renda rasga e escorre, como espuma puxada pela água
				local wu, wv = (u + (b - 0.5) * 0.075 + (c - 0.5) * 0.03) % 1, (v + (n2(v, u) - 0.5) * 0.075 + (n3(v, u) - 0.5) * 0.03) % 1
				local thick = math.clamp((a * 0.5 + b * 0.32 + c * 0.18 - 0.36) * 3.6, 0, 1) -- onde a espuma é grossa
				local veins = 1 - math.clamp(cells(wu, wv) / (0.2 + 0.55 * thick), 0, 1)
				local foam = veins * veins * (0.12 + 0.88 * thick)
				foam += (1 - math.clamp(fizz(wu, wv) / 0.6, 0, 1)) * thick * 0.4
				foam += thick * thick * 0.34
				local grain = 0.62 + 0.45 * n4(u, v) + 0.25 * n5(u, v)
				local at = (z * PIXELS + x) * 4
				buffer.writeu8(pixels, at, 255)
				buffer.writeu8(pixels, at + 1, 255)
				buffer.writeu8(pixels, at + 2, 255)
				buffer.writeu8(pixels, at + 3, math.clamp(foam * grain, 0, 1) * 255 // 1)
			end
			if z % 3 == 0 then
				task.wait()
			end
		end
		local image = AssetService:CreateEditableImage({ Size = size })
		if not image then
			error("sem memória para a imagem da espuma")
		end
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		return Content.fromObject(image)
	end)
	busy = false
	if not ok then
		error(result)
	end
	made = result
	return result
end

return FoamTexture
