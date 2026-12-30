--!strict
-- Malhas (ModuleScript) — ReplicatedStorage > Vfx > Malhas. Só no CLIENTE.
-- Formas 3D desenhadas por conta (sem arquivo e sem enviar nada): cada uma vira UM molde, clonado e reaproveitado.
-- Precisa de "Allow Mesh / Image APIs" ligado (Studio: File > Experience Settings > Security). Sem isso, cada forma
-- vira uma peça simples parecida (ou some, no caso dos aros e cortes); partículas, feixes e luzes continuam funcionando.
--
-- Medidas de cada desenho:
--   aros e cortes ficam deitados (eixo Y), raio 1, com o meio do corte virado para a frente (-Z)
--   lâminas: comprimento 1 para a frente, saindo da origem · estacas, penas e chifres: altura 1 para cima, saindo da origem

local AssetService = game:GetService("AssetService")

local Malhas = {}

export type Molde = { parte: BasePart, tamanho: Vector3, centro: Vector3, malha: boolean, some: boolean }
type Rede = { pontos: { Vector3 }, faces: { { number } }, liso: boolean }

local moldes: { [string]: Molde } = {}
local guardadas: { [string]: { BasePart } } = {}
local estado = "vazio"

---------------------------------------------------------------------------------------------------
-- ferramentas de desenho
---------------------------------------------------------------------------------------------------
local PI = math.pi
local function rede(liso: boolean): Rede
	return { pontos = {}, faces = {}, liso = liso }
end
local function ponto(r: Rede, x: number, y: number, z: number): number
	table.insert(r.pontos, Vector3.new(x, y, z))
	return #r.pontos
end
local function tri(r: Rede, a: number, b: number, c: number)
	table.insert(r.faces, { a, b, c })
end
local function quad(r: Rede, a: number, b: number, c: number, d: number)
	tri(r, a, b, c)
	tri(r, a, c, d)
end
-- número "sorteado" sempre igual para o mesmo i
local function sorte(i: number): number
	return (math.sin(i * 127.1 + 311.7) * 43758.5453) % 1
end

-- tubo que segue uma curva: `raio(u)` engorda ou afina; `lados` = quantas faces em volta
local function tubo(r: Rede, curva: (number) -> Vector3, raio: (number) -> number, passos: number, lados: number, fechado: boolean, achatado: number?)
	local base = #r.pontos
	local antes = Vector3.yAxis
	for i = 0, passos - (if fechado then 1 else 0) do
		local u = i / passos
		local p = curva(u)
		local dir = (curva((u + 0.002) % 1.0001) - curva(math.max(0, u - 0.002))).Unit
		if u + 0.002 > 1 then
			dir = (p - curva(u - 0.004)).Unit
		end
		if math.abs(dir:Dot(antes)) > 0.98 then
			antes = if math.abs(dir.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
		end
		local lado = dir:Cross(antes).Unit
		local cima = lado:Cross(dir).Unit
		antes = cima -- cada anel herda a direção do anterior: o tubo não torce nem emenda torto
		for k = 0, lados - 1 do
			local a = k / lados * 2 * PI
			local q = p + (lado * math.cos(a) + cima * math.sin(a) * (achatado or 1)) * raio(u)
			ponto(r, q.X, q.Y, q.Z)
		end
	end
	local aneis = if fechado then passos else passos + 1
	for i = 0, (if fechado then passos else passos) - 1 do
		local a, b = base + i * lados, base + ((i + 1) % aneis) * lados
		for k = 0, lados - 1 do
			local n = (k + 1) % lados
			quad(r, a + k + 1, a + n + 1, b + n + 1, b + k + 1)
		end
	end
	if not fechado then
		for _, ponta in { 0, passos } do
			local meio = curva(ponta / passos)
			local c = ponto(r, meio.X, meio.Y, meio.Z)
			for k = 0, lados - 1 do
				local a, b = base + ponta * lados + k + 1, base + ponta * lados + (k + 1) % lados + 1
				if ponta == 0 then
					tri(r, c, b, a)
				else
					tri(r, c, a, b)
				end
			end
		end
	end
end

-- contorno (visto de frente, no plano XY) com espessura e miolo estufado; o contorno precisa "enxergar" o centro (0,0)
local function placa(r: Rede, contorno: { Vector2 }, fundo: number, estufa: number)
	local n = #contorno
	local base = #r.pontos
	for _, p in contorno do
		ponto(r, p.X, p.Y, 0)
	end
	for _, s in { 1, -1 } do
		for _, p in contorno do
			ponto(r, p.X * 0.82, p.Y * 0.82, s * fundo)
		end
	end
	local frente, costas = ponto(r, 0, 0, fundo + estufa), ponto(r, 0, 0, -fundo - estufa)
	for i = 0, n - 1 do
		local a, b = base + i + 1, base + (i + 1) % n + 1
		quad(r, a, b, b + n, a + n)
		quad(r, b, a, a + 2 * n, b + 2 * n)
		tri(r, a + n, b + n, frente)
		tri(r, b + 2 * n, a + 2 * n, costas)
	end
end

-- faixa entre duas bordas, com espessura no eixo Y: base dos cortes e das ondas
local function faixa(r: Rede, fora: (number) -> Vector3, dentro: (number) -> Vector3, grosso: number, passos: number)
	local base = #r.pontos
	for i = 0, passos do
		local u = i / passos
		local a, b = fora(u), dentro(u)
		local m = (a + b) / 2
		local g = grosso * math.min(1, (a - b).Magnitude * 8)
		ponto(r, a.X, a.Y, a.Z)
		ponto(r, m.X, m.Y + g, m.Z)
		ponto(r, b.X, b.Y, b.Z)
		ponto(r, m.X, m.Y - g, m.Z)
	end
	for i = 0, passos - 1 do
		for k = 0, 3 do
			local a, b = base + i * 4 + k + 1, base + i * 4 + (k + 1) % 4 + 1
			quad(r, b, a, a + 4, b + 4)
		end
	end
end

-- um quadro de corte de espada: arco de `ini` a `fim` graus, largura `gordo`, `rasgo` = dentes no lado de dentro
local function corte(r: Rede, ini: number, fim: number, gordo: number, rasgo: number)
	local passos = math.max(6, math.floor(math.abs(fim - ini) / 7))
	local function em(u: number, raio: number): Vector3
		local a = math.rad(ini + (fim - ini) * u)
		return Vector3.new(math.sin(a) * raio, 0, -math.cos(a) * raio)
	end
	faixa(r, function(u)
		return em(u, 1)
	end, function(u)
		local w = gordo * (math.sin(PI * u ^ 1.5) ^ 0.8) -- mais gordo perto da ponta que avança
		local dente = if rasgo > 0 then rasgo * sorte(math.floor(u * passos) * 3 + ini) else 0
		return em(u, 1 - math.max(0.002, w * (1 - dente)))
	end, 0.025, passos)
end

-- estouro de pontas, de frente (plano XY): `vazio` abre o meio
local function estouro(r: Rede, pontas: number, vazio: number, comprido: number, semente: number)
	for i = 0, pontas - 1 do
		local a = (i + sorte(semente + i) * 0.7) / pontas * 2 * PI
		local longe = comprido * (0.45 + 0.55 * sorte(semente + i * 7 + 3))
		local meia = 0.55 / pontas * PI * (0.35 + vazio)
		local d, l = Vector3.new(math.cos(a), math.sin(a), 0), Vector3.new(-math.sin(a), math.cos(a), 0)
		local p0, p1 = d * vazio * 0.8, d * longe
		local m = d * (vazio + (longe - vazio) * 0.22)
		local q0, q1 = m + l * meia, m - l * meia
		local n = #r.pontos
		for _, q in { p0, q0, p1, q1 } do
			ponto(r, q.X, q.Y, 0.012)
		end
		for _, q in { p0, q0, p1, q1 } do
			ponto(r, q.X, q.Y, -0.012)
		end
		quad(r, n + 1, n + 4, n + 3, n + 2)
		quad(r, n + 5, n + 6, n + 7, n + 8)
	end
end

-- coluna de anéis tortos com ponta: pedra e vidro
local function lascado(r: Rede, lados: number, niveis: { { number } }, semente: number)
	local base = #r.pontos
	for i, nv in niveis do -- { altura, raio, desvioX, desvioZ }
		for k = 0, lados - 1 do
			local a = (k + sorte(semente + i * 13 + k) * 0.5) / lados * 2 * PI
			local raio = nv[2] * (0.78 + 0.44 * sorte(semente + i * 5 + k * 3))
			ponto(r, nv[3] + math.cos(a) * raio, nv[1] + (sorte(semente + k * 9 + i) - 0.5) * 0.1 * nv[2], nv[4] + math.sin(a) * raio)
		end
	end
	for i = 0, #niveis - 2 do
		for k = 0, lados - 1 do
			local a, b = base + i * lados + k + 1, base + i * lados + (k + 1) % lados + 1
			quad(r, b, a, a + lados, b + lados)
		end
	end
	local topo, chao = niveis[#niveis], niveis[1]
	local t = ponto(r, topo[3] * 1.05, topo[1] + topo[2] * 1.2, topo[4] * 1.05)
	local c = ponto(r, chao[3], chao[1] - chao[2] * 0.3, chao[4])
	for k = 0, lados - 1 do
		local n = (k + 1) % lados
		tri(r, base + (#niveis - 1) * lados + n + 1, base + (#niveis - 1) * lados + k + 1, t)
		tri(r, base + k + 1, base + n + 1, c)
	end
end

-- as 20 faces do icosaedro: cada uma é um CFrame com o Y saindo do centro (todas as telhas são iguais)
local FI = (1 + math.sqrt(5)) / 2
local CANTOS = {
	Vector3.new(-1, FI, 0), Vector3.new(1, FI, 0), Vector3.new(-1, -FI, 0), Vector3.new(1, -FI, 0), Vector3.new(0, -1, FI), Vector3.new(0, 1, FI),
	Vector3.new(0, -1, -FI), Vector3.new(0, 1, -FI), Vector3.new(FI, 0, -1), Vector3.new(FI, 0, 1), Vector3.new(-FI, 0, -1), Vector3.new(-FI, 0, 1),
}
local FACES = {
	{ 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 }, { 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 },
	{ 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 }, { 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 },
}
Malhas.Telhas = {} :: { CFrame }
for _, f in FACES do
	local a, b, c = CANTOS[f[1]].Unit, CANTOS[f[2]].Unit, CANTOS[f[3]].Unit
	local cima = (a + b + c).Unit
	local lado = (a - cima * a:Dot(cima)).Unit
	table.insert(Malhas.Telhas, CFrame.fromMatrix(Vector3.zero, lado, cima))
end

---------------------------------------------------------------------------------------------------
-- o catálogo: nome -> { desenho, peça de reserva }
---------------------------------------------------------------------------------------------------
type Desenho = { faz: () -> Rede, reserva: string }
local Catalogo: { [string]: Desenho } = {}
local function desenho(nome: string, reserva: string, liso: boolean, faz: (Rede) -> ())
	Catalogo[nome] = { reserva = reserva, faz = function()
		local r = rede(liso)
		faz(r)
		return r
	end }
end

local function volta(u: number): Vector3
	return Vector3.new(math.cos(u * 2 * PI), 0, math.sin(u * 2 * PI))
end
for nome, fino in { AroFino = 0.012, Aro = 0.035, Rosquinha = 0.42 } :: { [string]: number } do
	desenho(nome, if nome == "Rosquinha" then "Ball" else "Nada", true, function(r)
		local raio = if nome == "Rosquinha" then 0.62 else 1
		tubo(r, function(u)
			return volta(u) * raio
		end, function()
			return if nome == "Rosquinha" then 0.36 else fino
		end, if nome == "Rosquinha" then 20 else 56, if nome == "Rosquinha" then 10 else 5, true)
	end)
end
desenho("Cobertura", "Nada", true, function(r) -- calda que escorre por cima da rosquinha
	local base = #r.pontos
	local N, M = 24, 5
	for i = 0, N - 1 do
		local a = i / N * 2 * PI
		local pinga = 0.12 * math.sin(a * 5) + 0.06 * math.sin(a * 3 + 1)
		for k = 0, M do
			local b = (k / M - 0.5) * 2 * (1.5 + pinga) -- cobre o topo
			local q = 0.62 + math.sin(b) * 0.4
			ponto(r, math.cos(a) * q, math.cos(b) * 0.4, math.sin(a) * q)
		end
	end
	for i = 0, N - 1 do
		for k = 0, M - 1 do
			local a, b = base + i * (M + 1) + k + 1, base + (i + 1) % N * (M + 1) + k + 1
			quad(r, a, a + 1, b + 1, b)
		end
	end
end)
desenho("AroMarcado", "Nada", false, function(r) -- aro de instrumento antigo, com marcas a cada 10 graus
	local N = 72
	faixa(r, function(u)
		return volta(u) * 1
	end, function(u)
		return volta(u) * 0.965
	end, 0.012, N)
	for i = 0, 35 do
		local a = i / 36 * 2 * PI
		local longo = if i % 9 == 0 then 0.16 elseif i % 3 == 0 then 0.09 else 0.045
		local d, l = Vector3.new(math.cos(a), 0, math.sin(a)), Vector3.new(-math.sin(a), 0, math.cos(a)) * (if i % 9 == 0 then 0.016 else 0.008)
		local n = #r.pontos
		for _, y in { 0.01, -0.01 } do
			for _, q in { d * 0.97 + l, d * (0.97 - longo) + l * 0.3, d * (0.97 - longo) - l * 0.3, d * 0.97 - l } do
				ponto(r, q.X, y, q.Z)
			end
		end
		quad(r, n + 1, n + 2, n + 3, n + 4)
		quad(r, n + 8, n + 7, n + 6, n + 5)
		for k = 0, 3 do
			local m = (k + 1) % 4
			quad(r, n + m + 1, n + k + 1, n + k + 5, n + m + 5)
		end
	end
end)
desenho("Arco", "Nada", true, function(r) -- meio aro em pé (arco-íris)
	tubo(r, function(u)
		return Vector3.new(math.cos(u * PI), math.sin(u * PI), 0)
	end, function()
		return 0.062
	end, 24, 8, false)
end)
desenho("Flor", "Nada", false, function(r) -- poça de borda ondulada
	local N = 60
	local base = #r.pontos
	for i = 0, N - 1 do
		local a = i / N * 2 * PI
		local q = 0.9 + 0.1 * math.sin(a * 6) + 0.03 * math.sin(a * 11)
		ponto(r, math.cos(a) * q, 0, math.sin(a) * q)
		ponto(r, math.cos(a) * q * 0.93, 0.05, math.sin(a) * q * 0.93)
	end
	local c = ponto(r, 0, 0.055, 0)
	for i = 0, N - 1 do
		local a, b = base + i * 2 + 1, base + (i + 1) % N * 2 + 1
		quad(r, b, a, a + 1, b + 1)
		tri(r, a + 1, c, b + 1)
	end
end)
for i, c in { { -105, -35, 0.16, 0 }, { -105, 55, 0.3, 0 }, { -98, 112, 0.36, 0 }, { -58, 118, 0.24, 0.55 }, { 0, 120, 0.13, 0.85 }, { 58, 121, 0.06, 0.9 } } do
	desenho("Corte" .. i, "Nada", false, function(r)
		corte(r, c[1], c[2], c[3], c[4])
	end)
end
desenho("Estouro1", "Nada", false, function(r)
	estouro(r, 11, 0, 0.75, 1)
end)
desenho("Estouro2", "Nada", false, function(r)
	estouro(r, 11, 0.2, 1, 1)
end)
desenho("Estouro3", "Nada", false, function(r)
	estouro(r, 11, 0.55, 1.05, 1)
end)
desenho("Onda", "Nada", false, function(r) -- crista de choque: anel com a borda levantada e quebrada
	local N = 60
	faixa(r, function(u)
		local s = sorte(math.floor(u * N) % N)
		local p = volta(u) * (1 + 0.05 * s)
		return Vector3.new(p.X, 0.12 + 0.2 * s, p.Z)
	end, function(u)
		return volta(u) * 0.9
	end, 0.02, N)
end)
desenho("Estaca1", "Wedge", false, function(r)
	lascado(r, 5, { { 0, 0.2, 0, 0 }, { 0.3, 0.19, 0.02, 0.01 }, { 0.62, 0.12, 0.06, 0.02 }, { 0.86, 0.05, 0.1, 0.02 } }, 3)
end)
desenho("Estaca2", "Wedge", false, function(r)
	lascado(r, 6, { { 0, 0.17, 0, 0 }, { 0.42, 0.2, -0.02, 0 }, { 0.78, 0.1, -0.05, 0.03 } }, 11)
	lascado(r, 5, { { 0, 0.12, 0.17, 0.05 }, { 0.26, 0.1, 0.22, 0.06 }, { 0.42, 0.04, 0.27, 0.07 } }, 17)
end)
desenho("Lasca", "Wedge", false, function(r)
	lascado(r, 4, { { -0.35, 0.16, 0, 0 }, { 0, 0.26, 0.03, 0 }, { 0.3, 0.12, 0.05, 0.03 } }, 5)
end)
desenho("Rocha", "Block", false, function(r)
	lascado(r, 7, { { -0.34, 0.3, 0, 0 }, { -0.1, 0.5, 0, 0 }, { 0.2, 0.42, 0.03, 0 }, { 0.36, 0.2, 0, 0.02 } }, 8)
end)
desenho("Telha", "Wedge", true, function(r) -- 1/20 de uma esfera de raio 1; o centro da esfera é a origem
	local a, b, c = CANTOS[1].Unit, CANTOS[12].Unit, CANTOS[6].Unit
	local volteia = Malhas.Telhas[1]:Inverse()
	local meio = (a + b + c).Unit
	local N = 5
	for _, raio in { 1.02, 0.95 } do
		for i = 0, N do
			for j = 0, N - i do
				local p = (a * (N - i - j) + b * i + c * j) / N
				p = (meio * meio:Dot(p) + (p - meio * meio:Dot(p)) * 0.93).Unit * raio -- 0,93 deixa a fresta por onde a luz escapa
				p = volteia * p
				ponto(r, p.X, p.Y, p.Z)
			end
		end
	end
	local por = (N + 1) * (N + 2) // 2
	local function id(i: number, j: number): number
		return i * (N + 1) - i * (i - 1) // 2 + j + 1
	end
	for i = 0, N - 1 do
		for j = 0, N - i - 1 do
			local p, q, s = id(i, j), id(i + 1, j), id(i, j + 1)
			tri(r, p, q, s)
			tri(r, q + por, p + por, s + por)
			if j < N - i - 1 then
				local w = id(i + 1, j + 1)
				tri(r, q, w, s)
				tri(r, w + por, q + por, s + por)
			end
		end
	end
	for k = 0, N - 1 do
		for _, e in { { id(k, 0), id(k + 1, 0) }, { id(N - k, k), id(N - k - 1, k + 1) }, { id(0, N - k), id(0, N - k - 1) } } do
			quad(r, e[2], e[1], e[1] + por, e[2] + por)
		end
	end
end)
desenho("Lamina", "Block", false, function(r) -- lâmina reta de dois gumes, comprimento 1
	local base = #r.pontos
	local niveis = { { 0, 0.05 }, { 0.08, 0.062 }, { 0.5, 0.055 }, { 0.84, 0.047 } }
	for _, n in niveis do
		ponto(r, n[2], 0, -n[1])
		ponto(r, 0, 0.014, -n[1])
		ponto(r, -n[2], 0, -n[1])
		ponto(r, 0, -0.014, -n[1])
	end
	local t = ponto(r, 0, 0, -1)
	for i = 0, #niveis - 1 do
		for k = 0, 3 do
			local a, b = base + i * 4 + k + 1, base + i * 4 + (k + 1) % 4 + 1
			if i < #niveis - 1 then
				quad(r, a, b, b + 4, a + 4)
			else
				tri(r, a, b, t)
			end
		end
	end
	quad(r, base + 4, base + 3, base + 2, base + 1)
end)
desenho("LaminaTorta", "Block", false, function(r) -- lâmina serrilhada e curva (a de demônio)
	local N = 9
	faixa(r, function(u)
		local x = 0.1 * math.sin(u * PI) * 0.9
		return Vector3.new(x + 0.075 * (1 - u) + (if math.floor(u * N) % 2 == 1 then 0.035 else 0), 0, -u)
	end, function(u)
		return Vector3.new(0.1 * math.sin(u * PI) - 0.055 * (1 - u) - 0.002, 0, -u)
	end, 0.02, N)
end)
desenho("Punho", "Block", false, function(r) -- guarda e cabo, atrás da origem
	tubo(r, function(u)
		return Vector3.new((u - 0.5) * 0.26, 0, 0.02 * math.cos((u - 0.5) * PI))
	end, function(u)
		return 0.018 + 0.012 * math.abs(u - 0.5) * 2
	end, 6, 5, false)
	tubo(r, function(u)
		return Vector3.new(0, 0, 0.01 + u * 0.2)
	end, function(u)
		return if u > 0.85 then 0.03 else 0.018
	end, 6, 5, false)
end)
desenho("Pena", "Wedge", false, function(r) -- pena de luz: altura 1, curva para +X, com nervura
	local N = 12
	local base = #r.pontos
	for i = 0, N do
		local u = i / N
		local x = 0.2 * u * u
		local w = 0.085 * (math.sin(PI * math.min(1, u * 0.94 + 0.06)) ^ 0.7)
		local dente = if i % 3 == 2 then 0.75 else 1
		ponto(r, x + w * 1.25 * dente, u, 0)
		ponto(r, x, u, 0.014 * (1 - u))
		ponto(r, x - w * 0.7, u, 0)
		ponto(r, x, u, -0.014 * (1 - u) - 0.001)
	end
	for i = 0, N - 1 do
		for k = 0, 3 do
			local a, b = base + i * 4 + k + 1, base + i * 4 + (k + 1) % 4 + 1
			quad(r, a, b, b + 4, a + 4)
		end
	end
end)
desenho("Lingua", "Wedge", false, function(r) -- língua de fogo ou de água: altura 1, base larga, ponta que se dobra para +X
	local N = 10
	local base = #r.pontos
	for i = 0, N do
		local u = i / N
		local x = 0.34 * u ^ 2.4 - 0.07 * math.sin(u * PI)
		local w = 0.17 * (1 - u) ^ 0.75 * (0.72 + 0.55 * math.sin(math.min(1, u * 1.5) * PI))
		ponto(r, x + w, u, 0)
		ponto(r, x, u, w * 0.45)
		ponto(r, x - w * 0.8 - 0.001, u, 0)
		ponto(r, x, u, -w * 0.45 - 0.001)
	end
	for i = 0, N - 1 do
		for k = 0, 3 do
			local a, b = base + i * 4 + k + 1, base + i * 4 + (k + 1) % 4 + 1
			quad(r, a, b, b + 4, a + 4)
		end
	end
end)
desenho("Chifre", "Wedge", true, function(r)
	tubo(r, function(u)
		local a = u * 1.9
		return Vector3.new(math.sin(a) * 0.42, u * 0.62 + 0.38 * u * u, -0.18 * math.sin(a))
	end, function(u)
		return 0.13 * (1 - u) ^ 0.8 + 0.004
	end, 12, 7, false)
end)
desenho("Fita", "Nada", true, function(r) -- fita que sobe em espiral: raio 1, altura 1, duas voltas
	tubo(r, function(u)
		local a = u * 4 * PI
		return Vector3.new(math.cos(a), u, math.sin(a))
	end, function(u)
		return 0.05 * math.sin(PI * u) + 0.003
	end, 48, 5, false, 0.35)
end)
desenho("EstrelaFofa", "Ball", true, function(r)
	local c = {}
	for i = 0, 19 do
		local a = i / 20 * 2 * PI + PI / 2
		local k = math.abs(((i / 2) % 2) - 1) -- 1 na ponta, 0 no vale
		table.insert(c, Vector2.new(math.cos(a), math.sin(a)) * (0.52 + 0.48 * k ^ 1.3))
	end
	placa(r, c, 0.2, 0.16)
end)
desenho("Coracao", "Ball", true, function(r)
	local c = {}
	for i = 0, 27 do
		local t = i / 28 * 2 * PI
		table.insert(c, Vector2.new(16 * math.sin(t) ^ 3, 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17)
	end
	local v = table.create(#c) :: { Vector2 } -- sentido anti-horário, como os outros
	for i = #c, 1, -1 do
		table.insert(v, c[i])
	end
	placa(r, v, 0.22, 0.14)
end)
desenho("RaioFofo", "Block", false, function(r)
	placa(r, { Vector2.new(0.58, 0.16), Vector2.new(0.12, 0.16), Vector2.new(0.46, 0.95), Vector2.new(-0.08, 0.95), Vector2.new(-0.56, -0.14), Vector2.new(-0.1, -0.14), Vector2.new(-0.24, -1.05) }, 0.16, 0.05)
end)
desenho("Geleca", "Ball", true, function(r) -- gota de geleia: base larga, topinho
	local N, M = 18, 9
	local base = #r.pontos
	for j = 0, M - 1 do
		local v = j / M
		local y, q = 0, 0
		if v < 0.2 then
			y, q = -0.7, v / 0.2 * 0.72
		else
			local w = (v - 0.2) / 0.8
			y = -0.62 + 1.45 * w
			q = 0.86 * math.cos(w * PI / 2) ^ 0.75 * (1 + 0.1 * math.sin(w * PI))
		end
		for i = 0, N - 1 do
			local a = i / N * 2 * PI
			local onda = if j < 4 then 1 + 0.05 * math.sin(a * 6) else 1
			ponto(r, math.cos(a) * math.max(q, 0.01) * onda, y, math.sin(a) * math.max(q, 0.01) * onda)
		end
	end
	local t = ponto(r, 0.04, 0.95, 0)
	for j = 0, M - 1 do
		for i = 0, N - 1 do
			local a, b = base + j * N + i + 1, base + j * N + (i + 1) % N + 1
			if j < M - 1 then
				quad(r, b, a, a + N, b + N)
			else
				tri(r, b, a, t)
			end
		end
	end
end)

---------------------------------------------------------------------------------------------------
-- do desenho à peça
---------------------------------------------------------------------------------------------------
local function acabamento(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Massless, p.Material = true, Enum.Material.SmoothPlastic
end

-- "Nada": um aro não tem peça simples parecida; é melhor sumir (campo `some`) do que mostrar um disco tampando tudo
local function reserva(forma: string): Part
	local p = Instance.new("Part")
	p.Shape = if forma == "Ball" then Enum.PartType.Ball elseif forma == "Cylinder" then Enum.PartType.Cylinder elseif forma == "Wedge" then Enum.PartType.Wedge else Enum.PartType.Block
	return p
end

local function constroi(nome: string, d: Desenho): Molde
	local r = d.faz()
	local menor, maior = r.pontos[1], r.pontos[1]
	for _, p in r.pontos do
		menor, maior = menor:Min(p), maior:Max(p)
	end
	local tamanho, centro = (maior - menor):Max(Vector3.one * 0.01), (maior + menor) / 2
	local ok, parte = pcall(function(): BasePart
		local malha = AssetService:CreateEditableMesh()
		if not malha then
			error("sem memória para malhas")
		end
		local ids = table.create(#r.pontos)
		for i, p in r.pontos do
			ids[i] = malha:AddVertex(p - centro)
		end
		for _, f in r.faces do
			local face = malha:AddTriangle(ids[f[1]], ids[f[2]], ids[f[3]])
			if not r.liso then -- quina viva: uma normal própria para cada triângulo
				local n = malha:AddNormal()
				malha:SetFaceNormals(face, { n, n, n })
			end
		end
		-- a forma não muda mais: a cópia "opaca" gasta bem menos memória que a editável
		local conteudo = Content.fromObject(malha)
		local feito, resultado, fixo = pcall(function()
			return AssetService:CreateDataModelContentAsync(conteudo)
		end)
		local congelou = feito and resultado == Enum.CreateContentResult.Success
		local nova = AssetService:CreateMeshPartAsync(if congelou then fixo else conteudo, { CollisionFidelity = Enum.CollisionFidelity.Box })
		if congelou then
			malha:Destroy()
		end
		nova.DoubleSided = true
		return nova
	end)
	if not ok then
		return { parte = reserva(d.reserva), tamanho = tamanho, centro = centro, malha = false, some = d.reserva == "Nada" }
	end
	return { parte = parte, tamanho = tamanho, centro = centro, malha = true, some = false }
end

-- Cria todos os moldes. Chame uma vez ao entrar (demora um pouco e espera o Roblox; use task.spawn).
function Malhas.prepara()
	if estado ~= "vazio" then
		return
	end
	estado = "fazendo"
	for nome, d in Catalogo do
		local m = constroi(nome, d)
		acabamento(m.parte)
		m.parte.Name = nome
		moldes[nome] = m
	end
	for _, forma in { "Ball", "Block", "Cylinder" } do -- formas simples do próprio Roblox, no mesmo catálogo
		local p = reserva(forma)
		acabamento(p)
		p.Name = forma
		moldes[forma] = { parte = p, tamanho = Vector3.one, centro = Vector3.zero, malha = true, some = false }
	end
	estado = "pronto"
end

function Malhas.pronto(): (boolean, number, number) -- pronto?, moldes de malha, moldes de reserva
	local boas, ruins = 0, 0
	for _, m in moldes do
		if m.malha then
			boas += 1
		else
			ruins += 1
		end
	end
	return estado == "pronto", boas, ruins
end

-- Pega uma peça (do estoque, se houver). Quem pega define cor, material, transparência e tamanho.
function Malhas.pega(nome: string): (BasePart, Molde)
	local m = moldes[nome]
	if not m then
		error(`a forma "{nome}" não existe ou Malhas.prepara() ainda não terminou`)
	end
	local fila = guardadas[nome]
	local p = fila and table.remove(fila)
	if not p then
		p = m.parte:Clone()
	end
	return p :: BasePart, m
end

-- Devolve ao estoque. Peça que ganhou filhos (luz, rastro...) é destruída, para nada vazar de um efeito para outro.
function Malhas.devolve(nome: string, p: BasePart)
	local fila = guardadas[nome]
	if not fila then
		fila = {}
		guardadas[nome] = fila
	end
	if #fila >= 48 or #p:GetChildren() > 0 then
		p:Destroy()
	else
		p.Parent = nil
		table.insert(fila, p)
	end
end

function Malhas.estoque(): number
	local n = 0
	for _, fila in guardadas do
		n += #fila
	end
	return n
end

Malhas.Catalogo = Catalogo -- só para testes e fotos
return Malhas
