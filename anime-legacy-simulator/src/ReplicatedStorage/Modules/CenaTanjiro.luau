--!strict
-- CenaTanjiro (ModuleScript) — ReplicatedStorage > Modules > CenaTanjiro
-- A CENA DO DESPERTAR DO TANJIRO, a do arquivo do dono do jogo (3,85 s): ele respira de olhos fechados no escuro, os olhos se abrem vermelhos com a marca na testa, a aura sobe do chão e ele
-- solta o corte de fogo. Corpo no TanjiroCenaPack; câmera, lugares e desenhos do corte no TanjiroDados; peças em Modelos > Tanjiro. Não há texto na tela.
-- O rosto com a marca fica até o Despertar acabar. Todos em volta veem o corpo e o fogo; câmera, fundo preto e cores da tela são só de quem despertou. Só desenho.

local Lighting = game:GetService("Lighting")
local Arquivo = require(script.Parent:WaitForChild("CenaArquivo"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("TanjiroDados"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local NadoConfig = require(script.Parent:WaitForChild("NadoConfig"))
local VfxPecas = require(script.Parent:WaitForChild("VfxPecas"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local V, ANG = K.V, K.ANG

local CenaTanjiro = {}
local Cena, Lugar = Dados.Cena, Dados.Lugar
CenaTanjiro.Time = Cena.dura
CenaTanjiro.Set = "Tanjiro" -- nome das peças em Modelos
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }
function CenaTanjiro.shots(body: CFrame): { any }
	return Arquivo.shots(Cena, body)
end

local F = 1 / 60
local FACE = 1.06 -- o rosto do arquivo cobre a cabeça do jogador (e o olho 2D dele) sem mexer nela
-- no quadro do arquivo: { quadro, valor }
local OPEN = 64 -- os olhos abrem, a marca aparece e o fundo preto some
local AURA = { 62, 110 }
local CUT = 123
local GLOW = 34 -- o brilho dos olhos
local BREATH = { { 0, 1 }, { 15, 1 }, { 58, 0.7 }, { 63, 1 } } -- transparência do ar que sai do nariz
local EDGE = { { 0, 0 }, { 76, 1 }, { 96, 1 }, { 117, 0.5 }, { 130, 1 } } -- transparência da borda escura
local COVER = { { 0, 0 }, { 20, 1 } } -- a tela começa preta
local CONTRAST = { { 0, 0 }, { 59, 0 }, { 68, 10 }, { 111, 0 } }
local TINT: { { number } } = { { 63, 0.8, 0.8, 0.8 }, { 68, 0.6118, 0, 0 }, { 73, 1, 1, 1 }, { 117, 1, 1, 1 }, { 125, 0.9451, 0.2285, 0.0297 }, { 132, 0.9451, 0.9451, 0.9451 } }
local SOUNDS: { { any } } = { { 0, "TanjiroRespira", 0.9, 1 }, { 60, "TanjiroMarca", 1, 1 }, { CUT - 4, "TanjiroCorte", 1, 1 }, { CUT, "TanjiroFogo", 1, 1 } }

local function mix(list: { { number } }, at: number, slot: number?): number -- valor da curva no ponto `at`
	local s = slot or 2
	if at <= list[1][1] then
		return list[1][s]
	end
	for i = 1, #list - 1 do
		local a, b = list[i], list[i + 1]
		if at < b[1] then
			return a[s] + (b[s] - a[s]) * (at - a[1]) / math.max(1e-4, b[1] - a[1])
		end
	end
	return list[#list][s]
end
CenaTanjiro.mix = mix

-- a tela de quem despertou: escuro do começo, borda e as cores do arquivo
type Tela = { gui: ScreenGui?, cover: Frame?, edge: ImageLabel?, grade: ColorCorrectionEffect }
local function view(): Tela
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name, grade.Enabled, grade.Parent = "CorDoTanjiro", false, Lighting
	local player = game:GetService("Players").LocalPlayer
	local gui = player and player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return { grade = grade }
	end
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.IgnoreGuiInset, screen.ResetOnSpawn, screen.DisplayOrder = "TelaDoTanjiro", true, false, 60
	local cover = Instance.new("Frame")
	cover.Size, cover.BackgroundColor3, cover.BorderSizePixel, cover.ZIndex = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0, 2
	cover.Parent = screen
	local edge = Instance.new("ImageLabel")
	edge.Size, edge.BackgroundTransparency, edge.Image, edge.ImageColor3 = UDim2.fromScale(1, 1), 1, NadoConfig.Vignette, Color3.new(0, 0, 0)
	edge.Parent = screen
	screen.Parent = gui
	return { gui = screen, cover = cover, edge = edge, grade = grade }
end
local function paint(s: Tela, q: number)
	if s.cover then
		s.cover.BackgroundTransparency = mix(COVER, q)
	end
	if s.edge then
		s.edge.ImageTransparency = mix(EDGE, q)
	end
	s.grade.Enabled = q >= 59
	s.grade.Contrast = mix(CONTRAST, q)
	s.grade.TintColor = Color3.new(mix(TINT, q, 2), mix(TINT, q, 3), mix(TINT, q, 4))
end

-- põe um rosto do arquivo na cabeça
local function face(char: Model, name: string, life: number): VfxPecas.Peca?
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local one = VfxPecas.new(CenaTanjiro.Set, name, head.CFrame * Lugar[name], life, FACE)
	VfxPecas.weld(one, head, Lugar[name])
	return one
end

-- O CORTE DE FOGO: a explosão de partículas, duas malhas com os desenhos em fila e a faixa que gira. `at` = o corpo, com a frente em -Z
function CenaTanjiro.slash(at: CFrame)
	local boom = VfxPecas.new(CenaTanjiro.Set, "Explosao", at * Lugar.Explosao, 3)
	VfxPecas.emit(boom)
	VfxPecas.shine(boom, 1)
	local list: { { one: VfxPecas.Peca, image: Decal, d: any } } = {}
	for _, d in ipairs(Dados.Cortes) do
		local one = VfxPecas.new(CenaTanjiro.Set, d.peca, at * Lugar[d.peca], d.dura + 0.4)
		local image = one and one.part:FindFirstChildOfClass("Decal")
		if one and image then
			table.insert(list, { one = one, image = image, d = d })
		end
	end
	local band = VfxPecas.new(CenaTanjiro.Set, "Faixa", at * Lugar.Faixa, Dados.Faixa.dura + 0.4)
	local beam = band and band.beams[1]
	if beam then
		beam.Enabled = true
	end
	task.spawn(function()
		local began, turn, before = os.clock(), 0, 0
		local last = Dados.Faixa.dura
		for _, x in ipairs(list) do
			last = math.max(last, x.d.dura)
		end
		while true do
			local t = os.clock() - began
			if t >= last then
				break
			end
			for _, x in ipairs(list) do
				local u = t / x.d.dura
				if u < 1 and not x.one.gone then
					local shine = math.max(0, mix(x.d.brilho, u))
					x.image.Texture = x.d.fila[math.min(#x.d.fila, math.floor(u * #x.d.fila) + 1)]
					x.image.Transparency = mix(x.d.some, u)
					x.image.Color3 = Color3.new(mix(x.d.cor, u, 2) * shine, mix(x.d.cor, u, 3) * shine, mix(x.d.cor, u, 4) * shine)
				else
					VfxPecas.drop(x.one)
				end
			end
			if band and beam and not band.gone then
				local u = t / Dados.Faixa.dura
				if u < 1 then
					turn += mix(Dados.Faixa.gira, t / Dados.Faixa.vida) * (t - before)
					band.part.CFrame = at * Lugar.Faixa * ANG(0, math.rad(turn), 0)
					beam.Texture = Dados.Faixa.fila[math.min(#Dados.Faixa.fila, math.floor(u * #Dados.Faixa.fila) + 1)]
				else
					VfxPecas.drop(band)
				end
			end
			before = t
			task.wait()
		end
		for _, x in ipairs(list) do
			VfxPecas.drop(x.one)
		end
		VfxPecas.drop(band)
	end)
end

-- `who` = jogador; `char` = corpo dele; `mine` só para quem despertou
function CenaTanjiro.play(who: Player, char: Model, mine: Lens?)
	local root, head = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Head")
	if not root or not root:IsA("BasePart") then
		return
	end
	local base = K.aim(root.Position, root.CFrame.LookVector * V(1, 0, 1))
	local function alive(): boolean
		return char.Parent ~= nil and root.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true and who:GetAttribute("EquippedPower") == "Estuario"
	end
	local restore = if mine then Arquivo.clear(base.Position) else nil
	local screen = if mine then view() else nil
	char:SetAttribute("EmCena", true) -- a aura e o contorno do Despertar esperam a cena acabar
	HeroMoves.clip(char, "TanjiroCena", nil, true, PRIORITY.Habilidade)
	for _, s in ipairs(SOUNDS) do
		task.delay(s[1] * F, function()
			if alive() then
				Audio.play(s[2], s[3], s[4], if mine then nil else base.Position)
			end
		end)
	end
	local left = CenaTanjiro.Time + 1
	local shut = face(char, "OlhosFechados", left)
	local wall = if mine then VfxPecas.new(CenaTanjiro.Set, "Fundo", base * Lugar.Fundo, left) else nil
	if wall then -- no arquivo um contorno pinta a peça toda de preto
		wall.part.Color, wall.part.Material = Color3.new(0, 0, 0), Enum.Material.Neon
	end
	local air = VfxPecas.new(CenaTanjiro.Set, "Respira", base * Lugar.Respira, left)
	VfxPecas.weld(air, if head and head:IsA("BasePart") then head else nil, Lugar.Respira)
	task.spawn(function()
		local started = os.clock()
		local open: VfxPecas.Peca? = nil
		local aura: VfxPecas.Peca? = nil
		local floor: VfxPecas.Peca? = nil
		local glowing, lit, quiet, cut = false, false, false, false
		while alive() do
			local t = os.clock() - started
			local q = t / F
			if t >= Cena.dura then
				break
			end
			if screen then
				paint(screen, q)
			end
			if air and not air.gone then
				local see = mix(BREATH, q)
				for _, b in ipairs(air.beams) do
					b.Enabled = see < 0.995
					b.Transparency = NumberSequence.new(see)
				end
				if q >= GLOW and not glowing then
					glowing = true
					VfxPecas.on(air, true)
				end
			end
			if q >= AURA[1] and not lit then
				lit = true
				aura, floor = VfxPecas.new(CenaTanjiro.Set, "Aura", base * Lugar.Aura, left), VfxPecas.new(CenaTanjiro.Set, "Chao", base * Lugar.Chao, left)
				VfxPecas.on(aura, true)
				VfxPecas.on(floor, true)
			end
			if q >= OPEN and not open then
				VfxPecas.drop(shut)
				VfxPecas.drop(wall)
				open = face(char, "OlhosAbertos", 600)
				open = open or ({ gone = true } :: any)
			end
			if q >= AURA[2] and not quiet then
				quiet = true
				VfxPecas.on(aura, false)
				VfxPecas.on(floor, false)
			end
			if q >= CUT and not cut then
				cut = true
				CenaTanjiro.slash(base)
			end
			task.wait()
		end
		for _, one in ipairs({ shut :: any, wall :: any, air :: any }) do
			VfxPecas.drop(one)
		end
		VfxPecas.drop(aura)
		VfxPecas.drop(floor)
		if screen then
			screen.grade:Destroy()
			if screen.gui then
				screen.gui:Destroy()
			end
		end
		if restore then
			restore()
		end
		if char.Parent then
			char:SetAttribute("EmCena", nil)
			HeroMoves.stop(char, "TanjiroCena")
		end
		while alive() do -- a marca fica até o fim do Despertar
			task.wait(0.25)
		end
		if open and not open.gone then
			VfxPecas.drop(open)
		end
	end)
end

return CenaTanjiro
