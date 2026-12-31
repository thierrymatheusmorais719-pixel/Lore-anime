--!strict
-- AtoresBansho (ModuleScript) — ReplicatedStorage > Modules > AtoresBansho
-- Os que aparecem ao lado do Shinra na cena do Shinra Banshoman: o irmão, Sho, com a roupa da loja do Roblox (GameConfig.RoupaLutadores.Sho), e a mãe, na forma
-- de pedra queimada e osso, montada aqui em peças.
-- E um boneco do próprio Shinra gritando (o rosto da loja, GameConfig.RoupaLutadores.ShinraGrito), para a tela dividida (TelaBansho). São bonecos R6 só de cena: ninguém acerta neles, e somem com ela. Roda só no CLIENTE.

local MaeBansho = require(script.Parent:WaitForChild("MaeBansho"))
local RoupaModelo = require(script.Parent:WaitForChild("RoupaModelo"))
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local AtoresBansho = {}

export type Actor = { model: Model, stand: (at: CFrame) -> (), arm: (name: string, out: number, front: number) -> (), look: (yaw: number, pitch: number) -> (), destroy: () -> () }
-- peça, tamanho, junta no tronco e junta na peça
local BODY: { { any } } = {
	{ "Head", V(1.2, 1.2, 1.2), CF(0, 1, 0), CF(0, -0.6, 0) }, { "Right Arm", V(1, 2, 1), CF(1, 0.5, 0), CF(-0.5, 0.5, 0) }, { "Left Arm", V(1, 2, 1), CF(-1, 0.5, 0), CF(0.5, 0.5, 0) },
	{ "Right Leg", V(1, 2, 1), CF(0.5, -1, 0), CF(0, 1, 0) }, { "Left Leg", V(1, 2, 1), CF(-0.5, -1, 0), CF(0, 1, 0) },
}
local function body(name: string, colors: { [string]: Color3 }, parent: Instance): (Actor, { [string]: BasePart })
	local model = Instance.new("Model")
	model.Name = name
	local parts: { [string]: BasePart } = {}
	local joints: { [string]: Motor6D } = {}
	local function limb(id: string, size: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = id, size, colors[id] or colors.Torso, Enum.Material.SmoothPlastic
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		parts[id] = p
		return p
	end
	local root, torso = limb("HumanoidRootPart", V(2, 2, 1)), limb("Torso", V(2, 2, 1))
	root.Transparency, root.Anchored = 1, true
	local function join(id: string, a: BasePart, b: BasePart, c0: CFrame, c1: CFrame)
		local j = Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1, j.C0, j.C1 = id, a, b, c0, c1
		b.CFrame = a.CFrame * c0 * c1:Inverse() -- já no lugar: dentro de um ViewportFrame não há física para levar
		j.Parent = a
		joints[id] = j
	end
	join("Torso", root, torso, CFrame.identity, CFrame.identity)
	for _, b in ipairs(BODY) do
		join(b[1], torso, limb(b[1], b[2]), b[3], b[4])
	end
	local round = Instance.new("SpecialMesh") -- a cabeça clássica
	round.MeshType, round.Scale = Enum.MeshType.Head, V(1.25, 1.25, 1.25)
	parts.Head.Size = V(2, 1, 1)
	joints.Head.C1 = CF(0, -0.5, 0)
	parts.Head.CFrame = torso.CFrame * CF(0, 1.5, 0)
	round.Parent = parts.Head
	local hum = Instance.new("Humanoid") -- sem ele a camisa e a calça não aparecem; parado: não anda, não cai e não mostra vida
	hum.EvaluateStateMachine, hum.PlatformStand, hum.BreakJointsOnDeath = false, true, false
	hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = model
	model.PrimaryPart = root
	model.Parent = parent
	return {
		model = model,
		stand = function(at)
			root.CFrame = at
		end,
		arm = function(id, out, front) -- graus: para o lado e para a frente
			local right = id == "Right Arm"
			joints[id].C0 = CF(if right then 1 else -1, 0.5, 0) * ANG(math.rad(front), 0, 0) * ANG(0, 0, math.rad(if right then out else -out))
		end,
		look = function(yaw, pitch)
			joints.Head.C0 = CF(0, 1, 0) * ANG(math.rad(pitch), math.rad(yaw), 0)
		end,
		destroy = function()
			model:Destroy()
		end,
	}, parts
end

local function dressed(actor: Actor, looks: { string })
	local suit = Instance.new("Folder")
	suit.Name = "Traje"
	suit.Parent = actor.model
	for _, id in ipairs(looks) do
		RoupaModelo.shop(actor.model, id, suit, {})
	end
end
function AtoresBansho.shinra(parent: Instance): Actor
	local cloth, skin = rgb(34, 38, 48), rgb(246, 200, 166)
	local actor = body("AtorShinra", { Head = skin, Torso = cloth, ["Right Leg"] = rgb(26, 28, 36), ["Left Leg"] = rgb(26, 28, 36) }, parent)
	dressed(actor, { "RastroSolar", "ShinraGrito" })
	return actor
end
function AtoresBansho.sho(parent: Instance): Actor
	local white, skin = rgb(236, 232, 226), rgb(246, 210, 186)
	local actor = body("AtorSho", { Head = skin, Torso = white, ["Right Arm"] = white, ["Left Arm"] = white, ["Right Leg"] = rgb(214, 210, 206), ["Left Leg"] = rgb(214, 210, 206) }, parent)
	dressed(actor, { "Sho" })
	return actor
end

-- a mãe: a pele de carvão, os ossos e os dentes são malhas do MaeBansho; o olho aceso no fundo da órbita é daqui
function AtoresBansho.mae(parent: Instance): Actor
	local coal, wine = rgb(62, 56, 60), rgb(98, 34, 44)
	local actor, parts = body("AtorMae", { Head = coal, Torso = coal, ["Right Arm"] = wine, ["Left Arm"] = wine, ["Right Leg"] = coal, ["Left Leg"] = coal }, parent)
	MaeBansho.dress(actor.model, parts)
	for _, s in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name, eye.Shape, eye.Size, eye.Color, eye.Material = "Olho", Enum.PartType.Ball, V(0.12, 0.12, 0.12), rgb(255, 120, 170), Enum.Material.Neon
		eye.CanCollide, eye.CanTouch, eye.CanQuery, eye.Massless, eye.CastShadow = false, false, false, true, false
		local at = CF(s * 0.37, 0.3, -0.7)
		eye.CFrame = parts.Head.CFrame * at
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = parts.Head, eye, at
		w.Parent, eye.Parent = eye, actor.model
	end
	return actor
end

return AtoresBansho
