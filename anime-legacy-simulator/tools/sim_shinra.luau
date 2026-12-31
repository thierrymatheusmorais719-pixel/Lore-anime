-- Testes do Shinra (RastroSolar): os dois Despertares, os golpes das três formas, a roupa da loja, as fitas com física, a boca e o som. Servidor REAL e cliente REAL, loja simulada.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig)
local SPOT = { Cabelo = "HairAttachment", Mascara = "FaceFrontAttachment", Frente = "BodyFrontAttachment", Manga = "RightShoulderAttachment", Cintura = "WaistCenterAttachment", Costas = "BodyBackAttachment", Chapeu = "HatAttachment" }
local FIELD = { Cabelo = "HairAccessory", Mascara = "FaceAccessory", Manga = "ShouldersAccessory", Frente = "FrontAccessory", Cintura = "WaistAccessory", Costas = "BackAccessory", Chapeu = "HatAccessory", Camisa = "Shirt", Calca = "Pants" }
local KNOWN = {}
for _, item in ipairs(GameConfig.RoupaLutadores.RastroSolar) do KNOWN[tostring(item.Id)] = item end
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d)
	SIM.task.wait(0.2)
	local m = Instance.new("Model")
	for id, item in pairs(KNOWN) do
		if tostring(d[FIELD[item.Slot]] or "") == id then
			if item.Slot == "Camisa" or item.Slot == "Calca" then
				local x = Instance.new(FIELD[item.Slot])
				x[x.ClassName .. "Template"], x.Parent = "rbxassetid://" .. id, m
				return m
			end
			local x, h, a = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Attachment")
			h.Name, h.Size, h.Parent, x.Parent = "Handle", Vector3.new(1.2, 1.2, 0.3), x, m
			a.Name, a.CFrame, a.Parent = SPOT[item.Slot], CFrame.new(), h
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
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "AuraClient" then SIM.runScript(s) end
end
DM.givePower(p, "RastroSolar") DM.equipPower(p, "RastroSolar")
SIM.frames(240)
local Fitas = require(RS.Modules.FitasBansho)
local function worn()
	local t, n = char:FindFirstChild("Traje"), {}
	for _, d in ipairs(t and t:GetChildren() or {}) do n[d.Name] = true end
	return n
end
local function ask() -- aperta Ctrl com a energia cheia
	SSS.AdminFillEnergy:Fire(p)
	SIM.frames(3)
	RS.Remotes.AwakenRequest:FireServer()
	SIM.frames(3)
end
check(not worn().Chifres and not Fitas.has(char), "no normal: sem chifres e sem fitas")
check(GameConfig.kitOf(p) ~= "Banshoman", "golpes normais")
if not SSS:FindFirstChild("AdminFillEnergy") then local e = Instance.new("BindableEvent") e.Name, e.Parent = "AdminFillEnergy", SSS SIM.run(1) end
ask()
check(p:GetAttribute("Awakened") == true and p:GetAttribute("Banshoman") ~= true, "primeiro Ctrl: Pressão da Morte")
check(char:GetAttribute("EmCena") == true, "a cena azul começa")
SIM.frames(150)
check(char:GetAttribute("EmCena") == nil, "a cena azul termina e solta o corpo")
check(char:FindFirstChild("FormaDesperta") ~= nil, "contorno azul")
RS.Remotes.AwakenRequest:FireServer() SIM.frames(5)
check(p:GetAttribute("Banshoman") ~= true, "sem energia o segundo não sai (quem decide é o servidor)")
ask()
check(p:GetAttribute("Banshoman") == true and GameConfig.kitOf(p) == "Banshoman", "segundo Ctrl: Shinra Banshoman e os golpes dele")
-- a cena (17,6 s): os três, a tela dividida, as almas, o ovo, ele falando
local at = 5 -- quadros já passados desde o pedido
local function to(sec) local n = math.floor(sec * 60) - at if n > 0 then SIM.frames(n) at += n end end
local function find(name) for _, d in ipairs(workspace:GetDescendants()) do if d.Name == name then return d end end return nil end
local gui = p.PlayerGui
local hud = {} for _, g in ipairs(gui:GetChildren()) do if g:IsA("ScreenGui") and g.Enabled then hud[g] = true end end
to(1.8)
check(not worn().Chifres and not Fitas.has(char), "no começo da cena ainda é a roupa de antes")
local sho, mae = find("AtorSho"), find("AtorMae")
check(sho and mae, "o Sho e a mãe aparecem ao lado dele")
if sho and mae then
	local r = char.HumanoidRootPart.CFrame
	local a, b = r:PointToObjectSpace(sho.HumanoidRootPart.Position), r:PointToObjectSpace(mae.HumanoidRootPart.Position)
	check(a.X > 4 and b.X < -4 and math.abs(a.X + b.X) < 0.5, "um de cada lado, ele no meio", { a, b })
end
to(4.2)
local screen = gui:FindFirstChild("TelaBansho")
check(screen ~= nil, "a tela da cena existe")
local faces = 0
for _, d in ipairs(screen and screen:GetDescendants() or {}) do if d:IsA("ViewportFrame") and d.CurrentCamera and d:FindFirstChildWhichIsA("Model") and d:FindFirstChildWhichIsA("Model"):FindFirstChild("Head") then faces += 1 end end
check(faces == 3, "tela dividida: três janelas com a cabeça dos modelos do Roblox", faces)
local shown = screen and screen:FindFirstChild("Sho", true)
local dark = shown and shown.ImageColor3
to(5.2)
check(shown and dark.R < 0.5 and shown.ImageColor3.R > 0.9, "primeiro na sombra, depois gritando na luz", shown and shown.ImageColor3)
local open = 0 for g in pairs(hud) do if g.Parent and g.Enabled then open += 1 end end
check(open <= 1, "o resto da interface some durante a cena", open)
local words = 0 for _, d in ipairs(screen and screen:GetDescendants() or {}) do if d:IsA("TextLabel") or d:IsA("TextButton") then words += 1 end end
check(words == 0, "nada escrito na tela da cena", words)
to(6.4)
check(find("AlmaBansho") and find("CeuBansho"), "as três almas giram dentro do céu da cena")
check(not find("AtorSho") and not find("AtorMae"), "os dois saem de cena quando as almas aparecem")
check((char.Torso.LocalTransparencyModifier or 0) == 1, "ele vira alma: o corpo some")
to(8.4)
local egg = find("OvoBansho")
check(egg ~= nil and find("ArcoAlma") and find("FumacaAlma"), "a esfera da ressonância aparece, com os arcos e a fumaça")
to(9.6)
check(not Fitas.has(char) and not worn().Chifres, "antes de nascer: nem fitas nem roupa nova")
to(10.2)
local w = worn()
check(w.Chifres and w.Rosto and w.Corpo and w.Braco1 and w.Braco2 and w.Saia, "aos 9,8 s ele nasce com a roupa da loja inteira")
check(Fitas.has(char) and (char.Torso.LocalTransparencyModifier or 0) == 0, "as fitas saem das costas e o corpo volta a aparecer")
to(10.8)
check(not find("OvoBansho"), "a casca some")
local lips = char:FindFirstChild("BocaBansho")
check(lips ~= nil, "a boca que fala aparece")
local seen, kinds = {}, 0
for _ = 1, 330 do
	SIM.frames(1) at += 1
	local g = lips and lips.Parent and lips:FindFirstChildOfClass("SurfaceGui")
	for _, l in ipairs(g and g:GetChildren() or {}) do if l.Visible and not seen[l.Name] then seen[l.Name] = true kinds += 1 end end
end
check(kinds == 4, "ela passa pelos quatro desenhos", kinds)
local function texts(root, list) for _, d in ipairs(root:GetDescendants()) do if d:IsA("TextLabel") and string.find(string.upper(d.Text or ""), "BANSHO") then table.insert(list, d.Text) end end return list end
check(#texts(p.PlayerGui, {}) == 0, "nenhum título na tela durante a cena", table.concat(texts(p.PlayerGui, {}), "|"))
check(char:GetAttribute("EmCena") == true, "ainda em cena aos 16 s")
to(18.2)
check(char:GetAttribute("EmCena") == nil and not char:FindFirstChild("BocaBansho") and not char:FindFirstChild("VultoBansho"), "acabou a cena: nada dela fica")
check(not gui:FindFirstChild("TelaBansho"), "a tela da cena fecha")
for _, n in ipairs({ "CeuBansho", "AlmaBansho", "OvoBansho", "ArcoAlma", "FumacaAlma", "AtorSho", "AtorMae" }) do check(not find(n), "nada sobra no mapa: " .. n) end
local back = true for g in pairs(hud) do if g.Parent and not g.Enabled then back = false end end
check(back, "a interface volta")

-- FITAS
local function low() local y = 1e9 for _, b in ipairs(Fitas.points(char)) do for _, q in ipairs(b) do y = math.min(y, q.Y) end end return y end
local torso = char.Torso
SIM.frames(120)
local function mean() -- lugar médio em 3 s: o vento é sorteado, um quadro só não serve de medida
	local sum = Vector3.zero
	for _ = 1, 45 do SIM.frames(4) sum += torso.CFrame:PointToObjectSpace(Fitas.points(char)[2][9]) end
	return sum / 45
end
local still = mean()
check(still.Z > 0.4 and still.Y < -1.5, "paradas: caem atrás do corpo", still)
local worst, stretch, sway, before = 1e9, 0, 0, Fitas.points(char)[2][9]
for i = 1, 60 do
	SIM.frames(1)
	sway = math.max(sway, (Fitas.points(char)[2][9] - before).Magnitude)
end
check(sway > 0.05 and sway < 3, "paradas: o vento balança de leve", sway)
local home = {}
for _, d in ipairs(char:GetDescendants()) do if d:IsA("BasePart") then home[d] = d.CFrame end end
local function push(v) for d in pairs(home) do if d.Parent then d.CFrame = d.CFrame + v end end end
local look = torso.CFrame.LookVector
for i = 1, 70 do
	push(look * 0.45) SIM.frames(1)
	for _, b in ipairs(Fitas.points(char)) do for k = 1, #b do stretch = math.max(stretch, (b[k] - b[k - 1]).Magnitude / Fitas.Link) end end
end
local run = torso.CFrame:PointToObjectSpace(Fitas.points(char)[2][9])
check(run.Z > still.Z + 1, "correndo: elas ficam para trás, esticadas no ar", string.format("%.1f -> %.1f", still.Z, run.Z))
check(stretch < 1.35, "o tecido não estica como borracha", stretch)
SIM.frames(240)
local again = mean()
check(math.abs(again.Z - still.Z) < 1.2, "parou: elas voltam a cair", again.Z)
push(Vector3.new(400, 0, 0)) SIM.frames(3)
check((Fitas.points(char)[1][9] - torso.Position).Magnitude < 12, "teleporte: elas vão junto")
push(Vector3.new(-400, 0, 0) - look * 31.5) SIM.frames(5)
local bads = 0
for _, b in ipairs(Fitas.points(char)) do for k = 0, #b do if b[k] ~= b[k] then bads += 1 end end end
check(bads == 0, "nenhum número quebrado")

-- GOLPES das três formas: desenho e pose de cada um rodam sem erro e não deixam nada
local Vfx = require(RS.Modules.Vfx)
local Poses = require(RS.Modules.PosePoderes)
local folder = Vfx.kit.folder()
local kit = PowerConfig.kit("RastroSolar")
local all = {}
for _, l in ipairs({ kit.Abilities, kit.Awake, PowerConfig.BanshoKits.RastroSolar }) do for _, a in ipairs(l) do table.insert(all, a) end end
check(#all == 15, "quinze golpes", #all)
local Arts = require(RS.Modules.VfxElementos).Arts
for _, a in ipairs(all) do
	local errors, most = #SIM.errors, 0
	check(Arts[a.Id] ~= nil and Poses.get("RastroSolar", a.Id, a.CastTime or a.Cast or 0.3, { Hits = a.Hits, Interval = a.Interval }) ~= nil or a.Shape == "Fly", a.Id .. ": tem desenho e pose")
	p:SetAttribute("Energy", 0)
	RS.Remotes.PowerEffect:FireClient(p, p, "RastroSolar", a.Id, char.HumanoidRootPart.Position + look * (a.Shape == "Burst" and a.Range or 0), look, a.Shape == "Dash" and a.Range or a.Size, a.CastTime or 0.3)
	for _ = 1, 30 do SIM.frames(4) most = math.max(most, #folder:GetDescendants()) end
	if a.Shape ~= "Fly" then check(most > 8, a.Id .. ": desenha alguma coisa", most) end
	check(#SIM.errors == errors, a.Id .. ": sem erro de script", SIM.errors[#SIM.errors])
end
DM.givePower(p, "Vendaval")
RS.Remotes.EquipPower:FireServer("Vendaval")
SIM.frames(5)
check(p:GetAttribute("EquippedPower") == "RastroSolar", "desperto não troca de lutador")
for _ = 1, 100 do SIM.run(1) if not p:GetAttribute("Awakened") then break end end
SIM.frames(30)
check(p:GetAttribute("Awakened") ~= true and p:GetAttribute("Banshoman") ~= true, "o tempo acaba e as duas formas saem")
check(not Fitas.has(char) and not worn().Chifres and not char:FindFirstChild("FormaDesperta"), "sem fitas, sem chifres, sem contorno")
check(GameConfig.kitOf(p) ~= "Banshoman", "golpes normais de volta")
print(string.format("RESULTADO SHINRA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i, e in ipairs(SIM.errors) do if i < 12 then print("ERRO: " .. e) end end
