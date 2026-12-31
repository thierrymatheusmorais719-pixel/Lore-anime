--!strict
-- VfxGuts (ModuleScript) — ReplicatedStorage > Modules > VfxGuts
-- OS GOLPES DO GUTS (Berserque), com o espadão (Dragonslayer) e os efeitos do arquivo GutsSlam do dono do jogo: modelos GutsSalto, GutsCorte, GutsChao, GutsPancada e GutsCorpo em
-- ReplicatedStorage > Modelos, tempos no GutsDados. V é o golpe do arquivo inteiro, no tempo dele; os outros quatro são deste jogo e usam as mesmas peças. No Despertar tudo fica maior.
-- Só desenho: dano, alcance e fúria são do servidor (Elementos.Coreo). Roda só no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("GutsDados"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxArquivo = require(script.Parent:WaitForChild("VfxArquivo"))
local kit, V, CF, ANG = K.kit, K.V, K.CF, K.ANG
local rad = math.rad

local VfxGuts = {}
local IRON, RED = Color3.fromRGB(58, 56, 60), Color3.fromRGB(170, 14, 20)

local function limb(model: Model?, name: string): BasePart?
	local part = model and model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end
local function sizeOf(s: K.Scene): number
	return if s.ability.Awake then 1.25 else 1
end
-- o corpo de quem usou agora, em pé e virado para o golpe
local function body(s: K.Scene): CFrame
	local root = limb(s.model, "HumanoidRootPart")
	return K.aim(if root then root.Position else s.pos, s.dir)
end
local function hear(s: K.Scene): Vector3?
	return if s.mine then nil else body(s).Position
end
local function stands(s: K.Scene): boolean
	return s.model == nil or (s.model.Parent ~= nil and limb(s.model, "HumanoidRootPart") ~= nil)
end
-- uma parte do arquivo no lugar onde o corpo está agora. `turn` = giro em volta do peito
local function play(s: K.Scene, name: string, size: number?, turn: CFrame?, ahead: number?)
	local at = body(s) * CF(0, 0, -(ahead or 0)) * (turn or CFrame.identity)
	VfxArquivo.play("Guts" .. name, Dados[name], function()
		return at
	end, { size = (size or 1) * sizeOf(s) })
end
-- o corpo escurece com o contorno vermelho
local function shade(model: Model?, time: number, fill: number)
	if not model then
		return
	end
	local rim = Instance.new("Highlight")
	rim.Name = "ContornoGolpe"
	rim.FillColor, rim.OutlineColor = Color3.new(0, 0, 0), RED
	rim.FillTransparency, rim.OutlineTransparency = fill, 0.35
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Parent = model
	task.delay(time, function()
		rim:Destroy()
	end)
end

--------------------------------------------------------------------------------
-- Z  CORTE DO MATADOR DE DRAGÕES: um corte só, deitado, com o peso do espadão
--------------------------------------------------------------------------------
local FLAT = ANG(0, 0, rad(82)) -- o corte do arquivo é em pé: aqui ele deita
local function corte(s: K.Scene)
	Audio.play("GutsGiro", 0.9, 0.9, hear(s))
	task.wait(s.ability.CastTime)
	if not stands(s) then
		return
	end
	Audio.play("GutsCorte", 1, 1, hear(s))
	play(s, "Corte", 1.05, FLAT)
	K.hit(s, 1, nil, true)
end

--------------------------------------------------------------------------------
-- X  TRÊS CORTES PESADOS: cada um num lado, o último racha o chão
--------------------------------------------------------------------------------
local LEAN = { 66, -72, 90 }
local function cortes(s: K.Scene)
	local began = os.clock()
	for i, b: any in ipairs((s.ability :: any).Batidas) do
		task.wait(math.max(0, b.Em - (os.clock() - began)))
		if not stands(s) then
			return
		end
		Audio.play(if i == 3 then "GutsCorte" else "GutsGiro", 0.9, 1.1 - i * 0.08, hear(s))
		play(s, "Corte", 0.75 + i * 0.12, ANG(0, 0, rad(LEAN[i] or 0)))
		if i == 3 then
			play(s, "Chao", 0.8)
		end
		K.hit(s, 0.5 + i * 0.2, nil, true)
	end
end

--------------------------------------------------------------------------------
-- C  CANHÃO DO BRAÇO: o braço de ferro abre e dispara uma bala que explode longe
--------------------------------------------------------------------------------
local function canhao(s: K.Scene)
	local arm = limb(s.model, "Left Arm")
	if arm then -- a boca do canhão na ponta do braço
		local tube = kit.solid(Enum.PartType.Cylinder, Enum.Material.Metal, IRON, V(1.5, 0.78, 0.78), arm.CFrame, s.ability.CastTime + 0.7)
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = arm, tube, CF(0, -1.25, 0) * ANG(0, 0, rad(90))
		w.Parent = tube
		tube.Anchored = false
	end
	task.wait(s.ability.CastTime)
	if not stands(s) then
		return
	end
	local list: { any } = (s.ability :: any).Batidas
	local far, fly = list[2].Frente, list[2].Em - s.ability.CastTime
	local here = body(s)
	local mouth = (here * CF(-0.9, 0.6, -2.6)).Position
	local goal = (here * CF(0, -0.6, -far)).Position
	Audio.play("GutsCanhao", 1, 1, hear(s))
	kit.sparks(mouth, Color3.fromRGB(255, 190, 90), 22, 60)
	kit.dust(mouth, 2.4, Color3.fromRGB(120, 112, 104))
	kit.dust(here.Position + kit.GROUND, 3, kit.soil(here.Position).color)
	K.hit(s, 0.9, nil, true)
	local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Metal, IRON, V(1.1, 1.1, 1.1), CF(mouth), fly + 0.1)
	K.Formas.animate(fly, function(t)
		ball.CFrame = CF(mouth:Lerp(goal, t))
	end)
	play(s, "Pancada", 0.6, nil, far - 6.5 * 0.6 * sizeOf(s))
	Audio.play("GutsPancada", 0.9, 1.15, if s.mine then nil else goal)
	K.hit(s, 1.2, goal, true)
end

--------------------------------------------------------------------------------
-- V  QUEDA DO ESPADÃO: o golpe do arquivo, nos tempos dele (salto 0,1 s, corte 0,88 s, chão 0,92 s)
--------------------------------------------------------------------------------
local function queda(s: K.Scene)
	local began = os.clock()
	local function to(t: number): boolean
		task.wait(math.max(0, t - (os.clock() - began)))
		return stands(s)
	end
	if not to(0.1) then
		return
	end
	Audio.play("GutsSalto", 0.9, 1, hear(s))
	play(s, "Salto")
	shade(s.model, 0.35, 0.15)
	if s.mine then
		s.mine.shake(0.8, 0.3)
		s.mine.punch(-10, 0.7)
	end
	if not to(0.883) then
		return
	end
	Audio.play("GutsCorte", 1, 0.9, hear(s))
	play(s, "Corte")
	play(s, "Chao")
	if not to(0.917) then
		return
	end
	Audio.play("GutsPancada", 1, 0.95, hear(s))
	play(s, "Pancada")
	K.hit(s, 1.8, nil, true)
end

--------------------------------------------------------------------------------
-- F  FÚRIA: o chão estoura em volta e o corpo fica com o contorno vermelho enquanto ela dura
--------------------------------------------------------------------------------
local function furia(s: K.Scene)
	Audio.play("GutsFuria", 1, 1, hear(s))
	shade(s.model, s.ability.CastTime + 0.1, 0.45)
	task.wait(s.ability.CastTime)
	if not stands(s) then
		return
	end
	play(s, "Salto", 0.5)
	local gift = (s.ability :: any).Bencao
	shade(s.model, gift.Tempo, 0.82)
	K.hit(s, 1.2, nil, true)
end

VfxGuts.Draw = {} :: { [string]: K.Draw }
VfxGuts.Poses = {} :: { [string]: any }
local P = PosePoderes.P
local STAND = P(22, 20, V(-6, -24, 0), V(2, 20, 0), V(18, 10, 24), 30, V(-14, 0, -20), 30)
local ARM = { Keys = { -- mira com o braço esquerdo e leva o coice
	{ 0.6, P(24, 20, V(-4, 24, 0), V(2, -20, 0), V(-20, 0, 26), 30, V(62, 0, -8), 66) },
	{ 1, P(34, 30, V(-10, 32, 0), V(4, -30, 0), V(-34, 0, 30), 36, V(92, -4, 0), 0), true },
	{ 1.16, P(38, 26, V(10, 22, 0), V(-6, -20, 0), V(-30, 0, 34), 40, V(122, -4, 0), 10) },
	{ 1.7, STAND } }, Legs = true, Shake = 0.8 }
local ROAR = { Keys = { -- encolhe e abre o peito num grito
	{ 0.62, P(48, 44, V(-38, 0, 0), V(-24, 0, 0), V(40, 0, -10), 84, V(40, 0, 10), 84) },
	{ 1, P(26, 22, V(16, 0, 0), V(26, 0, 0), V(-24, 0, 46), 30, V(-24, 0, -46), 30), true },
	{ 1.5, P(28, 24, V(12, 0, 0), V(22, 0, 0), V(-20, 0, 42), 34, V(-20, 0, -42), 34) },
	{ 2, STAND } }, Legs = true, Shake = 1 }
for slot, one in pairs({ Z = corte, X = cortes, C = canhao, V = queda, F = furia } :: { [string]: K.Draw }) do
	for _, stage in ipairs({ "Base", "Alta" }) do
		local id = "Berserque" .. stage .. slot
		VfxGuts.Draw[id] = one
		VfxGuts.Poses[id] = if slot == "C" then ARM elseif slot == "F" then ROAR else nil
	end
end

-- O CAPACETE do arquivo em volta da cabeça. Devolve as duas metades já presas ({ Cima, Baixo }); quem anima mexe no C0 da solda
export type Metade = { weld: Weld, home: CFrame }
function VfxGuts.helm(char: Model): (Model?, { [string]: Metade })
	local halves: { [string]: Metade } = {}
	local head = limb(char, "Head")
	local shelf = head and Modelos.find("GutsCorpo", 2)
	local mold = shelf and shelf:FindFirstChild("Elmo")
	if not head or not mold then
		return nil, halves
	end
	local old = char:FindFirstChild("ElmoBerserker")
	if old then
		old:Destroy()
	end
	local helm = mold:Clone() :: Model
	helm.Name = "ElmoBerserker"
	for _, part in ipairs(helm:GetChildren()) do
		if part:IsA("BasePart") then
			local home = part.CFrame
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = head, part, home
			w.Parent = part
			part.CFrame = head.CFrame * home
			part.Anchored = false
			halves[part.Name] = { weld = w, home = home }
		end
	end
	helm.Parent = char
	return helm, halves
end

function VfxGuts.preload()
	for _, name in ipairs({ "Salto", "Corte", "Chao", "Pancada" }) do
		VfxArquivo.preload("Guts" .. name, Dados[name])
	end
	VfxArquivo.preload("GutsCorpo")
end

return VfxGuts
