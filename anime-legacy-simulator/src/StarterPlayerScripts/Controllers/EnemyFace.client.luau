--!strict
-- EnemyFace (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > EnemyFace
-- Dá vida ao rosto dos inimigos e dos personagens de missão (que sorriem para quem chega perto): eles piscam, olham para os lados, franzem a testa e gritam (o boss, na pancada).
-- Usa o FaceControls das cabeças animadas (Dynamic Heads) do Roblox. Essas propriedades não passam do servidor para o
-- cliente, por isso o script roda em cada jogador. O corpo (parado, andando) é animado pelo servidor, no EnemySkin.
-- O seu próprio avatar já pisca sozinho se você usar uma cabeça animada: o Roblox cuida disso.

local RunService = game:GetService("RunService")
local Visao = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Visao"))

local MAX_DISTANCE = 130 -- mais longe que isso não dá para ver o rosto
local CLOSE, HOLD, OPEN = 0.07, 0.04, 0.12 -- segundos fechando, fechado e abrindo

local enemiesFolder = workspace:WaitForChild("Enemies")
local npcsFolder = workspace:WaitForChild("QuestNpcs")
local SMILE_DISTANCE = 26

type Face = { controls: FaceControls, root: BasePart, blinkAt: number, lookAt: number, look: number, lookGoal: number, angry: number, mouth: number, smile: number, sent: { [string]: number } }
local faces: { [Model]: Face } = {}

local function readFace(model: Model, now: number): Face?
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	local controls = head and head:FindFirstChildOfClass("FaceControls")
	if not root or not root:IsA("BasePart") or not controls then
		return nil -- ainda carregando, ou cabeça sem rosto animado
	end
	return { controls = controls, root = root, blinkAt = now + math.random() * 4, lookAt = now + math.random() * 3, look = 0, lookGoal = 0, angry = 0, mouth = 0, smile = 0, sent = {} }
end

for _, home in ipairs({ enemiesFolder, npcsFolder }) do
	home.ChildRemoved:Connect(function(child)
		faces[child :: Model] = nil
	end)
end

-- quanto o olho está fechado (0 a 1) no instante t da piscada
local function eyelid(t: number): number
	if t < 0 then
		return 0
	elseif t < CLOSE then
		return t / CLOSE
	elseif t < CLOSE + HOLD then
		return 1
	end
	return math.max(0, 1 - (t - CLOSE - HOLD) / OPEN)
end

-- só escreve no rosto o que mudou de verdade: na maior parte do tempo quase nada se mexe
local function set(face: Face, name: string, value: number)
	local old = face.sent[name]
	if old == nil or math.abs(old - value) > 0.002 or (value ~= old and (value == 0 or value == 1)) then
		face.sent[name] = value;
		(face.controls :: any)[name] = value
	end
end

local function animate(model: Model, face: Face, now: number, dt: number, slam: boolean)
	if model:GetAttribute("Alive") == false then -- derrotado: faz careta e os olhos se fecham devagar
		local c = face.controls
		table.clear(face.sent)
		local k = math.min(1, dt * 3.5)
		c.LeftEyeClosed += (1 - c.LeftEyeClosed) * k
		c.RightEyeClosed += (1 - c.RightEyeClosed) * k
		c.JawDrop += (0.3 - c.JawDrop) * k
		c.LeftBrowLowerer, c.RightBrowLowerer = 0.4, 0.4
		return
	end
	local closed = eyelid(now - face.blinkAt)
	if now - face.blinkAt > CLOSE + HOLD + OPEN then
		-- às vezes pisca duas vezes seguidas, como uma pessoa
		face.blinkAt = now + (math.random() < 0.18 and 0.08 or 2 + math.random() * 3.5)
	end
	set(face, "LeftEyeClosed", closed)
	set(face, "RightEyeClosed", closed)
	-- olhar passeando de um lado para o outro
	if now > face.lookAt then
		face.lookAt = now + 1 + math.random() * 3
		face.lookGoal = math.random() < 0.45 and 0 or (math.random() - 0.5) * 1.2
	end
	local v = face.root.AssemblyLinearVelocity
	local chasing = Vector3.new(v.X, 0, v.Z).Magnitude > 2
	local step = math.min(1, dt * 10)
	face.look += ((chasing and 0 or face.lookGoal) - face.look) * step
	set(face, "EyesLookLeft", math.max(0, -face.look))
	set(face, "EyesLookRight", math.max(0, face.look))
	-- expressão: bravo quando persegue ou está em fúria; o boss grita na pancada
	local rage = model:GetAttribute("Enraged") == true
	local angryGoal = (slam or rage) and 1 or (chasing and 0.6 or 0)
	local mouthGoal = slam and 0.8 or (rage and 0.25 or 0)
	face.angry += (angryGoal - face.angry) * math.min(1, dt * 6)
	face.mouth += (mouthGoal - face.mouth) * math.min(1, dt * 8)
	set(face, "LeftBrowLowerer", face.angry)
	set(face, "RightBrowLowerer", face.angry)
	set(face, "JawDrop", face.mouth)
end

-- quem está perto: a lista se refaz quatro vezes por segundo, em vez de passar por todos os inimigos do mapa a cada quadro
type Near = { model: Model, face: Face, npc: boolean }
local near: { Near } = {}
local clock = 1
local function gather(eye: Vector3, now: number)
	table.clear(near)
	for _, home in ipairs({ npcsFolder, enemiesFolder }) do
		local npc = home == npcsFolder
		for _, model in ipairs(home:GetChildren()) do
			if model:IsA("Model") and (not npc or model:GetAttribute("NpcId")) then
				local face = faces[model] or readFace(model, now)
				if face then
					faces[model] = face
					if (face.root.Position - eye).Magnitude < MAX_DISTANCE + 10 then
						table.insert(near, { model = model, face = face, npc = npc })
					end
				end
			end
		end
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, os.clock()
	clock += dt
	if clock > 0.25 then
		clock = 0
		gather(eye, now)
	end
	local fx = workspace:FindFirstChild("BossFx")
	local warning = fx ~= nil and fx:FindFirstChild("SlamWarning") ~= nil
	Visao.look(camera)
	for _, item in ipairs(near) do
		local model, face = item.model, item.face
		local at = face.root.Position
		local far = (at - eye).Magnitude
		if model.Parent and far < MAX_DISTANCE and Visao.sees(at, 10 + face.root.Size.Y * 3) then
			if item.npc then
				animate(model, face, now, dt, false)
				face.smile += ((if far < SMILE_DISTANCE then 0.7 else 0) - face.smile) * math.min(1, dt * 4)
				set(face, "LeftLipCornerPuller", face.smile)
				set(face, "RightLipCornerPuller", face.smile)
			else
				animate(model, face, now, dt, warning and model:GetAttribute("IsBoss") == true)
			end
		end
	end
end)
