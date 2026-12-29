--!strict
-- Wano (ModuleScript) — ReplicatedStorage > Modules > Wano
-- O mapa enviado pelo dono do jogo (WanoPlanta + SeaMeshes/Wano*), no tamanho do arquivo: 1 stud = 0,28 m. Aqui ficam as contas da ilha: altura do chão,
-- beira e blocos em que se pisa. O SERVIDOR faz os blocos invisíveis (SeaBuilder); o CLIENTE desenha as peças (WanoClient).

local Planta = require(script.Parent:WaitForChild("WanoPlanta"))
local Wano = {}
local S, SEA, CELL = Planta.Scale, Planta.Sea, Planta.Cell
local DRY, SHALLOW = 0, -3.35 -- chão seco e canais rasos, nas medidas do arquivo
local SIDE = 50 -- quadras do centro até a borda da planta
-- a escadaria que sobe do mar até a caveira: meio, meia largura, pé e topo (Z), altura do pé
local STAIR = { x = -2.8, half = 3.2, foot = -139.5, top = -126.4, low = -8.4, high = 0.3 }
Wano.Stair, Wano.Sea = STAIR, SEA

local function table72(list: { number }, angle: number): number
	local k = math.deg(angle) / 5 % 72
	local i = math.floor(k)
	local a, b = list[i % 72 + 1], list[(i + 1) % 72 + 1]
	return a + (b - a) * (k - i)
end

-- do centro até a beira da água. No lado da escadaria a beira é o pé dela
function Wano.shore(angle: number): number
	local side = math.atan2(math.sin(angle + math.pi / 2), math.cos(angle + math.pi / 2))
	if math.abs(side) < math.rad(3) then
		return -STAIR.foot * S + 34
	end
	return table72(Planta.Shore, angle) * S
end

function Wano.dry(x: number, z: number): boolean
	local row = Planta.Land[math.floor(z / S / CELL) + SIDE + 1]
	local i = math.floor(x / S / CELL) + SIDE + 1
	return row ~= nil and i >= 1 and string.byte(row, i) == 49
end
-- dentro do anel de água rasa da ilha grande
function Wano.ring(x: number, z: number): number
	return table72(Planta.Ring, math.atan2(z, x)) * S - math.sqrt(x * x + z * z)
end

-- altura onde se anda, contada da água (nil = mar)
function Wano.rise(x: number, z: number): number?
	local u, w = x / S, z / S
	if math.abs(u - STAIR.x) < STAIR.half and w > STAIR.foot - 0.8 and w < STAIR.top + 0.8 then
		return math.max(3.4, (STAIR.low + (STAIR.high - STAIR.low) * math.clamp((w - STAIR.foot) / (STAIR.top - STAIR.foot), 0, 1) - SEA) * S) -- no pé, a altura do cais
	elseif Wano.dry(x, z) then
		return (DRY - SEA) * S
	elseif Wano.ring(x, z) > 0 then
		return (SHALLOW - SEA) * S
	end
	return nil
end

-- todos os blocos: meio (contado do centro da ilha, na altura da água) e tamanho, em studs
function Wano.blocks(): { { Center: Vector3, Size: Vector3 } }
	local list = {}
	for _, line in ipairs(Planta.Blocks) do
		for _, block in ipairs(string.split(line, ";")) do
			local n = {}
			for i, text in ipairs(string.split(block, " ")) do
				n[i] = tonumber(text) :: number
			end
			local low, high = Vector3.new(n[1], n[2] - SEA, n[3]) * S, Vector3.new(n[4], n[5] - SEA, n[6]) * S
			table.insert(list, { Center = (low + high) / 2, Size = high - low })
		end
	end
	return list
end

-- escadas de mão para sair dos canais e do mar: pé (na altura da água), para onde ela olha e altura
function Wano.ladders(): { { Foot: Vector3, Out: Vector3, Height: number } }
	local list = {}
	local blocks = Wano.blocks()
	local step = CELL * S
	local function far(p: Vector3, gap: number): boolean
		for _, l in ipairs(list) do
			if (l.Foot - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	local function free(p: Vector3): boolean -- em cima da beirada não pode ter casa nem ponte
		for _, b in ipairs(blocks) do
			local d = p - b.Center
			if b.Center.Y + b.Size.Y / 2 > (DRY - SEA) * S + 0.8 and math.abs(d.X) < b.Size.X / 2 + 5 and math.abs(d.Z) < b.Size.Z / 2 + 5 then
				return false
			end
		end
		return true
	end
	for j = -SIDE, SIDE - 1 do
		for i = -SIDE, SIDE - 1 do
			local c = Vector3.new((i + 0.5) * step, 0, (j + 0.5) * step)
			if Wano.dry(c.X, c.Z) then
				for _, out in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
					local w = c + out * step
					local foot = c + out * (step / 2 + 1)
					if not Wano.dry(w.X, w.Z) and Wano.ring(w.X, w.Z) > 6 and far(foot, 130) and free(c) then
						table.insert(list, { Foot = foot + Vector3.new(0, (SHALLOW - SEA) * S, 0), Out = out, Height = 14 })
					end
				end
			end
		end
	end
	for i = 0, 11 do -- do mar para o anel raso
		local a = i / 12 * math.pi * 2 + 0.26
		local out = if math.abs(math.cos(a)) > math.abs(math.sin(a)) then Vector3.new(math.sign(math.cos(a)), 0, 0) else Vector3.new(0, 0, math.sign(math.sin(a)))
		local p = Vector3.new(math.cos(a), 0, math.sin(a)) * (table72(Planta.Ring, a) * S - 30)
		while Wano.ring(p.X, p.Z) > 0 do
			p += out * 0.5
		end
		table.insert(list, { Foot = p + out * 0.6 - Vector3.new(0, 4, 0), Out = out, Height = 26 })
	end
	return list
end

return Wano
