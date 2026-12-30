--!strict
-- Relogio (ModuleScript) — ReplicatedStorage > Vfx > Relogio. Só no CLIENTE.
-- UMA conexão de quadro para todos os efeitos. Liga quando o primeiro efeito entra e desliga quando o último sai.
-- Também junta os movimentos de peças do quadro num único BulkMoveTo.

local RunService = game:GetService("RunService")

local Relogio = {}

type Passo = (dt: number) -> ()
local passos: { [number]: Passo } = {}
local quebras: { [number]: () -> () } = {}
local quantos, proximo = 0, 0
local conexao: RBXScriptConnection? = nil
local pecas: { BasePart }, lugares: { CFrame } = {}, {}
local saiu = false -- algum efeito acabou neste quadro: as peças dele ainda podem estar na lista de mover

local function quadro(dt: number)
	dt = math.min(dt, 0.1) -- uma engasgada não pode fazer o efeito pular uma fase inteira
	for id, passo in pairs(table.clone(passos)) do
		if passos[id] then
			local ok, erro = xpcall(passo, debug.traceback, dt)
			if not ok then
				warn("[Vfx] erro no quadro: " .. tostring(erro))
				local quebrou = quebras[id]
				Relogio.solta(id) -- um efeito quebrado sai da fila em vez de errar 60 vezes por segundo
				if quebrou then
					quebrou() -- e leva embora o que já tinha criado
				end
			end
		end
	end
	if saiu then
		saiu = false
		for i = #pecas, 1, -1 do
			if pecas[i].Parent == nil then
				table.remove(pecas, i)
				table.remove(lugares, i)
			end
		end
	end
	if #pecas > 0 then
		workspace:BulkMoveTo(pecas, lugares, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(pecas)
		table.clear(lugares)
	end
end

-- Registra uma função por quadro. Devolve o número dela (para `solta`).
function Relogio.liga(passo: Passo, quebrou: (() -> ())?): number
	proximo += 1
	passos[proximo] = passo
	if quebrou then
		quebras[proximo] = quebrou
	end
	quantos += 1
	if not conexao then
		conexao = RunService.PreRender:Connect(quadro) -- PreRender: a peça segue o personagem sem ficar um quadro atrasada
	end
	return proximo
end

function Relogio.solta(id: number)
	if passos[id] then
		passos[id], quebras[id] = nil, nil
		quantos -= 1
		saiu = true
		if quantos == 0 and conexao then
			conexao:Disconnect()
			conexao = nil
		end
	end
end

-- Pede para mover uma peça ancorada no fim deste quadro.
function Relogio.move(peca: BasePart, lugar: CFrame)
	table.insert(pecas, peca)
	table.insert(lugares, lugar)
end

function Relogio.ativos(): (number, boolean)
	return quantos, conexao ~= nil
end

return Relogio
