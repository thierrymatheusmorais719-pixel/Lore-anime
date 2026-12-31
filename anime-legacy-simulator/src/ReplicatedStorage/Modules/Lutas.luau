--!strict
-- Lutas (ModuleScript) — ReplicatedStorage > Modules > Lutas
-- Junta o desenho de cada lutador (LutadoresArte) ao jogo: registra poses e efeitos das habilidades, entrega o jeito de lutar (sequência de
-- cliques) e veste cada personagem com a roupa do lutador equipado. Trocar de lutador tira a roupa antiga. Roda no CLIENTE.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxElementos = require(script.Parent:WaitForChild("VfxElementos"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local RoupaVento = require(script.Parent:WaitForChild("RoupaVento"))
local RoupaModelo = require(script.Parent:WaitForChild("RoupaModelo"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local Marcas = require(script.Parent:WaitForChild("LutasMarcas"))
local ArcoArtes = require(script.Parent:WaitForChild("ArcoArtes"))
local VfxZoro = require(script.Parent:WaitForChild("VfxZoro"))
local VfxSukuna = require(script.Parent:WaitForChild("VfxSukuna"))

local Lutas = {}
export type Style = Espada.Luta & { Sound: string, Limbs: { any }, Draw: (where: () -> Vector3?, target: Vector3, step: number, color: Color3, landed: boolean, onBoom: (center: Vector3) -> ()) -> () }
type Art = { Element: any, Elemento: any, Vfx: { [string]: any }, Poses: { [string]: any }, Luta: Style, Traje: (add: any) -> (), Cabelo: boolean?, Modelo: string?, Loja: boolean? }
local arts: { [string]: Art } = {}
Lutas.Arts = arts
local function estiloNovo(spec: any, base: Art): Art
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
	local vento = spec.Id=="MolaRubra"
	local function dress(add: any)
		if spec.Bare or spec.Loja then
			return -- sem roupa feita à mão, a pedido do dono: aparece o avatar do jogador (Bare), ou os itens da loja (Loja)
		end
		if vento then
			RoupaVento.wear(add)
			return
		end
		base.Traje(function(limb,shape,size,cf,c,mat,motion)
			local mix = if c.R+c.G+c.B>2 then spec.SecondaryColor else spec.AuraColor
			add(limb,shape,size,cf,c:Lerp(mix,if mat==Enum.Material.Neon then .94 else .48),mat,motion)
		end)
		for i=1,2+n%3 do
			add(if side==1 then "LeftArm" else "RightArm","Block",v(1.11,.052,1.11),CFrame.new(0,.87-i*.126,0),if i==1 then spec.SecondaryColor else spec.AuraColor,Enum.Material.Neon)
		end
	end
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
	return {Cabelo=vento and not spec.Bare,Modelo=spec.Modelo,Loja=spec.Loja,Luta=luta,Traje=dress,Poses=moves,Vfx=vfx,Element=Marcas.of(n).element,Elemento=Marcas.element(n)}
end

for _, id in ipairs(PowerConfig.Fighters) do
	local spec = PowerConfig.Expansao[id]
	local art: Art = (require :: any)(script.Parent:WaitForChild("LutadoresArte"):WaitForChild(if spec then spec.Base else id))
	if spec then art=estiloNovo(spec,art) end
	arts[id] = art
	PosePoderes.Moves[id] = art.Poses
	art.Poses.Entrada = { Keys = { { 0.6, art.Luta.Cuts[3][1][2] }, { 1, art.Luta.Cuts[4][2][2], true }, { 1.5, art.Luta.Guard } } } -- quando o jogador escolhe este lutador
	local kit: any = PowerConfig.kit(id)
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		for _, a in ipairs(list) do
			VfxElementos.Arts[a.Id] = { draw = art.Vfx[a.Id], element = if spec then art.Elemento else art.Element, extra = Marcas.extra(a.Id), hold = Marcas.hold(a.Id) }
		end
	end
	for _, kits: any in ipairs({ PowerConfig.SageKits, PowerConfig.ToadKits, PowerConfig.SunKits, PowerConfig.TailKits }) do -- os golpes dos modos do Vendaval: desenho e material próprios, para qualquer lutador
		for _, a in ipairs(kits[id] or {}) do
			VfxElementos.Arts[a.Id] = { draw = Marcas.draw(a.Marca, a), element = Marcas.element(a.Marca), extra = Marcas.extra(a.Id), hold = Marcas.hold(a.Id) }
		end
	end
end

-- o clique que acertou: o efeito do pacote do dono do jogo, no lugar do acerto
function Lutas.bate(who: any, from: Vector3, target: Vector3, step: number, delay: number)
	VfxGolpes.punch(who, from, target, step, delay)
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
local LIMB: { [string]: { string } } = {
	Torso = { "Torso", "UpperTorso" }, Head = { "Head" }, RightArm = { "Right Arm", "RightLowerArm" }, LeftArm = { "Left Arm", "LeftLowerArm" },
	RightLeg = { "Right Leg", "RightLowerLeg" }, LeftLeg = { "Left Leg", "LeftLowerLeg" }, RightHand = { "RightHand" }, LeftHand = { "LeftHand" },
}
local OWN: { [string]: { string } } = { Cabelo = { "Head" }, Camisa = { "Torso", "RightArm", "LeftArm" }, Calca = { "RightLeg", "LeftLeg" } } -- opção da página APARÊNCIA -> membros
local SHAPES: { [string]: Enum.PartType } = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge }
type Float = { weld: Weld, home: CFrame, host: BasePart, move: (clock: number, home: CFrame, host: BasePart) -> CFrame }
local floating: { [Model]: { Float } } = setmetatable({}, { __mode = "k" }) :: any

-- Traje R6 feito a partir da referência do jogador. Uma malha por região.
local gearCache:any={}
local gearBuilding=false
local gearReady=false
local gearHidden:any=setmetatable({},{__mode="k"})
local function gearPiece(name:string):any
	local asset=game:GetService("AssetService")
	local m=assert(asset:CreateEditableMesh())
	local V=Vector3.new
	local tau=math.pi*2
	local rgb=Color3.fromRGB
	local cream,light,red,gold,sash=rgb(255,255,255),rgb(255,255,255),rgb(250,251,255),rgb(246,248,253),rgb(232,236,246)
	local lower,upper=V(90,90,90),V(-90,-90,-90)
	local function vertex(q:Vector3,c:Color3)
		lower=lower:Min(q) upper=upper:Max(q)
		return {m:AddVertex(q),m:AddColor(c,1)}
	end
	local function tri(a:any,b:any,c:any)
		local f=m:AddTriangle(a[1],b[1],c[1]) m:SetFaceColors(f,{a[2],b[2],c[2]})
	end
	local function link(a:any,b:any)
		for i=1,#a do
			local j=i%#a+1
			tri(a[i],b[i],a[j]) tri(a[j],b[i],b[j])
		end
	end
	local function strand(points:any,widths:any,color:Color3,flat:number?)
		local last:any=nil
		local axis=V(0,0,1)
		for i,pos in ipairs(points) do
			local tangent=(points[math.min(i+1,#points)]-points[math.max(i-1,1)]).Unit
			if math.abs(tangent:Dot(axis))>.98 then axis=V(1,0,0) end
			local across=axis:Cross(tangent).Unit
			axis=tangent:Cross(across).Unit
			local row:any={}
			for j=0,7 do
				local a=j*tau/8
				local offset=across*math.cos(a)+axis*math.sin(a)*(flat or 1)
				local shade=color:Lerp(rgb(150,162,190),.22*(1-i/#points)+.09*(1-math.cos(a)))
				table.insert(row,vertex(pos+offset*widths[i],shade))
			end
			if last then link(last,row) end last=row
		end
	end
	local function shell(cx:number,cz:number,levels:any,col:Color3)
		local last:any=nil
		for k,b in ipairs(levels) do
			local row:any={}
			for j=0,19 do
				local t=j*tau/20
				local function squ(x:number) return math.sign(x)*math.abs(x)^.29 end
				local base=col:Lerp(rgb(120,132,162),b[4] or 0)
				local ripple=if k==1 or k==#levels then 0 else .026*math.sin(3*t+k)
				table.insert(row,vertex(V(cx+b[2]*squ(math.cos(t)),b[1]+ripple,cz+b[3]*squ(math.sin(t))),base))
			end
			if last then link(last,row) end
			if k==1 or k==#levels then
				local mid=vertex(V(cx,b[1],cz),col)
				for j=1,20 do
					if k==1 then tri(mid,row[j],row[j%20+1]) else tri(mid,row[j%20+1],row[j]) end
				end
			end
			last=row
		end
	end
	local lock=tonumber(string.match(name,"^Mecha(%d+)$"))
	if lock then -- uma mecha do cabelo: cada uma balança sozinha (Borracha.sway)
		for tier=0,1 do
			local count=if tier==0 then 12 else 8
			for i=1,count do
				local t=tau*i/count+tier*.34
				if math.floor((t%tau)/tau*6)+1~=lock then continue end
				local out=V(math.sin(t),0,-math.cos(t))
				local side=V(math.cos(t),0,math.sin(t))
				local h=.12*math.sin(i*7.8)+tier*.32
				local base=V(0,.37+tier*.17,0)
				local function at(r:number,y:number,k:number) return base+out*r+V(0,y,0)+side*k end
				local drape=if tier==0 then .62*math.abs(math.sin(t))+.34*math.max(0,-math.cos(t)) else 0
				local q=.73-tier*.32
				strand({at(.04,0,0),at(q*.66,.14,-.08),at(q,.26+h*.38-drape*.73,0),at(q+.11,.48+h-drape,.16),at(q+.05,.63+h-drape,.26),at(q+.14,.75+h-drape,.16)},{.18,.31,.26,.166,.092,.009},light,.88)
			end
		end
		if lock>6 then
			local s=if lock==7 then -1 else 1
			strand({V(.37*s,.77,-.36),V(.58*s,.53,-.55),V(.62*s,.32,-.59),V(.51*s,.09,-.63),V(.58*s,-.14,-.55)},{.18,.19,.15,.072,.008},light,.65)
			local curl:any={} local widths:any={}
			for j=0,17 do
				local t=j*.43 local r=.24*(1-j/21)
				table.insert(curl,V((.33+r*math.cos(t))*s,.91+r*math.sin(t),-.61))
				table.insert(widths,.077*(1-j/20))
			end
			strand(curl,widths,light)
		end
	elseif name=="Torso" then
		shell(0,0,{{-.98,1.04,.55,.2},{-.54,1.03,.56},{.35,1.04,.58},{.92,1.02,.55,.02}},rgb(236,240,246))
		for _,s in ipairs({-1,1}) do
			shell(.86*s,0,{{-1.05,.23,.63,.23},{-.92,.26,.65},{-.54,.20,.63,.16},{-.41,.21,.64},{.08,.19,.62,.14},{.22,.23,.65},{.72,.32,.63},{1.01,.26,.58,.05}},red)
			strand({V(.48*s,1,-.53),V(.55*s,.69,-.64),V(.72*s,.28,-.69),V(.69*s,-.2,-.67),V(.77*s,-.92,-.69)},{.11,.16,.10,.07,.035},rgb(255,255,255),.45)
			strand({V(0,.42,-.60),V(.28*s,.28,-.61),V(.64*s,.26,-.60)},{.018,.025,.012},rgb(160,167,181))
		end
		shell(0,0,{{-.98,1.09,.66,.25},{-.88,1.1,.66},{-.78,1.06,.63,.22},{-.69,1.08,.65},{-.62,1.06,.62,.09}},sash)
		for j=1,2 do strand({V(.82,-.74,-.63),V(1.13,-.85,-.57),V(1.24,-1.05,-.44),V(1.21+.22*j,-1.23-.16*j,-.35)},{.1,.12,.13,.045},sash,.45) end
	elseif name=="Sleeve" then
		shell(0,0,{{-.86,.56,.56,.18},{-.73,.62,.59},{-.38,.58,.57,.21},{-.28,.61,.6},{.06,.565,.565,.12},{.19,.59,.6},{.57,.56,.57,.16},{.63,.6,.59},{.92,.57,.55},{1.02,.46,.47,.04}},red)
		shell(0,0,{{-1.01,.53,.53,.2},{-.92,.56,.56},{-.8,.555,.555}},cream)
	else
		shell(0,0,{{-.51,.51,.54,.18},{-.22,.53,.55},{-.07,.516,.52,.25},{.04,.53,.545},{.32,.515,.52,.16},{.44,.53,.54},{.98,.515,.51}},gold)
		shell(0,0,{{-.64,.54,.55,.16},{-.5,.58,.59},{-.34,.56,.56},{-.28,.52,.53,.05}},cream)
		shell(0,0,{{-1,.507,.515,.16},{-.6,.507,.515}},rgb(237,242,248))
	end
	local piece=asset:CreateMeshPartAsync(Content.fromObject(m),{CollisionFidelity=Enum.CollisionFidelity.Box})
	piece.Name="Gear5_"..name piece.DoubleSided=true piece.Color=Color3.new(1,1,1)
	piece.CanCollide=false piece.CanTouch=false piece.CanQuery=false piece.Massless=true
	return {template=piece,offset=CFrame.new((upper+lower)*.5),mesh=m}
end
local function makeGear()
	if gearReady or gearBuilding then return end
	gearBuilding=true
	for _,name in ipairs({"Mecha1","Mecha2","Mecha3","Mecha4","Mecha5","Mecha6","Mecha7","Mecha8","Torso","Sleeve","Shorts"}) do
		local ok,res=pcall(gearPiece,name)
		if ok then gearCache[name]=res else warn("Gear 5",name,res) end
	end
	gearReady=true gearBuilding=false
end
-- x, y, z (na cabeça) e tamanho de cada tufo do cabelo reserva
local TUFTS={{0,.62,.05,1.1},{.42,.56,-.1,.78},{-.42,.56,-.1,.78},{.3,.5,.42,.86},{-.3,.5,.42,.86},{0,.78,-.32,.72},{.5,.26,.3,.62},{-.5,.26,.3,.62},{.26,.94,.02,.6},{-.24,.98,.12,.56},{0,1.12,.2,.44},{0,.24,.6,.74},{.58,.62,.14,.5},{-.58,.62,.14,.5},{.2,.7,-.55,.4},{-.2,.72,-.55,.4}}
local function dressGear(char:Model,who:Player)
	makeGear()
	while gearBuilding do task.wait() end
	if who.Character~=char or who:GetAttribute("EquippedPower")~="MolaRubra" or not who:GetAttribute("Awakened") then return end
	Lutas.strip(char)
	local suit=Instance.new("Model") suit.Name="Traje" suit:SetAttribute("Forma","Gear 5")
	local hidden:any={} gearHidden[char]=hidden
	for _,item in ipairs(char:GetChildren()) do
		if item:IsA("Accessory") and gearCache.Mecha1 then
			local handle=item:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then hidden[handle]=handle.Transparency handle.Transparency=1 end
		end
	end
	local hair:{Float}={}
	-- mecha presa pela raiz: gira em volta de `root` com a mola dela
	local function hang(head:BasePart,part:BasePart,n:number,root:Vector3,center:CFrame)
		local out=center.Position*Vector3.new(1,0,1)
		local side=if out.Magnitude>.05 then out.Unit else Vector3.zero
		local rest=CFrame.new(-root)*center
		part.CanCollide=false part.CanTouch=false part.CanQuery=false part.Massless=true
		part.CFrame=head.CFrame*center
		local weld=Instance.new("Weld") weld.Part0=head weld.Part1=part weld.C0=center weld.Parent=part
		part.Parent=suit
		table.insert(hair,{weld=weld,host=head,home=CFrame.new(root),move=function(clock) return Borracha.sway(head,n,side,clock)*rest end})
	end
	for limb,key in pairs({Head="Head",Torso="Torso",["Right Arm"]="Sleeve",["Left Arm"]="Sleeve",["Left Leg"]="Shorts",["Right Leg"]="Shorts"}) do
		local host=char:FindFirstChild(limb)
		if not host or not host:IsA("BasePart") then continue end
		if key=="Head" and gearCache.Mecha1 then
			for n=1,8 do
				local lock=gearCache["Mecha"..n]
				if lock then hang(host,lock.template:Clone(),n,Vector3.new(0,.34,if n>6 then -.2 else 0),lock.offset) end
			end
			continue
		end
		local info=gearCache[key]
		local part:BasePart
		if info then part=info.template:Clone() else
			local box=Instance.new("Part")
			box.Size=if key=="Head" then Vector3.new(1.3,.55,1.26) else host.Size*1.035
			box.Color=if key=="Shorts" then Color3.fromRGB(238,241,250) else Color3.new(1,1,1)
			part=box
		end
		if key=="Head" and not info then -- sem malha editável: cabelo de tufos redondos, sempre branco
			for i,t in ipairs(TUFTS) do
				local tuft=Instance.new("Part")
				tuft.Name="Tufo"..i tuft.Shape=Enum.PartType.Ball tuft.Material=Enum.Material.SmoothPlastic
				tuft.Color=if i%3==0 then Color3.fromRGB(238,241,250) else Color3.new(1,1,1)
				tuft.Size=Vector3.one*t[4]
				hang(host,tuft,i,Vector3.new(0,.1,0),CFrame.new(t[1],t[2],t[3]))
			end
			part:Destroy()
			continue
		end
		local at=if info then info.offset elseif key=="Head" then CFrame.new(0,.56,0) else CFrame.identity
		part.CanCollide=false part.CanTouch=false part.CanQuery=false part.Massless=true
		part.CFrame=host.CFrame*at
		local weld=Instance.new("Weld") weld.Part0=host weld.Part1=part weld.C0=at weld.Parent=part
		part.Parent=suit
	end
	suit.Parent=char
	floating[char]=hair
end

function Lutas.strip(char: Model)
	local hidden=gearHidden[char]
	if hidden then
		for handle,alpha in pairs(hidden) do if handle.Parent then handle.Transparency=alpha end end
		gearHidden[char]=nil
	end
	floating[char] = nil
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
		return model
	end
	if art.Cabelo and not own.Head then -- a roupa traz cabelo: o cabelo e o chapéu do jogador somem enquanto ela estiver no corpo (strip devolve)
		local hidden: any = {}
		gearHidden[char] = hidden
		for _, item in ipairs(char:GetChildren()) do
			local handle = item:IsA("Accessory") and (item.AccessoryType == Enum.AccessoryType.Hair or item.AccessoryType == Enum.AccessoryType.Hat) and item:GetAttribute("Aparencia") ~= "Cabeca" and item:FindFirstChild("Handle") -- bandana ou chapéu escolhido na página fica
			if handle and handle:IsA("BasePart") then
				hidden[handle] = handle.Transparency
				handle.Transparency = 1
			end
		end
	end
	local list: { Float } = {}
	-- add(peça do corpo, forma ou malha, tamanho, lugar, cor, material, balanço)
	art.Traje(function(limb: string, shape: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, move: ((clock: number, home: CFrame, host: BasePart) -> CFrame)?)
		if own[limb] then
			return
		end
		local host: BasePart? = nil
		for _, name in ipairs(LIMB[limb]) do
			local found = char:FindFirstChild(name)
			if not host and found and found:IsA("BasePart") then
				host = found
			end
		end
		if not host then
			return
		end
		local part: BasePart
		local offset = cf
		if SHAPES[shape] then
			local p = Instance.new("Part")
			p.Shape, p.Size = SHAPES[shape], size
			part = p
		else
			local copy, full, center = VfxMalha.copy(shape)
			if not copy then
				return -- a malha ainda não chegou: a roupa é refeita quando chegar
			end
			part = copy
			part.Size = full * size
			offset = cf * CFrame.new(center * size)
		end
		part.Name = "Lutas" .. shape
		part.Color, part.Material = color, material or Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
		part.CFrame = host.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = host, part, offset
		weld.Parent = part
		part.Parent = model
		if move and not still then
			table.insert(list, { weld = weld, host = host, home = offset, move = move })
		end
	end)
	model.Parent = char
	if #list > 0 then
		floating[char] = list
	end
	return model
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
		local gear=power.Id=="MolaRubra" and who:GetAttribute("Awakened")==true
		if power.Id=="MolaRubra" and not gear then task.spawn(makeGear) end
		local function same(): boolean
			return who.Character == char and who:GetAttribute("EquippedPower") == power.Id and gear==(power.Id=="MolaRubra" and who:GetAttribute("Awakened")==true)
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
		if gear then
			local untilTime=who:GetAttribute("AwakenedUntil")
			if type(untilTime)=="number" then
				local waitTime=untilTime-workspace:GetServerTimeNow()-GameConfig.Awakening.Gear5Duration+3.1
				if waitTime>0 then task.wait(math.min(3.1,waitTime)) end
			end
			if same() then dressGear(char,who) end
			return
		end
		Lutas.dress(char, power.Id)
		if VfxMalha.has("Bobina") then
			return
		end
		for _ = 1, 240 do -- as malhas ainda não chegaram: já vestiu as peças simples e completa quando chegarem
			task.wait(0.5)
			if not same() then
				return
			end
			if VfxMalha.has("Bobina") then
				Lutas.dress(char, power.Id)
				return
			end
		end
	end
	-- a roupa da loja que muda no Despertar (GameConfig.RoupaLutadores, Forma): entra no meio da cena, junto com a espada nova, e sai quando ele acaba
	local formed: { [Player]: number } = {}
	local function form(who: Player)
		local id, char = who:GetAttribute("EquippedPower") :: any, who.Character
		if id ~= "Umbral" or not char then
			return
		end
		local turn = (formed[who] or 0) + 1
		formed[who] = turn
		local awake = who:GetAttribute("Awakened") == true
		if awake then
			local gone = GameConfig.awakenTime(id) - (((who:GetAttribute("AwakenedUntil") or 0) :: number) - workspace:GetServerTimeNow())
			local rest = GameConfig.Awakening.BankaiSwap - math.max(0, gone)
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
			if who:GetAttribute("EquippedPower")=="MolaRubra" then dress(who) end
			form(who)
		end)
		who:GetAttributeChangedSignal("EquippedPower"):Connect(function()
			local char, id = who.Character, who:GetAttribute("EquippedPower")
			local art, power = arts[id :: any], GameConfig.getPower(id :: any)
			local root = char and char.PrimaryPart
			if char and art and power and root then -- entrada: um golpe no ar e o material dele em volta
				PosePoderes.play(char, power.Id, "Entrada", 0.45)
				task.spawn(art.Element.charge, root.Position, 6, 0.45, power.AuraColor, power.SecondaryColor or power.AuraColor)
			end
			dress(who)
		end)
		who:GetAttributeChangedSignal("AparenciaVez"):Connect(function() -- o servidor trocou a aparência: a roupa do lutador se ajusta
			if not (who:GetAttribute("EquippedPower") == "MolaRubra" and who:GetAttribute("Awakened")) then
				dress(who)
			end
		end)
		who.CharacterAdded:Connect(function()
			dress(who)
		end)
		who.CharacterAppearanceLoaded:Connect(function() -- o cabelo do avatar chega depois do corpo
			local art = arts[who:GetAttribute("EquippedPower") :: any]
			if art and (art.Cabelo or art.Modelo or art.Loja) then
				dress(who)
			end
		end)
		task.spawn(dress, who)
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
	local due = 0
	RunService.Heartbeat:Connect(function() -- peças que flutuam em volta do corpo, 30 vezes por segundo e só de perto
		local clock = os.clock()
		if clock < due then
			return
		end
		due = clock + 1 / 30
		local camera = workspace.CurrentCamera
		for char, list in pairs(floating) do
			local root = char.PrimaryPart
			if not char.Parent then
				floating[char] = nil
			elseif root and camera and (camera.CFrame.Position - root.Position).Magnitude < 140 then
				for _, f in ipairs(list) do
					f.weld.C0 = f.home * f.move(clock, f.home, f.host)
				end
			end
		end
	end)
end

return Lutas
