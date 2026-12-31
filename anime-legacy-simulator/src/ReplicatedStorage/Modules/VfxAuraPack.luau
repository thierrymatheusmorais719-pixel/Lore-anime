--!strict
-- VfxAuraPack (ModuleScript) — ReplicatedStorage > Modules > VfxAuraPack
-- A aura do DESPERTAR de cada personagem, do pacote de efeitos do dono do jogo (Modelos > Auras > <Id do personagem>, gerado por
-- tools/modelos/converter.py auras). As partículas, imagens e tempos são os do arquivo; aqui só se prende cada peça no membro dela, limita a
-- quantidade para o FPS e apaga no fim. Quem não está no pacote continua com a aura desenhada (VfxAura). Roda só no CLIENTE.

local Modules = script.Parent
local Graphics = require(Modules:WaitForChild("Graphics"))
local Modelos = require(Modules:WaitForChild("Modelos"))

local VfxAuraPack = {}
VfxAuraPack.Max = 230 -- partículas vivas ao mesmo tempo em volta de um personagem, no gráfico Alto
VfxAuraPack.Far = 220 -- studs: mais longe que isto a aura descansa
VfxAuraPack.Fade = 0.6 -- segundos para a luz apagar
type Spark = { emitter: ParticleEmitter, rate: number }
export type Aura = { root: BasePart, id: string, folder: Folder, sparks: { Spark }, bands: { Beam | Trail }, lights: { { light: PointLight, power: number } }, on: boolean, age: number, leaving: number?, life: number, tint: Color3?, effects: number }

local function weigh(a: Aura) -- a mesma proporção entre os emissores, sem passar do limite
	local alive = 0
	for _, s in ipairs(a.sparks) do
		alive += s.rate * s.emitter.Lifetime.Max
	end
	local share = math.min(1, VfxAuraPack.Max / math.max(1, alive)) * math.clamp(a.effects, 0.25, 1)
	for _, s in ipairs(a.sparks) do
		-- quem solta poucas e grandes (anéis, brilhos) nunca fica sem nenhuma
		s.emitter.Rate = math.max(math.min(s.rate, 1 / math.max(0.05, s.emitter.Lifetime.Max)), s.rate * share)
	end
end

local function switch(a: Aura, on: boolean)
	a.on = on
	for _, s in ipairs(a.sparks) do
		s.emitter.Enabled = on
	end
	for _, b in ipairs(a.bands) do
		b.Enabled = on
	end
	for _, l in ipairs(a.lights) do
		l.light.Enabled = on
	end
end

-- a mesma aura em outra cor (chamas azuis e Banshoman do Shinra): troca só o tom; claro continua claro e escuro continua escuro
local function recolor(folder: Instance, tint: Color3)
	local hue, full = tint:ToHSV()
	local function shift(c: Color3): Color3
		local _, s, v = c:ToHSV()
		return Color3.fromHSV(hue, math.min(1, s * full * 1.1), v)
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			local keys = {}
			for i, k in ipairs(d.Color.Keypoints) do
				keys[i] = ColorSequenceKeypoint.new(k.Time, shift(k.Value))
			end
			d.Color = ColorSequence.new(keys)
		elseif d:IsA("PointLight") then
			d.Color = shift(d.Color)
		end
	end
end

-- nil quando o personagem não tem aura no pacote (ou o corpo não é R6)
function VfxAuraPack.new(model: Model, root: BasePart, id: string, host: Instance, tint: Color3?): Aura?
	local shelf = Modelos.find("Auras", 0.1)
	local mold = shelf and shelf:FindFirstChild(id)
	if not mold or not model:FindFirstChild("Torso") then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "AuraDoPacote"
	local a: Aura = { root = root, id = id, tint = tint, folder = folder, sparks = {}, bands = {}, lights = {}, on = false, age = 0, leaving = nil, life = 0, effects = Graphics.Current.Effects }
	for _, group in ipairs(mold:GetChildren()) do
		local limb = model:FindFirstChild(group.Name)
		if limb and limb:IsA("BasePart") then
			for _, part in ipairs(group:Clone():GetChildren()) do
				if part:IsA("BasePart") then
					local at = part.CFrame
					part.Anchored, part.CFrame = false, limb.CFrame * at
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1, weld.C0 = limb, part, at
					weld.Parent = part
					part.Parent = folder
				end
			end
		end
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			table.insert(a.sparks, { emitter = d, rate = d.Rate })
			a.life = math.max(a.life, d.Lifetime.Max)
		elseif d:IsA("Beam") or d:IsA("Trail") then
			table.insert(a.bands, d)
		elseif d:IsA("PointLight") then
			table.insert(a.lights, { light = d, power = d.Brightness })
		end
	end
	if tint then
		recolor(folder, tint)
	end
	weigh(a)
	folder.Parent = host
	return a
end

function VfxAuraPack.leave(a: Aura)
	a.leaving = a.leaving or a.age
end

function VfxAuraPack.destroy(a: Aura)
	a.folder:Destroy()
end

-- devolve falso quando já sumiu. `hidden`: primeira pessoa, invisível ou com roupa que já tem aura própria
function VfxAuraPack.step(a: Aura, dt: number, camera: Camera, hidden: boolean): boolean
	a.age += dt
	local since = if a.leaving then a.age - a.leaving else 0
	if since > math.min(a.life, 3) then
		return false
	end
	local want = not hidden and a.leaving == nil and (a.root.Position - camera.CFrame.Position).Magnitude < VfxAuraPack.Far
	if want ~= a.on then
		switch(a, want)
		if hidden then -- entrou na primeira pessoa: o que já está no ar não tapa a tela
			for _, s in ipairs(a.sparks) do
				s.emitter:Clear()
			end
		end
	end
	if a.leaving then
		for _, l in ipairs(a.lights) do
			l.light.Enabled = since < VfxAuraPack.Fade
			l.light.Brightness = l.power * math.max(0, 1 - since / VfxAuraPack.Fade)
		end
	end
	if a.effects ~= Graphics.Current.Effects then -- o jogador mexeu no gráfico, ou há muita coisa na tela
		a.effects = Graphics.Current.Effects
		weigh(a)
	end
	return true
end

return VfxAuraPack
