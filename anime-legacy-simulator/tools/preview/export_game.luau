-- Prévia do jogo SEM o Roblox Studio: roda o servidor e o cliente REAIS no simulador, provoca uma luta
-- (golpes + Skill) e exporta:
--   SCENE {json}   peças 3D (mapa, inimigos, efeitos), billboards (vida, nomes, dano) e o jogador
--   UISCENE nome {json}  a HUD real do ClientController com layout calculado (tools/preview/ui.html)
-- Uso: python3 tools/preview/make_preview.py  (gera os JSON e as imagens)

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem a sua prévia: export_sea.luau
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local lp = SIM.addPlayer("Jogador", 1)
SIM.run(1)
local d = DM.get(lp)
-- estado de um jogador no meio do jogo
DM.addKi(lp, 48_300)
DM.addYen(lp, 12_750)
d.Rebirths = 2
DM.givePower(lp, "RelampagoRoxo")
DM.equipPower(lp, "RelampagoRoxo")
DM.unlockIsland(lp, "Floresta")
DM.addKi(lp, 0)
-- reaplica a aura do poder novo (como acontece ao renascer)
lp.CharacterAdded:Fire(lp.Character)
SIM.run(0.5)

local VW, VH = 1600, 900
if HUD == "celular" then -- CENA=celular: tela pequena de toque
	VW, VH = 844, 390
	game:GetService("UserInputService").TouchEnabled, game:GetService("UserInputService").KeyboardEnabled = true, false
end
local pg = SIM.setupClient(lp, VW, VH)
local function frames(n)
	SIM.frames(n)
end
DM.remote("MountRequest", "RemoteEvent")
DM.remote("CrewRequest", "RemoteEvent")
DM.remote("CrewEffect", "RemoteEvent")
DM.remote("BoatRequest", "RemoteEvent") -- o BoatService não roda nesta prévia
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "SceneryLife" or s.Name == "SeaClient" or s.Name == "BoatMenu" or s.Name == "MountMenu" or s.Name == "QuestClient" or (HORA and s.Name == "DayClient") then
		SIM.runScript(s)
	end
end
frames(30)

-- posiciona o jogador perto de um grupo de Bandidos
local bandits = {}
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "Bandido" then
		table.insert(bandits, m)
	end
end
table.sort(bandits, function(a, b)
	return a.HumanoidRootPart.Position.X < b.HumanoidRootPart.Position.X
end)
local target = bandits[1]
local tpos = target.HumanoidRootPart.Position
SIM.teleport(lp, Vector3.new(tpos.X - 7, 3, tpos.Z + 1))
frames(60) -- os bandidos se aproximam
local Remotes = RS.Remotes
local function hit(enemy)
	Remotes.AttackRequest.OnServerEvent:Fire(lp, enemy)
end
for i = 1, 3 do
	hit(target)
	frames(25)
end

-- Layout e serialização
-------------------------------------------------------------------------------

local GUI_CLASSES = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true, CanvasGroup = true }
local INSET = 36 -- barra superior do Roblox (IgnoreGuiInset = false)

local function num(x)
	return (string.format("%.3f", x):gsub("0+$", ""):gsub("%.$", ""))
end
local function col(c)
	if not c then
		return "null"
	end
	return string.format("[%d,%d,%d]", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local function jstr(s)
	s = tostring(s or "")
	s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", ""):gsub("\t", " ")
	return '"' .. s .. '"'
end
local function udim2(u, def)
	if type(u) ~= "table" or not u.X then
		return def or { xs = 0, xo = 100, ys = 0, yo = 100 }
	end
	return { xs = u.X.Scale, xo = u.X.Offset, ys = u.Y.Scale, yo = u.Y.Offset }
end
local function udim(u, size)
	if type(u) ~= "table" then
		return 0
	end
	return (u.Scale or 0) * size + (u.Offset or 0)
end
local function child(obj, cls)
	for _, c in ipairs(obj:GetChildren()) do
		if c.ClassName == cls then
			return c
		end
	end
	return nil
end

-- sequências (ColorSequence/NumberSequence do mock: argumentos posicionais)
local function colorKeys(seq)
	if type(seq) ~= "table" then
		return nil
	end
	local a1, a2 = seq[1], seq[2]
	if type(a1) == "table" and a1.R ~= nil then
		return { { 0, a1 }, { 1, a2 or a1 } }
	end
	if type(a1) == "table" then
		local out = {}
		for _, kp in ipairs(a1) do
			table.insert(out, { kp[1], kp[2] })
		end
		return out
	end
	return nil
end
local function numKeys(seq)
	if type(seq) ~= "table" then
		return nil
	end
	local a1, a2 = seq[1], seq[2]
	if type(a1) == "number" then
		return { { 0, a1 }, { 1, a2 or a1 } }
	end
	if type(a1) == "table" then
		local out = {}
		for _, kp in ipairs(a1) do
			table.insert(out, { kp[1], kp[2] })
		end
		return out
	end
	return nil
end
local function gradJson(g)
	if not g or g.Enabled == false then
		return "null"
	end
	local ck = colorKeys(g.Color) or { { 0, Color3.new(1, 1, 1) }, { 1, Color3.new(1, 1, 1) } }
	local tk = numKeys(g.Transparency) or { { 0, 0 }, { 1, 0 } }
	local cs, ts = {}, {}
	for _, k in ipairs(ck) do
		table.insert(cs, string.format("[%s,%s]", num(k[1]), col(k[2])))
	end
	for _, k in ipairs(tk) do
		table.insert(ts, string.format("[%s,%s]", num(k[1]), num(k[2])))
	end
	local off = g.Offset
	return string.format('{"rot":%s,"c":[%s],"t":[%s],"ox":%s,"oy":%s}', num(g.Rotation or 0), table.concat(cs, ","), table.concat(ts, ","), num(off and off.X or 0), num(off and off.Y or 0))
end

local out = {}
local scaleK = 1
local clip = nil -- retângulo de recorte atual (ClipsDescendants / ScrollingFrame), em pixels finais

local pictures, pictureCount = {}, 0
local function emit(obj, r)
	local cls = obj.ClassName
	local parts = { string.format('"k":"%s","x":%s,"y":%s,"w":%s,"h":%s', cls, num(r.x * scaleK), num(INSET + r.y * scaleK), num(r.w * scaleK), num(r.h * scaleK)) }
	if (obj.Rotation or 0) ~= 0 then
		table.insert(parts, '"rot":' .. num(obj.Rotation))
	end
	local bgT = obj.BackgroundTransparency
	if bgT == nil then
		bgT = 0
	end
	if cls ~= "ViewportFrame" then
		table.insert(parts, '"bg":' .. col(obj.BackgroundColor3 or Color3.new(1, 1, 1)) .. ',"bgT":' .. num(bgT))
	else
		table.insert(parts, '"bg":' .. col(obj.BackgroundColor3 or Color3.new(0.2, 0.2, 0.25)) .. ',"bgT":' .. num(bgT))
	end
	local corner = child(obj, "UICorner")
	if corner then
		local cr = corner.CornerRadius
		local px = type(cr) == "table" and ((cr.Scale or 0) * math.min(r.w, r.h) + (cr.Offset or 0)) or 8
		table.insert(parts, '"rad":' .. num(math.min(px, math.min(r.w, r.h) / 2) * scaleK))
	end
	local stroke = child(obj, "UIStroke")
	if stroke and stroke.Enabled ~= false then
		local tg = child(stroke, "UIGradient")
		table.insert(parts, string.format('"st":{"c":%s,"th":%s,"t":%s,"mode":"%s","g":%s}', col(stroke.Color or Color3.new(0, 0, 0)), num((stroke.Thickness or 1) * scaleK),
			num(stroke.Transparency or 0), stroke.ApplyStrokeMode and stroke.ApplyStrokeMode.Name or "Contextual", gradJson(tg)))
	end
	local shade = child(obj, "UIShadow")
	if shade then
		table.insert(parts, string.format('"sh":{"b":%s,"y":%s,"t":%s}', num(udim(shade.BlurRadius, math.min(r.w, r.h)) * scaleK), num(shade.Offset and shade.Offset.Y.Offset * scaleK or 0), num(shade.Transparency or 0)))
	end
	local ink = obj:FindFirstChild("Ink")
	if ink and ink.ClassName == "UIStroke" then -- segunda moldura, por fora da primeira
		table.insert(parts, string.format('"ink":{"c":%s,"th":%s,"off":%s}', col(ink.Color), num(ink.Thickness * scaleK), num(ink.BorderOffset.Offset * scaleK)))
	end
	local grad = child(obj, "UIGradient")
	if grad then
		table.insert(parts, '"gr":' .. gradJson(grad))
	end
	if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
		local text = obj.Text or ""
		local empty = cls == "TextBox" and text == ""
		if empty then
			text = obj.PlaceholderText or ""
		end
		if text ~= "" then
			local fnt = if obj.FontFace then "Oswald" elseif obj.Font then obj.Font.Name else "GothamBold"
			local xa = obj.TextXAlignment and obj.TextXAlignment.Name or "Center"
			local ya = obj.TextYAlignment and obj.TextYAlignment.Name or "Center"
			local tpad = child(obj, "UIPadding") -- a margem do botão também vale para o texto
			if tpad then
				table.insert(parts, string.format('"tp":[%s,%s,%s,%s]', num(udim(tpad.PaddingLeft, r.w) * scaleK), num(udim(tpad.PaddingTop, r.h) * scaleK), num(udim(tpad.PaddingRight, r.w) * scaleK), num(udim(tpad.PaddingBottom, r.h) * scaleK)))
			end
			local textStroke = child(obj, "UIStroke")
			table.insert(parts, string.format('"tx":%s,"ts":%s,"tsc":%s,"f":"%s","tc":%s,"tt":%s,"tsk":%s,"tst":%s,"xa":"%s","ya":"%s","rich":%s,"wrap":%s', jstr(text), num((obj.TextSize or 14) * scaleK),
				obj.TextScaled and "true" or "false", fnt, col((if empty then obj.PlaceholderColor3 else obj.TextColor3) or Color3.new(0, 0, 0)), num(obj.TextTransparency or 0), col(obj.TextStrokeColor3 or Color3.new(0, 0, 0)),
				num(obj.TextStrokeTransparency == nil and 1 or obj.TextStrokeTransparency), xa, ya, obj.RichText and "true" or "false", obj.TextWrapped and "true" or "false"))
			local _ = textStroke
			local cons = child(obj, "UITextSizeConstraint")
			if cons and obj.TextScaled then
				table.insert(parts, string.format('"tmin":%s,"tmax":%s', num((cons.MinTextSize or 1) * scaleK), num((cons.MaxTextSize or 100) * scaleK)))
			end
		end
	end
	if (cls == "ImageLabel" or cls == "ImageButton") and obj.ImageContent and obj.ImageContent.Object then -- imagem desenhada pelo jogo: guarda uma vez e repete o número
		local image = obj.ImageContent.Object
		if not pictures[image] then
			pictureCount += 1
			pictures[image] = pictureCount
			local hex = table.create(buffer.len(image.pixels))
			for i = 0, buffer.len(image.pixels) - 1 do
				hex[i + 1] = string.format("%02x", buffer.readu8(image.pixels, i))
			end
			print(string.format('UISCENE imagem%d {"w":%d,"h":%d,"px":"%s"}', pictureCount, image.Size.X, image.Size.Y, table.concat(hex)))
		end
		table.insert(parts, string.format('"im":%d,"ic":%s,"it":%s,"fit":%s', pictures[image], col(obj.ImageColor3 or Color3.new(1, 1, 1)), num(obj.ImageTransparency or 0), if obj.ScaleType == Enum.ScaleType.Stretch then "false" else "true"))
	end
	local id = cls == "ImageLabel" and string.match(tostring(obj.Image or ""), "id[=:]/*(%d%d%d%d%d%d+)") -- imagem do catálogo: a miniatura guardada em data/tex
	if cls == "ViewportFrame" and obj.Name == "Peca" then -- peça da página APARÊNCIA: a miniatura da maior malha dela
		local most = -1
		for _, d in ipairs(obj:GetDescendants()) do
			local mesh = if d.ClassName == "MeshPart" then d.MeshId elseif d.ClassName == "UnionOperation" then "id=356292040" else (d:FindFirstChildOfClass("SpecialMesh") or {}).MeshId
			local own = d:IsA("BasePart") and mesh and string.match(mesh, "(%d%d%d%d%d%d+)")
			if own and d.Size.Magnitude > most then
				id, most = own, d.Size.Magnitude
			end
		end
	end
	if cls == "ViewportFrame" and obj:GetAttribute("Relevo") then -- relevo do rosto: a miniatura feita por tools/fauna/rosto.py
		id = "rosto" .. obj:GetAttribute("Relevo")
	end
	if id then
		table.insert(parts, string.format('"cat":"id_%s"', id))
	end
	if cls == "ViewportFrame" and obj:GetAttribute("Species") then
		table.insert(parts, '"sp":' .. jstr(obj:GetAttribute("Species")))
	end
	if clip then
		table.insert(parts, string.format('"cl":[%s,%s,%s,%s]', num(clip.x), num(clip.y), num(clip.w), num(clip.h)))
	end
	table.insert(out, "{" .. table.concat(parts, ",") .. "}")
end

-- calcula o retângulo dos filhos de `obj` (que ocupa `r`) e desce na árvore
local layoutChildren

local function placeAt(obj, r)
	if obj.Visible == false then
		return
	end
	emit(obj, r)
	local saved = clip
	if obj.ClipsDescendants == true or obj.ClassName == "ScrollingFrame" then
		local x0, y0 = r.x * scaleK, INSET + r.y * scaleK
		local x1, y1 = x0 + r.w * scaleK, y0 + r.h * scaleK
		if clip then
			x0, y0 = math.max(x0, clip.x), math.max(y0, clip.y)
			x1, y1 = math.min(x1, clip.x + clip.w), math.min(y1, clip.y + clip.h)
		end
		clip = { x = x0, y = y0, w = math.max(0, x1 - x0), h = math.max(0, y1 - y0) }
	end
	layoutChildren(obj, r)
	clip = saved
end
-- UIScale em qualquer peça: escala a peça e tudo dentro dela em volta do ponto de âncora, como no Roblox
local function place(obj, r)
	local sc = child(obj, "UIScale")
	local k = sc and sc.Scale or 1
	local ap = obj.AnchorPoint or Vector2.new(0, 0)
	local saved = scaleK
	scaleK *= k
	placeAt(obj, { x = (r.x + ap.X * r.w * (1 - k)) / k, y = (r.y + ap.Y * r.h * (1 - k)) / k, w = r.w, h = r.h })
	scaleK = saved
end

local function sortedGui(obj)
	local list = {}
	for i, c in ipairs(obj:GetChildren()) do
		if GUI_CLASSES[c.ClassName] and c.Visible ~= false then
			table.insert(list, { obj = c, i = i })
		end
	end
	return list
end

layoutChildren = function(obj, r)
	local pad = child(obj, "UIPadding")
	local cr = { x = r.x, y = r.y, w = r.w, h = r.h }
	if pad then
		local pl, pr = udim(pad.PaddingLeft, r.w), udim(pad.PaddingRight, r.w)
		local pt, pb = udim(pad.PaddingTop, r.h), udim(pad.PaddingBottom, r.h)
		cr = { x = r.x + pl, y = r.y + pt, w = math.max(0, r.w - pl - pr), h = math.max(0, r.h - pt - pb) }
	end
	local kids = sortedGui(obj)
	local list, grid = child(obj, "UIListLayout"), child(obj, "UIGridLayout")
	local function sizeOf(c, base)
		local s = udim2(c.Size)
		return base.w * s.xs + s.xo, base.h * s.ys + s.yo
	end
	if grid then
		table.sort(kids, function(a, b)
			local la, lb = a.obj.LayoutOrder or 0, b.obj.LayoutOrder or 0
			if la ~= lb then
				return la < lb
			end
			return a.i < b.i
		end)
		local cs = udim2(grid.CellSize, { xs = 0, xo = 100, ys = 0, yo = 100 })
		local cp = udim2(grid.CellPadding, { xs = 0, xo = 5, ys = 0, yo = 5 })
		local cw, ch = cr.w * cs.xs + cs.xo, cr.h * cs.ys + cs.yo
		local px, py = cr.w * cp.xs + cp.xo, cr.h * cp.ys + cp.yo
		local cols = math.max(1, math.floor((cr.w + px) / (cw + px)))
		for idx, k in ipairs(kids) do
			local col_, row = (idx - 1) % cols, math.floor((idx - 1) / cols)
			local cell = { x = cr.x + col_ * (cw + px), y = cr.y + row * (ch + py), w = cw, h = ch }
			place(k.obj, cell)
		end
		return
	end
	if list then
		table.sort(kids, function(a, b)
			local la, lb = a.obj.LayoutOrder or 0, b.obj.LayoutOrder or 0
			if la ~= lb then
				return la < lb
			end
			return a.i < b.i
		end)
		local vertical = not (list.FillDirection and list.FillDirection.Name == "Horizontal")
		local padPx = udim(list.Padding, vertical and cr.h or cr.w)
		local sizes, total = {}, 0
		for _, k in ipairs(kids) do
			local w, h = sizeOf(k.obj, cr)
			if k.obj.AutomaticSize and k.obj.AutomaticSize.Name ~= "None" then
				-- altura automática: mede o conteúdo (aproximação: maior fundo dos filhos)
				local tmp = { x = 0, y = 0, w = w, h = h }
				local maxB = h
				local function measure(o, rr)
					local bottom = 0
					local kk = sortedGui(o)
					local l2 = child(o, "UIListLayout")
					local p2 = child(o, "UIPadding")
					local ptop = p2 and udim(p2.PaddingTop, rr.h) or 0
					local pbot = p2 and udim(p2.PaddingBottom, rr.h) or 0
					local acc = ptop
					for _, c2 in ipairs(kk) do
						local s2 = udim2(c2.obj.Size)
						local h2 = rr.h * s2.ys + s2.yo
						if l2 then
							acc += h2 + udim(l2.Padding, rr.h)
							bottom = acc
						else
							local p = udim2(c2.obj.Position, { xs = 0, xo = 0, ys = 0, yo = 0 })
							bottom = math.max(bottom, p.yo + h2)
						end
					end
					return bottom + pbot
				end
				maxB = math.max(h, measure(k.obj, tmp))
				h = maxB
				k.autoH = h
			end
			sizes[k] = { w, h }
			total += (vertical and h or w)
		end
		total += math.max(0, #kids - 1) * padPx
		local cursor
		local valign = list.VerticalAlignment and list.VerticalAlignment.Name or "Top"
		local halign = list.HorizontalAlignment and list.HorizontalAlignment.Name or "Left"
		if vertical then
			cursor = valign == "Bottom" and (cr.y + cr.h - total) or valign == "Center" and (cr.y + (cr.h - total) / 2) or cr.y
		else
			cursor = halign == "Right" and (cr.x + cr.w - total) or halign == "Center" and (cr.x + (cr.w - total) / 2) or cr.x
		end
		for _, k in ipairs(kids) do
			local w, h = sizes[k][1], sizes[k][2]
			local cell
			if vertical then
				local x = halign == "Center" and cr.x + (cr.w - w) / 2 or halign == "Right" and cr.x + cr.w - w or cr.x
				cell = { x = x, y = cursor, w = w, h = h }
				cursor += h + padPx
			else
				local y = valign == "Center" and cr.y + (cr.h - h) / 2 or valign == "Bottom" and cr.y + cr.h - h or cr.y
				cell = { x = cursor, y = y, w = w, h = h }
				cursor += w + padPx
			end
			place(k.obj, cell)
		end
		return
	end
	-- posicionamento livre: filhos em ordem de ZIndex (estável)
	table.sort(kids, function(a, b)
		local za, zb = a.obj.ZIndex or 1, b.obj.ZIndex or 1
		if za ~= zb then
			return za < zb
		end
		return a.i < b.i
	end)
	for _, k in ipairs(kids) do
		local c = k.obj
		local w, h = sizeOf(c, cr)
		local p = udim2(c.Position, { xs = 0, xo = 0, ys = 0, yo = 0 })
		local ap = c.AnchorPoint or Vector2.new(0, 0)
		local x = cr.x + cr.w * p.xs + p.xo - (ap.X or 0) * w
		local y = cr.y + cr.h * p.ys + p.yo - (ap.Y or 0) * h
		if c.AutomaticSize and c.AutomaticSize.Name ~= "None" then
			local maxB = 0
			for _, c2 in ipairs(sortedGui(c)) do
				local s2 = udim2(c2.obj.Size)
				local p2 = udim2(c2.obj.Position, { xs = 0, xo = 0, ys = 0, yo = 0 })
				maxB = math.max(maxB, p2.yo + h * s2.ys + s2.yo)
			end
			h = math.max(h, maxB)
		end
		place(c, { x = x, y = y, w = w, h = h })
	end
end

local function snapshot(name: string)
	frames(20)
	out = {}
	local guis = {}
	for _, g in ipairs(pg:GetChildren()) do
		if g.ClassName == "ScreenGui" and g.Enabled ~= false then
			table.insert(guis, g)
		end
	end
	table.sort(guis, function(a, b)
		return (a.DisplayOrder or 0) < (b.DisplayOrder or 0)
	end)
	for _, g in ipairs(guis) do
		clip = nil
		local sc = child(g, "UIScale")
		scaleK = sc and sc.Scale or 1
		local ignore = g.IgnoreGuiInset == true
		INSET = ignore and 0 or 36
		local root = { x = 0, y = 0, w = VW / scaleK, h = (VH - INSET) / scaleK }
		layoutChildren(g, root)
	end
	print(string.format('UISCENE %s {"w":%d,"h":%d,"items":[%s]}', name, VW, VH, table.concat(out, ",")))
end

local function num(x)
	return string.format("%.3f", x)
end
local function c3(c)
	return string.format("[%d,%d,%d]", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local function partJson(p)
	local cf = p.CFrame
	local own = if string.sub(p.Name, 1, 7) == "Energia" then "Sea:Energia/" .. string.sub(p.Name, 8) elseif string.sub(p.Name, 1, 7) == "Glaciar" then "Sea:Glaciar/" .. string.sub(p.Name, 8) elseif string.sub(p.Name, 1, 6) == "Rochas" then "Sea:Rochas/" .. string.sub(p.Name, 7) else SHAPE(p)
	local shape = own or "Block"
	if own then -- malha pintada (folhas): já tem nome
	elseif p.ClassName == "WedgePart" then
		shape = "Wedge"
	elseif p.ClassName == "CornerWedgePart" then
		shape = "CornerWedge"
	elseif p:FindFirstChildOfClass("SpecialMesh") then
		shape = "Ellipsoid"
	elseif p.Shape then
		shape = p.Shape.Name
	end
	if p:FindFirstChildOfClass("FaceControls") then
		shape = "Head"
	end
	local r = cf.r
	return string.format('{"s":"%s","z":[%s,%s,%s],"p":[%s,%s,%s],"r":[%s],"c":%s,"m":"%s","t":%s}',
		shape, num(p.Size.X), num(p.Size.Y), num(p.Size.Z), num(cf.p.X), num(cf.p.Y), num(cf.p.Z),
		table.concat({ num(r[1]), num(r[2]), num(r[3]), num(r[4]), num(r[5]), num(r[6]), num(r[7]), num(r[8]), num(r[9]) }, ","),
		c3(p.Color or Color3.new(0.6, 0.6, 0.6)), p.Material and p.Material.Name or "Plastic", num(p.Transparency or 0))
end
local function jstr(s)
	s = tostring(s or "")
	s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n")
	return '"' .. s .. '"'
end
local Scenery = require(RS.Modules.Scenery)
local moods = {}
local function tempos(id)
	local all = {}
	for _, name in ipairs({ "Nublado", "Chuva", "Tempestade" }) do
		local w = require(RS.Modules.WeatherConfig).get(name)
		table.insert(all, string.format('"%s":{"storm":{"sun":%.2f,"gray":%.2f},%s}', name, w.Sun, w.Gray, SIM.cloudJson(id, name)))
	end
	return table.concat(all, ",")
end
for i, island in ipairs(GameConfig.Islands) do
	local m = Scenery.Moods[island.Id]
	moods[i] = string.format('{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%s,"at":[%d,%d],%s,"tempos":{%s}}', c3(m.Haze), c3(m.Decay), c3(m.Shade), c3(m.Tint), num(m.Clock), island.Center.X, island.Center.Z, SIM.cloudJson(island.Id), tempos(island.Id))
end
local showcase = false -- vitrine dos efeitos: sem inimigos nem jogador
local function exportScene(name, as)
	local parts, boards, fx = {}, {}, {}
	for _, root in ipairs({ workspace.Islands, showcase and Instance.new("Folder") or workspace.Enemies, workspace:FindFirstChild("LocalFx"), workspace:FindFirstChild("SceneryLife"), workspace:FindFirstChild("BossFx"), workspace:FindFirstChild("QuestNpcs") }) do
		for _, dsc in ipairs(root and root:GetDescendants() or {}) do
			-- luzes, fogo e emissores (o three.js desenha pontos de luz e nuvens de partículas aproximadas)
			local host = dsc.Parent
			if host and host.ClassName == "Attachment" then
				host = host.Parent
			end
			if host and host:IsA("BasePart") and root.Name ~= "LocalFx" and (dsc.ClassName == "PointLight" or dsc.ClassName == "Fire" or dsc.ClassName == "ParticleEmitter") then
				local hp, hs = host.Position, host.Size
				if dsc.ClassName == "PointLight" then
					table.insert(fx, string.format('{"k":"light","p":[%s,%s,%s],"c":%s,"r":%s,"b":%s}', num(hp.X), num(hp.Y), num(hp.Z), c3(dsc.Color), num(dsc.Range), num(dsc.Brightness)))
				elseif dsc.ClassName == "Fire" then
					table.insert(fx, string.format('{"k":"fire","p":[%s,%s,%s],"s":%s,"c":%s,"c2":%s}', num(hp.X), num(hp.Y), num(hp.Z), num(dsc.Size), c3(dsc.Color), c3(dsc.SecondaryColor)))
				elseif dsc.Enabled ~= false and (dsc.Rate or 0) > 0 then
					local cs = dsc.Color
					local col = typeof(cs) == "ColorSequence" and cs.Keypoints[1].Value or Color3.new(1, 1, 1)
					local life = dsc.Lifetime
					local acc = dsc.Acceleration or Vector3.zero
					table.insert(fx, string.format('{"k":"emit","n":%s,"p":[%s,%s,%s],"z":[%s,%s,%s],"c":%s,"rate":%s,"life":%s,"acc":[%s,%s,%s],"glow":%s}', jstr(dsc.Name),
						num(hp.X), num(hp.Y), num(hp.Z), num(hs.X), num(hs.Y), num(hs.Z), c3(col), num(dsc.Rate), num(typeof(life) == "NumberRange" and life.Max or 2),
						num(acc.X), num(acc.Y), num(acc.Z), num(dsc.LightEmission or 0)))
				end
			end
			local tree = (showcase or name:sub(1, 4) == "inf_" or name:sub(1, 4) == "cei_") and dsc.Parent and string.find(dsc.Parent.Name, "Tree") -- na vitrine, nada tampa a câmera
			if dsc:IsA("BasePart") and (dsc.Transparency or 0) < 1 and (dsc.LocalTransparencyModifier or 0) < 1 and not tree
				and (name == "mapa" or dsc.Size.Magnitude > 60 or (dsc.Position - lp.Character.HumanoidRootPart.Position).Magnitude < 260) then -- longe: só o que é grande
				table.insert(parts, partJson(dsc))
			elseif HORA and dsc.ClassName == "PointLight" and dsc.Enabled and dsc.Parent then
				local lp0 = dsc.Parent.Position
				table.insert(fx, string.format('{"k":"lamp","p":[%s,%s,%s],"c":%s,"range":%s,"power":%s}', num(lp0.X), num(lp0.Y), num(lp0.Z), c3(dsc.Color), num(dsc.Range), num(dsc.Brightness)))
			elseif dsc.ClassName == "BillboardGui" and dsc.Enabled ~= false then
				local adornee = dsc.Adornee or dsc.Parent
				if adornee and adornee:IsA("Model") then
					adornee = adornee.PrimaryPart
				end
				if adornee and adornee.Position then
					local pos = adornee.Position + (dsc.StudsOffset or Vector3.zero)
					local kind, text, color, frac, extra = "text", "", Color3.new(1, 1, 1), 0, ""
					if dsc.Name == "HealthGui" then
						kind = "hp"
						for _, c in ipairs(dsc:GetChildren()) do
							if c.ClassName == "TextLabel" then
								text, color = c.Text, c.TextColor3
							elseif c.ClassName == "Frame" then
								for _, f in ipairs(c:GetChildren()) do
									if f.ClassName == "Frame" then
										frac = f.Size.X.Scale
										extra = c3(f.BackgroundColor3)
									elseif f.ClassName == "TextLabel" then
										extra = extra .. "|" .. f.Text
									end
								end
							end
						end
					else
						local l = dsc:FindFirstChildOfClass("TextLabel")
						if l then
							text, color = l.Text, l.TextColor3
							kind = root.Name == "LocalFx" and "dmg" or "text"
							local sc = l:FindFirstChildOfClass("UIScale")
							frac = (sc and sc.Scale or 1) * (1 - (l.TextTransparency or 0))
						end
					end
					table.insert(boards, string.format('{"k":"%s","p":[%s,%s,%s],"tx":%s,"c":%s,"f":%s,"x":%s,"w":%d,"h":%d}', kind, num(pos.X), num(pos.Y),
						num(pos.Z), jstr(text), c3(color), num(frac), jstr(extra), dsc.Size.X.Offset, dsc.Size.Y.Offset))
				end
			end
		end
	end
	local char = lp.Character
	local auraColor = GameConfig.getPower(d.EquippedPower).AuraColor
	local rp = char.HumanoidRootPart.Position
	local awakened = lp:GetAttribute("Awakened") == true
	print(string.format('SCENE %s {"player":{"p":[%s,%s,%s],"aura":%s,"awake":%s,"hide":%s},"parts":[%s],"boards":[%s],"fx":[%s],"vfx":[%s],"moods":[%s]}', as or name, num(rp.X), num(rp.Y), num(rp.Z), c3(auraColor),
		tostring(awakened), tostring(showcase), table.concat(parts, ","), table.concat(boards, ","), table.concat(fx, ","),
		table.concat(SIM.exportFx({ workspace:FindFirstChild("LocalFx") or Instance.new("Folder"), showcase and Instance.new("Folder") or char }), ","), table.concat(moods, ",")))
end

local dressed = false
task.spawn(function()
	DRESS(workspace.Islands) -- copas de folhas (o mesmo que o FoliageClient faz aos poucos)
	dressed = true
end)
while not dressed do
	SIM.run(0.1)
end
-- 0) NPC de missão da Vila: a conversa aberta e, depois, a missão aceita no canto da tela
do
	local QuestConfig = require(RS.Modules.QuestConfig)
	local spot = lp.Character.HumanoidRootPart.Position
	for _, npc in ipairs(QuestConfig.Npcs) do -- o simulador não carrega as roupas do catálogo: cores lisas no lugar
		local m = workspace.QuestNpcs:FindFirstChild(npc.Id)
		for _, x in ipairs(m and m:GetChildren() or {}) do
			if x:IsA("BasePart") then
				x.Color = if string.find(x.Name, "Torso") or string.find(x.Name, "UpperArm") then Color3.fromRGB(52, 84, 132) elseif string.find(x.Name, "Leg") then Color3.fromRGB(56, 48, 52) else npc.Skin.SkinColor
			end
		end
	end
	local tomo = workspace.QuestNpcs.Tomo.HumanoidRootPart
	SIM.teleport(lp, tomo.Position + tomo.CFrame.LookVector * 8 + tomo.CFrame.RightVector * 5)
	frames(30)
	exportScene("npc")
	tomo.Talk.Triggered:Fire(lp)
	frames(10)
	snapshot("missoes")
	pg.QuestHUD.QuestPanel.Quest1.Ask.Activated:Fire()
	frames(40)
	DM.addKill(lp, "Bandido")
	DM.addKill(lp, "Bandido")
	frames(40)
	snapshot("missao_ativa")
	DM.setQuest(lp, "", 0)
	SIM.teleport(lp, spot)
	frames(30)
end

-- 1) luta: golpe + Skill no meio da onda de choque
hit(target)
frames(4)
Remotes.SkillRequest.OnServerEvent:Fire(lp)
frames(14)
exportScene("luta")
if HORA then -- CENA=hora: a mesma vila em quatro horas, com o DayClient de verdade trocando as lanternas
	local Day = require(RS.Modules.DayCycle)
	SIM.teleport(lp, Vector3.new(0, 3, 20))
	for _, e in ipairs(workspace.Enemies:GetChildren()) do
		e.Parent = nil
	end
	for _, h in ipairs({ { "amanhecer", 6.3 }, { "meiodia", 12 }, { "pordosol", 17.9 }, { "noite", 22 } }) do
		Day.set(h[2])
		frames(330)
		local look = Scenery.look("Vila", require(RS.Modules.WeatherConfig).get("Sol"), h[2])
		local cc = look.Clouds.Color
		local phase = Day.phase(h[2])
		moods = { string.format('{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%s,"night":%.3f,"sun":%.3f,"at":[0,0],"clouds":[%d,%d,%d,%.3f,%.3f]}', c3(look.Atmosphere.Color), c3(look.Atmosphere.Decay), c3(look.Lighting.OutdoorAmbient), c3(look.Grade.TintColor),
			num(h[2]), phase.Night, look.Lighting.Brightness / 3, cc.R * 255, cc.G * 255, cc.B * 255, look.Clouds.Cover, look.Clouds.Density) }
		exportScene("mapa", "hora_" .. h[1])
	end
	return
end
if HUD then -- CENA=artes / CENA=celular: só a tela com a barra da Guerra Índigo
	frames(200)
	DM.givePower(lp, "GuerraIndigo")
	DM.equipPower(lp, "GuerraIndigo")
	lp:SetAttribute("MareReadyAt", workspace:GetServerTimeNow() + 7)
	lp:SetAttribute("SombrasReadyAt", workspace:GetServerTimeNow() + 2)
	frames(60)
	snapshot("hud_" .. HUD)
	lp:SetAttribute("TitanUntil", workspace:GetServerTimeNow() + 30)
	Remotes.PowerEffect:FireClient(lp, lp, "GuerraIndigo", "Colosso", lp.Character.HumanoidRootPart.Position, Vector3.new(1, 0, 0))
	frames(260)
	lp:SetAttribute("CorteVerticalReadyAt", workspace:GetServerTimeNow() + 5)
	snapshot("hud_" .. HUD .. "2")
	return
end
snapshot("hud")
frames(240)

-- 1b) Despertar + Golpe Final: o servidor exige energia cheia, então batemos no boss até encher (como um jogador faria)
local savedPos = lp.Character.HumanoidRootPart.Position
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then
		boss = m
	end
end
d.Rebirths = 6
DM.unlockIsland(lp, "Palacio")
local guard = 0
while (lp:GetAttribute("Energy") or 0) < GameConfig.Awakening.MaxEnergy and guard < 60 do
	SIM.teleport(lp, boss.HumanoidRootPart.Position + Vector3.new(7, 0, 0))
	hit(boss)
	frames(25)
	guard += 1
end
-- volta para os bandidos para a foto do golpe final
SIM.teleport(lp, savedPos)
frames(40)
Remotes.AwakenRequest.OnServerEvent:Fire(lp)
frames(150) -- o cut-in do Despertar já saiu da tela
local dir = (target.HumanoidRootPart.Position - lp.Character.HumanoidRootPart.Position) * Vector3.new(1, 0, 1)
Remotes.UltimateRequest.OnServerEvent:Fire(lp, dir.Unit)
frames(26) -- raio no auge, cut-in no meio da tela
exportScene("golpe_final")
snapshot("golpe_final")
frames(200)

-- 1c) arena do Imperador: aviso vermelho da pancada no chão
SIM.teleport(lp, boss.HumanoidRootPart.Position + Vector3.new(20, 0, 12))
local waitGuard = 0
while not (workspace:FindFirstChild("BossFx") and workspace.BossFx:FindFirstChild("SlamWarning")) and waitGuard < 900 do
	frames(5)
	SIM.teleport(lp, boss.HumanoidRootPart.Position + Vector3.new(20, 0, 12))
	waitGuard += 5
end
frames(30)
exportScene("boss")
snapshot("boss")
SIM.teleport(lp, savedPos)
frames(60)
SIM.run(GameConfig.Awakening.Duration)
frames(10)

-- 2) roleta do Gacha com o resultado na tela
DM.addYen(lp, 0)
pg.MainHUD:FindFirstChild("SpinButton", true).Activated:Fire()
frames(110)
exportScene("gacha")
snapshot("gacha")
frames(200)

-- 3) painel de ilhas aberto
pg.MainHUD:FindFirstChild("MenuButton", true).Activated:Fire()
frames(20)
snapshot("menu")
pg.MainHUD:FindFirstChild("IslandsButton", true).Activated:Fire()
frames(20)
snapshot("ilhas")
pg.MainHUD:FindFirstChild("IslandsButton", true).Activated:Fire()
frames(5)

-- 4) mapa do mar e painel de administrador
pg.MainHUD:FindFirstChild("MapButton", true).Activated:Fire()
frames(20)
snapshot("mapa_mar")
pg.MainHUD:FindFirstChild("MapButton", true).Activated:Fire()
pg.MainHUD:FindFirstChild("BoatButton", true).Activated:Fire()
frames(20)
snapshot("menu_barcos")
pg.MainHUD:FindFirstChild("BoatButton", true).Activated:Fire()
pg.MainHUD:FindFirstChild("MountButton", true).Activated:Fire()
frames(40)
snapshot("menu_montarias")
pg.MainHUD:FindFirstChild("MountButton", true).Activated:Fire()
do -- barra de chefe com o Kraken (o mar tem a sua prévia; aqui basta um inimigo com os mesmos atributos)
	local m = Instance.new("Model")
	local r = Instance.new("Part")
	r.Name, r.Transparency, r.Parent = "HumanoidRootPart", 1, m
	r.Position = workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 0, 300)
	m.PrimaryPart = r
	for name, value in pairs({ EnemyId = "BossKraken", IsBoss = true, Alive = true, Risen = 1, Life = 0.72 }) do
		m:SetAttribute(name, value)
	end
	m.Parent = workspace.Enemies
	frames(30)
	snapshot("hud_kraken")
	m:Destroy()
	frames(20)
end
for _, boat in ipairs(require(RS.Modules.BoatConfig).Boats) do -- miniaturas do menu Barcos
	local list = {}
	local model = require(RS.Modules.CarMesh).show(boat.Id)
	for _, q in ipairs(model:GetDescendants()) do
		if q:IsA("BasePart") then
			table.insert(list, (partJson(q):gsub('"s":"%a+"', '"s":"Mesh:' .. boat.Id .. "/" .. q.Name .. '"')))
		end
	end
	print(string.format('SCENE barco_%s {"player":{"p":[0,-500,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[],"moods":[]}', boat.Id, table.concat(list, ",")))
end
lp:SetAttribute("IsAdmin", true)
for _, s in ipairs(GAME.client) do
	if s.Name == "AdminClient" then
		SIM.runScript(s)
	end
end
frames(5)
pg.MainHUD:FindFirstChild("AdminButton", true).Activated:Fire()
for _, tab in ipairs({ "Jogador", "Poderes", "Viajar", "Servidor" }) do
	pg.AdminHUD.AdminPanel["Tab" .. tab].Activated:Fire()
	snapshot("adm_" .. tab)
end
pg.MainHUD:FindFirstChild("AdminButton", true).Activated:Fire()

-- 5) vitrine dos efeitos: cada poder, no meio da Skill e do Golpe Final, num canto livre da Vila
local Vfx = require(RS.Modules.Vfx)
SIM.teleport(lp, Vector3.new(0, 4, 60))
frames(30)
local here = lp.Character.HumanoidRootPart.Position
showcase = true
for _, p in ipairs(GameConfig.Powers) do
	if p.Techniques then
		continue -- os especiais têm cenas próprias (6 e 7)
	end
	Vfx.skill(p, here)
	frames(({ VazioCeleste = 26, InstintoSuperior = 26, ChamaAzul = 20 })[p.Id] or 12)
	exportScene("skill_" .. p.Id)
	frames(p.Id == "VazioCeleste" and 17 or 6)
	exportScene("skillb_" .. p.Id)
	frames(200)
	Vfx.ultimate(p, here, Vector3.new(1, 0, 0))
	frames(({ VazioCeleste = 38, ChamaAzul = 34 })[p.Id] or 27)
	exportScene("raio_" .. p.Id)
	frames(({ VazioCeleste = 33, InstintoSuperior = 41, EnergiaDestruidora = 22 })[p.Id] or 14)
	exportScene("raiob_" .. p.Id)
	frames(200)
end
Vfx.hit(here + Vector3.new(4, 0, 0), Color3.fromRGB(160, 70, 255))
frames(5)
exportScene("golpe")
frames(200)
Vfx.awaken(GameConfig.getPower("RelampagoRoxo"), here)
frames(16)
exportScene("despertar")
frames(200)
showcase = false

-- 6) kit do Infinito Celeste, com o jogador e os bandidos
local VfxI = require(RS.Modules.VfxInfinito)
DM.givePower(lp, "InfinitoCeleste")
DM.equipPower(lp, "InfinitoCeleste")
lp.Character:PivotTo(CFrame.lookAt(here, here + Vector3.new(1, 0, 0)))
local infinite = GameConfig.getPower("InfinitoCeleste")
VfxI.barrier(here, Vector3.new(1, 0.1, 0), 8, true)
frames(14)
exportScene("inf_veu")
frames(200)
VfxI.pull(here + Vector3.new(15, 0, 0), infinite.SkillRadius, 0.8)
frames(34)
exportScene("inf_azul")
frames(200)
VfxI.repel(here, Vector3.new(34, 0, 0), 15, 0.4, 110)
frames(36)
exportScene("inf_vermelho")
frames(12)
exportScene("inf_vermelho_boom")
frames(200)
VfxI.domain("previa", here, Vector3.new(1, 0, 0), 46, 8)
frames(150)
exportScene("inf_dominio")
frames(700)

-- 7) kit da Ceifa Lunar
local VfxC = require(RS.Modules.VfxCeifa)
DM.givePower(lp, "CeifaLunar")
DM.equipPower(lp, "CeifaLunar")
lp.Character:PivotTo(CFrame.lookAt(here, here + Vector3.new(1, 0, 0)))
local reaper = GameConfig.getPower("CeifaLunar")
VfxC.skill(here, reaper.SkillRadius)
frames(20)
exportScene("cei_meialua")
frames(200)
VfxC.repel(here, Vector3.new(34, 0, 0), 17, 0.35, 60)
frames(36)
exportScene("cei_lanterna")
frames(37)
exportScene("cei_florada")
frames(28)
exportScene("cei_fumaca")
frames(200)
VfxC.merge(here, Vector3.new(1, 0, 0), 100, 12, 0.9, 130)
frames(80)
exportScene("cei_eclipse")
frames(400)
VfxC.domain("previa", here, Vector3.new(1, 0, 0), 46, 8)
frames(170)
exportScene("cei_dominio")
frames(700)

-- 4) visão geral das ilhas (sem HUD)
exportScene("mapa")
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
