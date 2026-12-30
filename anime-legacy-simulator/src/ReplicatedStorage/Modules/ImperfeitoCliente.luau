--!strict
-- ImperfeitoCliente (ModuleScript) — ReplicatedStorage > Modules > ImperfeitoCliente
-- O desenho do Guardião Imperfeito e do Desperto (segundo toque) e da Armadura (terceiro), tudo na tecla G (tecla G do ArcoVoltaico): os ossos fecham em volta de quem chamou, acompanham os passos dele e socam a cada clique.
-- Roda no CLIENTE, para todos que estão vendo. Tempo, dano e defesa são do servidor (ImperfeitoCampo); aqui só se lê o atributo "ImperfeitoUntil".

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local GuardiaoOsso = require(script.Parent:WaitForChild("GuardiaoOsso"))
local GuardiaoDesperto = require(script.Parent:WaitForChild("GuardiaoDesperto"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local VfxDestroco = require(script.Parent:WaitForChild("VfxDestroco"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new
local UP = Vector3.yAxis
local tech, arm, plate, awake = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco, GameConfig.ImperfeitoArmadura, GameConfig.ImperfeitoDesperto
local ABYSS = Color3.fromRGB(10, 4, 20) -- o fogo negro
local LILAC, PALE, VIOLET = Color3.fromRGB(170, 104, 255), Color3.fromRGB(230, 210, 255), Color3.fromRGB(118, 44, 226)

local ImperfeitoCliente = {}
ImperfeitoCliente.Scale = 1.35
ImperfeitoCliente.Lift = 0 -- quanto a câmera do dono sobe agora (o ClientController aplica)
export type Tools = { rest: (time: number) -> (), face: (dir: Vector3) -> () }
local tools: Tools? = nil
type Shown = { handle: GuardiaoOsso.Handle?, model: Model, on: boolean, stage: number } -- stage = a fase que está desenhada (1 = ossos, 3 = desperto, 2 = armadura)
local shown: { [Player]: Shown } = {}
local me = Players.LocalPlayer

function ImperfeitoCliente.left(who: Player): number
	return ((who:GetAttribute("ImperfeitoUntil") or 0) :: number) - workspace:GetServerTimeNow()
end
function ImperfeitoCliente.riding(who: Player): boolean
	return shown[who] ~= nil and ImperfeitoCliente.left(who) > 0
end

local function stageOf(who: Player): number -- a fase que o servidor diz que está em campo
	local stage = who:GetAttribute("ImperfeitoFase")
	return if stage == 2 or stage == 3 then stage else 1
end
function ImperfeitoCliente.dressed(who: Player): boolean
	return who:GetAttribute("ImperfeitoFase") == 2
end
function ImperfeitoCliente.awakened(who: Player): boolean
	return who:GetAttribute("ImperfeitoFase") == 3
end
function ImperfeitoCliente.reach(who: Player): number
	return if ImperfeitoCliente.dressed(who) then plate.Reach elseif ImperfeitoCliente.awakened(who) then awake.Reach else arm.Reach
end
-- a câmera do dono: com a armadura ela abre e sobe, e volta ao que era quando acaba
local NEAR = 30 -- o mais perto que a roda do mouse chega: logo atrás das costas dele
local zoomBefore: { number }? = nil
local function widen(on: boolean, lift: number?)
	ImperfeitoCliente.Lift = if on then lift or 22 else 0
	if on and not zoomBefore then
		zoomBefore = { me.CameraMinZoomDistance, me.CameraMaxZoomDistance }
		me.CameraMaxZoomDistance = math.max(me.CameraMaxZoomDistance, 80)
		me.CameraMinZoomDistance = 48
		task.delay(0.4, function()
			if zoomBefore then
				me.CameraMinZoomDistance = NEAR -- abriu uma vez; dali em diante a roda do mouse é do jogador, sem entrar no corpo
			end
		end)
	elseif not on and zoomBefore then
		local old = zoomBefore :: { number }
		zoomBefore = nil
		me.CameraMinZoomDistance, me.CameraMaxZoomDistance = old[1], old[2] -- de uma vez: o Vigia inteiro pode estar chegando e guarda estes valores
	end
end

-- a câmera está DENTRO do corpo? Só aí ele some da tela do dono; do lado de fora, por mais perto que seja, ele é sólido
local function inside(root: BasePart, back: number, half: Vector3): number
	local eye = workspace.CurrentCamera
	if not eye then
		return 0
	end
	local at = root.CFrame:PointToObjectSpace(eye.CFrame.Position) - V(0, half.Y + kit.GROUND.Y, back)
	return if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then 1 else 0
end

local function dismiss(who: Player)
	local s = shown[who]
	if s then
		s.on = false -- o lugar vira nil e os ossos se desfazem sozinhos
		shown[who] = nil
	end
	if who == me then
		widen(false)
	end
end

-- põe os ossos em volta do dono. `blow` = segundos até os braços fecharem
local function raise(who: Player, blow: number)
	local model = who.Character
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if shown[who] or not model or not root or not root:IsA("BasePart") then
		return
	end
	local armored = ImperfeitoCliente.dressed(who) and GuardiaoOsso.plateReady()
	local third = ImperfeitoCliente.awakened(who) and GuardiaoDesperto.ready()
	local s: Shown = { model = model, on = true, stage = stageOf(who) }
	shown[who] = s
	local born = os.clock()
	local back = if third then GuardiaoDesperto.Back elseif armored then GuardiaoOsso.plateBack(ImperfeitoCliente.Scale) else GuardiaoOsso.back()
	local hum = model:FindFirstChildOfClass("Humanoid")
	local health = if hum then hum.Health else 0
	local function place(): CFrame?
		if hum and hum.Health < health - 0.5 and s.handle then -- o dono apanhou: o guardião sente o tranco
			s.handle.jolt(math.clamp(0.5 + (health - hum.Health) / math.max(1, hum.MaxHealth) * 4, 0.5, 1.4))
		end
		health = if hum then hum.Health else 0
		if not s.on or who.Character ~= model or not root.Parent or (os.clock() - born > 1 and ImperfeitoCliente.left(who) <= 0) then
			return nil
		end
		local look = root.CFrame.LookVector * V(1, 0, 1)
		local dir = if look.Magnitude > 0.05 then look.Unit else V(0, 0, -1)
		local feet = root.Position + kit.GROUND
		return CFrame.lookAt(feet, feet + dir) * CF(0, 0, back)
	end
	local mine = who == me
	-- o desenho dura o que a fase durar, qualquer que seja o modelo que este aparelho conseguiu montar
	local life = math.max(ImperfeitoCliente.left(who), if ImperfeitoCliente.dressed(who) then plate.Duration elseif ImperfeitoCliente.awakened(who) then awake.Duration else tech.Duration) + 0.5
	if third then
		s.handle = GuardiaoDesperto.show(place, blow, life, if mine then function(): number
			return inside(root, back, V(13, 11, 6))
		end else nil)
	elseif armored then
		s.handle = GuardiaoOsso.showPlate(place, ImperfeitoCliente.Scale, blow, life, if mine then function(): number
			return inside(root, back, V(12, 14, 6))
		end else nil)
	else
		s.handle = GuardiaoOsso.show(place, ImperfeitoCliente.Scale, blow, life)
	end
	if mine and (third or armored) then
		widen(true, if third then 15 else nil)
	end
end

-- os toques seguintes: a forma que estava some numa labareda e a próxima se fecha no lugar dela
local function dress(who: Player, pos: Vector3, dir: Vector3)
	local plate = if ImperfeitoCliente.awakened(who) then awake else plate
	local mine = who == me
	local where = if mine then nil else pos
	local feet = pos + kit.GROUND
	dismiss(who)
	Audio.play("SusanooImperfeito", 1, 0.86, where)
	Audio.play("RegenteCarga", 0.6, 0.8, where)
	kit.flash(feet + UP * 9, PALE, 11)
	kit.blaze(feet, 14, 28, LILAC, PALE, 1.1)
	kit.groundRing(feet + UP * 0.3, LILAC, 44, 0.7, 1.8)
	kit.cracks(feet, 30, LILAC, 9, 2.6)
	kit.rocks(feet, 16, 10, 2.6)
	raise(who, plate.Charge)
	if mine and tools then
		tools.face(dir)
		tools.rest(plate.Charge + 0.3)
	end
	task.delay(plate.Charge, function()
		if not shown[who] then
			return
		end
		Audio.play("Slam", 1, 0.58, where)
		kit.groundRing(feet + UP * 0.3, PALE, plate.Radius * 1.3, 0.55, 2)
		VfxDestroco.smash(feet, plate.Radius, 1.4)
		kit.debris(feet, 16, 10, 46, 1.8)
		VfxFormas.windDome(feet + UP * 9, plate.Radius, 6, 3, PALE, 0.7)
		if mine then
			CameraCine.shake(1.3, 0.45)
		end
	end)
end

-- a tecla G, já aceita pelo servidor
function ImperfeitoCliente.call(who: Player, pos: Vector3, dir: Vector3)
	local s = shown[who]
	if s and s.stage == stageOf(who) then
		return -- o aviso chegou antes da fase nova: quem troca o corpo é o atributo, em watch()
	elseif ImperfeitoCliente.dressed(who) or ImperfeitoCliente.awakened(who) then
		dress(who, pos, dir)
		return
	end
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
		VfxDestroco.smash(feet, tech.Radius * 0.9, 1.2)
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
	local armored = ImperfeitoCliente.dressed(who)
	local arm = if armored then plate elseif ImperfeitoCliente.awakened(who) then awake else arm
	local kind = step
	if s and s.handle then
		kind = s.handle.punch(step, arm.Hit, arm.Reach - 8)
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
	if armored and kind % 2 == 1 then -- a corda solta a flecha
		task.delay(arm.Hit * 0.7, Audio.play, "Vento", 0.7, 1.5, where)
	end
	task.delay(arm.Hit, function()
		if shown[who] ~= s or not s then
			return
		end
		local goal = VfxFormas.land(pos + kit.GROUND + dir * (arm.Reach - 8), 14)
		Audio.play("Impact", 0.8, 0.7, where)
		if not armored then
			kit.flash(goal + UP * 3, PALE, 3)
		end
		kit.groundRing(goal + UP * 0.3, LILAC, 16, 0.45, 1.1)
		local function burn(at: Vector3, count: number, size: number?) -- fogo negro por fora e roxo por dentro, sem clarão branco
			local spot, k = kit.at(kit.anchor(CF(at + UP * 0.5), 2)), size or 1
			for n, color in ipairs({ ABYSS, VIOLET }) do
				kit.emitter(spot, kit.TEX.energy, color, { Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(9 * k, 26 * k), SpreadAngle = Vector2.new(38, 38), LightEmission = if n == 1 then 0 else 0.35, LightInfluence = 0, ZOffset = 1 - n,
					Size = kit.seq(0, 3 * k, 0.3, 6 * k, 1, 0), Transparency = kit.seq(0, 0.1, 0.6, 0.3, 1, 1) }):Emit(if n == 1 then count else math.ceil(count * 0.6))
			end
		end
		if armored and kind % 2 == 1 then -- as flechas: cada uma estoura em fogo negro onde cai
			local count = if kind == 3 then 3 else 1
			for i = 1, count do
				task.delay((i - 1) * 0.06 * arm.Hit, function()
					local way = CFrame.Angles(0, math.rad(if count > 1 then (2 - i) * 13 else 0), 0) * dir
					local at = VfxFormas.land(pos + kit.GROUND + way * (arm.Reach - 8), 14)
					local size = if count > 1 then 0.75 else 1
					kit.flash(at + UP * 3, VIOLET, 2.5 * size)
					kit.cracks(at, 17 * size, VIOLET, 6, 2)
					kit.rocks(at, 7 * size, 5, 1.5)
					burn(at, math.floor(24 * size), 1.7 * size)
				end)
			end
		elseif armored and kind == 2 then -- o giro: um anel de fogo em volta dele e a onda que a lâmina solta para a frente
			local feet = pos + kit.GROUND
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				local at = VfxFormas.land(feet - dir * 8 + V(math.cos(a), 0, math.sin(a)) * 19, 14)
				task.delay(i * 0.025, burn, at, 5)
				task.delay(i * 0.025, kit.blaze, at, 3, 8, VIOLET, LILAC, 0.45)
			end
			kit.groundRing(feet - dir * 8 + UP * 0.3, PALE, 44, 0.45, 2)
			VfxFormas.windDome(goal + UP * 4, 14, 5, 2, LILAC, 0.4)
		elseif armored and kind == 4 then -- o corte de cima: o chão abre numa linha e o fogo corre por ela
			Audio.play("Slam", 0.9, 0.62, where)
			for i = 1, 6 do
				task.delay((i - 1) * 0.045, function()
					local at = VfxFormas.land(pos + kit.GROUND + dir * (6 + (arm.Reach - 8) * i / 6), 14)
					burn(at, 9, 0.8 + i * 0.12)
					if i % 2 == 0 then
						kit.cracks(at, 13, VIOLET, 5, 2.2)
						kit.rocks(at, 6, 4, 1.8)
					end
				end)
			end
			if mine then
				CameraCine.shake(1, 0.35)
			end
		end
		VfxDestroco.smash(goal, 17, 1)
		kit.debris(goal, 6, 5, 34, 1.1)
		if mine then
			CameraCine.shake(0.45, 0.22)
		end
	end)
end

local function watch(who: Player)
	local function change() -- o corpo desenhado não é o da fase de agora: troca, mesmo que o aviso do golpe tenha se perdido ou chegado antes
		local s = shown[who]
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if s and s.stage ~= stageOf(who) and ImperfeitoCliente.left(who) > 0.5 and root and root:IsA("BasePart") then
			dress(who, root.Position, root.CFrame.LookVector)
		end
	end
	local function check()
		if ImperfeitoCliente.left(who) <= 0 then
			dismiss(who)
			return
		end
		task.delay(0.5, function() -- quem entrou agora no servidor vê os ossos já em volta
			if ImperfeitoCliente.left(who) > 0.5 then
				change()
				raise(who, 0.5)
			end
		end)
	end
	who:GetAttributeChangedSignal("ImperfeitoUntil"):Connect(check)
	who:GetAttributeChangedSignal("ImperfeitoFase"):Connect(function()
		task.delay(0.1, change)
	end)
	who.CharacterRemoving:Connect(function()
		dismiss(who)
	end)
	if ImperfeitoCliente.left(who) > 0 then
		task.spawn(function()
			GuardiaoOsso.preload()
			GuardiaoOsso.preloadPlate()
			GuardiaoDesperto.preload()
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
