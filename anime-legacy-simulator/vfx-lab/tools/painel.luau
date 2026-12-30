-- Exporta a árvore do painel para tools/painel_foto.py
local Vfx = game:GetService("ReplicatedStorage").Vfx
local pg = SIM.setupClient(SIM.addPlayer("Teste", 1))
local nada = function() end
local tela = require(Vfx.Painel).monta(pg, { escolhe = nada, toca = nada, para = nada, ajusta = nada, cor = nada, quem = nada, qualidade = nada, fundo = nada })
tela.quem(1)
tela.qualidade("Auto")
tela.mostra("MandibulaObsidiana", 1, false)
tela.numeros("60 FPS · Auto (Alta) · efeitos 1 · peças 112 · emissores 5 · raios 0 · luzes 1")
tela.valores("MandibulaObsidiana: Tamanho = 1.00, Intensidade = 1.00, Velocidade = 1.00, Cores[1]")
SIM.run(0.5, 0.05)
local function j(s)
	return '"' .. string.gsub(string.gsub(s, "\\", "\\\\"), '"', '\\"') .. '"'
end
local function cor(c)
	return c and string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5) or "null"
end
local function no(g)
	local f = {}
	local l, pad, px = nil, "null", 0
	local lim = "null"
	for _, c in ipairs(g:GetChildren()) do
		if c.ClassName == "UIListLayout" then
			l = c
		elseif c.ClassName == "UIPadding" then
			pad = string.format("[%d,%d,%d,%d]", c.PaddingTop and c.PaddingTop.Offset or 0, c.PaddingRight and c.PaddingRight.Offset or 0, c.PaddingBottom and c.PaddingBottom.Offset or 0, c.PaddingLeft and c.PaddingLeft.Offset or 0)
		elseif c.ClassName == "UICorner" then
			px = c.CornerRadius.Offset
		elseif c.ClassName == "UISizeConstraint" then
			lim = string.format("[%d,%d,%d,%d]", c.MinSize.X, c.MinSize.Y, c.MaxSize.X, c.MaxSize.Y)
		else
			table.insert(f, c)
		end
	end
	table.sort(f, function(a, b)
		return (a.LayoutOrder or 0) < (b.LayoutOrder or 0)
	end)
	for i, c in ipairs(f) do
		f[i] = no(c)
	end
	local p, s, a = g.Position or UDim2.new(), g.Size, g.AnchorPoint or Vector2.new(0, 0)
	return string.format('{"p":[%g,%g,%g,%g],"s":[%g,%g,%g,%g],"a":[%g,%g],"bg":%s,"bt":%g,"t":%s,"ts":%g,"tc":%s,"f":%s,"x":%s,"lista":%s,"gap":%d,"pad":%s,"r":%d,"auto":%s,"rola":%s,"wrap":%s,"lim":%s,"f_":[%s]}',
		p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset, s.X.Scale, s.X.Offset, s.Y.Scale, s.Y.Offset, a.X, a.Y, cor(g.BackgroundColor3), g.BackgroundTransparency or 0, j(g.Text or ""), g.TextSize or 14, cor(g.TextColor3), j(g.Font and g.Font.Name or ""), j(g.TextXAlignment and g.TextXAlignment.Name or "Center"),
		l and j(l.FillDirection and l.FillDirection.Name or "Vertical") or "null", l and l.Padding.Offset or 0, pad, px, tostring(g.AutomaticSize ~= nil and g.AutomaticSize.Name == "Y"), tostring(g.ClassName == "ScrollingFrame"), tostring(g.TextWrapped == true), lim, table.concat(f, ","))
end
local t = {}
for _, g in ipairs(pg.VfxPainel:GetChildren()) do
	table.insert(t, no(g))
end
print("GUI [" .. table.concat(t, ",") .. "]")
