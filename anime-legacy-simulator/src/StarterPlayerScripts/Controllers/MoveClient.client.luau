--!strict
-- MoveClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > MoveClient
-- Dash (Q, ou dois toques na direção), pulo no ar (espaço de novo), pouso pesado, bloqueio (segurar T), campo de visão da corrida
-- e a pausa de impacto dos golpes. Move só o próprio personagem; se a esquiva protege ou a guarda segura, quem decide é o servidor.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local MoveConfig = require(Modules:WaitForChild("MoveConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local Colosso = require(Modules:WaitForChild("Colosso"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local Coreo = require(Modules:WaitForChild("Coreo"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local Animador = require(Modules:WaitForChild("AnimationSystem"):WaitForChild("R6AnimationController"))
local Rank = Animador.Config.Prioridade
local HitStop = require(Modules:WaitForChild("HitStop"))
local MovePose = require(Modules:WaitForChild("MovePose"))
local Nado = require(Modules:WaitForChild("Nado"))
local Fx = require(Modules:WaitForChild("VfxMovimento"))
local Formas = require(Modules:WaitForChild("VfxFormas"))
local BarraDeArtes = require(Modules:WaitForChild("BarraDeArtes"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DashRequest = Remotes:WaitForChild("DashRequest") :: RemoteEvent
local MovimentoV2 = require(Modules:WaitForChild("MovimentoV2"))
local AirJumpRequest = Remotes:WaitForChild("AirJumpRequest") :: RemoteEvent
local BlockRequest = Remotes:WaitForChild("BlockRequest") :: RemoteEvent
local PowerEffect = Remotes:WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
local Dash, AirJump, Block = MoveConfig.Dash, MoveConfig.AirJump, MoveConfig.Block

local function body(): (BasePart?, Humanoid?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root, hum
	end
	return nil, nil
end
local function number(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end
local function stunned(): boolean
	return number("StunUntil", 0) > workspace:GetServerTimeNow()
end

--------------------------------------------------------------------------------
-- DASH (o sistema enviado pelo dono do jogo): sai para a frente, para trás ou para os lados do corpo, a câmera curva o caminho, no ar não
-- cai, e para ao encostar numa parede
--------------------------------------------------------------------------------
local dashUntil, dashDir, dashAt = 0, Vector3.zero, -9
local dashSpeed = Dash.Speed
local steer: { from: Vector3, view: Vector3, air: boolean, checked: number }? = nil -- só no dash; o avanço de um poder vai reto
local FLAT = Vector3.new(1, 0, 1)
local function view(): Vector3?
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector * FLAT else Vector3.zero
	return if look.Magnitude > 0.1 then look.Unit else nil
end
local wall = RaycastParams.new()
wall.FilterType = Enum.RaycastFilterType.Exclude
wall.RespectCanCollide = true
local function dash(direction: Vector3?)
	local root, hum = body()
	local now = os.clock()
	if not root or not hum or hum.SeatPart or player:GetAttribute("Mount") or root.Anchored or stunned() or now - dashAt < Dash.Cooldown or number("Stamina", 0) < Dash.Cost then
		return
	end
	local V2 = MovimentoV2.Modo
	if V2.Agora == "Caminho" then
		return -- no meio de uma subida ou de um salto por cima
	end
	local ahead = root.CFrame.LookVector * FLAT
	local flat = (direction or hum.MoveDirection) * FLAT
	local here = root.CFrame:VectorToObjectSpace(flat)
	local back = false
	if flat.Magnitude < 0.1 or math.abs(here.Z) >= math.abs(here.X) then
		back = here.Z > 0.1
		flat = if direction then flat elseif back then -ahead else ahead -- parado: para a frente
	elseif not direction then
		flat = root.CFrame.RightVector * FLAT * math.sign(here.X)
	end
	if flat.Magnitude < 0.1 then
		return
	end
	dashAt, dashDir, dashUntil = now, flat.Unit, now + (if back then Dash.BackTime else Dash.Time)
	dashSpeed = Dash.Speed
	steer = { from = dashDir, view = view() or dashDir, air = hum.FloorMaterial == Enum.Material.Air, checked = now }
	wall.FilterDescendantsInstances = { root.Parent :: Instance }
	DashRequest:FireServer(dashDir)
	CameraFov.punch(Dash.Fov, 0.5)
end

local TAP: { [Enum.KeyCode]: Vector3 } = { [Enum.KeyCode.W] = Vector3.new(0, 0, -1), [Enum.KeyCode.S] = Vector3.new(0, 0, 1), [Enum.KeyCode.A] = Vector3.new(-1, 0, 0), [Enum.KeyCode.D] = Vector3.new(1, 0, 0) }
local lastTap: { key: Enum.KeyCode?, at: number } = { key = nil, at = -9 }
local function doubleTap(key: Enum.KeyCode)
	local side = TAP[key]
	if not side then
		return
	end
	local now = os.clock()
	if lastTap.key == key and now - lastTap.at <= Dash.DoubleTap then
		lastTap.key = nil
		local camera = workspace.CurrentCamera
		if camera then
			dash(camera.CFrame:VectorToWorldSpace(side))
		end
	else
		lastTap.key, lastTap.at = key, now
	end
end

--------------------------------------------------------------------------------
-- PULO NO AR E POUSO
--------------------------------------------------------------------------------
local jumps, jumpAt = 0, -9
local function airJump()
	local root, hum = body()
	local now = os.clock()
	if not root or not hum or hum.SeatPart or player:GetAttribute("Mount") or root.Anchored or stunned() or hum.FloorMaterial ~= Enum.Material.Air then
		return
	end
	if jumps >= AirJump.Max or now - jumpAt < AirJump.Gap or number("Stamina", 0) < AirJump.Cost or number("FlyUntil", 0) > workspace:GetServerTimeNow() then
		return
	end
	local state = hum:GetState()
	if Nado.Active or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing then -- na água o pulo é do NadoClient
		return
	end
	jumps += 1
	jumpAt = now
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, AirJump.Lift, v.Z)
	AirJumpRequest:FireServer()
end
UserInputService.JumpRequest:Connect(function()
	local first = MovimentoV2.Modo.Pulo -- parede, mureta, deslize e pulo longo usam o espaço antes do pulo duplo
	if first and first() then
		jumpAt = os.clock()
		return
	end
	if os.clock() - jumpAt > AirJump.Gap then
		local _, hum = body()
		if hum and hum.FloorMaterial == Enum.Material.Air and os.clock() - (jumpAt + 0) > AirJump.Gap then
			airJump()
		end
	end
end)

local falling, airborne = 0, false
local flying = false
local leftGroundAt = 0

--------------------------------------------------------------------------------
-- BLOQUEIO
--------------------------------------------------------------------------------
local prompts = 0 -- com "falar" ou "sair" na tela, a tecla T é deles
ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if prompt.KeyboardKeyCode == Block.Key then
		prompts += 1
	end
end)
ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
	if prompt.KeyboardKeyCode == Block.Key then
		prompts = math.max(0, prompts - 1)
	end
end)
local wantBlock = false
local shaken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- tranco na guarda
local function guard(on: boolean)
	local _, hum = body()
	if on and (prompts > 0 or not hum or hum.SeatPart or stunned()) then
		return
	end
	if on ~= wantBlock then
		wantBlock = on
		BlockRequest:FireServer(on)
	end
end

-- a pose da guarda aparece para todos: quem manda é o atributo "Blocking" do servidor
local function watchGuard(who: Player)
	who:GetAttributeChangedSignal("Blocking"):Connect(function()
		if Colosso.active(who) then
			if who == player and who:GetAttribute("Blocking") ~= true then
				wantBlock = false
			end
			return -- flutuando no peito do gigante: quem ergue a guarda é ele (Colosso)
		end
		local model = who.Character
		if not model then
			return
		end
		if who:GetAttribute("Blocking") == true then
			local _ = HeroMoves.clip(model, { "BlockIn", "Block" }, 600, false, Rank.Bloqueio) or HeroMoves.play(model, function(t)
				return MovePose.block(t, math.clamp(1 - (os.clock() - (shaken[model] or -9)) / 0.25, 0, 1))
			end, 600, false)
		else
			if not HeroMoves.r6(model) then
				HeroMoves.stop(model)
			elseif Animador.state(model) == "Block" then
				HeroMoves.clip(model, "BlockOut", nil, false, Rank.Bloqueio)
			end
			if who == player then
				wantBlock = false
			end
		end
	end)
end
for _, who in ipairs(Players:GetPlayers()) do
	watchGuard(who)
end
Players.PlayerAdded:Connect(watchGuard)

-- barrinha da postura em cima do seu personagem: só aparece quando a guarda está em uso
local meter = Instance.new("BillboardGui")
meter.Name = "PostureMeter"
meter.Size = UDim2.fromOffset(96, 9)
meter.StudsOffset = Vector3.new(0, 3.4, 0)
meter.AlwaysOnTop = true
meter.Enabled = false
meter.ResetOnSpawn = false
local trough = Instance.new("Frame")
trough.Size = UDim2.fromScale(1, 1)
Ui.trough(trough, 4)
trough.Parent = meter
local posture = Instance.new("Frame")
posture.Name = "Fill"
posture.AnchorPoint, posture.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
posture.Size = UDim2.fromScale(1, 1)
posture.BackgroundColor3 = Color3.fromRGB(150, 200, 255)
Ui.corner(posture, 4)
posture.Parent = trough
meter.Parent = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------------------
-- A CADA QUADRO
--------------------------------------------------------------------------------
RunService.Heartbeat:Connect(function()
	local root, hum = body()
	local now = os.clock()
	if not root or not hum then
		meter.Enabled = false
		airborne = false
		return
	end
	if now < dashUntil then
		if hum.SeatPart then
			dashUntil = 0
		else
			local rise = if Nado.Active then Nado.Look.Y * dashSpeed * 0.7 else math.max(-6, root.AssemblyLinearVelocity.Y)
			local hit = false
			if steer then
				local look = view()
				if look then -- gira o caminho o mesmo tanto que a câmera girou desde o começo
					local turned = math.atan2(steer.view:Cross(look).Y, steer.view:Dot(look))
					dashDir = CFrame.Angles(0, turned, 0):VectorToWorldSpace(steer.from)
				end
				if steer.air and not Nado.Active then
					rise = 0
				end
				if now - steer.checked >= 1 / 30 then
					local reach = math.min(dashSpeed * (now - steer.checked) + 0.4, 6)
					steer.checked = now
					local touch = workspace:Blockcast(root.CFrame, root.Size + Vector3.new(0.35, 0.1, 0.35), dashDir * reach, wall)
					hit = touch ~= nil and touch.Normal.Y < 0.6 and touch.Normal:Dot(dashDir) < -0.15
				end
			end
			if hit then
				dashUntil = 0
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			else
				root.AssemblyLinearVelocity = dashDir * dashSpeed + Vector3.new(0, rise, 0)
			end
		end
	end
	-- voo de um poder: o servidor diz até quando (FlyUntil); para onde, é a câmera e o direcional
	if number("FlyUntil", 0) > workspace:GetServerTimeNow() and not hum.SeatPart and not root.Anchored then
		local camera = workspace.CurrentCamera
		local go = hum.MoveDirection
		local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
		local up = if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then 0.7 else 0
		local flat = look * Vector3.new(1, 0, 1)
		if go.Magnitude > 0.1 and flat.Magnitude > 0.1 then
			up += look.Y * go:Dot(flat.Unit) -- olhando para cima e andando para a frente: sobe
		end
		local goal = (go + Vector3.new(0, up, 0)) * number("FlySpeed", 60)
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(goal + Vector3.new(0, math.sin(now * 3) * 1.5, 0), 0.2)
		falling, jumps = 0, 0
		if not flying then
			flying = true
			HeroMoves.play(root.Parent :: Model, function(t)
				return HeroPose.hover(t, Vector3.zero)
			end, number("FlyUntil", 0) - workspace:GetServerTimeNow(), true)
		end
	else
		flying = false
	end
	local onAir = hum.FloorMaterial == Enum.Material.Air
	if Nado.Active then -- a água segura a queda: sair dela não é um pouso
		falling, jumps, leftGroundAt = 0, 0, now
	end
	if onAir then
		if not airborne then
			airborne, falling, leftGroundAt = true, 0, now
		end
		falling = math.min(falling, root.AssemblyLinearVelocity.Y)
	elseif airborne then
		airborne = false
		jumps = 0
		local speed = -falling
		if speed > MoveConfig.Landing.Speed and not player:GetAttribute("Mount") and now - leftGroundAt > 0.35 and hum:GetState() ~= Enum.HumanoidStateType.Swimming then
			local power = math.clamp((speed - MoveConfig.Landing.Speed) / (MoveConfig.Landing.Heavy - MoveConfig.Landing.Speed), 0.15, 1)
			Fx.land(Formas.floor(root.Position, root.Position.Y - 3), power)
			CameraCine.shake(0.6 + 1.6 * power, 0.25 + 0.25 * power)
			CameraFov.punch(-5 * power, 0.35)
			local model = root.Parent :: Model
			if not HeroMoves.r6(model) then -- no R6 o pouso já faz parte do R6AnimationController
				HeroMoves.play(model, function(t)
					return MovePose.land(t / 0.42, power)
				end, 0.42, true)
			end
		end
	end
	local value = number("Posture", Block.Posture)
	meter.Enabled = wantBlock or value < Block.Posture
	if meter.Enabled then
		meter.Adornee = root
		posture.Size = UDim2.fromScale(math.clamp(value / Block.Posture, 0, 1), 1)
		posture.BackgroundColor3 = Color3.fromRGB(255, 70, 60):Lerp(Color3.fromRGB(150, 200, 255), math.clamp(value / Block.Posture, 0, 1))
	end
end)
player:GetAttributeChangedSignal("Sprinting"):Connect(function()
	CameraFov.set("Sprint", if player:GetAttribute("Sprinting") == true then MoveConfig.SprintFov else 0, 6)
end)

--------------------------------------------------------------------------------
-- PAUSA DE IMPACTO (hitstop): quem bate e quem apanha congelam por um instante
--------------------------------------------------------------------------------
local function enemyAt(pos: Vector3): Model?
	local folder = workspace:FindFirstChild("Enemies")
	local best, gap = nil, 4
	for _, m in ipairs(folder and folder:GetChildren() or {}) do
		local root = m:IsA("Model") and m.PrimaryPart
		if root and (root.Position - pos).Magnitude < gap then
			best, gap = m, (root.Position - pos).Magnitude
		end
	end
	return best
end

-- GOLPE COREOGRAFADO (forma Coreo): o corpo avança, sobe e desce nos tempos de `Passos`, a mesma conta do servidor. `far` = até onde dá para avançar
local choreoTurn = 0
local function choreo(ability: any, dir: Vector3, far: number)
	choreoTurn += 1
	local turn = choreoTurn
	local root, hum = body()
	if not root or not hum or hum.SeatPart then
		return
	end
	local turning = hum.AutoRotate
	hum.AutoRotate = false
	task.spawn(function()
		local began, last, gone, high = os.clock(), 0, 0, 0
		local total = Coreo.length(ability)
		while turn == choreoTurn and root.Parent and hum.Health > 0 and not hum.SeatPart and last < total do
			local dt = math.max(task.wait(), 1 / 240)
			last = math.min(total, os.clock() - began)
			local ahead, up, flying = Coreo.at(ability, last)
			ahead = math.min(ahead, far)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = dir * math.min(160, (ahead - gone) / dt) + Vector3.new(0, if flying then math.clamp((up - high) / dt, -120, 120) else math.min(0, v.Y), 0)
			gone, high = ahead, up
			falling = 0 -- o pulo do golpe não conta como queda
		end
		if turn == choreoTurn then
			hum.AutoRotate = turning
			if root.Parent then
				root.AssemblyLinearVelocity = Vector3.new(0, math.min(0, root.AssemblyLinearVelocity.Y), 0)
			end
		end
	end)
end

PowerEffect.OnClientEvent:Connect(function(who: any, _power: any, kind: any, pos: any, extra: any, landed: any, time: any)
	if typeof(pos) ~= "Vector3" then
		return
	end
	local mine = who == player
	local ability = PowerConfig.ability(_power, kind)
	if ability then
		if mine and ability.Shape == "Dash" and typeof(extra) == "Vector3" and type(landed) == "number" and type(time) == "number" then
			dashDir, dashUntil, steer = extra, os.clock() + time, nil
			dashSpeed = landed / time
			CameraFov.punch(14, time + 0.3)
		end
		if mine and ability.Shape == "Coreo" and typeof(extra) == "Vector3" and type(landed) == "number" then
			choreo(ability, extra, landed)
		end
		return
	end
	local model: Model? = if typeof(who) == "Instance" and who:IsA("Player") then who.Character else nil
	if kind == "Dash" and typeof(extra) == "Vector3" then
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			local here = root.CFrame:VectorToObjectSpace(extra)
			local side = if math.abs(here.X) > math.abs(here.Z) then math.sign(here.X) else 0
			Fx.dash(model, pos, if side > 0 then -90 elseif side < 0 then 90 elseif here.Z > 0 then 180 else 0, if side == 0 and here.Z > 0 then Dash.BackTime else Dash.Time, Dash.Ghost)
			local clip = if side > 0 then "DashR" elseif side < 0 then "DashL" elseif here.Z > 0 then "DashB" else "DashF"
			local _ = HeroMoves.clip(model, clip, nil, true, Rank.Esquiva) or HeroMoves.play(model, function(t)
				return MovePose.dash(t / 0.34, side, here.Z > 0)
			end, 0.34, true)
		end
	elseif kind == "AirJump" then
		Fx.airJump(pos, if type(landed) == "number" then landed else 1)
		local _ = HeroMoves.clip(model, "AirJump", nil, true, Rank.Esquiva) or HeroMoves.play(model, function(t)
			return MovePose.airJump(t / 0.5)
		end, 0.5, true)
	elseif kind == "Parry" then
		Fx.parry(pos)
		if Colosso.active(who) then
			Colosso.struck(who, 1.2) -- dentro do gigante, quem apara o golpe é ele
		elseif model then
			local _ = HeroMoves.clip(model, "Parry", 0.45, true, Rank.Esquiva) or HeroMoves.play(model, function(t)
				return MovePose.parry(t / 0.45)
			end, 0.45, true)
			HitStop.freeze(model, 0.1)
		end
		if mine then
			CameraCine.shake(0.9, 0.2)
			CameraFov.punch(-8, 0.4)
		end
	elseif kind == "BlockHit" then
		Fx.blockHit(pos)
		if Colosso.active(who) then
			Colosso.struck(who, 0.7)
		elseif model then
			shaken[model] = os.clock()
			if Animador.state(model) == "Block" then
				HeroMoves.clip(model, { "BlockHit", "Block" }, 600, false, Rank.Bloqueio)
			end
		end
		if mine then
			CameraCine.shake(0.4, 0.12)
		end
	elseif kind == "GuardBreak" then
		Fx.guardBreak(pos)
		if Colosso.active(who) then
			Colosso.struck(who, 1.8)
		elseif model then
			HeroMoves.play(model, function(t)
				return MovePose.broken(t, Block.BreakStun)
			end, Block.BreakStun, true, "Stunned", Rank.Atordoado)
		end
		if mine then
			CameraCine.shake(1.6, 0.4)
		end
	elseif kind == "Hit" and landed == true and (mine or (model and model.PrimaryPart and player.Character and player.Character.PrimaryPart
		and ((model.PrimaryPart :: BasePart).Position - (player.Character.PrimaryPart :: BasePart).Position).Magnitude < 60)) then
		local step = if type(extra) == "number" then extra else 1
		local move = GameConfig.Chain[step]
		if move and move.Radius == 0 then
			local hold = if step == 5 then 0.09 elseif move.Hits > 1 then 0.03 else 0.055
			HitStop.clash(model, enemyAt(pos), hold)
		end
	end
end)

-- aviso do golpe dos inimigos (atributo "Windup") — dá tempo de esquivar ou erguer a guarda
local function watchEnemy(m: Instance)
	if not m:IsA("Model") then
		return
	end
	m:GetAttributeChangedSignal("Windup"):Connect(function()
		local root = m.PrimaryPart
		local config = GameConfig.getEnemy(m:GetAttribute("EnemyId") :: any)
		if root and config then
			Fx.warn(root.Position + root.CFrame.LookVector * 1.5 * config.Scale + Vector3.new(0, 1.2 * config.Scale, 0), config.Scale)
		end
	end)
end
task.spawn(function()
	local folder = workspace:WaitForChild("Enemies")
	for _, m in ipairs(folder:GetChildren()) do
		watchEnemy(m)
	end
	folder.ChildAdded:Connect(watchEnemy)
end)

--------------------------------------------------------------------------------
-- ENTRADA
--------------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Dash.Key then
		dash(nil)
	elseif input.KeyCode == Block.Key then
		guard(true)
	else
		doubleTap(input.KeyCode)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Block.Key then
		guard(false)
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	guard(false)
end)

-- celular: dois botões pequenos ao lado do soco
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
	task.spawn(function()
		local combat = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD"):WaitForChild("CombatFrame")
		local function round(name: string, icon: string, color: Color3, x: number): TextButton
			local b = Instance.new("TextButton")
			b.Name = name
			b.AnchorPoint = Vector2.new(1, 1)
			b.Position = UDim2.new(1, x, 1, -26)
			b.Size = UDim2.fromOffset(58, 58)
			b.Text = ""
			b.AutoButtonColor = false
			b.BackgroundTransparency = 1
			BarraDeArtes.ring(b, color)
			HudArte.put(b, icon, 0.58)
			Ui.alive(b, nil, 1.08)
			b.Parent = combat
			return b
		end
		round("DashButton", "esquiva", Ui.C.blue, -114).Activated:Connect(function()
			dash(nil)
		end)
		local shield = round("BlockButton", "defesa", Ui.C.green, -184)
		shield.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				guard(true)
			end
		end)
		shield.InputEnded:Connect(function()
			guard(false)
		end)
	end)
end
