--!strict
-- LobbyArte (ModuleScript) — ReplicatedStorage > Modules > LobbyArte
-- Lê os desenhos originais da tela inicial (LobbyArt: logo, botão JOGAR e ícones, feitos por tools/lobby/desenhar.py) e os monta com
-- EditableImage. Se o Roblox não liberar a criação de imagens neste lugar, devolve nil e a tela usa letras no lugar do desenho.

local AssetService = game:GetService("AssetService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local LobbyArte = {}
local folder = script.Parent:WaitForChild("LobbyArt")

type Sheet = { data: buffer, w: number, h: number, start: number }
local sheets: { [string]: Sheet } = {}
local function read(name: string): (Sheet, any)
	local art = (require :: any)(folder:WaitForChild(name))
	if sheets[name] then
		return sheets[name], art
	end
	local data = CarMesh.decode(art.Data)
	local sheet = { data = data, w = buffer.readu16(data, 0), h = buffer.readu16(data, 2), start = 6 + buffer.readu16(data, 4) * 4 }
	if art.Names then -- a folha de ícones é lida várias vezes; as outras, uma só
		sheets[name] = sheet
	end
	return sheet, art
end

-- junta pedaços do mesmo desenho, um embaixo do outro. `from` e `rows`: só essas linhas
local function make(pieces: { Sheet }, from: number, rows: number): Content?
	local w = pieces[1].w
	local pixels = buffer.create(w * rows * 4)
	local skip, at = from * w, 0
	for _, s in ipairs(pieces) do
		for i = skip, math.min(s.w * s.h, skip + w * rows - at) - 1 do
			buffer.writeu32(pixels, at * 4, buffer.readu32(s.data, 6 + buffer.readu8(s.data, s.start + i) * 4))
			at += 1
		end
		skip = 0
	end
	local size = Vector2.new(w, rows)
	local image = AssetService:CreateEditableImage({ Size = size })
	if not image then
		return nil
	end
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end

local cache: { [string]: Content | boolean } = {}
local function keep(name: string, build: () -> Content?): Content?
	if cache[name] == nil then
		local ok, result = pcall(build)
		cache[name] = if ok and result then result else false
	end
	local found = cache[name]
	return if type(found) == "boolean" then nil else found
end

function LobbyArte.logo(): Content?
	return keep("Logo", function()
		local a, b = read("Logo1"), read("Logo2")
		return make({ a, b }, 0, a.h + b.h)
	end)
end

function LobbyArte.play(): Content?
	return keep("Jogar", function()
		local a = read("Jogar")
		return make({ a }, 0, a.h)
	end)
end

function LobbyArte.icon(name: string): Content?
	return keep("Icone" .. name, function()
		local sheet, art = read("Icones")
		local at = table.find(art.Names, name)
		return if at then make({ sheet }, (at - 1) * art.Size, art.Size) else nil
	end)
end

return LobbyArte
