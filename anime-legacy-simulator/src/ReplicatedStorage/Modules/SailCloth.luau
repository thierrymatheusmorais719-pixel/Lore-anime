--!strict
--!native
-- SailCloth (ModuleScript) — ReplicatedStorage > Modules > SailCloth
-- Física do pano: cada vela é uma rede de pontos ligados por fios. O vento empurra cada pedaço conforme o ângulo em que
-- bate nele, o peso puxa para baixo e os fios não deixam o pano esticar. As beiradas presas às vergas não saem do lugar.
-- Aqui fica só a conta (no espaço do barco); quem mede o vento e mexe nas malhas é o SailClient.

local SailCloth = {}

local V = Vector3.new
local sin, max, min, abs, sqrt, pi = math.sin, math.max, math.min, math.abs, math.sqrt, math.pi

type Shape = {
	Cols: number,
	Rows: number,
	At: (u: number, v: number) -> Vector3, -- o pano parado (as mesmas medidas de tools/cars)
	Pinned: (u: number, v: number) -> boolean,
	Side: boolean, -- vela de lado (plano Z-Y) em vez de atravessada (plano X-Y)
	Mast: number?, -- o pano não passa para trás deste Z: encosta no mastro
	Flag: boolean?,
	Low: Vector3, -- caixa onde ficam os vértices desta vela
	High: Vector3,
}
export type Sail = { shape: Shape, now: { Vector3 }, old: { Vector3 }, fixed: { boolean }, normals: { Vector3 }, links: { number }, lengths: { number }, seed: number }
export type Cloth = { sails: { Sail }, clock: number }
type Hook = { sail: Sail, a: number, b: number, c: number, wa: number, wb: number, wc: number, lift: number, slide: Vector3, face: number }
export type Binding = { count: number, hooks: { [number]: Hook } }

local function lerp3(a: Vector3, b: Vector3, k: number): Vector3
	return a + (b - a) * k
end
local function edges(_: number, v: number): boolean -- presa em cima e embaixo
	return v < 0.001 or v > 0.999
end
local function square(z: number, top: number, low: number, a: number, b: number, belly: number): Shape
	return {
		Cols = 11, Rows = 12, Side = false, Mast = z - 0.35, Pinned = edges, Low = V(-b - 1, low - 0.4, z - belly - 2), High = V(b + 1, top + 0.4, z - 0.2),
		At = function(u: number, v: number): Vector3
			local w, s = a + (b - a) * v, sin(pi * v)
			local x = (u * 2 - 1)
			return V(x * w - x * 0.9 * s, top + (low - top) * v, z - 1.1 - belly * max(0, s) ^ 0.75 * (1 - abs(x) ^ 2.6))
		end,
	}
end
-- vela de três pontas: `head` e `tack` ficam na verga (ou no cabo) e `clew` é a ponta solta, amarrada
local function triangle(head: Vector3, tack: Vector3, clew: Vector3, bow: (u: number, v: number) -> Vector3): Shape
	local low, high = head:Min(tack):Min(clew) - V(2.6, 0.4, 0.6), head:Max(tack):Max(clew) + V(2.6, 0.4, 0.6)
	return {
		Cols = 9, Rows = 13, Side = true, Low = low, High = high,
		Pinned = function(u, v)
			return u < 0.001 or v < 0.001 or (u > 0.999 and v > 0.999)
		end,
		At = function(u, v)
			return lerp3(lerp3(head, head + (clew - head) * 0.02, u), lerp3(tack, clew, u), v) + bow(u, v)
		end,
	}
end
local function flag(start: Vector3, long: number, drop: number, tall: number, thin: number): Shape
	return {
		Cols = 12, Rows = 3, Side = true, Flag = true, Low = start - V(1, tall + 1, 0.4), High = start + V(1, tall + 1, long + 0.6),
		Pinned = function(u)
			return u < 0.001
		end,
		At = function(u, v)
			return start + V(0, -drop * u + (0.5 - v) * tall * (1 - thin * u), long * u)
		end,
	}
end

local SHAPES: { [string]: { Shape } } = {
	Veleiro = {
		{
			Cols = 12, Rows = 13, Side = false, Mast = -1.75, Pinned = edges, Low = V(-6.6, 6.2, -5), High = V(6.6, 18.4, -1.7),
			At = function(u: number, v: number): Vector3
				local s = max(0, sin(pi * v))
				local w, x = 6.1 - 0.9 * v - 0.55 * s, u * 2 - 1
				return V(w * x, 18.1 - 11.7 * v, -1.9 - 0.012 * (w * x) ^ 2 - 2.5 * s ^ 0.8 * (1 - abs(x) ^ 2.4))
			end,
		},
		flag(V(0, 21.2, -1.3), 3.6, 0.5, 1.5, 0.8),
	},
	Navio = {
		square(-13, 24.4, 11.2, 7.4, 8.2, 3),
		square(-1.5, 31.4, 12.6, 10.2, 11.2, 4.2),
		triangle(V(-0.75, 41.5, 26.6), V(-0.75, 14.4, 5.6), V(-0.75, 18.6, 28.2), function(u, v)
			return V(-2.2 * max(0, sin(pi * v)) ^ 0.8 * sin(pi * u) * v, 0, 0)
		end),
		triangle(V(0, 26.2, -13.9), V(0, 9.9, -35.6), V(0, 10.2, -15.6), function(u, v)
			return V(1.7 * max(0, sin(pi * v)) ^ 0.8 * sin(pi * u) * v, 0.9 * sin(pi * u) * v ^ 3, 0)
		end),
		flag(V(0, 40.6, -1.3), 6, 0.7, 2.1, 0.75),
	},
}

local function shade(s: Sail) -- para onde cada ponto do pano está virado
	local cols, rows, now, out = s.shape.Cols, s.shape.Rows, s.now, s.normals
	for j = 1, rows do
		for i = 1, cols do
			local at = (j - 1) * cols + i
			local across = now[if i < cols then at + 1 else at] - now[if i > 1 then at - 1 else at]
			local down = now[if j < rows then at + cols else at] - now[if j > 1 then at - cols else at]
			local n = across:Cross(down)
			local m = n.Magnitude
			if m > 1e-5 then
				out[at] = n / m
			end
		end
	end
end

function SailCloth.new(id: string): Cloth?
	local shapes = SHAPES[id]
	if not shapes then
		return nil
	end
	local cloth: Cloth = { sails = {}, clock = 0 }
	for index, shape in ipairs(shapes) do
		local s: Sail = { shape = shape, now = {}, old = {}, fixed = {}, normals = {}, links = {}, lengths = {}, seed = index * 1.7 }
		local cols, rows = shape.Cols, shape.Rows
		for j = 1, rows do
			for i = 1, cols do
				local u, v = (i - 1) / (cols - 1), (j - 1) / (rows - 1)
				table.insert(s.now, shape.At(u, v))
				table.insert(s.fixed, shape.Pinned(u, v))
				table.insert(s.normals, V(0, 0, -1))
			end
		end
		s.old = table.clone(s.now)
		local function tie(a: number, b: number)
			if not (s.fixed[a] and s.fixed[b]) then
				table.insert(s.links, a)
				table.insert(s.links, b)
				table.insert(s.lengths, (s.now[a] - s.now[b]).Magnitude * 1.02) -- um tico de folga: o pano ondula
			end
		end
		for j = 1, rows do
			for i = 1, cols do
				local at = (j - 1) * cols + i
				if i < cols then
					tie(at, at + 1)
				end
				if j < rows then
					tie(at, at + cols)
				end
				if i < cols and j < rows then
					tie(at, at + cols + 1)
					tie(at + 1, at + cols)
				end
			end
		end
		shade(s)
		table.insert(cloth.sails, s)
	end
	return cloth
end

-- Um passo da física. Tudo no espaço do barco: `drive` = vento que enche as velas, `air` = vento sentido na bandeira,
-- `push` = tranco do barco (arrancada, onda, curva), `down` = peso
function SailCloth.step(cloth: Cloth, dt: number, drive: Vector3, air: Vector3, push: Vector3, down: Vector3)
	cloth.clock += dt
	local t = cloth.clock
	for _, s in ipairs(cloth.sails) do
		local shape = s.shape
		local wind = if shape.Flag then air else drive
		local speed = wind.Magnitude
		-- rajadas: o vento de verdade nunca é constante
		local gust = 1 + 0.22 * sin(t * 0.9 + s.seed) + 0.13 * sin(t * 2.3 + s.seed * 2.1)
		local flow = wind * gust
		local grip = if shape.Flag then 3.2 else 1.9
		local weight = (if shape.Flag then down * 0.35 else down) + push
		local now, old, fixed, normals = s.now, s.old, s.fixed, s.normals
		local cols, step, drag = shape.Cols, dt * dt, 0.978
		local rush = 3 + min(speed, 60) * 0.32 -- velocidade com que as ondinhas correm no pano
		for at = 1, #now do
			if not fixed[at] then
				local p, n = now[at], normals[at]
				local i, j = (at - 1) % cols, (at - 1) // cols
				local hit = flow:Dot(n)
				local slip = max(0, speed - abs(hit)) -- vento passando rente ao pano: ele bate solto
				local flap = sin((if shape.Side then i else j) * 0.95 + i * 0.35 - t * rush + s.seed) * (slip * 0.95 + abs(hit) * 0.16) + sin(i * 1.7 - j * 0.8 + t * rush * 1.6) * speed * 0.07
				local force = weight + n * ((hit * grip) + flap * grip * 0.6)
				if shape.Flag then
					force += flow * 1.6 -- a bandeira é arrastada pelo vento
				end
				local size = force.Magnitude
				if size > 150 then
					force *= 150 / size
				end
				now[at], old[at] = p + (p - old[at]) * drag + force * step, p
			end
		end
		local links, lengths, mast = s.links, s.lengths, shape.Mast
		for _ = 1, 5 do
			for k = 1, #lengths do
				local a, b = links[k * 2 - 1], links[k * 2]
				local pa, pb = now[a], now[b]
				local gap = pb - pa
				local far, rest = gap.Magnitude, lengths[k]
				if far > 1e-5 then
					local fix = (far - rest) / far * (if far > rest then 1 else 0.06) -- esticar não pode; dobrar pode
					if fixed[a] then
						now[b] = pb - gap * fix
					elseif fixed[b] then
						now[a] = pa + gap * fix
					else
						now[a], now[b] = pa + gap * (fix * 0.5), pb - gap * (fix * 0.5)
					end
				end
			end
		end
		if mast then
			for at = 1, #now do
				local p = now[at]
				if p.Z > mast and not fixed[at] then -- bateu no mastro
					now[at], old[at] = V(p.X, p.Y, mast), V(old[at].X, old[at].Y, mast)
				end
			end
		end
		shade(s)
	end
end

-- Prende os vértices da malha 3D na rede: cada um guarda os três pontos em volta dele
function SailCloth.bind(cloth: Cloth, points: { Vector3 }, normals: { Vector3 }): Binding
	local bind: Binding = { count = 0, hooks = {} }
	for index, p in ipairs(points) do
		local nearest: Hook? = nil -- caixas de velas vizinhas se cruzam: vale o pano mais perto
		for _, s in ipairs(cloth.sails) do
			local shape, now = s.shape, s.now
			local lo, hi = shape.Low, shape.High
			if p.X >= lo.X and p.Y >= lo.Y and p.Z >= lo.Z and p.X <= hi.X and p.Y <= hi.Y and p.Z <= hi.Z then
				local px = if shape.Side then p.Z else p.X
				local best, ba, bb, bc, bu, bv = -1e9, 1, 1, 1, 0, 0
				for j = 0, shape.Rows - 2 do
					for i = 1, shape.Cols - 1 do
						local at = j * shape.Cols + i
						for half = 1, 2 do
							local a, b, c = at, if half == 1 then at + 1 else at + shape.Cols + 1, if half == 1 then at + shape.Cols + 1 else at + shape.Cols
							local A, B, C = now[a], now[b], now[c]
							local ax, bx, cx = if shape.Side then A.Z else A.X, if shape.Side then B.Z else B.X, if shape.Side then C.Z else C.X
							local area = (bx - ax) * (C.Y - A.Y) - (cx - ax) * (B.Y - A.Y)
							if abs(area) > 1e-6 then
								local u = ((px - ax) * (C.Y - A.Y) - (cx - ax) * (p.Y - A.Y)) / area
								local v = ((bx - ax) * (p.Y - A.Y) - (px - ax) * (B.Y - A.Y)) / area
								local inside = min(u, v, 1 - u - v) * sqrt(abs(area)) -- em studs: fora da rede, vale o triângulo mais perto
								if inside > best then
									best, ba, bb, bc, bu, bv = inside, a, b, c, u, v
								end
							end
						end
					end
				end
				if best > -0.7 then
					local wa = 1 - bu - bv
					local rest = now[ba] * wa + now[bb] * bu + now[bc] * bv
					local n = (s.normals[ba] * wa + s.normals[bb] * bu + s.normals[bc] * bv).Unit
					local off = p - rest
					local lift = off:Dot(n)
					if abs(lift) < (if nearest then abs(nearest.lift) else 0.9) then
						nearest = { sail = s, a = ba, b = bb, c = bc, wa = wa, wb = bu, wc = bv, lift = lift, slide = off - n * lift, face = if normals[index]:Dot(n) < 0 then -1 else 1 }
					end
				end
			end
		end
		if nearest then
			bind.count += 1
			bind.hooks[index] = nearest
		end
		if index % 120 == 0 then
			task.wait() -- divide o trabalho em vários quadros
		end
	end
	return bind
end

-- Escreve a posição e a direção de cada vértice preso (os outros ficam como estão). `center` = meio da malha
function SailCloth.write(bind: Binding, center: Vector3, points: { Vector3 }, normals: { Vector3 })
	for index, h in pairs(bind.hooks) do
		local now, dir = h.sail.now, h.sail.normals
		local n = dir[h.a] * h.wa + dir[h.b] * h.wb + dir[h.c] * h.wc
		points[index] = now[h.a] * h.wa + now[h.b] * h.wb + now[h.c] * h.wc + n * h.lift + h.slide - center
		local m = n.Magnitude
		if m > 1e-4 then
			normals[index] = n * (h.face / m)
		end
	end
end

return SailCloth
