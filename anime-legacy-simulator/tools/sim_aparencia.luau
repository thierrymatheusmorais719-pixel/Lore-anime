-- Testes da página APARÊNCIA: servidor REAL (guardar, conferir, vestir), roupa do lutador (Lutas) e modelo do Goku no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Config = require(RS.Modules.AparenciaConfig)
local Aparencia = require(SSS.Social.Aparencia)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)

-- 1. AS PEÇAS: toda opção da ficha existe no modelo, sem script
local shelf = RS.Modelos.Aparencia
for _, slot in ipairs(Config.Slots) do
	if slot.Kind == "Peca" then
		local fine = true
		for _, name in ipairs(slot.Models) do
			local m = shelf[slot.Id]:FindFirstChild(name)
			fine = fine and m ~= nil and m:FindFirstChildWhichIsA("BasePart") ~= nil
		end
		check(fine, slot.Id .. ": as " .. #slot.Models .. " opções têm modelo")
	end
end
local scripts, low = 0, 9
for _, d in ipairs(shelf:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then scripts += 1 end
	if d:IsA("BasePart") and d.Name == "Head" then low = math.min(low, d.CFrame.Position.Y) end
end
check(scripts == 0 and low > -1, "nenhum script, e nada preso na cabeça fica abaixo dela", low)
check(Config.encode(Config.decode("Cabelo=2,Olhos=99,Xis=1,Barba=3,Pele=0")) == "Cabelo=2,Barba=3", "texto salvo com opção que não existe é limpo", Config.encode(Config.decode("Cabelo=2,Olhos=99,Xis=1,Barba=3,Pele=0")))

-- 2. O CORPO
local function doll(mesh)
	local b = SIM.makeR6(1)
	local shirt, tones, hat, face = Instance.new("Shirt"), Instance.new("BodyColors"), Instance.new("Accessory"), Instance.new("Decal")
	shirt.ShirtTemplate, tones.HeadColor3 = "rbxassetid://1", Color3.new(1, 0, 0)
	hat.Name, hat.AccessoryType, face.Name = "CabeloDoAvatar", Enum.AccessoryType.Hair, "face"
	local h = Instance.new("Part") h.Name, h.Parent = "Handle", hat
	for _, x in ipairs({ shirt, tones, hat }) do x.Parent = b end
	for _, x in ipairs(b.Head:GetChildren()) do if x:IsA("Decal") or x:IsA("SpecialMesh") then x:Destroy() end end
	face.Parent = b.Head
	if mesh then local m = Instance.new("SpecialMesh") m.MeshType, m.Parent = Enum.MeshType.Head, b.Head end
	local hook = Instance.new("Attachment") hook.Name, hook.CFrame, hook.Parent = "HatAttachment", CFrame.new(0, 0.6, 0), b.Head
	b.Parent = workspace
	return b
end
local function parts(b)
	local n = 0
	for _, d in ipairs(b:GetDescendants()) do n += 1 end
	return n
end
local body = doll(true)
body.Head.Color = Color3.new(1, 0, 0)
local before = parts(body)
local look = Config.decode("Cabelo=1,Barba=7,CorCabelo=6,Olhos=5,Boca=1,Camisa=2,Calca=1,Costas=3,Pele=4,Raca=2,Chapeu=1")
Aparencia.apply(body, look)
local hair = body:FindFirstChild("AparenciaCabelo")
check(hair and hair:IsA("Accessory") and body:FindFirstChild("CabeloDoAvatar") == nil, "o cabelo escolhido entra e o do avatar sai")
local handle = hair.Handle
local red = Config.slot("CorCabelo").Colors[6]
check(handle.Color == red and body.AparenciaBarba.Handle.Color == red, "cabelo e barba na cor escolhida")
local w = handle:FindFirstChildOfClass("Weld")
local a = handle:FindFirstChild("HatAttachment")
local byWeld, byHook = w.C0.Position, (body.Head.HatAttachment.CFrame * a.CFrame:Inverse()).Position
check((byWeld - byHook).Magnitude < 1e-3, "o encaixe do Roblox e a solda dão no mesmo lugar", (byWeld - byHook).Magnitude)
check(body.Head:FindFirstChild("face") == nil and body.Head.AparenciaOlhos.Texture == "rbxassetid://9508627651" and body.Head.AparenciaBoca ~= nil and body.Head:FindFirstChild("AparenciaNariz") == nil, "olhos e boca novos no lugar do rosto")
check(body.Head.Color == Config.slot("Pele").Colors[4] and body.BodyColors.HeadColor3 == Config.slot("Pele").Colors[4], "a pele muda no corpo todo")
local kinds = {}
for _, x in ipairs(body.Aparencia:GetChildren()) do kinds[x:GetAttribute("Aparencia")] = (kinds[x:GetAttribute("Aparencia")] or 0) + 1 end
check(kinds.Camisa == 5 and kinds.Calca == 2, "camisa com cinco peças e calça com duas", tostring(kinds.Camisa) .. " / " .. tostring(kinds.Calca))
local loose = 0
for _, d in ipairs(body:GetDescendants()) do
	if d:IsA("BasePart") and (d:FindFirstAncestor("Aparencia") or d:FindFirstAncestorWhichIsA("Accessory")) and (d.Anchored or d.CanCollide or not d.Massless) then loose += 1 end
end
check(loose == 0, "nenhuma peça pesa, bate ou prende o personagem", loose)

-- 3. JUNTO COM A ROUPA DO LUTADOR E COM O MODELO DO GOKU
local p = SIM.addPlayer("Estiloso", 977)
SIM.run(2)
SIM.setupClient(p, 1600, 900)
local Lutas = require(RS.Modules.Lutas)
local function limbs(model)
	local on = {}
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("Weld") and d.Part0 then on[d.Part0.Name] = (on[d.Part0.Name] or 0) + 1 end end
	return on
end
local plain = doll(true)
local free, mine = limbs(Lutas.dress(plain, "Moncao")), limbs(Lutas.dress(body, "Moncao"))
check(free.Torso and free["Right Arm"] and free.Head and not mine.Torso and not mine["Right Arm"] and not mine["Right Leg"] and not mine.Head, "a camisa, a calça e o cabelo escolhidos valem mais que a roupa do lutador")
Lutas.strip(body) Lutas.dress(body, "Zenite")
check(body.Aparencia:FindFirstChildWhichIsA("BasePart").Transparency == 1 and handle.Transparency == 1, "com o Goku equipado, só aparece o modelo do Goku")
local new = Color3.fromRGB(10, 20, 30)
body.BodyColors.HeadColor3 = new -- o servidor troca a pele com o Goku no corpo
Lutas.strip(body)
check(body.BodyColors.HeadColor3 == new and body.Aparencia:FindFirstChildWhichIsA("BasePart").Transparency == 0 and handle.Transparency == 0, "ao tirar o Goku a aparência volta, com a cor nova")
Aparencia.strip(body)
check(parts(body) == before and body.Head:FindFirstChild("face") and body:FindFirstChild("CabeloDoAvatar") and string.lower(body.Head.Color:ToHex()) == "ff0000" and body:GetAttribute("AparenciaCabelo") == nil, "voltar ao avatar devolve tudo e não sobra peça", parts(body) .. " / " .. before)
for i = 1, 30 do Aparencia.apply(body, look) end
local many = parts(body)
Aparencia.apply(body, look)
check(parts(body) == many, "trocar muitas vezes não acumula nada", many)
local odd = doll(false) -- cabeça com desenho próprio
Aparencia.apply(odd, Config.decode("Olhos=3"))
check(odd.Head.Transparency == 1 and odd.Head.AparenciaRosto.AparenciaOlhos ~= nil, "cabeça diferente recebe a clássica por cima, com o rosto")
Aparencia.strip(odd)
check(odd.Head.Transparency == 0 and odd.Head:FindFirstChild("AparenciaRosto") == nil, "e volta ao que era")

-- 4. O PEDIDO DO JOGADOR
local me = doll(true)
me.Name = p.Name
p.Character = me
p.CharacterAdded:Fire(me)
SIM.run(1)
local function ask(...) RS.Remotes.AparenciaRequest.OnServerEvent:Fire(p, ...) SIM.run(0.4) end
ask("Cabelo", 2)
check(p:GetAttribute("Aparencia") == "Cabelo=2" and me:FindFirstChild("AparenciaCabelo") ~= nil and p:GetAttribute("AparenciaVez") == 1, "o servidor guarda e veste", p:GetAttribute("Aparencia"))
for _, bad_ in ipairs({ { "Cabelo", 99 }, { "Cabelo", -1 }, { "Cabelo", 1.5 }, { "Cabelo", 0 / 0 }, { "Coroa", 1 }, { "Cabelo", "1" }, { nil, nil }, { "CorCabelo", 0 }, { { Cabelo = 1 }, 1 } }) do ask(bad_[1], bad_[2]) end
check(p:GetAttribute("Aparencia") == "Cabelo=2", "pedido inventado é ignorado", p:GetAttribute("Aparencia"))
p:SetAttribute("Rikudou", true)
SIM.run(1)
ask("Barba", 1)
check(p:GetAttribute("Aparencia") == "Cabelo=2", "no meio de um modo do Naruto a aparência não muda")
p:SetAttribute("Rikudou", nil)
SIM.run(3)
local again = doll(true)
again.Name = p.Name
p.Character = again
p.CharacterAdded:Fire(again)
SIM.run(1)
check(again:FindFirstChild("AparenciaCabelo") ~= nil, "ao nascer de novo, a aparência volta sozinha")
check(DM.get(p).Aparencia == "Cabelo=2", "fica guardada junto com o progresso", DM.get(p).Aparencia)
ask("Limpar", 0)
check(p:GetAttribute("Aparencia") == "" and again:FindFirstChild("AparenciaCabelo") == nil and again:FindFirstChild("CabeloDoAvatar") ~= nil, "voltar ao meu avatar")
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULTADO APARENCIA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
