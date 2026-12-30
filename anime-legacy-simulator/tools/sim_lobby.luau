-- Teste da tela inicial: MainMenu, LobbyCena e LobbyUi REAIS, com o servidor real, em três telas (computador, celular deitado, celular
-- em pé). Aperta todos os botões, confere câmera, animação, a entrada no portal e se tudo volta ao normal depois.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Input, Lighting = game:GetService("UserInputService"), game:GetService("Lighting")
RS:SetAttribute("PularMenu", nil)
SIM.tough = false -- com o LevelService: é ele que guarda as opções
local heartbeatErrors = 0
local realPrint = print
print = function(...)
	if string.find(tostring((...)), "[ERRO HEARTBEAT]", 1, true) then
		heartbeatErrors += 1
		if heartbeatErrors > 3 then
			return
		end
	end
	realPrint(...)
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
require(SSS.Core.DataManager)
local size = Vector2.new(1600, 900)
local born = __MOCK_ON_NEW
__MOCK_ON_NEW = function(t, cls)
	born(t, cls)
	if cls == "ScreenGui" then
		t._props.AbsoluteSize = size
	end
end
local p = SIM.addPlayer("Visitante", 901)
p.DisplayName = "Visitante"
p.HasAppearanceLoaded = function()
	return true
end
SIM.run(1)
local me = SIM.makeR15(1)
me.Name, me.Parent = p.Name, workspace
me.Humanoid.HipHeight = 2
me.Humanoid.Health, me.Humanoid.MaxHealth = 100, 100
me:PivotTo(CFrame.new(20, 6, 30))
p.Character = me
local pg = SIM.setupClient(p, size.X, size.Y)
Input.MouseEnabled, Input.KeyboardEnabled, Input.TouchEnabled, Input.GamepadEnabled = true, true, false, false
local walking = true
do -- o andar do Roblox
	local ps = Instance.new("Folder")
	ps.Name, ps.Parent = "PlayerScripts", p
	SIM.module(ps, "PlayerModule", function()
		return { GetControls = function()
			return { Enable = function()
				walking = true
			end, Disable = function()
				walking = false
			end }
		end }
	end)
end
local other = Instance.new("ScreenGui")
other.Name, other.Enabled, other.Parent = "OutraTela", true, pg
local off = Instance.new("ScreenGui")
off.Name, off.Enabled, off.Parent = "TelaDesligada", false, pg
local clockBefore, fogBefore = Lighting.ClockTime, Lighting.FogEnd
for _, name in ipairs({ "CrewClient", "DayClient", "MusicClient", "MainMenu" }) do
	for _, s in ipairs(GAME.client) do
		if s.Name == name then
			SIM.runScript(s)
		end
	end
end
local HudWindows, LobbyConfig, Olhar, Scenery, CrewConfig = require(RS.Modules.HudWindows), require(RS.Modules.LobbyConfig), require(RS.Modules.Olhar), require(RS.Modules.Scenery), require(RS.Modules.CrewConfig)
local PLACE = LobbyConfig.Place
local gui = pg.MainMenuHUD
local function frames(seconds)
	SIM.frames(math.ceil(seconds * 30), 1 / 30)
end
local function find(name, class)
	for _, d in ipairs(gui:GetDescendants()) do
		if d.Name == name and (not class or d:IsA(class)) and d.Interactable ~= false then
			return d
		end
	end
	return nil
end
local function press(name)
	local b = find(name, "GuiButton")
	if b then
		b.Activated:Fire()
	end
	return b ~= nil
end
local function key(code)
	Input.InputBegan:Fire({ KeyCode = code, UserInputType = Enum.UserInputType.Keyboard }, false)
end
local function scene()
	return workspace:FindFirstChild("Santuario")
end
local function camAt(name)
	local shot = LobbyConfig.Shots[name]
	local eye = PLACE:Inverse() * workspace.CurrentCamera.CFrame.Position
	return (eye - shot.Eye).Magnitude
end
local function note(button)
	local b = find(button, "GuiButton")
	local t = b and b:FindFirstChild("Nota")
	return t and t.Text
end

print("1. Entrada")
frames(0.2)
check(p:GetAttribute("NoMenu") == true, "o servidor sabe que o jogador está na tela inicial (não apanha)")
check(p:GetAttribute("MenuLocal") == true and not walking, "o boneco não anda com a tela aberta")
check(not other.Enabled and gui.Enabled ~= false, "o resto da tela some")
check(SIM.coreGui.PlayerList == false and SIM.coreGui.Chat == false, "a lista de jogadores e o chat do Roblox somem")
check(scene() ~= nil and camAt("Chegada") < 25, "a câmera nasce na boca do portal", camAt("Chegada"))
frames(5)
check(camAt("Inicio") < 1.6, "a câmera desliza até o personagem", camAt("Inicio"))
check(workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable, "a câmera é da cena")
check(Olhar.At ~= nil and (Olhar.At - V(20, 6, 30)).Magnitude < 10, "a ilha continua carregada em volta do jogador")
check(Scenery.held() ~= nil and Scenery.held() ~= false, "a luz é a do santuário")
local late = Instance.new("ScreenGui")
late.Name, late.Enabled, late.Parent = "TelaAtrasada", true, pg
check(not late.Enabled, "tela que nasce depois também some")

print("2. Personagem e cena vivos")
local doll = scene():FindFirstChild("Personagem")
check(doll ~= nil, "o personagem do jogador está na cena")
local count = 0
for _, d in ipairs(doll:GetDescendants()) do
	if d.ClassName == "Script" or d.ClassName == "LocalScript" or d.ClassName == "BillboardGui" then
		count += 1
	end
end
check(count == 0 and doll.HumanoidRootPart.Anchored == true, "a cópia não roda script nem cai", count)
local foot = math.huge
local _, cfs = __MOCK_SOLVE(doll)
for part, cf in pairs(cfs) do
	if string.find(part.Name, "Foot") then
		foot = math.min(foot, (PLACE:Inverse() * cf.Position).Y - part.Size.Y / 2)
	end
end
check(math.abs(foot - LobbyConfig.Floor.Y) < 0.35, "os pés pisam no piso", foot - LobbyConfig.Floor.Y)
local function posture()
	local out = {}
	for _, d in ipairs(scene().Personagem:GetDescendants()) do
		if d.ClassName == "Motor6D" then
			out[d.Name] = d.Transform
		end
	end
	return out
end
local function apart(a, b)
	local most = 0
	for name, cf in pairs(a) do
		local r = cf:Inverse() * b[name]
		most = math.max(most, math.acos(math.clamp((r.RightVector.X + r.UpVector.Y - r.LookVector.Z - 1) / 2, -1, 1)))
	end
	return most
end
local jump, last, first = 0, posture(), posture()
local moved = 0
for _ = 1, 360 do -- 12 s de espera: a pose anda e nunca dá tranco
	SIM.frames(1, 1 / 30)
	local new = posture()
	jump = math.max(jump, apart(last, new))
	moved = math.max(moved, apart(first, new))
	last = new
end
check(moved > 0.1, "o personagem respira, olha em volta e gesticula", moved)
check(jump < 0.35, "nenhum tranco na animação", jump)
local gate = scene():FindFirstChild("Portal")
local stone, sparks = 0, 0
for _, d in ipairs(gate and gate:GetDescendants() or {}) do
	if d.ClassName == "MeshPart" then
		stone += (string.find(d.MeshId, "rbxassetid://%d+") and d.Anchored and not d.CanCollide) and 1 or 0
	elseif d.ClassName == "ParticleEmitter" then
		sparks += (d.Enabled and d.Rate > 0) and 1 or 0
	end
end
check(stone == 6, "o portal do arquivo do dono está no menu, com as 6 malhas", stone)
check(sparks == 38, "a energia do portal está ligada", sparks)
local arc = gate and gate:FindFirstChild("Arc")
check(arc and ((PLACE * CFrame.new(LobbyConfig.Portal)):Inverse() * arc.Position).Magnitude < 6, "o arco fica em volta do ponto por onde o personagem entra")
check(scene():FindFirstChild("LobbyAro") == nil, "o portal antigo saiu")
local rays = 0
for _, d in ipairs(scene():GetDescendants()) do
	if d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" then
		rays += 1
	end
end
check(rays > 15, "partículas e feixes na cena", rays)

print("3. Botões")
local news = LobbyConfig.News
local function card()
	local w, best = find("Janela"), nil
	for _, c in ipairs(w:GetChildren()) do
		if c.Name == "Cartao" then
			best = c.Nome.Text
		end
	end
	return best
end
press("Ponto1")
frames(1)
check(card() == news[1].Title, "ponto 1 mostra a primeira novidade", card())
press("Cartao")
frames(1)
check(card() == news[2].Title, "tocar no cartão mostra a próxima", card())
press("Ponto" .. #news)
frames(1)
check(card() == news[#news].Title, "o último ponto mostra a última", card())
frames(LobbyConfig.NewsTime)
check(card() == news[1].Title, "as novidades passam sozinhas", card())
workspace:SetAttribute("Weather", "Chuva")
frames(1.2)
check(find("Linha2").Nome.Text == "Chuva", "o painel do mundo acompanha o tempo", find("Linha2").Nome.Text)
check(string.find(find("Linha1").Nota.Text, "em %d+:%d%d") ~= nil, "contagem até o dia ou a noite", find("Linha1").Nota.Text)
check(find("Linha3").Visible, "os chefes aparecem no painel", find("Linha3").Nome.Text)

local music = p:GetAttribute("Music")
press("Som")
frames(0.6)
check(p:GetAttribute("Music") == "Muda", "o alto-falante desliga a música", p:GetAttribute("Music"))
press("Som")
frames(0.6)
check(p:GetAttribute("Music") == "Baixa", "e liga de novo", tostring(music) .. "→" .. tostring(p:GetAttribute("Music")))

check(press("Personagem"), "PERSONALIZAR abre")
frames(3)
check(camAt("Personagem") < 1.6, "a câmera chega perto do personagem", camAt("Personagem"))
check(find("Jogar", "GuiButton") == nil, "a página inicial saiu da tela")
for i, hero in ipairs({ 2, 3, 1 }) do
	press("Hero" .. hero)
	frames(0.7)
	check(p:GetAttribute("Hero") == hero, "herói " .. CrewConfig.hero(hero).Name, p:GetAttribute("Hero"))
	check(find("Hero" .. hero, "GuiButton"):FindFirstChild("Escolhido") ~= nil, "o selo vai para o escolhido")
	check(scene():FindFirstChild("Personagem") ~= nil, "o personagem continua na cena")
end
for i in ipairs(CrewConfig.Colors) do
	local want = i % #CrewConfig.Colors + 1
	press("Cor" .. want)
	frames(0.7)
	check(p:GetAttribute("Cor") == want, "faixa cor " .. want, p:GetAttribute("Cor"))
end
check(press("Voltar"), "VOLTAR")
frames(3)
check(find("Jogar", "GuiButton") ~= nil and camAt("Inicio") < 1.6, "volta para o começo", camAt("Inicio"))

local AparenciaConfig = require(RS.Modules.AparenciaConfig)
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d) -- a loja simulada
	SIM.task.wait(0.2)
	local class = if (tonumber(d.Shirt) or 0) > 0 then "Shirt" elseif (tonumber(d.Pants) or 0) > 0 then "Pants" else nil
	if class then
		local m = Instance.new("Model")
		Instance.new(class).Parent = m
		return m
	end
	local m, x, h = Instance.new("Model"), Instance.new("Accessory"), Instance.new("Part")
	h.Name, h.Parent, x.Name, x.Parent = "Handle", x, "Loja" .. d.HairAccessory, m
	return m
end
SIM.classMethods.Humanoid.AddAccessory = function(self, x) x.Parent = self.Parent end
press("Personagem")
frames(1)
check(press("Aparencia"), "APARÊNCIA abre de dentro do personagem")
frames(3)
check(camAt("Cabelo") < 1.6, "a câmera chega perto da cabeça", camAt("Cabelo"))
for _, group in ipairs(AparenciaConfig.Groups) do
	press("Aba" .. group.Id)
	frames(2.5)
	local fine, count = camAt(group.Id) < 1.6, 0
	for _, slot in ipairs(AparenciaConfig.Slots) do
		if slot.Group == group.Id then
			local last = AparenciaConfig.count(slot)
			fine = fine and find(slot.Id .. last, "GuiButton") ~= nil and (find(slot.Id .. "0", "GuiButton") ~= nil) == (slot.None ~= nil)
			press(slot.Id .. last)
			frames(0.7)
			count += 1
			fine = fine and AparenciaConfig.decode(p:GetAttribute("Aparencia"))[slot.Id] == last and find(slot.Id .. last, "GuiButton"):FindFirstChild("Escolhido") ~= nil
		end
	end
	check(fine, "aba " .. group.Name .. ": " .. count .. " fileiras, e a última opção de cada uma pega", p:GetAttribute("Aparencia"))
end
local dolls = 0
for _, d in ipairs(scene():GetChildren()) do
	dolls += if d.Name == "Personagem" then 1 else 0
end
check(dolls == 1, "um personagem só na cena depois de tantas trocas", dolls)
press("AbaRoupa")
frames(1)
press("Costas2")
frames(2)
local back = scene().Personagem.PrimaryPart.CFrame.LookVector.Z
check(back > 0.5, "ao escolher a capa o personagem vira de costas", back)
press("AbaCabelo")
frames(2)
check(scene().Personagem.PrimaryPart.CFrame.LookVector.Z < -0.5, "e volta de frente na outra aba", scene().Personagem.PrimaryPart.CFrame.LookVector.Z)
check(press("Limpar"), "VOLTAR AO MEU AVATAR")
frames(0.7)
check(p:GetAttribute("Aparencia") == "", "tudo volta ao avatar", p:GetAttribute("Aparencia"))
press("Voltar")
frames(1)
check(find("Hero1", "GuiButton") ~= nil, "o botão de voltar leva à página do personagem")
press("Voltar")
frames(1)

press("Loja")
frames(3)
check(camAt("Loja") < 1.6, "LOJA: a câmera vira para o portal", camAt("Loja"))
for _, pass in ipairs(CrewConfig.Passes) do
	press(pass.Key)
	check(#find("Aviso").Text > 0 or pass.Id > 0, "passe " .. pass.Name .. " responde", find("Aviso").Text)
	frames(0.3)
end
press("Voltar")
frames(1)
press("Configuracoes")
frames(3)
check(camAt("Ajustes") < 1.6, "CONFIGURAÇÕES: a câmera muda", camAt("Ajustes"))
for _, name in ipairs({ "Graphics", "Music" }) do
	local seen = {}
	for _ = 1, 4 do
		press(name)
		frames(0.7)
		seen[tostring(p:GetAttribute(name)) .. "|" .. tostring(note(name))] = true
	end
	local n = 0
	for _ in pairs(seen) do
		n += 1
	end
	check(n >= 3, name .. " roda entre as opções e a tela mostra", n)
end
for _, name in ipairs({ "FxLow", "SomOff" }) do
	press(name)
	frames(0.2)
	check(p:GetAttribute(name) == true and note(name) == "Desligado", name .. " desliga", note(name))
	press(name)
	frames(0.2)
	check(p:GetAttribute(name) == false and note(name) == "Ligado", name .. " liga", note(name))
end
press("Voltar")
frames(1)

print("4. Outras telas")
HudWindows.toggle("Menu")
HudWindows.close()
frames(0.2)
check(p:GetAttribute("MenuLocal") == true and scene() ~= nil, "atalho de outra janela não fecha a tela inicial")
for _, s in ipairs({ { 844, 390, "celular deitado" }, { 667, 375, "celular pequeno" }, { 1024, 768, "tablet" }, { 390, 844, "celular em pé" }, { 2560, 1440, "tela grande" } }) do
	size = Vector2.new(s[1], s[2])
	gui.AbsoluteSize = size
	gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	workspace.CurrentCamera.ViewportSize = size
	frames(1.5)
	local out, clash = 0, 0
	local boxes = {}
	for _, g in ipairs(gui.TelaInicial:GetChildren()) do
		local k = g:FindFirstChildOfClass("UIScale")
		if k then
			local w, h = g.Size.X.Offset * k.Scale, g.Size.Y.Offset * k.Scale
			local x = g.Position.X.Scale * s[1] + g.Position.X.Offset - g.AnchorPoint.X * w
			local y = g.Position.Y.Scale * s[2] + g.Position.Y.Offset - g.AnchorPoint.Y * h
			if x < -1 or y < -1 or x + w > s[1] + 1 or y + h > s[2] + 1 then
				out += 1
			end
			table.insert(boxes, { x, y, x + w, y + h, g.Name })
			for _, b in ipairs(g:GetDescendants()) do -- alvo de toque
				if (b.Name == "Jogar" or b.Name == "Personagem" or b.Name == "Loja") and b:IsA("GuiButton") and b.Size.Y.Offset * k.Scale < 30 then
					clash += 1
				end
			end
		end
	end
	if #boxes == 2 and s[1] > s[2] and boxes[1][3] > boxes[2][1] and boxes[1][4] > boxes[2][2] and boxes[2][4] > boxes[1][2] then
		clash += 1
	end
	check(#boxes == 2 and out == 0 and clash == 0, s[3] .. ": tudo cabe e nada se cobre", string.format("%d fora, %d problemas", out, clash))
end
size = Vector2.new(1600, 900)
gui.AbsoluteSize = size
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
workspace.CurrentCamera.ViewportSize = size
frames(1)

print("5. JOGAR")
press("Jogar")
press("Jogar") -- clique duplo não pode atrapalhar
key(Enum.KeyCode.F2)
local turnMost, prev, peak = 0, workspace.CurrentCamera.CFrame, 1
local flash = find("Clarao")
local before = p:GetAttribute("NoMenu")
local crossed
for i = 1, 150 do
	SIM.frames(1, 1 / 30)
	local now = workspace.CurrentCamera.CFrame
	if flash.Parent then
		peak = math.min(peak, flash.BackgroundTransparency)
	end
	if not crossed and (now.Position - PLACE.Position).Magnitude > 500 then
		crossed = i / 30
		check(flash.BackgroundTransparency < 0.25, "a troca de lugar fica atrás do clarão", flash.BackgroundTransparency)
	elseif i < 150 then
		turnMost = math.max(turnMost, (now.Position - prev.Position).Magnitude)
	end
	prev = now
end
check(before == true and crossed ~= nil and crossed < 2.6, "atravessa o portal em menos de 2,6 s", crossed)
check(turnMost < 6.5, "a câmera não dá salto", turnMost)
check(scene() == nil and #gui:GetChildren() == 0, "a cena e a tela são apagadas", #gui:GetChildren())
check(p:GetAttribute("MenuLocal") == false and walking, "o boneco volta a andar")
check(p:GetAttribute("NoMenu") == nil, "o servidor libera o jogador")
check(other.Enabled and late.Enabled and not off.Enabled, "as telas voltam como estavam")
check(SIM.coreGui.PlayerList == true and SIM.coreGui.Chat == true, "a lista e o chat voltam")
local cam = workspace.CurrentCamera
check(cam.CameraType == Enum.CameraType.Custom and math.abs(cam.FieldOfView - 70) < 0.5 and cam.CameraSubject == me.Humanoid, "a câmera volta ao normal", cam.FieldOfView)
check(Olhar.At == nil and not Scenery.held(), "a luz da ilha volta")
check(HudWindows.Lock == nil, "os atalhos do jogo voltam")

print("6. Voltar com F2")
for _, m in ipairs(workspace.Enemies:GetChildren()) do -- longe dos bandidos: apanhar fecha a tela, e isso tem o seu próprio teste logo abaixo
	m:PivotTo(CFrame.new(4000, 5, 4000))
end
key(Enum.KeyCode.F2)
frames(3)
check(scene() ~= nil and not other.Enabled and find("Volta") ~= nil, "F2 abre de novo")
check(p:GetAttribute("NoMenu") == nil, "sem proteção no meio do jogo")
key(Enum.KeyCode.F2)
frames(4)
check(scene() == nil and other.Enabled and walking, "F2 fecha")
HudWindows.toggle("Início")
frames(2)
check(scene() ~= nil, "Menu > Início abre")
me.Humanoid.Health = 60
me.Humanoid.HealthChanged:Fire(60)
frames(4)
check(scene() == nil and walking, "levar dano devolve o jogador à luta")

print("7. Menos movimento e entrada sem personagem")
game:GetService("GuiService").ReducedMotionEnabled = true
key(Enum.KeyCode.F2)
frames(1)
local c1 = workspace.CurrentCamera.CFrame
frames(2)
check((c1.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 0.01, "com menos movimento a câmera fica parada")
press("Jogar")
frames(1.5)
check(scene() == nil and walking, "e a entrada é direta")
game:GetService("GuiService").ReducedMotionEnabled = false
p.Character = nil
key(Enum.KeyCode.F2)
frames(2)
check(scene() ~= nil and scene():FindFirstChild("Personagem") == nil, "abre mesmo com o personagem carregando")
press("Jogar")
frames(4)
flash = find("Clarao")
check(scene() ~= nil and flash.BackgroundTransparency > 0.9, "espera olhando o portal, sem tela lisa", flash.BackgroundTransparency)
p.Character = me
frames(3)
check(scene() == nil and walking and workspace.CurrentCamera.CameraType == Enum.CameraType.Custom, "e entra assim que ele chega")

print("8. Malhas recusadas pelo Roblox")
local SeaMesh = require(RS.Modules.SeaMesh)
local real = SeaMesh.pieces
SeaMesh.pieces = function(name)
	return if name == "Lobby" then {} else real(name)
end
key(Enum.KeyCode.F2)
frames(3)
local blocks, ground = 0, false
for _, d in ipairs(scene():GetChildren()) do
	if d.Name == "Reserva" then
		blocks += 1
		local c = PLACE:Inverse() * d.CFrame.Position
		ground = ground or (d.Size.Y > 25 and math.abs(c.Z - LobbyConfig.Floor.Z) < 1 and math.abs(c.Y + d.Size.X / 2 - LobbyConfig.Floor.Y) < 0.1)
	end
end
check(blocks > 9 and ground and scene():FindFirstChild("Portal") ~= nil, "sem as malhas do jogo, o portal continua e o piso de reserva aparece", blocks)
press("Jogar")
frames(4)
check(scene() == nil and walking, "e o JOGAR funciona igual")
SeaMesh.pieces = real
check(heartbeatErrors == 0 and #SIM.errors == 0, "nenhum erro de script", tostring(SIM.errors[1] or heartbeatErrors))
print(string.format("RESULTADO: %d OK, %d falhas", ok, bad))
