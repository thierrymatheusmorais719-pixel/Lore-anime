--!strict
--!optimize 2
-- SeaWaves (ModuleScript) — ReplicatedStorage > Modules > SeaWaves
-- A conta das ondas. Usa o relógio do servidor, então todos os jogadores veem a mesma onda no mesmo lugar.
-- São as ondas de Gerstner do WaterSystemV5 (arquivo do dono do jogo, feito por FlameEmber06): cada ponto da água anda em roda, então a crista
-- fica estreita e o vale largo, como no mar de verdade. A água toda subiu a altura de uma onda: o vale fica na linha d'água, e a água do Terrain,
-- que está logo embaixo, nunca aparece.

local Modules = script.Parent
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))

local SeaWaves = {}

-- Height = do vale à crista; X e Z = direção já multiplicada pelo número de onda; PushX e PushZ = quanto a água anda para os lados
export type Wave = { Length: number, Height: number, X: number, Z: number, Speed: number, PushX: number, PushZ: number }

-- AJUSTE AQUI: os mesmos números do arquivo (Settings > Waves). X e Z = para onde a onda vai, Length = comprimento, Steep = quanto ela é em pé
local SETTINGS = {
	{ X = 0.6, Z = 0.05, Length = 24, Steep = 0.6 },
	{ X = 0.2, Z = 0.4, Length = 28, Steep = 0.4 },
	{ X = 0.15, Z = 0.1, Length = 35, Steep = 0.35 },
}
SeaWaves.Gravity = 9.8 -- maior = ondas mais rápidas
SeaWaves.CalmNear = 190 -- até esta distância da costa a água é calma (cais e praias)
SeaWaves.CalmFar = 380 -- daqui para fora as ondas têm o tamanho todo
SeaWaves.On = false -- o OceanClient liga quando o mar 3D está na tela

SeaWaves.List = {} :: { Wave }
SeaWaves.Max = 0
for _, s in ipairs(SETTINGS) do
	local k = 2 * math.pi / s.Length
	local tall = s.Steep / k
	-- a direção do arquivo não tem tamanho 1: na água as cristas ficam mais longe uma da outra do que o Length
	local apart = s.Length / math.sqrt(s.X * s.X + s.Z * s.Z)
	table.insert(SeaWaves.List, { Length = apart, Height = tall * 2, X = s.X * k, Z = s.Z * k, Speed = math.sqrt(SeaWaves.Gravity * k), PushX = s.X * tall, PushZ = s.Z * tall })
	SeaWaves.Max += tall * 2
end

local zones = SeaTerrain.Zones

-- força das ondas neste ponto: 0 perto da costa, 1 em mar aberto. `near`: só estas zonas (para contas em massa)
function SeaWaves.strength(x: number, z: number, near: { SeaTerrain.Zone }?): number
	local result = 1
	for _, zone in ipairs(near or zones) do
		local away = SeaTerrain.beyond(zone, x, z)
		if away < SeaWaves.CalmFar then
			local t = math.clamp((away - SeaWaves.CalmNear) / (SeaWaves.CalmFar - SeaWaves.CalmNear), 0, 1)
			result *= t * t * (3 - 2 * t)
		end
	end
	return result
end

function SeaWaves.zonesNear(x: number, z: number, reach: number): { SeaTerrain.Zone }
	local list = {}
	for _, zone in ipairs(zones) do
		local far = zone.Radius + SeaWaves.CalmFar + reach
		if math.abs(x - zone.Center.X) < far and math.abs(z - zone.Center.Z) < far then
			table.insert(list, zone)
		end
	end
	return list
end

-- MARÉ DO TEMPO: o servidor escreve em Workspace a força do mar (WaveFrom, WaveTo) e a hora da mudança (WaveAt).
-- Todos fazem a mesma conta, então a tempestade cresce igual para todo mundo.
SeaWaves.ChangeTime = 25 -- segundos de um tempo para o outro
function SeaWaves.power(now: number): number
	local from, to, since = workspace:GetAttribute("WaveFrom"), workspace:GetAttribute("WaveTo"), workspace:GetAttribute("WaveAt")
	if type(from) ~= "number" or type(to) ~= "number" or type(since) ~= "number" then
		return 1
	end
	local t = math.clamp((now - since) / SeaWaves.ChangeTime, 0, 1)
	return from + (to - from) * t * t * (3 - 2 * t)
end

SeaWaves.Rise = 0.35 -- o mar 3D fica este tanto acima da água do Terrain, para uma nunca aparecer no meio da outra

-- O MAR DESENHADO: o OceanClient conta aqui como a malha está na tela (onde está o centro, quanto cada onda aparece em cada
-- distância). Assim barcos e bichos ficam exatamente na água que se vê, e não numa onda invisível.
export type Screen = { X: number, Z: number, Reach: number, Step: number, Count: number, Fade: { { number } }, Edge: { number } }
SeaWaves.Screen = nil :: Screen?
-- água calma em volta de quem está nadando (vale para a malha, os barcos e os bichos)
SeaWaves.Calm = { X = 0, Z = 0, Amount = 0 }
function SeaWaves.calmAt(x: number, z: number): number
	local calm = SeaWaves.Calm
	if calm.Amount <= 0 then
		return 1
	end
	local dx, dz = x - calm.X, z - calm.Z
	return 1 - calm.Amount * math.clamp(1.35 - math.sqrt(dx * dx + dz * dz) / 110, 0, 1)
end
-- corpos que cortam a superfície: a malha abre espaço para eles (escrito pelo SeaContact)
export type Body = { X: number, Z: number, LookX: number, LookZ: number, Length: number, Width: number, Depth: number, Bow: number }
SeaWaves.Bodies = {} :: { [any]: Body }

-- a água que está em (x, z) agora saiu de outro lugar, porque os pontos também andam para os lados: procura de onde ela veio
local seen: { number } = table.create(#SeaWaves.List, 1)
local function solve(x: number, z: number, now: number, power: number): number
	local px, pz, h = x, z, 0
	for turn = 1, 5 do
		local ox, oz = 0, 0
		h = 0
		for n, w in ipairs(SeaWaves.List) do
			local a = w.X * px + w.Z * pz - w.Speed * now
			local side = math.cos(a) * seen[n] * power
			h += w.Height * 0.5 * (1 + math.sin(a)) * seen[n]
			ox += w.PushX * side
			oz += w.PushZ * side
		end
		if turn == 5 or math.abs(x - ox - px) + math.abs(z - oz - pz) < 0.06 then
			break
		end
		px, pz = x - ox, z - oz
	end
	return h * power
end

local function onScreen(s: Screen, x: number, z: number, now: number): number
	local u, v = (x - s.X + s.Reach) / s.Step + 1, (z - s.Z + s.Reach) / s.Step + 1
	if u < 1 or v < 1 or u >= s.Count or v >= s.Count then
		return SeaWaves.Rise -- depois do fim da malha o mar é liso
	end
	local i, j = u // 1, v // 1
	local a, b = u - i, v - j
	for n in ipairs(SeaWaves.List) do
		local fade = s.Fade[n]
		seen[n] = (fade[i] + (fade[i + 1] - fade[i]) * a) * (fade[j] + (fade[j + 1] - fade[j]) * b)
	end
	local edge = s.Edge
	local power = math.max(SeaWaves.strength(x, z) * SeaWaves.power(now), 0.05)
	return SeaWaves.Rise + solve(x, z, now, power * (edge[i] + (edge[i + 1] - edge[i]) * a) * (edge[j] + (edge[j + 1] - edge[j]) * b) * SeaWaves.calmAt(x, z))
end

-- altura da superfície acima da linha d'água (nunca menor que 0)
function SeaWaves.height(x: number, z: number, now: number): number
	local screen = SeaWaves.Screen
	if screen then
		return onScreen(screen, x, z, now)
	end
	local strength = SeaWaves.strength(x, z)
	if strength <= 0 then
		return 0
	end
	for n in ipairs(seen) do
		seen[n] = 1
	end
	return SeaWaves.Rise * math.min(1, strength * 8) + solve(x, z, now, strength * SeaWaves.power(now))
end

-- como um casco assenta na onda: altura da água, inclinação da proa e tombo (radianos)
function SeaWaves.float(p: Vector3, look: Vector3, length: number, width: number, now: number): (number, number, number)
	local fx, fz = look.X * length / 2, look.Z * length / 2
	local rx, rz = -look.Z * width / 2, look.X * width / 2
	local bow, stern = SeaWaves.height(p.X + fx, p.Z + fz, now), SeaWaves.height(p.X - fx, p.Z - fz, now)
	local right, left = SeaWaves.height(p.X + rx, p.Z + rz, now), SeaWaves.height(p.X - rx, p.Z - rz, now)
	local middle = SeaWaves.height(p.X, p.Z, now)
	return math.max(middle, (bow + stern) / 2), math.atan2(bow - stern, length), math.atan2(right - left, width)
end

return SeaWaves
