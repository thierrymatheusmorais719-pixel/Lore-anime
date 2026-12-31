--!strict
-- Espada (ModuleScript) — ReplicatedStorage > Modules > Espada
-- A luta de quem usa espada (GameConfig.Powers com Weapon = "Espada"): a katana na mão, as poses de cada corte, o rastro que segue a
-- lâmina de verdade e as faíscas quando ela raspa numa parede ou no chão. Roda no CLIENTE de cada um; dano e tempo são do servidor.

local Players = game:GetService("Players")
local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local PoseChao = require(script.Parent:WaitForChild("PoseChao"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local AnimationConfig = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))

local Espada = {}
local V, P = Vector3.new, PosePoderes.P
Espada.Grip = CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(-55), 0, 0) -- como o punho segura o cabo: a lâmina segue a linha do braço
Espada.Length = 4.4 -- studs da guarda até a ponta

--------------------------------------------------------------------------------
-- A KATANA: cabo trançado, guarda redonda e lâmina curva com o fio aceso
--------------------------------------------------------------------------------
type Sword = { veil: number?, model: Model, tip: Attachment, base: Attachment, trails: { Trail }, till: number, sparkAt: number, drawn: { BasePart }?, resting: { BasePart }? } -- drawn / resting: espada de saque, na mão ou na bainha
local swords: { [Model]: Sword } = setmetatable({}, { __mode = "k" }) :: any

local function piece(model: Model, hand: BasePart, name: string, shape: Enum.PartType, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame, shine: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape, p.Material, p.Color, p.Size = shape, material, color, size
	p.Reflectance = shine or 0
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = hand.CFrame * cf
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = hand, p, cf
	w.Parent = p
	p.Parent = model
	return p
end

-- peça da espada reta: malha pintada (tools/fauna/sabre.py), presa em `host` com a guarda ou a boca da bainha em `cf`
local function mesh(model: Model, host: BasePart, name: string, cf: CFrame, shine: number): BasePart
	local p, size, center = VfxMalha.copy(name)
	local part = p :: BasePart
	part.Name, part.Material, part.Reflectance = name, Enum.Material.SmoothPlastic, shine
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless, part.Anchored = false, false, false, true, false
	part.Size = size
	local c0 = cf * CFrame.new(center)
	part.CFrame = host.CFrame * c0
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = host, part, c0
	w.Parent = part
	part.Parent = model
	return part
end

-- ESPADAS DO ARQUIVO do dono do jogo (Modelos > IchigoEspadas) no lugar da katana: a normal e a do Despertar. No espaço da malha: Cabo = onde a mão segura,
-- Fura = para onde a lâmina vai, Fio = o lado que corta, Longa = da mão até a ponta
Espada.Skins = { Umbral = { "Selada", "Bankai" }, Cavaleira = { "Excalibur", "Excalibur" }, Berserque = { "Matador", "Matador" } } :: { [string]: { string } }
local SKIN: { [string]: { Cabo: Vector3, Fura: Vector3, Fio: Vector3, Longa: number } } = {
	Selada = { Cabo = V(-2.09, 1.54, 0), Fura = V(0.805, -0.593, 0), Fio = V(-0.593, -0.805, 0), Longa = 5.6 },
	Bankai = { Cabo = V(0, -2.5, 0), Fura = V(0, 1, 0), Fio = V(-1, 0, 0), Longa = 5.7 },
}
-- estas já vêm no espaço da mão (lâmina para -Z, fio para -Y): { modelo, de que pasta, da mão até a ponta }
local INHAND: { [string]: { any } } = { Excalibur = { "Excalibur", "Saber", 7.9 }, Matador = { "Matador", "GutsCorpo", 9 } }
local function skinned(model: Model, hand: BasePart, grip: CFrame, name: string): CFrame?
	local whole = INHAND[name]
	if whole then
		local from = Modelos.find(whole[2], 2)
		local pieces = from and from:FindFirstChild(whole[1])
		if not pieces then
			return nil
		end
		for _, mold in ipairs(pieces:GetChildren()) do
			local part = mold:Clone() :: BasePart
			local c0 = grip * part.CFrame
			part.Anchored, part.CFrame = false, hand.CFrame * c0
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = hand, part, c0
			w.Parent = part
			part.Parent = model
		end
		return grip * CFrame.new(0, 0, -whole[3])
	end
	local shelf = Modelos.find("IchigoEspadas", 2)
	local mold = shelf and shelf:FindFirstChild(name)
	local blade = mold and mold:FindFirstChild("Lamina")
	if not blade then
		return nil
	end
	local rule = SKIN[name]
	local part = blade:Clone() :: BasePart
	for _, d in ipairs(part:GetDescendants()) do
		if d:IsA("Trail") then
			d:Destroy() -- na luta quem risca o ar é o rastro da lâmina do jogo
		end
	end
	local c0 = grip * CFrame.fromMatrix(rule.Cabo, rule.Fura:Cross(rule.Fio), -rule.Fio, -rule.Fura):Inverse()
	part.Anchored, part.CFrame = false, hand.CFrame * c0
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = hand, part, c0
	w.Parent = part
	part.Parent = model
	return grip * CFrame.new(0, 0, -rule.Longa)
end

-- a mão fecha em volta do cabo; a lâmina sai para a frente do punho (-Z da mão)
-- `sheath` = espada reta que mora numa bainha nas costas e só aparece na mão enquanto corta
function Espada.build(char: Model, color: Color3, glow: Color3, sheath: boolean?, skin: string?): Sword?
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") -- no R6 a mão é a ponta do braço
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Katana"
	local grip = if hand.Name == "Right Arm" then CFrame.new(0, 0.12 - hand.Size.Y / 2, 0) * Espada.Grip else Espada.Grip
	local ink, wrap, gold = Color3.fromRGB(28, 30, 40), color:Lerp(Color3.new(0, 0, 0), 0.45), Color3.fromRGB(214, 172, 92)
	local fine = sheath and VfxMalha.has("SabreBainha") and VfxMalha.has("SabreCabo") and VfxMalha.has("SabreLamina")
	local cf = grip * CFrame.new(0, 0, -0.44)
	local custom = if skin then skinned(model, hand, grip, skin) else nil
	if custom then
		cf = custom
	elseif fine then
		mesh(model, hand, "SabreLamina", cf, 0.14)
		mesh(model, hand, "SabreCabo", cf, 0)
		cf *= CFrame.new(0, 0, -Espada.Length)
	else
		piece(model, hand, "Cabo", Enum.PartType.Block, Enum.Material.Fabric, ink, V(0.2, 0.28, 1.5), grip * CFrame.new(0, 0, 0.35))
		for i = 0, 4 do -- trança do cabo
			piece(model, hand, "Tranca", Enum.PartType.Block, Enum.Material.Fabric, wrap, V(0.24, 0.32, 0.12), grip * CFrame.new(0, 0, -0.2 + i * 0.27) * CFrame.Angles(math.rad(if i % 2 == 0 then 24 else -24), 0, 0))
		end
		piece(model, hand, "Pomo", Enum.PartType.Block, Enum.Material.Metal, gold, V(0.26, 0.34, 0.12), grip * CFrame.new(0, 0, 1.12))
		piece(model, hand, "Guarda", Enum.PartType.Cylinder, Enum.Material.Metal, if sheath then ink else gold, if sheath then V(0.1, 0.4, 0.4) else V(0.1, 0.82, 0.82), grip * CFrame.new(0, 0, -0.44) * CFrame.Angles(0, math.rad(90), 0))
		piece(model, hand, "Colar", Enum.PartType.Block, Enum.Material.Metal, gold, V(0.13, 0.34, 0.2), grip * CFrame.new(0, 0, -0.58))
		local steps = 7
		cf = grip * CFrame.new(0, 0, -0.62)
		local long = Espada.Length / steps
		for i = 1, steps do -- a curva da lâmina: cada pedaço vira um pouco para cima
			cf *= CFrame.Angles(math.rad(if sheath then 0 else 1.7), 0, 0)
			local last = i == steps
			local tall = 0.34 - i * 0.012
			local mid = cf * CFrame.new(0, 0, -long / 2)
			if last then -- ponta em bisel
				local tip = piece(model, hand, "Ponta", Enum.PartType.Block, Enum.Material.Metal, Color3.fromRGB(222, 230, 240), V(0.07, tall * 0.72, long * 0.9), mid * CFrame.new(0, tall * 0.1, 0) * CFrame.Angles(math.rad(9), 0, 0), 0.25)
				tip.Name = "Ponta"
			else
				piece(model, hand, "Lamina", Enum.PartType.Block, Enum.Material.Metal, Color3.fromRGB(206, 216, 230), V(0.09, tall, long * 1.04), mid, 0.25)
			end
			piece(model, hand, "Fio", Enum.PartType.Block, Enum.Material.Neon, glow, V(0.035, 0.05, long * (if last then 0.8 else 1.04)), mid * CFrame.new(0, -tall / 2, 0)) -- o fio fica embaixo: é o lado que corta
			cf *= CFrame.new(0, 0, -long)
		end
	end
	local base, tip = Instance.new("Attachment"), Instance.new("Attachment")
	base.Name, tip.Name = "LaminaBase", "LaminaPonta"
	base.CFrame, tip.CFrame = grip * CFrame.new(0, 0, -1.2), cf
	base.Parent, tip.Parent = hand, hand
	local trails = {}
	for order = 1, 2 do -- o rastro: uma folha larga na cor do poder e o brilho perto da ponta
		local t = Instance.new("Trail")
		t.Name = "RastroLamina"
		t.Attachment0, t.Attachment1 = tip, base
		t.Color = ColorSequence.new(if order == 1 then color else Color3.new(1, 1, 1), color)
		t.Lifetime = if order == 1 then 0.22 else 0.1
		t.MinLength = 0.03
		t.LightEmission, t.LightInfluence = 0.7, 0
		t.Transparency = if order == 1 then NumberSequence.new(0.35, 1) else NumberSequence.new(0.2, 1)
		t.Enabled = false
		t.Parent = model
		trails[order] = t
	end
	model.Parent = char
	local sword: Sword = { model = model, tip = tip, base = base, trails = trails, till = 0, sparkAt = 0 }
	local back = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if sheath and back and back:IsA("BasePart") then
		local drawn: { BasePart } = {}
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") then
				table.insert(drawn, p)
			end
		end
		-- atravessada na cintura, por trás, com o cabo saindo do lado direito
		local at = CFrame.new(0, -0.62, 0.72) * CFrame.Angles(0, 0, math.rad(-20)) * CFrame.Angles(0, math.rad(90), 0)
		if fine then
			at *= CFrame.new(0, 0, 1.75)
			mesh(model, back, "SabreBainha", at, 0.06)
			sword.resting = { mesh(model, back, "SabreCabo", at * CFrame.new(0, 0, 0.03), 0) }
		else
			piece(model, back, "Bainha", Enum.PartType.Block, Enum.Material.SmoothPlastic, Color3.fromRGB(24, 26, 36), V(0.2, 0.38, 3.9), at * CFrame.new(0, 0, -0.5))
			piece(model, back, "Ponteira", Enum.PartType.Block, Enum.Material.Metal, Color3.fromRGB(150, 158, 176), V(0.23, 0.42, 0.3), at * CFrame.new(0, 0, -2.4))
			piece(model, back, "Cordao", Enum.PartType.Block, Enum.Material.Fabric, Color3.fromRGB(96, 66, 150), V(0.26, 0.46, 0.34), at * CFrame.new(0, 0, 0.9))
			local hilt = piece(model, back, "CaboNaBainha", Enum.PartType.Block, Enum.Material.Fabric, ink, V(0.2, 0.28, 1.3), at * CFrame.new(0, 0, 2.2))
			sword.resting = { hilt }
		end
		sword.drawn = drawn
	end
	swords[char] = sword
	Espada.show(sword, false)
	return sword
end

-- espada de saque: na mão (true) ou na bainha (false)
function Espada.show(s: Sword, out: boolean)
	for _, p in ipairs(s.drawn or {}) do
		p.Transparency = if out then 0 else 1
	end
	for _, p in ipairs(s.resting or {}) do
		p.Transparency = if out then 1 else 0
	end
end
Espada.Rest = 2.4 -- segundos na mão depois do último corte

-- esconde a espada da mão por `time` segundos: o golpe ou a cena está usando a própria
function Espada.veil(char: Model, time: number)
	local s = swords[char]
	if not s then
		return
	end
	local till = os.clock() + time
	s.veil = math.max(s.veil or 0, till)
	for _, p in ipairs(s.model:GetChildren()) do
		if p:IsA("BasePart") then
			p.Transparency = 1
		end
	end
	task.delay(time, function()
		if s.veil == till and s.model.Parent then
			s.veil = nil
			for _, p in ipairs(s.model:GetChildren()) do
				if p:IsA("BasePart") then
					p.Transparency = 0
				end
			end
		end
	end)
end

function Espada.drop(char: Model)
	local s = swords[char]
	if s then
		swords[char] = nil
		s.model:Destroy()
		s.tip:Destroy()
		s.base:Destroy()
	end
end
function Espada.has(char: Model?): boolean
	return char ~= nil and swords[char] ~= nil
end

-- a mão que segura e, dentro dela, o começo e a ponta da lâmina
function Espada.blade(char: Model?): (BasePart?, CFrame, CFrame)
	local s = char and swords[char]
	local hand = s and s.tip.Parent :: BasePart?
	if not s or not hand then
		return nil, CFrame.new(), CFrame.new()
	end
	return hand, s.base.CFrame, s.tip.CFrame
end

-- acende o rastro da lâmina por `time` segundos; faíscas onde ela encostar em algo sólido
function Espada.swing(char: Model?, time: number)
	local s = char and swords[char]
	if not char or not s then
		return
	end
	local fresh = os.clock() >= s.till
	s.till = math.max(s.till, os.clock() + time)
	for _, t in ipairs(s.trails) do
		t.Enabled = true
	end
	Espada.show(s, true)
	if not fresh then
		return -- já há alguém cuidando deste rastro
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, name in ipairs({ "Enemies", "LocalFx" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, who in ipairs(Players:GetPlayers()) do
		if who.Character then
			table.insert(skip, who.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	task.spawn(function()
		while os.clock() < s.till and s.model.Parent do
			local hand = s.tip.Parent :: BasePart? -- no R6 é o braço
			if hand and os.clock() > s.sparkAt and kit.visible(hand.Position) then
				local from, to = (hand.CFrame * s.base.CFrame).Position, (hand.CFrame * s.tip.CFrame).Position
				local hit = workspace:Raycast(from, to - from, params)
				if hit then
					s.sparkAt = os.clock() + 0.09
					kit.sparks(hit.Position, Color3.fromRGB(255, 214, 130), 9, 26)
				end
			end
			task.wait(0.03)
		end
		for _, t in ipairs(s.trails) do
			t.Enabled = false
		end
		if s.drawn then -- volta para a bainha se ninguém cortar de novo
			local last = s.till
			task.wait(Espada.Rest)
			if s.till == last and swords[char] == s then
				Espada.show(s, false)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- A LUTA: seis cortes diferentes, nos mesmos tempos do GameConfig.Chain. Chaves { fração do golpe, pose, corte }
--------------------------------------------------------------------------------
-- punho da espada: X positivo leva a ponta para cima, negativo para a frente e para baixo
local GUARD = P(20, 16, V(-6, -24, 0), V(2, 20, 0), V(46, 14, 6), 62, V(40, 44, 0), 66, { rw = V(34, 0, 0) })
local CUTS: { { any } } = {
	-- 1 DIAGONAL: do ombro direito ao quadril esquerdo
	{ { 0.16, P(20, 14, V(4, -42, 0), V(0, 36, 0), V(148, -20, 34), 70, V(30, 20, -20), 50, { rw = V(50, 0, 0) }) },
		{ 0.4, P(28, 26, V(-22, 34, 0), V(12, -28, 0), V(62, 44, 0), 8, V(-30, 0, -30), 40, { rw = V(-18, 0, 0), ahead = 0.3 }), true },
		{ 1, P(24, 22, V(-18, 44, 0), V(10, -36, 0), V(40, 56, 0), 22, V(-24, 0, -26), 46, { rw = V(-10, 0, 0), ahead = 0.3 }) } },
	-- 2 HORIZONTAL: volta de esquerda para a direita, na altura do peito
	{ { 0.14, P(26, 20, V(-14, 56, 0), V(6, -48, 0), V(80, 70, 0), 58, V(-10, 0, -24), 50, { rw = V(0, -30, 0) }) },
		{ 0.4, P(28, -26, V(-10, -44, 0), V(6, 38, 0), V(88, -54, 40), 4, V(-34, 0, -40), 30, { rw = V(-22, 0, 0), ahead = 0.4 }), true },
		{ 1, P(24, -22, V(-6, -52, 0), V(4, 44, 0), V(76, -60, 50), 20, V(-26, 0, -34), 40, { rw = V(-22, 10, 0), ahead = 0.4 }) } },
	-- 3 VERTICAL: duas mãos no alto e a espada desce até o chão
	{ { 0.24, P(10, 14, V(16, 0, 0), V(6, 0, 0), V(172, 10, 4), 60, V(168, -14, 0), 70, { rw = V(40, 0, 0), up = 0.25 }) },
		{ 0.46, P(38, 30, V(-40, 4, 0), V(30, 0, 0), V(58, 10, 0), 6, V(56, 24, 0), 18, { rw = V(14, 0, 0), ahead = 0.5 }), true },
		{ 1, P(36, 28, V(-34, 4, 0), V(26, 0, 0), V(50, 10, 0), 14, V(48, 24, 0), 26, { rw = V(18, 0, 0), ahead = 0.5 }) } },
	-- 5 ASCENDENTE: a ponta raspa o chão e sobe, levantando o inimigo
	{ { 0.2, P(46, 20, V(-34, -46, 0), V(24, 36, 0), V(-20, 0, 30), 24, V(50, 30, 0), 40, { rw = V(-40, 0, 0) }) },
		{ 0.44, P(6, 18, V(18, 30, 0), V(-20, -20, 0), V(164, 6, 10), 6, V(-34, 0, -40), 24, { rw = V(-30, 0, 0), up = 0.55, ahead = 0.3 }), true },
		{ 1, P(12, 16, V(14, 34, 0), V(-14, -26, 0), V(150, 14, 14), 24, V(-26, 0, -34), 34, { rw = V(-24, 0, 0), ahead = 0.3 }) } },
}
-- 4 RAJADA: estocadas e cortes curtos alternados
local FLURRY = PosePoderes.Flurry -- estocadas e cortes curtos alternados
local FINAL: { any } = {
	{ 0.3, P(50, 14, V(-46, -40, 0), V(24, 34, 0), V(-30, -10, 24), 60, V(30, 60, 0), 80, { rw = V(-30, 0, 0) }) },
	{ 0.72, P(20, 0, V(18, -20, 0), V(8, 14, 0), V(178, 0, 8), 46, V(172, -20, 0), 56, { rw = V(50, 0, 0), up = 4.6, root = V(-10, 0, 0), lh = V(60, 0, -6), lk = 90, rh = V(20, 0, 6), rk = 70 }) },
	{ 1, P(56, 26, V(-52, 6, 0), V(36, 0, 0), V(50, 10, 0), 4, V(48, 26, 0), 16, { rw = V(38, 0, 0), ahead = 0.8 }), true },
	{ 1.55, P(52, 24, V(-44, 8, 0), V(32, 0, 0), V(42, 10, 0), 12, V(40, 26, 0), 24, { rw = V(38, 0, 0), ahead = 0.7 }) },
}

-- jeito de lutar: Cuts = golpes 1, 2, 3 e 5; Flurry = rajada; Final = o sexto (tempos até 1 = antes do impacto, depois em segundos)
-- Clips = animação de cada golpe no R6; sem ela, a dos espadachins (Espada.Clips). Livre = os Clips valem de mãos vazias
export type Luta = { Clips: { string }?, Livre: boolean?, Guard: BanditPose.Pose, Cuts: { { any } }, Flurry: { BanditPose.Pose }, Final: { any } }
local OWN: Luta = { Guard = GUARD, Cuts = CUTS, Flurry = FLURRY :: any, Final = FINAL }
local seated: { [any]: boolean } = {}
local function seatAll(l: Luta)
	seated[l] = true
	for _, list in ipairs(l.Cuts) do
		for _, key in ipairs(list) do
			PoseChao.seat(key[2])
		end
	end
	for _, pose in ipairs(l.Flurry) do
		PoseChao.seat(pose)
	end
	for _, i in ipairs({ 1, 3, 4 }) do -- o segundo é no ar
		PoseChao.seat(l.Final[i][2])
	end
	PoseChao.seat(l.Guard)
end

-- no R6, quem tem espada na mão corta com as animações do dono do jogo (AnimationSystem > KatanaPack, do katanashit2), uma por golpe da sequência.
-- As de antes continuam no EspadaPack (Espada1 a Espada6): para voltar, é só trocar os nomes aqui
Espada.Clips = { "Katana1", "Katana2", "Katana3", "Katana4", "Katana5", "Katana6" }
Espada.CutTime = 0.42
-- pose do golpe `step` da sequência no segundo t (mesma conta do HeroPose.golpe); sem `style`, a luta de espada
function Espada.golpe(move: GameConfig.Blow, step: number, style: Luta?): (t: number) -> BanditPose.Pose
	local l = style or OWN
	if not seated[l] then
		seatAll(l)
	end
	local pose: BanditPose.Pose = {}
	if move.Hits > 1 then
		return function(t: number): BanditPose.Pose
			local n = math.floor(t / move.Interval)
			return l.Flurry[n % #l.Flurry + 1]
		end
	end
	local final = move.Radius > 0
	local list = if final then l.Final else l.Cuts[if step >= 5 then 4 else math.clamp(step, 1, 3)]
	local keys = {}
	for i, key in ipairs(list) do
		local at = key[1] :: number
		keys[i] = { At = if final then (if at <= 1 then at * move.Delay else move.Delay + at - 1) else at * Espada.CutTime, Pose = key[2], Cut = key[3] == true }
	end
	local stop = keys[#keys].At - 0.0001
	return function(t: number): BanditPose.Pose
		LegiaoPoses.sample(keys, math.min(t, stop), l.Guard, 0.2, pose)
		return pose
	end
end

--------------------------------------------------------------------------------
-- O CORTE NO AR: meia-lua no ângulo de cada golpe; mesma assinatura do VfxSocos.golpe
--------------------------------------------------------------------------------
local TILT = { 12, -29, 9, 0, 13 } -- inclinação da meia-lua de cada golpe: a mesma da lâmina nas animações (KatanaPack)
function Espada.efeito(where: () -> Vector3?, target: Vector3, step: number, color: Color3, _landed: boolean, onBoom: (center: Vector3) -> ())
	local from, move = where(), GameConfig.Chain[step]
	if not from or not move then
		return
	end
	local dir = (target - from) * V(1, 0.3, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
	local white = color:Lerp(Color3.new(1, 1, 1), 0.7)
	local function cut(center: Vector3, tilt: number, radius: number, width: number, time: number)
		local face = CFrame.lookAt(center, center + dir) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(tilt), 0, 0)
		kit.slash(face, color, radius, width, time)
		kit.slash(face, white, radius * 0.96, width * 0.35, time * 0.8)
	end
	if move.Radius > 0 then -- final: salta e a espada parte o chão
		task.delay(move.Delay, function()
			local here = where()
			if not here then
				return
			end
			local center = here + dir * 5
			onBoom(center)
			if not kit.visible(center) then
				return
			end
			local ground = Formas.floor(center, here.Y - 3)
			cut(here + dir * 2 + V(0, 1.5, 0), 88, 6.5, 1.6, 0.36)
			Formas.thrust(ground + V(0, 0.8, 0), dir * V(1, 0, 1), move.Radius * 1.5, 1.6, color, 0.3)
			Formas.windDome(ground + V(0, 1, 0), move.Radius * 0.9, 12, 0.9, white, 0.6)
			kit.sparks(ground + V(0, 0.6, 0), Color3.fromRGB(255, 220, 150), 24, 50)
			ImpactoSolo.play({ Position = ground, Radius = move.Radius * 0.65, Intensity = 1.1, Duration = 2.2, Glow = color })
		end)
		return
	elseif not kit.visible(target) then
		return
	elseif move.Hits > 1 then
		for i = 1, move.Hits do
			task.delay((i - 1) * move.Interval, function()
				local here = where()
				if here then
					if i == move.Hits then -- o último corte da rajada fecha em volta do corpo
						kit.combat("Giro", CFrame.new(here + V(0, 0.4, 0)), { Size = 10, Color = color, Hot = color:Lerp(white, 0.4), Max = 6 })
					end
					cut(here + dir * 3.4 + V(0, math.sin(i * 2.1) * 0.9 + 0.6, 0), (i * 71) % 180 - 90, 2.9, 0.4, 0.17)
				end
			end)
		end
		return
	end
	task.delay(0.1, function() -- junto com a lâmina
		local at = from + dir * 2.2 + V(0, if step == 5 then 1.6 else 0.7, 0)
		cut(at, TILT[step] or 0, if step >= 3 then 4.6 else 3.8, if step >= 3 then 0.9 else 0.6, 0.22)
		if step >= 3 then -- os cortes fortes levam junto a meia-lua do pacote
			local face = CFrame.lookAt(at, at + dir) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(TILT[step] or 0), 0, 0)
			kit.combat("Corte", face, { Size = 9, Color = color, Hot = white })
		end
		if step == 5 then
			kit.dust(from + dir * 2.5 + kit.GROUND, 3.4, Color3.fromRGB(190, 182, 168))
		end
	end)
end

--------------------------------------------------------------------------------
-- QUEM ESTÁ COM A ESPADA: acompanha o poder equipado de cada jogador
--------------------------------------------------------------------------------
function Espada.start()
	local function dress(who: Player)
		local char = who.Character
		if not char then
			return
		end
		local power = GameConfig.getPower(who:GetAttribute("EquippedPower") :: any)
		local human = char:WaitForChild("Humanoid", 8) :: Humanoid?
		local hidden = if swords[char] then (swords[char].veil or 0) - os.clock() else 0 -- trocou no meio de um golpe que usa a própria espada: a nova também espera
		Espada.drop(char)
		if power and (power.Weapon == "Espada" or power.Saque) and char:WaitForChild(if human and human.RigType == Enum.HumanoidRigType.R6 then "Right Arm" else "RightHand", 8) and who.Character == char then
			Espada.drop(char)
			local skins = Espada.Skins[power.Id]
			local awake = who:GetAttribute("Awakened") == true
			local scene = ((who:GetAttribute("AwakenedUntil") or 0) :: number) - workspace:GetServerTimeNow() - GameConfig.awakenTime(power.Id) + GameConfig.Awakening.BankaiScene
			local skin = if skins then skins[if awake then 2 else 1] else nil
			local main, core = GameConfig.cores(power, awake)
			local first = Espada.build(char, main, core, power.Saque, skin)
			if skins and awake and power.Id == "Umbral" then
				hidden = math.max(hidden, scene) -- a cena do despertar tem a espada dela
			end
			if first and hidden > 0.05 then
				Espada.veil(char, hidden)
			end
			local style = AnimationConfig.Estilos[power.Id]
			if first and style and not awake and hidden <= 0.05 then
				HeroMoves.clip(char, style.Saca, nil, false, AnimationConfig.Prioridade.Dano) -- saca a espada; qualquer golpe passa por cima
			end
			if power.Saque and first and not VfxMalha.has("SabreBainha") then -- a malha ainda está chegando: troca quando chegar
				for _ = 1, 60 do
					task.wait(1)
					if swords[char] ~= first then
						return
					elseif VfxMalha.has("SabreBainha") and os.clock() > first.till + Espada.Rest then
						Espada.drop(char)
						Espada.build(char, power.AuraColor, power.SecondaryColor or power.AuraColor, true)
						return
					end
				end
			end
		end
	end
	local function watch(who: Player)
		who:GetAttributeChangedSignal("EquippedPower"):Connect(function()
			dress(who)
		end)
		who:GetAttributeChangedSignal("Awakened"):Connect(function()
			if Espada.Skins[who:GetAttribute("EquippedPower") :: any] then
				dress(who)
			end
		end)
		who.CharacterAdded:Connect(function()
			dress(who)
		end)
		task.spawn(dress, who)
	end
	Players.PlayerAdded:Connect(watch)
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
end

return Espada
