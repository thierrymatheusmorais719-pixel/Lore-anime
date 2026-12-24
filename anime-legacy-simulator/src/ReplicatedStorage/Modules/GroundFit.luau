--!strict
-- GroundFit (ModuleScript) — ReplicatedStorage > Modules > GroundFit
-- Põe um bicho de quatro patas em cima do chão de verdade: mede a altura embaixo de cada pata, inclina o corpo junto com o
-- morro (para a frente e para o lado) e sobe o bastante para nenhuma pata ficar enterrada. Só mede de novo quando ele anda.

local GroundFit = {}

export type Fit = { cast: boolean, at: Vector3, look: Vector3, age: number, high: { number }, pitch: number, roll: number }
local UP, DOWN = 5, 12 -- studs: procura o chão deste tanto acima até este tanto abaixo do lugar esperado
local SIDES = { { 1, -1 }, { 1, 1 }, { -1, -1 }, { -1, 1 } } -- { frente ou trás, esquerda ou direita }

function GroundFit.new(): Fit
	return { cast = false, at = Vector3.zero, look = -Vector3.zAxis, age = 0, high = { 0, 0, 0, 0 }, pitch = 0, roll = 0 }
end

-- só o terreno: bicho solto não sobe em copa de árvore nem em outro bicho
local terrain = RaycastParams.new()
terrain.FilterType = Enum.RaycastFilterType.Include
terrain.FilterDescendantsInstances = { workspace.Terrain }
terrain.IgnoreWater = true
GroundFit.Terrain = terrain

-- at = onde o meio do corpo deveria tocar o chão; look = para onde olha (na horizontal); long e wide = do meio até as patas.
-- guess(x, z) = altura usada enquanto o terreno ainda não carregou
function GroundFit.step(fit: Fit, at: Vector3, look: Vector3, long: number, wide: number, dt: number, params: RaycastParams, guess: ((number, number) -> number)?): CFrame
	local right = Vector3.new(-look.Z, 0, look.X)
	fit.age += dt
	if not fit.cast or fit.age > 1 or (at - fit.at).Magnitude > 0.15 or look:Dot(fit.look) < 0.998 then
		for i, side in ipairs(SIDES) do
			local paw = at + look * (long * side[1]) + right * (wide * side[2])
			local hit = workspace:Raycast(paw + Vector3.new(0, UP, 0), Vector3.new(0, -UP - DOWN, 0), params)
			fit.high[i] = if hit then hit.Position.Y elseif guess then guess(paw.X, paw.Z) else at.Y
		end
		fit.at, fit.look, fit.age = at, look, 0
	end
	local h = fit.high
	local middle = (h[1] + h[2] + h[3] + h[4]) / 4
	local pitch = math.clamp(math.atan2(h[1] + h[2] - h[3] - h[4], long * 4), -0.6, 0.6)
	local roll = math.clamp(math.atan2(h[2] + h[4] - h[1] - h[3], wide * 4), -0.35, 0.35)
	local k = if fit.cast then 1 - math.exp(-dt * 10) else 1
	fit.cast = true
	fit.pitch += (pitch - fit.pitch) * k
	fit.roll += (roll - fit.roll) * k
	-- com a inclinação que o corpo tem agora, quanto precisa subir para a pata mais enterrada sair do chão
	local rise, side = math.tan(fit.pitch) * long, math.tan(fit.roll) * wide
	local extra = 0
	for i, s in ipairs(SIDES) do
		extra = math.max(extra, h[i] - middle - rise * s[1] - side * s[2])
	end
	local stand = Vector3.new(at.X, middle + extra, at.Z)
	return CFrame.lookAt(stand, stand + look) * CFrame.Angles(fit.pitch, 0, 0) * CFrame.Angles(0, 0, fit.roll)
end

return GroundFit
