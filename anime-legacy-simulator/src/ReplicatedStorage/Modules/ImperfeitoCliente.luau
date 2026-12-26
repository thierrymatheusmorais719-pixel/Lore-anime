--!strict
-- ImperfeitoCliente (ModuleScript) — ReplicatedStorage > Modules > ImperfeitoCliente
-- O desenho do Guardião Imperfeito (tecla G do ArcoVoltaico): os ossos fecham em volta de quem chamou, acompanham os passos dele e socam a cada clique.
-- Roda no CLIENTE, para todos que estão vendo. Tempo, dano e defesa são do servidor (ImperfeitoCampo); aqui só se lê o atributo "ImperfeitoUntil".

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local GuardiaoOsso = require(script.Parent:WaitForChild("GuardiaoOsso"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new
local UP = Vector3.yAxis
local tech, arm = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco
local LILAC, PALE = Color3.fromRGB(170, 104, 255), Color3.fromRGB(230, 210, 255)

local ImperfeitoCliente = {}
ImperfeitoCliente.Scale = 1.35
export type Tools = { rest: (time: number) -> (), face: (dir: Vector3) -> () }
local tools: Tools? = nil
type Shown = { handle: GuardiaoOsso.Handle?, model: Model, on: boolean }
local shown: { [Player]: Shown } = {}
local me = Players.LocalPlayer

function ImperfeitoCliente.left(who: Player): number
	return ((who:GetAttribute("ImperfeitoUntil") or 0) :: number) - workspace:GetServerTimeNow()
end
function ImperfeitoCliente.riding(who: Player): boolean
	return shown[who] ~= nil and ImperfeitoCliente.left(who) > 0
end

local function dismiss(who: Player)
	local s = shown[who]
	if s then
		s.on = false -- o lugar vira nil e os ossos se desfazem sozinhos
		shown[who] = nil
	end
end

-- põe os ossos em volta do dono. `blow` = segundos até os braços fecharem
local function raise(who: Player, blow: number)
	local model = who.Character
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if shown[who] or not model or not root or not root:IsA("BasePart") then
		return
	end
	local s: Shown = { model = model, on = true }
	shown[who] = s
	local born = os.clock()
	s.handle = GuardiaoOsso.show(function()
		if not s.on or who.Character ~= model or not root.Parent or (os.clock() - born > 1 and ImperfeitoCliente.left(who) <= 0) then
			return nil
		end
		local look = root.CFrame.LookVector * V(1, 0, 1)
		local dir = if look.Magnitude > 0.05 then look.Unit else V(0, 0, -1)
		local feet = root.Position + kit.GROUND
		return CFrame.lookAt(feet, feet + dir) * CF(0, 0, GuardiaoOsso.back())
	end, ImperfeitoCliente.Scale, blow, tech.Duration + 0.5)
end

-- a tecla G, já aceita pelo servidor
function ImperfeitoCliente.call(who: Player, pos: Vector3, dir: Vector3)
	local mine = who == me
	local where = if mine then nil else pos
	local feet = pos + kit.GROUND
	Audio.play("SusanooImperfeito", 1, 1, where)
	kit.flash(feet + UP * 4, PALE, 6)
	kit.groundRing(feet + UP * 0.3, LILAC, 30, 0.6, 1.4)
	kit.cracks(feet, 20, LILAC, 7, 2.2)
	kit.rocks(feet, 11, 8, 2)
	kit.blaze(feet, 9, 15, LILAC, PALE, 0.9)
	raise(who, tech.Charge)
	if mine and tools then
		tools.face(dir)
		tools.rest(tech.Charge + 0.3)
	end
	task.delay(tech.Charge, function()
		if not shown[who] then
			return
		end
		Audio.play("Slam", 0.9, 0.7, where)
		kit.groundRing(feet + UP * 0.3, PALE, tech.Radius, 0.5, 1.6)
		kit.dust(feet, tech.Radius * 0.8, kit.soil(feet).color)
		kit.debris(feet, 12, 8, 40, 1.4)
		VfxFormas.windDome(feet + UP * 6, tech.Radius, 5, 3, PALE, 0.6)
		if mine then
			CameraCine.shake(0.9, 0.35)
		end
	end)
end

-- um clique: o braço da vez (1 = o de carne, 2 = o de osso)
function ImperfeitoCliente.punch(who: Player, pos: Vector3, dir: Vector3, step: number)
	local s = shown[who]
	local mine = who == me
	if s and s.handle then
		s.handle.punch(step)
	end
	if mine and tools then
		tools.face(dir)
		tools.rest(arm.Every + 0.02)
	end
	local model = who.Character
	if model then -- o dono soca junto: puxa o ombro e solta o braço
		local side = if step == 1 then "Right" else "Left"
		local other, s1 = if step == 1 then "Left" else "Right", if step == 1 then 1 else -1
		HeroMoves.play(model, function(t)
			local pull, throw = math.clamp(t / (arm.Hit * 0.55), 0, 1), math.clamp((t - arm.Hit * 0.6) / (arm.Hit * 0.4), 0, 1) ^ 2
			return { Waist = V(-8 * throw, s1 * (-34 * pull + 74 * throw), 0), Neck = V(0, s1 * (24 * pull - 52 * throw), 0),
				[side .. "Shoulder"] = V(-50 * pull + 140 * throw, 0, s1 * 14 * (pull - throw)), [side .. "Elbow"] = V(95 * pull - 90 * throw, 0, 0),
				[other .. "Shoulder"] = V(48 * pull - 70 * throw, 0, -s1 * 12), [other .. "Elbow"] = V(70, 0, 0),
				RightHip = V(-10 * throw, 0, 4), LeftHip = V(12 * throw, 0, -4) }
		end, arm.Hit + 0.22, true)
	end
	local where = if mine then nil else pos
	Audio.play("Vento", 0.5, 0.9, where)
	task.delay(arm.Hit, function()
		if shown[who] ~= s or not s then
			return
		end
		local goal = VfxFormas.land(pos + kit.GROUND + dir * (arm.Reach - 8), 14)
		Audio.play("Impact", 0.8, 0.7, where)
		kit.flash(goal + UP * 3, PALE, 3)
		kit.groundRing(goal + UP * 0.3, LILAC, 16, 0.45, 1.1)
		kit.dust(goal, 12, kit.soil(goal).color)
		kit.debris(goal, 6, 5, 34, 1.1)
		if mine then
			CameraCine.shake(0.45, 0.22)
		end
	end)
end

local function watch(who: Player)
	local function check()
		if ImperfeitoCliente.left(who) <= 0 then
			dismiss(who)
			return
		end
		task.delay(0.5, function() -- quem entrou agora no servidor vê os ossos já em volta
			if ImperfeitoCliente.left(who) > 0.5 then
				raise(who, 0.5)
			end
		end)
	end
	who:GetAttributeChangedSignal("ImperfeitoUntil"):Connect(check)
	who.CharacterRemoving:Connect(function()
		dismiss(who)
	end)
	if ImperfeitoCliente.left(who) > 0 then
		task.spawn(function()
			GuardiaoOsso.preload()
			check()
		end)
	end
end
function ImperfeitoCliente.start(given: Tools)
	tools = given
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(dismiss)
end

return ImperfeitoCliente
