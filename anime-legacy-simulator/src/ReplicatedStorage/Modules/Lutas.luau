--!strict
-- Lutas (ModuleScript) — ReplicatedStorage > Modules > Lutas
-- Junta o desenho de cada lutador (LutasMarcas e EstilosLuta) ao jogo: registra poses e efeitos das habilidades, entrega o jeito de lutar (sequência de
-- cliques) e veste cada personagem com a roupa do lutador equipado. Trocar de lutador tira a roupa antiga. Roda no CLIENTE.

local Players = game:GetService("Players")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxElementos = require(script.Parent:WaitForChild("VfxElementos"))
local RoupaModelo = require(script.Parent:WaitForChild("RoupaModelo"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local Marcas = require(script.Parent:WaitForChild("LutasMarcas"))
local ArcoArtes = require(script.Parent:WaitForChild("ArcoArtes"))
local VfxZoro = require(script.Parent:WaitForChild("VfxZoro"))
local VfxRubro = require(script.Parent:WaitForChild("VfxRubro"))
local VfxSukuna = require(script.Parent:WaitForChild("VfxSukuna"))
local VfxAizen = require(script.Parent:WaitForChild("VfxAizen"))
local VfxGuts = require(script.Parent:WaitForChild("VfxGuts"))
local VfxShikai = require(script.Parent:WaitForChild("VfxShikai"))
local VfxNika = require(script.Parent:WaitForChild("VfxNika"))
local VfxRastro = require(script.Parent:WaitForChild("VfxRastro"))
local FitasBansho = require(script.Parent:WaitForChild("FitasBansho"))
local NuvemGear5 = require(script.Parent:WaitForChild("NuvemGear5"))

local Lutas = {}
export type Style = Espada.Luta & { Sound: string, Limbs: { any }, Draw: (where: () -> Vector3?, target: Vector3, step: number, color: Color3, landed: boolean, onBoom: (center: Vector3) -> ()) -> (), Hit: ((from: Vector3, target: Vector3, step: number, delay: number) -> ())? } -- Hit = a batida própria de quem acerta (sem ela, a do VfxGolpes)
type Art = { Element: any?, Elemento: any, Vfx: { [string]: any }, Poses: { [string]: any }, Luta: Style?, Modelo: string?, Loja: boolean? }
local arts: { [string]: Art } = {}
Lutas.Arts = arts
local function estiloNovo(spec: any, base: { Luta: Style }): Art
	local v,P = Vector3.new,PosePoderes.P
	local n = spec.Index
	local moves: any = {}
	local side = if n%2==0 then 1 else -1
	local function montar(a: any, up: boolean)
		local heavy = a.Slot=="V"
		local step = a.Shape=="Dash" or a.Shape=="Blink"
		local sword = spec.Weapon~=nil
		local kick = n==6 or (n==1 and step)
		local twist = (if sword then 52 else 23+n)*side
		local rise = if heavy then 145 elseif sword then 122 else 65
		local guard = a.Slot=="F"
		local wind = P(if step then 38 else 22,18,v(-7,-twist,4*side),v(5,twist*.6,0),v(rise,30,28),76,v(if heavy then rise else 48,-30,-28),68,{rh=v(if kick then 62 else 22,0,8),rk=54})
		local reach = if guard then 68 elseif kick then -30 elseif heavy then 112 else 88
		local hit = P(if step then 35 else 14,26,v(-15,twist,-9*side),v(9,-twist*.6,0),v(reach,if sword then -42 else 0,if guard then 65 else n*2),6,v(if heavy or guard then reach else -20,0,if guard then -65 else -28),18,{ahead=if step then .48 else .23,up=if kick then .4 else .05,rh=v(if kick then 108 else 16,0,0),rk=6})
		local keys: any={{.58,wind},{1,hit,true}}
		if a.Shape=="Strikes" or a.Shape=="Bolt" or (a.Shape=="Burst" and a.Hits>1) then
			table.insert(keys,{1.29,wind})
			table.insert(keys,{1.57,hit,true})
		end
		table.insert(keys,{if #keys>2 then 2 else 1.44,base.Luta.Guard})
		moves[a.Id]={Keys=keys, Legs=step or heavy or kick, Shake=if heavy then 1.5 elseif up then .8 else .3}
	end
	for _,a in ipairs(spec.Abilities) do montar(a,false) end
	for _,a in ipairs(spec.Awake) do montar(a,true) end
	local luta = base.Luta
	if n == 2 then -- luta e poses próprias, com a espada de saque
		luta = ArcoArtes.Luta
		for id, move in pairs(ArcoArtes.Poses) do
			moves[id] = move
		end
	end
	if n == 4 then -- o clique do Zoro: animação e cortes do arquivo do dono do jogo
		luta = table.clone(base.Luta)
		luta.Clips, luta.Draw = VfxZoro.Clips, VfxZoro.draw
	end
	if n == 19 then -- Guts
		for id, move in pairs(VfxGuts.Poses) do
			moves[id] = move
		end
	end
	if n == 22 then -- Aizen
		for id, move in pairs(VfxAizen.Poses) do
			moves[id] = move
		end
	end
	if n == 19 or n == 21 or n == 22 then -- Guts, Saber e Aizen cortam com a espada da mão: a meia-lua da própria lâmina, sem espadas soltas no ar
		luta = table.clone(base.Luta)
		luta.Draw = Espada.efeito
	end
	if n == 3 then -- Ichigo sem a Bankai
		for id, move in pairs(VfxShikai.Poses) do
			moves[id] = move
		end
		luta = table.clone(base.Luta) -- o clique: animação e cortes do arquivo do dono do jogo
		luta.Clips, luta.Draw, luta.Hit = VfxRubro.Clips, VfxRubro.draw, VfxRubro.hit
	end
	if n == 5 then -- Luffy no Gear 5
		for id, move in pairs(VfxNika.Poses) do
			moves[id] = move
		end
	end
	if n == 6 then -- Shinra: as poses das três formas
		for id, move in pairs(VfxRastro.Poses) do
			moves[id] = move
		end
	end
	if n == 11 then -- Sukuna luta de mãos vazias: o clique vai até o chute do arquivo do dono do jogo
		luta = table.clone(base.Luta)
		luta.Clips, luta.Draw, luta.Livre = VfxSukuna.Clips, VfxSukuna.draw, true
		for id, cast in pairs({ RupturaBaseV = 1, RupturaAltaC = 0.7 }) do -- a flecha: um braço aponta, o outro puxa até o rosto; na soltura ele abre para trás
			local function bow(pull: number, twist: number): any
				return P(20, 24, v(2, -56 - twist, 0), v(0, 52 + twist, 0), v(90, -24, 40), pull, v(92, 54, 0), 2)
			end
			moves[id] = { Keys = { { 0.3, bow(40, 0) }, { 0.92, bow(128, 6) }, { 1, P(26, 30, v(-6, -70, 0), v(4, 64, 0), v(78, 60, 70), 24, v(92, 62, 0), 0), true }, { 1.45, base.Luta.Guard } }, Legs = true, Shake = 1.6 * cast }
		end
	end
	if Marcas.Punches[n] then
		luta = table.clone(base.Luta)
		luta.Draw = Marcas.Punches[n]
	end
	local vfx: any = {}
	for _, list in ipairs({ spec.Abilities, spec.Awake }) do
		for _, a in ipairs(list) do
			vfx[a.Id] = Marcas.draw(n, a)
		end
	end
	return {Modelo=spec.Modelo,Loja=spec.Loja,Luta=luta,Poses=moves,Vfx=vfx,Element=Marcas.of(n).element,Elemento=Marcas.element(n)}
end

for _, id in ipairs(PowerConfig.Fighters) do
	local spec = PowerConfig.Expansao[id]
	if spec.SemGolpes then -- só a roupa: o clique é a luta comum do jogo até as habilidades chegarem
		arts[id] = { Vfx = {}, Poses = {}, Loja = spec.Loja, Modelo = spec.Modelo }
		continue
	end
	local art = estiloNovo(spec, (require :: any)(script.Parent:WaitForChild("EstilosLuta"):WaitForChild(spec.Base)))
	arts[id] = art
	PosePoderes.Moves[id] = art.Poses
	art.Poses.Entrada = { Keys = { { 0.6, art.Luta.Cuts[3][1][2] }, { 1, art.Luta.Cuts[4][2][2], true }, { 1.5, art.Luta.Guard } } } -- quando o jogador escolhe este lutador
	local kit: any = PowerConfig.kit(id)
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		for _, a in ipairs(list) do
			VfxElementos.Arts[a.Id] = { draw = art.Vfx[a.Id], element = art.Elemento, extra = Marcas.extra(a.Id), hold = Marcas.hold(a.Id) }
		end
	end
	for _, kits: any in ipairs({ PowerConfig.SageKits, PowerConfig.ToadKits, PowerConfig.SunKits, PowerConfig.TailKits, PowerConfig.BanshoKits }) do -- os golpes dos modos do Vendaval: desenho e material próprios, para qualquer lutador
		for _, a in ipairs(kits[id] or {}) do
			VfxElementos.Arts[a.Id] = { draw = Marcas.draw(a.Marca, a), element = Marcas.element(a.Marca), extra = Marcas.extra(a.Id), hold = Marcas.hold(a.Id) }
		end
	end
end

-- o clique que acertou: o efeito do pacote do dono do jogo, no lugar do acerto
function Lutas.bate(who: any, from: Vector3, target: Vector3, step: number, delay: number)
	local luta = Lutas.of(who)
	if luta and luta.Hit then
		luta.Hit(from, target, step, delay)
	else
		VfxGolpes.punch(who, from, target, step, delay)
	end
end

-- jeito de lutar de um jogador; nil = a luta comum
function Lutas.of(who: any): Style?
	local id = if typeof(who) == "Instance" then who:GetAttribute("EquippedPower") else nil
	local art = if type(id) == "string" then arts[id] else nil
	return if art then art.Luta else nil
end

--------------------------------------------------------------------------------
-- ROUPA: peças presas no corpo (R6; no R15 vai na peça mais parecida)
--------------------------------------------------------------------------------
local OWN: { [string]: { string } } = { Cabelo = { "Head" }, Camisa = { "Torso", "RightArm", "LeftArm" }, Calca = { "RightLeg", "LeftLeg" } } -- opção da página APARÊNCIA -> membros
function Lutas.strip(char: Model)
	if not char:GetAttribute(RoupaModelo.Form) then -- na troca do meio da cena elas continuam no ar
		FitasBansho.off(char)
		NuvemGear5.off(char)
	end
	RoupaModelo.strip(char)
	local old = char:FindFirstChild("Traje")
	if old then
		old:Destroy()
	end
end
-- `still` = cópia parada de uma janela (sem peças balançando)
function Lutas.dress(char: Model, id: string, still: boolean?): Model?
	Lutas.strip(char)
	local art = arts[id]
	if not art then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Traje"
	if art.Modelo then -- o lutador tem um modelo inteiro do dono do jogo
		RoupaModelo.wear(char, art.Modelo, model)
		model.Parent = char
		return model
	end
	-- o que o jogador escolheu na página APARÊNCIA vale mais que a roupa do lutador: ela deixa livre o cabelo, o tronco e os braços ou as pernas
	local own: { [string]: boolean } = {}
	for slot, limbs in pairs(OWN) do
		if char:GetAttribute("Aparencia" .. slot) then
			for _, limb in ipairs(limbs) do
				own[limb] = true
			end
		end
	end
	if art.Loja then -- o lutador veste itens da loja do Roblox
		RoupaModelo.shop(char, id, model, own)
		model.Parent = char
		if not still and id == GameConfig.Banshoman.Power and char:GetAttribute(RoupaModelo.Form) then
			task.spawn(FitasBansho.on, char)
		elseif not still and id == "MolaRubra" and char:GetAttribute(RoupaModelo.Form) then
			task.spawn(NuvemGear5.on, char, true)
		end
		return model
	end
	return nil
end

function Lutas.start()
	local function dress(who: Player)
		local char = who.Character
		if not char then
			return
		end
		local power = GameConfig.getPower(who:GetAttribute("EquippedPower") :: any)
		if not power or not arts[power.Id] then
			Lutas.strip(char)
			return
		end
		local function same(): boolean
			return who.Character == char and who:GetAttribute("EquippedPower") == power.Id
		end
		for _ = 1, 20 do -- espera as mãos do R6
			if char:FindFirstChild("RightHand") or (PowerConfig.Expansao[power.Id] and char:FindFirstChild("Right Arm")) then
				break
			end
			task.wait(0.25)
		end
		if not same() then
			return
		end
		Lutas.dress(char, power.Id)
	end
	-- a roupa da loja que muda no Despertar (GameConfig.RoupaLutadores, Forma): entra no meio da cena, junto com a espada nova, e sai quando ele acaba
	local formed: { [Player]: number } = {}
	-- lutador -> atributo que liga a roupa e o segundo da cena em que ela troca
	local bansho = GameConfig.Banshoman
	local FORMS: { [string]: { any } } = { Umbral = { "Awakened", GameConfig.Awakening.BankaiSwap }, MolaRubra = { "Awakened", GameConfig.Awakening.Gear5Swap }, Hipnose = { "Awakened", GameConfig.Awakening.AizenSwap }, Estuario = { "Awakened", GameConfig.Awakening.TanjiroSwap }, [bansho.Power] = { bansho.Attribute, bansho.Swap } }
	local function form(who: Player)
		local id, char = who:GetAttribute("EquippedPower") :: any, who.Character
		local rule = FORMS[id]
		if not rule or not char then
			if char then
				char:SetAttribute(RoupaModelo.Form, nil)
			end
			return
		end
		local turn = (formed[who] or 0) + 1
		formed[who] = turn
		local awake = who:GetAttribute(rule[1]) == true
		if awake then
			local now = workspace:GetServerTimeNow()
			local gone = if id == bansho.Power then now - ((who:GetAttribute("BanshomanAt") or 0) :: number) else GameConfig.awakenTime(id) - (((who:GetAttribute("AwakenedUntil") or 0) :: number) - now)
			local rest = rule[2] - math.max(0, gone)
			if rest > 0 then
				task.wait(rest)
			end
		end
		if formed[who] == turn and who.Character == char and char.Parent and who:GetAttribute("EquippedPower") == id and (char:GetAttribute(RoupaModelo.Form) == true) ~= awake then
			char:SetAttribute(RoupaModelo.Form, if awake then true else nil)
			Lutas.dress(char, id)
		end
	end
	Players.PlayerRemoving:Connect(function(who)
		formed[who] = nil
	end)
	local function watch(who: Player)
		who:GetAttributeChangedSignal("Awakened"):Connect(function()
			form(who)
		end)
		who:GetAttributeChangedSignal(bansho.Attribute):Connect(function()
			form(who)
		end)
		who:GetAttributeChangedSignal("EquippedPower"):Connect(function()
			local char, id = who.Character, who:GetAttribute("EquippedPower")
			if char then
				char:SetAttribute(RoupaModelo.Form, nil) -- a roupa do Despertar é do lutador de antes
			end
			local art, power = arts[id :: any], GameConfig.getPower(id :: any)
			local root = char and char.PrimaryPart
			if char and art and art.Element and power and root then -- entrada: um golpe no ar e o material dele em volta
				PosePoderes.play(char, power.Id, "Entrada", 0.45)
				task.spawn(art.Element.charge, root.Position, 6, 0.45, power.AuraColor, power.SecondaryColor or power.AuraColor)
			end
			dress(who)
		end)
		who:GetAttributeChangedSignal("AparenciaVez"):Connect(function() -- o servidor trocou a aparência: a roupa do lutador se ajusta
			dress(who)
		end)
		who.CharacterAdded:Connect(function()
			dress(who)
		end)
		who.CharacterAppearanceLoaded:Connect(function() -- o cabelo do avatar chega depois do corpo
			local art = arts[who:GetAttribute("EquippedPower") :: any]
			if art and (art.Modelo or art.Loja) then
				dress(who)
			end
		end)
		task.spawn(dress, who)
		task.spawn(form, who) -- quem já estava desperto quando este jogador entrou
	end
	Players.PlayerAdded:Connect(watch)
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	task.spawn(function() -- as roupas que vêm da loja do Roblox chegam depois: cada peça nova veste quem já está com o lutador
		local depot = game:GetService("ReplicatedStorage"):WaitForChild("RoupaLoja", 60)
		if not depot then
			return
		end
		local waiting: { [string]: boolean } = {}
		local function renew(piece: Instance)
			local id = if piece.Parent then piece.Parent.Name else ""
			local art = arts[id]
			if not art or not art.Loja or waiting[id] then
				return
			end
			waiting[id] = true
			task.delay(0.5, function() -- as peças costumam chegar juntas: uma troca só
				waiting[id] = nil
				for _, who in ipairs(Players:GetPlayers()) do
					if who:GetAttribute("EquippedPower") == id then
						task.spawn(dress, who)
					end
				end
			end)
		end
		depot.DescendantAdded:Connect(renew)
		for _, shelf in ipairs(depot:GetChildren()) do
			for _, piece in ipairs(shelf:GetChildren()) do
				renew(piece)
			end
		end
	end)
end

return Lutas
