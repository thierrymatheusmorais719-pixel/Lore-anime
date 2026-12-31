--!strict
-- MovimentoV2 (ModuleScript) — ReplicatedStorage > Modules > MovimentoV2
-- MOVIMENTO V2: os números e as contas de deslizar, correr na parede, passar por cima, subir a beirada, pulo longo e rolamento. As animações e os sons são do arquivo do dono do
-- jogo (OS_Movement_V2.rbxl); as regras foram escritas para este jogo. No arquivo a corrida é 40 studs/s e aqui é 26: as velocidades mínimas foram ajustadas nessa proporção.
-- Aqui só há contas (o "mundo" entra como duas funções): quem move o corpo é o MovimentoV2Client e quem confere fôlego e atordoamento é o MoveService.

local V, CF = Vector3.new, CFrame.new
local FLAT = V(1, 0, 1)
local MovimentoV2 = {}

MovimentoV2.Ativo = true -- false = só o andar, a esquiva e o pulo de antes

-- o que está acontecendo agora neste jogador ("" = nada). O MoveClient lê isto para a esquiva e o pulo duplo não brigarem com estes movimentos
MovimentoV2.Modo = { Agora = "" } :: { Agora: string, Pulo: (() -> boolean)? }

-- DESLIZAR: correndo, tecla Alt esquerda (ou o botão que aparece na tela). Ladeira abaixo acelera
MovimentoV2.Deslizar = { Key = Enum.KeyCode.LeftAlt, Botao = Enum.KeyCode.ButtonB, MinSpeed = 19, Kick = 8, MaxSpeed = 46, Friction = 14, Slope = 0.3, Time = 1.1, EndSpeed = 12, Cooldown = 0.6, Turn = 150, Cost = 14, JumpKeep = 6 }
-- PAREDE: correndo e no ar, ao lado de uma parede. O pulo joga para longe dela
MovimentoV2.Parede = { MinSpeed = 16, MaxSpeed = 36, Reach = 3.4, Gap = 2.3, Pull = 10, MaxAngle = 60, MinHeight = 2, Rise = 12, Gravity = 24, Time = 1.2, Release = 0.15, Out = 28, Up = 48, Tilt = 12, Anim = 1.3, Cost = 12 }
-- PASSAR POR CIMA: mureta, cerca ou caixa baixa no caminho de quem corre
MovimentoV2.Passar = { MinSpeed = 12, Min = 1.5, Max = 3.6, Thick = 3.4, Ahead = 0.12, Near = 2, Clear = 1.5, Land = 1.6, MaxAngle = 40 }
-- BEIRADA: no ar, indo contra uma parede que acaba perto da cabeça
MovimentoV2.Beirada = { Reach = 2.4, Low = -0.4, High = 3.4, Inset = 1.3, MinDrop = 4.2, MaxFall = 90, Fast = 19, Long = 42 }
-- PULO LONGO: pular correndo na ponta de um lugar alto
MovimentoV2.Longo = { MinSpeed = 19, Edge = 5.5, Drop = 7, Speed = 48, Up = 62, Cost = 18 }
-- ROLAMENTO: cair correndo e apertar deslizar perto do chão, ou cair de um pulo longo: em vez de perder a corrida, ganha um impulso
MovimentoV2.Rolar = { Window = 0.35, MinFall = 40, MinSpeed = 14, Boost = 34, Time = 0.36 }

-- onde as mãos ficam em cada instante das subidas (tempo, altura acima do meio do corpo, distância à frente), medido na animação do arquivo
export type Climb = { Clip: string, Time: number, Hands: { { number } } }
MovimentoV2.Subidas = {
	Normal = { Clip = "V2Beira", Time = 0.92, Hands = { { 0, 2.88, 0.39 }, { 0.1, 2.74, 0.44 }, { 0.2, 2.54, 0.8 }, { 0.233, 2.46, 0.93 }, { 0.3, 1.67, 1.3 }, { 0.367, 0.66, 1.42 }, { 0.433, -0.27, 1.28 }, { 0.533, -0.99, 1.14 }, { 0.633, -1.09, 0.97 }, { 0.75, -1.31, 0.73 } } },
	Rapida = { Clip = "V2BeiraRapida", Time = 0.33, Hands = { { 0, 2.89, 0.33 }, { 0.033, 2.15, 0.56 }, { 0.067, 1.19, 0.93 }, { 0.1, -0.5, 1.19 }, { 0.13, -1.51, 0.4 } } },
	Longa = { Clip = "V2BeiraLonga", Time = 1.23, Hands = { { 0, 2.73, 0.44 }, { 0.1, 2.73, 0.3 }, { 0.3, 2.74, 0.41 }, { 0.4, 2.69, 0.5 }, { 0.5, 2.66, 0.32 }, { 0.567, 2.38, 0.41 }, { 0.633, 1.5, 0.53 }, { 0.7, 0.8, 0.92 }, { 0.8, -0.04, 1.3 }, { 0.9, -0.67, 1.3 }, { 1, -0.91, 1.32 }, { 1.07, -1, 1.2 } } },
} :: { [string]: Climb }

-- o que cada movimento toca em quem vê: animação, som e efeito (kind = o nome que viaja pela rede)
-- uma animação só é esticada até Time; numa lista cada uma toca no seu tempo e a última repete (por isso a da parede aparece duas vezes)
export type Look = { Clips: { string }, Time: number?, Sound: string?, Dust: boolean? }
MovimentoV2.Mostra = {
	Desliza = { Clips = { "V2DeslizaEntra", "V2Desliza" }, Time = 6, Dust = true },
	ParedeE = { Clips = { "V2ParedeE", "V2ParedeE" }, Time = 3 }, ParedeD = { Clips = { "V2ParedeD", "V2ParedeD" }, Time = 3 },
	SaltaE = { Clips = { "V2SaltaE" }, Sound = "V2Parede" }, SaltaD = { Clips = { "V2SaltaD" }, Sound = "V2Parede" },
	Passa1 = { Clips = { "V2Passa1" }, Sound = "V2Passa1" }, Passa2 = { Clips = { "V2Passa2" }, Sound = "V2Passa2" }, Passa3 = { Clips = { "V2Passa3" }, Sound = "V2Passa1" },
	Normal = { Clips = { "V2Beira" }, Sound = "V2Beira" }, Rapida = { Clips = { "V2BeiraRapida" }, Sound = "V2BeiraRapida" }, Longa = { Clips = { "V2BeiraLonga" }, Sound = "V2Beira" },
	Longo = { Clips = { "V2PuloLongo" }, Sound = "V2Longo", Dust = true }, Rola = { Clips = { "V2Rola" }, Time = MovimentoV2.Rolar.Time, Sound = "V2Rola", Dust = true },
	Fim = { Clips = {} }, -- acabou antes da hora: solta a animação que se repete
} :: { [string]: Look }
MovimentoV2.Custa = { Desliza = MovimentoV2.Deslizar.Cost, ParedeE = MovimentoV2.Parede.Cost, ParedeD = MovimentoV2.Parede.Cost, Longo = MovimentoV2.Longo.Cost } :: { [string]: number }

--------------------------------------------------------------------------------
-- CONTAS
--------------------------------------------------------------------------------
export type Hit = { Position: Vector3, Normal: Vector3, Instance: Instance? }
export type World = {
	ray: (from: Vector3, way: Vector3) -> Hit?, -- só o cenário firme
	free: (at: CFrame, size: Vector3) -> boolean, -- cabe um corpo aqui?
}
local STAND = V(1.8, 3.6, 1.2) -- o corpo em pé, um pouco menor que o de verdade para não encostar no chão

local function wallLike(hit: Hit?): boolean
	return hit ~= nil and math.abs(hit.Normal.Y) < 0.3
end
local function angle(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end
-- gira `dir` na direção de `want`, no máximo `step` radianos
function MovimentoV2.turn(dir: Vector3, want: Vector3, step: number): Vector3
	local gap = math.clamp(math.atan2(dir:Cross(want).Y, dir:Dot(want)), -step, step)
	local c, s = math.cos(gap), math.sin(gap)
	return V(dir.X * c + dir.Z * s, 0, -dir.X * s + dir.Z * c)
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- a velocidade do deslize depois de `dt`: perde no plano e ganha descendo (`down` = quanto o chão desce por stud andado)
function MovimentoV2.slide(speed: number, down: number, dt: number): number
	local C = MovimentoV2.Deslizar
	return math.clamp(speed + (down * 196.2 * C.Slope - C.Friction) * dt, 0, C.MaxSpeed)
end

-- MURETA À FRENTE. `feet` = altura do chão onde ele pisa. Devolve onde está o topo e onde os pés voltam ao chão
export type Vault = { top: number, over: Vector3, land: Vector3, height: number }
function MovimentoV2.vault(world: World, root: Vector3, dir: Vector3, speed: number, feet: number): Vault?
	local C = MovimentoV2.Passar
	if speed < C.MinSpeed then
		return nil
	end
	local reach = C.Near + speed * C.Ahead
	local low = V(root.X, feet + C.Min - 0.2, root.Z)
	local hit = world.ray(low, dir * reach)
	if not hit or not wallLike(hit) or angle(-dir, (hit.Normal * FLAT).Unit) > C.MaxAngle then
		return nil
	end
	local inside = hit.Position + dir * 0.25
	local lid = world.ray(V(inside.X, feet + C.Max + 0.6, inside.Z), V(0, -(C.Max + 0.6 - C.Min + 0.1), 0))
	if not lid or lid.Normal.Y < 0.8 then
		return nil
	end
	local height = lid.Position.Y - feet
	if height < C.Min or height > C.Max then
		return nil
	end
	local far = hit.Position + dir * (C.Thick + 0.6) -- olha de volta, do outro lado: é uma mureta ou um degrau largo?
	local back = world.ray(V(far.X, lid.Position.Y - 0.3, far.Z), -dir * (C.Thick + 0.6))
	if not back or back.Normal:Dot(dir) < 0.5 then
		return nil
	end
	local edge = (back.Position - hit.Position):Dot(dir)
	local over = hit.Position + dir * (edge / 2)
	local spot = hit.Position + dir * (edge + C.Land)
	local ground = world.ray(V(spot.X, lid.Position.Y + 1, spot.Z), V(0, -(height + 4), 0))
	local floor = if ground then ground.Position.Y else feet -- sem chão perto do outro lado: sai voando na mesma altura
	if ground and ground.Normal.Y < 0.7 then
		return nil
	end
	if not world.free(CF(over.X, lid.Position.Y + C.Clear + 0.5, over.Z), V(1.8, 2.2, 1.2)) or not world.free(CF(spot.X, floor + 3.1, spot.Z), STAND) then
		return nil
	end
	return { top = lid.Position.Y, over = V(over.X, lid.Position.Y, over.Z), land = V(spot.X, floor, spot.Z), height = height }
end
-- o lugar do corpo no meio do salto, com t de 0 a 1
function MovimentoV2.over(from: Vector3, v: Vault, t: number, stand: number): Vector3
	local dest = v.land + V(0, stand, 0)
	local peak = v.top + MovimentoV2.Passar.Clear
	local total = ((dest - from) * FLAT).Magnitude
	local mid = math.clamp(((v.over - from) * FLAT).Magnitude / math.max(total, 0.01), 0.2, 0.8)
	local y = if t < mid then from.Y + (math.max(peak, from.Y) - from.Y) * math.sin(t / mid * math.pi / 2) else math.max(peak, from.Y) + (dest.Y - math.max(peak, from.Y)) * (1 - math.cos((t - mid) / (1 - mid) * math.pi / 2))
	local flat = from:Lerp(dest, t)
	return V(flat.X, y, flat.Z)
end

-- PAREDE AO LADO: lado = 1 à direita, -1 à esquerda. `along` = para onde se corre
export type Wall = { side: number, normal: Vector3, along: Vector3, at: Vector3 }
function MovimentoV2.wall(world: World, root: Vector3, velocity: Vector3, only: number?): Wall?
	local C = MovimentoV2.Parede
	local flat = velocity * FLAT
	if flat.Magnitude < C.MinSpeed then
		return nil
	end
	local dir = flat.Unit
	local right = dir:Cross(V(0, 1, 0))
	local best: Wall?, near = nil, math.huge
	for side = -1, 1, 2 do
		if only and only ~= side then
			continue
		end
		local hit = world.ray(root, (right * side + dir * 0.35).Unit * C.Reach)
		if hit and wallLike(hit) then
			local normal = (hit.Normal * FLAT).Unit
			local along = dir - normal * dir:Dot(normal)
			local gone = (hit.Position - root).Magnitude
			local head = world.ray(root + V(0, 1.4, 0), -normal * (C.Reach + 0.5)) -- a parede continua acima da cabeça
			if along.Magnitude > math.cos(math.rad(C.MaxAngle)) and head and wallLike(head) and gone < near then
				best, near = { side = side, normal = normal, along = along.Unit, at = hit.Position }, gone
			end
		end
	end
	return best
end

-- BEIRADA À FRENTE: devolve o ponto da beira e onde ele fica em pé
export type Ledge = { edge: Vector3, normal: Vector3, stand: Vector3 }
function MovimentoV2.ledge(world: World, root: Vector3, dir: Vector3, stand: number): Ledge?
	local C = MovimentoV2.Beirada
	local hit: Hit? = nil
	for _, up in ipairs({ 0.4, 1.4, 2.4 }) do -- a parede pode acabar acima ou abaixo do peito
		local try = world.ray(root + V(0, up, 0), dir * C.Reach)
		if try and wallLike(try) and angle(-dir, (try.Normal * FLAT).Unit) < 50 then
			hit = try
		end
	end
	if not hit then
		return nil
	end
	local normal = (hit.Normal * FLAT).Unit
	local inside = hit.Position - normal * 0.3
	local lid = world.ray(V(inside.X, root.Y + C.High + 0.3, inside.Z), V(0, -(C.High - C.Low + 0.3), 0))
	if not lid or lid.Normal.Y < 0.75 or lid.Position.Y - root.Y > C.High or lid.Position.Y - root.Y < C.Low then
		return nil
	end
	local below = world.ray(root, V(0, -C.MinDrop, 0)) -- perto do chão é só pular
	if below and lid.Position.Y - below.Position.Y < C.MinDrop then
		return nil
	end
	local edge = V(hit.Position.X, lid.Position.Y, hit.Position.Z)
	local feet = edge - normal * C.Inset
	if not world.free(CF(feet.X, edge.Y + 3.1, feet.Z), STAND) or not world.free(CF(root.X, edge.Y + 2.2, root.Z), V(1.6, 2, 1.2)) then
		return nil
	end
	return { edge = edge, normal = normal, stand = feet + V(0, stand, 0) }
end
-- onde o corpo fica no segundo t da subida: primeiro preso pelas mãos, depois em pé
function MovimentoV2.hang(l: Ledge, climb: Climb, t: number): Vector3
	local hands = climb.Hands
	local last = hands[#hands]
	local up, ahead = last[2], last[3]
	for i = 2, #hands do
		if t <= hands[i][1] then
			local a, b = hands[i - 1], hands[i]
			local k = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-3), 0, 1)
			up, ahead = a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
			break
		end
	end
	local held = l.edge + l.normal * (ahead + 0.45) - V(0, up, 0) -- 0,45: meia grossura do tronco, para a barriga não entrar na parede
	if up < 0 then
		held = V(held.X, math.max(held.Y, l.edge.Y - up), held.Z)
	end
	local k = smooth((t - last[1] * 0.55) / math.max(climb.Time - last[1] * 0.55, 0.05))
	return held:Lerp(l.stand, k)
end
function MovimentoV2.climbKind(speed: number, fall: number): string
	local C = MovimentoV2.Beirada
	return if fall > C.Long then "Longa" elseif speed > C.Fast then "Rapida" else "Normal"
end

-- PONTA DE UM LUGAR ALTO: logo à frente o chão some
function MovimentoV2.edge(world: World, root: Vector3, dir: Vector3, feet: number): boolean
	local C = MovimentoV2.Longo
	local front = root + dir * C.Edge
	return world.ray(root, dir * C.Edge) == nil and world.ray(V(front.X, feet + 1, front.Z), V(0, -(C.Drop + 1), 0)) == nil
end

return MovimentoV2
