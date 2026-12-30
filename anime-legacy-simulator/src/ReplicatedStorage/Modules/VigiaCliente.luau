--!strict
-- VigiaCliente (ModuleScript) — ReplicatedStorage > Modules > VigiaCliente
-- Liga o Vigia da Tempestade (VigiaAlado) a cada jogador. Quem decide se ele está em campo é o SERVIDOR, pelo atributo "VigiaUntil" (hora em que
-- acaba; 0 = não há gigante), e se ele está com as espadas, pelo "VigiaLaminas" (tecla 7). Aqui ficam: chamar e desfazer o desenho, os cortes do clique e a câmera de longe de quem está no peito dele.

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local VigiaAlado = require(script.Parent:WaitForChild("VigiaAlado"))
local GuardiaoOsso = require(script.Parent:WaitForChild("GuardiaoOsso"))
local GuardiaoDesperto = require(script.Parent:WaitForChild("GuardiaoDesperto"))
local ImperfeitoCliente = require(script.Parent:WaitForChild("ImperfeitoCliente"))
local GuardiaoCliente = require(script.Parent:WaitForChild("GuardiaoCliente"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local OlharTempestade = require(script.Parent:WaitForChild("OlharTempestade"))
local OlharCena = require(script.Parent:WaitForChild("OlharCena"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local VigiaArtes = require(script.Parent:WaitForChild("VigiaArtes"))
local VfxDestroco = require(script.Parent:WaitForChild("VfxDestroco"))
local kit = Vfx.kit
local V = Vector3.new

local VigiaCliente = {}
function VigiaCliente.preload(mine: boolean?)
	VigiaAlado.preload()
	task.spawn(function()
		GuardiaoOsso.preload()
		GuardiaoDesperto.preload() -- o segundo toque da tecla G
		GuardiaoOsso.preloadPlate() -- a armadura, do terceiro toque
	end) -- a forma imperfeita, que aparece na chegada
	task.delay(2, OlharTempestade.preload, mine) -- os olhos da tecla Y: o rosto para todos, os da tela só para quem usa
end
export type Tools = {
	lift: (studs: number) -> (), -- sobe a câmera normal
	sound: (name: string, volume: number, speed: number?) -> (),
	rest: (time: number) -> (), -- quanto falta para o próximo clique valer
	face: (dir: Vector3) -> (),
	notify: (text: string, color: Color3) -> (),
	cutIn: (title: string, line: string, color: Color3) -> (),
	flash: (color: Color3, power: number) -> (),
	step: (pos: Vector3, power: number) -> (), -- poeira, som e tremor de uma pisada
}
local tools: Tools?
local player = Players.LocalPlayer
VigiaCliente.Zoom = { Near = 20, Start = 168, Far = 400 } -- a roda do mouse vai de perto do peito até o gigante inteiro

local bones: { [Model]: boolean } = {} -- quem está com o guardião de ossos (aparelho que não monta as malhas)

VigiaCliente.Guardiao = GuardiaoCliente -- os guardiões do Despertar de Kakashi, Shisui e Ituchi
VigiaCliente.Imperfeito = ImperfeitoCliente -- a forma da tecla G; o ClientController chega nela por aqui (ele já está no limite de variáveis)
function VigiaCliente.left(who: Player): number
	return ((who:GetAttribute("VigiaUntil") or 0) :: number) - workspace:GetServerTimeNow()
end
-- o corpo de quem chamou; nil quando saiu, caiu ou trocou de personagem: o gigante se desfaz
local function follow(model: Model): () -> CFrame?
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	return function()
		return if root and root:IsA("BasePart") and root.Parent and model.Parent and (not hum or hum.Health > 0) then root.CFrame else nil
	end
end
-- põe o gigante em campo (se ainda não estiver). true = apareceu agora. `arrive` = segundos da chegada com cena; `wait` = quando ele nasce
function VigiaCliente.call(model: Model?, life: number, rise: number?, arrive: number?, wait: number?): boolean
	if not model or VigiaAlado.active(model) or bones[model] then
		return false
	end
	local where = follow(model)
	if VigiaAlado.ready() then
		VigiaAlado.summon(model, where, life, nil, rise, arrive, wait)
	else
		bones[model] = true
		local stop = os.clock() + life
		GuardiaoOsso.show(function()
			local at = where()
			local alive = at and bones[model] and os.clock() < stop
			return if at and alive then CFrame.new(at.Position + kit.GROUND) * at.Rotation * CFrame.new(0, 0, 5) else nil
		end, 1.15, 1, life)
		task.delay(life, function()
			bones[model] = nil
		end)
	end
	local who = Players:GetPlayerFromCharacter(model)
	if who then
		if who:GetAttribute("VigiaLaminas") == true then
			VigiaAlado.arm(model, true)
		end
		task.delay(3, function() -- o servidor não confirmou: não fica desenho sem gigante de verdade
			if who.Character == model and VigiaCliente.left(who) <= 0 then
				VigiaCliente.dismiss(model)
			end
		end)
	end
	return true
end
function VigiaCliente.dismiss(model: Model?)
	if model then
		bones[model] = nil
		VigiaAlado.finish(model)
	end
end
function VigiaCliente.riding(who: Player): boolean
	return VigiaAlado.active(who.Character) and VigiaCliente.left(who) > 0
end

-- o que a batida das lâminas faz no chão
function VigiaCliente.crash(tip: Vector3, ground: Vector3, radius: number, heavy: boolean)
	local floor = VfxFormas.land(V(tip.X, ground.Y, tip.Z), 40)
	if not VigiaArtes.visible(floor) then
		return
	end
	local soil = kit.soil(floor).color
	kit.flash(floor + V(0, 1.5, 0), VigiaAlado.Pale, 2)
	kit.groundRing(floor + V(0, 0.3, 0), VigiaAlado.Pale, radius * 1.3, 0.6, 1.4)
	kit.dust(floor, radius * (if heavy then 1.4 else 0.9), soil)
	VigiaArtes.clouds(floor, radius * (if heavy then 1.1 else 0.7), if heavy then 7 else 4)
	VfxDestroco.smash(floor, radius * (if heavy then 1.7 else 1.2), if heavy then 1.4 else 1)
	if heavy then
		kit.cracks(floor, radius, VigiaAlado.Lilac, 10, 1.8)
		kit.scorch(floor, radius * 0.6, 3)
	end
end

-- um clique com o gigante em campo (o servidor já aceitou): ele corta à frente; `step` negativo = soca, porque está sem espadas
function VigiaCliente.slash(who: Player, pos: Vector3, dir: Vector3, step: number)
	local rule = GameConfig.Vigia
	local mine = who == player
	local bare = step < 0 -- sem espadas: soco
	step = math.clamp(math.abs(step), 1, 3)
	VigiaAlado.slash(who.Character, step, dir, rule.Hit, function(_, tip)
		if bare then
			VigiaArtes.punch(tip, pos + kit.GROUND, dir, step, VigiaCliente.crash)
		else
			VigiaCliente.crash(tip, pos + kit.GROUND, 14, step == 3)
			VigiaArtes.petals(tip, dir)
		end
		if mine and tools then
			tools.sound("Slam", 0.6, 0.75)
			CameraCine.shake(if step == 3 then 1.1 else 0.7, 0.35)
		end
	end, bare)
	if mine and tools then
		tools.rest(rule.Every + 0.02)
		tools.face(dir)
		tools.sound(if bare then "Vento" else "Lamina", 0.6, 0.55)
	end
end

-- um golpe próprio dele (GameConfig.VigiaArsenal), já aceito pelo servidor
function VigiaCliente.art(who: Player, pos: Vector3, dir: Vector3, id: any)
	for _, art in ipairs(GameConfig.VigiaArsenal) do
		if art.Id == id then
			local mine = who == player
			if mine and tools then
				tools.rest(art.Charge + 0.7)
				tools.face(dir)
				if art.Shape == "Supreme" then
					tools.cutIn(art.Name, "Vigia da Tempestade", art.Color)
				else
					tools.notify(art.Name .. "!", art.Color)
				end
			end
			VigiaArtes.play(who.Character, mine, art, pos, dir, VigiaCliente.crash, if tools then tools.flash else nil)
		end
	end
end

-- a barra do gigante: os seis golpes e, na tecla 7, pegar ou guardar as espadas
local bars: { [boolean]: { any } } = {}
for _, on in ipairs({ true, false }) do
	local list: { any } = table.clone(GameConfig.VigiaArsenal)
	local item: any = table.clone(GameConfig.VigiaLaminas)
	item.Label = if on then "Guardar" else "Espadas"
	table.insert(list, item)
	bars[on] = list
end
function VigiaCliente.bar(): { any }
	return bars[player:GetAttribute("VigiaLaminas") == true]
end
function VigiaCliente.title(title: string, line: string, color: Color3)
	if tools then
		tools.cutIn(title, line, color)
	end
end

local zoomBefore: { number }? = nil
local turn = 0
local function camera(on: boolean)
	if not tools or on == (zoomBefore ~= nil) then
		return
	end
	turn += 1
	local mine = turn
	local Zoom = VigiaCliente.Zoom
	tools.lift(if on then VigiaAlado.Focus * VigiaAlado.Scale - 3 else 0)
	if on then
		zoomBefore = { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
		player.CameraMaxZoomDistance = Zoom.Far
		player.CameraMinZoomDistance = Zoom.Start -- leva a câmera para longe e depois solta a roda do mouse
		task.delay(0.3, function()
			if turn == mine then
				player.CameraMinZoomDistance = Zoom.Near
			end
		end)
	else
		local old = zoomBefore :: { number }
		zoomBefore = nil
		player.CameraMinZoomDistance = old[1]
		player.CameraMaxZoomDistance = math.min(18, old[2]) -- traz a câmera de volta para perto
		task.delay(0.3, function()
			if turn == mine then
				player.CameraMaxZoomDistance = old[2]
			end
		end)
	end
end

local function watch(who: Player)
	OlharCena.watch(who)
	local function check()
		local left = VigiaCliente.left(who)
		if left <= 0 then
			VigiaCliente.dismiss(who.Character)
			if who == player then
				camera(false)
			end
			return
		end
		task.delay(0.5, function() -- quem viu o golpe já tem o gigante; quem entrou agora no servidor recebe só ele, sem a cena
			local time = VigiaCliente.left(who)
			if time > 0.5 then
				VigiaCliente.call(who.Character, time)
				if who == player and VigiaAlado.ready() then
					camera(true)
				end
			end
		end)
	end
	who:GetAttributeChangedSignal("VigiaUntil"):Connect(check)
	who:GetAttributeChangedSignal("VigiaLaminas"):Connect(function()
		local on = who:GetAttribute("VigiaLaminas") == true
		local model = who.Character
		if not model or not VigiaAlado.active(model) or on == VigiaAlado.armed(model) then
			return
		end
		VigiaAlado.arm(model, on, true)
		local mine = who == player
		local root = model:FindFirstChild("HumanoidRootPart")
		local where = if not mine and root and root:IsA("BasePart") then root.Position else nil
		Audio.play("Energia", 0.7, if on then 1.1 else 0.7, where)
		if on then
			task.delay(0.72, function() -- as mãos fecharam nos punhos e arrancam
				if VigiaAlado.active(model) then
					Audio.play("SusanooEspadas", 1, 1, where)
					VigiaArtes.kindle(model)
				end
			end)
		end
		if mine and tools and VigiaCliente.left(who) > 0 then
			tools.notify(if on then "Espadas nas mãos" else "Espadas guardadas", GameConfig.VigiaLaminas.Color)
		end
	end)
	if VigiaCliente.left(who) > 0 then
		task.spawn(function()
			VigiaAlado.preload()
			check()
		end)
	end
end

function VigiaCliente.start(given: Tools)
	tools = given
	VigiaAlado.step = function(pos, power, rider)
		given.step(pos, power)
		VigiaArtes.tread(pos, power, rider == player.Character)
	end
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	Players.PlayerAdded:Connect(watch)
end

return VigiaCliente
