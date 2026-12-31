-- Testes do pedido "Gear 5": chão de borracha, cena de 7 s, guardião de ossos, golpes próprios dos doze, poderes aposentados e nomes.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local GameConfig, PowerConfig, AudioConfig = require(M.GameConfig), require(M.PowerConfig), require(M.AudioConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local a = SIM.addPlayer("Elastico", 951)
SIM.run(2)
SIM.setupClient(a, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(300)
print("NOMES E PODERES")
local NAMES = { Vendaval = "Naruto", ArcoVoltaico = "Sasuke", Umbral = "Ichigo", Moncao = "Zoro", MolaRubra = "Luffy", RastroSolar = "Shinra", Fornalha = "Benimaru", Zenite = "Goku", Estuario = "Tanjiro", Paralaxe = "Gojo", Ruptura = "Sukuna", Penumbra = "Sung Jinwoo" }
for id, name in pairs(NAMES) do
	local p = GameConfig.getPower(id)
	check(p ~= nil and p.Name == name, id .. ": o nome do arquivo do dono continua", p and p.Name)
end
check(GameConfig.getPower("GuerraIndigo") ~= nil, "o Madara continua no jogo")
for _, id in ipairs({ "InfinitoCeleste", "CeifaLunar", "RegenteCrepusculo" }) do
	check(GameConfig.getPower(id) == nil, id .. ": saiu do jogo")
end
game:GetService("DataStoreService"):GetDataStore(GameConfig.DataStoreName):UpdateAsync("Player_952", function()
	return { OwnedPowers = { AuraIniciante = true, CeifaLunar = true, ChamaAzul = true }, EquippedPower = "CeifaLunar", Ki = 77 }
end)
local saved = SIM.addPlayer("Antigo", 952)
SIM.run(3)
local old = DM.get(saved)
check(old.OwnedPowers.CeifaLunar == nil and old.OwnedPowers.ChamaAzul and GameConfig.getPower(old.EquippedPower) ~= nil and old.Ki == 77, "quem tinha salvo um poder que saiu não perde o resto", old.EquippedPower)
print("GOLPES PRÓPRIOS")
local Marcas, Lutas = require(M.LutasMarcas), require(M.Lutas)
local fx = workspace:FindFirstChild("LocalFx")
local seen = {}
for id in pairs(NAMES) do
	local art = Lutas.Arts[id]
	local k = PowerConfig.kit(id).Abilities[1]
	check(art and (type(art.Vfx[k.Id]) == "function" or Marcas.extra(k.Id) ~= nil), id .. ": tem desenho próprio")
	local mark = tostring(Marcas.of(PowerConfig.Expansao[id].Index))
	check(not seen[mark], id .. ": desenho diferente dos outros onze")
	seen[mark] = true
end
print("GUARDIÃO DE OSSOS")
local Guard = require(M.GuardiaoOsso)
local rest, blew = #workspace:GetDescendants(), 0
Guard.show(CFrame.new(0, 0, 0), 1, 0.6, 2, function() blew += 1 end)
SIM.frames(40)
check(Guard.count() < 260 and #workspace:GetDescendants() > rest + 30, "aparece inteiro", #workspace:GetDescendants() - rest)
SIM.frames(260)
check(#workspace:GetDescendants() <= rest + 2 and blew == 1, "bate uma vez e some sem deixar peça", #workspace:GetDescendants() - rest)
print("FORMA IMPERFEITA (malha)")
do
	local function find() return workspace:FindFirstChild("Imperfeito", true) end
	task.spawn(Guard.preload)
	SIM.frames(200)
	check(Guard.ready(), "as oito peças da malha carregam")
	local place: any = CFrame.new(40, 0, 0)
	blew = 0
	Guard.show(function() return place end, 1.35, 0.9, 3, function() blew += 1 end)
	SIM.frames(75)
	local m = find()
	check(m and #m:GetChildren() == 14, "aparece com as catorze peças (corpo, arco, flecha e espada)", m and #m:GetChildren())
	local trunk, head, right, left = m.Tronco, m.Cabeca, m.AnteD, m.AnteE
	check(math.abs(trunk.Position.Z) < 3, "as costelas ficam em volta de quem chama", trunk.Position.Z)
	check(right.Position.Z < -0.5 and left.Position.Z < 0, "os dois antebraços vêm para a frente", string.format("%.1f %.1f", right.Position.Z, left.Position.Z))
	check(head.Position.Y > trunk.Position.Y + 5 and head.Position.Y < 24, "crânio acima do tronco", head.Position.Y)
	check(trunk.Transparency < 0.01 and not trunk.CanCollide and not trunk.CanQuery, "visível e sem atrapalhar golpes")
	place = CFrame.new(60, 0, 0)
	SIM.frames(4)
	check(math.abs(trunk.Position.X - 60) < 3, "acompanha quem chama", trunk.Position.X)
	place = nil
	SIM.frames(200)
	check(not find() and blew == 1 and #workspace:GetDescendants() <= rest + 2, "sai junto com quem chama, sem deixar peça", #workspace:GetDescendants() - rest)
end

print("VIGIA DA TEMPESTADE (guardião alado do Sasuke)")
do
	local Vigia, Mesh = require(M.VigiaAlado), require(M.SeaMesh)
	local pieces: any = {}
	task.spawn(function() Vigia.preload() pieces = Mesh.pieces("Vigia") end)
	SIM.frames(240)
	local count = 0
	for _ in pairs(pieces) do count += 1 end
	check(count == 28 and pieces.DAba ~= nil and pieces.ERabo ~= nil and pieces.Olhos ~= nil and pieces.Glow ~= nil and pieces.DBracoB == nil and pieces.EMaoB == nil and pieces.Nucleo ~= nil and pieces.Cabo ~= nil and pieces.Raio ~= nil and pieces.DAsaAlta ~= nil and pieces.EAsaAlta ~= nil, "as 28 peças da malha existem, com dois braços e a saia em seis abas", count)
	local known = {}
	for name in pairs(pieces) do known[name] = true end
	known.DRaio, known.ERaio, known.Voo, known.Giro = true, true, true, true
	local lost = ""
	for id, pose in pairs(Vigia.Poses) do for name in pairs(pose) do if not known[name] then lost ..= id .. "." .. name .. " " end end end
	check(lost == "", "toda pose mexe em peças que existem", lost)
	local before, list = #workspace:GetDescendants(), {}
	local body, here = Instance.new("Model"), CFrame.new(500, 3, 500)
	body.Name = "Dono"
	local hrp = Instance.new("Part")
	hrp.Name, hrp.Anchored, hrp.Size, hrp.CFrame = "HumanoidRootPart", true, V(2, 2, 1), here
	hrp.Parent = body
	body.Parent = workspace
	Vigia.summon(body, function() return here end, 3.2)
	Vigia.strike(body, V(0, 0, -1), { 0.9, 1.52 }, function(i, tip) table.insert(list, { i, tip }) end)
	local giant, below, tall = nil, 0, 0
	for f = 1, 150 do
		SIM.frames(1)
		giant = giant or workspace:FindFirstChild("Vigia", true)
		if giant and f > 45 then
			for _, d in ipairs(giant:GetChildren()) do
				if d:IsA("BasePart") and string.find(d.Name, "Garra") then below = math.min(below, d.Position.Y - d.Size.Y / 2) end
				if d.Name == "Cabelo" and f > 140 then tall = math.max(tall, d.Position.Y + d.Size.Y / 2) end -- de pé, no fim
			end
		end
	end
	check(giant ~= nil and #list == 2 and list[1][1] == 1 and list[2][1] == 2, "dois golpes, um por acerto do servidor", #list)
	check(below > -0.6 * Vigia.Scale and math.abs(tall * 0.28 - 45) < 5, "os pés não afundam e ele tem perto de 45 metros", below .. " / " .. tall * 0.28)
	check(list[2] ~= nil and list[2][2].Z < 500 and math.abs(list[2][2].Y) < 0.9 * Vigia.Scale and math.abs(500 - Vigia.Reach * Vigia.Scale - list[2][2].Z) < 1.2 * Vigia.Scale, "a segunda pancada crava a lâmina no chão, no lugar do alvo", list[2] and ((500 - list[2][2].Z) / Vigia.Scale .. " de alcance, altura " .. list[2][2].Y / Vigia.Scale))
	SIM.frames(240)
	body:Destroy()
	check(#workspace:GetDescendants() <= before + 2, "some sem deixar peça", #workspace:GetDescendants() - before)
	local a
	for _, one in ipairs(PowerConfig.kit("ArcoVoltaico").Awake) do if one.Id == "ArcoVoltaicoAltaC" then a = one end end
	check(a.Name == "Spectral Warrior" and a.Hits == 2 and a.CastTime == 0.9, "o golpe continua com o mesmo nome")
end

print("CENA E CHÃO DE BORRACHA")
local tile = Instance.new("Part")
tile.Name, tile.Anchored, tile.Size, tile.Position, tile.Material = "PisoDeTeste", true, V(160, 2, 160), V(3000, 199, 3000), Enum.Material.Slate
tile.Shape, tile.Transparency, tile.LocalTransparencyModifier = Enum.PartType.Block, 0, 0
tile.CanCollide = true
tile.Parent = workspace
local body = SIM.makeR6(1)
body.Name = "CorpoR6"
if a.Character then a.Character:Destroy() end
body.Parent = workspace
a.Character = body
local root = body.HumanoidRootPart
body:PivotTo(CFrame.new(3000, 203, 3000))
DM.equipPower(a, "MolaRubra")
SIM.frames(20)
local before = body:FindFirstChild("Traje") -- a roupa dele é a da loja do Roblox (tools/sim_roupas_loja.luau); aqui a loja não existe
check(before == nil or (#before:GetChildren() == 0 and before:GetAttribute("Forma") == nil), "fora do Despertar não sobra a roupa feita à mão")
-- o simulador só tem o mar como chão: esta conta põe a laje de teste (no Roblox é o Raycast de verdade)
workspace.Raycast = function(_, from, dir)
	if dir.Y < 0 and from.Y >= 199.9 and from.Y + dir.Y <= 200 and math.abs(from.X - 3000) < 80 and math.abs(from.Z - 3000) < 80 then
		return { Distance = from.Y - 200, Position = V(from.X, 200, from.Z), Normal = V(0, 1, 0), Instance = tile, Material = Enum.Material.Slate }
	end
	return nil
end
local Asset = game:GetService("AssetService")
local create = Asset.CreateEditableMesh
local mesh: any = nil
Asset.CreateEditableMesh = function(...)
	mesh = create(...)
	mesh.at, mesh.home = {}, {}
	local add = mesh.AddVertex
	mesh.AddVertex = function(self, p)
		local id = add(self, p)
		self.at[id], self.home[id] = p, p
		return id
	end
	mesh.GetPosition = function(self, id) return self.at[id] end
	mesh.SetPosition = function(self, id, p) self.at[id] = p end
	return mesh
end
local Anim = require(M.AnimationSystem.R6AnimationController)
Anim.attach(body, a, true)
local hum = body:FindFirstChildOfClass("Humanoid")
hum.Health = 100
workspace.CurrentCamera.CFrame = CFrame.new(3000, 215, 3030)
local function pass(seconds, y, rise)
	for _ = 1, math.floor(seconds * 60) do
		body:PivotTo(CFrame.new(3000, y, 3000))
		root.AssemblyLinearVelocity = V(0, rise, 0)
		Anim.step(1 / 60)
		SIM.frames(1)
	end
end
local function depth() -- o mais fundo e o mais alto da malha, e até onde ela se mexe
	local low, high, far = 0, 0, 0
	for id, p in pairs(mesh and mesh.at or {}) do
		local d = p.Y - mesh.home[id].Y
		low, high = math.min(low, d), math.max(high, d)
		if math.abs(d) > 0.1 then far = math.max(far, math.sqrt(p.X ^ 2 + p.Z ^ 2)) end
	end
	return low, high, far
end
local function trial(name)
	a:SetAttribute("EquippedPower", "MolaRubra")
	a:SetAttribute("Awakened", true)
	pass(0.4, 203, 0)
	return name
end
local function used() -- nomes dos chãos elásticos no mundo
	local n = 0
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == "PisoElastico" or c.Name == "OndasGear5" then n += 1 end
	end
	return n
end
trial()
check(used() == 1 and tile.LocalTransparencyModifier == 1, "Gear 5: o piso vira borracha", used())
pass(7.2, 203, 0) -- a cena
local calm = depth()
check(calm < -0.2 and calm > -1.2, "parado, só cede embaixo do pé", calm)
pass(0.1, 206, 30) pass(0.5, 214, 5) pass(0.4, 208, -40)
local low, high, far, circle = 0, 0, 0, true
for _ = 1, 100 do
	pass(1 / 60, 203, 0)
	local l, h, f = depth()
	low, high, far = math.min(low, l), math.max(high, h), math.max(far, f)
	local ring = {} -- mesma distância do pé = mesma altura
	for id, p in pairs(mesh.at) do
		local r = math.floor(math.sqrt(p.X ^ 2 + p.Z ^ 2) * 100 + 0.5)
		local d = p.Y - mesh.home[id].Y
		if ring[r] and math.abs(ring[r] - d) > 0.02 and r < 2300 then circle = false end
		ring[r] = d
	end
end
print(string.format("  medidas: fundo %.1f, morro %.1f, alcance %.0f studs", low, high, far))
check(low < -4, "ao cair, o chão afunda fundo", low)
check(high > 1, "depois sobe como um morro", high)
check(far > 18, "a onda pega um pedaço grande do piso", far)
check(circle, "a cova é redonda")
check(tile.CanCollide and tile.Size == V(160, 2, 160), "o piso de verdade (colisão) não muda")
pass(1.5, 203, 0)
check(select(2, depth()) < 0.05, "a onda se acalma", select(2, depth()))
a:SetAttribute("Awakened", false)
pass(0.4, 203, 0)
check(used() == 0 and tile.LocalTransparencyModifier == 0, "acabou o Gear 5: o piso volta ao normal e nada sobra", used())
-- quem joga num lugar sem malha editável vê a versão de peças
Asset.CreateEditableMesh = function() error("sem permissão") end
trial()
local folder = workspace:FindFirstChild("OndasGear5")
check(folder ~= nil and used() == 1, "sem malha editável: usa a versão de peças")
check(folder and #folder:GetChildren() < 420, "com quantidade segura de peças", folder and #folder:GetChildren())
pass(7.2, 203, 0)
folder = workspace:FindFirstChild("OndasGear5")
check(folder ~= nil, "e continua depois da cena")
a:SetAttribute("Awakened", false)
pass(0.4, 203, 0)
check(used() == 0 and tile.LocalTransparencyModifier == 0, "e também some sozinha", used())
print("SONS DO PACK")
local broken = {}
for name, layers in pairs(AudioConfig.Sounds) do
	for _, x in ipairs(layers) do
		for _, sound in ipairs({ x.Id, table.unpack(x.Alt or {}) }) do
			if not (string.match(sound, "^rbxassetid://%d+$") or string.match(sound, "^rbxasset://sounds/")) then table.insert(broken, name) end
		end
	end
end
check(#broken == 0, "todo som tem um arquivo", table.concat(broken, " "))
for _, name in ipairs({ "Borracha", "Mola", "BotaoClica", "Hit", "Slam" }) do
	require(M.Audio).play(name, 0.5)
	SIM.frames(4)
end
SIM.frames(120)
check(#SIM.errors == 0, "nenhum erro de script até aqui", SIM.errors[1])
print(string.format("RESULTADO GEAR5: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO: " .. e) end
