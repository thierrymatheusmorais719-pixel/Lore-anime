--!strict
-- CenaAizen (ModuleScript) — ReplicatedStorage > Modules > CenaAizen
-- A CENA DO DESPERTAR DO AIZEN, a do arquivo do dono do jogo (7,45 s): ele tira os óculos, sobe na coluna de luz, a tela escurece, os óculos viram pó na mão e ele reaparece debaixo das estrelas
-- com a Hogyoku. Corpo no AizenCenaPack; câmera e óculos quadro a quadro no AizenDados; luz, folhas, estrelas, cacos e Hogyoku em Modelos > Aizen. Os óculos são os da roupa da loja.
-- As falas e a roupa do boneco do arquivo não entram, e não há texto na tela. Todos em volta veem o corpo; câmera, céu e escuro são só de quem despertou. Só desenho.

local Arquivo = require(script.Parent:WaitForChild("CenaArquivo"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("AizenDados"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxPecas = require(script.Parent:WaitForChild("VfxPecas"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local kit, V, CF, ANG = K.kit, K.V, K.CF, K.ANG

local CenaAizen = {}
local Cena = Dados.Cena
CenaAizen.Time = Cena.dura
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }
function CenaAizen.shots(body: CFrame): { any }
	return Arquivo.shots(Cena, body)
end

local F = 1 / 60
-- no quadro do arquivo: { quadro, valor }
local LIGHT = { { 0, -430.8 }, { 98, -62.15 }, { 108, -24 }, { 190, 1.34 } } -- altura da coluna de luz em volta do corpo
local SPARKS = { { 0, -385.8 }, { 98, 7.8 }, { 108, 16.6 }, { 184, 16.6 } }
local DARK = { { 0, 0 }, { 2, 0 }, { 20, 1 }, { 179, 1 }, { 190, 0 }, { 200, 0 }, { 205, 1 } } -- transparência do escuro
local CUT = 198 -- quadro em que o corpo troca e as estrelas aparecem
local SOUNDS: { { any } } = { { 0, "AizenLuz", 0.5, 0.7 }, { 96, "AizenSobe", 0.9, 1 }, { 186, "AizenEscuro", 0.8, 0.8 }, { 217, "AizenVidro", 0.9, 1 }, { 270, "AizenEstrelas", 0.9, 1 } }

local function value(list: { { number } }, frame: number): number
	for i = #list, 1, -1 do
		if frame >= list[i][1] then
			local a, b = list[i], list[i + 1]
			return if b then a[2] + (b[2] - a[2]) * (frame - a[1]) / (b[1] - a[1]) else a[2]
		end
	end
	return list[1][2]
end
-- os óculos da roupa: a peça vestida some e uma cópia presa na cabeça faz o caminho do arquivo
local function glasses(char: Model): (BasePart?, Weld?, CFrame?, (() -> ())?)
	local suit = char:FindFirstChild("Traje")
	local head = char:FindFirstChild("Head")
	if not suit or not head or not head:IsA("BasePart") then
		return nil
	end
	for _, d in ipairs(suit:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Oculos" or (d.Parent and d.Parent.Name == "Oculos")) and d.Transparency < 1 then
			local copy, was = d:Clone(), d.Transparency
			for _, x in ipairs(copy:GetDescendants()) do
				if x:IsA("JointInstance") or x:IsA("WeldConstraint") then
					x:Destroy()
				end
			end
			local home = head.CFrame:ToObjectSpace(d.CFrame)
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = head, copy, home
			w.Parent = copy
			copy.Name, copy.Anchored, copy.CanCollide = "OculosDaCena", false, false
			copy.Parent = char
			d.Transparency = 1
			return copy, w, home, function()
				d.Transparency = was
			end
		end
	end
	return nil
end
local function curtain(): (Frame?, ScreenGui?)
	local player = game:GetService("Players").LocalPlayer
	local gui = player and player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil
	end
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.IgnoreGuiInset, screen.ResetOnSpawn, screen.DisplayOrder = "EscuroDoAizen", true, false, 60
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
	f.Parent = screen
	screen.Parent = gui
	return f, screen
end

-- `who` = jogador; `char` = corpo dele; `mine` só para quem despertou
function CenaAizen.play(who: Player, char: Model, mine: Lens?)
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso, hand = char:FindFirstChild("Torso"), char:FindFirstChild("Right Arm")
	if not root or not root:IsA("BasePart") then
		return
	end
	local base = K.aim(root.Position, root.CFrame.LookVector * V(1, 0, 1))
	local function alive(): boolean
		return char.Parent ~= nil and root.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true and who:GetAttribute("EquippedPower") == "Hipnose"
	end
	local restore = if mine then Arquivo.clear(base.Position) else nil
	local black, screen
	if mine then
		black, screen = curtain()
	end
	char:SetAttribute("EmCena", true)
	Espada.veil(char, CenaAizen.Time) -- a mão está com os óculos
	HeroMoves.clip(char, "AizenCena", nil, true, PRIORITY.Habilidade)
	local pair, weld, home, wear = glasses(char)
	for _, s in ipairs(SOUNDS) do
		task.delay(s[1] * F, function()
			if alive() then
				Audio.play(s[2], s[3], s[4], if mine then nil else base.Position)
			end
		end)
	end
	local all: { VfxPecas.Peca } = {}
	local function piece(name: string, cf: CFrame): VfxPecas.Peca?
		local one = VfxPecas.new("Aizen", name, cf, CenaAizen.Time + 0.5)
		if one then
			table.insert(all, one)
		end
		return one
	end
	-- a pedra em que ele sobe e as pedras que giram em volta (no arquivo são uniões, que não saem de lá: estas são deste jogo)
	local rocks: { { part: Part, turn: number, far: number, low: number } } = {}
	for i = 1, K.many(16) do
		local size = 0.8 + (i * 0.618 % 1) * 2.2
		local p = kit.solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(104, 100, 108), V(size, size * 0.8, size * 0.9), CF(0, -500, 0), CenaAizen.Time + 0.2)
		table.insert(rocks, { part = p, turn = i * 2.399, far = 6 + (i * 0.381 % 1) * 4, low = (i * 0.27 % 1) * 4 })
	end
	task.spawn(function()
		local started = os.clock()
		local column, sparks, leaves, lens, stars, shards, stone
		local flared = false
		leaves = if mine then piece("Folhas", base) else nil
		lens = if mine then piece("Lente", base) else nil
		VfxPecas.on(leaves, true)
		for _, b in ipairs(if lens then lens.beams else {}) do
			b.Enabled = true
		end
		local eye = workspace.CurrentCamera
		while alive() do
			local t = os.clock() - started
			local q = t / F
			if t >= Cena.dura then
				break
			end
			if black then
				black.BackgroundTransparency = value(DARK, q)
			end
			if weld and home and pair then
				weld.C0 = Arquivo.track(Cena.Oculos, t) * home
				if q >= 197 then -- viram pó
					pair.Transparency = 1
				end
			end
			if eye then -- folhas e reflexos presos na lente, como no arquivo
				for _, one in ipairs({ leaves, lens }) do
					if one and not one.gone then
						one.part.CFrame = eye.CFrame * (if one == leaves then ANG(0, -math.pi / 2, 0) else CFrame.identity)
					end
				end
			end
			if lens and q >= 105 and not flared then -- o reflexo dourado na lente
				flared = true
				VfxPecas.on(lens, true)
			end
			if leaves and q > 180 then
				VfxPecas.drop(leaves)
				VfxPecas.drop(lens)
				leaves, lens = nil, nil
			end
			if q >= 96 and q < 191 then -- a coluna de luz sobe
				if not column then
					column, sparks = piece("Luz", base * CF(0, LIGHT[2][2], 0)), piece("Fagulhas", base * CF(0, SPARKS[2][2], 0))
					VfxPecas.on(sparks, true)
					for _, b in ipairs(if column then column.beams else {}) do
						b.Enabled = true
					end
				end
				if column then
					column.part.CFrame = base * CF(0, value(LIGHT, q), 0)
				end
				if sparks then
					sparks.part.CFrame = base * CF(0, value(SPARKS, q), 0)
				end
			elseif column and q >= 191 then
				VfxPecas.drop(column)
				VfxPecas.drop(sparks)
				column, sparks = nil, nil
			end
			if q >= CUT and not stars then
				stars = if mine then piece("Estrelas", base * CF(-0.88, 65.24, -0.88, -1, 0, 0, 0, 0, 1, 0, 1, 0)) else nil
				VfxPecas.on(stars, true)
				stone = piece("Hogyoku", base)
				if stone then
					for _, p in ipairs(stone.part:GetChildren()) do
						if p:IsA("BasePart") then
							p.LocalTransparencyModifier = 1
						end
					end
					stone.part.LocalTransparencyModifier = 1
				end
				stars = stars or ({} :: any)
			end
			if q >= 217 and not shards and hand and hand:IsA("BasePart") then -- os óculos quebram na mão
				shards = piece("Cacos", hand.CFrame) or ({} :: any)
				if (shards :: any).part then
					VfxPecas.weld(shards, hand, CFrame.identity)
					VfxPecas.emit(shards)
				end
			end
			if stone and hand and hand:IsA("BasePart") then
				stone.part.CFrame = hand.CFrame * CF(0, -1.37, 0)
				if q >= 226 then
					stone.part.LocalTransparencyModifier = 0
					for _, p in ipairs(stone.part:GetChildren()) do
						if p:IsA("BasePart") then
							p.LocalTransparencyModifier = 0
						end
					end
				end
			end
			if stars and (stars :: any).beams then -- o risco de luz no céu acende devagar
				local show = math.clamp((q - 269) / 67, 0, 1)
				for _, b in ipairs((stars :: any).beams) do
					b.Enabled = show > 0
					b.Transparency = NumberSequence.new(1 - show)
				end
			end
			local feet = if torso and torso:IsA("BasePart") then torso.Position else base.Position
			for i, r in ipairs(rocks) do
				if i <= 5 then
					r.part.CFrame = CF(feet + K.polar(i * 1.257, 1.4, -4.6 - r.low * 0.2)) * ANG(i, i * 2, 0)
				else
					local up = math.min(q, 213) / 213
					r.part.CFrame = base * CF(K.polar(r.turn + up * math.pi * 2, r.far, -5 + up * 13 - r.low)) * ANG(r.turn + up * 3, r.turn, up * 2)
				end
			end
			task.wait()
		end
		for _, one in ipairs(all) do
			VfxPecas.drop(one)
		end
		for _, r in ipairs(rocks) do
			r.part:Destroy()
		end
		if pair then
			pair:Destroy()
		end
		if wear then
			wear()
		end
		if screen then
			screen:Destroy()
		end
		if restore then
			restore()
		end
		if char.Parent then
			char:SetAttribute("EmCena", nil)
			HeroMoves.stop(char, "AizenCena")
		end
	end)
end

return CenaAizen
