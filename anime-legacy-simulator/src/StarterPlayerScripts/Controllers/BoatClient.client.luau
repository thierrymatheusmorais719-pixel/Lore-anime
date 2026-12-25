--!strict
-- BoatClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > BoatClient
-- Pilotagem do barco: W/S anda e dá ré, A/D vira, Shift corre, Espaço levanta. Montaria do mar: E salta. No celular usa o controle do Roblox.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))

local Ui = require(Modules:WaitForChild("FantasyUi"))
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Name = "BoatHUD"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -170) -- acima da barra de artes
panel.Size = UDim2.fromOffset(300, 74)
Ui.panel(panel, Ui.C.blue)
panel.Parent = gui
local function text(name: string, y: number, h: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(8, y)
	t.Size = UDim2.new(1, -16, 0, h)
	t.Font = Ui.FONT
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = ""
	t.Parent = panel
	return t
end
local speedText = text("Speed", 6, 38, Color3.new(1, 1, 1))
local hintText = text("Hint", 48, 18, Color3.fromRGB(150, 220, 255))

type Sailing = { cfg: BoatConfig.Boat, chassis: BasePart, seat: VehicleSeat, push: LinearVelocity, steer: AlignOrientation, yaw: number, speed: number, lean: number, leap: number?, rested: number } -- leap = segundos desde o começo do salto
local sailing: Sailing? = nil
local push = Vector3.zero
local AHEAD = 1 / 30 -- segundos: olha a onda logo à frente

-- salto da montaria: uma parábola; a altura e a inclinação são contadas quadro a quadro no Stepped
local function leap(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	local s = sailing
	local rule = s and s.cfg.Leap
	if s and rule and state == Enum.UserInputState.Begin and not s.leap and os.clock() >= s.rested and s.speed >= rule.MinSpeed then
		s.leap = 0
		s.rested = os.clock() + rule.Every
	end
	return Enum.ContextActionResult.Sink
end

local function refresh()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if sailing and sailing.seat == seat then
		return
	end
	if sailing and sailing.cfg.Leap then
		ContextActionService:UnbindAction("MountLeap")
	end
	sailing = nil
	local boat = seat and seat.Parent
	local chassis = boat and boat:FindFirstChild("Chassis")
	local push, steer = chassis and chassis:FindFirstChild("Push"), chassis and chassis:FindFirstChild("Steer")
	if seat and seat:IsA("VehicleSeat") and chassis and chassis:IsA("BasePart") and push and push:IsA("LinearVelocity") and steer and steer:IsA("AlignOrientation") then
		local look = chassis.CFrame.LookVector
		sailing = { cfg = BoatConfig.get(boat), chassis = chassis, seat = seat, push = push, steer = steer, yaw = math.atan2(-look.X, -look.Z), speed = 0, lean = 0, leap = nil, rested = 0 }
		local cfg = BoatConfig.get(boat)
		hintText.Text = if cfg.Leap then "Shift: correr   E: saltar   Espaço: descer" else "Shift: correr   M: mapa   Espaço: levantar"
		if cfg.Leap then -- no celular aparece um botão, só enquanto está montado
			ContextActionService:BindActionAtPriority("MountLeap", leap, true, 3000, BoatConfig.LeapKey)
			ContextActionService:SetTitle("MountLeap", "Saltar")
			ContextActionService:SetPosition("MountLeap", UDim2.new(1, -170, 1, -150))
		end
	end
	gui.Enabled = sailing ~= nil
end

RunService.Stepped:Connect(function(now: number, dt: number)
	refresh()
	local s = sailing
	if not s or s.chassis.Anchored then
		return
	end
	local cfg = s.cfg
	local throttle, turn = s.seat.ThrottleFloat, s.seat.SteerFloat
	local turbo = UserInputService:IsKeyDown(BoatConfig.TurboKey)
	local target = if throttle > 0 then throttle * (if turbo then cfg.TurboSpeed else cfg.MaxSpeed) else throttle * cfg.ReverseSpeed
	local rate = cfg.Acceleration * (if throttle == 0 then 0.7 else 1) * dt
	s.speed += math.clamp(target - s.speed, -rate, rate)
	-- bateu na praia ou numa pedra: não acumula velocidade contra ela
	local real = s.chassis.AssemblyLinearVelocity:Dot(s.chassis.CFrame.LookVector)
	if math.abs(real) < math.abs(s.speed) - 25 then
		s.speed = real + math.sign(s.speed) * 12
	end
	local grip = math.clamp(math.abs(s.speed) / 35, 0.25, 1) * (if s.speed < -1 then -1 else 1)
	s.yaw -= turn * cfg.TurnRate * grip * dt
	s.lean += (turn * math.clamp(s.speed / cfg.MaxSpeed, 0, 1.2) - s.lean) * math.min(1, dt * 4)
	-- balanço leve sempre; com velocidade, levanta a proa
	local wave = math.sin(now * 1.5)
	local pitch = math.rad(1.6 * cfg.Rock * math.sin(now * 1.1 + 1) + 3 * math.clamp(s.speed / cfg.TurboSpeed, 0, 1))
	local roll = math.rad(1.8 * cfg.Rock * wave)
	local heading = CFrame.Angles(0, s.yaw, 0)
	local shove = player:GetAttribute("Shove") -- empurrão do Kraken, vai perdendo a força
	if typeof(shove) == "Vector3" then
		push = shove
		player:SetAttribute("Shove", nil)
		s.speed *= 0.3
	end
	push *= math.max(0, 1 - dt * 1.6)
	local current = player:GetAttribute("Current") -- redemoinho do Kraken: puxa enquanto dura, sem tirar o leme
	local go = heading.LookVector * s.speed + push + (if typeof(current) == "Vector3" then current else Vector3.zero)
	local p = s.chassis.Position
	local height, rise = wave * 0.35 * cfg.Rock, 0
	if SeaWaves.On then -- acompanha a onda que está debaixo do casco
		local clock = workspace:GetServerTimeNow()
		local h, bow, side = SeaWaves.float(p, heading.LookVector, cfg.Length, cfg.Width, clock)
		local ahead = SeaWaves.float(p + go * AHEAD, heading.LookVector, cfg.Length, cfg.Width, clock + AHEAD)
		height += h
		rise = (ahead - h) / AHEAD -- velocidade com que a água sobe ali: o barco sobe junto, sem atraso
		pitch += bow
		roll += side
	end
	local rule = s.cfg.Leap
	if s.leap and rule then
		local t = s.leap + dt
		s.leap = if t < rule.Time then t else nil
		local k = math.min(t / rule.Time, 1)
		height = height * (1 - math.sin(k * math.pi)) + 4 * rule.Height * k * (1 - k)
		rise = 4 * rule.Height * (1 - 2 * k) / rule.Time
		pitch = pitch * 0.2 + 0.72 * math.cos(k * math.pi)
		roll *= 0.2
	end
	s.steer.CFrame = heading * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll - s.lean * cfg.Lean)
	local lift = math.clamp((SeaConfig.Water + cfg.Float + height - p.Y) * 8 + rise, -80, 80)
	-- borda do mar: não deixa passar
	local x = if math.abs(p.X) > SeaConfig.Half and go.X * p.X > 0 then 0 else go.X
	local z = if math.abs(p.Z) > SeaConfig.Half and go.Z * p.Z > 0 then 0 else go.Z
	s.push.VectorVelocity = Vector3.new(x, lift, z)
	speedText.Text = string.format("%d nós", math.floor(math.abs(real) * 0.5 + 0.5))
end)
