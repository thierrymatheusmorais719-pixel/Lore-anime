--!strict
-- Clones (ModuleScript) — ReplicatedStorage > Modules > Clones
-- CÓPIAS DO CORPO de quem usa, com roupa, cabelo e acessórios, que correm, pulam, socam e chutam. Aparecem e somem numa nuvem de fumaça.
-- Só desenho, no CLIENTE: não têm colisão, não levam nem causam dano (quem acerta é o servidor, em Combat.Elementos).
-- Uso: Clones.act(modelo, { life = 1, path = função do lugar da raiz, pose = função da pose }).

local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local kit, CF, ANG = K.kit, K.CF, K.ANG
local rad, sin = math.rad, math.sin

export type Pose = { ra: CFrame?, la: CFrame?, rl: CFrame?, ll: CFrame?, head: CFrame? } -- giro de cada braço, perna e da cabeça, na junta
export type Act = {
	life: number,
	path: (t: number) -> CFrame, -- a raiz do corpo, t de 0 a 1
	pose: (t: number) -> Pose,
	hand: ((t: number, right: CFrame, left: CFrame) -> ())?, -- as palmas, para levar algo nelas
	quiet: boolean?, -- some sem fumaça (quando são muitos)
}
type Bit = { part: BasePart, limb: string, rel: CFrame }

local Clones = {}
Clones.Most = 18 -- cópias ao mesmo tempo na tela, somando todos os jogadores
local alive = 0

-- cada peça do corpo: a junta no tronco e o centro da peça a partir da junta (R6)
local LIMBS: { [string]: { any } } = {
	["Right Arm"] = { "ra", CF(1.5, 0.5, 0), CF(0, -0.5, 0) }, ["Left Arm"] = { "la", CF(-1.5, 0.5, 0), CF(0, -0.5, 0) },
	["Right Leg"] = { "rl", CF(0.5, -1, 0), CF(0, -1, 0) }, ["Left Leg"] = { "ll", CF(-0.5, -1, 0), CF(0, -1, 0) },
	Head = { "head", CF(0, 1, 0), CF(0, 0.5, 0) },
}
local KEEP: { [string]: boolean } = { Shirt = true, Pants = true, ShirtGraphic = true, CharacterMesh = true, SpecialMesh = true, Decal = true, Texture = true, SurfaceAppearance = true, Accessory = true, BodyColors = true, Humanoid = true, HumanoidDescription = false }

-- NUVEM: fumaça clara e folhas de ar que marcam a chegada e a saída
function Clones.puff(at: Vector3, size: number)
	if VfxDesenho.poof(at, size) then
		return
	end
	local host = kit.anchor(CF(at), 1.4)
	kit.smoke(kit.at(host), size * 0.5, size, 7, 0.7, Color3.fromRGB(238, 240, 246))
end

-- o molde: o corpo sem scripts, luzes nem juntas; cada enfeite sabe em que parte do corpo está preso
local function mold(model: Model): (Model?, { Bit })
	local torso = model:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return nil, {}
	end
	local home: { [BasePart]: string } = {}
	for _, x in ipairs(model:GetDescendants()) do -- em que peça do corpo cada enfeite está preso
		if (x:IsA("JointInstance") or x:IsA("WeldConstraint")) and (x :: any).Part0 and (x :: any).Part1 then
			local a, b = (x :: any).Part0 :: BasePart, (x :: any).Part1 :: BasePart
			if a.Parent == model and (LIMBS[a.Name] or a == torso) and not LIMBS[b.Name] and b ~= torso then
				home[b] = a.Name
			elseif b.Parent == model and (LIMBS[b.Name] or b == torso) and not LIMBS[a.Name] and a ~= torso then
				home[a] = b.Name
			end
		end
	end
	local copy = Instance.new("Model")
	copy.Name = "Clone"
	local bits: { Bit } = {}
	local function take(x: Instance, into: Instance)
		if x:IsA("BasePart") then
			if x.Transparency >= 0.95 or x.Name == "HumanoidRootPart" or x.Size.Magnitude > 9 then
				return
			end
			local limb = if x.Parent == model and (LIMBS[x.Name] or x == torso) then x.Name else (home[x] or "Torso")
			local host = model:FindFirstChild(limb)
			local part = x:Clone()
			for _, d in ipairs(part:GetDescendants()) do
				if not KEEP[d.ClassName] then
					d:Destroy()
				end
			end
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CastShadow = true, false, false, false, true, false
			part.LocalTransparencyModifier = 0
			part.Parent = into
			table.insert(bits, { part = part, limb = limb, rel = if limb == x.Name or not host or not host:IsA("BasePart") then CFrame.identity else host.CFrame:ToObjectSpace(x.CFrame) })
		elseif x:IsA("Accessory") or x:IsA("Folder") or x:IsA("Model") then
			for _, d in ipairs(x:GetDescendants()) do
				if d:IsA("BasePart") then
					take(d, into)
				end
			end
		elseif x:IsA("Shirt") or x:IsA("Pants") or x:IsA("CharacterMesh") or x:IsA("BodyColors") then
			x:Clone().Parent = into
		end
	end
	local mind = Instance.new("Humanoid") -- sem ele o Roblox não veste camisa e calça
	mind.BreakJointsOnDeath, mind.RequiresNeck, mind.EvaluateStateMachine = false, false, false
	mind.DisplayDistanceType, mind.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	mind.Parent = copy
	for _, x in ipairs(model:GetChildren()) do
		take(x, copy)
	end
	return copy, bits
end

-- o molde é feito uma vez e serve a todos os clones do mesmo golpe; depois é refeito, porque a roupa pode mudar
type Mold = { copy: Model, bits: { Bit }, till: number }
local molds: { [Model]: Mold } = setmetatable({}, { __mode = "k" }) :: any
local function make(model: Model): (Model?, { Bit })
	local m = molds[model]
	if not m or os.clock() > m.till then
		if m then
			m.copy:Destroy()
		end
		local copy, bits = mold(model)
		if not copy then
			return nil, {}
		end
		m = { copy = copy, bits = bits, till = os.clock() + 2.5 }
		molds[model] = m
	end
	local copy = m.copy:Clone()
	local list, i = table.create(#m.bits), 0
	for _, x in ipairs(copy:GetChildren()) do
		if x:IsA("BasePart") then
			i += 1
			list[i] = { part = x, limb = m.bits[i].limb, rel = m.bits[i].rel }
		end
	end
	return copy, list
end

-- quantas cópias ainda cabem, contando a qualidade escolhida
function Clones.room(n: number): number
	return math.clamp(math.min(K.many(n), Clones.Most - alive), 0, n)
end

-- põe uma cópia em cena até o fim do que ela tem para fazer. Não segura quem chama
function Clones.act(model: Model?, act: Act)
	if not model or alive >= Clones.Most then
		return
	end
	local copy, bits = make(model)
	if not copy then
		return
	end
	alive += 1
	local parts, frames = table.create(#bits), table.create(#bits)
	for i, b in ipairs(bits) do
		parts[i] = b.part
	end
	local world: { [string]: CFrame } = {}
	local function put(t: number)
		local body, pose = act.path(t), act.pose(t) :: any
		world.Torso = body
		for name, j in pairs(LIMBS) do
			world[name] = body * j[2] * (pose[j[1]] or CFrame.identity) * j[3]
		end
		for i, b in ipairs(bits) do
			frames[i] = world[b.limb] * b.rel
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		if act.hand then
			act.hand(t, world["Right Arm"] * CF(0, -1.1, 0), world["Left Arm"] * CF(0, -1.1, 0))
		end
	end
	put(0)
	copy.Parent = kit.folder()
	Clones.puff(act.path(0).Position, 2.6)
	task.spawn(function()
		local born = os.clock()
		local ok, why = pcall(function()
			while copy.Parent and os.clock() - born < act.life do
				put((os.clock() - born) / act.life)
				task.wait()
			end
		end)
		alive -= 1
		copy:Destroy()
		if not ok then
			warn("[Clones] " .. tostring(why))
		elseif not act.quiet then
			Clones.puff(act.path(1).Position, 2.6)
		end
	end)
end

--------------------------------------------------------------------------------
-- POSES (braço ou perna a 90 = reto para a frente)
--------------------------------------------------------------------------------
local function X(a: number, z: number?): CFrame
	return ANG(rad(a), 0, rad(z or 0))
end
function Clones.run(t: number): Pose -- corrida ninja: braços para trás
	local s = sin(t)
	return { ra = X(-58, 8), la = X(-58, -8), rl = X(s * 52), ll = X(-s * 52), head = X(14) }
end
-- soco: `k` de 0 (puxado) a 1 (esticado); `right` = qual braço
function Clones.punch(k: number, right: boolean): Pose
	local hit, guard = X(-40 + 135 * k), X(70 - 60 * k)
	return { ra = if right then hit else guard, la = if right then guard else hit, rl = X(if right then -28 * k else 34 * k), ll = X(if right then 34 * k else -28 * k) }
end
function Clones.kick(k: number): Pose -- chute alto
	return { ra = X(-30, 30), la = X(-20, -40), rl = X(-30 + 125 * k), ll = X(-14 * k) }
end
function Clones.palm(k: number): Pose -- braço da frente levando a esfera, o outro para trás
	return { ra = X(20 + 72 * k), la = X(-46, -14), rl = X(-32), ll = X(38) }
end
Clones.Seal = { ra = ANG(rad(78), 0, rad(-38)), la = ANG(rad(78), 0, rad(38)) } :: Pose -- mãos juntas à frente do peito
Clones.Dive = { ra = X(150, 6), la = X(-30, -24), rl = X(-22), ll = X(28) } :: Pose -- mergulho com a mão à frente

return Clones
