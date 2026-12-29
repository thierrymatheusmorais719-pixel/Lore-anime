--!strict
-- OlhosSabio (ModuleScript) — ReplicatedStorage > Modules > OlhosSabio
-- Os olhos do Modo Sábio no desenho do dono do jogo (Modo_Sabio_2D/Olhos_Sabio.svg): as mesmas curvas e cores do arquivo, pintadas aqui ponto a ponto, então ficam
-- nítidas em qualquer tamanho. Guarda o olho da esquerda de quem olha; o outro é o espelho, como no arquivo. `shut` desce a pálpebra (0 = o desenho dele, 1 = fechado).

local OlhosSabio = {}
type Point = { number } -- x, y, nas medidas do arquivo
type Poly = { Point }
type Tone = (y: number) -> (number, number, number)

OlhosSabio.Box = { 48, 52, 918, 430 } -- o olho dentro do arquivo (2048 x 512): x e y do canto de cima, x e y do canto de baixo
OlhosSabio.Middle = 1024 -- o meio do rosto

-- "M x y Q cx cy x y ... Z" vira uma lista de pontos
local function trace(path: string): Poly
	local out: Poly = {}
	local x, y = 0, 0
	for letter, rest in string.gmatch(path, "(%a)([^%a]*)") do
		local n: { number } = {}
		for v in string.gmatch(rest, "%-?[%d%.]+") do
			table.insert(n, tonumber(v) :: number)
		end
		local size = if letter == "C" then 6 elseif letter == "Q" then 4 elseif letter == "H" or letter == "V" then 1 else 2
		for i = 1, #n - size + 1, size do
			if letter == "Q" or letter == "C" then
				local p = if letter == "Q" then { x + (n[i] - x) * 2 / 3, y + (n[i + 1] - y) * 2 / 3, n[i + 2] + (n[i] - n[i + 2]) * 2 / 3, n[i + 3] + (n[i + 1] - n[i + 3]) * 2 / 3, n[i + 2], n[i + 3] } else { n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5] }
				for s = 1, 24 do
					local t = s / 24
					local a, b, c, d = (1 - t) ^ 3, 3 * t * (1 - t) ^ 2, 3 * t * t * (1 - t), t ^ 3
					table.insert(out, { a * x + b * p[1] + c * p[3] + d * p[5], a * y + b * p[2] + c * p[4] + d * p[6] })
				end
				x, y = p[5], p[6]
			else
				x, y = if letter == "V" then x else n[i], if letter == "H" then y elseif letter == "V" then n[i] else n[i + 1]
				table.insert(out, { x, y })
			end
		end
	end
	return out
end
local function circle(x: number, y: number, r: number): Poly
	local out: Poly = {}
	for i = 1, 64 do
		local a = i / 64 * math.pi * 2
		table.insert(out, { x + math.cos(a) * r, y + math.sin(a) * r })
	end
	return out
end
-- um traço: a linha com grossura; `thick(k)` = meia grossura em cada ponto, k de 0 a 1
local function ribbon(line: Poly, thick: (number) -> number): Poly
	local left, right: Poly = {}, {}
	for i, p in ipairs(line) do
		local a, b = line[math.max(1, i - 1)], line[math.min(#line, i + 1)]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local long = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
		local w = thick((i - 1) / (#line - 1)) / long
		table.insert(left, { p[1] - dy * w, p[2] + dx * w })
		table.insert(right, 1, { p[1] + dy * w, p[2] - dx * w })
	end
	table.move(right, 1, #right, #left + 1, left)
	return left
end
local function even(line: Poly, count: number): Poly -- a mesma linha com `count` pontos a distâncias iguais
	local reach = { 0 }
	for i = 2, #line do
		reach[i] = reach[i - 1] + math.sqrt((line[i][1] - line[i - 1][1]) ^ 2 + (line[i][2] - line[i - 1][2]) ^ 2)
	end
	local out: Poly, at = {}, 2
	for n = 0, count - 1 do
		local want = n / (count - 1) * reach[#line]
		while at < #line and reach[at] < want do
			at += 1
		end
		local k = (want - reach[at - 1]) / math.max(1e-6, reach[at] - reach[at - 1])
		table.insert(out, { line[at - 1][1] + (line[at][1] - line[at - 1][1]) * k, line[at - 1][2] + (line[at][2] - line[at - 1][2]) * k })
	end
	return out
end

local function flat(hex: string): Tone
	local r, g, b = tonumber(string.sub(hex, 1, 2), 16) :: number, tonumber(string.sub(hex, 3, 4), 16) :: number, tonumber(string.sub(hex, 5, 6), 16) :: number
	return function()
		return r, g, b
	end
end
local function blend(top: number, bottom: number, stops: { { number } }): Tone -- degradê de cima para baixo
	return function(y: number)
		local k = math.clamp((y - top) / (bottom - top), 0, 1)
		for i = 2, #stops do
			local a, b = stops[i - 1], stops[i]
			if k <= b[1] or i == #stops then
				local t = math.clamp((k - a[1]) / (b[1] - a[1]), 0, 1)
				return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
			end
		end
		return 0, 0, 0
	end
end

-- as formas do arquivo, na ordem dele
local SOCKET = trace("M178 185 Q378 125 599 210 Q731 258 827 341 Q609 391 388 365 Q240 339 178 185Z")
local UPPER, LOWER = even(trace("M178 185 Q378 125 599 210 Q731 258 827 341"), 40), even(trace("M178 185 Q240 339 388 365 Q609 391 827 341"), 40)
local PIGMENT = trace("M54 60 Q165 74 281 66 C480 57 703 150 843 264 Q876 290 912 323 L850 370 Q637 438 376 405 Q169 370 107 232Z")
local ORANGE = blend(60, 412, { { 0, 0xeb, 0x56, 0x1e }, { 1, 0xfc, 0x88, 0x35 } })
local GOLD = blend(124, 378, { { 0, 0xa3, 0x4c, 0x0e }, { 0.53, 0xff, 0xb4, 0x2c }, { 1, 0xff, 0xdf, 0x53 } })
local CREASE = trace("M119 151 Q348 63 611 189 Q735 245 846 345 Q620 241 119 151")
local PUPIL = trace("M438 232 Q524 226 618 232 Q627 250 618 271 Q526 276 438 271 Q430 250 438 232")
local SHADE = trace("M120 100H845V341Q539 205 145 222Z")
local LASH = trace("M113 145 Q156 168 220 148 Q510 75 836 337 L866 358 Q831 352 804 346 Q494 109 194 197 Q215 274 304 333 Q205 293 162 194Z")
local UNDER = ribbon(trace("M277 316 Q321 352 388 365 Q609 391 827 341"), function() return 4.5 end)
local FOLD1, FOLD2 = trace("M307 395 Q399 421 486 418 Q400 429 335 413Z"), trace("M658 176 Q758 217 869 315 Q777 221 658 176")

-- pinta o olho em `wide` x `high` pontos (RGBA). `rest` é chamado de vez em quando, para não travar a tela
function OlhosSabio.paint(wide: number, high: number, shut: number, rest: (() -> ())?): buffer
	local box = OlhosSabio.Box
	local sx, sy = wide / (box[3] - box[1]), high / (box[4] - box[2])
	local out = buffer.create(wide * high * 4)
	local ROWS = 4 -- linhas de amostra por ponto; na largura a conta é exata
	-- quanto cada ponto da linha j é coberto pela forma (0 a 1)
	local function cover(poly: Poly, j: number, into: { number })
		for i = 1, wide do
			into[i] = 0
		end
		for s = 0, ROWS - 1 do
			local y = box[2] + (j + (s + 0.5) / ROWS) / sy
			local cross: { { number } } = {}
			local a = poly[#poly]
			for _, b in ipairs(poly) do
				if (a[2] <= y) ~= (b[2] <= y) then
					table.insert(cross, { (a[1] + (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) - box[1]) * sx, if b[2] > a[2] then 1 else -1 })
				end
				a = b
			end
			table.sort(cross, function(p, q)
				return p[1] < q[1]
			end)
			local turns = 0
			for n = 1, #cross - 1 do -- cheio onde o contorno dá volta (a mesma regra do arquivo)
				turns += cross[n][2]
				if turns ~= 0 then
					local from, to = math.clamp(cross[n][1], 0, wide), math.clamp(cross[n + 1][1], 0, wide)
					for i = math.floor(from) + 1, math.min(wide, math.ceil(to)) do
						into[i] += math.max(0, math.min(to, i) - math.max(from, i - 1)) / ROWS
					end
				end
			end
		end
	end
	local shapes: { { poly: Poly, tone: Tone, clip: boolean?, alpha: number? } } = {
		{ poly = PIGMENT, tone = ORANGE }, { poly = CREASE, tone = flat("b84219") },
	}
	if shut < 1 then
		for _, one in ipairs({
			{ poly = SOCKET, tone = flat("fffaf3") }, { poly = circle(528, 251, 133), tone = flat("21140f"), clip = true }, { poly = circle(528, 251, 121), tone = GOLD, clip = true },
			{ poly = PUPIL, tone = flat("16110f"), clip = true }, { poly = SHADE, tone = flat("421e32"), clip = true, alpha = 0.22 }, { poly = circle(466, 214, 12), tone = flat("fff9dc"), clip = true },
		} :: { any }) do
			table.insert(shapes, one)
		end
	end
	if shut <= 0 then
		table.insert(shapes, { poly = LASH, tone = flat("201515") })
	else -- a pálpebra desce: a pele laranja cobre o olho e os cílios vão junto na beirada dela
		local lid: Poly = table.clone(UPPER)
		local rim: Poly = { { 122, 158 + 26 * shut } }
		for i = #UPPER, 1, -1 do
			table.insert(lid, { UPPER[i][1] + (LOWER[i][1] - UPPER[i][1]) * shut, UPPER[i][2] + (LOWER[i][2] - UPPER[i][2]) * shut })
		end
		for i = #lid, #UPPER + 1, -1 do
			table.insert(rim, lid[i])
		end
		table.insert(rim, { 866, 358 })
		table.insert(shapes, { poly = lid, tone = blend(60, 412, { { 0, 0xe4, 0x52, 0x1c }, { 1, 0xf8, 0x82, 0x32 } }) })
		table.insert(shapes, { poly = ribbon(rim, function(k: number): number
			return 1 + 15 * math.sin(math.pi * math.clamp(k, 0, 1) ^ 0.8) ^ 0.7
		end), tone = flat("201515") })
	end
	table.insert(shapes, { poly = UNDER, tone = flat("281615") })
	table.insert(shapes, { poly = FOLD1, tone = flat("75341b") })
	table.insert(shapes, { poly = FOLD2, tone = flat("75341b") })

	local cov, mask = table.create(wide, 0), table.create(wide, 0)
	local R, G, B, A = table.create(wide, 0), table.create(wide, 0), table.create(wide, 0), table.create(wide, 0)
	for j = 0, high - 1 do
		for i = 1, wide do
			R[i], G[i], B[i], A[i] = 0, 0, 0, 0
		end
		cover(SOCKET, j, mask)
		local y = box[2] + (j + 0.5) / sy
		for _, one in ipairs(shapes) do
			cover(one.poly, j, cov)
			local r, g, b = one.tone(y)
			for i = 1, wide do
				local a = math.min(1, cov[i]) * (one.alpha or 1) * (if one.clip then math.min(1, mask[i]) else 1)
				if a > 0 then
					R[i], G[i], B[i], A[i] = R[i] * (1 - a) + r * a, G[i] * (1 - a) + g * a, B[i] * (1 - a) + b * a, A[i] * (1 - a) + a
				end
			end
		end
		for i = 1, wide do
			local a = A[i]
			if a > 0.002 then
				buffer.writeu32(out, (j * wide + i - 1) * 4, (R[i] / a + 0.5) // 1 + (G[i] / a + 0.5) // 1 * 256 + (B[i] / a + 0.5) // 1 * 65536 + (a * 255) // 1 * 16777216)
			end
		end
		if rest then
			rest()
		end
	end
	return out
end

return OlhosSabio
