--!strict
-- GuardiaoCliente (ModuleScript) — ReplicatedStorage > Modules > GuardiaoCliente
-- Põe na tela os guardiões do Despertar (GameConfig.Guardioes), para todos que estão vendo. Tempo, dano e defesa são do servidor (GuardiaoCampo): aqui só se lê o atributo
-- "GuardiaoUntil" e o aviso "DonoSoco". Quando o dono usa um golpe do Despertar, o guardião faz o gesto junto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local GuardiaoDono = require(script.Parent:WaitForChild("GuardiaoDono"))
local LutasTemas = require(script.Parent:WaitForChild("LutasTemas"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local SabioCliente = require(script.Parent:WaitForChild("SabioCliente"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local VfxRugido = require(script.Parent:WaitForChild("VfxRugido"))
local GuardiaoRaposa = require(script.Parent:WaitForChild("GuardiaoRaposa"))
local VfxDestroco = require(script.Parent:WaitForChild("VfxDestroco"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new
local UP, FLAT = Vector3.yAxis, V(1, 0, 1)

local GuardiaoCliente = {}
GuardiaoCliente.Lift = 0 -- quanto a câmera do dono sobe agora (o ClientController aplica)
export type Tools = { rest: (time: number) -> (), face: (dir: Vector3) -> () }
local tools: Tools? = nil
type Shown = { handle: GuardiaoDono.Handle?, model: Model, on: boolean, rule: GameConfig.Guardian }
local shown: { [Player]: Shown } = {}
local me = Players.LocalPlayer

local function ruleOf(who: Player): GameConfig.Guardian? -- o que está em campo
	local id = who:GetAttribute("Guardiao")
	return if type(id) == "string" then GameConfig.Guardioes[id] else nil
end
local function preload(who: Player) -- deixa prontos os modelos que o poder escolhido pode chamar
	local id = who:GetAttribute("EquippedPower")
	for key, rule in pairs(GameConfig.Guardioes) do
		if (rule.Power or key) == id then
			GuardiaoDono.preload(rule.Species)
		end
	end
end
function GuardiaoCliente.left(who: Player): number
	return ((who:GetAttribute("GuardiaoUntil") or 0) :: number) - workspace:GetServerTimeNow()
end
function GuardiaoCliente.riding(who: Player): boolean
	return shown[who] ~= nil and GuardiaoCliente.left(who) > 0
end
function GuardiaoCliente.giant(who: Player): { number }? -- altura do que está em campo e quanto ele fica atrás do dono
	local s = shown[who]
	return if s and GuardiaoCliente.left(who) > 0 then { s.rule.Height, s.rule.Back } else nil
end
function GuardiaoCliente.reach(who: Player): number
	local s = shown[who]
	return if s then s.rule.Reach else GameConfig.Combat.AttackRange
end

-- a câmera do dono abre e sobe com o guardião, e volta ao que era quando ele sai
local before: { number }? = nil
local function widen(rule: GameConfig.Guardian?)
	GuardiaoCliente.Lift = if rule then rule.Lift else 0
	if rule and not before then
		before = { me.CameraMinZoomDistance, me.CameraMaxZoomDistance }
		me.CameraMaxZoomDistance = math.max(me.CameraMaxZoomDistance, rule.Zoom[3])
		me.CameraMinZoomDistance = rule.Zoom[2]
		task.delay(0.4, function()
			if before then
				me.CameraMinZoomDistance = 6 -- abriu uma vez; dali em diante a roda do mouse é do jogador
			end
		end)
	elseif not rule and before then
		local old = before :: { number }
		before = nil
		me.CameraMinZoomDistance, me.CameraMaxZoomDistance = old[1], old[2]
	end
end

local function dismiss(who: Player)
	local s = shown[who]
	if s then
		s.on = false -- o lugar vira nil e ele se desfaz sozinho
		local root = s.model:FindFirstChild("HumanoidRootPart")
		if s.rule.Toad and root and root:IsA("BasePart") then -- some numa nuvem de fumaça
			kit.dust(root.Position + kit.GROUND, s.rule.Height * 0.9, Color3.fromRGB(232, 230, 224))
			kit.dust(root.Position + UP * 12, s.rule.Height * 0.7, Color3.fromRGB(232, 230, 224))
		end
		shown[who] = nil
		LutasTemas.Mouths[s.model] = nil
		if s.rule.Ride then
			HeroMoves.stop(s.model, "Vigia")
		end
	end
	if who == me then
		widen(nil)
	end
end

-- quem chama o guardião alado aparece na testa dele, com o próprio avatar. Só o DESENHO sobe: para o servidor o corpo continua no chão
local function board(s: Shown, root: BasePart, blow: number)
	local born = os.clock()
	HeroMoves.play(s.model, function(t)
		local handle = s.handle
		local k = math.clamp((os.clock() - born) / blow, 0, 1)
		local goal = if handle and s.on then root.CFrame:PointToObjectSpace(handle.core()) / (root.Size.Y / 2) else Vector3.zero
		return HeroPose.hover(t * 1.6, goal * (k * k * (3 - 2 * k)))
	end, math.huge, true, "Vigia")
end

-- `blow` = segundos até ele estar inteiro
local function raise(who: Player, blow: number, fresh: boolean)
	local rule = ruleOf(who)
	local model = who.Character
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if shown[who] or not rule or not model or not root or not root:IsA("BasePart") then
		return
	end
	local body: BasePart = root
	local s: Shown = { model = model, on = true, rule = rule }
	shown[who] = s
	local mine = who == me
	local feet = body.Position + kit.GROUND
	if fresh then -- a chegada
		local where = if mine then nil else body.Position
		Audio.play("RegenteCarga", 0.7, 0.8, where)
		if not rule.Toad then
			kit.flash(feet + UP * 9, rule.Pale, 7)
		end
		kit.groundRing(feet + UP * 0.3, rule.Color, rule.Radius * 1.2, 0.7, 1.8)
		kit.cracks(feet, rule.Radius * 0.8, rule.Color, 9, 2.6)
		kit.rocks(feet, 16, 10, 2.6)
		if mine and tools then
			tools.rest(blow + 0.2)
		end
		task.delay(blow, function()
			if shown[who] ~= s or not body.Parent then
				return
			end
			local ground = VfxFormas.land(body.Position + kit.GROUND, 14)
			Audio.play("Slam", 1, 0.6, where)
			kit.groundRing(ground + UP * 0.3, rule.Pale, rule.Radius * 1.3, 0.55, 2)
			kit.dust(ground, rule.Radius, kit.soil(ground).color)
			VfxDestroco.smash(ground, rule.Radius * 0.9, 1.4)
			if not rule.Toad then
				VfxFormas.windDome(ground + UP * 9, rule.Radius, 6, 3, rule.Pale, 0.7)
			end
			if mine then
				CameraCine.shake(1.3, 0.45)
			end
		end)
	end
	if not GuardiaoDono.preload(rule.Species) or not s.on then
		return -- o aparelho não montou a malha: as regras continuam valendo, só o desenho falta
	end
	local born = os.clock()
	local hum = model:FindFirstChildOfClass("Humanoid")
	local health = if hum then hum.Health else 0
	local function place(): CFrame?
		if hum and hum.Health < health - 0.5 and s.handle then -- o dono apanhou: o guardião sente o tranco
			s.handle.jolt(math.clamp(0.5 + (health - hum.Health) / math.max(1, hum.MaxHealth) * 4, 0.5, 1.4))
		end
		health = if hum then hum.Health else 0
		if not s.on or who.Character ~= model or not body.Parent or (os.clock() - born > 1 and GuardiaoCliente.left(who) <= 0) then
			return nil
		end
		local look = body.CFrame.LookVector * FLAT
		local dir = if look.Magnitude > 0.05 then look.Unit else V(0, 0, -1)
		local base = body.Position + kit.GROUND
		return CFrame.lookAt(base, base + dir) * CF(0, 0, rule.Back)
	end
	s.handle = GuardiaoDono.show(rule, place, blow, math.max(1, GuardiaoCliente.left(who)) + 0.5, if mine then function(): number
		local eye = workspace.CurrentCamera
		local here = place()
		if not eye or not here then
			return 0
		end
		return if (eye.CFrame.Position - here.Position - UP * rule.Height * 0.5).Magnitude < rule.Height * 0.55 then 1 else 0 -- a câmera entrou no corpo: ele some da tela do dono
	end else nil)
	if s.handle.mouth then
		LutasTemas.Mouths[model] = s.handle.mouth
	end
	local mouth = s.handle.mouth
	if mouth and fresh then -- a Kurama chega rugindo
		local from, to = GuardiaoRaposa.Roar[1] * blow, GuardiaoRaposa.Roar[2] * blow
		task.delay(math.max(0, from - (os.clock() - born)), function()
			local function alive(): boolean
				return s.on and shown[who] == s and body.Parent ~= nil
			end
			if alive() then
				VfxRugido.play(mouth, function(): Vector3
					local flat = body.CFrame.LookVector * FLAT
					return (if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1)) + V(0, 0.04, 0)
				end, (body.Position + kit.GROUND).Y, rule.Height, to - from, rule.Color, rule.Pale, mine, alive)
			end
		end)
	end
	if rule.Ride then
		board(s, body, blow)
	end
	if mine then
		widen(rule)
	end
end

-- um clique, já aceito pelo servidor: 1 = braço direito, 2 = esquerdo
function GuardiaoCliente.punch(who: Player, pos: Vector3, dir: Vector3, step: number)
	local s = shown[who]
	local rule = if s then s.rule else ruleOf(who)
	if not rule then
		return
	end
	local mine = who == me
	local where = if mine then nil else pos
	if s and s.handle then
		s.handle.gesture(if step == 1 then "D" else "E", rule.Hit)
	end
	if mine and tools then
		tools.face(dir)
		tools.rest(rule.Every + 0.02)
	end
	Audio.play("Vento", 0.6, 0.8, where)
	task.delay(rule.Hit, function()
		if shown[who] ~= s or not s then
			return
		end
		local goal = VfxFormas.land(pos + kit.GROUND + dir * rule.Reach * 0.72, 14)
		Audio.play("Impact", 0.8, 0.7, where)
		if mine then
			CameraCine.shake(0.7, 0.28)
		end
		if kit.visible(goal) then
			VfxDestroco.smash(goal, rule.Half * 1.9, 1)
			LutasTemas.smash(rule.Index, goal, dir, rule.Half, step, rule.Color, rule.Pale)
		end
	end)
end

-- o gesto que acompanha cada golpe do Despertar
local GESTURE: { [string]: string } = { Z = "D", X = "E", C = "D", V = "Dois", TrovoadaAltaC = "Corte", MiragemAltaC = "Portas", CorvosAltaF = "E", VendavalSabioC = "Dois", VendavalRikudouX = "Caudas", VendavalRikudouC = "Bijudama" }

local function watch(who: Player)
	local old = 0
	local function check()
		local left = GuardiaoCliente.left(who)
		local fresh = old <= 0
		old = left
		if left <= 0 then
			dismiss(who)
			return
		end
		local rule = ruleOf(who)
		if rule then
			local new = fresh and left > ((who:GetAttribute("GuardiaoTempo") :: number?) or rule.Time or GameConfig.awakenTime(who:GetAttribute("EquippedPower") :: string)) - 2 -- acabou de chamar; senão, é quem entrou agora no servidor
			raise(who, if new then rule.Charge else 0.5, new)
		end
	end
	who:GetAttributeChangedSignal("GuardiaoUntil"):Connect(function()
		task.spawn(check)
	end)
	who:GetAttributeChangedSignal("EquippedPower"):Connect(function() -- quem escolheu um deles já deixa o modelo pronto
		task.spawn(preload, who)
	end)
	who:GetAttributeChangedSignal("RikudouCarga"):Connect(function() -- enquanto ele junta a luz, a esfera da Bijudama já vai carregando
		task.spawn(OrbeRachada.preload)
	end)
	local charging = false
	who:GetAttributeChangedSignal("ChargeId"):Connect(function() -- segurando a Bijudama: a Kurama abre a boca e sustenta a esfera
		local s, now = shown[who], who:GetAttribute("ChargeId") == VfxBijudama.Id
		if s and s.handle and now ~= charging then
			s.handle.gesture(if now then "Carrega" else "Solta", 1)
		end
		charging = now
	end)
	who.CharacterRemoving:Connect(function()
		dismiss(who)
	end)
	task.spawn(function()
		preload(who)
		if GuardiaoCliente.left(who) > 0 then
			check()
		end
	end)
end
function GuardiaoCliente.start(given: Tools)
	tools = given
	SabioCliente.start(given)
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(dismiss)
	local effect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent
	effect.OnClientEvent:Connect(function(who: any, powerId: any, kind: any)
		local s = shown[who]
		local a = s and PowerConfig.ability(powerId, kind)
		if s and s.handle and a and (a.Awake or a.Sage) then
			local name = GESTURE[a.Id] or GESTURE[a.Slot]
			if name then
				s.handle.gesture(name, a.CastTime)
			end
		end
	end)
end

return GuardiaoCliente
