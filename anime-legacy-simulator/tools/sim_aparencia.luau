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

-- a loja simulada: devolve um boneco com o item pedido, como o Roblox; o número em `broken` falha
local asked, broken = {}, {}
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d)
	local kind = if (tonumber(d.Shirt) or 0) > 0 then "Shirt" elseif (tonumber(d.Pants) or 0) > 0 then "Pants" else nil
	local id = tonumber(if kind then d[kind] else d.HairAccessory or d.BackAccessory or d.FaceAccessory or d.HatAccessory or d.NeckAccessory)
	asked[id] = (asked[id] or 0) + 1
	SIM.task.wait(0.3)
	if broken[id] then error("HTTP 500") end
	if kind then
		local m, x = Instance.new("Model"), Instance.new(kind)
		x[kind .. "Template"], x.Name, x.Parent = "rbxassetid://" .. id, "Loja" .. id, m
		return m
	end
	local m, x, h, w = Instance.new("Model"), Instance.new("Accessory"), Instance.new("Part"), Instance.new("Weld")
	h.Name, h.Parent, w.Parent, x.Name, x.Parent = "Handle", x, h, "Loja" .. id, m
	local skin = Instance.new("SpecialMesh") skin.TextureId, skin.Parent = "rbxassetid://1", h
	return m
end
SIM.classMethods.Humanoid.AddAccessory = function(self, x) x.Parent = self.Parent end

-- 1. AS PEÇAS: toda opção da ficha existe no modelo, sem script
local shelf = RS.Modelos.Aparencia
for _, slot in ipairs(Config.Slots) do
	if slot.Models then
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

local seen, twice, flat, solid = {}, 0, true, true
local carved = nil
SIM.task.spawn(function() carved = require(RS.Modules.SeaMesh).pieces(Config.Relief) end)
for _ = 1, 40 do if not carved then SIM.run(1) end end
SIM.task.spawn(Aparencia.load, { Olhos = 49 })
SIM.run(0.2)
for _, slot in ipairs(Config.Slots) do
	for _, id in ipairs(slot.Items or slot.Icons or {}) do
		if seen[id] then twice += 1 end
		seen[id] = true
	end
	for i, name in ipairs(slot.Meshes or {}) do
		local p = carved[name]
		solid = solid and p ~= nil and p.part:IsA("MeshPart") and Config.mesh(slot, i + #(slot.Icons or {})) == name and p.size.Magnitude < 1.6 and p.center.Z < -0.3
		if slot.Id == "Olhos" then
			solid = solid and carved[name .. "Palpebra"] ~= nil and slot.Tones[i] ~= nil and Config.iris({}, slot, i + #slot.Icons) == slot.Tones[i] and Config.iris({ CorOlhos = 3 }, slot, i + #slot.Icons) == Config.slot("CorOlhos").Colors[3]
		end
	end
	if slot.Lids then
		flat = flat and #slot.Lids == #slot.Icons
		for _, e in ipairs(slot.Lids) do flat = flat and #e == 5 and e[1] < 110 and e[2] > 130 and e[3] > 60 and e[3] < 130 and e[4] < 95 and e[5] < 62 end
	end
	local order, all = Config.order(slot), {}
	for _, i in ipairs(order) do all[i] = true end
	flat = flat and #order == Config.count(slot) + (if slot.None then 1 else 0) and all[1] and all[Config.count(slot)]
end
check(solid, "todo relevo do rosto existe, fica na frente da cabeça, e todo olho tem pálpebra e cor")
check(Config.slot("RostoTodo") == nil and Config.encode(Config.decode("RostoTodo=3,Boca=2")) == "Boca=2", "o rosto pronto saiu, e quem tinha um salvo não perde o resto")
check(twice == 0, "nenhuma opção repetida", twice)
check(flat, "toda imagem com olhos diz onde eles ficam, e a página mostra todas as opções uma vez")
local hairs, faces, eyes = Config.count(Config.slot("Cabelo")), Config.count(Config.slot("Sobrancelha")), Config.count(Config.slot("Olhos"))
print("        cabelos " .. hairs .. ", sobrancelhas " .. faces .. ", olhos " .. eyes .. ", bocas " .. Config.count(Config.slot("Boca")))
check(Config.item(Config.slot("Cabelo"), 4) == nil and Config.item(Config.slot("Cabelo"), 5) == 74833836590761, "os quatro cabelos antigos continuam nos mesmos números")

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
check(body.Head:FindFirstChild("face") == nil and body.Head.AparenciaOlhos.Texture == "rbxassetid://9508627651" and body.Head.AparenciaBoca ~= nil and body.Head:FindFirstChild("AparenciaNariz") == nil and body.Head:FindFirstChild("AparenciaSobrancelha") == nil, "olhos e boca novos no lugar do rosto")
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
local free, mine = limbs(Lutas.dress(plain, "LanternaFesta")), limbs(Lutas.dress(body, "LanternaFesta"))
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

-- as pálpebras: no lugar dos olhos, do lado certo, fechando e abrindo
do
	local Palpebra = require(RS.Modules.Palpebra)
	local one = doll(true)
	Aparencia.apply(one, Config.decode("Olhos=12"))
	local lids = one.Head:FindFirstChild("Palpebras")
	check(one.Head.AparenciaOlhos:IsA("Decal") and lids and #lids:GetChildren() == 2 and lids.Palpebra:IsA("MeshPart"), "olhos de imagem têm duas pálpebras lisas")
	local all, cfs = __MOCK_SOLVE(one)
	local a = cfs[one.Head]:Inverse() * cfs[lids:GetChildren()[1]]
	check(a.Position.X > 0.2 and a.Position.Y > 0.1 and a.Position.Z < -0.5 and a.LookVector.Z < -0.7 and a.LookVector.X > 0.1, "a pálpebra fica na frente da cabeça, virada para fora", a.Position)
	local rim = a * CFrame.new(0, 0, -lids:GetChildren()[1].Size.Z / 2)
	local out = Vector3.new(rim.Position.X, 0, rim.Position.Z).Magnitude
	check(out > 0.6 and out < 0.625, "a folha encosta na cabeça, sem relevo", out)
	local mesh = lids:GetChildren()[1]
	local full0 = mesh:GetAttribute("Cheia").Y
	check(mesh.Transparency == 1, "aberta, ela some")
	Palpebra.set(lids, 0.5)
	local top = mesh.Weld.C0.Position.Y + mesh.Size.Y / 2
	Palpebra.set(lids, 1)
	check(math.abs(top - mesh.Weld.C0.Position.Y - full0 / 2) < 1e-4 and math.abs(mesh.Size.Y - full0) < 1e-6 and mesh.Transparency == 0, "ela desce de cima para baixo até fechar", top)
	Palpebra.set(lids, 0)
	for _, s in ipairs(GAME.client) do
		if s.Name == "PiscaClient" then SIM.runScript(s) end
	end
	workspace.CurrentCamera.CFrame = CFrame.new(one.Head.Position + Vector3.new(0, 0, -10))
	local function watch(seconds)
		local n, was = 0, 0
		for _ = 1, seconds * 30 do
			SIM.frames(1, 1 / 30)
			local now = 1 - mesh.Transparency
			if now > 0 and was == 0 then n += 1 end
			was = now
		end
		return n
	end
	local n = watch(20)
	check(n >= 3 and n <= 12, "pisca sozinho de tempos em tempos", n)
	one.Head.Color = Color3.new(0, 1, 0)
	watch(8)
	check(lids.Palpebra.Color == one.Head.Color, "a pálpebra acompanha a cor da pele")
	one.Humanoid.Health = 0
	SIM.frames(9, 1 / 30)
	check(mesh.Transparency == 0 and math.abs(mesh.Size.Y - full0) < 1e-6, "caiu: olhos fechados")
	one.Humanoid.Health = 100
	one.Head.AparenciaOlhos.Transparency = 1
	SIM.frames(15, 1 / 30)
	check(watch(8) == 0, "com outro olhar por cima do rosto, não pisca")
	one.Head.AparenciaOlhos.Transparency = 0
	workspace.CurrentCamera.CFrame = CFrame.new(0, 0, 900)
	check(watch(8) == 0, "de longe, não gasta nada")
	workspace.CurrentCamera.CFrame = CFrame.new(one.Head.Position + Vector3.new(0, 0, -10))
	Aparencia.apply(one, {})
	check(not one:FindFirstChild("Palpebras", true) and one.Head:FindFirstChild("face"), "ao tirar o rosto as pálpebras saem junto")
	-- os olhos desenhados: peças separadas, cor própria, a mesma piscada
	local look3 = {}
	Config.choose(look3, "Olhos", 49)
	check(look3.Sobrancelha == 1, "olho desenhado escolhido traz uma sobrancelha")
	Config.choose(look3, "Sobrancelha", 0) Config.choose(look3, "Olhos", 50)
	check(look3.Sobrancelha == 0, "quem tirou a sobrancelha não ganha outra ao trocar de olho")
	Aparencia.apply(one, Config.decode("Olhos=49,CorOlhos=6,Boca=15,Sobrancelha=2,CorCabelo=6"))
	local h = one.Head
	check(h.AparenciaOlhos:IsA("MeshPart") and h.AparenciaOlhosIris.Color == Config.slot("CorOlhos").Colors[6] and h.AparenciaBoca:IsA("MeshPart") and h.AparenciaSobrancelha.Color == Config.slot("CorCabelo").Colors[6], "olhos, íris, boca e sobrancelha são peças separadas, cada uma na sua cor")
	local lid, eyeW = h.Palpebras.Traco, h.AparenciaOlhos.Weld
	local spot = select(2, __MOCK_SOLVE(one))
	local eye = spot[h]:Inverse() * spot[h.AparenciaOlhos]
	check(#h.Palpebras:GetChildren() == 1 and lid.Transparency == 1 and eye.Position.Z < -0.4 and math.abs(eye.Position.X) < 0.02, "um traço para os dois olhos, escondido enquanto abertos", eye.Position)
	local full, was0 = h.AparenciaOlhos.Size, eyeW.C0.Position
	Palpebra.set(h.Palpebras, 0.5)
	check(math.abs(h.AparenciaOlhos.Size.Y - full.Y / 2) < 1e-4 and math.abs(h.AparenciaOlhosIris.Size.Y / h.AparenciaOlhosIris:GetAttribute("Cheia").Y - 0.5) < 1e-4 and lid.Transparency == 1 and eyeW.C0.Position.Y < was0.Y, "no meio da piscada o olho e a íris achatam juntos, para baixo")
	Palpebra.set(h.Palpebras, 1)
	check(lid.Transparency == 0 and eyeW.C0.Position.Z > was0.Z + 0.1, "fechado, fica só o traço")
	Palpebra.set(h.Palpebras, 0)
	check((h.AparenciaOlhos.Size - full).Magnitude < 1e-4 and (eyeW.C0.Position - was0).Magnitude < 1e-4 and lid.Transparency == 1, "e volta igual")
	local blinks, was = 0, 1
	for _ = 1, 600 do SIM.frames(1, 1 / 30) if lid.Transparency == 0 and was == 1 then blinks += 1 end was = lid.Transparency end
	check(blinks >= 3 and blinks <= 12, "e pisca sozinha", blinks)
	Aparencia.apply(one, Config.decode("Boca=1"))
	check(h.AparenciaBoca:IsA("Decal") and h.AparenciaOlhos:IsA("MeshPart") and h.AparenciaSobrancelha:IsA("MeshPart"), "só a boca escolhida: o rosto não fica sem olhos nem sobrancelha")
	one:Destroy()
end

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
-- cabelo da loja
local ids = Config.slot("Cabelo").Items
ask("Cabelo", 5)
SIM.run(0.5)
local bought = me:FindFirstChild("AparenciaCabelo")
check(bought and bought.AccessoryType == Enum.AccessoryType.Hair and bought.Handle:FindFirstChildOfClass("Weld") == nil and me:FindFirstChild("CabeloDoAvatar") == nil and asked[ids[1]] == 1, "o cabelo da loja entra no lugar do meu")
ask("Cabelo", 6) ask("Cabelo", 5)
SIM.run(1)
local worn = 0
for _, x in ipairs(me:GetChildren()) do if x.Name == "AparenciaCabelo" then worn += 1 end end
check(worn == 1 and asked[ids[1]] == 1 and p:GetAttribute("Aparencia") == "Cabelo=5", "trocar rápido deixa só o último, e cada cabelo é pedido uma vez", worn)
broken[ids[3]] = true
ask("Cabelo", 7)
SIM.run(1)
check(me:FindFirstChild("AparenciaCabelo") == nil and me:FindFirstChild("CabeloDoAvatar") ~= nil, "se a loja falha, volta o cabelo do avatar")
ask("Olhos", 12) ask("Boca", 14)
check(me.Head:FindFirstChild("AparenciaOlhos") and me.Head:FindFirstChild("AparenciaBoca"), "olhos e boca novos")
ask("RostoTodo", 2)
check(me.Head:FindFirstChild("AparenciaBoca") ~= nil, "pedido de rosto pronto é ignorado")
-- camisa e calça da loja: a roupa comum do Roblox, uma só de cada
do
	local tops, legs = Config.slot("Camisa").Items, Config.slot("Calca").Items
	local function count(class) local n, last = 0, nil for _, x in ipairs(me:GetChildren()) do if x:IsA(class) then n += 1 last = x end end return n, last end
	local mineShirt = me:FindFirstChildOfClass("Shirt")
	ask("Camisa", 5) ask("Calca", 3)
	SIM.run(1.5)
	local n, shirt = count("Shirt")
	local k, pants = count("Pants")
	check(n == 1 and shirt.ShirtTemplate == "rbxassetid://" .. tops[1] and k == 1 and pants.PantsTemplate == "rbxassetid://" .. legs[1] and me:GetAttribute("AparenciaCamisa") and me:GetAttribute("AparenciaCalca"), "camisa e calça da loja entram no lugar das minhas", n .. " / " .. k)
	ask("Camisa", 2)
	SIM.run(1)
	n, shirt = count("Shirt")
	check(n == 1 and shirt == mineShirt and me:FindFirstChild("Aparencia") ~= nil and count("Pants") == 1, "a camisa 3D do arquivo troca de lugar com a da loja, e a calça fica")
	broken[tops[2]] = true
	ask("Camisa", 6)
	SIM.run(1)
	check(select(2, count("Shirt")) == mineShirt and me:FindFirstChild("Aparencia") == nil, "se a camisa não carrega, fica a do avatar")
	ask("Camisa", 4 + #tops) ask("Calca", 2 + #legs)
	SIM.run(1.5)
	n, shirt = count("Shirt")
	check(n == 1 and shirt.ShirtTemplate == "rbxassetid://" .. tops[#tops], "a última camisa da lista também veste")
	ask("Camisa", 5 + #tops)
	check(Config.decode(p:GetAttribute("Aparencia")).Camisa == 4 + #tops, "camisa que não existe é ignorada")
	ask("Camisa", 0) ask("Calca", 0)
	SIM.run(0.5)
	check(select(2, count("Shirt")) == mineShirt and count("Pants") == 0, "ao tirar, a minha camisa volta")
end
-- acessórios da loja: cada um tira só o do mesmo tipo, e o do avatar volta
do
	local KIND = { Costas = "Back", Mascara = "Face", Cabeca = "Hat", Chapeu = "Neck" }
	local fine, back = true, true
	for id, kind in pairs(KIND) do
		local old = Instance.new("Accessory")
		old.Name, old.AccessoryType, old.Parent = "Meu" .. kind, Enum.AccessoryType[kind], me
		local slot = Config.slot(id)
		ask(id, Config.count(slot))
		SIM.run(1)
		local new = me:FindFirstChild("Aparencia" .. id)
		fine = fine and new ~= nil and new.AccessoryType == Enum.AccessoryType[kind] and asked[slot.Items[#slot.Items]] == 1 and old.Parent == nil
	end
	check(fine, "capa, máscara, chapéu e cachecol da loja entram no lugar dos meus")
	local Lutas = require(game:GetService("ReplicatedStorage").Modules.Lutas)
	Lutas.dress(me, "Vendaval")
	check(me.AparenciaCabeca.Handle.Transparency == 0, "a bandana escolhida continua com o cabelo do lutador")
	Lutas.strip(me)
	for id, kind in pairs(KIND) do ask(id, 0) SIM.run(0.4) end
	for id, kind in pairs(KIND) do
		local old = me:FindFirstChild("Meu" .. kind)
		back = back and old ~= nil and me:FindFirstChild("Aparencia" .. id) == nil
		if old then old:Destroy() end
	end
	check(back, "e os meus voltam")
end
-- a cor em cabelo da loja: a imagem sai e a forma fica na cor
ask("Cabelo", 6)
SIM.run(1)
me.AparenciaCabelo.Handle.Color = Color3.new(1, 1, 1)
ask("CorCabelo", 13)
SIM.run(1)
check(me.AparenciaCabelo.Handle.Color == Config.slot("CorCabelo").Colors[13] and me.AparenciaCabelo.Handle.SpecialMesh.TextureId == "", "o cabelo da loja muda de cor", tostring(me.AparenciaCabelo.Handle.Color))
ask("CorCabelo", 0)
SIM.run(1)
check(me.AparenciaCabelo.Handle.SpecialMesh.TextureId == "rbxassetid://1", "Natural devolve a cor da loja")
ask("Limpar", 0) ask("Cabelo", 2)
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
