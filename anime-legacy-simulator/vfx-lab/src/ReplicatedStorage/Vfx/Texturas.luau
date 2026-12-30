--!strict
-- Texturas (ModuleScript) — ReplicatedStorage > Vfx > Texturas
-- `Base` são imagens que já vêm instaladas com o Roblox: funcionam sem enviar nada.
-- `Suas` começa VAZIO: são as imagens de vfx-lab/texturas/*.png. Nada foi enviado ao Roblox por mim. Para usar uma delas:
--   1. Studio > Asset Manager > Import (ou create.roblox.com > Criações > Itens de desenvolvimento > Decalques) e envie o PNG
--   2. copie o número e cole aqui embaixo: Risco = "rbxassetid://NUMERO"
-- Enquanto estiver vazio, o efeito usa a imagem de reserva da `Base` (muda um pouco a aparência, nunca quebra).

local Texturas = {}

local P = "rbxasset://textures/particles/"
Texturas.Base = {
	Brilho = P .. "explosion01_implosion_main.dds", -- bola macia
	Estrela = P .. "sparkles_main.dds", -- brilho de 8 pontas
	Fumaca = P .. "smoke_main.dds",
	Fogo = P .. "fire_main.dds",
	Aro = P .. "explosion01_shockwave_main.dds",
} :: { [string]: string }

Texturas.Suas = {
	Risco = "", -- risco fino e pontudo (faísca, vento)
	Fumacinha = "", -- folha 4x4 de fumaça que se desfaz
	Nevoa = "", -- ruído que emenda nas bordas (feixes)
	Caco = "", -- lasca de vidro
	Confete = "", -- papel picado, folha 2x2
} :: { [string]: string }

local RESERVA = { Risco = "Brilho", Fumacinha = "Fumaca", Nevoa = "Fumaca", Caco = "Estrela", Confete = "Brilho" }
local FOLHA = { Fumacinha = Enum.ParticleFlipbookLayout.Grid4x4, Confete = Enum.ParticleFlipbookLayout.Grid2x2 } :: { [string]: Enum.ParticleFlipbookLayout }

-- Devolve o endereço e a folha de quadros (None quando é imagem parada ou a reserva está em uso).
function Texturas.pega(nome: string): (string, Enum.ParticleFlipbookLayout)
	local sua = Texturas.Suas[nome]
	if sua and sua ~= "" then
		return sua, FOLHA[nome] or Enum.ParticleFlipbookLayout.None
	end
	local base = Texturas.Base[RESERVA[nome] or nome]
	assert(base, "textura desconhecida: " .. nome)
	return base, Enum.ParticleFlipbookLayout.None
end

function Texturas.emReserva(nome: string): boolean
	return RESERVA[nome] ~= nil and Texturas.Suas[nome] == ""
end

return Texturas
