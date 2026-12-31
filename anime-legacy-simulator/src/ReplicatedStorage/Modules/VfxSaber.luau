--!strict
-- VfxSaber (ModuleScript) — ReplicatedStorage > Modules > VfxSaber
-- OS GOLPES DA SABER (Cavaleira), com os efeitos, os corpos e a Excalibur dos arquivos do dono do jogo (day1 a day4): peças em ReplicatedStorage > Modelos > Saber e
-- animações no AnimationSystem > SaberPack. Os segundos são os dos arquivos e batem com `Passos` e `Batidas` do PowerConfig. No Despertar as mesmas cenas ficam maiores.
-- Só desenho: dano, alcance e fortalecimento são do servidor (Elementos.Coreo). Roda só no CLIENTE.

local TweenService = game:GetService("TweenService")
local Audio = require(script.Parent:WaitForChild("Audio"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Pecas = require(script.Parent:WaitForChild("VfxPecas"))
local V, CF, ANG = K.V, K.CF, K.ANG
local rad = math.rad

local VfxSaber = {}
local SOLE = -0.3 -- o meio do corpo R6 fica um pouco mais alto que o do corpo do arquivo
local TIP = Espada.Grip * CF(0, -0.25, -4.75) -- onde o arquivo prende o efeito na lâmina
local CLAW = CF(-1.48868847, -0.110214233, 8.94961548, 0.800946653, -0.598735869, 0, 0.598735869, 0.800946653, 0, 0, 0, 1):Inverse() -- a inclinação do corte do dragão

local function limb(model: Model?, name: string): BasePart?
	local part = model and model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end
-- a mão do R6 é uma peça na ponta do braço que gira com o punho
local function hand(model: Model?, side: string): BasePart?
	return limb(model, side .. "Hand") or limb(model, side .. " Arm")
end
local function sizeOf(s: K.Scene): number
	return if s.ability.Awake then 1.3 else 1
end
-- o corpo de quem usou, em pé e virado para o golpe
local function body(s: K.Scene): CFrame
	local root = limb(s.model, "HumanoidRootPart")
	return K.aim(if root then root.Position else s.pos, s.dir)
end
local function hear(s: K.Scene): Vector3?
	return if s.mine then nil else body(s).Position
end
-- ainda é a mesma pessoa, de pé, com o mesmo lutador?
local function stands(s: K.Scene): boolean
	local model = s.model
	return model == nil or (model.Parent ~= nil and limb(model, "HumanoidRootPart") ~= nil)
end
local function make(s: K.Scene, name: string, cf: CFrame, life: number): Pecas.Peca?
	return Pecas.new("Saber", name, cf, life, sizeOf(s))
end

-- o corpo some e volta (day1): transparência só no desenho de cada um. Devolve quem faz voltar
local function vanish(model: Model?, time: number): () -> ()
	local list: { [BasePart | Decal]: number } = {}
	for _, d in ipairs(if model then model:GetDescendants() else {}) do
		if (d:IsA("BasePart") or d:IsA("Decal")) and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 then
			list[d] = d.Transparency
			TweenService:Create(d, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		end
	end
	return function()
		for d, was in pairs(list) do
			if d.Parent then
				TweenService:Create(d, TweenInfo.new(0.065, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = was }):Play()
			end
		end
		table.clear(list)
	end
end

--------------------------------------------------------------------------------
-- Z  CORTE DO DRAGÃO (day3)
--------------------------------------------------------------------------------
local function dragao(s: K.Scene)
	task.wait(0.175)
	local fx = make(s, "Dragonwound/fx", body(s), 2.4)
	Pecas.weld(fx, hand(s.model, "Right"), TIP)
	Pecas.on(fx, true)
	Audio.play("SaberCarga", 0.9, 1.15, hear(s))
	if fx then -- a luz pisca enquanto a lâmina junta energia
		task.spawn(function()
			for _ = 1, 10 do
				for _, l in ipairs(fx.lights) do
					l.Brightness = 1 + math.random() * 14
				end
				task.wait(0.065)
			end
			Pecas.shine(fx, 0.155)
		end)
	end
	task.wait(0.225)
	Pecas.emit(make(s, "Dragonwound/jump", body(s) * CF(0, -2.25 + SOLE, 0), 2.5))
	task.wait(0.475)
	if not stands(s) then
		return Pecas.on(fx, false)
	end
	local at = body(s) * CLAW
	local k = sizeOf(s)
	local wave = make(s, "Dragonwound/ProjSlash", at, 2)
	Pecas.emit(wave, 2)
	Pecas.follow(wave, function(t)
		return at * CF(0, 0, -20 * k * math.min(1, t / 0.15))
	end)
	task.delay(0.15, Pecas.thin, wave, 0.165)
	local cut = make(s, "Dragonwound/slash", at, 2.5)
	Pecas.emit(cut)
	Pecas.shine(cut, 0.145)
	Audio.play("SaberCorte", 1, 1, hear(s))
	K.hit(s, 1.1, nil, true)
	task.wait(0.15)
	Pecas.on(fx, false)
end

--------------------------------------------------------------------------------
-- X  MACHADOS DE LUZ (day1)
--------------------------------------------------------------------------------
local AXE = Espada.Grip * CF(0, -0.15, -2) * ANG(rad(180), 0, 0)
local function machados(s: K.Scene)
	local model = s.model
	if model then
		Espada.veil(model, 2.75)
	end
	local axes: { Pecas.Peca } = {}
	for _, side in ipairs({ "Right", "Left" }) do
		local axe = make(s, "LightAxes/RealAxe", body(s), 3.1)
		if axe then
			Pecas.weld(axe, hand(model, side), AXE)
			Pecas.on(axe, true)
			table.insert(axes, axe)
		end
	end
	local function flare() -- o brilho que faz os machados nascerem e sumirem
		for _, axe in ipairs(axes) do
			if not axe.gone then
				for name, at in pairs({ appear = CF(0, 0.4, 1), appearhandle = CF(0, 0, -2) * ANG(0, rad(180), 0) }) do
					local glow = make(s, "LightAxes/" .. name, axe.part.CFrame * at, 2)
					Pecas.emit(glow)
					Pecas.shine(glow, 0.225)
				end
			end
		end
	end
	Audio.play("SaberMachados", 0.9, 1, hear(s))
	task.wait(0.25)
	local gone = make(s, "LightAxes/disappear", body(s) * CF(0, -2 + SOLE, 0), 2.5)
	Pecas.emit(gone)
	Pecas.shine(gone, 0.225)
	local back = vanish(model, 0.075)
	for _, axe in ipairs(axes) do
		Pecas.on(axe, false)
		TweenService:Create(axe.part, TweenInfo.new(0.075), { Transparency = 1 }):Play()
	end
	task.wait(0.145)
	Audio.play("SaberRaio", 0.9, 1, hear(s))
	local trail = make(s, "LightAxes/trail", body(s), 1.2)
	Pecas.weld(trail, limb(model, "HumanoidRootPart"), CFrame.identity)
	Pecas.on(trail, true)
	Pecas.emit(trail, 3)
	task.wait(0.155)
	back() -- aconteça o que acontecer, o corpo volta
	Pecas.on(trail, false)
	local here = make(s, "LightAxes/reappear", body(s), 2.5)
	Pecas.emit(here)
	Pecas.shine(here, 0.225)
	for _, axe in ipairs(axes) do
		Pecas.on(axe, true)
		TweenService:Create(axe.part, TweenInfo.new(0.065), { Transparency = 0 }):Play()
	end
	flare()
	K.hit(s, 0.7, nil, true)
	Audio.play("SaberGiro", 1, 1, hear(s))
	task.wait(0.3)
	for _, axe in ipairs(axes) do
		Pecas.on(axe, true, 5.5) -- girando, sai muito mais luz
	end
	task.wait(0.533)
	K.hit(s, 0.9, nil, true)
	for _, axe in ipairs(axes) do
		Pecas.on(axe, true)
	end
	task.wait(0.2)
	for _, axe in ipairs(axes) do
		Pecas.on(axe, false)
		Pecas.shine(axe, 0.225)
	end
	task.wait(0.8)
	flare()
	for _, axe in ipairs(axes) do
		TweenService:Create(axe.part, TweenInfo.new(0.2), { Transparency = 1 }):Play()
	end
end

--------------------------------------------------------------------------------
-- C  CHAMA DA FORÇA (day2, FlameGrant)
--------------------------------------------------------------------------------
local function chama(s: K.Scene)
	task.wait(0.25)
	Audio.play("SaberChama", 0.9, 1, hear(s))
	local palm = hand(s.model, "Left")
	local start = make(s, "FlameGrant/granting", body(s), 2.6)
	if palm then
		Pecas.follow(start, function()
			return if palm.Parent then CF(palm.Position) * body(s).Rotation else nil
		end)
	end
	Pecas.on(start, true)
	Pecas.emit(start, 1)
	if s.mine then
		s.mine.punch(-8, 0.9)
	end
	task.wait(1.003)
	Pecas.on(start, false)
	Pecas.shine(start, 0.225)
	if not stands(s) then
		return
	end
	Audio.play("SaberChamaFim", 1, 1, hear(s))
	local over = make(s, "FlameGrant/grantanend", body(s), 2.6)
	Pecas.emit(over)
	Pecas.shine(over, 0.275)
	K.hit(s, 1, nil, true)
end

--------------------------------------------------------------------------------
-- V  ESTOCADA DE LUZ (day4)
--------------------------------------------------------------------------------
local PULL: { [string]: boolean } = { LMain = true, LSide = true, LParticle = true, RMain = true, RSide = true, RParticle = true }
local function estocada(s: K.Scene)
	task.wait(0.125)
	Audio.play("SaberEstocada", 1, 1, hear(s))
	if s.mine then
		s.mine.shake(1.6, 0.45)
		s.mine.impact(0.7, s.pos, Color3.fromRGB(116, 213, 255))
	end
	local floor = make(s, "LightThrust/initial", body(s) * CF(0, -2.4 + SOLE, 0), 2.6)
	Pecas.on(floor, true)
	Pecas.emit(floor)
	task.wait(0.125)
	local fx = make(s, "LightThrust/fx", body(s), 3.4)
	Pecas.weld(fx, hand(s.model, "Right"), TIP)
	Pecas.on(fx, true)
	task.wait(0.6415)
	Pecas.on(floor, false)
	Pecas.thin(floor, 0.35)
	Pecas.shine(floor, 0.225)
	if not stands(s) then
		return Pecas.on(fx, false)
	end
	Audio.play("SaberMergulho", 1, 1, hear(s))
	local chest = limb(s.model, "Torso") or limb(s.model, "UpperTorso")
	local spin = make(s, "LightThrust/SpinPart", body(s), 2.8)
	local turn = ANG(rad(90), 0, 0)
	Pecas.follow(spin, function()
		return if not chest then body(s) elseif chest.Parent then chest.CFrame * turn else nil
	end)
	Pecas.on(spin, true)
	Pecas.emit(spin, 1)
	if spin then -- os rastros se fecham na ponta enquanto ela mergulha
		for _, a in ipairs(spin.part:GetChildren()) do
			if a:IsA("Attachment") and PULL[a.Name] then
				TweenService:Create(a, TweenInfo.new(0.95, Enum.EasingStyle.Circular, Enum.EasingDirection.In), { Position = V(0, 0, -2) }):Play()
			end
		end
	end
	if s.mine then
		s.mine.punch(20, 0.9)
		s.mine.shake(0.8, 0.55)
	end
	task.wait(0.55)
	K.hit(s, 2, nil, true)
	Audio.play("SaberPouso", 1, 1, hear(s))
	Pecas.thin(spin, 0.35)
	if spin then
		local skin = spin.part:FindFirstChildWhichIsA("Decal", true)
		if skin then
			TweenService:Create(skin, TweenInfo.new(0.35, Enum.EasingStyle.Circular, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		end
	end
	task.wait(0.45)
	Pecas.on(spin, false)
	Pecas.shine(spin, 0.225)
	task.wait(0.2)
	Pecas.on(fx, false)
end

--------------------------------------------------------------------------------
-- F  VOTO DOURADO (day2, GoldenVow)
--------------------------------------------------------------------------------
local function voto(s: K.Scene)
	task.wait(0.25)
	Audio.play("SaberVoto", 0.9, 1, hear(s))
	local start = make(s, "GoldenVow/goldenstart", body(s), 2.8)
	Pecas.weld(start, hand(s.model, "Left"), CF(0, -0.5, 0))
	Pecas.on(start, true)
	task.wait(1.225)
	Pecas.on(start, false)
	Pecas.shine(start, 0.225)
	if not stands(s) then
		return
	end
	Audio.play("SaberVotoFim", 1, 1, hear(s))
	local sun = make(s, "GoldenVow/goldenvow", body(s) * CF(0, 7, 0), 3)
	Pecas.emit(sun)
	Pecas.shine(sun, 0.4)
	local aura = make(s, "GoldenVow/halfbakedvowaura", body(s), 5)
	Pecas.weld(aura, limb(s.model, "Torso") or limb(s.model, "UpperTorso"), CF(0, -0.6, 0))
	Pecas.on(aura, true)
	K.hit(s, 0.8, nil, true)
	task.wait(3)
	Pecas.on(aura, false)
end

VfxSaber.Draw = {} :: { [string]: K.Draw }
for slot, one in pairs({ Z = dragao, X = machados, C = chama, V = estocada, F = voto } :: { [string]: K.Draw }) do
	for _, stage in ipairs({ "Base", "Alta" }) do
		VfxSaber.Draw["Cavaleira" .. stage .. slot] = one
	end
end
function VfxSaber.preload()
	Pecas.preload("Saber")
end

return VfxSaber
