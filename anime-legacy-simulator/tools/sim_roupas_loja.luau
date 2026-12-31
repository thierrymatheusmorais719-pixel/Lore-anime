-- Testes das roupas da loja do Roblox dos seis lutadores que perderam a roupa feita à mão: Zoro, Luffy, Shinra, Benimaru, Tanjiro e Sung Jinwoo.
-- Servidor REAL e cliente REAL, com a loja simulada (o simulador não baixa itens: o encaixe de cada malha só se vê no Roblox).
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local PowerConfig = require(RS.Modules.PowerConfig)
local SIX = { "Moncao", "MolaRubra", "RastroSolar", "Fornalha", "Estuario", "Penumbra", "Berserque", "Algoz", "Cavaleira" }
local FIELD = { Cabelo = "HairAccessory", Manga = "ShouldersAccessory", Frente = "FrontAccessory", Cintura = "WaistAccessory", Costas = "BackAccessory", Mascara = "FaceAccessory", Cabeca = "HatAccessory", Camisa = "Shirt", Calca = "Pants" }
local POINT = { Cabelo = "HairAttachment", Frente = "BodyFrontAttachment", Cintura = "WaistCenterAttachment", Costas = "BodyBackAttachment", Mascara = "FaceFrontAttachment", Cabeca = "HatAttachment" }
local LIMB = { Cabelo = "Head", Frente = "Torso", Cintura = "Torso", Costas = "Torso", Mascara = "Head", Cabeca = "Head" }
local KNOWN, seen, twice = {}, {}, 0
for _, list in pairs(GameConfig.RoupaLutadores) do
	for _, item in ipairs(list) do
		if seen[item.Id] and item.Id ~= 17700207560 then twice += 1 end -- a calça preta lisa serve a mais de um
		seen[item.Id] = true
		KNOWN[FIELD[item.Slot] .. item.Id] = item
	end
end
check(twice == 0, "nenhum item repetido entre os lutadores", twice)
local calls, most, open = 0, 0, 0
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d)
	local mine = 0 -- só as peças de roupa: os visuais dos inimigos também passam por aqui
	for _, field in pairs(FIELD) do
		if KNOWN[field .. tostring(d[field] or "")] then mine = 1 end
	end
	calls += mine
	open += mine
	most = math.max(most, open)
	SIM.task.wait(0.3)
	open -= mine
	local m = Instance.new("Model")
	for slot, field in pairs(FIELD) do
		local item = KNOWN[field .. tostring(d[field] or "")]
		if item and (slot == "Camisa" or slot == "Calca") then
			local x = Instance.new(field)
			x[field .. "Template"], x.Parent = "rbxassetid://" .. item.Id, m
			return m
		elseif item then
			local x, h, a = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Attachment")
			h.Name, h.Parent, x.Parent = "Handle", x, m
			a.Name, a.CFrame, a.Parent = POINT[slot] or (if item.Name == "Manga1" or item.Name == "Manga5D" then "RightShoulderAttachment" else "LeftShoulderAttachment"), CFrame.new(), h
			return m
		end
	end
	return m
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.frames(360) -- passo fino: 1/60 s
local total = 0
for _ in pairs(KNOWN) do total += 1 end
check(most <= 8 and calls == total, "a loja recebe poucos pedidos ao mesmo tempo, um por peça", most .. " / " .. calls .. " / " .. total)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 976)
SIM.run(2)
SIM.setupClient(p, 1600, 900)
local char = SIM.makeR6(1)
char.Name, char.Parent = "Dono", workspace
p.Character = char
local shirt = Instance.new("Shirt")
shirt.ShirtTemplate, shirt.Parent = "rbxassetid://7", char
local function own(kind) -- acessório do avatar
	local a, h = Instance.new("Accessory"), Instance.new("Part")
	a.AccessoryType, h.Name, h.Parent, a.Parent = kind, "Handle", a, char
	return h
end
local hair, cape = own(Enum.AccessoryType.Hair), own(Enum.AccessoryType.Back)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
local Lutas = require(RS.Modules.Lutas)
local function look(who, id, form) -- confere tudo de um lutador; devolve o que estiver errado
	local suit, wrong, solid = who:FindFirstChild("Traje"), {}, 0
	for _, item in ipairs(GameConfig.RoupaLutadores[id]) do
		if item.Forma and item.Forma ~= (form or "Normal") then continue end -- a do Shinra Banshoman é do sim_shinra
		if item.Slot == "Camisa" or item.Slot == "Calca" then
			local c = who:FindFirstChildOfClass(FIELD[item.Slot])
			if not c or c[c.ClassName .. "Template"] ~= "rbxassetid://" .. item.Id then table.insert(wrong, item.Name) end
		else
			solid += 1
			local part = suit and suit:FindFirstChild(item.Name)
			local weld = part and part:FindFirstChildOfClass("Weld")
			local limb = LIMB[item.Slot] or (if item.Name == "Manga1" or item.Name == "Manga5D" then "Right Arm" else "Left Arm")
			if not weld or not weld.Part0 or weld.Part0.Name ~= limb or part.Anchored or part.CanCollide then table.insert(wrong, item.Name) end
		end
	end
	if not suit or #suit:GetChildren() ~= solid then table.insert(wrong, "sobra " .. (if suit then #suit:GetChildren() else 0) .. "/" .. solid) end
	return table.concat(wrong, " "), solid
end
for _, id in ipairs(SIX) do
	local name = PowerConfig.kit(id).Name
	DM.givePower(p, id)
	DM.equipPower(p, id)
	SIM.frames(120)
	local wrong, solid = look(char, id)
	check(wrong == "" and solid >= 3, name .. ": só a roupa da loja, cada peça no membro certo (" .. solid .. " em 3D)", wrong)
	check(hair.Transparency == 1 and cape.Transparency == 1, name .. ": o cabelo e a capa do avatar não atravessam a roupa")
	local copy = char:Clone()
	Lutas.dress(copy, id, true)
	check(look(copy, id) == "", name .. ": a janela de poderes mostra a mesma roupa", look(copy, id))
end
-- Luffy: no Gear 5 entra a roupa branca e no fim volta o casaco vermelho
DM.equipPower(p, "MolaRubra")
SIM.frames(120)
p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.Awakening.Gear5Duration)
p:SetAttribute("Awakened", true)
SIM.frames(60)
check(look(char, "MolaRubra") == "", "no começo da cena do Gear 5 ele ainda está de casaco vermelho", look(char, "MolaRubra"))
SIM.frames(120)
check(look(char, "MolaRubra", "Desperto") == "", "no meio da cena entra a skin 3D do Gear 5, cada peça no membro certo", look(char, "MolaRubra", "Desperto"))
check(char.Traje:FindFirstChild("Casaco") == nil and char.Traje:FindFirstChild("Cabelo") == nil and hair.Transparency == 1, "o casaco vermelho e o chapéu saem")
check(char:FindFirstChildOfClass("Shirt").ShirtTemplate == "" and char.Head.Color == GameConfig.PeleDesperta.MolaRubra, "o peito aberto não mostra a camisa do avatar e a pele combina com as peças")
local Nuvem = require(RS.Modules.NuvemGear5)
check(Nuvem.has(char) and #char.NuvemGear5:GetChildren() == Nuvem.Half * 2 + 10, "a nuvem e as mechas do cabelo aparecem", char:FindFirstChild("NuvemGear5") and #char.NuvemGear5:GetChildren())
p:SetAttribute("Awakened", false)
SIM.frames(120)
check(not Nuvem.has(char) and char:FindFirstChild("NuvemGear5") == nil, "no fim a nuvem some sem deixar peça")
check(look(char, "MolaRubra") == "", "no fim do Gear 5 volta o casaco vermelho com o chapéu", look(char, "MolaRubra"))
DM.givePower(p, "Vendaval")
DM.equipPower(p, "Vendaval")
SIM.frames(120)
check(#(char:FindFirstChild("Traje") and char.Traje:GetChildren() or {}) == 0 and shirt.ShirtTemplate == "rbxassetid://7" and char:FindFirstChildOfClass("Pants") == nil and hair.Transparency == 0 and cape.Transparency == 0, "trocou de lutador: a roupa do jogador volta igual")
print("RESULTADO ROUPAS: " .. ok .. " OK, " .. bad .. " FALHAS, " .. #SIM.errors .. " erros de script")
for i = 1, math.min(6, #SIM.errors) do print("  ERRO " .. tostring(SIM.errors[i])) end
