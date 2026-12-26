--!strict
--!optimize 2
-- Visao (ModuleScript) — ReplicatedStorage > Modules > Visao
-- Diz se uma coisa pode aparecer na tela. Quem anima o mundo pergunta aqui antes de mexer: o que está atrás da câmera espera parado e
-- volta certinho antes de entrar na tela. Nada some e nada muda para quem joga; só não se gasta conta com o que ninguém vê.
-- Uso: chamar `look` uma vez no começo do laço e `sees` para cada coisa.

local Visao = {}
Visao.Margin = 0.26 -- radianos a mais de cada lado (15 graus): cobre um giro rápido da câmera
Visao.Slow = 0.45 -- para laços de 30 vezes por segundo

local eye, front, right, up = Vector3.zero, -Vector3.zAxis, Vector3.xAxis, Vector3.yAxis
local sinH, cosH, sinV, cosV = 1, 0, 1, 0
local open = true -- sem câmera pronta, tudo conta como visível

function Visao.look(camera: Camera, margin: number?)
	local view, frame = camera.ViewportSize, camera.CFrame
	if view.X < 2 or view.Y < 2 then
		open = true
		return
	end
	open = false
	eye, front, right, up = frame.Position, frame.LookVector, frame.RightVector, frame.UpVector
	local extra = margin or Visao.Margin
	local tall = math.rad(camera.FieldOfView / 2)
	local wide = math.atan(math.tan(tall) * view.X / view.Y) + extra
	tall += extra
	sinH, cosH, sinV, cosV = math.sin(wide), math.cos(wide), math.sin(tall), math.cos(tall)
end

-- uma bola deste raio, neste lugar, toca a tela (com folga)?
function Visao.sees(at: Vector3, radius: number): boolean
	if open then
		return true
	end
	local to = at - eye
	local ahead = to:Dot(front)
	return math.abs(to:Dot(right)) * cosH - ahead * sinH <= radius and math.abs(to:Dot(up)) * cosV - ahead * sinV <= radius
end

-- os dois lados da tela, para contas em massa (o mar): o ponto está fora quando (ponto - olho):Dot(lado) passa da folga em algum deles
function Visao.sides(): (Vector3?, Vector3?, Vector3?)
	if open then
		return nil, nil, nil
	end
	return right * cosH - front * sinH, -right * cosH - front * sinH, eye
end

return Visao
