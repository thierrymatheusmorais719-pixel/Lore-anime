--!strict
-- ArtesClient (ModuleScript) — ReplicatedStorage > Modules > ArtesClient
-- Junta pose, câmera, som e efeito de cada arte da Madaro Utchira e de cada golpe do Colosso, nos mesmos tempos do servidor.
-- Roda no CLIENTE para todos que estão vendo; câmera, tremor e clarão são só de quem usou (ou de quem está perto do impacto).
-- Nada aqui dá dano: quem decide é o ServerScriptService.ArtesGuerra.

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local VfxArtes = require(script.Parent:WaitForChild("VfxArtes"))
local OlharTempestade = require(script.Parent:WaitForChild("OlharTempestade"))
local OlharCena = require(script.Parent:WaitForChild("OlharCena"))
local ImperfeitoCliente = require(script.Parent:WaitForChild("ImperfeitoCliente"))
local VfxEclipse = require(script.Parent:WaitForChild("VfxEclipse"))
local VfxGuerra = require(script.Parent:WaitForChild("VfxGuerra"))
local VfxExplosao = require(script.Parent:WaitForChild("VfxExplosao"))
local VfxZenite = require(script.Parent:WaitForChild("VfxZenite"))
local Colosso = require(script.Parent:WaitForChild("Colosso"))
local VigiaArtes = require(script.Parent:WaitForChild("VigiaArtes"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local HandSign = require(script.Parent:WaitForChild("HandSign"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local CenaIchigoFinal = require(script.Parent:WaitForChild("CenaIchigoFinal"))
local VfxSukuna = require(script.Parent:WaitForChild("VfxSukuna"))
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local ImpactFrames = require(script.Parent:WaitForChild("ImpactFrames"))

local ArtesClient = {}
local U = Colosso.Grow
local V = Vector3.new
local GOLD = Color3.fromRGB(255, 220, 150)

-- o que o ClientController empresta
export type Stage = {
	notify: (text: string, color: Color3?) -> (),
	cutIn: (title: string, subtitle: string, color: Color3) -> (),
	sound: (name: string, volume: number?, pitch: number?) -> (),
	flash: (color: Color3, strength: number) -> (),
	shake: (power: number, time: number) -> (),
	punch: (amount: number, time: number) -> (),
	face: (dir: Vector3) -> (),
	hero: (who: any) -> Model?,
	giant: (who: any) -> boolean, -- o Colosso dessa pessoa está em campo?
	rest: (time: number) -> (), -- segura os cliques até o golpe acabar
}
local stage: Stage
function ArtesClient.start(tools: Stage)
	stage = tools
end

local function rootOf(who: any): BasePart?
	local model = stage.hero(who)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
local function placeOf(who: any): () -> Vector3?
	return function()
		local root = rootOf(who)
		return root and root.Position
	end
end
-- som e tremor perdem força com a distância até você
local function near(pos: Vector3, reach: number): number
	local camera = workspace.CurrentCamera
	local me = rootOf(Players.LocalPlayer)
	local from = if me then me.Position elseif camera then camera.CFrame.Position else pos
	return math.clamp(1 - (from - pos).Magnitude / reach, 0, 1)
end
local function noise(pos: Vector3, name: string, volume: number, pitch: number)
	local k = near(pos, 260)
	if k > 0.02 then
		stage.sound(name, volume * k, pitch)
	end
end
-- impacto pesado: golpe grave + eco mais grave logo atrás
local function thud(pos: Vector3, volume: number, pitch: number)
	noise(pos, "Ultimate", volume, pitch)
	task.delay(0.07, noise, pos, "Hit", volume * 0.8, pitch * 0.55)
	task.delay(0.2, noise, pos, "Ultimate", volume * 0.45, pitch * 0.6)
end
local function rumble(pos: Vector3, power: number, time: number, reach: number)
	local k = near(pos, reach)
	if k > 0.05 then
		stage.shake(power * k, time)
	end
end
local function flat(dir: Vector3): Vector3
	local f = dir * V(1, 0, 1)
	return if f.Magnitude > 0.05 then f.Unit else V(0, 0, -1)
end
local function pose(who: any, id: string, charge: number, last: number, time: number, legs: boolean)
	local sample = HeroPose.Artes[id]
	HeroMoves.play(stage.hero(who), function(t)
		return sample(t, charge, last)
	end, time, legs)
end
local function eyes(pos: Vector3, dir: Vector3): (x: number, y: number, z: number) -> Vector3
	local face = CFrame.lookAt(pos, pos + dir)
	return function(x, y, z)
		return face:PointToWorldSpace(V(x, y, z))
	end
end

--------------------------------------------------------------------------------
-- ARTES
--------------------------------------------------------------------------------
type Tech = GameConfig.Technique
type Play = (who: any, mine: boolean, tech: Tech, pos: Vector3, extra: Vector3, more: any, time: any) -> ()
local PLAY: { [string]: Play } = {}
local mirrors: { [any]: () -> () } = {}

-- os sinais que invocam o meteoro: segundo e forma das mãos (cabem em Technique.Signs)
local SEALS: { { any } } = { { 0.26, "Cobra" }, { 0.44, "Carneiro" }, { 0.61, "Cavalo" }, { 0.77, "Passaro" }, { 0.93, "Cobra" }, { 1.08, "Cavalo" }, { 1.22, "Carneiro" }, { 1.42, "Palmas" } }

-- os sinais do Katon, mais curtos
local FIRE_SEALS: { { any } } = { { 0.13, "Cobra" }, { 0.27, "Carneiro" }, { 0.4, "Passaro" }, { 0.54, "Cavalo" }, { 0.68, "Selo" } }
local FIRE_SIGNS = 0.78
-- sinais de mão e fogo pela boca: serve para as três artes de fogo. `last` = quanto dura o sopro
local function katon(who: any, mine: boolean, pos: Vector3, dir: Vector3, charge: number, last: number, length: number, tilt: number, color: Color3)
	local model = stage.hero(who)
	HeroMoves.play(model, function(t)
		return HeroPose.katon(t, FIRE_SEALS, FIRE_SIGNS, charge, charge + last)
	end, charge + last + 0.35, true)
	HandSign.sequence(model, FIRE_SEALS, FIRE_SIGNS + 0.03, color, function(n)
		noise(pos, if n == #FIRE_SEALS then "SinalFim" else "SinalMao", 0.8, 1 + (n * 5 % 4) * 0.04)
	end)
	if mine then
		stage.face(dir)
		stage.rest(charge)
	end
	task.delay(FIRE_SIGNS, noise, pos, "Dash", 0.45, 0.55) -- o ar entrando
	task.delay(charge, function()
		noise(pos, "Fogo", 1, 0.85)
		VfxArtes.breath(function()
			local head = model and model:FindFirstChild("Head")
			local root = rootOf(who)
			if head and head:IsA("BasePart") and root then
				local mouth = head.CFrame * V(0, -head.Size.Y * 0.2, -head.Size.Z * 0.56)
				return CFrame.lookAt(mouth, mouth + root.CFrame.LookVector) * CFrame.Angles(math.rad(tilt), 0, 0)
			end
			return nil
		end, length, last)
	end)
end

-- começo e duração vêm do servidor: quem recebe o aviso atrasado entra no meio da cena e a batida cai junto com o dano
function PLAY.Estrela(who, mine, tech, pos, extra, started, time)
	local start = if type(started) == "number" then started else workspace:GetServerTimeNow()
	local signs = tech.Signs or 0
	local fall = (if type(time) == "number" then time else tech.Fall or 6.5) - signs
	local late = math.max(0, workspace:GetServerTimeNow() - start)
	local model = stage.hero(who)
	if late < signs * 0.5 then
		local dir = flat(extra)
		HeroMoves.play(model, function(t)
			if t < signs then
				return HeroPose.seals(t, SEALS, signs)
			end
			return HeroPose.Artes.Estrela(t - signs, tech.Charge, fall)
		end, signs + fall + 0.7, false)
		HandSign.sequence(model, SEALS, signs + 0.06, tech.Color, function(n)
			local root = rootOf(who)
			local at = if root then root.Position else pos
			noise(at, if n == #SEALS then "SinalFim" else "SinalMao", 0.95, 0.94 + (n * 5 % 4) * 0.045)
			if mine then
				CameraCine.shake(if n == #SEALS then 0.16 else 0.05, 0.12)
			end
		end)
		if mine then
			stage.face(dir)
			stage.rest(signs)
			local at = eyes(pos, dir)
			CameraCine.play({ -- as mãos de perto, o rosto por trás delas e um recuo quando o último sinal fecha
				{ At = 0, Eye = at(3.4, 1.5, -6.6), Look = at(0, 0.9, -0.9), Fov = 46, Cut = true },
				{ At = SEALS[4][1], Eye = at(2, 1.3, -6), Look = at(0, 1, -0.9), Fov = 41, Roll = -3 },
				{ At = SEALS[4][1] + 0.01, Eye = at(-4.6, 0.8, -4.8), Look = at(0, 1, -0.9), Fov = 42, Roll = 4, Cut = true },
				{ At = SEALS[#SEALS][1] - 0.02, Eye = at(-3.8, 0.9, -5), Look = at(0, 1.05, -0.9), Fov = 39, Roll = 3 },
				{ At = SEALS[#SEALS][1], Eye = at(0, 0.7, -5.6), Look = at(0, 1.25, -0.6), Fov = 40, Cut = true },
				{ At = signs + 1, Eye = at(0, 0.1, -7.4), Look = at(0, 1.4, -0.6), Fov = 50 },
			}, signs + 1)
		end
		task.delay(signs - late, VfxZenite.play, who, pos, extra, start + signs, mine, tech.Radius)
	else -- chegou atrasado: entra direto na queda
		local left = math.max(0.05, signs + fall - late)
		pose(who, "Estrela", math.min(tech.Charge, left * 0.78), left, left + 0.7, false)
		task.delay(math.max(0, signs - late), VfxZenite.play, who, pos, extra, start + signs, false, tech.Radius)
	end
end

-- Katon: Mar de Fogo (E): o sopro bate no chão na frente e o fogo se abre em volta
function ArtesClient.skill(who: any, mine: boolean, power: GameConfig.Power, pos: Vector3)
	local windup = power.SkillWindup or 0
	local root = rootOf(who)
	local dir = flat(if root then root.CFrame.LookVector else V(0, 0, -1))
	katon(who, mine, pos, dir, windup - 0.1, 0.8, 15, -24, power.SecondaryColor or power.AuraColor)
	task.delay(windup, function()
		VfxGuerra.skill(pos, power.SkillRadius)
		noise(pos, "Blast", 0.7, 0.8)
		rumble(pos, 1.2, 0.4, 100)
		if mine then
			stage.punch(6, 0.35)
			stage.notify(power.SkillName .. "!", power.AuraColor)
		end
	end)
end

function PLAY.Muralha(who, mine, tech, pos, extra)
	local dir = flat(extra)
	katon(who, mine, pos, dir, tech.Charge, 0.95, 26, -2, tech.Color)
	VfxArtes.wall(pos, dir, tech.Radius, tech.Range, tech.Speed, tech.Charge)
	noise(pos, "Train", 0.5, 0.55)
	task.delay(tech.Charge, function()
		noise(pos, "Skill", 0.9, 0.5)
		rumble(pos, 1.3, 0.5, 120)
		for i = 1, 4 do -- o ronco acompanha a parede
			task.delay(i * 0.45, noise, pos + dir * i * tech.Speed * 0.45, "Skill", 0.5, 0.4 + i * 0.03)
		end
	end)
end

function PLAY.Mare(who, mine, tech, pos, extra)
	local dir = flat(extra)
	katon(who, mine, pos, dir, tech.Charge, 1.2, 30, -4, tech.Color)
	VfxArtes.tide(pos, dir, tech.Radius, tech.Range, tech.Speed, tech.Charge, tech.Duration)
	noise(pos, "Awaken", 0.5, 0.5)
	task.delay(tech.Charge, function()
		thud(pos, 0.8, 0.6)
		rumble(pos, 1.8, 0.6, 140)
		if mine then
			stage.flash(tech.Color, 0.25)
			stage.punch(10, 0.7)
		end
	end)
end

function PLAY.Queda(who, mine, tech, pos, extra)
	local dir = flat(extra)
	local hit = pos + extra
	local first = tech.Charge + tech.Speed
	local second = first + tech.TickInterval
	pose(who, "Queda", tech.Charge, second, second + 0.9, false)
	task.spawn(HandSign.show, stage.hero(who), "Selo", tech.Charge, tech.Color)
	VfxArtes.twins(hit, dir, tech.Radius, tech.Charge, tech.Speed, tech.TickInterval)
	noise(pos, "Train", 0.7, 0.5)
	task.delay(tech.Charge, noise, hit, "Awaken", 0.8, 0.35)
	for n, at in ipairs({ first, second }) do
		task.delay(at - 0.8, noise, hit, "Skill", 0.8, 0.3)
		task.delay(at, function()
			thud(hit, 1, if n == 1 then 0.45 else 0.34)
			rumble(hit, 1.6 + n * 1.4, 0.6 + n * 0.4, 320)
			if mine then
				CameraCine.shake(0.8 + n * 1.2, 0.5 + n * 0.3)
				ImpactFrames.play(hit, if n == 2 then ImpactFrames.Strong else ImpactFrames.Light)
				stage.flash(Color3.new(1, 1, 1), 0.3 + n * 0.2)
			end
		end)
	end
	if mine then
		local at = eyes(pos, dir)
		local far = extra.Magnitude
		CameraCine.play({
			{ At = 0, Eye = at(-2.6, 0.6, -5.6), Look = at(0, 1.3, -0.4), Fov = 48, Cut = true },
			{ At = tech.Charge - 0.05, Eye = at(-1.2, 0.9, -4.8), Look = at(0, 1.5, -0.4), Fov = 38, Roll = -4 },
			-- de baixo: a pessoa pequena e o céu se abrindo
			{ At = tech.Charge, Eye = at(5, -1.6, 9), Look = at(-14, 70, -far * 0.6), Fov = 74, Cut = true },
			{ At = first - 0.35, Eye = at(6, -1.4, 11), Look = at(-4, 24, -far), Fov = 80, Roll = 5 },
			-- de longe, para caber a explosão e o segundo chegando
			{ At = first - 0.3, Eye = at(80, 26, -far + 52), Look = at(0, 22, -far), Fov = 66, Cut = true },
			{ At = second - 0.12, Eye = at(70, 14, -far + 64), Look = at(0, 34, -far), Fov = 72 },
			{ At = second + 1, Eye = at(92, 40, -far + 78), Look = at(0, 12, -far), Fov = 78, Roll = -3 },
		}, second + 1)
	end
end

function PLAY.Espelho(who, mine, tech, pos, _extra)
	pose(who, "Espelho", 0, tech.Duration, tech.Duration + 0.4, false)
	local stop = VfxArtes.mirror(placeOf(who), tech.Duration)
	mirrors[who] = stop
	noise(pos, "Awaken", 0.6, 1.3)
	if mine then
		stage.punch(-5, 0.5)
	end
end

function PLAY.Sombras(who, _mine, tech, pos, extra)
	pose(who, "Sombras", tech.Charge, tech.Charge, tech.Charge + 1, false)
	task.spawn(HandSign.show, stage.hero(who), "Selo", tech.Charge, tech.Color)
	stage.sound("Train", 0.5 * near(pos, 200), 0.45)
	local dir = flat(extra)
	VfxArtes.shades(who, stage.hero(who), function()
		local root = rootOf(who)
		return if root then root.CFrame else CFrame.lookAt(pos, pos + dir)
	end, math.floor(tech.Range), tech.Charge, tech.Duration)
	task.delay(tech.Charge, noise, pos, "Awaken", 0.7, 0.4)
end

function PLAY.Olhar(who, mine, tech, pos, extra, victim, time)
	pose(who, "Olhar", tech.Charge, tech.Charge, tech.Charge + 0.7, false)
	local span = if type(time) == "number" then time else tech.Duration
	local spot = pos + extra
	local function target(): Vector3?
		local root = typeof(victim) == "Instance" and victim:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			spot = root.Position
		end
		return spot
	end
	VfxArtes.gaze(pos, target, tech.Charge, span)
	noise(pos, "Train", 0.6, 0.7)
	task.delay(tech.Charge, noise, spot, "Awaken", 0.8, 0.5)
	task.delay(tech.Charge + span, function()
		noise(spot, "Crit", 0.8, 1.5)
		noise(spot, "Ultimate", 0.6, 0.7)
		rumble(spot, 1, 0.3, 90)
	end)
	if mine then
		local at = eyes(pos, flat(extra))
		CameraCine.play({ { At = 0, Eye = at(0.5, 1.7, -4), Look = at(0, 1.5, 0), Fov = 40, Cut = true }, { At = tech.Charge * 0.95, Eye = at(0.2, 1.6, -2.5), Look = at(0, 1.55, 0), Fov = 24 } }, tech.Charge)
		task.delay(tech.Charge, stage.flash, tech.Color, 0.45)
	elseif stage.hero(Players.LocalPlayer) == victim then -- quem caiu na ilusão vê o mundo dela
		task.delay(tech.Charge, function()
			stage.flash(tech.Color, 0.85)
			stage.punch(-22, span * GameConfig.Pvp.StunFactor)
		end)
	end
end

function PLAY.Dreno(who, _mine, tech, pos, _extra)
	local total = tech.Charge + tech.Duration
	pose(who, "Dreno", tech.Charge, total, total + 0.2, true)
	VfxArtes.drain(who, placeOf(who), function()
		local here = rootOf(who)
		local list: { Vector3 } = {}
		local folder = workspace:FindFirstChild("Enemies")
		if here then
			for _, m in ipairs(if folder then folder:GetChildren() else {}) do
				local root = m:FindFirstChild("HumanoidRootPart")
				local config = GameConfig.getEnemy(m:GetAttribute("EnemyId") :: any)
				if root and root:IsA("BasePart") and config and m:GetAttribute("Alive") and (root.Position - here.Position).Magnitude <= tech.Radius + GameConfig.reachOf(config) then
					table.insert(list, root.Position)
				end
			end
		end
		return list
	end, tech.Radius, tech.Charge, tech.Duration)
	for i = 0, math.floor(tech.Duration / 0.5) do
		task.delay(tech.Charge + i * 0.5, noise, pos, "Train", 0.35, 0.6 + i * 0.08)
	end
end

function PLAY.QuedaEclipse(who, mine, tech, pos, extra, victim, heavy) -- `heavy` = chefe: não sai do lugar
	local hit = tech.Charge + tech.Duration
	pose(who, "QuedaEclipse", tech.Charge, hit, hit + 0.8, true)
	local spot = pos + extra
	local dir = flat(extra)
	VfxEclipse.play(who, function(): Vector3?
		local model = stage.hero(who)
		local arm = model and (model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm"))
		if arm and arm:IsA("BasePart") then
			return arm.Position + (if arm.Name == "Right Arm" then arm.CFrame.UpVector * -arm.Size.Y * 0.5 else Vector3.zero)
		end
		return pos + dir * 1.6
	end, function(): Vector3?
		local root = typeof(victim) == "Instance" and victim:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			spot = root.Position
		end
		return spot
	end, tech.Charge, tech.Speed, tech.Duration, tech.Radius, heavy == true, function(ground)
		thud(ground, 1, 0.42)
		noise(ground, "Slam", 0.9, 0.9)
		rumble(ground, 2.4, 0.6, 170)
		if mine then
			CameraCine.shake(1.3, 0.45)
			ImpactFrames.play(ground, ImpactFrames.Light)
			stage.flash(VfxEclipse.Crown, 0.4)
		end
	end)
	noise(pos, "Train", 0.6, 0.6)
	task.delay(tech.Charge, noise, spot, "Dash", 0.8, 0.6)
	task.delay(tech.Charge + tech.Speed, noise, pos, "Awaken", 0.7, 0.45)
	if mine then
		stage.face(dir)
		stage.rest(hit)
		stage.punch(-7, tech.Charge + tech.Speed)
		task.delay(hit, stage.punch, 11, 0.4)
	end
end

function PLAY.OlharTempestade(who, mine, _tech, pos, extra)
	local fase = if typeof(who) == "Instance" and who:IsA("Player") then who:GetAttribute("Gotas") else nil
	if typeof(fase) == "number" and fase > 0 then
		OlharCena.awaken(stage.hero(who), mine, pos, fase) -- ainda juntando as gotas
		return
	end
	OlharCena.play(stage.hero(who), mine, pos, flat(extra))
end
function PLAY.GuardiaoImperfeito(who, _mine, _tech, pos, extra)
	if typeof(who) == "Instance" and who:IsA("Player") then
		ImperfeitoCliente.call(who, pos, flat(extra))
	end
end
function PLAY.OlhoEterno(who, mine, _tech, pos, extra) -- os mesmos olhos e a mesma cena, com o par do GuerraIndigo no fim
	OlharCena.play(stage.hero(who), mine, pos, flat(extra), OlharCena.War)
end

function PLAY.GetsugaFinal(who, mine, tech, pos, extra) -- a cena do arquivo do dono do jogo
	if mine then
		stage.rest(tech.Duration)
	end
	CenaIchigoFinal.play(who, stage.hero(who), pos, flat(extra), if mine then { shake = stage.shake, flash = stage.flash } else nil, not Ajustes.calm())
end

function PLAY.CorteDuplo(who, mine, tech, pos, extra) -- Sukuna: o corpo é o do arquivo do dono do jogo; os cortes são os mesmos dos outros golpes dele
	local dir = flat(extra)
	if mine then
		stage.rest(tech.Duration)
	end
	VfxSukuna.twin(stage.hero(who), placeOf(who), pos, dir, tech, function(i)
		thud(pos + dir * 6, if i == 1 then 0.45 else 0.6, 1.15)
		if mine then
			stage.shake(if i == 1 then 0.7 else 1.1, 0.25)
		end
	end)
end

-- avisos que vêm no meio de uma arte
local function follow(who: any, mine: boolean, power: GameConfig.Power, kind: string, pos: Vector3, extra: any, more: any): boolean
	if kind == "EspelhoOnda" then
		local strong = extra ~= nil and more == true
		local stop = mirrors[who]
		mirrors[who] = nil
		if stop then
			stop()
		end
		HeroMoves.play(stage.hero(who), function(t)
			return HeroPose.Artes.Espelho(t + 1, 0, 1)
		end, 0.45, false)
		VfxArtes.mirrorBurst(pos, 30, strong)
		thud(pos, if strong then 0.9 else 0.5, if strong then 0.8 else 1)
		rumble(pos, if strong then 1.8 else 0.8, 0.4, 110)
		if mine and strong then
			ImpactFrames.play(pos, ImpactFrames.Light)
			stage.notify("REBATEU!", GOLD)
			stage.punch(12, 0.4)
		end
	elseif kind == "SombraGolpe" then
		VfxArtes.shadeStrike(who, pos, if type(more) == "number" then more else 1, 0.22)
		task.delay(0.22, noise, pos, "Hit", 0.4, 1.2 + math.random() * 0.4)
	elseif kind == "SombrasFim" then
		VfxArtes.endShades(who)
	elseif kind == "DrenoGolpe" then
		VfxArtes.absorb(pos)
		noise(pos, "Awaken", 0.6, 1.5)
	elseif kind == "EclipsePuxa" then
		VfxEclipse.pulled(who, pos)
	elseif kind == "EclipseFim" then
		VfxEclipse.stop(who)
	elseif kind == "DrenoFim" then
		VfxArtes.endDrain(who)
		HeroMoves.stop(stage.hero(who) :: any)
	elseif kind == "Arsenal" then
		for _, art in ipairs(GameConfig.Arsenal) do
			if art.Id == more and typeof(extra) == "Vector3" and stage.giant(who) then
				ArtesClient.arsenal(who, mine, power, art, pos, flat(extra))
			end
		end
	else
		return false
	end
	return true
end

-- devolve true se o aviso era de uma arte (o ClientController cuida dos outros)
function ArtesClient.play(who: any, mine: boolean, power: GameConfig.Power, kind: string, pos: Vector3, extra: any, more: any, time: any): boolean
	if follow(who, mine, power, kind, pos, extra, more) then
		return true
	end
	local act = PLAY[kind]
	if not act or typeof(extra) ~= "Vector3" then
		return false
	end
	for _, tech in ipairs(power.Techniques or {}) do
		if tech.Id == kind then
			if mine then
				stage.face(extra)
				if tech.Kind == "Twin" then
					task.delay(tech.Charge, stage.cutIn, tech.Name, power.Name, tech.Color)
				elseif tech.Kind ~= "Slash" then -- a cena não leva título
					stage.notify(tech.Name .. "!", tech.Color)
				end
			end
			act(who, mine, tech, pos, extra, more, time)
			return true
		end
	end
	return false
end

function ArtesClient.preload(mine: boolean?)
	task.delay(1, OlharTempestade.preload, mine) -- os olhos da tecla Y: o rosto para todos, os da tela só para quem usa
	VfxArtes.preload()
	VfxExplosao.preload()
end

--------------------------------------------------------------------------------
-- COLOSSO: passos e arsenal
--------------------------------------------------------------------------------
local BLUE: VigiaArtes.Tint = { fire = Color3.fromRGB(40, 120, 255), pale = Color3.fromRGB(150, 205, 255), soot = Color3.fromRGB(14, 40, 120), k = Colosso.Meters / 120 }
-- a pisada dele racha e queima o chão, como a do Vigia, só que em azul. `mine` = quem está na testa dele sente sempre
function ArtesClient.tread(mine: boolean): (pos: Vector3, power: number) -> ()
	return function(pos, power)
		VigiaArtes.tread(pos, power, mine, BLUE)
	end
end
function ArtesClient.step(pos: Vector3, power: number) -- poeira e tremor da pisada do Vigia
	noise(pos, "Ultimate", 0.12 + power * 0.3, 0.32 + math.random() * 0.05)
	rumble(pos, 0.25 + power * 0.7, 0.16, 110)
end

-- a investida anda com quem usou: o cliente é dono da física do próprio personagem; o servidor confere o trajeto no dano
local function dash(dir: Vector3, distance: number, speed: number)
	local root = rootOf(Players.LocalPlayer)
	if not root then
		return
	end
	local model = root.Parent :: Instance
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { model }
	for _, name in ipairs({ "LocalFx", "Enemies" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	params.FilterDescendantsInstances = skip
	local started, from = os.clock(), root.Position
	while root.Parent and os.clock() - started < distance / speed do
		local here = root.Position
		if ((here - from) * V(1, 0, 1)).Magnitude >= distance then
			break
		end
		-- para antes de parede e de beirada
		if workspace:Raycast(here, dir * 7, params) or not workspace:Raycast(here + dir * 8, V(0, -14, 0), params) then
			break
		end
		root.AssemblyLinearVelocity = dir * speed + V(0, math.min(0, root.AssemblyLinearVelocity.Y), 0)
		task.wait()
	end
	if root.Parent then
		root.AssemblyLinearVelocity = V(0, root.AssemblyLinearVelocity.Y, 0)
	end
end

function ArtesClient.arsenal(who: any, mine: boolean, power: GameConfig.Power, art: GameConfig.TitanArt, pos: Vector3, dir: Vector3)
	local travel = if art.Shape == "Dash" then art.Range / art.Speed else 0
	local hit = art.Charge + travel + (if art.Shape == "Dash" then GameConfig.DashFinish else 0)
	local supreme = art.Shape == "Supreme"
	Colosso.perform(who, art.Id, dir, hit)
	local where = placeOf(who)
	VfxArtes.gather(pos, function()
		local list = { Colosso.tip(who, "R") }
		table.insert(list, Colosso.tip(who, "L"))
		return list :: { Vector3 }
	end, art.Charge, supreme)
	noise(pos, "Train", 0.6, 0.4)
	task.delay(math.max(0, art.Charge - 0.22), noise, pos, "Hit", 0.9, 0.4) -- a lâmina corta o ar antes de bater
	if mine then
		stage.face(dir)
		stage.rest(hit + 0.6)
		if not supreme then
			stage.notify(art.Name .. "!", art.Color)
			stage.punch(-6, art.Charge)
		end
	end
	local function impact(at: Vector3, force: number)
		thud(at, 1, 0.42)
		rumble(at, 1.4 + force * 1.6, 0.4 + force * 0.5, 480)
		if mine then
			ImpactFrames.play(at, if force > 0.9 then ImpactFrames.Strong else ImpactFrames.Light)
			stage.punch(8 + force * 10, 0.5 + force * 0.4)
		end
	end
	if art.Shape == "Dash" then
		task.delay(art.Charge, function()
			if not stage.giant(who) then
				return
			end
			VfxArtes.dashStart(pos)
			noise(pos, "Ultimate", 0.9, 0.55)
			rumble(pos, 1.6, 0.4, 160)
			if mine then
				task.spawn(dash, dir, art.Range, art.Speed)
				stage.punch(18, 0.6)
			end
			local steps = math.floor(art.Range / 20)
			for i = 1, steps do
				task.delay(travel * i / steps, function()
					VfxArtes.dashTrail(where() or pos, dir)
				end)
			end
			task.wait(hit - art.Charge)
			local here = where()
			if here and stage.giant(who) then
				VfxArtes.cut(here, dir, art.Width * 2, 0.25)
				VfxArtes.cut(here, dir, art.Width * 1.8, -0.25)
				impact(here + dir * 24 * U, 0.5)
			end
		end)
		return
	end
	if supreme then
		for i, at in ipairs(GameConfig.SupremeCuts) do
			task.delay(at, function()
				if stage.giant(who) then
					VfxArtes.cut(pos, dir, 34 * U, if i == 1 then -0.5 else 0.5)
					thud(pos, 0.8, 0.55)
					rumble(pos, 1.6, 0.35, 220)
					if mine then
						CameraCine.shake(1.4, 0.35)
					end
				end
			end)
		end
		if mine then
			stage.cutIn(art.Name, power.Name, art.Color)
			local at = eyes(pos, dir)
			local a, b = GameConfig.SupremeCuts[1], GameConfig.SupremeCuts[2]
			CameraCine.play({
				{ At = 0, Eye = at(-14 * U, 4 * U, -40 * U), Look = at(0, 26 * U, 0), Fov = 62, Cut = true }, -- rente ao chão, subindo
				{ At = a - 0.45, Eye = at(-7 * U, 45 * U, -22 * U), Look = at(0, 49 * U, 0), Fov = 48 }, -- o rosto e os olhos acendendo
				{ At = a - 0.4, Eye = at(46 * U, 20 * U, -52 * U), Look = at(0, 22 * U, -8 * U), Fov = 70, Cut = true },
				{ At = b - 0.3, Eye = at(34 * U, 14 * U, -66 * U), Look = at(0, 24 * U, -10 * U), Fov = 68, Roll = 5 },
				{ At = b - 0.25, Eye = at(-48 * U, 12 * U, -60 * U), Look = at(0, 24 * U, -10 * U), Fov = 68, Cut = true },
				{ At = b + 0.45, Eye = at(-42 * U, 6 * U, -66 * U), Look = at(0, 30 * U, -6 * U), Fov = 72, Roll = -5 },
				{ At = b + 0.5, Eye = at(0, 78 * U, 46 * U), Look = at(0, 40 * U, -20 * U), Fov = 60, Cut = true }, -- por cima do ombro, espadas no alto
				{ At = art.Charge - 0.12, Eye = at(0, 70 * U, 34 * U), Look = at(0, 34 * U, -24 * U), Fov = 50 },
				{ At = art.Charge - 0.06, Eye = at(96 * U, 24 * U, -54 * U), Look = at(0, 24 * U, -22 * U), Fov = 74, Cut = true }, -- de lado, o impacto inteiro
				{ At = art.Charge + 1.1, Eye = at(112 * U, 36 * U, -66 * U), Look = at(0, 18 * U, -22 * U), Fov = 80 },
			}, art.Charge + 1.1)
		end
	end
	task.delay(art.Charge, function()
		if not stage.giant(who) then
			return
		end
		VfxArtes.arsenal(art.Id, pos, dir, art)
		impact(pos + dir * (if supreme then art.Range else 24 * U), if supreme then 1 else 0.55)
		if mine and supreme then
			CameraCine.shake(3, 1)
			stage.flash(GOLD, 0.7)
		end
	end)
end

return ArtesClient
