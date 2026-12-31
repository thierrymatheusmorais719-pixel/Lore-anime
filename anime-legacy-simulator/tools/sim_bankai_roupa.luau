-- Testes da roupa do Ichigo (Umbral) que vem da loja do Roblox: uniforme no normal, casaco no Despertar, cabelo nas duas. Servidor REAL e cliente REAL, loja simulada.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local SPOT = { Cabelo = "HairAttachment", Manga1 = "RightShoulderAttachment", Manga2 = "LeftShoulderAttachment", Peito = "BodyFrontAttachment", Hakama = "WaistCenterAttachment", Casaco = "BodyBackAttachment" }
local FIELD = { Cabelo = "HairAccessory", Manga = "ShouldersAccessory", Frente = "FrontAccessory", Cintura = "WaistAccessory", Costas = "BackAccessory", Camisa = "Shirt", Calca = "Pants" }
local KNOWN, IDS = {}, {}
for _, item in ipairs(GameConfig.RoupaLutadores.Umbral) do KNOWN[tostring(item.Id)] = item IDS[item.Name] = item.Id end
local wrong = {}
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d)
	SIM.task.wait(0.3)
	local m = Instance.new("Model")
	for id, item in pairs(KNOWN) do
		if tostring(d[FIELD[item.Slot]] or "") == id then
			if item.Slot == "Camisa" or item.Slot == "Calca" then
				local x = Instance.new(FIELD[item.Slot])
				x[x.ClassName .. "Template"], x.Parent = "rbxassetid://" .. id, m
				return m
			end
			local x, h, a = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Attachment")
			h.Name, h.Parent, x.Parent = "Handle", x, m
			a.Name, a.CFrame, a.Parent = SPOT[item.Name], CFrame.new(), h
			return m
		end
	end
	return m
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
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
DM.givePower(p, "Umbral") DM.givePower(p, "Vendaval") DM.equipPower(p, "Umbral")
SIM.frames(300)
local function worn(who)
	local list = {}
	for _, d in ipairs(who:FindFirstChild("Traje") and who.Traje:GetChildren() or {}) do
		local w = d:FindFirstChildOfClass("Weld")
		table.insert(list, d.Name .. ">" .. (w and w.Part0 and w.Part0.Name or "?"))
	end
	table.sort(list)
	return table.concat(list, " ")
end
local NORMAL = "Cabelo>Head Hakama>Torso Manga1>Right Arm Manga2>Left Arm Peito>Torso"
local AWAKE = "Cabelo>Head Casaco>Torso Manga1>Right Arm Manga2>Left Arm"
check(worn(char) == NORMAL, "no normal: uniforme, mangas e cabelo, cada um no membro certo", worn(char))
check(hair.Transparency == 1 and cape.Transparency == 1, "o cabelo e a capa do avatar somem")
local pants = char:FindFirstChildOfClass("Pants")
check(shirt.ShirtTemplate == "rbxassetid://" .. IDS.Camisa and pants and pants.PantsTemplate == "rbxassetid://" .. IDS.Calca, "camisa e calça por baixo")
local copy = char:Clone()
require(RS.Modules.Lutas).dress(copy, "Umbral", true)
check(worn(copy) == NORMAL, "a janela de poderes mostra a mesma roupa", worn(copy))
p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime("Umbral"))
p:SetAttribute("Awakened", true)
SIM.frames(180)
check(worn(char) == NORMAL, "no começo da cena ainda é o uniforme", worn(char))
SIM.frames(40)
check(worn(char) == AWAKE, "na troca da espada entra o casaco da Bankai", worn(char))
check(hair.Transparency == 1, "o cabelo do avatar continua escondido")
p:SetAttribute("Awakened", false)
SIM.frames(20)
check(worn(char) == NORMAL, "acabou o Despertar: volta o uniforme", worn(char))
p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime("Umbral"))
p:SetAttribute("Awakened", true)
SIM.frames(60)
p:SetAttribute("Awakened", false)
SIM.frames(240)
check(worn(char) == NORMAL, "Despertar cortado no meio da cena não deixa o casaco", worn(char))
char:SetAttribute("AparenciaCabelo", true)
DM.equipPower(p, "Vendaval") SIM.frames(60) DM.equipPower(p, "Umbral") SIM.frames(120)
check(not worn(char):find("Cabelo") and hair.Transparency == 0, "quem escolheu cabelo na página APARÊNCIA fica com o dele", worn(char))
char:SetAttribute("AparenciaCabelo", nil)
DM.equipPower(p, "Vendaval")
SIM.frames(120)
check(worn(char) == "" and shirt.ShirtTemplate == "rbxassetid://7" and char:FindFirstChildOfClass("Pants") == nil and hair.Transparency == 0 and cape.Transparency == 0, "trocou de lutador: tudo do jogador volta igual", worn(char))
print(string.format("RESULTADO ROUPA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO: " .. e) end
