--!strict
-- CenaGuts (ModuleScript) — ReplicatedStorage > Modules > CenaGuts
-- A CENA DO DESPERTAR DO GUTS, a do arquivo "guts place" do dono do jogo: o corpo (AnimationSystem > GutsCenaPack), a câmera e as duas metades do capacete da armadura, quadro a quadro
-- (GutsDados.Cena, 60 por segundo). O capacete fica na cabeça até o Despertar acabar. O arquivo não tem som nem efeito: os sons são públicos da loja e não há título na tela.
-- Todos em volta veem o corpo; a câmera é só de quem despertou. Só desenho: a proteção e o corpo parado são do servidor.

local Arquivo = require(script.Parent:WaitForChild("CenaArquivo"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("GutsDados"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxGuts = require(script.Parent:WaitForChild("VfxGuts"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local V = K.V

local CenaGuts = {}
local Cena = Dados.Cena
CenaGuts.Time = Cena.dura
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }
function CenaGuts.shots(body: CFrame): { any }
	return Arquivo.shots(Cena, body)
end

local SHUT = 0.75 -- segundo em que o capacete encosta na cabeça
local SOUNDS: { { any } } = { { 0, "GutsFuria", 0.6, 0.7 }, { SHUT - 0.12, "GutsElmo", 1, 1 }, { Cena.corta[1], "GutsGiro", 0.8, 0.8 }, { Cena.corta[3], "GutsFuria", 1, 0.85 } }

-- o cabelo da roupa atravessaria o ferro: some enquanto o capacete está fechado. Devolve a função que desfaz
local function bald(char: Model): () -> ()
	local gone: { [BasePart]: number } = {}
	local suit = char:FindFirstChild("Traje")
	for _, d in ipairs(if suit then suit:GetDescendants() else {}) do
		if d:IsA("BasePart") and (string.find(d.Name, "Cabelo") or (d.Parent and string.find(d.Parent.Name, "Cabelo"))) then
			gone[d] = d.Transparency
			d.Transparency = 1
		end
	end
	return function()
		for part, was in pairs(gone) do
			part.Transparency = was
		end
	end
end

-- `who` = jogador; `char` = corpo dele; `mine` só para quem despertou
function CenaGuts.play(who: Player, char: Model, mine: Lens?)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local base = K.aim(root.Position, root.CFrame.LookVector * V(1, 0, 1))
	local function alive(): boolean
		return char.Parent ~= nil and root.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true and who:GetAttribute("EquippedPower") == "Berserque"
	end
	local restore = if mine then Arquivo.clear(base.Position) else nil
	char:SetAttribute("EmCena", true) -- a aura e o contorno do Despertar esperam a cena acabar
	HeroMoves.clip(char, "GutsCena", nil, true, PRIORITY.Habilidade)
	local helm, halves = VfxGuts.helm(char)
	for _, s in ipairs(SOUNDS) do
		task.delay(s[1], function()
			if alive() then
				Audio.play(s[2], s[3], s[4], if mine then nil else base.Position)
			end
		end)
	end
	if mine then
		task.delay(SHUT, function()
			if alive() then
				mine.shake(0.9, 0.3)
			end
		end)
	end
	task.spawn(function()
		local started = os.clock()
		local hair: (() -> ())? = nil
		while alive() do
			local t = os.clock() - started
			for name, half in pairs(halves) do
				half.weld.C0 = Arquivo.track(Cena[name], t) * half.home
			end
			if not hair and t >= SHUT then
				hair = bald(char)
			end
			if t >= Cena.dura then
				break
			end
			task.wait()
		end
		if restore then
			restore()
		end
		if char.Parent then
			char:SetAttribute("EmCena", nil)
			HeroMoves.stop(char, "GutsCena")
		end
		while alive() do -- o capacete fica até o fim do Despertar
			task.wait(0.25)
		end
		if helm then
			helm:Destroy()
		end
		if hair then
			hair()
		end
	end)
end

return CenaGuts
