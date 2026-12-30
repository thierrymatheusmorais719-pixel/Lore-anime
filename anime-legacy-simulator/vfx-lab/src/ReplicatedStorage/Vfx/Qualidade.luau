--!strict
-- Qualidade (ModuleScript) — ReplicatedStorage > Vfx > Qualidade
-- Três níveis. O automático baixa sozinho quando o aparelho não aguenta e nunca fica subindo e descendo sem parar.

local UserInputService = game:GetService("UserInputService")

export type Nivel = { Nome: string, Particulas: number, Luzes: number, Ramos: number, Detritos: number, Efeitos: number }

local Qualidade = {}

Qualidade.Niveis = {
	-- Particulas/Detritos: multiplicam a quantidade. Luzes: máximo POR EFEITO. Ramos: galhos dos raios. Efeitos: máximo ao mesmo tempo
	Baixa = { Nome = "Baixa", Particulas = 0.35, Luzes = 0, Ramos = 0, Detritos = 0.4, Efeitos = 8 },
	Media = { Nome = "Media", Particulas = 0.65, Luzes = 1, Ramos = 1, Detritos = 0.7, Efeitos = 14 },
	Alta = { Nome = "Alta", Particulas = 1, Luzes = 2, Ramos = 2, Detritos = 1, Efeitos = 24 },
} :: { [string]: Nivel }

local ORDEM = { "Baixa", "Media", "Alta" }
local atual = "Alta"
local automatico = true
local lento, espera = 0, 0

function Qualidade.inicia()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		atual = "Media" -- celular e tablet começam no meio
	end
end

function Qualidade.nivel(): Nivel
	return Qualidade.Niveis[atual]
end

function Qualidade.escolhe(nome: string) -- "Auto", "Baixa", "Media" ou "Alta"
	automatico = nome == "Auto"
	if Qualidade.Niveis[nome] then
		atual = nome
	end
end

function Qualidade.modo(): string
	return if automatico then "Auto (" .. atual .. ")" else atual
end

-- Chamado a cada quadro com o tempo real do quadro. Abaixo de 40 FPS por 2 s desce um nível (só desce: subir sozinho causaria vaivém).
function Qualidade.mede(dt: number)
	if not automatico then
		return
	end
	espera = math.max(0, espera - dt)
	lento = if dt > 1 / 40 then lento + dt else math.max(0, lento - dt * 2)
	if lento > 2 and espera == 0 then
		local i = table.find(ORDEM, atual) or 3
		if i > 1 then
			atual = ORDEM[i - 1]
		end
		lento, espera = 0, 5
	end
end

return Qualidade
