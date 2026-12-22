--!strict
-- EnemyRig (ModuleScript) — ServerScriptService > EnemyRig
-- Monta um personagem R6 a partir das malhas importadas de modelos/<Skin>.glb. No Studio basta importar o arquivo e
-- colocar o Model na pasta certa: juntas, detalhes, Neon e Humanoid são criados aqui.
-- Nomes das malhas: "Raiz" (caixa 2x2x1 de referência), "Head", "Torso", "Left Arm"..., "<Membro>__<Detalhe>" e
-- "<Membro>__<Detalhe>_Neon_RRGGBB". O nome é lido sem espaços nem "_", caso o importador troque um pelo outro.

local EnemyRig = {}

-- juntas padrão do R6 (as mesmas do Roblox, então as animações R6 normais funcionam)
type JointSpec = { name: string, c0: CFrame, rest: Vector3 }
local JOINTS: { [string]: JointSpec } = {
	Head = { name = "Neck", c0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), rest = Vector3.new(0, 1.5, 0) },
	["Right Arm"] = { name = "Right Shoulder", c0 = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), rest = Vector3.new(1.5, 0, 0) },
	["Left Arm"] = { name = "Left Shoulder", c0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), rest = Vector3.new(-1.5, 0, 0) },
	["Right Leg"] = { name = "Right Hip", c0 = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), rest = Vector3.new(0.5, -2, 0) },
	["Left Leg"] = { name = "Left Hip", c0 = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), rest = Vector3.new(-0.5, -2, 0) },
}
local ROOT_JOINT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local LIMBS = { "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

local function scaled(cf: CFrame, s: number): CFrame
	return cf.Rotation + cf.Position * s
end

-- posição padrão de um membro em relação ao HumanoidRootPart
function EnemyRig.restCFrame(limb: string, scale: number): CFrame
	return CFrame.new(JOINTS[limb].rest * scale)
end

-- Cria os Motor6D entre peças que JÁ estão no lugar. O pivô fica no ombro/quadril, qualquer que seja o centro da malha.
function EnemyRig.join(root: BasePart, torso: BasePart, limbs: { [string]: BasePart }, scale: number)
	local function motor(name: string, a: BasePart, b: BasePart, pivot: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = a
		m.Part1 = b
		m.C0 = a.CFrame:Inverse() * pivot
		m.C1 = b.CFrame:Inverse() * pivot
		m.Parent = a
	end
	motor("RootJoint", root, torso, root.CFrame * ROOT_JOINT)
	for limb, part in pairs(limbs) do
		local j = JOINTS[limb]
		motor(j.name, torso, part, root.CFrame * scaled(j.c0, scale))
	end
end

-- prende um detalhe (cabelo, capa, ombreira...) no membro; não colide nem pesa
function EnemyRig.attach(limb: BasePart, detail: BasePart)
	detail.CanCollide = false
	detail.CanTouch = false
	detail.Massless = true
	local w = Instance.new("Weld")
	w.Name = "Detalhe"
	w.Part0 = limb
	w.Part1 = detail
	w.C0 = limb.CFrame:Inverse() * detail.CFrame
	w.Parent = limb
end

local function key(name: string): string
	return (string.lower((string.gsub(name, "[%s_]", ""))))
end

local AXES = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
local function snap(v: Vector3): Vector3
	local best, dot = AXES[1], -math.huge
	for _, a in ipairs(AXES) do
		local d = a:Dot(v)
		if d > dot then
			best, dot = a, d
		end
	end
	return best
end

-- Devolve um Model novo, pronto para usar (HumanoidRootPart na origem), ou nil se faltarem malhas.
function EnemyRig.assemble(template: Instance, scale: number): Model?
	local ref: BasePart? = nil
	local main: { [string]: BasePart } = {}
	local details: { { limb: string, part: BasePart, neon: string? } } = {}
	for _, d in ipairs(template:GetDescendants()) do
		if d:IsA("BasePart") then
			local k = key(d.Name)
			if k == "raiz" then
				ref = d
			else
				for _, limb in ipairs(LIMBS) do
					local lk = key(limb)
					if k == lk then
						main[limb] = d
						break
					elseif string.sub(k, 1, #lk) == lk then
						table.insert(details, { limb = limb, part = d, neon = string.match(k, "neon(%x%x%x%x%x%x)$") })
						break
					end
				end
			end
		end
	end
	if not ref then
		warn("[EnemyRig] " .. template.Name .. ": falta a malha 'Raiz' (importe o .glb inteiro, sem juntar as malhas).")
		return nil
	end
	for _, limb in ipairs(LIMBS) do
		if not main[limb] then
			warn("[EnemyRig] " .. template.Name .. ": falta a malha '" .. limb .. "'.")
			return nil
		end
	end
	-- Orientação e escala do importador: medidas pela caixa de referência e pela posição dos braços e da cabeça.
	local refCF = ref.CFrame
	local right = snap(refCF:VectorToObjectSpace(main["Right Arm"].Position - main["Left Arm"].Position))
	local up = snap(refCF:VectorToObjectSpace(main.Head.Position - main["Torso"].Position))
	local frame = refCF * CFrame.fromMatrix(Vector3.zero, right, up)
	local k = 2 * scale / math.max(ref.Size.X, ref.Size.Y, ref.Size.Z)

	local model = Instance.new("Model")
	model.Name = template.Name
	local function place(source: BasePart, name: string): BasePart
		local p = source:Clone() :: BasePart
		p:ClearAllChildren()
		for _, c in ipairs(source:GetChildren()) do
			if c:IsA("SurfaceAppearance") then
				c:Clone().Parent = p
			end
		end
		p.Name = name
		p.Size = source.Size * k
		p.CFrame = scaled(frame:ToObjectSpace(source.CFrame), k)
		p.Anchored = false
		p.CanCollide = name == "Torso" or name == "Head"
		p.Parent = model
		return p
	end
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1) * scale
	root.Transparency = 1
	root.CanCollide = false
	root.CFrame = CFrame.new()
	root.Parent = model
	local limbs: { [string]: BasePart } = {}
	local torso: BasePart
	for _, limb in ipairs(LIMBS) do
		local p = place(main[limb], limb)
		if limb == "Torso" then
			torso = p
		else
			limbs[limb] = p
		end
	end
	EnemyRig.join(root, torso, limbs, scale)
	for _, info in ipairs(details) do
		local p = place(info.part, info.part.Name)
		if info.neon then
			for _, c in ipairs(p:GetChildren()) do
				c:Destroy()
			end
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			p.Material = Enum.Material.Neon
			p.Color = Color3.fromHex(info.neon)
		end
		EnemyRig.attach(info.limb == "Torso" and torso or limbs[info.limb], p)
	end
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.RequiresNeck = false
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

return EnemyRig
