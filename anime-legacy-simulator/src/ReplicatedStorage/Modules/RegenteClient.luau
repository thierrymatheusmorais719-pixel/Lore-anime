--!strict
-- RegenteClient (ModuleScript) — ReplicatedStorage > Modules > RegenteClient
-- Junta pose, câmera, som, luz e efeito do poder Regente do Crepúsculo, nos mesmos tempos do servidor (Combat.Legiao).
-- Roda no CLIENTE de todos que estão vendo; a câmera de cinema é só de quem usou. Nada aqui dá dano.

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local LegiaoConfig = require(script.Parent:WaitForChild("LegiaoConfig"))
local LegiaoCorpo = require(script.Parent:WaitForChild("LegiaoCorpo"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local VfxRegente = require(script.Parent:WaitForChild("VfxRegente"))
local ArtesClient = require(script.Parent:WaitForChild("ArtesClient"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local ImpactFrames = require(script.Parent:WaitForChild("ImpactFrames"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit

local RegenteClient = { Power = "RegenteCrepusculo" }
local V = Vector3.new
local VIOLET = VfxRegente.Violet
local PANELS: { ImpactFrames.Panel } = { { Back = Color3.new(0, 0, 0), Ink = Color3.fromRGB(206, 150, 255), Time = 0.07 }, { Back = Color3.fromRGB(226, 196, 255), Ink = Color3.fromRGB(26, 8, 48), Time = 0.05 } }
local stage: ArtesClient.Stage
local reign: { [any]: number } = {} -- número da Soberania em curso de cada pessoa
local serial = 0
local inside: { [any]: boolean } = {} -- domínios que escurecem a MINHA tela

local function rootOf(who: any): BasePart?
	local model = stage.hero(who)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
local function near(pos: Vector3, reach: number): number
	local me = rootOf(Players.LocalPlayer)
	local camera = workspace.CurrentCamera
	local from = if me then me.Position elseif camera then camera.CFrame.Position else pos
	return math.clamp(1 - (from - pos).Magnitude / reach, 0, 1)
end
local function noise(pos: Vector3, name: string, volume: number, pitch: number)
	local k = near(pos, 240)
	if k > 0.02 then
		stage.sound(name, volume * k, pitch)
	end
end
local function rumble(pos: Vector3, power: number, time: number, reach: number)
	local k = near(pos, reach)
	if k > 0.05 then
		stage.shake(power * k, time)
		if CameraCine.Active then
			CameraCine.shake(power * k * 0.5, time)
		end
	end
end
local function act(who: any, name: string, legs: boolean): boolean
	return HeroMoves.play(stage.hero(who), LegiaoPoses.hero(name), LegiaoPoses.HeroTime[name], legs)
end
local function facing(pos: Vector3, dir: Vector3): (x: number, y: number, z: number) -> Vector3
	local face = CFrame.lookAt(pos, pos + dir)
	return function(x, y, z)
		return face:PointToWorldSpace(V(x, y, z))
	end
end
local function mood(who: any, on: boolean)
	inside[who] = if on then true else nil
	VfxRegente.dusk(next(inside) ~= nil, if on then 1.2 else 0.9)
end

type Scene = { who: any, mine: boolean, power: GameConfig.Power, tech: GameConfig.Technique?, ability: PowerConfig.Ability?, pos: Vector3, dir: Vector3 }
local PLAY: { [string]: (s: Scene) -> () } = {}

-- X: as mãos puxam a sombra do chão e o esquadrão sobe
function PLAY.Legiao(s)
	local tech = s.tech :: GameConfig.Technique
	act(s.who, "Legiao", true)
	noise(s.pos, "RegenteCarga", 0.6, 1.1)
	if s.mine then
		stage.punch(-5, tech.Charge)
		stage.notify(tech.Name .. "!", tech.Color)
	end
	task.delay(tech.Charge * 0.5, function()
		if kit.visible(s.pos) then
			local ground = s.pos + kit.GROUND + s.dir * 4
			kit.cracks(ground, 7, VIOLET, 6, 1.4)
			for i = 1, 4 do
				VfxRegente.rift(ground, ground + s.dir * 4 + V(-s.dir.Z, 0, s.dir.X) * (i - 2.5) * 5 + V(0, 0.5, 0), 0.3, 0.5)
			end
		end
	end)
	task.delay(tech.Charge, function()
		noise(s.pos, "RegenteOnda", 0.7, 1.15)
		rumble(s.pos, 1.1, 0.5, 90)
		if s.mine then
			stage.punch(7, 0.5)
		end
	end)
end

-- 1: aponta para o céu; o eclipse responde
function PLAY.ChamarVesper(s)
	local tech = s.tech :: GameConfig.Technique
	act(s.who, "ChamarVesper", true)
	noise(s.pos, "RegenteCarga", 0.7, 0.9)
	task.delay(tech.Charge, function() -- um rasgo sobe da mão até o eclipse
		local model = stage.hero(s.who)
		local hand = model and model:FindFirstChild("RightHand")
		if kit.visible(s.pos) then
			local from = if hand and hand:IsA("BasePart") then hand.Position else s.pos + V(0, 4, 0)
			local high = s.pos + s.dir * 9 + V(0, 62, 0)
			VfxRegente.rift(from, high, 0.7, 0.7)
			VfxRegente.rift(from, high, 0.35, 0.9)
			kit.flash(from, VIOLET, 1.4)
			kit.sparks(from, VfxRegente.Pale, 14, 22)
			VfxRegente.dial(s.pos + kit.GROUND, 5, 0.9)
		end
	end)
	if s.mine then
		stage.cutIn(tech.Name, "O guerreiro atende ao chamado", tech.Color)
		local at = facing(s.pos, s.dir)
		local c = tech.Charge
		CameraCine.play({ -- o gesto, o portal e a chegada: sobe, apanha a espada, corta e se ajoelha
			{ At = 0, Eye = at(-3.2, 0.4, -6.4), Look = at(0, 1.4, 0), Fov = 54, Cut = true },
			{ At = c - 0.02, Eye = at(-2.2, -1, -5.6), Look = at(0, 3, 0), Fov = 60 },
			{ At = c, Eye = at(6.5, 1.5, 0.5), Look = at(0, 2, -9), Fov = 62, Cut = true },
			{ At = c + 1.5, Eye = at(5, -1, -0.5), Look = at(0, 8, -9), Fov = 68 },
			{ At = c + 2.2, Eye = at(-5, 1, 0), Look = at(0, 3, -9), Fov = 60 },
			{ At = c + 3, Eye = at(-3.2, 2.4, 0.4), Look = at(0, 1.4, -9), Fov = 50 },
		}, c + 3)
	end
end

-- 2: fecha a mão e todos caem sobre o alvo
function PLAY.Cerco(s)
	act(s.who, "Cerco", false)
	VfxRegente.mark(s.pos) -- aqui `pos` é o alvo
	noise(s.pos, "RegentePortal", 0.8, 0.8)
	rumble(s.pos, 0.8, 0.3, 80)
	if s.mine then
		stage.punch(6, 0.35)
		stage.notify("Cerco das Horas!", (s.tech :: GameConfig.Technique).Color)
	end
end

-- G: a Soberania
function PLAY.Soberania(s)
	local tech = s.tech :: GameConfig.Technique
	serial += 1
	local mine = serial
	local who, pos, dir, charge = s.who, s.pos, s.dir, tech.Charge
	reign[who] = mine
	act(who, "Soberania", true)
	VfxRegente.awaken(function()
		local root = rootOf(who)
		return root and root.Position
	end, pos, charge)
	noise(pos, "RegenteCarga", 1, 0.75)
	rumble(pos, 0.5, charge, 90)
	if near(pos, tech.Radius * 2.2) > 0 then
		mood(who, true)
	end
	if s.mine then
		stage.face(dir)
		stage.rest(charge + 0.5)
		local at = facing(pos, dir)
		CameraCine.play({
			{ At = 0, Eye = at(-4.4, 2.2, -7), Look = at(0, 0.4, 0), Fov = 56, Cut = true }, -- aproxima e dá a volta
			{ At = charge * 0.42, Eye = at(3.4, 0.6, -5.4), Look = at(0, 0.6, 0), Fov = 46 },
			{ At = charge * 0.5, Eye = at(0.5, 1.5, -3.6), Look = at(0, 1.45, 0), Fov = 34, Cut = true }, -- os olhos acendem
			{ At = charge * 0.7, Eye = at(0.2, 1.7, -3.1), Look = at(0, 1.7, 0), Fov = 30, Roll = -3 },
			{ At = charge * 0.72, Eye = at(5, -1.8, -8.5), Look = at(0, 2.4, 0), Fov = 62, Cut = true }, -- de baixo, o corpo se ergue
			{ At = charge - 0.02, Eye = at(3.6, -1.9, -9.5), Look = at(0, 3.2, 0), Fov = 58, Roll = 4 },
			{ At = charge, Eye = at(-12, 6, -46), Look = at(0, 17, 0), Fov = 74, Cut = true }, -- a onda, os pilares e a legião
			{ At = charge + 1.25, Eye = at(13, 9, -48), Look = at(0, 15, 0), Fov = 76 },
			{ At = charge + 1.27, Eye = at(7.5, -0.6, -1), Look = at(0, 7, -10), Fov = 64, Cut = true }, -- Vésper apanha a espada
			{ At = charge + 2.2, Eye = at(5.5, 1, -1.5), Look = at(0, 3.4, -10), Fov = 58 },
			{ At = charge + 3, Eye = at(3.6, 2.4, 0.6), Look = at(0, 1.4, -10), Fov = 50 }, -- e se ajoelha
		}, charge + 3)
	end
	task.delay(charge * 0.5, function()
		if reign[who] == mine then
			noise(pos, "OlhoAtiva", 0.9, 0.8)
			local model = stage.hero(who)
			if kit.visible(pos) then
				VfxRegente.kindle(model)
			end
			local head = model and model:FindFirstChild("Head")
			if head and head:IsA("BasePart") and kit.visible(pos) then
				for _, side in ipairs({ -1, 1 }) do
					kit.sparks((head.CFrame * CFrame.new(side * 0.2, 0.12, -0.6)).Position, VfxRegente.Pale, 5, 5)
				end
			end
		end
	end)
	task.delay(charge, function()
		if reign[who] ~= mine then
			return
		end
		VfxRegente.dress(stage.hero(who), tech.Duration + 0.6)
		VfxRegente.wave(pos, tech.Radius)
		VfxRegente.arena(who, pos, dir, tech.Radius, LegiaoConfig.Arena.Time + 0.5)
		noise(pos, "RegenteOnda", 1, 0.8)
		noise(pos, "RegenteEclipse", 1, 1)
		rumble(pos, 2.4, 0.9, 170)
		task.delay(LegiaoConfig.Arena.Time + 0.5, mood, who, false)
		if s.mine then
			task.spawn(ImpactFrames.play, pos, PANELS)
			stage.cutIn(tech.Name, s.power.Name, tech.Color)
			stage.flash(VIOLET, 0.35)
		end
	end)
end

-- Z: um corte de braço inteiro
function PLAY.CortePoente(s)
	local a = s.ability :: PowerConfig.Ability
	act(s.who, "CortePoente", false)
	VfxRegente.sunset(s.pos, s.dir, a.Range, a.Size, a.Speed, a.CastTime)
	task.delay(a.CastTime, function()
		noise(s.pos, "RegenteCorte", 0.9, 0.75)
		rumble(s.pos, 0.8, 0.25, 60)
		if s.mine then
			stage.punch(6, 0.35)
			stage.notify(a.Name .. "!", VIOLET)
		end
	end)
end

-- V: puxa o sol para baixo
function PLAY.QuedaMeioDia(s)
	local a = s.ability :: PowerConfig.Ability
	local center = s.pos
	act(s.who, "QuedaMeioDia", true)
	if kit.visible(center) then
		VfxRegente.noon(center, a.Size, a.CastTime)
	end
	noise(center, "RegenteCarga", 0.9, 1)
	if s.mine then
		stage.cutIn(a.Name, s.power.Name, VIOLET)
		stage.punch(-8, a.CastTime)
		stage.rest(a.CastTime)
	end
	task.delay(a.CastTime, function()
		noise(center, "Slam", 1, 0.65)
		noise(center, "RegenteOnda", 1, 0.7)
		rumble(center, 2.4, 0.7, 150)
		if s.mine then
			ImpactFrames.play(center, PANELS)
			stage.punch(14, 0.7)
		end
	end)
end

-- devolve true quando o efeito é deste poder (o ClientController para ali)
function RegenteClient.play(who: any, mine: boolean, power: GameConfig.Power, kind: string, pos: Vector3, extra: any): boolean
	if power.Id ~= RegenteClient.Power then
		return false
	end
	if kind == "SoberaniaHora" then
		VfxRegente.hour(who, if type(extra) == "table" then extra else {})
		noise(pos, "RegenteHora", 0.55, 1)
		return true
	elseif kind == "SoberaniaFim" then
		if reign[who] then
			reign[who] = nil
			VfxRegente.endArena(who)
			if inside[who] then
				mood(who, false)
			end
			local model = stage.hero(who)
			local dressed = VfxRegente.dressed(model)
			VfxRegente.undress(model)
			if dressed then
				act(who, "Fim", false)
				noise(pos, "RegentePortal", 0.6, 0.7)
			end
		end
		return true
	end
	local run = PLAY[kind]
	if not run or typeof(extra) ~= "Vector3" then
		return false
	end
	local flat = extra * V(1, 0, 1)
	local scene: Scene = { who = who, mine = mine, power = power, tech = nil, ability = PowerConfig.ability(power.Id, kind), pos = pos, dir = if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1) }
	for _, tech in ipairs(power.Techniques or {}) do
		if tech.Id == kind then
			scene.tech = tech
		end
	end
	if mine then
		stage.face(scene.dir)
	end
	run(scene)
	return true
end

function RegenteClient.start(tools: ArtesClient.Stage)
	stage = tools
	LegiaoCorpo.start({
		noise = noise,
		rumble = rumble,
		impact = function(pos)
			if near(pos, 45) > 0 then
				task.spawn(ImpactFrames.play, pos, { PANELS[1] })
			end
		end,
	})
	-- monta as malhas antes da primeira invocação, assim que alguém do servidor estiver com o poder
	local warmed = false
	local function watch(who: Player)
		local function check()
			if not warmed and who:GetAttribute("EquippedPower") == RegenteClient.Power then
				warmed = true
				task.delay(3, LegiaoCorpo.preload)
			end
		end
		check()
		who:GetAttributeChangedSignal("EquippedPower"):Connect(check)
	end
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(who)
		reign[who] = nil
		VfxRegente.endArena(who)
		if inside[who] then
			mood(who, false)
		end
	end)
end

return RegenteClient
