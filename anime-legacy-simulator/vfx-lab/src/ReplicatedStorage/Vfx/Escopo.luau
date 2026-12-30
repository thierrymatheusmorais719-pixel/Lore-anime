--!strict
-- Escopo (ModuleScript) — ReplicatedStorage > Vfx > Escopo
-- A lista de limpeza. Tudo que um efeito cria entra aqui; `limpa()` desfaz tudo uma única vez, do último ao primeiro.
-- Aceita: Instance (Destroy), conexão (Disconnect) e função (é chamada).

local Escopo = {}
Escopo.__index = Escopo

export type Escopo = typeof(setmetatable({} :: { itens: { any }, limpo: boolean }, Escopo))

function Escopo.novo(): Escopo
	return setmetatable({ itens = {}, limpo = false }, Escopo)
end

local function desfaz(item: any)
	if typeof(item) == "Instance" then
		item:Destroy()
	elseif type(item) == "function" then
		item()
	else
		item:Disconnect()
	end
end

-- Guarda e devolve o mesmo item. Se o escopo já acabou, o item é desfeito na hora (nada escapa por chegar atrasado).
function Escopo.guarda<T>(self: Escopo, item: T): T
	if self.limpo then
		desfaz(item)
	else
		table.insert(self.itens, item)
	end
	return item
end

function Escopo.limpa(self: Escopo)
	if self.limpo then
		return
	end
	self.limpo = true
	for i = #self.itens, 1, -1 do
		local ok, erro = pcall(desfaz, self.itens[i])
		if not ok then
			warn("[Vfx] falha ao limpar: " .. tostring(erro)) -- um item com defeito não pode impedir a limpeza dos outros
		end
	end
	table.clear(self.itens)
end

return Escopo
