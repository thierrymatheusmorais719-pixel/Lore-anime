--!strict
-- VfxIchigo (ModuleScript) — ReplicatedStorage > Modules > VfxIchigo
-- OS GOLPES DO ICHIGO (Getsuga, Scream e Cero), com os efeitos, as animações, a espada e os sons dos arquivos do dono do jogo: modelos em ReplicatedStorage > Modelos
-- (IchigoGetsuga, IchigoScream, IchigoCero, IchigoCarga e IchigoEspadas), tempos no IchigoDados e corpo no AnimationSystem > IchigoPack. Tudo sai no tempo e na cor
-- do arquivo, sem nada desenhado por cima. No Despertar os mesmos golpes ficam maiores. Só desenho: dano, alcance e tempo são do servidor. Roda só no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("IchigoDados"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local VfxArquivo = require(script.Parent:WaitForChild("VfxArquivo"))

local VfxIchigo = {}
local CRIMSON = Color3.new(1, 0.298, 0.298) -- o contorno que o arquivo põe no corpo

local function limb(model: Model?, name: string): BasePart?
	local part = model and model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

-- uma espada do arquivo presa no braço `arm` por `time` segundos, girando na mão como na animação. Devolve o modelo
function VfxIchigo.sword(model: Model?, name: string, arm: string, time: number, from: number?): Model?
	local hand = limb(model, arm)
	local shelf = hand and Modelos.find("IchigoEspadas", 2)
	local mold = shelf and shelf:FindFirstChild(name)
	if not model or not hand or not mold then
		return nil
	end
	local sword = mold:Clone() :: Model
	sword.Name = "EspadaDaCena"
	local welds: { { weld: Weld, home: CFrame } } = {}
	for _, p in ipairs(sword:GetDescendants()) do
		if p:IsA("BasePart") then
			local home = p.CFrame
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = hand, p, home
			w.Parent = p
			p.CFrame = hand.CFrame * home
			p.Anchored = false
			table.insert(welds, { weld = w, home = home })
		end
	end
	sword.Parent = model
	local keys: { { t: number, cf: CFrame } } = Dados.espadas[name]
	task.spawn(function()
		local lead = from or 0
		K.Formas.animate(time, function(u)
			local t, a, b = lead + u * time, keys[1], keys[1]
			for i, key in ipairs(keys) do
				if t >= key.t then
					a, b = key, keys[i + 1] or key
				end
			end
			local k = if b.t > a.t then math.clamp((t - a.t) / (b.t - a.t), 0, 1) else 0
			k = if name == "Golpe" then k elseif k < 0.5 then 2 * k * k else 1 - 2 * (1 - k) ^ 2 -- na cena o arquivo suaviza as duas pontas
			local turn = a.cf:Lerp(b.cf, k)
			for _, w in ipairs(welds) do
				w.weld.C0 = turn * w.home
			end
		end)
		sword:Destroy()
	end)
	return sword
end

-- o corpo escurece com o contorno vermelho, como no arquivo
local function shade(model: Model?, time: number)
	if not model then
		return
	end
	local rim = Instance.new("Highlight")
	rim.Name = "ContornoGolpe"
	rim.FillColor, rim.OutlineColor = Color3.new(0, 0, 0), CRIMSON
	rim.FillTransparency, rim.OutlineTransparency = 0.25, 0.6
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Parent = model
	task.delay(time, function()
		rim:Destroy()
	end)
end
local function castOf(s: K.Scene): number
	return if type(s.time) == "number" then s.time else s.ability.CastTime
end
-- o corpo de quem usou, sempre em pé e virado para o golpe
local function body(s: K.Scene): () -> CFrame?
	local root = limb(s.model, "HumanoidRootPart")
	local fixed = K.aim(s.pos, s.dir)
	return function()
		return if root and root.Parent then K.aim(root.Position, s.dir) elseif s.model then nil else fixed
	end
end
local function sizeOf(s: K.Scene): number -- 1 = o do arquivo; a carga e o Despertar aumentam junto com o alcance do servidor
	local now = if type(s.more) == "number" then s.more else s.ability.Size
	return math.clamp(now / (s.ability.Size * (if s.ability.Awake then 1.25 else 1)), 0.6, 2) * (if s.ability.Awake then 1.25 else 1)
end

--------------------------------------------------------------------------------
-- GETSUGA: a espada na mão esquerda corta e a onda sai na marca do arquivo (0,98 s)
--------------------------------------------------------------------------------
local function getsuga(s: K.Scene)
	Audio.play("IchigoGetsuga", 1, 1, if s.mine then nil else s.pos)
	shade(s.model, 0.2)
	if s.model then
		Espada.veil(s.model, 1.56)
		VfxIchigo.sword(s.model, "Golpe", "Left Arm", 1.56)
	end
	task.wait(castOf(s))
	local where = body(s)
	VfxArquivo.play("IchigoGetsuga", Dados.Getsuga, where, { size = sizeOf(s) })
	K.hit(s, 1.1, nil, true)
end

--------------------------------------------------------------------------------
-- SCREAM: o grito prende o olhar e varre tudo em volta por 2,4 s
--------------------------------------------------------------------------------
local function scream(s: K.Scene)
	Audio.play("IchigoScream", 1, 1, if s.mine then nil else s.pos)
	local cast = castOf(s)
	if s.mine then
		s.mine.punch(-14, cast)
	end
	task.wait(cast)
	shade(s.model, 2.5)
	VfxArquivo.play("IchigoScream", Dados.Scream, body(s), { size = sizeOf(s), follow = true })
	if s.mine then
		s.mine.shake(0.8, 2.5)
		s.mine.punch(8, 0.6)
	end
end

--------------------------------------------------------------------------------
-- CERO: a carga na frente do rosto (marca de 0,32 s) e o raio para a frente (1,82 s)
--------------------------------------------------------------------------------
local CHARGE = 1.5 -- segundos entre as duas marcas do arquivo
local function cero(s: K.Scene)
	Audio.play("IchigoCero", 1, 1, if s.mine then nil else s.pos)
	local cast = castOf(s)
	task.wait(math.max(0, cast - CHARGE))
	local head = limb(s.model, "Head")
	local function face(): CFrame?
		if head then
			return if head.Parent then K.aim(K.limb(head).Position, s.dir) else nil
		end
		return K.aim(s.pos + K.V(0, 1.5, 0), s.dir)
	end
	shade(s.model, 4)
	VfxArquivo.play("IchigoCarga", Dados.Carga, face, { follow = true })
	VfxArquivo.streaks("IchigoCarga", Dados.Carga.riscos, face)
	if s.mine then
		s.mine.punch(-14, math.min(cast, CHARGE))
	end
	task.wait(math.min(cast, CHARGE))
	VfxArquivo.play("IchigoCero", Dados.Cero, body(s), { size = sizeOf(s), follow = true })
	if s.mine then -- o arquivo abre a câmera muito mais; aqui ela abre só o bastante para sentir, e a luta continua visível
		s.mine.shake(1.5, 3)
		s.mine.punch(24, 1.6)
	end
end

VfxIchigo.Draw = { UmbralBaseZ = getsuga, UmbralAltaZ = getsuga, UmbralBaseX = scream, UmbralAltaX = scream, UmbralBaseV = cero, UmbralAltaV = cero } :: { [string]: K.Draw }
VfxIchigo.Poses = { UmbralBaseZ = "IchigoGetsuga", UmbralAltaZ = "IchigoGetsuga", UmbralBaseX = "IchigoScream", UmbralAltaX = "IchigoScream", UmbralBaseV = "IchigoCero", UmbralAltaV = "IchigoCero" }

function VfxIchigo.preload()
	VfxArquivo.preload("IchigoGetsuga", Dados.Getsuga)
	VfxArquivo.preload("IchigoScream", Dados.Scream)
	VfxArquivo.preload("IchigoCero", Dados.Cero)
	VfxArquivo.preload("IchigoCarga", Dados.Carga)
	VfxArquivo.preload("IchigoEspadas")
	VfxArquivo.preload("IchigoBankai")
end

return VfxIchigo
