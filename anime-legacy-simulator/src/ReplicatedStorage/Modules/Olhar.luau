--!strict
-- Olhar (ModuleScript) — ReplicatedStorage > Modules > Olhar
-- De onde o mundo está sendo visto. Quase sempre é a câmera; na tela inicial a câmera fica no santuário, longe das ilhas, e aqui
-- vale o lugar do personagem. Assim a ilha dele (casas, grama, enfeites) já está pronta quando a pessoa aperta JOGAR.

local Olhar = {}
Olhar.At = nil :: Vector3?

function Olhar.of(camera: Camera): Vector3
	return Olhar.At or camera.CFrame.Position
end

return Olhar
