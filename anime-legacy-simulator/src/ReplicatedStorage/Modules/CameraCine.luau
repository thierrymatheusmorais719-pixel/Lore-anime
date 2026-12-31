--!strict
-- CameraCine (ModuleScript) — ReplicatedStorage > Modules > CameraCine
-- Câmera de cinema reutilizável para golpes especiais. Roda só no CLIENTE.
-- Ela escreve por cima da câmera normal a cada quadro (não muda o CameraType), então, se algo der errado, a câmera volta sozinha.
-- Uso: CameraCine.play({ { At = 0, Eye = cf, Look = ponto, Fov = 60, Cut = true }, ... }, tempoTotal)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local CameraCine = {}

export type Shot = {
	At: number, -- segundo em que a câmera chega neste ponto
	Eye: Vector3,
	Look: Vector3,
	Fov: number?,
	Roll: number?, -- graus
	Cut: boolean?, -- true = corte seco em vez de deslizar
	Move: ((u: number) -> (Vector3, Vector3, number?, number?))?, -- olho e alvo a cada quadro (e, se quiser, abertura e inclinação), para seguir algo que se mexe (u = 0 a 1 até a próxima tomada)
}

local NAME = "CameraCine"
local BLEND = 0.45 -- volta suave para a câmera normal
local serial = 0
local quake, quakeUntil, quakeSpan = 0, 0, 1
CameraCine.Base = nil :: number? -- escrito pelo CameraFov: o valor de descanso enquanto algum efeito dele está ligado
CameraCine.RestFov = 70 -- abertura da câmera normal antes da primeira cena da fila
CameraCine.Active = false
CameraCine.Owner = 0 -- número da cena em curso: quem começou confere se ainda é a sua
CameraCine.Tremble = nil :: ((power: number, time: number) -> ())? -- tremor da câmera normal (quem preenche é o ClientController)

-- tremor próprio (o CameraOffset do Humanoid não vale durante a cena); perde força até o fim
function CameraCine.shake(power: number, time: number)
	quake, quakeSpan = math.max(power, if os.clock() < quakeUntil then quake else 0), time
	quakeUntil = os.clock() + time
end

-- TERREMOTO na câmera normal: balanço contínuo que perde força até o fim. Cresce com a distância da câmera, para aparecer também quando ela está
-- longe, atrás de um guardião. Quem soma isto ao CameraOffset é o ClientController
local strength, since, span = 0, 0, 1
function CameraCine.earthquake(power: number, time: number)
	local now = os.clock()
	if power >= strength * math.max(0, 1 - (now - since) / span) then
		strength, since, span = power, now, time
	end
end
function CameraCine.rumble(): Vector3
	local now = os.clock()
	local left = 1 - (now - since) / span
	if left <= 0 or strength <= 0 then
		return Vector3.zero
	end
	local eye = workspace.CurrentCamera
	local focus: CFrame? = if eye then eye.Focus else nil
	local away = if focus then (eye.CFrame.Position - focus.Position).Magnitude else 12
	local p = strength * (0.15 + 0.85 * left) * math.min(1, left * 8) * math.clamp(away / 45, 0.35, 5)
	return Vector3.new(math.noise(now * 11, 1.5), math.noise(now * 13, 7.5) * 1.2, math.noise(now * 9, 13.5) * 0.5) * p
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function sample(shots: { Shot }, t: number): (Vector3, Vector3, number, number)
	local a = shots[1]
	local b = a
	for i, s in ipairs(shots) do
		if t >= s.At then
			a, b = s, shots[i + 1] or s
		end
	end
	local k = if b == a or b.Cut then 0 else smooth((t - a.At) / math.max(0.01, b.At - a.At))
	local eye, look = a.Eye:Lerp(b.Eye, k), a.Look:Lerp(b.Look, k)
	local fov, roll = (a.Fov or 65) + ((b.Fov or 65) - (a.Fov or 65)) * k, (a.Roll or 0) + ((b.Roll or 0) - (a.Roll or 0)) * k
	if a.Move then
		local wide: number?, tilt: number?
		eye, look, wide, tilt = a.Move(if b == a then 1 else math.clamp((t - a.At) / math.max(0.01, b.At - a.At), 0, 1))
		fov, roll = wide or fov, tilt or roll
	end
	return eye, look, fov, roll
end

function CameraCine.stop()
	serial += 1
	RunService:UnbindFromRenderStep(NAME)
	CameraCine.Active = false
end

function CameraCine.play(shots: { Shot }, time: number)
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not camera or not character or not humanoid or Ajustes.calm() then
		return -- quem pediu menos movimento no Roblox fica com a câmera normal
	end
	local chained = CameraCine.Active -- uma cena emenda na outra: corte seco, sem passar pela câmera normal
	if chained then
		CameraCine.stop()
	else
		CameraCine.RestFov = CameraCine.Base or camera.FieldOfView -- com um soco de câmera ligado, o campo de visão deste instante não é o de descanso
	end
	serial += 1
	local mine = serial
	CameraCine.Owner = mine
	local started, baseFov = os.clock(), CameraCine.RestFov
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local walls = {}
	for _, name in ipairs({ "Islands", "Sea" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(walls, f)
		end
	end
	params.FilterDescendantsInstances = walls
	CameraCine.Active = true
	RunService:BindToRenderStep(NAME, Enum.RenderPriority.Camera.Value + 5, function()
		if mine ~= serial then
			return
		end
		local t = os.clock() - started
		if t >= time or humanoid.Health <= 0 or not character.Parent then
			camera.FieldOfView = baseFov
			CameraCine.stop()
			return
		end
		local eye, look, fov, roll = sample(shots, t)
		-- nunca atravessa parede: encosta a câmera no lado de cá
		local wall = workspace:Raycast(look, eye - look, params)
		if wall and (wall.Position - look).Magnitude > 2 then
			eye = wall.Position + (look - eye).Unit * 0.6
		end
		local now = os.clock()
		if now < quakeUntil then
			local p = quake * ((quakeUntil - now) / quakeSpan)
			local jolt = Vector3.new(math.noise(now * 23, 1) , math.noise(now * 27, 7), math.noise(now * 21, 13)) * p
			eye += jolt
			look += jolt * 0.6
			roll += math.noise(now * 19, 3) * p * 5
		end
		local goal = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, math.rad(roll))
		local free = camera.CFrame -- a câmera normal deste quadro
		local k = smooth(math.min(if chained then 1 else t / 0.22, (time - t) / BLEND))
		camera.CFrame = free:Lerp(goal, k)
		camera.FieldOfView = baseFov + (fov - baseFov) * k
	end)
end

-- cena curta do golpe final de qualquer lutador: o rosto de baixo enquanto prepara, e um recuo pelas costas quando o golpe sai.
-- Não prende quem joga nem dá invencibilidade; com "Câmera dos golpes: Simples" a câmera fica normal
-- `giant` = altura do guardião em campo e quanto ele fica atrás do dono: aí a cena filma o gigante, e não o rosto de quem está embaixo dele
function CameraCine.final(pos: Vector3, dir: Vector3, cast: number, giant: { number }?)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if CameraCine.Active or cast < 0.6 or flat.Magnitude < 0.05 then
		return
	end
	flat = flat.Unit
	local side = Vector3.new(-flat.Z, 0, flat.X)
	if giant then
		local h, up = giant[1], Vector3.yAxis
		local center = pos - flat * giant[2] - up * 3
		CameraCine.play({
			{ At = 0, Eye = center + flat * h * 1.15 + side * h * 0.5 + up * h * 0.16, Look = center + up * h * 0.6, Fov = 56, Roll = 4, Cut = true },
			{ At = cast * 0.62, Eye = center + flat * h * 0.98 + side * h * 0.34 + up * h * 0.12, Look = center + up * h * 0.66, Fov = 50, Roll = 2 },
			{ At = cast * 0.66, Eye = center - flat * h * 1.15 + side * h * 0.55 + up * h * 0.95, Look = pos + flat * h * 0.3 + up * h * 0.25, Fov = 66, Cut = true },
			{ At = cast + 0.75, Eye = center - flat * h * 1.3 + side * h * 0.45 + up * h * 1.05, Look = pos + flat * h * 0.35 + up * h * 0.2, Fov = 70 },
		}, cast + 0.8)
		return
	end
	CameraCine.play({
		{ At = 0, Eye = pos + flat * 6 + side * 2.2 - Vector3.yAxis * 1.1, Look = pos + Vector3.yAxis * 1.1, Fov = 46, Roll = 5, Cut = true },
		{ At = cast * 0.62, Eye = pos + flat * 5 + side * 1.4 - Vector3.yAxis * 0.7, Look = pos + Vector3.yAxis * 1.3, Fov = 40, Roll = 3 },
		{ At = cast * 0.66, Eye = pos - flat * 12 + side * 4 + Vector3.yAxis * 5, Look = pos + flat * 12 + Vector3.yAxis * 2, Fov = 72, Cut = true },
		{ At = cast + 0.55, Eye = pos - flat * 15 + side * 3 + Vector3.yAxis * 6.5, Look = pos + flat * 14 + Vector3.yAxis * 2, Fov = 76 },
	}, cast + 0.6)
end

return CameraCine
