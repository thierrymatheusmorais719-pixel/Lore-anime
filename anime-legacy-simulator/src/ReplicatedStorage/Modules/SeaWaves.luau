--!strict
-- SeaWaves (ModuleScript) — ReplicatedStorage > Modules > SeaWaves
-- A conta das ondas. Usa o relógio do servidor, então todos os jogadores veem a mesma onda no mesmo lugar.
-- Cada onda é um seno ao quadrado: vale largo e crista fina, como no mar de verdade. O vale fica na linha d'água.

local Modules = script.Parent
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))

local SeaWaves = {}

export type Wave = { Length: number, Height: number, X: number, Z: number, Speed: number }

-- AJUSTE AQUI: Length = distância entre as cristas, Height = altura da crista, Angle = para onde a onda vai (graus)
local SETTINGS = {
	{ Length = 205, Height = 5.2, Angle = 18 },
	{ Length = 127, Height = 3.1, Angle = -34 },
	{ Length = 79, Height = 1.7, Angle = 58 },
	{ Length = 49, Height = 0.8, Angle = -8 },
	{ Length = 31, Height = 0.35, Angle = 36 },
}
SeaWaves.Gravity = 62 -- maior = ondas mais rápidas
SeaWaves.CalmNear = 190 -- até esta distância da costa a água é calma (cais e praias)
SeaWaves.CalmFar = 520 -- daqui para fora as ondas têm o tamanho todo
SeaWaves.On = false -- o OceanClient liga quando o mar 3D está na tela

SeaWaves.List = {} :: { Wave }
SeaWaves.Max = 0
for _, s in ipairs(SETTINGS) do
	local k = 2 * math.pi / s.Length
	local a = math.rad(s.Angle)
	-- X e Z já vêm multiplicados pelo número de onda; a velocidade segue a regra da água funda (onda longa anda mais)
	table.insert(SeaWaves.List, { Length = s.Length, Height = s.Height, X = math.cos(a) * k, Z = math.sin(a) * k, Speed = math.sqrt(SeaWaves.Gravity * k) })
	SeaWaves.Max += s.Height
end

local zones = SeaTerrain.Zones

-- força das ondas neste ponto: 0 perto da costa, 1 em mar aberto. `near`: só estas zonas (para contas em massa)
function SeaWaves.strength(x: number, z: number, near: { SeaTerrain.Zone }?): number
	local result = 1
	for _, zone in ipairs(near or zones) do
		local dx, dz = x - zone.Center.X, z - zone.Center.Z
		local reach = zone.Radius + SeaWaves.CalmFar
		local d2 = dx * dx + dz * dz
		if d2 < reach * reach then
			local t = math.clamp((math.sqrt(d2) - zone.Radius - SeaWaves.CalmNear) / (SeaWaves.CalmFar - SeaWaves.CalmNear), 0, 1)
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

-- altura da superfície acima da linha d'água (nunca menor que 0)
function SeaWaves.height(x: number, z: number, now: number): number
	local strength = SeaWaves.strength(x, z)
	if strength <= 0 then
		return 0
	end
	local power = strength * SeaWaves.power(now)
	local h = 0
	for _, w in ipairs(SeaWaves.List) do
		local s = 0.5 + 0.5 * math.sin(w.X * x + w.Z * z - w.Speed * now)
		h += w.Height * s * s
	end
	return SeaWaves.Rise * math.min(1, strength * 8) + h * power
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
