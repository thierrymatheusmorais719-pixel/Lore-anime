--!strict
-- CargaClient (ModuleScript) — ReplicatedStorage > Modules > CargaClient
-- ATAQUE CARREGADO na tela. Segurar a tecla ou o botão de um golpe junta energia nas mãos: a esfera e o círculo no chão mostram o tamanho que
-- o golpe vai ter. Soltar dispara. Toque rápido = golpe normal, na hora. Os outros jogadores também veem a carga (atributos ChargeId e ChargeAt).
-- Nada daqui decide dano ou tamanho: quem mede o tempo é o servidor (Combat.Carga).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CargaConfig = require(script.Parent:WaitForChild("CargaConfig"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local MovePose = require(script.Parent:WaitForChild("MovePose"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local SegurarPoder = require(script.Parent:WaitForChild("SegurarPoder"))
local kit = Vfx.kit
local TEX = kit.TEX
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)

local CargaClient = {}
export type Stage = {
	gui: GuiObject | ScreenGui, -- onde a barra fina aparece
	touch: boolean,
	hero: (who: any) -> Model?,
	use: (id: string) -> (), -- dispara o golpe (o mesmo caminho de sempre)
	sound: (name: string, volume: number, pitch: number?) -> (),
	shake: (power: number, time: number) -> (),
}
local stage: Stage
local me = Players.LocalPlayer

-- golpes que têm cor própria, diferente da cor do poder
local ICHIGO = Color3.fromRGB(30, 118, 255) -- sem a Bankai, azul
local TINT: { [string]: { [string]: Color3 } } = {
	Umbral = { UmbralBaseZ = ICHIGO, UmbralBaseX = ICHIGO, UmbralBaseC = ICHIGO, UmbralBaseV = ICHIGO, UmbralBaseF = ICHIGO },
	InfinitoCeleste = { Skill = Color3.fromRGB(40, 120, 255), Repulsao = Color3.fromRGB(255, 34, 30), Ultimate = Color3.fromRGB(150, 50, 255) },
	CeifaLunar = { Lanterna = Color3.fromRGB(255, 120, 30) },
}

type Aura = { stop: () -> () }
local auras: { [any]: Aura } = {}

-- raio do golpe com a carga `k`, para o círculo no chão
local function reach(power: GameConfig.Power, id: string, k: number): number
	local ability = PowerConfig.ability(power.Id, id)
	local base = 8
	if ability then
		base = if ability.Shape == "Cone" then ability.Range else ability.Size
	elseif id == "Skill" then
		base = power.SkillRadius
	elseif id == "Ultimate" then
		base = power.UltimateWidth / 2
	else
		for _, tech in ipairs(power.Techniques or {}) do
			if tech.Id == id then
				base = tech.Radius
			end
		end
	end
	return base * CargaConfig.size(k, ability)
end

-- personagem com efeito de segurar próprio (SegurarPoder): a pose e o desenho são dele; aqui ficam o tempo, o aviso de cheio e o fim
local function own(model: Model, root: BasePart, power: GameConfig.Power, id: string, mine: boolean): Aura?
	local style = SegurarPoder.of(PowerConfig.ability(power.Id, id))
	if not style then
		return nil
	end
	local life, over = CargaConfig.limit(power.Id, id), false
	local whole = CargaConfig.full(power.Id, id)
	local color = power.AuraColor
	local hot = power.SecondaryColor or color
	local who = Players:GetPlayerFromCharacter(model)
	local tick, clean = SegurarPoder.start(style, model, root, life + 0.6, color, hot, who ~= nil and who:GetAttribute("Awakened") == true, mine)
	local t0 = os.clock()
	HeroMoves.play(model, function(t)
		return style.pose(t, math.min(1, t / whole))
	end, life, false) -- as pernas ficam livres: dá para andar segurando
	task.spawn(function()
		local full = false
		while not over and root.Parent and os.clock() - t0 < life do
			local t = os.clock() - t0
			local k = math.min(1, t / whole)
			tick(t, k)
			if k >= 1 and not full then
				full = true
				kit.groundRing(root.Position + kit.GROUND, hot, 7, 0.35, 0.4)
				if mine then
					stage.sound("Crit", 0.35, 1.3)
					stage.shake(0.5, 0.2)
				end
			end
			task.wait()
		end
		clean()
	end)
	return { stop = function()
		over = true
		clean()
		HeroMoves.stop(model)
	end }
end

-- a energia juntando em alguém, até stop()
local function gather(who: any, power: GameConfig.Power, id: string, mine: boolean): Aura?
	local model = stage.hero(who)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") or not (mine or kit.visible(root.Position)) then
		return nil
	end
	local special = own(model, root, power, id, mine)
	if special then
		return special
	end
	local life = CargaConfig.limit(power.Id, id)
	local whole = CargaConfig.full(power.Id, id)
	local tint = TINT[power.Id] and TINT[power.Id][id]
	local color = tint or power.AuraColor
	local hot = (tint or power.SecondaryColor or power.AuraColor):Lerp(WHITE, 0.45)
	local over, full = false, false
	local host = kit.anchor(root.CFrame, life + 0.6)
	local a = kit.at(host)
	local flow = kit.emitter(a, TEX.glow, hot, { Rate = 40, Lifetime = NumberRange.new(0.35, 0.55), Speed = NumberRange.new(-16, -11), Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, 0, 0.5, 0.45, 1, 0.1), Squash = kit.seq(0, 2, 1, 1), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1, Brightness = 4 })
	local light = kit.light(host, color, 14, life, true)
	light.Brightness = 1
	local orb = VfxOrbe.new(host.CFrame, { Color = color, Hot = hot, Size = 1.5, Life = life })
	local ring = VfxMalha.new("Onda", root.CFrame, V(0.1, 0.1, 0.1), { Color = color, Life = life, Alpha = 0.55 })
	HeroMoves.play(model, function(t) -- braços erguidos juntando energia: fica no ponto mais alto da pose, tremendo cada vez mais
		return MovePose.hurl(math.min(t, 0.4) + (if t > 0.4 then 0.015 * math.sin(t * 50) * math.min(1, t / whole) else 0), 1)
	end, life, false)
	task.spawn(function()
		local t0 = os.clock()
		while not over and root.Parent and os.clock() - t0 < life do
			local t = os.clock() - t0
			local k = math.min(1, t / whole)
			local size = 0.35 + 1.5 * k + (if full then 0.12 * math.sin(t * 16) else 0)
			local hands = root.CFrame * CFrame.new(0, 3.6 + size * 0.75, -0.2)
			host.CFrame = hands
			orb.move(hands * CFrame.Angles(t * 2, t * 3.4, 0), size)
			flow.Rate = 30 + 60 * k
			light.Brightness = 1 + 4 * k
			if ring then -- círculo no chão: o tamanho que o golpe vai ter
				local r = reach(power, id, k)
				local ground = VfxFormas.floor(root.Position, root.Position.Y + kit.GROUND.Y)
				ring.move(CFrame.new(ground + V(0, 0.35, 0)) * CFrame.Angles(0, t * 1.6, 0), V(r, math.min(3, r * 0.15), r))
				ring.part.Transparency = 0.65 - 0.2 * k
			end
			if k >= 1 and not full then
				full = true
				kit.flash(hands.Position, color, 2.4)
				kit.groundRing(root.Position + kit.GROUND, hot, 9, 0.35, 0.5)
				if mine then
					stage.sound("Crit", 0.4, 1.3)
					stage.shake(0.5, 0.2)
				end
			end
			task.wait()
		end
		orb.move(host.CFrame, 0.02)
		orb.stop()
		host:Destroy()
		if ring then
			ring.part:Destroy()
		end
	end)
	return { stop = function()
		over = true
		HeroMoves.stop(model)
	end }
end

local function halt(who: any)
	local aura = auras[who]
	if aura then
		auras[who] = nil
		aura.stop()
	end
end

--------------------------------------------------------------------------------
-- BARRA FINA DE CARGA
--------------------------------------------------------------------------------
local bar: Frame, fill: Frame, word: TextLabel
local function build()
	bar = Instance.new("Frame")
	bar.Name = "BarraDeCarga"
	bar.AnchorPoint, bar.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, if stage.touch then 0.68 else 0.7)
	bar.Size = UDim2.fromOffset(180, 7)
	bar.BackgroundColor3, bar.BackgroundTransparency, bar.BorderSizePixel = Ui.C.deep, 0.25, 0
	bar.Visible = false
	Ui.corner(bar, UDim.new(1, 0))
	fill = Instance.new("Frame")
	fill.Name = "Cheio"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	Ui.corner(fill, UDim.new(1, 0))
	fill.Parent = bar
	word = Ui.label(bar, "Texto", "", UDim2.new(0, 0, 0, -20), UDim2.new(1, 0, 0, 16), 14, Enum.TextXAlignment.Center)
	bar.Parent = stage.gui
end

--------------------------------------------------------------------------------
-- SEGURAR E SOLTAR
--------------------------------------------------------------------------------
type Hold = { id: string, at: number, sent: boolean, seen: boolean }
local hold: Hold? = nil
local request: RemoteEvent

local function finish()
	hold = nil
	bar.Visible = false
	halt(me)
end

-- apertou o golpe `id`. Devolve false se ele não carrega (quem chama dispara na hora)
function CargaClient.press(id: string): boolean
	if hold then
		CargaClient.cancel()
	end
	local powerId = me:GetAttribute("EquippedPower")
	local power = if type(powerId) == "string" then GameConfig.getPower(powerId) else nil
	local ready = workspace:GetServerTimeNow() >= ((me:GetAttribute(id .. "ReadyAt") or 0) :: number)
	if not power or not ready or not CargaConfig.allows(powerId, id, me:GetAttribute("Awakened") == true, GameConfig.kitOf(me)) then
		return false
	end
	local mine: Hold = { id = id, at = os.clock(), sent = false, seen = false }
	hold = mine
	local whole = CargaConfig.full(powerId, id)
	task.spawn(function()
		while hold == mine do
			local t = os.clock() - mine.at
			if t >= CargaConfig.Tap and not mine.sent then
				mine.sent = true
				request:FireServer(id)
				auras[me] = gather(me, power, id, true)
				fill.BackgroundColor3 = (TINT[power.Id] and TINT[power.Id][id] or power.AuraColor):Lerp(WHITE, 0.25)
				bar.Visible = true
				stage.sound("Skill", 0.35, 0.6)
			end
			if mine.sent then
				local k = math.clamp((t - CargaConfig.Tap) / whole, 0, 1)
				fill.Size = UDim2.fromScale(k, 1)
				local big = CargaConfig.shown(k, PowerConfig.ability(power.Id, id))
				word.Text = if k >= 1 then string.format("MÁXIMO x%d", math.round(big)) else string.format("Tamanho x%.1f", big)
				local held = me:GetAttribute("ChargeId") == id
				mine.seen = mine.seen or held
				if (mine.seen and not held) or (not mine.seen and t > CargaConfig.Tap + 1) then
					finish() -- o servidor cancelou (apanhou, ficou sem poder...) ou não aceitou
					return
				end
				if t >= CargaConfig.Tap + whole + CargaConfig.Rest then
					CargaClient.release(id) -- cheia há tempo demais: sai sozinho
					return
				end
			end
			task.wait()
		end
	end)
	return true
end

-- soltou: dispara com a carga que tiver
function CargaClient.release(id: string)
	local h = hold
	if h and h.id == id then
		finish()
		stage.use(id)
	end
end

-- desiste sem atacar (janela perdeu o foco, trocou de golpe)
function CargaClient.cancel()
	local h = hold
	if h then
		finish()
		if h.sent then
			request:FireServer("")
		end
	end
end

function CargaClient.holding(): string?
	return if hold then hold.id else nil
end

function CargaClient.start(tools: Stage)
	stage = tools
	request = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChargeRequest") :: RemoteEvent
	build()
	local function watch(who: Player)
		if who == me then
			return
		end
		who:GetAttributeChangedSignal("ChargeId"):Connect(function()
			halt(who)
			local id, powerId = who:GetAttribute("ChargeId"), who:GetAttribute("EquippedPower")
			local power = if type(powerId) == "string" then GameConfig.getPower(powerId) else nil
			if power and type(id) == "string" and id ~= "" then
				auras[who] = gather(who, power, id, false)
			end
		end)
	end
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(halt)
end

return CargaClient
