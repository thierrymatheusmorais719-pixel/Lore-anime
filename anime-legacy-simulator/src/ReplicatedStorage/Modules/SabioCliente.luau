--!strict
-- SabioCliente (ModuleScript) — ReplicatedStorage > Modules > SabioCliente
-- O MODO SÁBIO na tela, para todos que estão vendo: sentado juntando a energia da natureza, folhas girando em volta; quando o modo começa, os olhos dourados do desenho do dono (OlhosSabio), que piscam,
-- com a pintura laranja em volta (OlharTempestade, fase Sage). Só lê os atributos do servidor (SabioCampo): SabioCarga, Sabio e SabioUntil.

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Olhar = require(script.Parent:WaitForChild("OlharTempestade"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, V, CF, ANG, TAU = K.kit, K.V, K.CF, K.ANG, K.TAU
local LEAF, PALE = GameConfig.ModoSabio.Color, Color3.fromRGB(214, 255, 190)

local SabioCliente = {}
export type Tools = { rest: (time: number) -> (), face: (dir: Vector3) -> () }
local tools: Tools? = nil
local me = Players.LocalPlayer
local glow: { [Player]: Instance } = {}

local function rootOf(who: Player): BasePart?
	local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
-- pernas cruzadas e as mãos juntas na frente do peito
local function sitting(t: number, time: number): { [string]: Vector3 }
	local k = math.clamp(math.min(t / 0.35, (time - t) / 0.2), 0, 1)
	k = k * k * (3 - 2 * k)
	local breath = math.sin(t * 2.2) * 1.5
	local p: { [string]: Vector3 } = { Move = V(0, -1.35 * k, 0), Root = V(0, 0, 0), Waist = V(3 * k + breath, 0, 0), Neck = V(-8 * k, 0, 0) }
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Shoulder"], p[side .. "Elbow"], p[side .. "Wrist"] = V((52 + breath) * k, 0, -s * 26 * k), V(62 * k, 0, 0), V(0, 0, 0)
		p[side .. "Hip"], p[side .. "Knee"] = V(80 * k, 0, s * 26 * k), V(-96 * k, 0, 0)
	end
	return p
end
local function gather(who: Player, time: number)
	local root = rootOf(who)
	if not root or time <= 0.1 then
		return
	end
	local ground = root.Position + kit.GROUND
	HeroMoves.play(who.Character, function(t) return sitting(t, time) end, time, true, "ModoSabio")
	Audio.play("RegenteCarga", 0.45, 1.25, if who == me then nil else ground)
	if who == me and tools then
		tools.rest(time)
	end
	kit.ring(CF(ground + V(0, 0.3, 0)), LEAF, 6, 5.7, time, 0.35)
	K.swarm({ n = K.many(20), mesh = "Folha", size = 0.5, life = time, matte = true, color = function(i) return if i % 3 == 0 then PALE else LEAF end, scale = function(t) return math.min(1, t * 8) * math.min(1, (1 - t) * 8) end, at = function(i, t)
		local rise = (i / 20 + t * 1.5) % 1 -- sobem em espiral e se juntam nele
		return CF(ground) * ANG(0, i * 2.4 + t * 13, 0) * CF(1.2 + 5 * (1 - rise), 0.4 + rise * 7, 0) * ANG(t * 9 + i, i, 0)
	end })
end

local function wear(who: Player)
	local model = who.Character
	for _ = 1, 40 do -- se o rosto ainda está sendo pintado, espera ficar pronto
		if not model or who.Character ~= model or who:GetAttribute("Sabio") ~= true then
			return
		end
		Olhar.mask(model, false, Olhar.Sage)
		if Olhar.masked(model) then
			return
		end
		task.wait(0.5)
	end
end
local function clear(who: Player)
	if glow[who] then
		glow[who]:Destroy()
		glow[who] = nil
	end
	local model = who.Character
	if model and Olhar.stage(model) == Olhar.Sage then
		Olhar.unmask(model)
	end
end
local function open(who: Player, fresh: boolean)
	clear(who)
	local root = rootOf(who)
	if not root then
		return
	end
	task.spawn(wear, who)
	local host = Instance.new("Attachment") -- umas poucas folhas soltas, para saber de longe quem está no modo
	host.Name, host.Position = "FolhasSabio", V(0, -1, 0)
	host.Parent = root
	kit.emitter(host, kit.TEX.star, LEAF, { Rate = 5, Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, 0.28, 1, 0), LightEmission = 0.4 })
	glow[who] = host
	if fresh then
		local ground = root.Position + kit.GROUND
		Audio.play("Impact", 0.7, 0.75, if who == me then nil else ground)
		kit.groundRing(ground + V(0, 0.3, 0), PALE, 16, 0.5, 1.4)
		kit.dust(ground, 9, kit.soil(ground).color)
		K.swarm({ n = K.many(16), mesh = "Folha", size = 0.6, life = 0.7, matte = true, color = LEAF, at = function(i, t)
			return CF(ground + K.polar(i / 16 * TAU, 2 + 12 * K.out(t), 1 + 3 * t)) * ANG(t * 8, i, 0)
		end })
		if who == me then
			CameraCine.shake(0.6, 0.3)
		end
	end
end

local function watch(who: Player)
	local function ready() -- quem escolheu este poder já deixa os rostos pintados (a pintura é dividida em pedacinhos e feita uma vez só)
		if who:GetAttribute("EquippedPower") == "Vendaval" then
			task.delay(2, Olhar.preload, false)
		end
	end
	who:GetAttributeChangedSignal("EquippedPower"):Connect(ready)
	ready()
	who:GetAttributeChangedSignal("SabioCarga"):Connect(function()
		local left = ((who:GetAttribute("SabioCarga") or 0) :: number) - workspace:GetServerTimeNow()
		if left > 0 then
			task.spawn(gather, who, left)
		elseif who:GetAttribute("Sabio") ~= true and who.Character then
			HeroMoves.stop(who.Character, "ModoSabio")
		end
	end)
	who:GetAttributeChangedSignal("Sabio"):Connect(function()
		if who:GetAttribute("Sabio") == true then
			task.spawn(open, who, true)
		else
			clear(who)
		end
	end)
	who.CharacterRemoving:Connect(function()
		clear(who)
	end)
	if who:GetAttribute("Sabio") == true then
		task.delay(3, function() -- entrou agora no servidor: espera o rosto ficar pintado
			if who:GetAttribute("Sabio") == true then
				open(who, false)
			end
		end)
	end
end
function SabioCliente.start(given: Tools)
	tools = given
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(who: Player)
		clear(who)
	end)
end

return SabioCliente
