--!strict
-- CameraCine (ModuleScript) — ReplicatedStorage > Modules > CameraCine
-- Câmera de cinema reutilizável para golpes especiais. Roda só no CLIENTE.
-- Ela escreve por cima da câmera normal a cada quadro (não muda o CameraType), então, se algo der errado, a câmera volta sozinha.
-- Uso: CameraCine.play({ { At = 0, Eye = cf, Look = ponto, Fov = 60, Cut = true }, ... }, tempoTotal)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraCine = {}

export type Shot = {
	At: number, -- segundo em que a câmera chega neste ponto
	Eye: Vector3,
	Look: Vector3,
	Fov: number?,
	Roll: number?, -- graus
	Cut: boolean?, -- true = corte seco em vez de deslizar
}

local NAME = "CameraCine"
local BLEND = 0.45 -- volta suave para a câmera normal
local serial = 0
local quake, quakeUntil, quakeSpan = 0, 0, 1
CameraCine.RestFov = 70 -- abertura da câmera normal antes da primeira cena da fila
CameraCine.Active = false
CameraCine.Owner = 0 -- número da cena em curso: quem começou confere se ainda é a sua
CameraCine.Tremble = nil :: ((power: number, time: number) -> ())? -- tremor da câmera normal (quem preenche é o ClientController)

-- tremor próprio (o CameraOffset do Humanoid não vale durante a cena); perde força até o fim
function CameraCine.shake(power: number, time: number)
	quake, quakeSpan = math.max(power, if os.clock() < quakeUntil then quake else 0), time
	quakeUntil = os.clock() + time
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
	return a.Eye:Lerp(b.Eye, k), a.Look:Lerp(b.Look, k), (a.Fov or 65) + ((b.Fov or 65) - (a.Fov or 65)) * k, (a.Roll or 0) + ((b.Roll or 0) - (a.Roll or 0)) * k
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
	if not camera or not character or not humanoid or GuiService.ReducedMotionEnabled then
		return -- quem pediu menos movimento no Roblox fica com a câmera normal
	end
	local chained = CameraCine.Active -- uma cena emenda na outra: corte seco, sem passar pela câmera normal
	if chained then
		CameraCine.stop()
	else
		CameraCine.RestFov = camera.FieldOfView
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

return CameraCine
