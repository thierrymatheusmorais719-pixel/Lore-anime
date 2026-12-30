--!strict
-- Curvas (ModuleScript) — ReplicatedStorage > Vfx > Curvas
-- Contas de movimento sem estado: suavização, Bézier, ruído e o "vai e volta" das fases de um efeito.

local Curvas = {}

-- 0..1 dentro da janela [ini, fim]
function Curvas.janela(t: number, ini: number, fim: number): number
	return math.clamp((t - ini) / math.max(1e-4, fim - ini), 0, 1)
end

function Curvas.sai(x: number): number -- rápido no começo, para macio (impacto, explosão)
	local y = 1 - x
	return 1 - y * y * y
end

function Curvas.entra(x: number): number -- começa devagar e acelera (queda, sucção)
	return x * x * x
end

function Curvas.macio(x: number): number
	return x * x * (3 - 2 * x)
end

function Curvas.mola(x: number): number -- passa do ponto e volta (aparecer com energia)
	local y = x - 1
	return 1 + 2.7 * y * y * y + 1.7 * y * y
end

-- sobe até 1, fica e desce: entra em [a,b], sai em [c,d]
function Curvas.arco(t: number, a: number, b: number, c: number, d: number): number
	return Curvas.macio(Curvas.janela(t, a, b)) * (1 - Curvas.macio(Curvas.janela(t, c, d)))
end

function Curvas.mistura(a: number, b: number, x: number): number
	return a + (b - a) * x
end

function Curvas.bezier2(p0: Vector3, p1: Vector3, p2: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

function Curvas.bezier3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

-- ruído contínuo de -1 a 1 (math.noise pode passar um pouco disso)
function Curvas.ruido(x: number, semente: number): number
	return math.clamp(math.noise(x, semente * 7.13, semente * 3.7) * 2, -1, 1)
end

-- aproxima `atual` de `alvo` igual em qualquer FPS
function Curvas.segue(forca: number, dt: number): number
	return 1 - math.exp(-forca * dt)
end

return Curvas
