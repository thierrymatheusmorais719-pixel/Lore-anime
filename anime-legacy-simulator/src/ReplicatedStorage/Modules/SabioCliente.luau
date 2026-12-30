--!strict
-- SabioCliente (ModuleScript) — ReplicatedStorage > Modules > SabioCliente
-- OS DOIS MODOS do Vendaval na tela, para todos que estão vendo. Modo Sábio: sentado juntando a energia da natureza, folhas girando em volta; quando começa, os olhos dourados do
-- desenho do dono (OlhosSabio), que piscam, com a pintura laranja em volta. Modo Rikudou: ele sobe do chão de braços abertos enquanto a luz se junta; quando começa, o corpo fica com
-- uma luz dourada, os olhos brilham (OlharTempestade, fase Sun) e nove caudas de luz ondulam atrás das costas. Só lê os atributos do servidor (SabioCampo).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Olhar = require(script.Parent:WaitForChild("OlharTempestade"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, V, CF, ANG, TAU = K.kit, K.V, K.CF, K.ANG, K.TAU
local LEAF, PALE = GameConfig.ModoSabio.Color, Color3.fromRGB(214, 255, 190)
local GOLD, LIGHT, EMBER = GameConfig.ModoRikudou.Color, Color3.fromRGB(255, 236, 160), Color3.fromRGB(255, 122, 20)

local SabioCliente = {}
export type Tools = { rest: (time: number) -> (), face: (dir: Vector3) -> () }
local tools: Tools? = nil
local me = Players.LocalPlayer
local glow: { [Player]: { Instance } } = {} -- o que está preso no corpo de quem está num dos modos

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
-- MODO RIKUDOU: sobe devagar, abre os braços e joga a cabeça para trás; no fim fecha os punhos e desce
local function rising(t: number, time: number): { [string]: Vector3 }
	local k = math.clamp(math.min(t / 0.7, (time - t) / 0.25), 0, 1)
	k = k * k * (3 - 2 * k)
	local breath = math.sin(t * 2.6)
	local p: { [string]: Vector3 } = { Move = V(0, (1.5 + 0.12 * breath) * k, 0), Root = V(6 * k, 0, 0), Waist = V(8 * k + breath, 0, 0), Neck = V(20 * k, 0, 0) }
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Shoulder"], p[side .. "Elbow"], p[side .. "Wrist"] = V(-14 * k, 0, s * (52 + 4 * breath) * k), V(18 * k, 0, 0), V(-12 * k, 0, 0)
		p[side .. "Hip"], p[side .. "Knee"] = V((if s > 0 then 16 else -4) * k, 0, s * 5 * k), V((if s > 0 then -34 else -10) * k, 0, 0)
	end
	return p
end
local function rise(who: Player, time: number)
	local root = rootOf(who)
	if not root or time <= 0.1 then
		return
	end
	local ground = root.Position + kit.GROUND
	HeroMoves.play(who.Character, function(t) return rising(t, time) end, time, true, "ModoSabio")
	Audio.play("RegenteCarga", 0.6, 0.95, if who == me then nil else ground)
	if who == me and tools then
		tools.rest(time)
	end
	kit.ring(CF(ground + V(0, 0.3, 0)), GOLD, 7, 6.6, time, 0.35)
	K.swarm({ n = K.many(18), mesh = "Gota", size = 0.42, life = time, color = function(i) return if i % 3 == 0 then EMBER else GOLD end, scale = function(t) return math.min(1, t * 8) * math.min(1, (1 - t) * 8) end, at = function(i, t)
		local near = (i / 18 + t * 1.8) % 1 -- vêm de longe e se juntam no peito dele
		return CF(ground) * ANG(0, i * 2.4 + near * 2.2 + t * 3, 0) * CF(0.9 + 8 * (1 - near) ^ 1.6, 0.6 + near * 3.6 + math.sin(i) * 0.6, 0)
	end })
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

local function wear(who: Player, mode: string, stage: number)
	local model = who.Character
	for _ = 1, 40 do -- se o rosto ainda está sendo pintado, espera ficar pronto
		if not model or who.Character ~= model or who:GetAttribute(mode) ~= true then
			return
		end
		Olhar.mask(model, false, stage)
		if Olhar.masked(model) then
			return
		end
		task.wait(0.5)
	end
end
local function clear(who: Player)
	for _, thing in ipairs(glow[who] or {}) do
		thing:Destroy()
	end
	glow[who] = nil
	local model = who.Character
	local stage = if model then Olhar.stage(model) else 0
	if model and (stage == Olhar.Sage or stage == Olhar.Sun) then
		Olhar.unmask(model)
	end
end
local function open(who: Player, fresh: boolean)
	clear(who)
	local root = rootOf(who)
	if not root then
		return
	end
	task.spawn(wear, who, "Sabio", Olhar.Sage)
	local host = Instance.new("Attachment") -- umas poucas folhas soltas, para saber de longe quem está no modo
	host.Name, host.Position = "FolhasSabio", V(0, -1, 0)
	host.Parent = root
	kit.emitter(host, kit.TEX.star, LEAF, { Rate = 5, Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, 0.28, 1, 0), LightEmission = 0.4 })
	glow[who] = { host }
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

-- nove caudas de luz saindo da base das costas: fitas curvas que afinam até a ponta e ondulam uma depois da outra. Somem com a pasta delas
local RIBBON = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 150, 24)), ColorSequenceKeypoint.new(1, EMBER) })
local VEIL = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.25, 0.12), NumberSequenceKeypoint.new(1, 0.3) })
local function plumes(root: BasePart): Instance
	local home = Instance.new("Folder")
	home.Name = "PlumasRikudou"
	local list = {}
	for i = 1, 9 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "PlumaBase", "PlumaPonta"
		a.Parent, b.Parent = root, root
		local e = kit.beam(home, a, b, RIBBON, 0.62, 0.02, VEIL)
		e.LightEmission = 0.35
		list[i] = { a, b, e }
	end
	home.Parent = kit.folder()
	local born = os.clock()
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function()
		if not home.Parent or not root.Parent then
			link:Disconnect()
			home:Destroy()
			for _, p in ipairs(list) do
				p[1]:Destroy()
				p[2]:Destroy()
			end
			return
		end
		local eye = workspace.CurrentCamera
		if eye and (eye.CFrame.Position - root.Position).Magnitude > 260 then
			return -- longe demais para ver: não gasta conta
		end
		local now = os.clock()
		local k = math.min(1, (now - born) / 0.5)
		k = k * (2 - k)
		for i, p in ipairs(list) do
			local t = (i - 5) / 4 -- -1 a 1, da esquerda para a direita
			local sway, lag = math.sin(now * 1.9 + i * 0.8), math.sin(now * 1.9 + i * 0.8 - 1.1) -- a ponta chega depois
			local way = t * 1.7 + 0.1 * sway
			local out = V(math.sin(way), math.cos(way), 0)
			local long = 3.9 - 0.5 * math.abs(t) + 0.2 * sway
			local base = V(t * 0.3, -0.75, 0.55)
			local tip = base + (out * long + V(0, 0.7, 1.7 + 0.3 * lag)) * k
			-- o eixo X de cada ponta diz para onde a fita sai e para onde ela chega: sai para trás e termina virada para cima
			p[1].CFrame = CFrame.fromMatrix(base, (V(0, -0.15, 1) + out * 0.45).Unit, V(0, 1, 0))
			p[2].CFrame = CFrame.fromMatrix(tip, (V(0.35 * lag - 0.5 * t, 1, -0.25) + out * 0.2).Unit, V(0, 0, 1))
			p[3].CurveSize0, p[3].CurveSize1 = 2 * k, 1.5 * k
		end
	end)
	return home
end
-- COROA DE ECLIPSES: nove esferas negras em leque atrás dos ombros, cada uma com um anel dourado inclinado que gira. A do meio é a maior; respiram uma depois da outra
local INK, SEAM = Color3.fromRGB(5, 4, 8), Color3.fromRGB(255, 196, 64)
local function eclipses(root: BasePart): Instance
	local home = Instance.new("Folder")
	home.Name = "OrbesRikudou"
	local list: { { BasePart } } = {}
	local function make(shape: Enum.PartType, material: Enum.Material, color: Color3, name: string): BasePart
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color = name, shape, material, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame = V(0.05, 0.05, 0.05), root.CFrame
		p.Parent = home
		return p
	end
	for i = 1, 9 do
		local orb = make(Enum.PartType.Ball, Enum.Material.SmoothPlastic, INK, "Eclipse")
		orb.Reflectance = 0.02
		list[i] = { orb, make(Enum.PartType.Cylinder, Enum.Material.Neon, SEAM, "Anel") }
	end
	home.Parent = kit.folder()
	local born = os.clock()
	local lean = V(0, 0, 0)
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function(dt: number)
		if not home.Parent or not root.Parent then
			link:Disconnect()
			home:Destroy()
			return
		end
		local eye = workspace.CurrentCamera
		local far = eye and (eye.CFrame.Position - root.Position).Magnitude > 260
		local now = os.clock()
		local speed = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
		local want = V(math.clamp(-speed.X, -30, 30), math.clamp(-speed.Y, -30, 30), math.clamp(-speed.Z, -30, 30)) * 0.02
		lean = lean:Lerp(want, math.min(1, (dt or 1 / 60) * 6)) -- correndo, o leque fica um pouco para trás
		for i, pair in ipairs(list) do
			local t = (i - 5) / 4 -- -1 a 1, da esquerda para a direita
			local k = math.clamp((now - born - math.abs(t) * 0.35) / 0.4, 0, 1) -- abre do meio para as pontas
			k = k * (2 - k)
			local way = t * 1.95
			local size = (0.92 - 0.34 * math.abs(t)) * k + 0.01
			local out = 2.75 * k + 0.08 * math.sin(now * 1.7 + i * 0.9)
			local at = root.CFrame * CF(V(math.sin(way) * out, 0.55 + math.cos(way) * out, 1.55 + 0.35 * math.abs(t)) + lean * (1 + math.abs(t)))
			if far then
				at = root.CFrame * CF(0, 0, 1.5)
			end
			pair[1].Size = V(size, size, size)
			pair[1].CFrame = at
			pair[2].Size = V(size * 0.05, size * 1.55, size * 1.55)
			pair[2].CFrame = at * ANG(0, 0, -way) * ANG(0.35 * math.sin(now * 1.3 + i), 0, math.rad(68)) -- o eixo do cilindro é o X
		end
	end)
	return home
end
local function shineOn(who: Player, fresh: boolean)
	clear(who)
	local root = rootOf(who)
	local model = who.Character
	if not root or not model then
		return
	end
	task.spawn(wear, who, "Rikudou", Olhar.Sun)
	local coat = Instance.new("Highlight") -- a luz do corpo: amarela e forte, mas a roupa e o rosto continuam à vista
	coat.Name = "LuzRikudou"
	coat.FillColor, coat.FillTransparency, coat.OutlineColor, coat.OutlineTransparency = Color3.fromRGB(255, 218, 60), 0.6, LIGHT, 0.1
	coat.DepthMode, coat.Adornee = Enum.HighlightDepthMode.Occluded, model
	coat.Parent = kit.folder()
	local lamp = Instance.new("PointLight")
	lamp.Name, lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = "LuzRikudou", GOLD, 16, 1.6, false
	lamp.Parent = root
	local host = Instance.new("Attachment")
	host.Name, host.Position = "FaiscasRikudou", V(0, -1, 0)
	host.Parent = root
	kit.emitter(host, kit.TEX.star, GOLD, { Rate = 7, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0, 0.3, 0.26, 1, 0), LightEmission = 0.6 })
	glow[who] = { coat, lamp, host, plumes(root), eclipses(root) }
	if fresh then
		local ground = root.Position + kit.GROUND
		Audio.play("Slam", 0.7, 1.15, if who == me then nil else ground)
		kit.groundRing(ground + V(0, 0.3, 0), LIGHT, 22, 0.5, 1.6)
		kit.groundRing(ground + V(0, 0.3, 0), EMBER, 13, 0.7, 1.1)
		kit.cracks(ground, 9, GOLD, 8, 1.4)
		kit.dust(ground, 11, kit.soil(ground).color)
		K.swarm({ n = 9, mesh = "Gota", size = V(0.3, 0.3, 1.5), life = 0.6, color = function(i) return if i % 2 == 0 then EMBER else GOLD end, at = function(i, t)
			return CF(ground + K.polar(i / 9 * TAU, 2 + 15 * K.out(t), 1.5 + 5 * t)) * ANG(0, -i / 9 * TAU - math.pi / 2, 0)
		end })
		if who == me then
			CameraCine.shake(0.9, 0.35)
		end
	end
end

type Look = { gather: (who: Player, time: number) -> (), open: (who: Player, fresh: boolean) -> () }
local MODES: { [string]: Look } = { Sabio = { gather = gather, open = open }, Rikudou = { gather = rise, open = shineOn } }

local function watch(who: Player)
	local function ready() -- quem escolheu este poder já deixa os rostos pintados (a pintura é dividida em pedacinhos e feita uma vez só)
		if who:GetAttribute("EquippedPower") == "Vendaval" then
			task.delay(2, Olhar.preload, false)
		end
	end
	who:GetAttributeChangedSignal("EquippedPower"):Connect(ready)
	ready()
	for mode, look in pairs(MODES) do
		who:GetAttributeChangedSignal(mode .. "Carga"):Connect(function()
			local left = ((who:GetAttribute(mode .. "Carga") or 0) :: number) - workspace:GetServerTimeNow()
			if left > 0 then
				task.spawn(look.gather, who, left)
			elseif who:GetAttribute(mode) ~= true and who.Character then
				HeroMoves.stop(who.Character, "ModoSabio")
			end
		end)
		who:GetAttributeChangedSignal(mode):Connect(function()
			if who:GetAttribute(mode) == true then
				task.spawn(look.open, who, true)
			elseif not GameConfig.modeOf(who) then -- trocou de modo: o outro já cuida do corpo
				clear(who)
			end
		end)
	end
	who.CharacterRemoving:Connect(function()
		clear(who)
	end)
	if GameConfig.modeOf(who) then
		task.delay(3, function() -- entrou agora no servidor: espera o rosto ficar pintado
			local now = GameConfig.modeOf(who)
			if now then
				MODES[now].open(who, false)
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
