--!strict
-- GuardiaoDesperto (ModuleScript) — ReplicatedStorage > Modules > GuardiaoDesperto
-- Mostra o Guardião Desperto, o modelo do arquivo enviado pelo dono do jogo (SeaMeshes/Desperto*): a forma que vem depois dos ossos e antes da armadura.
-- Só desenho, no CLIENTE. O corpo fica no chão, atrás de quem chamou, e avança inteiro a cada golpe.

local RunService = game:GetService("RunService")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local GuardiaoOsso = require(script.Parent:WaitForChild("GuardiaoOsso"))
local GuardiaoForma = require(script.Parent:WaitForChild("GuardiaoForma"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new

local GuardiaoDesperto = {}
GuardiaoDesperto.Scale = 1.95 -- a malha tem 12 studs de altura
GuardiaoDesperto.Back = 13 -- quanto o meio dele fica atrás do dono: os braços cruzados não encostam no jogador
local ORDER = { "Corpo", "Bracos", "Glow", "Faisca" }
local LEAVE = 0.5 -- segundos que ele leva para sair
local ready = false

function GuardiaoDesperto.preload()
	local pieces = SeaMesh.pieces("Desperto")
	for _, name in ipairs(ORDER) do
		if not pieces[name] or not pieces[name].part:IsA("MeshPart") then
			return
		end
	end
	ready = true
end
function GuardiaoDesperto.ready(): boolean -- false = o aparelho não montou o modelo, e os ossos continuam no lugar
	return ready
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- `place` devolve o lugar de agora (nil = pode sumir); `blow` = segundos até ele estar inteiro; `veil` = quanto ele fica translúcido (0 a 1)
function GuardiaoDesperto.show(place: () -> CFrame?, blow: number, life: number, veil: (() -> number)?): GuardiaoOsso.Handle
	local scale, low = GuardiaoDesperto.Scale, Graphics.Current.Effects < 0.6
	local at = place() or CFrame.identity
	local model = Instance.new("Model")
	model.Name = "Desperto"
	local pieces = SeaMesh.pieces("Desperto")
	local parts: { BasePart }, centers: { CFrame } = {}, {}
	for i, name in ipairs(ORDER) do
		local part, center = SeaMesh.clone(pieces[name], scale, model)
		part.Name, part.CastShadow, part.Transparency = name, false, 1
		parts[i], centers[i] = part, center
	end
	model.Parent = kit.folder()
	local host = kit.anchor(at * CF(0, 11, 0), life + 1.4)
	local lamp = kit.light(host, GuardiaoOsso.Violet, 40, life, true)
	if lamp then
		lamp.Brightness = 0.8
	end
	local flames = {}
	for _, spot in ipairs({ V(0, -4, 6), V(12, 4, 5), V(-12, 4, 5) }) do -- a energia sobe por trás dele
		table.insert(flames, kit.emitter(kit.at(host, spot), kit.TEX.energy, GuardiaoOsso.Lilac, { Rate = if low then 5 else 14, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(5, 12),
			SpreadAngle = Vector2.new(24, 24), ZOffset = -4, LightEmission = 0.35, LightInfluence = 0, Size = kit.seq(0, 3, 0.4, 5, 1, 0), Transparency = kit.seq(0, 0.7, 0.4, 0.6, 1, 1) }))
	end
	local rim = Instance.new("Highlight")
	rim.FillTransparency, rim.OutlineTransparency, rim.OutlineColor = 1, 1, GuardiaoOsso.Pale
	rim.DepthMode, rim.Adornee, rim.Parent = Enum.HighlightDepthMode.Occluded, model, host

	local spots: { Vector3 } = {}
	for i in ipairs(parts) do
		spots[i] = centers[i].Position
	end
	local forge = GuardiaoForma.begin({ host = host, rim = rim, parts = parts, centers = spots, names = ORDER, color = GuardiaoOsso.Violet, pale = GuardiaoOsso.Pale, tall = 12 * scale, blow = blow, low = low, lamp = lamp })
	local born = os.clock()
	local gone: number? = nil
	local struck, hitAt, shaken, veiled = -10, 0.4, 0, 0
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local spot = if gone then nil else place()
		if spot then
			at = spot
		elseif not gone then
			gone = now
			for _, f in ipairs(flames) do
				f.Enabled = false
			end
		end
		local out = if gone then ease((now - gone) / LEAVE) else 0
		if out >= 1 or now - born > life + 1.5 or not model.Parent then
			link:Disconnect()
			model:Destroy()
			return
		end
		local rise = ease((now - born) / (blow * 0.8)) -- cresce do chão
		local t = now - struck
		local lunge = if t < hitAt then -0.25 * math.sin(math.pi * math.min(1, t / (hitAt * 0.6))) + ease((t - hitAt * 0.55) / (hitAt * 0.45)) else 1 - ease((t - hitAt) / 0.35)
		shaken = math.max(0, shaken - dt * 3)
		veiled += ((if veil then veil() else 0) - veiled) * math.min(1, dt * 8)
		local size = 0.72 + 0.28 * rise
		local base = at * CF(math.sin(now * 46) * 0.35 * shaken, 0, -5 * lunge) * CFrame.Angles(math.rad(-7 * lunge), 0, 0) -- a base não sai do chão
		for i, part in ipairs(parts) do
			local center = centers[i].Position * size
			part.Size = pieces[ORDER[i]].size * scale * size
			if ORDER[i] == "Faisca" then
				center += V(0, math.sin(now * 1.6) * 0.5, 0)
			end
			part.CFrame = base * CF(center)
			part.Transparency = 1 - (1 - veiled) * forge.seen(i) * (1 - out)
		end
		forge.step(base)
		rim.OutlineTransparency = 1 - 0.4 * rise * (1 - out) * (1 - veiled)
		host.CFrame = base * CF(0, 11, 0)
	end)
	return { punch = function(step: number, hit: number?, _range: number?): number
		struck, hitAt = os.clock(), hit or 0.4
		return step
	end, jolt = function(power: number)
		shaken = math.min(1.4, shaken + power)
	end }
end

return GuardiaoDesperto
