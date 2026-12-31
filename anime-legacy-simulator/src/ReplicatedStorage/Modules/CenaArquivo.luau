--!strict
-- CenaArquivo (ModuleScript) — ReplicatedStorage > Modules > CenaArquivo
-- O que as CENAS tiradas dos arquivos do dono do jogo têm em comum: a câmera quadro a quadro (8 números por quadro, em milésimos: posição, giro, abertura), os cortes dela e o palco livre
-- na tela de quem assiste. `cena` = a tabela do módulo de dados: { camera, corta (segundos dos cortes), dura }. Quem usa: CenaBankai, CenaGuts e as outras. Só no CLIENTE.

local V, CF = Vector3.new, CFrame.new
local CenaArquivo = {}
local FPS = 60
export type Cena = { camera: { number }, corta: { number }, dura: number }

-- uma fila de 8 números por quadro, no segundo t (sem cortes): lugar e o oitavo número
function CenaArquivo.track(list: { number }, t: number): (CFrame, number)
	local last = #list / 8 - 1
	local f = math.clamp(t * FPS, 0, last)
	local i = math.min(math.floor(f), last - 1)
	local u, a, b = f - i, i * 8, (i + 1) * 8
	local function at(o: number): CFrame
		return CF(list[o + 1] / 1000, list[o + 2] / 1000, list[o + 3] / 1000, list[o + 4] / 1000, list[o + 5] / 1000, list[o + 6] / 1000, list[o + 7] / 1000)
	end
	return at(a):Lerp(at(b), u), (list[a + 8] + (list[b + 8] - list[a + 8]) * u) / 1000
end
-- a câmera no segundo t: não mistura os dois lados de um corte
function CenaArquivo.lens(cena: any, t: number): (CFrame, number)
	for _, cut in ipairs(cena.corta) do
		local edge = math.floor(cut * FPS + 0.5)
		if math.floor(math.max(0, t) * FPS) == edge - 1 then
			return CenaArquivo.track(cena.camera, (edge - 1) / FPS)
		end
	end
	return CenaArquivo.track(cena.camera, t)
end
-- a câmera do arquivo, medida a partir do corpo parado (`body`): lugar, para onde olha, abertura e inclinação a cada quadro
function CenaArquivo.shots(cena: any, body: CFrame): { any }
	local list = {}
	local edges = table.clone(cena.corta)
	table.insert(edges, 1, 0)
	table.insert(edges, cena.dura)
	for i = 1, #edges - 1 do
		local from, to = edges[i], edges[i + 1]
		table.insert(list, { At = from, Eye = V(0, 0, 0), Look = V(0, 0, -1), Cut = true, Move = function(u: number)
			local view, fov = CenaArquivo.lens(cena, math.min(from + (to - from) * u, to - (if i < #edges - 1 then 0.5 / FPS else 0)))
			local cf = body * view
			local far = math.max(3, (body.Position - cf.Position):Dot(cf.LookVector)) -- o alvo fica na altura do corpo: a parede entre os dois é a que importa
			local look = cf.Position + cf.LookVector * far
			local plain = CFrame.lookAt(cf.Position, look)
			local roll = math.deg(math.atan2(-cf.UpVector:Dot(plain.RightVector), cf.UpVector:Dot(plain.UpVector)))
			return cf.Position, look, fov, roll
		end })
	end
	table.insert(list, { At = cena.dura, Eye = V(0, 0, 0), Look = V(0, 0, -1), Cut = true, Move = (list[#list] :: any).Move })
	return list
end

-- o inimigo parado na frente tapava a câmera: some só na tela de quem despertou e volta no fim. Devolve a função que desfaz
local CLEAR = 45 -- studs em volta do corpo
function CenaArquivo.clear(center: Vector3): () -> ()
	local hidden: { [BasePart | Decal]: number } = {}
	local signs: { BillboardGui } = {}
	local enemies = workspace:FindFirstChild("Enemies")
	for _, model in ipairs(if enemies then enemies:GetChildren() else {}) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - center).Magnitude < CLEAR then
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					hidden[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				elseif d:IsA("BillboardGui") and d.Enabled then
					d.Enabled = false
					table.insert(signs, d)
				end
			end
		end
	end
	return function()
		for part, was in pairs(hidden) do
			part.LocalTransparencyModifier = was
		end
		for _, sign in ipairs(signs) do
			sign.Enabled = true
		end
	end
end

return CenaArquivo
