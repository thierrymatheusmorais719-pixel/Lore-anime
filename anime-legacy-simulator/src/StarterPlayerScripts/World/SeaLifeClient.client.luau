--!strict
-- SeaLifeClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > SeaLifeClient
-- Bichos do mar em volta da câmera: cardumes e polvos lá embaixo, cavalos-marinhos, tartaruga na superfície, golfinhos, orcas, arraias-manta, baleia que respira e salta, e o
-- desenho dos tubarões (que são inimigos do servidor). Os mansos existem só nesta tela, então não pesam no servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local GroundWarn = require(Modules:WaitForChild("GroundWarn"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SeaContact = require(Modules:WaitForChild("SeaContact"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local Visao = require(Modules:WaitForChild("Visao"))

local WATER = SeaConfig.Water
local BED = SeaConfig.Bed -- chão de areia
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "SeaLife"
folder.Parent = workspace

local function surfaceAt(x: number, z: number, now: number): number
	return WATER + (if SeaWaves.On then SeaWaves.height(x, z, now) else 0)
end

--------------------------------------------------------------------------------
-- ANIMAIS MANSOS
--------------------------------------------------------------------------------
-- cada peixe decide sozinho: at/yaw/pitch/speed são dele; side é o lugar que ele prefere no cardume
type Member = { rig: SeaPose.Rig, side: Vector3, phase: number, at: Vector3, yaw: number, pitch: number, speed: number, burst: number, rest: number, fear: number }
-- distância até a costa; a toca do Kraken, com o anel de pedras, também conta: nenhum bicho nada por dentro dele
local LAIR, LAIR_RADIUS = SeaLifeConfig.Kraken.Lair, 255
local function coastOf(x: number, z: number, shores: { any }): number
	return math.min(SeaTerrain.coastDistance(x, z, shores), math.sqrt((x - LAIR.X) ^ 2 + (z - LAIR.Z) ^ 2) - LAIR_RADIUS)
end
type Herd = { kind: string, animal: SeaLifeConfig.Animal, members: { Member }, at: Vector3, yaw: number, turn: number, lean: number, nextTurn: number, clock: number, level: number, shores: { any }, gone: boolean }
local herds: { Herd } = {}
local pending: { [string]: number } = {}

local function clearOf(kind: string): (number, number)
	local animal = SeaLifeConfig.Animals[kind]
	return animal.Coast, animal.Far * SeaLifeConfig.Forget
end

local function spawnHerd(kind: string, eye: Vector3)
	local animal = SeaLifeConfig.Animals[kind]
	for _ = 1, 6 do
		local a, d = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(animal.Near, animal.Far)
		local at = Vector3.new(eye.X + math.cos(a) * d, WATER, eye.Z + math.sin(a) * d)
		local reach = animal.Coast + 260
		local shores = SeaTerrain.shoresNear(at.X, at.Z, reach)
		if coastOf(at.X, at.Z, shores) > animal.Coast + 12 and math.abs(at.X) < SeaConfig.Half and math.abs(at.Z) < SeaConfig.Half then
			local level = if rng:NextNumber() < 0.55 then 13 else rng:NextNumber(20, SeaConfig.Depth - 22) -- uns cardumes ficam nos corais, outros no meio da água
			local members: { Member } = {}
			for i = 1, animal.Group do -- a primeira vez espera a malha ficar pronta
				local rig = SeaPose.new(kind, animal.Size * rng:NextNumber(0.85, 1.15), folder)
				rig.Loose = true
				local spread = if animal.Group > 1 then 4 + math.sqrt(i) * 3.4 else 0
				local b = i * 2.4
				local side = Vector3.new(math.cos(b) * spread, rng:NextNumber(-3.5, 3.5), math.sin(b) * spread)
				table.insert(members, { rig = rig, side = side, phase = rng:NextNumber(0, 6.28), at = Vector3.new(at.X, BED + level, at.Z) + side, yaw = rng:NextNumber(0, 6.28), pitch = 0, speed = animal.Speed,
					burst = 0, rest = rng:NextNumber(0, 2), fear = 0 })
			end
			table.insert(herds, { kind = kind, animal = animal, members = members, at = at, yaw = rng:NextNumber(0, 6.28), turn = 0, lean = 0, nextTurn = 0, clock = rng:NextNumber(0, 30), level = level, shores = shores, gone = false })
			return
		end
	end
end

local function removeHerd(herd: Herd)
	herd.gone = true
	for _, m in ipairs(herd.members) do
		SeaContact.drop(m.rig)
		SeaPose.destroy(m.rig)
	end
end

-- comprimento, largura, quanto desce e quanto sobe a partir do centro, com Size = 1 (studs)
local BODY: { [string]: { number } } = { Golfinho = { 9, 3, 1.4, 1.6 }, Orca = { 26, 8, 3.6, 4.2 }, Baleia = { 44, 11, 4.5, 4.4 }, PeixeEspada = { 13, 3, 1.3, 1.6 }, Tartaruga = { 8, 6, 1.2, 1.5 }, Tubarao = { 20, 5.5, 2.6, 3 } }

-- perto da superfície o corpo acompanha a ladeira da onda; no fundo ou no ar, não
local function lay(kind: string, rig: SeaPose.Rig, at: Vector3, yaw: number, y: number, now: number): (number, CFrame)
	local b = BODY[kind]
	if not SeaWaves.On then
		return WATER, CFrame.identity
	end
	local size = rig.Size
	local h, bow, side = SeaWaves.float(at, CFrame.Angles(0, yaw, 0).LookVector, b[1] * size, b[2] * size, now)
	local near = math.clamp(1.5 - math.abs(y) / ((b[3] + b[4]) * size), 0, 1)
	return WATER + h, CFrame.Angles(bow * near, 0, 0) * CFrame.Angles(0, 0, side * near * 0.8)
end
-- espuma, gotas e a água que se afasta em volta do corpo
local function wet(kind: string, rig: SeaPose.Rig, cf: CFrame, sea: number, dt: number)
	local b, size = BODY[kind], rig.Size
	SeaContact.touch(rig, cf, b[1] * size, b[2] * size, b[3] * size, b[4] * size, sea, dt)
end

local function steer(herd: Herd, dt: number, now: number, speed: number)
	if now > herd.nextTurn then
		herd.nextTurn = now + rng:NextNumber(3, 8)
		herd.turn = rng:NextNumber(-0.22, 0.22)
	end
	herd.lean += (herd.turn - herd.lean) * math.min(1, dt * 0.8) -- a curva começa e termina devagar
	herd.yaw += herd.lean * dt
	local look = CFrame.Angles(0, herd.yaw, 0).LookVector
	local probe = herd.at + look * (18 + speed)
	if coastOf(probe.X, probe.Z, herd.shores) < herd.animal.Coast then
		herd.turn = if herd.turn < 0 then -0.9 else 0.9 -- costa à frente: vira para o lado que já ia
		herd.nextTurn = now + 1
	end
	herd.at += look * speed * dt
end

-- vira de `from` para `to` pelo lado mais curto, no máximo `step`
local function turnTo(from: number, to: number, step: number): number
	local gap = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(gap, -step, step)
end

-- do que os peixes fogem: do jogador mergulhando e dos tubarões
local scares: { Vector3 } = {}
local FISH_LOW, FISH_HIGH = BED + 4.5, WATER - 6

-- cardume: o grupo passeia, mas cada peixe nada por conta própria — arranca com umas batidas de cauda, plana, desvia dos
-- vizinhos, passeia em volta do seu lugar e foge de susto. Nunca sai de entre a areia e a superfície.
local function moveShoal(herd: Herd, dt: number, now: number)
	local cruise = herd.animal.Speed
	steer(herd, dt, now, cruise * 0.72)
	local center = Vector3.new(herd.at.X, BED + herd.level + math.sin(now * 0.22 + herd.clock) * 4.5, herd.at.Z)
	local frame = CFrame.Angles(0, herd.yaw, 0)
	for i, m in ipairs(herd.members) do
		local wander = Vector3.new(math.sin(now * 0.31 + m.phase * 3), math.sin(now * 0.43 + m.phase) * 0.5, math.sin(now * 0.37 + m.phase * 5)) * 4.5
		local wish = center + frame:VectorToWorldSpace(m.side) + wander + frame.LookVector * 7 - m.at
		local gap = wish.Magnitude
		if gap > 90 then -- o cardume acabou de nascer ou o jogo engasgou
			m.at, gap = m.at + wish, 1
		end
		-- boids: separação (não encosta), alinhamento (nada para onde os vizinhos nadam) e coesão (o lugar no grupo, acima)
		local along = Vector3.zero
		for j, other in ipairs(herd.members) do
			if j ~= i then
				local apart = m.at - other.at
				local near = apart.Magnitude
				if near < 5 and near > 0.01 then
					wish += apart / near * (5 - near) * 5
				end
				if near < 14 then
					along += CFrame.Angles(0, other.yaw, 0).LookVector * other.speed
				end
			end
		end
		if along.Magnitude > 0.1 then
			wish += along.Unit * 6
		end
		m.fear = math.max(0, m.fear - dt * 0.7)
		for _, scare in ipairs(scares) do
			local away = m.at - scare
			local near = away.Magnitude
			if near < 17 and near > 0.01 then
				m.fear = 1
				wish = away / near * 60
			end
		end
		-- arranca e plana
		if m.burst > 0 then
			m.burst -= dt
			if m.burst <= 0 then
				m.rest = rng:NextNumber(0.3, 1.5)
			end
		else
			m.rest -= dt
			if m.rest <= 0 or gap > 16 or m.fear > 0.5 then
				m.burst = rng:NextNumber(0.35, 0.9)
			end
		end
		local pushing = m.burst > 0
		local goal = cruise * (if pushing then 1.15 + math.min(0.9, gap / 26) else 0.45) + m.fear * cruise * 2.2
		m.speed += (goal - m.speed) * math.min(1, dt * (if goal > m.speed then 4.5 else 1.1))
		local flat = math.sqrt(wish.X * wish.X + wish.Z * wish.Z)
		if flat > 0.1 then
			m.yaw = turnTo(m.yaw, math.atan2(-wish.X, -wish.Z), dt * (1.7 + 5 * m.fear))
		end
		local climb = math.clamp(math.atan2(wish.Y, flat + 6), -0.5, 0.5)
		if m.at.Y < FISH_LOW + 1.5 then
			climb = math.max(climb, 0.2)
		elseif m.at.Y > FISH_HIGH - 1.5 then
			climb = math.min(climb, -0.2)
		end
		m.pitch += (climb - m.pitch) * math.min(1, dt * 2.5)
		local turn = CFrame.Angles(0, m.yaw, 0) * CFrame.Angles(m.pitch, 0, 0)
		local at = m.at + turn.LookVector * m.speed * dt
		m.at = Vector3.new(at.X, math.clamp(at.Y, FISH_LOW, FISH_HIGH), at.Z)
		m.rig.Fear = m.fear
		SeaPose.swim(m.rig, CFrame.new(m.at) * turn, dt, (if pushing then 0.6 else 0.12) + m.fear * 0.5)
	end
end

local function moveTurtle(herd: Herd, dt: number, now: number)
	local turtle = herd.members[1].rig
	steer(herd, dt, now, herd.animal.Speed * (1 - 0.4 * math.cos(turtle.Phase))) -- anda mais em cada puxada das nadadeiras
	herd.clock += dt
	local cycle = herd.clock % 34 -- boia bastante tempo e dá um mergulho curto
	local dive = math.sin(math.clamp((cycle - 24) / 10, 0, 1) * math.pi)
	local y = 0.4 - dive * 9.8
	local pitch = -math.cos(math.clamp((cycle - 24) / 10, 0, 1) * math.pi) * dive * 0.5
	local x, z = herd.at.X, herd.at.Z
	local h, tiltX, tiltZ = 0, 0, 0
	if SeaWaves.On then
		h, tiltX, tiltZ = SeaWaves.float(herd.at, CFrame.Angles(0, herd.yaw, 0).LookVector, 10, 8, now)
	end
	local cf = CFrame.new(x, WATER + h + y, z) * CFrame.Angles(0, herd.yaw, 0) * CFrame.Angles(pitch + tiltX * (1 - dive), 0, tiltZ * (1 - dive))
	SeaPose.swim(turtle, cf, dt, 0.45 + dive * 0.55)
	wet("Tartaruga", turtle, cf, WATER + h, dt)
end

-- polvo: passeia na areia com os braços deitados no chão; de vez em quando levanta e nada a jato, com os braços para trás
local JET = 26 -- a cada tantos segundos, um nado de 6 segundos
local function moveOctopus(herd: Herd, dt: number, now: number)
	herd.clock += dt
	local rig = herd.members[1].rig
	local size = rig.Size
	local k = math.clamp((herd.clock % JET - (JET - 6)) / 6, 0, 1)
	local rise = math.sin(k * math.pi)
	local jet = rise * rise * (3 - 2 * rise)
	local push = math.max(0, math.sin(rig.Phase * 1.5)) -- cada aperto do manto é um empurrão
	steer(herd, dt, now, herd.animal.Speed * (0.75 + 0.5 * math.sin(rig.Phase) * (1 - jet) + jet * (1.5 + 3.5 * push)))
	rig.Floor, rig.Stream = BED + 0.15, jet
	local lift = 2.3 * size + math.sin(now * 0.9 + herd.clock) * 0.3 + jet * 9
	-- no jato o manto aponta para a frente
	SeaPose.swim(rig, CFrame.new(herd.at.X, BED + lift, herd.at.Z) * CFrame.Angles(0, herd.yaw, 0) * CFrame.Angles(math.sin(now * 0.7) * 0.05 - jet * 1.05, 0, math.sin(now * 0.5) * 0.04), dt, 0.25 + jet * 0.6)
end

-- começa e termina devagar, de 0 a 1
local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- orcas: família que viaja junta. Sobe para respirar em arcos, uma depois da outra; de tempos em tempos cada uma salta
local ORCA_CYCLE, ORCA_LEAP = 36, 1.9 -- segundos entre os saltos de cada orca e tempo no ar
local function moveOrcas(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	herd.clock += dt
	local turn = CFrame.Angles(0, herd.yaw, 0)
	for i, m in ipairs(herd.members) do
		local size = m.rig.Size
		-- formação em cunha: a da frente guia, as outras vêm atrás de cada lado
		local row = i // 2
		local side = Vector3.new(if i == 1 then 0 elseif i % 2 == 0 then -15 * row else 15 * row, 0, 19 * row + math.sin(now * 0.23 + m.phase) * 4)
		local spot = Vector3.new(herd.at.X, WATER, herd.at.Z) + turn:VectorToWorldSpace(side)
		if (spot - m.at).Magnitude > 120 then
			m.at = spot
		end
		m.at = m.at:Lerp(spot, 1 - math.exp(-dt * 2))
		m.yaw = turnTo(m.yaw, herd.yaw, dt * 0.8)
		local clock = herd.clock + 36 - i * 2.6 -- cada uma repete o gesto da vizinha um pouco depois
		local c, before = clock % ORCA_CYCLE, (clock - dt) % ORCA_CYCLE
		local k = (c - (ORCA_CYCLE - ORCA_LEAP - 3)) / ORCA_LEAP
		local y, pitch, roll, effort
		if k > -0.9 and k < 0 then -- pega impulso
			local rise = (k + 0.9) / 0.9
			y = (-9 + 4 * rise * rise) * size
			pitch, roll, effort = 0.85 * math.sin(rise * math.pi / 2), 0, 1.1
		elseif k >= 0 and k < 1 then
			y = (-5 + 104 * k * (1 - k)) * size
			pitch, roll, effort = 0.85 * math.cos(k * math.pi), 0.9 * math.sin(k * math.pi) * (if i % 2 == 0 then -1 else 1), 0.6
		else -- arcos: o dorso e a barbatana saem, depois ela desce
			local arc = clock * 2 * math.pi / 9
			local blend = math.clamp(math.min(k - 1, (ORCA_CYCLE - c) / ORCA_LEAP + 1, 1), 0, 1)
			if k < 0 then
				blend = math.clamp((-0.9 - k) / 0.8, 0, 1)
			end
			y = (-5.2 + 3.4 * math.sin(arc)) * size * blend + (if k < 0 then -9 else -5) * size * (1 - blend)
			pitch = 0.2 * math.cos(arc) * blend - (if k > 0 then 0.85 * (1 - blend) else 0)
			roll, effort = 0, 0.4
		end
		local sea, slope = lay("Orca", m.rig, m.at, m.yaw, y, now)
		local cf = CFrame.new(m.at.X, sea + y, m.at.Z) * CFrame.Angles(0, m.yaw, 0) * slope * CFrame.Angles(pitch, 0, roll)
		SeaPose.swim(m.rig, cf, dt, effort)
		wet("Orca", m.rig, cf, sea, dt)
		local start = ORCA_CYCLE - ORCA_LEAP - 3
		if (before < start + 0.1 and c >= start + 0.1) or (before < start + ORCA_LEAP and c >= start + ORCA_LEAP) then
			SeaSplash.at(Vector3.new(m.at.X, sea, m.at.Z), 7 * size, 22) -- sai da água e cai
		elseif k < -1 and math.floor((clock - dt) / 9 - 0.25) ~= math.floor(clock / 9 - 0.25) then
			SeaSplash.blow((cf * CFrame.new(0, 4 * size, -8 * size)).Position, size * 0.6)
		end
	end
end

-- golfinhos: nadam depressa logo abaixo da superfície e saltam em arco, um depois do outro
local HOP, HOP_AIR = 7.5, 1.35 -- segundos entre os saltos de cada um e tempo no ar
local function moveDolphins(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	herd.clock += dt
	local turn = CFrame.Angles(0, herd.yaw, 0)
	for i, m in ipairs(herd.members) do
		local size = m.rig.Size
		local side = Vector3.new((if i % 2 == 0 then -1 else 1) * (i // 2) * 7, 0, (i - 1) * 6.5 + math.sin(now * 0.4 + m.phase) * 3)
		local spot = Vector3.new(herd.at.X, WATER, herd.at.Z) + turn:VectorToWorldSpace(side)
		if (spot - m.at).Magnitude > 90 then
			m.at = spot
		end
		m.at = m.at:Lerp(spot, 1 - math.exp(-dt * 3))
		m.yaw = turnTo(m.yaw, herd.yaw, dt * 1.2)
		local c = (herd.clock + 30 - i * 0.55) % HOP
		local before = (herd.clock - dt + 30 - i * 0.55) % HOP
		local start = HOP - HOP_AIR - 0.6
		local k = (c - start) / HOP_AIR
		local high = if i % 2 == 0 then 34 else 27
		local y, pitch, roll, effort
		if k < 0 then -- embaixo da água; no fim pega impulso
			local rise = ease((k + 0.6) / 0.6)
			y = -5.5 + 1.2 * math.sin(now * 1.3 + m.phase) * (1 - rise) + 3.7 * rise
			pitch, roll, effort = 0.75 * rise, 0.18 * math.sin(now * 0.9 + m.phase), 0.55 + 0.6 * rise
		elseif k < 1 then
			y = -1.8 + high * k * (1 - k)
			pitch, roll, effort = 0.8 * math.cos(k * math.pi), 0, 0.35
		else -- entra de bico e desvira
			local d = math.clamp((k - 1) * HOP_AIR / 0.6, 0, 1)
			y = -1.8 - 3.7 * ease(d)
			pitch, roll, effort = -0.8 * (1 - ease(d)), 0, 0.5
		end
		local sea, slope = lay("Golfinho", m.rig, m.at, m.yaw, y * size, now)
		local cf = CFrame.new(m.at.X, sea + y * size, m.at.Z) * CFrame.Angles(0, m.yaw, 0) * slope * CFrame.Angles(pitch, 0, roll)
		SeaPose.swim(m.rig, cf, dt, effort)
		wet("Golfinho", m.rig, cf, sea, dt)
		if (before < start + 0.08 and c >= start + 0.08) or (before < start + HOP_AIR and c >= start + HOP_AIR) then
			SeaSplash.at(Vector3.new(m.at.X, sea, m.at.Z), 2.6 * size, 9)
		end
	end
end

-- peixes-espada: rondam logo abaixo da superfície e, de tempos em tempos, disparam feito flecha e saltam de espada para cima
local DASH, DASH_TIME, SAIL = 12, 2.6, 1.1 -- segundos entre arrancadas, duração e tempo no ar
local function moveSwordfish(herd: Herd, dt: number, now: number)
	herd.clock += dt
	local c = herd.clock % DASH
	local rush = ease((c - (DASH - DASH_TIME - SAIL)) / 0.7) * (1 - ease((c - (DASH - 0.5)) / 0.5))
	steer(herd, dt, now, herd.animal.Speed * (0.45 + 1.1 * rush))
	local turn = CFrame.Angles(0, herd.yaw, 0)
	for i, m in ipairs(herd.members) do
		local size = m.rig.Size
		local spot = Vector3.new(herd.at.X, WATER, herd.at.Z) + turn:VectorToWorldSpace(Vector3.new((i - 1) * 13, 0, (i - 1) * 9 + 3 * math.sin(now * 0.3 + m.phase)))
		if (spot - m.at).Magnitude > 110 then
			m.at = spot
		end
		m.at = m.at:Lerp(spot, 1 - math.exp(-dt * 3))
		m.yaw = turnTo(m.yaw, herd.yaw, dt * 1.3)
		local start = DASH - SAIL - 0.35 * (i - 1)
		local before, k = (herd.clock - dt) % DASH, (c - start) / SAIL
		local deep = -13 - 4 * math.sin(now * 0.35 + m.phase)
		local y, pitch, roll = deep, 0.08 * math.cos(now * 0.35 + m.phase), 0.1 * math.sin(now * 0.8 + m.phase)
		if k < 0 and k > -1 then -- sobe em diagonal
			local rise = ease(k + 1)
			y, pitch = deep + (-1.5 - deep) * rise, 0.7 * math.sin((k + 1) * math.pi / 2)
		elseif k >= 0 and k < 1 then
			y, pitch, roll = -1.5 + 30 * k * (1 - k), 0.7 * math.cos(k * math.pi), 0.5 * math.sin(k * math.pi) * (if i % 2 == 0 then -1 else 1)
		elseif c < 1.4 then -- volta para o fundo depois do mergulho
			local sink = ease(c / 1.4)
			y, pitch = -1.5 + (deep + 1.5) * sink, -0.7 * (1 - sink)
		end
		local sea, slope = lay("PeixeEspada", m.rig, m.at, m.yaw, y * size, now)
		local cf = CFrame.new(m.at.X, sea + y * size, m.at.Z) * CFrame.Angles(0, m.yaw, 0) * slope * CFrame.Angles(pitch, 0, roll)
		SeaPose.swim(m.rig, cf, dt, 0.25 + 0.95 * rush)
		wet("PeixeEspada", m.rig, cf, sea, dt)
		if before < start + 0.05 and c >= start + 0.05 or before > c and i == 1 then
			SeaSplash.at(Vector3.new(m.at.X, sea, m.at.Z), 2.4 * size, 8)
		end
	end
end

-- águas-vivas: cada aperto do sino empurra para cima; entre um e outro elas descem devagar, espalhadas pela corrente
local function moveJellies(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	for i, m in ipairs(herd.members) do
		local push = SeaPose.squeeze(m.rig.Phase + 0.5)
		m.speed += (push * 3.4 - 1.15 - m.speed) * math.min(1, dt * 2.5)
		m.pitch += m.speed * dt -- altura em volta do nível de cada uma
		m.pitch -= m.pitch * math.min(1, dt * 0.22)
		local spot = Vector3.new(herd.at.X + m.side.X * 2.1 + 2 * math.sin(now * 0.13 + m.phase), 0, herd.at.Z + m.side.Z * 2.1 + 2 * math.cos(now * 0.11 + m.phase))
		local level = math.clamp(BED + 16 + (i * 7.3) % 26 + m.pitch * 1.6, BED + 10, WATER - 7)
		m.at = Vector3.new(spot.X, level, spot.Z)
		m.yaw += dt * 0.08
		SeaPose.swim(m.rig, CFrame.new(m.at) * CFrame.Angles(0.16 * math.sin(now * 0.23 + m.phase), m.yaw, 0.16 * math.cos(now * 0.19 + m.phase)), dt, 0.35 + 0.25 * math.sin(now * 0.17 + m.phase))
	end
end

-- cavalos-marinhos: em pé perto da areia, subindo e descendo de leve; param, olham em volta e seguem
local function moveSeahorses(herd: Herd, dt: number, now: number)
	herd.clock += dt
	local walk = math.max(0, math.sin(herd.clock * 0.35))
	steer(herd, dt, now, herd.animal.Speed * walk)
	for i, m in ipairs(herd.members) do
		local spot = Vector3.new(herd.at.X + m.side.X * 0.55, 0, herd.at.Z + m.side.Z * 0.55)
		m.yaw = turnTo(m.yaw, herd.yaw + 0.9 * math.sin(now * 0.21 + m.phase), dt * 0.7)
		local y = BED + 4.4 + i * 0.8 + 0.7 * math.sin(now * 0.8 + m.phase)
		SeaPose.swim(m.rig, CFrame.new(spot.X, y, spot.Z) * CFrame.Angles(0, m.yaw, 0) * CFrame.Angles(-0.1 - 0.12 * walk + 0.05 * math.sin(now * 0.7 + m.phase), 0, 0.05 * math.sin(now * 0.5 + m.phase)), dt, 0.3 + 0.5 * walk)
	end
end

-- arraias-manta: voam no meio da água batendo as asas devagar; de vez em quando dão uma cambalhota inteira para trás
local LOOP, LOOP_TIME, LOOP_RADIUS = 28, 5, 9
local function moveMantas(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	herd.clock += dt
	local turn = CFrame.Angles(0, herd.yaw, 0)
	for i, m in ipairs(herd.members) do
		local spot = Vector3.new(herd.at.X, 0, herd.at.Z) + turn:VectorToWorldSpace(Vector3.new((i - 1) * 24, 0, (i - 1) * 17))
		m.yaw = turnTo(m.yaw, herd.yaw, dt * 0.6)
		local slow = herd.clock * 0.17 + i * 1.3
		local level = WATER - 31 + 8 * math.sin(slow) -- entre 23 e 39 studs abaixo da superfície
		local a = ease(((herd.clock + i * 9) % LOOP - (LOOP - LOOP_TIME)) / LOOP_TIME) * 2 * math.pi
		local look = CFrame.Angles(0, m.yaw, 0)
		local at = Vector3.new(spot.X, level + LOOP_RADIUS * (1 - math.cos(a)), spot.Z) + look.LookVector * LOOP_RADIUS * math.sin(a)
		m.at = at
		SeaPose.swim(m.rig, CFrame.new(at) * look * CFrame.Angles(a + 0.12 * math.cos(slow), 0, 0), dt, if a > 0 and a < 6.28 then 0.9 else 0.35 + 0.25 * math.sin(now * 0.4 + i))
	end
end

-- baleia: ciclo de 40 s — respira duas vezes com o dorso de fora, mergulha mostrando a cauda, pega impulso lá no fundo e
-- salta quase inteira para fora, girando de lado, até desabar de barriga
local LEAP, AIR = 32.2, 3.3 -- segundo em que rompe a água e tempo no ar
local function moveWhale(herd: Herd, dt: number, now: number)
	herd.clock += dt
	local c, before = herd.clock % 40, (herd.clock - dt) % 40
	steer(herd, dt, now, herd.animal.Speed * (if c > LEAP - 1 and c < LEAP + AIR then 1.7 else 1))
	local size = herd.members[1].rig.Size
	local y, pitch, roll = 0, 0, 0
	local k = (c - LEAP) / AIR
	if c < 18 then -- dorso de fora, ondulando
		y = -2.4 * size + math.sin(c / 9 * 2 * math.pi - 1.5) * 1.8 * size
		pitch = math.cos(c / 9 * 2 * math.pi - 1.5) * 0.09
	elseif c < 24 then -- mergulho: a cauda sobe por último
		local d = (c - 18) / 6
		y = -2.4 * size - d * d * 34 * size
		pitch = -math.sin(math.min(1, d * 1.15) * math.pi) * 0.85
	elseif k < 0 then -- lá no fundo; no fim sobe cada vez mais rápido, de bico para cima
		local rise = math.clamp((c - (LEAP - 1.7)) / 1.7, 0, 1)
		y = (-36 + 26 * rise ^ 1.6) * size
		pitch = 1.08 * ease(rise * 2.2)
	elseif k < 1 then -- no ar: sobe e cai como qualquer coisa pesada
		y = (-10 + 122 * k * (1 - k) + 4 * k) * size
		pitch = 1.08 - 0.42 * k - 0.86 * ease((k - 0.42) / 0.58)
		roll = 1.75 * ease((k - 0.12) / 0.8)
	else -- afunda com o peso, desvira e volta a boiar
		local d = (c - LEAP - AIR) / (40 - LEAP - AIR)
		y = (-6 - 9 * math.sin(math.min(1, d * 1.25) * math.pi) * (1 - d * 0.4) + 1.8 * ease(d)) * size
		pitch = -0.2 * (1 - ease(d * 1.4))
		roll = 1.75 * (1 - ease(d * 1.5))
	end
	local x, z = herd.at.X, herd.at.Z
	local rig = herd.members[1].rig
	local sea, slope = lay("Baleia", rig, herd.at, herd.yaw, y, now)
	local cf = CFrame.new(x, sea + y, z) * CFrame.Angles(0, herd.yaw, 0) * slope * CFrame.Angles(pitch, 0, roll)
	wet("Baleia", rig, cf, sea, dt)
	SeaPose.swim(herd.members[1].rig, cf, dt, if k > -0.4 and k < 0.35 then 1.1 elseif c > 18 and c < 24 then 0.75 else 0.35)
	local function passed(mark: number): boolean
		return before < mark and c >= mark
	end
	if passed(2.5) or passed(11.5) then
		SeaSplash.blow((cf * CFrame.new(0, 4.4 * size, -14 * size)).Position, size)
	elseif passed(21) then
		SeaSplash.at((cf * CFrame.new(0, 0, 20 * size)).Position * FLAT + Vector3.new(0, sea, 0), 6 * size, 10)
	elseif passed(LEAP + 0.12) then
		SeaSplash.big(Vector3.new(x, sea, z), size * 0.62, herd.yaw, 0.6) -- rompe a água
	elseif passed(LEAP + AIR * 0.9) then -- desaba: toneladas de água para o alto
		SeaSplash.big(Vector3.new(x, sea, z), size, herd.yaw, 1)
		local camera = workspace.CurrentCamera
		local far = if camera then (camera.CFrame.Position - Vector3.new(x, sea, z)).Magnitude else 999
		if far < 260 and CameraCine.Tremble then
			CameraCine.Tremble(1.5 * (1 - far / 260), 0.9)
		end
	elseif k > 0.05 and k < 0.85 and math.floor(c * 9) ~= math.floor(before * 9) then
		SeaSplash.drip((cf * CFrame.new(0, 0, (math.floor(c * 9) % 4 - 1.5) * 9 * size)).Position, size, cf.LookVector * 8)
	end
end

local MOVES: { [string]: (Herd, number, number) -> () } = { Palhaco = moveShoal, Cirurgiao = moveShoal, Tartaruga = moveTurtle, Polvo = moveOctopus, Baleia = moveWhale, Orca = moveOrcas, Golfinho = moveDolphins, CavaloMarinho = moveSeahorses, PeixeEspada = moveSwordfish, AguaViva = moveJellies, ArraiaManta = moveMantas }

--------------------------------------------------------------------------------
-- TUBARÕES: o servidor diz onde estão dez vezes por segundo; aqui o nado fica liso
--------------------------------------------------------------------------------
type SharkView = { rig: SeaPose.Rig?, cf: CFrame, bites: number, lunge: number, sink: number, busy: boolean, charge: number }
local sharks: { [Model]: SharkView } = {}
local enemies = workspace:WaitForChild("Enemies")
enemies.ChildRemoved:Connect(function(child)
	local view = sharks[child :: Model]
	sharks[child :: Model] = nil
	if view and view.rig then
		SeaContact.drop(view.rig)
		SeaPose.destroy(view.rig)
	end
end)

local function moveShark(model: Model, root: BasePart, eye: Vector3, dt: number, now: number)
	local far = ((root.Position - eye) * FLAT).Magnitude
	local view = sharks[model]
	if not view then
		if far > 520 then
			return
		end
		view = { rig = nil, cf = root.CFrame, bites = (model:GetAttribute("Bites") or 0) :: number, lunge = 0, sink = 0, busy = false, charge = -9 }
		sharks[model] = view
	end
	if far > 620 then -- longe demais para ver
		if view.rig then
			SeaContact.drop(view.rig)
			SeaPose.destroy(view.rig)
		end
		sharks[model] = nil
		return
	end
	if not view.rig then
		if not view.busy then
			view.busy = true
			task.spawn(function()
				local rig = SeaPose.new((model:GetAttribute("Skin") or "Tubarao") :: string, SeaLifeConfig.Shark.Size, folder)
				rig.Loose = true
				if sharks[model] == view then
					view.rig = rig
				else
					SeaPose.destroy(rig)
				end
			end)
		end
		return
	end
	local strike = SeaLifeConfig.Shark.Strike
	local t = now - view.charge -- segundos desde o aviso
	local rushing = t > strike.Warning - 0.05 and t < strike.Warning + strike.Time + 0.2
	view.cf = view.cf:Lerp(root.CFrame, 1 - math.exp(-dt * (if rushing then 16 else 5)))
	local bites = (model:GetAttribute("Bites") or 0) :: number
	if bites ~= view.bites then
		view.bites = bites
		view.charge, t = now, 0
	end
	if t >= strike.Warning and view.lunge <= 0 and t < strike.Warning + 0.2 then
		view.lunge = 0.7
		SeaSplash.at(view.cf.Position * FLAT + Vector3.new(0, surfaceAt(view.cf.X, view.cf.Z, now), 0), 6, 14)
	end
	view.lunge = math.max(0, view.lunge - dt)
	local alive = model:GetAttribute("Alive") ~= false
	view.sink = if alive then 0 else view.sink + dt
	local chase = model:GetAttribute("Chase") == true
	local k = math.sin(view.lunge / 0.7 * math.pi)
	local p = view.cf.Position
	local size = SeaLifeConfig.Shark.Size
	local aiming = if alive and t < strike.Warning then math.sin(math.min(1, t / strike.Warning) * math.pi / 2) else 0 -- preparando o bote: sobe, abre a boca e se sacode
	-- a barbatana corta a superfície; no bote ele salta com a boca para cima
	local deep = -(if chase then 3.6 else 4.6) * size + k * 7 + aiming * 1.6 * size - view.sink * 5
	local rig = view.rig :: SeaPose.Rig
	local look = view.cf.LookVector
	local sea, slope = lay("Tubarao", rig, p, math.atan2(-look.X, -look.Z), deep, now)
	local cf = CFrame.new(p.X, sea + deep, p.Z) * view.cf.Rotation * slope * CFrame.Angles(k * 0.55 + aiming * 0.12, aiming * math.sin(now * 22) * 0.09, math.min(view.sink * 1.6, math.pi)) * CFrame.new(0, 0, -k * 6)
	wet("Tubarao", rig, cf, sea, dt)
	-- a boca escancara no começo do bote, fecha no fim dele e fica entreaberta na perseguição
	local open = if not alive then 0.25 elseif view.lunge > 0 then math.sin(math.min(1, (view.lunge / 0.7) ^ 1.6 * 1.25) * math.pi / 2) else math.max(aiming * 0.8, if chase then 0.3 else 0)
	rig.Bite += (open - rig.Bite) * math.min(1, dt * 16)
	SeaPose.swim(rig, cf, if alive then dt else 0, if chase or aiming > 0 then 1 else 0.3)
end

-- aviso do bote: faixa vermelha na água e, na hora, o empurrão no MEU personagem ou barco (o dano é do servidor)
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent
PowerEffect.OnClientEvent:Connect(function(_: any, _: any, kind: any, goal: any, extra: any)
	local camera = workspace.CurrentCamera
	if kind ~= "SharkCharge" or typeof(goal) ~= "Vector3" or typeof(extra) ~= "Vector3" or not camera or (goal - camera.CFrame.Position).Magnitude > 420 then
		return
	end
	local c = SeaLifeConfig.Shark.Strike
	local from = Vector3.new(extra.X, goal.Y, extra.Z)
	GroundWarn.waterLane(folder, from, goal, extra.Y, c.Warning, function(x: number, z: number): number
		return surfaceAt(x, z, workspace:GetServerTimeNow())
	end)
	Audio.play("Roar", 0.35, 1.5, from)
	task.wait(c.Warning)
	Audio.play("Dash", 0.7, 0.8, from)
	SeaSplash.at(goal, 7, 18)
	task.wait(c.Time * 0.5)
	local player = Players.LocalPlayer
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local line = (goal - from) * FLAT
	if not root or not root:IsA("BasePart") or not humanoid or line.Magnitude < 1 then
		return
	end
	local dir = line.Unit
	local rel = (root.Position - from) * FLAT
	local along = rel:Dot(dir)
	if along < -6 or along > line.Magnitude + 6 or (rel - dir * along).Magnitude > extra.Y / 2 then
		return
	end
	if humanoid.SeatPart then
		if root.Position.Y < WATER + 45 then
			player:SetAttribute("Shove", dir * SeaLifeConfig.Shark.Ram.Push) -- o BoatClient soma ao movimento do barco
		end
	elseif root.Position.Y < WATER + 8 then
		root.AssemblyLinearVelocity = dir * c.Push + Vector3.new(0, 24, 0)
	end
end)

--------------------------------------------------------------------------------
-- LAÇO
--------------------------------------------------------------------------------
local nextCheck, smooth = 0, 1 / 60
RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	dt = math.min(dt, 0.1)
	smooth += (dt - smooth) * 0.03
	local eye, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	if now >= nextCheck then
		nextCheck = now + 0.6
		for i = #herds, 1, -1 do
			local _, forget = clearOf(herds[i].kind)
			if ((herds[i].at - eye) * FLAT).Magnitude > forget then
				removeHerd(herds[i])
				table.remove(herds, i)
			end
		end
		local busy = false
		for _, n in pairs(pending) do
			busy = busy or n > 0
		end
		if not busy and eye.Y < WATER + 260 then
			for kind, animal in pairs(SeaLifeConfig.Animals) do
				local have = 0
				for _, herd in ipairs(herds) do
					have += if herd.kind == kind then 1 else 0
				end
				local quota = if smooth > 1 / 28 then math.min(1, animal.Count) else animal.Count -- aparelho lento: menos bichos
				if have < quota then
					pending[kind] = 1 -- um grupo por vez
					task.spawn(function()
						spawnHerd(kind, eye)
						pending[kind] = 0
					end)
					break
				end
			end
		end
	end
	table.clear(scares)
	local character = Players.LocalPlayer.Character
	local me = character and character:FindFirstChild("HumanoidRootPart")
	if me and me:IsA("BasePart") and me.Position.Y < WATER + 2 then
		table.insert(scares, me.Position)
	end
	for _, view in pairs(sharks) do
		table.insert(scares, view.cf.Position)
	end
	Visao.look(camera)
	for _, herd in ipairs(herds) do
		MOVES[herd.kind](herd, dt, now)
	end
	for _, model in ipairs(enemies:GetChildren()) do
		if model:GetAttribute("EnemyId") == "Tubarao" and model:IsA("Model") then
			local root = model.PrimaryPart
			if root then
				moveShark(model, root, eye, dt, now)
			end
		end
	end
	SeaPose.flush()
end)
