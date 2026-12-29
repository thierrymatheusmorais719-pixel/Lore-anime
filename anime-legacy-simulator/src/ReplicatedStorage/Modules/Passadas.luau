--!strict
-- Passadas (ModuleScript) — ReplicatedStorage > Modules > Passadas
-- O passo dos gigantes (Kakashi e Enko): cada pé fica PREGADO no chão enquanto o corpo passa por cima dele e só levanta na sua vez, indo para onde o corpo vai estar.
-- Assim o pé nunca escorrega, também ao virar ou parar. Traz junto a conta da perna de dois ossos (coxa e canela), que dobra o joelho para o pé alcançar o lugar.
-- Só desenho, no CLIENTE.

local V, CF = Vector3.new, CFrame.new
local FLAT = V(1, 0, 1)

local Passadas = {}
export type Foot = { home: Vector3, turn: number, plant: Vector3, from: Vector3, at: Vector3, swing: number, lift: number, down: boolean }
export type Rules = { reach: number, lift: number, duty: number, girth: number, slow: number, fast: number }
-- home = lugar do pé em repouso (a partir do centro, no chão) · turn = em que ponto do ciclo ele levanta (0 a 1) · tudo em studs
-- reach = quanto o corpo anda para cada lado do pé pregado · duty = parte do ciclo no chão · girth = raio da volta · slow e fast = ciclos por segundo, mínimo e máximo
export type Walk = { feet: { Foot }, rules: Rules, phase: number, speed: number, pace: number, move: Vector3, last: CFrame, landed: { Foot } }

function Passadas.new(at: CFrame, homes: { { home: Vector3, turn: number } }, rules: Rules): Walk
	local feet = {}
	for i, h in ipairs(homes) do
		local p = at * h.home
		feet[i] = { home = h.home, turn = h.turn, plant = p, from = p, at = p, swing = 0, lift = 0, down = true }
	end
	return { feet = feet, rules = rules, phase = 0, speed = 0, pace = 0, move = Vector3.zero, last = at, landed = {} }
end

local function ease(x: number): number
	return x * x * (3 - 2 * x)
end
-- `at` = o chão embaixo do corpo. Cada pé sai com `at` (lugar no mundo), `swing` (0 no chão; de 0 a 1 enquanto passa pelo ar) e `lift` (altura); `landed` = quem pisou agora
function Passadas.step(w: Walk, at: CFrame, dt: number)
	local r = w.rules
	dt = math.max(dt, 1 / 240)
	local gone = (at.Position - w.last.Position) * FLAT
	local side = w.last:VectorToObjectSpace(at.LookVector)
	local yaw = math.atan2(-side.X, -side.Z)
	w.last = at
	table.clear(w.landed)
	if gone.Magnitude > r.reach * 3 then -- levado de uma vez para longe: recomeça ali
		for _, f in ipairs(w.feet) do
			f.plant = at * f.home
			f.at, f.from, f.down, f.swing, f.lift = f.plant, f.plant, true, 0, 0
		end
		w.move = Vector3.zero
		return
	end
	w.move = w.move:Lerp(gone / dt, math.min(1, dt * 8))
	w.speed = w.move.Magnitude
	w.pace += (w.speed + math.abs(yaw) / dt * r.girth - w.pace) * math.min(1, dt * 8)
	local far = 0
	for _, f in ipairs(w.feet) do
		far = math.max(far, if f.down then ((f.plant - at * f.home) * FLAT).Magnitude else r.reach)
	end
	local beat = math.min(r.fast, w.pace * r.duty / (2 * r.reach))
	if far > r.reach * 0.12 then
		beat = math.max(beat, r.slow) -- parou com um pé fora do lugar: ainda dá o passo que falta
	end
	w.phase = (w.phase + beat * dt) % 1
	local air = 1 - r.duty
	local stay = if beat > 0 then r.duty / beat else 0 -- segundos que o pé fica no chão
	local ahead = w.move * stay * 0.5
	if ahead.Magnitude > r.reach then
		ahead = ahead.Unit * r.reach
	end
	for _, f in ipairs(w.feet) do
		local p = (w.phase + f.turn) % 1
		local goal = at * f.home + ahead
		if p < air then
			if f.down then
				f.down, f.from = false, f.plant
			end
			local u = p / air
			local long = ((goal - f.from) * FLAT).Magnitude
			f.swing = u
			f.lift = r.lift * math.min(1, long / (r.reach * 0.7)) * math.sin(math.pi * u ^ 0.8)
			f.at = f.from:Lerp(goal, ease(u)) + V(0, f.lift, 0)
		else
			if not f.down then
				local long = ((goal - f.from) * FLAT).Magnitude
				f.down, f.plant = true, goal
				if long > r.reach * 0.3 then
					table.insert(w.landed, f)
				end
			end
			local off = (f.plant - at * f.home) * FLAT
			if off.Magnitude > r.reach * 2.2 then -- não alcança mais: arrasta
				f.plant = at * f.home + off.Unit * r.reach * 2.2
			end
			f.plant = V(f.plant.X, at.Position.Y, f.plant.Z)
			f.swing, f.lift, f.at = 0, 0, f.plant
		end
	end
end

-- o menor giro que leva a direção `a` até a direção `b`
function Passadas.between(a: Vector3, b: Vector3): CFrame
	local x, y = a.Unit, b.Unit
	local axis = x:Cross(y)
	if axis.Magnitude < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, x:Dot(y)))
end
-- perna de dois ossos: onde fica o joelho para o pé chegar em `goal`; `pole` = para que lado ele dobra. Devolve o joelho e até onde o pé chega de verdade
function Passadas.knee(hip: Vector3, goal: Vector3, upper: number, lower: number, pole: Vector3): (Vector3, Vector3)
	local line = goal - hip
	local long = math.clamp(line.Magnitude, math.abs(upper - lower) + 0.01, (upper + lower) * 0.998)
	local dir = if line.Magnitude > 1e-4 then line.Unit else V(0, -1, 0)
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude > 1e-4 then side.Unit else V(0, 0, -1)
	local along = (upper * upper - lower * lower + long * long) / (2 * long)
	local out = math.sqrt(math.max(0, upper * upper - along * along))
	return hip + dir * along + side * out, hip + dir * long
end
-- os dois ossos já no lugar: devolve o que cada um faz com a forma de repouso. `base` = giro do corpo de onde a perna sai
function Passadas.limb(base: CFrame, hip0: Vector3, knee0: Vector3, foot0: Vector3, hip: Vector3, goal: Vector3, pole: Vector3): (CFrame, CFrame, Vector3)
	local up, low = knee0 - hip0, foot0 - knee0
	local knee, foot = Passadas.knee(hip, goal, up.Magnitude, low.Magnitude, pole)
	local a = Passadas.between(base:VectorToWorldSpace(up), knee - hip) * base.Rotation
	local b = Passadas.between(a:VectorToWorldSpace(low), foot - knee) * a
	return CF(hip) * a * CF(-hip0), CF(knee) * b * CF(-knee0), foot
end

return Passadas
