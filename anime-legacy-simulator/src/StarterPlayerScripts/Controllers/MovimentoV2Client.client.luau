--!strict
-- MovimentoV2Client (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > MovimentoV2Client
-- MOVIMENTO V2: deslizar, correr na parede, saltar da parede, passar por cima de mureta, subir a beirada, pulo longo e rolamento. Quem move o corpo é o
-- próprio jogador (dono da física, como na esquiva); fôlego e atordoamento são do servidor (MoveService), que avisa os outros para verem a animação.
-- Os números e as contas estão em Modules > MovimentoV2. Nada disto age montado, sentado, na água, em cena, voando ou dentro de um gigante.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MovimentoV2 = require(Modules:WaitForChild("MovimentoV2"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local Animation = Modules:WaitForChild("AnimationSystem")
local Animador = require(Animation:WaitForChild("R6AnimationController"))
local Rank = require(Animation:WaitForChild("AnimationConfig")).Prioridade
local Audio = require(Modules:WaitForChild("Audio"))
local BarraDeArtes = require(Modules:WaitForChild("BarraDeArtes"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local Colosso = require(Modules:WaitForChild("Colosso"))
local Fx = require(Modules:WaitForChild("VfxMovimento"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local Nado = require(Modules:WaitForChild("Nado"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local ManobraRequest = Remotes:WaitForChild("ManobraRequest") :: RemoteEvent
local PowerEffect = Remotes:WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
local V = Vector3.new
local FLAT = V(1, 0, 1)
local C = MovimentoV2
local Modo = C.Modo

local function number(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end
local function body(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if char and hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return char, root, hum
	end
	return nil, nil, nil
end

--------------------------------------------------------------------------------
-- O CENÁRIO: só o que é firme. Gente, inimigo e efeito não são parede
--------------------------------------------------------------------------------
local seen = RaycastParams.new()
seen.FilterType, seen.RespectCanCollide, seen.IgnoreWater = Enum.RaycastFilterType.Exclude, true, true
local near = OverlapParams.new()
near.FilterType, near.RespectCanCollide, near.MaxParts = Enum.RaycastFilterType.Exclude, true, 12
local probe: Part? = nil -- caixa invisível do tamanho do corpo, para saber se ele cabe
local filteredAt = -9
local function refilter(char: Model)
	if os.clock() - filteredAt < 1 then
		return
	end
	filteredAt = os.clock()
	local out: { Instance } = { char }
	for _, name in ipairs({ "LocalFx", "Enemies" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(out, f)
		end
	end
	for _, who in ipairs(Players:GetPlayers()) do
		if who.Character and who.Character ~= char then
			table.insert(out, who.Character)
		end
	end
	seen.FilterDescendantsInstances, near.FilterDescendantsInstances = out, out
end
local function alive(part: Instance): boolean
	local model = part:FindFirstAncestorWhichIsA("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end
local world: MovimentoV2.World = {
	ray = function(from: Vector3, way: Vector3): MovimentoV2.Hit?
		local hit = workspace:Raycast(from, way, seen)
		return if hit and not alive(hit.Instance) then hit :: any else nil
	end,
	free = function(at: CFrame, size: Vector3): boolean
		if #workspace:GetPartBoundsInBox(at, size, near) == 0 then
			return true
		end
		local p = probe -- a conta de cima usa a caixa em volta de cada peça; numa pedra torta ela erra, e esta mede a forma de verdade
		if not p or not p.Parent then
			p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency, p.CastShadow = "Medida", true, false, false, false, 1, false
			p.Parent = workspace:FindFirstChild("LocalFx") or workspace
			probe = p
		end
		p.Size, p.CFrame = size, at
		return #workspace:GetPartsInPart(p, near) == 0
	end,
}

--------------------------------------------------------------------------------
-- O QUE SE VÊ E OUVE: igual para você e para os outros
--------------------------------------------------------------------------------
local showing: { [Model]: { turn: number, stop: (() -> ())? } } = setmetatable({}, { __mode = "k" }) :: any
local LOOPS: { [string]: boolean } = { Desliza = true, ParedeE = true, ParedeD = true }
local function show(model: Model, kind: string)
	local look = C.Mostra[kind]
	local root = model:FindFirstChild("HumanoidRootPart")
	if not look or not root or not root:IsA("BasePart") then
		return
	end
	local s = showing[model] or { turn = 0 }
	showing[model] = s
	s.turn += 1
	if s.stop then
		s.stop()
		s.stop = nil
	end
	if #look.Clips == 0 then
		local state = Animador.state(model)
		if type(state) == "string" and string.sub(state, 1, 2) == "V2" then
			HeroMoves.stop(model)
		end
		return
	end
	HeroMoves.clip(model, look.Clips, look.Time, true, if LOOPS[kind] then Rank.Bloqueio else Rank.Esquiva)
	if kind == "Desliza" then
		s.stop = Audio.loop("Desliza", root, 0.5)
	elseif look.Sound and not LOOPS[kind] then
		Audio.play(look.Sound, 0.7, 1, root.Position)
	end
	if look.Dust then
		Fx.slide(root, if kind == "Desliza" then 3 else 1.6)
	end
	if LOOPS[kind] then
		local turn = s.turn
		task.spawn(function()
			local till = os.clock() + (look.Time or 3)
			while s.turn == turn and model.Parent and root.Parent and os.clock() < till do
				if kind == "Desliza" then
					task.wait(0.12)
					if s.turn == turn then
						Fx.slide(root, 1.8)
					end
				else
					Audio.play("V2Passo", 0.5, 1, root.Position)
					task.wait(0.533 / 2) -- meia volta da animação = um passo
				end
			end
			if s.turn == turn and s.stop then
				s.stop()
				s.stop = nil
			end
		end)
	end
end
PowerEffect.OnClientEvent:Connect(function(who: any, _power: any, kind: any, _pos: any, _extra: any, what: any)
	if kind == "Manobra" and type(what) == "string" and who ~= player and typeof(who) == "Instance" and who:IsA("Player") and who.Character then
		show(who.Character, what)
	end
end)

--------------------------------------------------------------------------------
-- QUANDO PODE
--------------------------------------------------------------------------------
local PASS: { [string]: boolean } = { AirJump = true, DashF = true, DashB = true, DashL = true, DashR = true }
local function allowed(char: Model, root: BasePart, hum: Humanoid): boolean
	return C.Ativo and not hum.SeatPart and not hum.PlatformStand and not root.Anchored and not Nado.Active and not CameraCine.Active and not Colosso.active(player)
		and not char:GetAttribute("EmCena") and not player:GetAttribute("Mount") and player:GetAttribute("Blocking") ~= true
		and number("StunUntil", 0) <= workspace:GetServerTimeNow() and number("FlyUntil", 0) <= workspace:GetServerTimeNow()
end
local function idle(char: Model): boolean -- no meio de um golpe ou habilidade, não
	if not HeroMoves.busy(char) then
		return true
	end
	local state = Animador.state(char)
	return type(state) == "string" and (PASS[state] == true or string.sub(state, 1, 2) == "V2")
end
local function can(kind: string): boolean
	return number("Stamina", 0) >= (C.Custa[kind] or 0)
end

--------------------------------------------------------------------------------
-- OS MOVIMENTOS
--------------------------------------------------------------------------------
type Path = { from: Vector3, time: number, at: (t: number) -> Vector3, dir: Vector3, out: Vector3, last: Vector3 }
local turning = true
local began, speed = 0, 0
local dir = V(0, 0, -1)
local wallNow: MovimentoV2.Wall? = nil
local usedWall: Vector3? = nil -- a mesma parede só vale de novo depois de pisar no chão ou saltar dela
local path: Path? = nil
local carry: { way: Vector3, rise: number?, till: number, from: number, kind: string }? = nil
local slideAt, wallAt, lostAt = -9, -9, 0
local wantSlide, slideHeld, pressedAt = false, false, -9
local falling, onAir, tilt = 0, false, 0

local function tell(kind: string)
	local char = player.Character
	if char then
		show(char, kind)
	end
	ManobraRequest:FireServer(kind)
end
local function start(mode: string, kind: string, hum: Humanoid, now: number)
	if Modo.Agora == "" then
		turning = hum.AutoRotate
	end
	Modo.Agora, began, carry = mode, now, nil
	hum.AutoRotate = false
	tell(kind)
end
local function finish(hum: Humanoid?, quiet: boolean?)
	if Modo.Agora == "" then
		return
	end
	local was = Modo.Agora
	Modo.Agora = ""
	path, wallNow = nil, nil
	if hum then
		hum.AutoRotate = turning
	end
	local now = os.clock()
	if was == "Desliza" then
		slideAt = now
		CameraFov.set("Desliza", 0, 6)
	elseif was == "Parede" then
		wallAt = now
	end
	if not quiet and (was == "Desliza" or was == "Parede") then
		tell("Fim")
	end
end
-- o corpo leva a velocidade para o ar, em vez de voltar na hora à velocidade de andar
local function throw(way: Vector3, rise: number?, time: number, kind: string)
	local now = os.clock()
	carry = { way = way, rise = rise, till = now + time, from = now, kind = kind }
end
local function face(root: BasePart, look: Vector3, at: Vector3?)
	local p = at or root.Position
	root.CFrame = CFrame.lookAt(p, p + look)
end

local function slide(root: BasePart, hum: Humanoid, now: number)
	local flat = root.AssemblyLinearVelocity * FLAT
	if now - slideAt < C.Deslizar.Cooldown or flat.Magnitude < C.Deslizar.MinSpeed or not can("Desliza") then
		return
	end
	dir, speed, lostAt = flat.Unit, math.min(flat.Magnitude + C.Deslizar.Kick, C.Deslizar.MaxSpeed), now
	start("Desliza", "Desliza", hum, now)
	CameraFov.set("Desliza", 8, 8)
end
local function roll(hum: Humanoid, way: Vector3, now: number)
	dir, speed = way, C.Rolar.Boost
	start("Rola", "Rola", hum, now)
end
local function follow(root: BasePart, hum: Humanoid, now: number, kind: string, look: Vector3, time: number, out: Vector3, at: (t: number) -> Vector3)
	path = { from = root.Position, time = time, at = at, dir = look, out = out, last = root.Position }
	start("Caminho", kind, hum, now)
end
local function feetOf(root: BasePart, hum: Humanoid): number
	return root.Position.Y - root.Size.Y / 2 - hum.HipHeight - (if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
end
local vaults = 0
local function tryVault(root: BasePart, hum: Humanoid, now: number, way: Vector3, pace: number): boolean
	local feet = feetOf(root, hum)
	local v = C.vault(world, root.Position, way, pace, feet)
	if not v then
		return false
	end
	local from, stand = root.Position, root.Position.Y - feet
	local far = ((v.land - from) * FLAT).Magnitude
	local time = math.clamp(far / math.max(pace * 1.15, 1), 0.3, 0.45)
	vaults = vaults % 3 + 1
	follow(root, hum, now, "Passa" .. vaults, way, time, way * pace, function(t)
		return C.over(from, v, t / time, stand)
	end)
	return true
end
local function tryLedge(root: BasePart, hum: Humanoid, now: number, way: Vector3): boolean
	local l = C.ledge(world, root.Position, way, root.Position.Y - feetOf(root, hum))
	if not l then
		return false
	end
	local pace = (root.AssemblyLinearVelocity * FLAT).Magnitude
	local kind = C.climbKind(pace, -falling)
	local climb = C.Subidas[kind]
	local from = root.Position
	follow(root, hum, now, kind, -l.normal, climb.Time, -l.normal * (if kind == "Rapida" then 16 else 4), function(t)
		return from:Lerp(C.hang(l, climb, t), math.clamp(t / 0.09, 0, 1)) -- as mãos chegam à beira em menos de um décimo de segundo
	end)
	return true
end

-- PULO: o MoveClient pergunta aqui antes de dar o pulo duplo. true = este pulo já foi usado
Modo.Pulo = function(): boolean
	local char, root, hum = body()
	local now = os.clock()
	local fresh = now - pressedAt > 0.12 -- segurando o espaço, o Roblox repete o pedido a cada quadro
	pressedAt = now
	if not char or not root or not hum then
		return false
	end
	if Modo.Agora == "Caminho" then
		return true
	elseif Modo.Agora == "Parede" and wallNow then
		if fresh and now - began > 0.1 then
			local w: MovimentoV2.Wall = wallNow
			finish(hum, true)
			throw(w.along * speed * 0.8 + w.normal * C.Parede.Out, C.Parede.Up, 0.55, "Salta")
			usedWall = w.normal
			wallAt = now
			tell(if w.side > 0 then "SaltaD" else "SaltaE")
		end
		return true
	elseif Modo.Agora == "Desliza" then
		if fresh then
			local keep = speed + C.Deslizar.JumpKeep
			finish(hum)
			throw(dir * math.min(keep, C.Deslizar.MaxSpeed), 50, 0.6, "Desliza")
		end
		return true
	end
	if not fresh or hum.FloorMaterial == Enum.Material.Air or not allowed(char, root, hum) or not idle(char) then
		return false
	end
	local flat = root.AssemblyLinearVelocity * FLAT
	if flat.Magnitude < C.Passar.MinSpeed then
		return false
	end
	refilter(char)
	if tryVault(root, hum, now, flat.Unit, flat.Magnitude) then
		return true
	elseif flat.Magnitude >= C.Longo.MinSpeed and can("Longo") and C.edge(world, root.Position, flat.Unit, feetOf(root, hum)) then
		throw(flat.Unit * C.Longo.Speed, C.Longo.Up, 2.5, "Longo")
		tell("Longo")
		CameraFov.punch(12, 0.8)
		return true
	end
	return false
end

RunService.Heartbeat:Connect(function(dt: number)
	local char, root, hum = body()
	local now = os.clock()
	if not char or not root or not hum then
		finish(hum, true)
		carry, onAir = nil, false
		return
	end
	if not allowed(char, root, hum) then
		finish(hum)
		carry, onAir, wantSlide = nil, false, false
		return
	end
	local mode = Modo.Agora
	if mode ~= "" and hum.AutoRotate then
		hum.AutoRotate = false
	end
	local velocity = root.AssemblyLinearVelocity
	local ground = hum.FloorMaterial ~= Enum.Material.Air
	refilter(char)

	-- caminhos marcados: por cima da mureta e subindo a beirada
	if mode == "Caminho" and path then
		local p: Path = path
		local t = now - began
		if t >= p.time then
			face(root, p.dir, p.at(p.time))
			root.AssemblyLinearVelocity = p.out
			finish(hum)
			falling, onAir, usedWall = 0, false, nil
		else
			local spot = p.at(t)
			local v = (spot - p.last) / math.max(dt, 1 / 240)
			p.last = spot
			face(root, p.dir, spot)
			root.AssemblyLinearVelocity = if v.Magnitude > 60 then v.Unit * 60 else v
		end
		return
	end

	local fell, landed = -falling, false
	if ground then
		landed = onAir
		onAir, falling = false, 0
		usedWall = nil
	else
		if not onAir then
			onAir, falling = true, 0
		end
		falling = math.min(falling, velocity.Y)
	end
	local move = hum.MoveDirection * FLAT
	local flat = velocity * FLAT

	-- impulso no ar (salto da parede, pulo longo, pulo do deslize)
	local c = carry
	if c then
		if ground and now - c.from > 0.15 then
			carry = nil
			if c.kind == "Longo" and move.Magnitude > 0.1 then
				roll(hum, move.Unit, now)
				return
			end
			tell("Fim")
		elseif now > c.till then
			carry = nil
		else
			local rise = velocity.Y
			if c.rise and now - c.from < 0.05 then
				rise = c.rise
			end
			if now - c.from > 0.12 and flat.Magnitude < c.way.Magnitude * 0.35 then
				carry = nil -- bateu em alguma coisa
			else
				root.AssemblyLinearVelocity = c.way + V(0, rise, 0)
			end
		end
	end

	if mode == "Rola" then
		if now - began > C.Rolar.Time then
			finish(hum)
		else
			face(root, dir)
			root.AssemblyLinearVelocity = dir * speed * (1 - 0.25 * (now - began) / C.Rolar.Time) + V(0, math.min(velocity.Y, 0), 0)
		end
		return
	elseif mode == "Desliza" then
		local hit = world.ray(root.Position, V(0, -5, 0))
		local up = if hit and hit.Normal.Y > 0.5 then hit.Normal else V(0, 1, 0)
		local along = (dir - up * dir:Dot(up)).Unit
		if move.Magnitude > 0.1 then -- dá para fazer curva, sem virar na hora
			dir = C.turn(dir, move.Unit, math.rad(C.Deslizar.Turn) * dt)
		end
		speed = C.slide(speed, -along.Y, dt)
		if ground then
			lostAt = now
		end
		local over = now - began > C.Deslizar.Time and not (slideHeld and along.Y < -0.08) -- numa ladeira, segurando a tecla, continua
		local front = world.ray(root.Position - V(0, 1, 0), dir * 2)
		if over or speed < C.Deslizar.EndSpeed or now - lostAt > 0.2 or (front and math.abs(front.Normal.Y) < 0.3 and front.Normal:Dot(dir) < -0.5) then
			finish(hum)
		else
			face(root, dir)
			root.AssemblyLinearVelocity = along * speed + V(0, if ground then -2 else velocity.Y - along.Y * speed, 0)
		end
		return
	elseif mode == "Parede" then
		local w = C.wall(world, root.Position, dir * C.Parede.MinSpeed, if wallNow then wallNow.side else nil)
		local t = now - began
		if w then
			wallNow, lostAt = w, now
			dir = w.along
		end
		if ground or t > C.Parede.Time or now - lostAt > C.Parede.Release or move.Magnitude < 0.1 or move:Dot(dir) < -0.2 then
			usedWall = if wallNow then wallNow.normal else nil
			finish(hum)
			return
		end
		local last = wallNow :: MovimentoV2.Wall
		local gone = (root.Position - last.at):Dot(last.normal)
		face(root, dir)
		root.AssemblyLinearVelocity = dir * speed - last.normal * math.clamp((gone - C.Parede.Gap) * C.Parede.Pull, -12, 12) + V(0, C.Parede.Rise - C.Parede.Gravity * t, 0)
		falling = 0
		return
	end

	if not idle(char) then
		return
	end
	local sprinting = player:GetAttribute("Sprinting") == true
	if landed and wantSlide and fell > C.Rolar.MinFall and flat.Magnitude > C.Rolar.MinSpeed then
		wantSlide = false
		roll(hum, flat.Unit, now)
		return
	end
	if ground then
		if wantSlide then
			wantSlide = false
			slide(root, hum, now)
		elseif sprinting and move.Magnitude > 0.1 and flat.Magnitude > C.Passar.MinSpeed and move.Unit:Dot(flat.Unit) > 0.8 then
			tryVault(root, hum, now, flat.Unit, flat.Magnitude)
		end
		return
	end
	-- no ar: primeiro a beirada, depois a parede
	if move.Magnitude > 0.1 and velocity.Y < 30 and falling > -C.Beirada.MaxFall and now - wallAt > 0.2 then
		if tryLedge(root, hum, now, move.Unit) then
			carry = nil
			return
		end
	end
	if sprinting and move.Magnitude > 0.1 and now - wallAt > 0.25 and velocity.Y < 40 and velocity.Y > -60 and can("ParedeE") then
		local w = C.wall(world, root.Position, flat)
		if w and move.Unit:Dot(w.along) > 0.4 and not (usedWall and usedWall:Dot(w.normal) > 0.8) and not world.ray(root.Position, V(0, -(C.Parede.MinHeight + 3), 0)) then
			wallNow, dir, lostAt = w, w.along, now
			speed = math.clamp(flat.Magnitude, C.Parede.MinSpeed, C.Parede.MaxSpeed)
			start("Parede", if w.side > 0 then "ParedeD" else "ParedeE", hum, now)
		end
	end
end)

-- a câmera deita um pouco enquanto se corre na parede
RunService:BindToRenderStep("MovimentoV2Camera", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
	local goal = if Modo.Agora == "Parede" and wallNow then wallNow.side * C.Parede.Tilt else 0
	tilt += (goal - tilt) * (1 - math.exp(-dt * 9))
	local camera = workspace.CurrentCamera
	if math.abs(tilt) > 0.05 and camera and not CameraCine.Active then
		camera.CFrame *= CFrame.Angles(0, 0, math.rad(tilt))
	end
end)

--------------------------------------------------------------------------------
-- TECLA E BOTÃO
--------------------------------------------------------------------------------
local askTurn = 0
local function ask()
	wantSlide, slideHeld = true, true
	askTurn += 1
	local turn = askTurn
	task.delay(C.Rolar.Window, function() -- apertou no ar e não caiu a tempo: o pedido vence
		if turn == askTurn then
			wantSlide = false
		end
	end)
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and (input.KeyCode == C.Deslizar.Key or input.KeyCode == C.Deslizar.Botao) then
		ask()
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == C.Deslizar.Key or input.KeyCode == C.Deslizar.Botao then
		slideHeld = false
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	slideHeld = false
end)
player.CharacterAdded:Connect(function()
	Modo.Agora, path, wallNow, carry, filteredAt = "", nil, nil, nil, -9
end)

if C.Ativo and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then -- celular: o botão só aparece correndo
	task.spawn(function()
		local combat = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD"):WaitForChild("CombatFrame")
		local b = Instance.new("TextButton")
		b.Name = "SlideButton"
		b.AnchorPoint, b.Position, b.Size = Vector2.new(1, 1), UDim2.new(1, -324, 1, -26), UDim2.fromOffset(58, 58)
		b.Text, b.AutoButtonColor, b.BackgroundTransparency = "", false, 1
		BarraDeArtes.ring(b, Ui.C.gold)
		HudArte.put(b, "trilha", 0.6)
		Ui.alive(b, nil, 1.08)
		b.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				ask()
			end
		end)
		b.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				slideHeld = false
			end
		end)
		local function sync()
			b.Visible = player:GetAttribute("Sprinting") == true
		end
		player:GetAttributeChangedSignal("Sprinting"):Connect(sync)
		sync()
		b.Parent = combat
	end)
end
