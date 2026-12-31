-- Testes da roupa do Sukuna (Ruptura) que vem da loja do Roblox: servidor REAL e cliente REAL no simulador, com a loja simulada.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local list = GameConfig.RoupaLutadores.Ruptura
local asked, late = {}, list[3].Id -- esta manga falha na primeira vez
local SPOT = { [list[1].Id] = "BodyBackAttachment", [list[2].Id] = "RightShoulderAttachment", [list[3].Id] = "LeftShoulderAttachment" }
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d, rig)
	local kind = if (tonumber(d.Shirt) or 0) > 0 then "Shirt" elseif (tonumber(d.Pants) or 0) > 0 then "Pants" else nil
	local id = tonumber(if kind then d[kind] else if d.ShouldersAccessory and d.ShouldersAccessory ~= "" then d.ShouldersAccessory else d.BackAccessory)
	asked[id or 0] = (asked[id or 0] or 0) + 1
	SIM.task.wait(0.3)
	if id == late and asked[id] == 1 then error("HTTP 500") end
	local m = Instance.new("Model")
	if kind then
		local x = Instance.new(kind)
		x[kind .. "Template"], x.Parent = "rbxassetid://" .. id, m
		return m
	end
	local x, h, w, a = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Weld"), Instance.new("Attachment")
	h.Name, h.Parent, w.Parent, x.Parent = "Handle", x, h, m
	a.Name, a.CFrame, a.Parent = SPOT[id or 0] or "HairAttachment", CFrame.new(0, 0.2, 0.1), h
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
local char = SIM.makeR6(1) -- o corpo simples do simulador não tem os membros
char.Name, char.Parent = "Dono", workspace
p.Character = char
local shirt, cape, handle = Instance.new("Shirt"), Instance.new("Accessory"), Instance.new("Part")
shirt.ShirtTemplate, shirt.Parent = "rbxassetid://7", char
cape.AccessoryType, handle.Name, handle.Parent, cape.Parent = Enum.AccessoryType.Back, "Handle", cape, char
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "Ruptura") DM.givePower(p, "Vendaval") DM.equipPower(p, "Ruptura")
SIM.frames(240)
local function suit(who) return who:FindFirstChild("Traje") end
local function count(who) local s = suit(who) return if s then #s:GetChildren() else 0 end
local function clean(who) -- nada da roupa antiga (espadas e anéis)
	for _, d in ipairs(suit(who) and suit(who):GetChildren() or {}) do if string.sub(d.Name, 1, 5) == "Lutas" then return false end end
	return true
end
check(char:FindFirstChild("Torso") ~= nil, "o corpo é R6")
check(clean(char), "a roupa antiga não existe mais")
check(count(char) == 2, "o kimono e a manga que chegou estão no corpo", count(char))
SIM.run(60)
check(count(char) == 3, "a manga que falhou é pedida de novo e entra", count(char))
check(asked[late] == 2 and asked[list[1].Id] == 1, "cada peça é pedida só o necessário", asked[late])
local host = {}
for _, d in ipairs(suit(char):GetChildren()) do local w = d:FindFirstChildOfClass("Weld") host[d.Name] = w and w.Part0 and w.Part0.Name check(not d.Anchored and not d.CanCollide and w ~= nil and d.Transparency == 0, d.Name .. " solto, sem colisão e preso") end
check(host.Kimono == "Torso" and host.Manga1 == "Right Arm" and host.Manga2 == "Left Arm", "cada peça no membro certo")
local kimono = suit(char).Kimono
local at = kimono:FindFirstChildOfClass("Weld").C0.Position
local hook = char.Torso:FindFirstChild("BodyBackAttachment")
local want = (hook and hook.Position or Vector3.new(0, 0, 0.5)) - Vector3.new(0, 0.2, 0.1)
check((at - want).Magnitude < 0.01, "o encaixe das costas bate com o do acessório", at)
local pants = char:FindFirstChildOfClass("Pants")
check(shirt.ShirtTemplate == "rbxassetid://" .. list[4].Id and pants and pants.PantsTemplate == "rbxassetid://" .. list[5].Id, "a camisa e a calça do kimono estão por baixo")
check(handle.Transparency == 1, "a capa do avatar some enquanto isso")
local copy = char:Clone()
require(RS.Modules.Lutas).dress(copy, "Ruptura", true)
check(count(copy) == 3, "a janela de poderes também mostra o kimono", count(copy))
require(RS.Modules.Lutas).dress(copy, "Vendaval", true)
check(count(copy) == 0 and copy:FindFirstChildOfClass("Shirt").ShirtTemplate == "rbxassetid://7" and copy:FindFirstChildOfClass("Pants") == nil, "e outro lutador na janela não fica com ele")
DM.equipPower(p, "Vendaval")
SIM.frames(120)
check(count(char) == 0 and shirt.ShirtTemplate == "rbxassetid://7" and char:FindFirstChildOfClass("Pants") == nil and handle.Transparency == 0, "trocou de lutador: a roupa do jogador volta igual")
char:SetAttribute("AparenciaCamisa", true)
DM.equipPower(p, "Ruptura")
SIM.frames(120)
check(count(char) == 0 and shirt.ShirtTemplate == "rbxassetid://7" and char:FindFirstChildOfClass("Pants") ~= nil, "quem escolheu camisa na página APARÊNCIA fica com a dele")
char:SetAttribute("AparenciaCamisa", nil)
DM.equipPower(p, "Vendaval") SIM.frames(60) DM.equipPower(p, "Ruptura") SIM.frames(120)
check(count(char) == 3, "vestir de novo não duplica", count(char))
print(string.format("RESULTADO KIMONO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO: " .. e) end
