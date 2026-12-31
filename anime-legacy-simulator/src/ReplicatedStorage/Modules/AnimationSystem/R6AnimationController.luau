--!strict
-- R6AnimationController (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > R6AnimationController
-- O único lugar que escreve nas juntas dos personagens R6. A cada quadro: sente o corpo (velocidade, chão, giro), escolhe o estado,
-- mistura as animações, inclina o corpo e, por cima, põe a camada de golpe, esquiva, bloqueio ou habilidade que o HeroMoves pediu.
-- Cada computador anima todos os personagens a partir do que o Roblox já replica: nada viaja pela rede a cada quadro.

local Players = game:GetService("Players")
local here = script.Parent
local Config = require(here:WaitForChild("AnimationConfig"))
local Library = require(here:WaitForChild("ProceduralPoseLibrary"))
local Adapter = require(here:WaitForChild("R6RigAdapter"))
local Machine = require(here:WaitForChild("AnimationStateMachine"))
local Transition = require(here:WaitForChild("TransitionController"))
local Nado = require(here.Parent:WaitForChild("Nado"))
local Audio = require(here.Parent:WaitForChild("Audio"))
local Clips = Library.Clips

local Controller = {}
export type Layer = { body: Adapter.Body, weight: number, legs: boolean, name: string }
export type Actor = {
	rig: Adapter.Rig, player: Player?, moves: boolean, memory: Machine.Memory, mixer: Transition.Mixer, senses: Machine.Senses,
	pose: Adapter.Body, body: Adapter.Body, phase: number, way: Vector3, yaw: number, spin: number, push: number, speed: number, run: number,
	fight: number, clock: number, skip: number, layer: Layer?, sway: CFrame?, params: RaycastParams, turned: number, born: boolean, flip: boolean, roll: boolean,
}
local actors: { [Model]: Actor } = {}
Controller.Actors = actors
Controller.Config = Config
Controller.Efeito = nil :: ((kind: string, actor: Actor, power: number) -> ())? -- poeira: quem desenha é o AnimacaoR6

local FLAT = Vector3.new(1, 0, 1)
local buffer = Library.new()
local piece, sum, total = Adapter.body(), Adapter.body(), 0 -- a pose do quadro vai sendo misturada em `sum`; `total` = peso já misturado

function Controller.isR6(model: Instance?): boolean
	return Adapter.isR6(model)
end

-- `moves` = true: anda, corre, pula. false: só recebe poses prontas (o avatar do lobby)
function Controller.attach(model: Model, player: Player?, moves: boolean): Actor?
	local old = actors[model]
	if old then
		if moves then
			old.moves, old.player = true, player
		end
		return old
	end
	local rig = Adapter.find(model)
	if not rig then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local actor: Actor = {
		rig = rig, player = player, moves = moves, memory = Machine.new(if player then player.UserId % 1009 else 7), mixer = Transition.new("Idle"),
		senses = { speed = 0, forward = 1, side = 0, rise = 0, ground = true, combat = false, ride = false, sit = false, climb = false, swim = false, busy = false },
		pose = Library.pose("Idle"), body = Adapter.body(), phase = 0, way = Vector3.new(0, 0, -1), yaw = 0, spin = 0, push = 0, speed = 0, run = 0,
		fight = 0, clock = 0, skip = 0, layer = nil, sway = nil, params = params, turned = 0, born = true, flip = false, roll = false,
	}
	actors[model] = actor
	return actor
end

-- solta o personagem: juntas no lugar e nada guardado
function Controller.detach(model: Model)
	local actor = actors[model]
	if actor then
		actors[model] = nil
		if model.Parent then
			Adapter.release(actor.rig)
		end
	end
end

-- MODO DE COMBATE: chame ao atacar, apanhar ou mirar alguém. `time` = segundos em guarda (0 = sair já)
function Controller.combat(model: Model?, time: number?)
	local actor = model and actors[model]
	if actor then
		actor.fight = if time == 0 then 0 else math.max(actor.fight, os.clock() + (time or Config.Combate))
	end
end

-- o estado atual: "Run", "Fall", "Punch1", "Block"... (nil se este corpo não é animado aqui)
function Controller.state(model: Model?): string?
	local actor = model and actors[model]
	if not actor then
		return nil
	end
	return if actor.layer and actor.layer.weight > 0.5 then actor.layer.name else actor.memory.state
end

--------------------------------------------------------------------------------
-- SENTIR
--------------------------------------------------------------------------------
-- Gear 5: simulação visual local. A peça de colisão permanece intacta.
local springService=game:GetService("AssetService")
local springs: {[BasePart]:any}={}
local lastGround: {[any]:any}=setmetatable({},{__mode="k"}) :: any
-- CHÃO DE BORRACHA: andando cede só embaixo do pé; ao cair ou pular abre uma cova grande e lisa, que volta como um morro e se acalma
local RUBBER = 30 -- raio da cova, em studs
local DEEP = 9 -- força da cova grande (o fundo passa de 6 studs)
local WAVE = 1.7 -- segundos até o chão ficar liso de novo
local STEP = 0.24 -- raio da covinha do passo, em partes de RUBBER
local function springHeight(r: number, t: number, up: boolean): number
	if r >= 1 or t <= 0 or t >= WAVE then
		return 0
	end
	local u = math.max(0, t - r * 0.09) -- a borda se mexe um pouco depois do meio
	local wave = math.sin(u * 8.8) * math.exp(-u * 2.3) * math.clamp((WAVE - t) * 4, 0, 1)
	return (if up then DEEP * 0.55 else -DEEP) * wave * (1 - r * r) ^ 2
end
-- altura do chão a `r` (0 = embaixo do pé, 1 = borda da cova)
local function ripple(r: number, t: number, up: boolean, elapsed: number): number
	if r >= 1 then
		return 0
	end
	local press, scene = 0.55 + 0.15 * math.sin(elapsed * 9), 0
	if elapsed < 1.2 then -- a cena do Gear 5 (CenaGear5): afunda fundo, solta e só volta a ceder na queda
		press = 0
		scene = -4.6 * math.clamp(elapsed / 1.1, 0, 1) ^ 0.7 * (1 - r * r) ^ 2
	elseif elapsed < 7 then
		press *= math.clamp((elapsed - 6) * 1.5, 0, 1)
		scene = springHeight(r, elapsed - 1.2, true) + springHeight(r, elapsed - 4.5, false) + springHeight(r, elapsed - 5.2, false) * 0.35 + springHeight(r, elapsed - 5.7, false) * 0.25
	end
	local foot = if r < STEP then -press * (1 - (r / STEP) ^ 2) ^ 2 else 0
	return foot + scene + springHeight(r, t, up)
end
-- distância de `from` (nas medidas do piso) até a beirada, na direção dx, dz
local function edgeOf(size: Vector3, disk: boolean, from: Vector3, dx: number, dz: number): number
	if disk then
		local b = from.X * dx + from.Z * dz
		return math.max(0, -b + math.sqrt(math.max(0, b * b - (from.X ^ 2 + from.Z ^ 2) + (size.X * 0.5) ^ 2)))
	end
	local tx = if math.abs(dx) < 1e-4 then math.huge else ((if dx > 0 then size.X * 0.5 else -size.X * 0.5) - from.X) / dx
	local tz = if math.abs(dz) < 1e-4 then math.huge else ((if dz > 0 then size.Z * 0.5 else -size.Z * 0.5) - from.Z) / dz
	return math.max(0, math.min(tx, tz))
end
local function bouncing(floor: BasePart, state: any): boolean
	return floor.Parent ~= nil and os.clock() - state.touch < WAVE + 0.1 and state.owner:GetAttribute("Awakened") == true and state.owner:GetAttribute("EquippedPower") == "MolaRubra"
end
-- Sem malha editável: a cova é montada com anéis de peças que se sobrepõem (sempre em círculo) e o resto do piso com raios parados.
local RINGS, SECTORS = 10, 24
local function springLite(floor: BasePart, state: any, center: CFrame, size: Vector3, disk: boolean, cover: boolean, material: Enum.Material)
	local folder = Instance.new("Folder")
	folder.Name = "OndasGear5"
	local color = if floor:IsA("Terrain") then workspace.Terrain:GetMaterialColor(material) else floor.Color
	local here = center:PointToObjectSpace(state.point)
	here = Vector3.new(here.X, size.Y * 0.5, here.Z)
	local list: { { part: BasePart, home: CFrame } } = {}
	local function make(cf: CFrame, dims: Vector3): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Color, p.Material = color, if cover then material else Enum.Material.SmoothPlastic
		p.Size, p.CFrame = dims, cf
		p.Parent = folder
		return p
	end
	for j = 1, SECTORS do
		local a = j / SECTORS * math.pi * 2
		local dx, dz = math.sin(a), math.cos(a)
		local edge = if cover then edgeOf(size, disk, here, dx, dz) else RUBBER
		local turn = center * CFrame.new(here) * CFrame.Angles(0, a, 0)
		local spread = 2 * math.tan(math.pi / SECTORS)
		for i = 0, RINGS - 1 do
			local from, to = i / RINGS * RUBBER, math.min(edge, (i + 1) / RINGS * RUBBER)
			if to - from > 0.05 then
				local home = turn * CFrame.new(0, -0.3, (from + to) / 2)
				table.insert(list, { part = make(home, Vector3.new(spread * to + 0.15, 0.6, to - from + 0.4)), home = home })
			end
		end
		if cover and edge > RUBBER then -- o piso fora da cova, parado; pedaços curtos para o desenho não abrir demais na ponta
			local from = RUBBER
			while from < edge - 0.05 do
				local to = math.min(edge, from * 1.5)
				make(turn * CFrame.new(0, -0.32, (from + to) / 2), Vector3.new(spread * to + 0.15, 0.6, to - from + 0.2))
				from = to
			end
		end
	end
	folder.Parent = workspace
	local saved = if cover then floor.LocalTransparencyModifier else 0
	if cover then
		floor.LocalTransparencyModifier = 1
		state.sink = true
	end
	local ok, err = pcall(function()
		local parts, frames = {}, {}
		for i, one in ipairs(list) do
			parts[i] = one.part
		end
		local origin = state.point
		while bouncing(floor, state) do
			local now = os.clock()
			local calm = now - state.time > WAVE
			if ((state.point - origin) * FLAT).Magnitude > (if calm then 5 else 12) then
				break -- andou: a cova nova nasce embaixo do pé
			end
			local fade = math.clamp((WAVE + 0.1 - now + state.touch) * 4, 0, 1)
			for i, one in ipairs(list) do
				local out = (one.home.Position - state.point) * FLAT
				local r = out.Magnitude / RUBBER
				local a = ripple(r, now - state.time, state.up, now - state.started) * fade
				local b = ripple(r + 0.03, now - state.time, state.up, now - state.started) * fade
				if not cover then -- por cima de piso que não dá para esconder: só o que sobe aparece
					a, b = math.max(-0.5, a), math.max(-0.5, b)
				end
				local tilt = if out.Magnitude > 0.1 then CFrame.fromAxisAngle(out.Unit:Cross(Vector3.yAxis), math.atan2(b - a, 0.03 * RUBBER)) else CFrame.identity
				frames[i] = CFrame.new(one.home.Position + Vector3.yAxis * a) * tilt * one.home.Rotation
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			task.wait(if calm then 0.05 else 0.025)
		end
	end)
	if cover and floor.Parent then
		floor.LocalTransparencyModifier = saved
	end
	folder:Destroy()
	if not ok then
		warn("Ondas Gear 5", err)
	end
end
local function elasticSurface(hit:RaycastResult, up:boolean,owner:Player,focus:Vector3,started:number)
	local floor=hit.Instance
	local old=springs[floor]
	if old then old.time=os.clock() old.point=hit.Position old.up=up old.owner=owner return end
	if hit.Normal.Y<.91 or hit.Material==Enum.Material.Water then return end
	local count=0
	for _ in pairs(springs) do count+=1 end
	if count>=8 then return end
	local disk=floor:IsA("Part") and floor.Shape==Enum.PartType.Cylinder and math.abs(floor.CFrame.RightVector.Y)>.999
	local block=floor:IsA("Part") and floor.Shape==Enum.PartType.Block and floor.CFrame.UpVector.Y>.999
	local cover=(disk or block) and floor.Anchored and floor.Transparency<.08 and floor.Material~=Enum.Material.Glass
	local center=CFrame.new(hit.Position)
	local size=Vector3.new(25,.06,25)
	if cover then
		center=if disk then floor.CFrame*CFrame.Angles(0,0,if floor.CFrame.RightVector.Y>0 then -math.pi/2 else math.pi/2) else floor.CFrame
		size=if disk then Vector3.new(floor.Size.Y,floor.Size.X,floor.Size.Z) else floor.Size
	end
	local point=center:PointToObjectSpace(hit.Position)
	local radius=RUBBER
	if not cover then size=Vector3.new(RUBBER*2,.06,RUBBER*2) end
	local state={point=focus,time=os.clock(),touch=os.clock(),started=started,up=up,owner=owner}
	springs[floor]=state
	local live:any=nil
	local surface:MeshPart?=nil
	local fade=if cover then floor.LocalTransparencyModifier else 0
	local function finish()
		if cover and floor.Parent and surface and surface.Parent then floor.LocalTransparencyModifier=fade end
		if surface then surface:Destroy() end
		if live then live:Destroy() end
		springs[floor]=nil
	end
	local ok,why=pcall(function()
		local canMesh,mesh=pcall(function() return springService:CreateEditableMesh() end)
		if not canMesh or not mesh then
			springLite(floor,state,center,size,disk,cover,hit.Material)
			return
		end
		live=mesh
		local rows:any={}
		local verts:any={}
		local rings,sectors=17,40
		local top=size.Y*.5
		local function add(x:number,z:number):number
			local pos=Vector3.new(x,top,z)
			local id=live:AddVertex(pos)
			table.insert(verts,{id,pos,center:PointToWorldSpace(pos)})
			return id
		end
		local hub=add(point.X,point.Z)
		-- ângulos dos raios; num piso retangular entram também os quatro cantos, para a borda fechar certinho
		local angles:any={}
		for i=1,sectors do table.insert(angles,i/sectors*math.pi*2-math.pi) end
		if cover and not disk then
			for _,c in ipairs({{-1,-1},{1,-1},{1,1},{-1,1}}) do table.insert(angles,math.atan2(c[2]*size.Z*.5-point.Z,c[1]*size.X*.5-point.X)) end
			table.sort(angles)
		end
		local count=#angles
		local function edgeAt(a:number):number
			return if cover then edgeOf(size,disk,point,math.cos(a),math.sin(a)) else radius
		end
		for k=1,rings+1 do
			local row:any={} rows[k]=row
			for i,a in ipairs(angles) do
				local edge=edgeAt(a)
				local d=if k>rings then edge else math.min(edge,k/rings*radius)
				row[i]=add(point.X+math.cos(a)*d,point.Z+math.sin(a)*d)
			end
		end
		for i=1,count do
			local n=i%count+1
			live:AddTriangle(hub,rows[1][n],rows[1][i])
			for k=1,rings do
				live:AddTriangle(rows[k][i],rows[k][n],rows[k+1][i])
				live:AddTriangle(rows[k][n],rows[k+1][n],rows[k+1][i])
			end
			local a,b=rows[rings+1][i],rows[rings+1][n] -- lateral do piso
			local c=live:AddVertex(live:GetPosition(a)-Vector3.yAxis*size.Y)
			local d=live:AddVertex(live:GetPosition(b)-Vector3.yAxis*size.Y)
			live:AddTriangle(a,b,c) live:AddTriangle(b,d,c)
		end
		local part=springService:CreateMeshPartAsync(Content.fromObject(live),{CollisionFidelity=Enum.CollisionFidelity.Box})
		surface=part
		part.Name="PisoElastico"
		part.Anchored=true part.CanCollide=false part.CanQuery=false part.CanTouch=false
		part.DoubleSided=true
		part.CastShadow=false part.CFrame=center
		part.Material=if cover then floor.Material else Enum.Material.SmoothPlastic
		part.Color=if floor:IsA("Terrain") then workspace.Terrain:GetMaterialColor(hit.Material) else floor.Color
		if not cover then part.Transparency=.23 end
		if not floor.Parent then return end
		part.Parent=workspace
		if cover then floor.LocalTransparencyModifier=1 state.sink=true end
		while bouncing(floor,state) do
			local now=os.clock()
			local t=now-state.time
			local centerAt=state.point
			if ((centerAt-hit.Position)*FLAT).Magnitude>(if t>WAVE then 5 else 12) then break end -- andou: a cova nova nasce embaixo do pé
			local fadeOut=math.clamp((WAVE+.1-now+state.touch)*4,0,1)
			for _,v in ipairs(verts) do
				local r=((v[3]-state.point)*FLAT).Magnitude/radius
				local y=ripple(r,t,state.up,now-state.started)*fadeOut
				if not cover then y=math.max(0,y)-.035 end
				live:SetPosition(v[1],v[2]+Vector3.yAxis*y)
			end
			task.wait(if t<WAVE or now-state.started<7 then .02 else .045)
		end
	end)
	finish()
	if not ok then warn("Piso elástico",why) end
end
local function rubber(actor:Actor,hit:RaycastResult?)
	local who=actor.player
	local s=actor.senses
	if not who or who:GetAttribute("EquippedPower")~="MolaRubra" or who:GetAttribute("Awakened")~=true or s.ride or s.sit or s.swim or actor.rig.humanoid.Health<=0 then
		lastGround[actor]=nil return
	end
	local prev=lastGround[actor]
	local grounded=s.ground and hit~=nil and s.rise<5
	local now=os.clock()
	if not prev then
		prev={on=grounded,hit=hit,low=0,scan=0,started=now}
		lastGround[actor]=prev
	end
	local launch=not grounded and prev.on and prev.hit and s.rise>4
	local landing=grounded and not prev.on and prev.low < -5
	local source=if grounded then hit else prev.hit
	if launch and who==Players.LocalPlayer and now-prev.started>7 and now-(prev.leap or 0)>.4 then -- o chão devolve o pulo: sobe mais alto
		prev.leap=now
		local root=actor.rig.root
		local v=root.AssemblyLinearVelocity
		if not root.Anchored and v.Y>20 then root.AssemblyLinearVelocity=Vector3.new(v.X,math.min(100,v.Y*1.9),v.Z) end
	end
	if source and (launch or landing) and now-prev.started>7 then
		Audio.play(if launch then "Mola" else "Borracha",.6,1,source.Position)
	end
	if source and (launch or landing or (grounded and now>=prev.scan)) then
		prev.scan=now+.12
		local focus=source.Position
		local seen:any={}
		local function pulse(h:RaycastResult)
			if seen[h.Instance] or h.Normal.Y<.91 then return end
			seen[h.Instance]=true
			local field=springs[h.Instance]
			if field and field.owner~=who and field.owner==Players.LocalPlayer then return end
			if field then
				field.touch=now
				field.point=focus
				field.started=prev.started
				if launch or landing then field.time=now field.up=not not launch end
			elseif not h.Instance:IsA("BasePart") or h.Instance.Anchored or h.Instance:IsA("Terrain") then
				task.spawn(elasticSurface,h,not not launch,who,focus,prev.started)
			end
		end
		pulse(source)
		for i=0,5 do
			local dir=Vector3.new(math.cos(i*math.pi/3),0,math.sin(i*math.pi/3))
			local other=workspace:Raycast(focus+dir*(RUBBER*.6)+Vector3.yAxis*3,Vector3.yAxis*(-6),actor.params)
			if other and math.abs(other.Position.Y-focus.Y)<2.2 then pulse(other) end
		end
	end
	if not grounded then prev.low=math.min(prev.low,s.rise)
	elseif hit then prev.low=0 prev.hit=hit end
	prev.on=grounded
end

local function sense(actor: Actor, dt: number)
	local rig, s = actor.rig, actor.senses
	local root, hum, player = rig.root, rig.humanoid, actor.player
	local mine = player ~= nil and player == Players.LocalPlayer
	local v = root.AssemblyLinearVelocity
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -4.1 * rig.scale, 0), actor.params)
	if hit and hit.Instance:IsA("BasePart") and not root.Anchored then -- em cima de algo que anda (barco, plataforma)
		v -= hit.Instance.AssemblyLinearVelocity
	end
	local kind = hum:GetState()
	s.sit = hum.SeatPart ~= nil or kind == Enum.HumanoidStateType.Seated
	s.ride = player ~= nil and player:GetAttribute("Mount") ~= nil or (hum.SeatPart ~= nil and hum.SeatPart.Parent ~= nil and (hum.SeatPart.Parent :: Instance):GetAttribute("Creature") ~= nil)
	s.climb = kind == Enum.HumanoidStateType.Climbing
	s.swim = kind == Enum.HumanoidStateType.Swimming or (if mine then Nado.Active else player ~= nil and Nado.swims(root, hum, player, if hit then root.Position.Y - hit.Position.Y else nil))
	s.ground = root.Anchored or (if mine then hum.FloorMaterial ~= Enum.Material.Air else hit ~= nil and not s.swim)
	s.rise = if root.Anchored then 0 else v.Y
	rubber(actor,hit)
	s.combat = os.clock() < actor.fight
	s.busy = actor.layer ~= nil
	local flat = v * FLAT
	local speed = if root.Anchored then 0 elseif s.swim then math.max(0, v:Dot(root.CFrame.LookVector)) else flat.Magnitude -- nadando para baixo também é nadar
	s.speed = speed
	local k = 1 - math.exp(-dt * Config.SuaveDirecao)
	if speed > Config.Parado then
		local way = root.CFrame:VectorToObjectSpace(flat / speed)
		if math.abs(way.X) < Config.FolgaDirecao then
			way = Vector3.new(0, 0, if way.Z < 0 then -1 else 1)
		end
		-- gira a direção pelo lado mais curto; meia-volta passa pelo passo lateral, nunca pelo zero
		local old, goal = math.atan2(actor.way.X, -actor.way.Z), math.atan2(way.X, -way.Z)
		local gap = (goal - old + math.pi) % (2 * math.pi) - math.pi
		local now = if actor.speed < 2 then goal else old + gap * k
		actor.way = Vector3.new(math.sin(now), 0, -math.cos(now))
	end
	s.forward, s.side = -actor.way.Z, actor.way.X
	-- giro e arranque, para inclinar o corpo
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local turned = (yaw - actor.yaw + math.pi) % (2 * math.pi) - math.pi
	actor.yaw = yaw
	if actor.born then
		actor.born, turned = false, 0
	end
	local slow = 1 - math.exp(-dt * 9)
	actor.spin += (math.clamp(turned / dt, -9, 9) - actor.spin) * slow
	actor.push += (math.clamp((speed - actor.speed) / dt, -120, 120) - actor.push) * slow
	actor.speed = speed
	local runs = math.clamp((speed - Config.CorridaComeca) / (Config.CorridaCheia - Config.CorridaComeca), 0, 1)
	actor.run += (runs * runs * (3 - 2 * runs) - actor.run) * (1 - math.exp(-dt * 8))
end

--------------------------------------------------------------------------------
-- MISTURAR
--------------------------------------------------------------------------------
local function blend(body: Adapter.Body, k: number)
	total += k
	Adapter.mix(sum, body, k / total, true)
end
local function put(name: string, u: number, k: number)
	if k > 0.001 then
		blend(Library.body(name, u, piece), k)
	end
end

-- andar e correr em qualquer direção, com os pés no mesmo compasso
local perfisCorrida: {[string]: number} = {
 Vendaval=48, ArcoVoltaico=37, Umbral=22, Moncao=30, MolaRubra=17,
 RastroSolar=55, Fornalha=12, Zenite=32, Estuario=28, Paralaxe=20, Ruptura=26, Penumbra=43, Trovoada=34, Miragem=51, Corvos=24
}
-- Ciclo R6. A fase acompanha a distância percorrida e não reinicia na diagonal.
local function passada(p: {number}, phase: number, forward: number, side: number, run: number, speed: number, estilo: number)
	local t=phase*2*math.pi
	local swing,pass=math.cos(t),math.sin(t)
	local load=swing*swing
	local reach=math.clamp(speed/5,.08,1)
	local fast=run*math.max(0,forward)
	local span=(24+fast*17)*reach
	local weight=(.038+.032*fast)*pass*reach
	local lean=(5+13*fast)*forward
	local twist=(5.5+3*fast)*math.cos(t-.16)*forward
	p[1]=weight
	p[2]=(-.018-(.125+.17*fast)*load+.066*fast)*reach
	p[3]=-.035*fast
	p[4]=(-lean+(.9+fast)*math.sin(2*t-.6))*reach
	p[5]=(twist-side*9)*reach
	p[6]=(-side*(4+3*run)+pass*1.5)*reach
	p[7]=-p[4]*.78
	p[8]=-p[5]*.8
	p[9]=-p[6]*.72
	-- O ombro oposto avança com a perna. O pé de apoio descreve um trecho mais reto.
	local pump=math.cos(t-.22)*(19+fast*21)*(1-.55*estilo*fast)*reach
	local sweep=fast*estilo*26
	local knee=(.095+.13*fast)*reach
	for sign=-1,1,2 do
		local arm=if sign==1 then 10 else 13
		local leg=if sign==1 then 16 else 20
		local carry=math.max(0,-pass*sign)
		local step=span*sign*swing*(.84+.16*load)
		p[arm]=3+lean*.48-sweep-sign*pump*forward
		p[arm+1]=sign*(2+4*fast)-side*6
		p[arm+2]=sign*(7+fast*5+2*carry)-side*pump*sign*.45
		p[leg]=step*forward+carry*fast*4
		p[leg+1]=-sign*4-side*7
		p[leg+2]=step*side*.74+sign*(1.5+fast)-pass*1.3
		p[leg+3]=knee*carry*carry
	end
	p[24]=0
end

-- quem tem jeito próprio de andar (AnimationConfig.Estilos), menos no Despertar
type Style = { Idle: string, Walk: string, Jog: string, Run: string, Saca: string }
local function styled(actor: Actor): Style?
	local who = actor.player
	if not who or not actor.moves then
		return nil
	end
	local style = Config.Estilos[who:GetAttribute("EquippedPower") :: any]
	return if style and who:GetAttribute("Awakened") ~= true then style else nil
end
local ALIKE: { [string]: string } = { CombatIdle = "Idle", IdleAjusta = "Idle", IdlePeso = "Idle", WalkStop = "Idle", RunStop = "Idle", RunStart = "Move" } -- com jeito próprio, estes estados usam o parado ou o passo dele

local BACK = { -58, 8, 15, -58, -8, -15 } -- braços soltos para trás, de quem corre muito rápido
local function moving(actor: Actor, k: number, dt: number)
	local style = styled(actor)
	local f, x, run = -actor.way.Z, actor.way.X, actor.run
	local front, back, side = math.max(0, f) ^ 2, math.max(0, -f) ^ 2, x * x
	local power = if actor.player then actor.player:GetAttribute("EquippedPower") :: any else nil
	local ninja = power ~= nil and Config.CorridaNinja[power] == true and not Config.CorridaDoPacote
	local sprint = if style then style.Run elseif ninja then "RunNinja" else "Run"
	local walk, trot = if style then style.Walk else "Walk", if style then style.Jog else "Jog"
	local jog = if Clips.Jog then math.clamp((actor.speed - Config.TroteComeca) / (Config.TroteCheio - Config.TroteComeca), 0, 1) else 0
	local slow = Clips[walk].Stride :: number
	if jog > 0 then
		slow += (Clips[trot].Stride :: number * (if style then 1 else Config.PassoTrote) - slow) * jog
	end
	local stride = (front * (slow * (1 - run) + Clips[sprint].Stride :: number * run) + back * (Clips.Back.Stride :: number) + side * (Clips.SideR.Stride :: number)) * actor.rig.scale
	local pack = Config.Pacote
	if actor.player and not pack then
		stride=((5.6+5.2*run)*front+back*5.1+side*4.5)*actor.rig.scale
	end
	local pace = Config.CicloCaminhada * (1 - run) + Config.CicloCorrida * run
	local rate = math.clamp(actor.speed / math.max(0.5, stride), Config.CicloMin, Config.CicloMax) * pace
	if actor.mixer.current == "Move" then
		actor.phase = (actor.phase + rate * dt) % 1
	end
	local u = actor.phase
	if actor.player and not pack then
		local profile=perfisCorrida[actor.player:GetAttribute("EquippedPower") :: any] or 12
		passada(buffer,u,f,x,run,actor.speed,profile/55)
		blend(Adapter.solve(buffer,piece),k)
		return
	end
	put(walk, u, k * front * (1 - run) * (1 - jog))
	put(trot, u, k * front * (1 - run) * jog)
	local w = k * front * run
	if w > 0.001 then
		if pack and power and Config.CorridaDoPacote and not Clips[sprint].Wide then -- cada personagem corre do seu jeito: os mais rápidos levam os braços para trás
			Library.sample(sprint, u, buffer)
			local arms = (perfisCorrida[power] or 0) / 55 * Config.EstiloBracos
			for i = 1, 6 do
				buffer[9 + i] += (BACK[i] - buffer[9 + i]) * arms
			end
			blend(Adapter.solve(buffer, piece), w)
		else
			put(sprint, u, w)
		end
	end
	put("Back", u, k * back)
	put(if x > 0 then "SideR" else "SideL", u, k * side)
	if style and k * (back + side) > 0.001 then -- de lado e de costas, os pés são os de todos e o braço da espada é o do andar dele
		Library.body(walk, u, piece)
		local arm = k * (back + side) / total
		sum.RA, sum.RH = sum.RA:Lerp(piece.RA, arm), sum.RH:Lerp(piece.RH, arm)
	end
end

local function grow(key: string, k: number) -- movimento maior ou menor que o desenhado
	if k ~= 1 then
		(sum :: any)[key] = CFrame.new(Adapter.Rest[key]):Lerp((sum :: any)[key], k)
	end
end
local function gather(actor: Actor, dt: number)
	total = 0
	local style = styled(actor)
	for name, track in pairs(actor.mixer.tracks) do
		if name == "Move" then
			moving(actor, track.weight, dt)
		elseif style and name == "Idle" then
			put(style.Idle, actor.clock / Clips[style.Idle].Time, track.weight)
		else
			local clip = Clips[name]
			local start = if name == "RunStart" then 0.4 + 0.6 * actor.run else 1
			put(name, track.t / clip.Time, track.weight * start)
			if start < 1 then
				moving(actor, track.weight * (1 - start), dt)
			end
		end
	end
	local move = actor.mixer.tracks.Move
	if move then
		-- em combate e sem correr, os braços ficam meio em guarda
		local guard = if actor.senses.combat and not style then 0.5 * (1 - actor.run) * move.weight else 0
		if guard > 0.01 then
			Library.body("CombatIdle", actor.clock / Clips.CombatIdle.Time, piece)
			sum.RA, sum.LA = sum.RA:Lerp(piece.RA, guard), sum.LA:Lerp(piece.LA, guard)
		end
		if Config.Bracos ~= 1 or Config.Pernas ~= 1 or Config.Inclinacao ~= 1 then
			local m = move.weight
			grow("RA", 1 + (Config.Bracos - 1) * m)
			grow("LA", 1 + (Config.Bracos - 1) * m)
			grow("RL", 1 + (Config.Pernas - 1) * m)
			grow("LL", 1 + (Config.Pernas - 1) * m)
			grow("Torso", 1 + (Config.Inclinacao - 1) * m)
		end
	end
	Adapter.mix(actor.pose, sum, 1 - math.exp(-dt * 42), true) -- tira qualquer resto de salto
end

local HIP, UNHIP = CFrame.new(0, -1, 0), CFrame.new(0, 1, 0)
-- o corpo deita na curva, pesa ao arrancar e frear e respira; os pés não saem do lugar
local function lean(actor: Actor)
	local s, fade = actor.senses, 1 - (if actor.layer then actor.layer.weight else 0)
	local free = if s.ride or s.sit or s.climb or s.swim then 0 else fade
	local go = math.min(1, actor.speed / 14)
	local side = math.clamp(actor.spin * actor.speed * Config.Curva * 1, -Config.CurvaMax, Config.CurvaMax) * free * Config.Lateral
	local push = math.clamp(actor.push * Config.Arranco, -Config.ArrancoMax, Config.ArrancoMax) * free * (if s.ground then 1 else 0.3) * s.forward
	local breath = math.sin(actor.clock * 2 * math.pi / Config.RespiracaoTempo) * Config.Respiracao * (1 - go * 0.7) * free
	local look = math.clamp(actor.spin / 6, -1, 1) * Config.CabecaNaCurva * free
	local body = actor.body
	if math.abs(side) + math.abs(push) + math.abs(breath) > 0.05 then
		Adapter.replant(body, body.Torso * HIP * CFrame.Angles(math.rad(breath * 0.5 - push), 0, math.rad(side)) * UNHIP)
		body.RA *= CFrame.Angles(0, 0, math.rad(breath * 0.8))
		body.LA *= CFrame.Angles(0, 0, math.rad(-breath * 0.8))
	end
	if s.ride and actor.sway then -- balança junto com a montaria, pernas e tudo
		local move = HIP * actor.sway * UNHIP
		body.Torso, body.RL, body.LL = move * body.Torso, move * body.RL, move * body.LL
	end
	if math.abs(look) > 0.2 or math.abs(side) > 0.2 then
		body.Head = CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(look), math.rad(-side * 0.6)) * CFrame.new(0, -1, 0) * body.Head
	end
	if Config.Efeitos and Controller.Efeito and s.ground and actor.run > 0.5 and math.abs(actor.spin) > 5.5 and actor.clock - actor.turned > 0.7 then
		actor.turned = actor.clock
		Controller.Efeito("Curva", actor, math.abs(actor.spin) / 9)
	end
end

local function animate(actor: Actor, dt: number)
	actor.clock += dt
	if actor.moves and actor.rig.humanoid.Health > 0 then
		sense(actor, dt)
		local fell = -actor.memory.fall
		local state, changed = Machine.step(actor.memory, actor.senses, dt)
		if changed and state == "LandHard" and Controller.Efeito and Config.Efeitos then
			Controller.Efeito("Pouso", actor, math.clamp((fell - Config.PousoForte) / 50, 0.15, 1))
		end
		if changed and state == "RunStart" then
			actor.phase = if Config.Pacote then 0.95 else 0.5 -- sai da arrancada já no passo certo
		elseif changed and state == "Jump" then
			actor.flip = not actor.flip -- um pulo com cada perna
		elseif changed and state == "WalkStop" then
			actor.flip = (math.cos(actor.phase * 2 * math.pi) > 0) ~= Config.MovimentoPack -- para com o pé que já estava na frente
		end
		if changed and state == "LandHard" then
			actor.roll = Clips.LandRoll ~= nil and actor.speed > Config.RolaCorrendo -- caiu de alto andando: rola e segue
			actor.flip = not actor.flip
		end
		local node = if state == "LandHard" and actor.roll then "LandRoll" else Machine.node(state)
		if styled(actor) then
			node = ALIKE[node] or node
		end
		if actor.flip and Clips[node .. "B"] then
			node ..= "B"
		end
		Transition.step(actor.mixer, node, dt)
	else
		Transition.step(actor.mixer, "Idle", dt)
	end
	gather(actor, dt)
	Adapter.mix(actor.body, actor.pose, 1, true)
	if actor.moves then
		lean(actor)
	end
	local layer = actor.layer
	if layer and layer.weight > 0.001 then
		local k = layer.weight * layer.weight * (3 - 2 * layer.weight)
		-- andando enquanto bate, as pernas continuam a passada
		local legs = layer.legs or actor.speed < 3 and not (actor.senses.ride or actor.senses.sit)
		local before = actor.body.Torso
		Adapter.mix(actor.body, layer.body, k, legs)
		if not legs then
			local torso = actor.body.Torso
			actor.body.Torso = before
			Adapter.replant(actor.body, torso)
		end
	end
	if actor.senses.ground and not (actor.roll and actor.memory.state == "LandHard") then
		Adapter.floor(actor.body)
	end
	local contact=lastGround[actor]
	if contact and contact.on and contact.hit then
		local pulse=springs[contact.hit.Instance]
		if pulse and pulse.sink and pulse.owner==actor.player then
			local r=((actor.rig.root.Position-pulse.point)*FLAT).Magnitude/RUBBER
			local amount=ripple(r,os.clock()-pulse.time,pulse.up,os.clock()-pulse.started)
			local dy=Vector3.yAxis*amount
			local b=actor.body
			b.Torso+=dy b.RL+=dy b.LL+=dy
		end
	end
	Adapter.apply(actor.rig, actor.body)
end

-- chamado uma vez por quadro pelo HeroMoves (a única conexão)
function Controller.step(dt: number)
	if dt <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	for model, actor in pairs(actors) do
		local root = actor.rig.root
		if not model.Parent or not root.Parent then
			actors[model] = nil
			continue
		end
		if not actor.moves and not actor.layer then
			continue -- só recebe poses prontas e não há nenhuma agora: não encosta nas juntas
		end
		local far = if eye then (root.Position - eye).Magnitude else 0
		actor.skip += dt
		if far > Config.MuitoLonge and not actor.layer then
			actor.skip = 0
		elseif far < Config.Longe or actor.layer or actor.skip > 0.045 then
			animate(actor, math.min(actor.skip, 0.1))
			actor.skip = 0
		end
	end
end

return Controller
