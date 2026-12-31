--!strict
-- CenaIchigoFinal (ModuleScript) — ReplicatedStorage > Modules > CenaIchigoFinal
-- O ATAQUE DA BANKAI (tecla G do Ichigo, GameConfig.GetsugaFinal): a cena do arquivo "osichigo" do dono do jogo. O corpo e a espada (AnimationSystem > IchigoFinalPack) e a câmera
-- (IchigoFinalDados, 60 quadros por segundo) são os do arquivo. Ele não tem efeito nem som: a energia e a onda são as do Getsuga do arquivo do Ichigo (Modelos > IchigoCarga e
-- IchigoGetsuga). O texto do arquivo não aparece. Todos em volta veem o corpo; a câmera é só de quem usou. Só desenho: dano, proteção e corpo parado são do servidor (ArtesGuerra).

local Arquivo = require(script.Parent:WaitForChild("CenaArquivo"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Cena = require(script.Parent:WaitForChild("IchigoFinalDados")).Cena
local Dados = require(script.Parent:WaitForChild("IchigoDados"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxArquivo = require(script.Parent:WaitForChild("VfxArquivo"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local kit = K.kit

local CenaIchigoFinal = {}
local tech = GameConfig.GetsugaFinal
CenaIchigoFinal.Time = Cena.dura
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }

-- segundos do arquivo em que a lâmina corta o ar antes do golpe
local SWINGS = { { 3.2, 0.35 }, { 5.35, 0.45 } }
local GATHER = { 7.54, 8.7, 9.71, 10.7 } -- a energia se junta na lâmina
local VOICE = 0.98 -- o som do Getsuga leva isto até o corte

function CenaIchigoFinal.shots(body: CFrame): { any }
	return Arquivo.shots(Cena, body)
end

-- `who` = jogador; `char` = corpo; `dir` = para onde o golpe vai; `mine` só para quem usou; `cine` = a câmera do arquivo
function CenaIchigoFinal.play(who: any, char: Model?, pos: Vector3, dir: Vector3, mine: Lens?, cine: boolean?)
	local base = K.aim(pos, dir)
	if not (mine or kit.visible(pos)) then
		return
	end
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local function alive(): boolean
		return not char or (char.Parent ~= nil and root ~= nil and root.Parent ~= nil and (typeof(who) ~= "Instance" or who:GetAttribute("EquippedPower") == "Umbral"))
	end
	local restore = if mine and cine then Arquivo.clear(base.Position) else nil
	if mine and cine then
		CameraCine.play(CenaIchigoFinal.shots(base), Cena.dura)
	end
	if char then
		char:SetAttribute("EmCena", true)
		HeroMoves.clip(char, "IchigoFinal", nil, true, PRIORITY.Habilidade)
	end
	local function at(time: number, act: () -> ())
		task.delay(time, function()
			if alive() then
				act()
			end
		end)
	end
	local function hear(name: string, volume: number, pitch: number)
		Audio.play(name, volume, pitch, if mine then nil else base.Position)
	end
	for _, s in ipairs(SWINGS) do
		at(s[1], function()
			Espada.swing(char, s[2])
			hear("Lamina", 0.6, 0.85)
		end)
	end
	-- o meio da lâmina, quadro a quadro
	local function blade(): CFrame?
		local hand, from, to = Espada.blade(char)
		if hand and hand.Parent then
			return K.aim((hand.CFrame * from):Lerp(hand.CFrame * to, 0.6).Position, dir)
		end
		return if char then nil else base
	end
	for i, t in ipairs(GATHER) do
		at(t, function()
			VfxArquivo.play("IchigoCarga", Dados.Carga, blade, { follow = true, size = 0.5 + i * 0.1 })
			VfxArquivo.streaks("IchigoCarga", Dados.Carga.riscos, blade)
			kit.dust(base.Position + kit.GROUND, 2 + i * 0.6, kit.soil(base.Position).color)
			hear("Energia", 0.35 + i * 0.08, 0.7 + i * 0.06)
			if mine then
				mine.shake(0.15 + i * 0.12, 1)
			end
		end)
	end
	at(tech.Charge - VOICE, function()
		hear("IchigoGetsuga", 1, 1)
	end)
	at(tech.Charge - 0.12, function()
		Espada.swing(char, 0.35)
	end)
	at(tech.Charge, function()
		local wide = tech.Radius / 3.5 -- a onda do arquivo tem 7 studs de largura
		VfxArquivo.play("IchigoGetsuga", Dados.Getsuga, function()
			return base
		end, { size = math.min(wide, 2.6) })
		if mine then
			mine.shake(1.6, 0.6)
			mine.flash(Color3.fromRGB(255, 120, 120), 0.3)
		end
		for i = 1, K.many(5) do -- o chão se abre atrás da onda
			task.delay(i * 16 / tech.Speed, function()
				local spot = base.Position + dir * (i * 16)
				ImpactoSolo.play({ Position = K.Formas.floor(spot, base.Position.Y - 3), Radius = tech.Radius * 0.8, Intensity = 0.8, Duration = 3, Glow = Color3.fromRGB(239, 18, 45) })
			end)
		end
	end)
	task.spawn(function()
		local began = os.clock()
		while alive() and os.clock() - began < Cena.dura do
			task.wait(0.05)
		end
		if restore then
			restore()
		end
		if char and char.Parent then
			char:SetAttribute("EmCena", nil)
			HeroMoves.stop(char, "IchigoFinal")
		end
	end)
end

return CenaIchigoFinal
