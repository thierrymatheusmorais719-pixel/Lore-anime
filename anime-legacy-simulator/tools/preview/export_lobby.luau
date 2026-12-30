-- Prévia da tela inicial SEM o Roblox Studio: o MainMenu, a cena e a tela REAIS rodam no simulador e cada momento é exportado.
-- O avatar é o boneco do simulador (no Roblox aparece o do jogador). Uso: CENA=lobby python3 tools/preview/make_preview.py ... 'lob_'
local RS = game:GetService("ReplicatedStorage")
local V, rgb = Vector3.new, Color3.fromRGB
local PHONE = PART == "celular" or PART == "aparenciacel"
local LIT = PART == "aparenciaolhar" -- só o olho: apagado, com as três gotas e com a estrela
local LOOKS = PART == "aparencia" or PART == "aparenciacel" or LIT
RS:SetAttribute("PularMenu", nil)
local VW, VH = 1600, 900
local Input = game:GetService("UserInputService")
Input.MouseEnabled, Input.KeyboardEnabled, Input.TouchEnabled, Input.GamepadEnabled = not PHONE, not PHONE, PHONE, false
if PHONE then
	VW, VH = 844, 390
end
local born = __MOCK_ON_NEW
__MOCK_ON_NEW = function(t, cls)
	born(t, cls)
	if cls == "ScreenGui" then
		t._props.AbsoluteSize = Vector2.new(VW, VH)
	end
end
local function bag(name, parent)
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
workspace:SetAttribute("Weather", "Tempestade")
workspace:SetAttribute("DayFrom", 15.2)
workspace:SetAttribute("DayAt", workspace:GetServerTimeNow())
local enemies = bag("Enemies", workspace)
for _, b in ipairs({ { "BossKraken", true, 0 }, { "BossImperador", true }, { "BossUrso", false }, { "BossRaposa", true } }) do -- os mesmos atributos que o servidor põe
	local m = Instance.new("Model")
	m:SetAttribute("EnemyId", b[1])
	m:SetAttribute("IsBoss", true)
	m:SetAttribute("Alive", b[2])
	m:SetAttribute("Risen", b[3])
	m:SetAttribute("Life", 1)
	m.Parent = enemies
end
local remotes = RS:FindFirstChild("Remotes") or bag("Remotes", RS)
for _, n in ipairs({ "AparenciaRequest", "CrewRequest", "CrewEffect", "SetOption" }) do
	local r = Instance.new("RemoteEvent")
	r.Name, r.Parent = n, remotes
end
local SeaMesh = require(RS.Modules.SeaMesh)
local pieces, clone, kind = SeaMesh.pieces, SeaMesh.clone, {}
if PART == "reserva" then -- como fica se o Roblox recusar as malhas
	pieces = function()
		return {}
	end
end
SeaMesh.pieces = function(name)
	local list = pieces(name)
	for piece, p in pairs(list) do
		kind[p] = "Sea:" .. name .. "/" .. piece
		if name == "Rosto" then p.part:SetAttribute("Malha", kind[p]) end -- o servidor copia a peça direto
	end
	return list
end
SeaMesh.clone = function(piece, scale, parent)
	local part, offset = clone(piece, scale, parent)
	part:SetAttribute("Malha", kind[piece])
	return part, offset
end
local lp = SIM.addPlayer("Kaito", 1)
lp.DisplayName = "Kaito"
lp.HasAppearanceLoaded = function()
	return true
end
for k, v in pairs({ Hero = HERO or 1, Cor = 2, Level = 27, Music = "Baixa", Graphics = "Alto" }) do
	lp:SetAttribute(k, v)
end
local me = if LOOKS then SIM.makeR6(1) else SIM.makeR15(1)
me.Name, me.Parent = lp.Name, workspace
me.Humanoid.HipHeight = 2
me:PivotTo(CFrame.new(0, 3, 0))
lp.Character = me
local LOOK = { UpperTorso = rgb(38, 42, 58), LowerTorso = rgb(30, 32, 44), RightUpperArm = rgb(38, 42, 58), LeftUpperArm = rgb(38, 42, 58), RightUpperLeg = rgb(30, 32, 44), LeftUpperLeg = rgb(30, 32, 44), RightLowerLeg = rgb(30, 32, 44), LeftLowerLeg = rgb(30, 32, 44), RightFoot = rgb(20, 20, 26), LeftFoot = rgb(20, 20, 26) }
for _, p in ipairs(me:GetChildren()) do
	if p:IsA("BasePart") then
		p.Color = LOOK[p.Name] or (if LOOKS and p.Name == "Torso" then rgb(38, 42, 58) elseif LOOKS and string.find(p.Name, "Leg") then rgb(30, 32, 44) else rgb(234, 188, 152))
	end
end
local pg = SIM.setupClient(lp, VW, VH)
local frames = SIM.frames
remotes.CrewRequest.OnServerEvent:Connect(function(who, action, value) -- o que o servidor faria
	if action == "Hero" or action == "Cor" then
		who:SetAttribute(action, value)
	end
end)
for _, name in ipairs({ "CrewClient", "MainMenu" }) do
	for _, s in ipairs(GAME.client) do
		if s.Name == name then
			SIM.runScript(s)
		end
	end
end
--#LAYOUT
local function j(t, f)
	local o = {}
	for i, v in ipairs(t) do
		o[i] = string.format(f, v)
	end
	return "[" .. table.concat(o, ",") .. "]"
end
local function part(shape, p, cf)
	return string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":[%d,%d,%d],"m":"%s","t":%.3f}', shape, j({ p.Size.X, p.Size.Y, p.Size.Z }, "%.3f"), j({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), j({ table.unpack(cf.r) }, "%.4f"), p.Color.R * 255, p.Color.G * 255, p.Color.B * 255, p.Material and p.Material.Name or "SmoothPlastic", p.Transparency or 0)
end
--#ROSTO
local function shoot(name)
	local list, scene = {}, workspace:FindFirstChild("Santuario")
	local model = scene and scene:FindFirstChild("Personagem")
	for _, d in ipairs(scene and scene:GetDescendants() or {}) do
		if d:IsA("BasePart") and (d.Transparency or 0) < 1 and not (model and d:IsDescendantOf(model)) and d.Name ~= "Lente" then
			table.insert(list, part(d:GetAttribute("Malha") or (if d.ClassName == "MeshPart" and d.MeshId then "Dono:" .. string.match(d.MeshId, "%d+$") elseif d.Shape == Enum.PartType.Cylinder then "Cylinder" else "Block"), d, d.CFrame))
		end
	end
	if model then
		local all, cfs = __MOCK_SOLVE(model)
		for _, d in ipairs(all) do
			local own = LOOKS and (d:IsA("MeshPart") or d:IsA("UnionOperation") or d:FindFirstChildOfClass("SpecialMesh")) and (d:FindFirstAncestor("Aparencia") or d:FindFirstAncestorWhichIsA("Accessory"))
			if d.Name ~= "HumanoidRootPart" and cfs[d] and not own and not (LOOKS and (d.Transparency or 0) >= 1) then -- as malhas da página APARÊNCIA só existem no Roblox: na foto elas ficam de fora, para não virarem caixas
				for _, x in ipairs(d:GetChildren()) do -- rosto da página APARÊNCIA
					if x:IsA("Decal") and string.find(x.Name, "Aparencia", 1, true) then
						table.insert(list, part("Rosto:" .. string.match(x.Texture, "%d+$"), { Size = V(1.25, 1.25, 1.25), Color = d.Color }, cfs[d]))
					end
				end
				local skull = LOOKS and (d.Name == "Head" or d.Name == "AparenciaRosto") -- a cabeça clássica tem 1,2 de lado, não os 2 da peça
				if d:GetAttribute("Relevo") or d:GetAttribute("Cheia") then -- olhos, boca, sobrancelha e piscada desenhados
					table.insert(list, part(d:GetAttribute("Malha"), d, cfs[d]))
					continue
				end
				local mesh = d.Parent.Name == "Palpebras" and d:FindFirstChildOfClass("SpecialMesh")
				if mesh and mesh.Scale.Y == 0 then
					continue
				elseif mesh then -- pálpebra: o tamanho e o lugar vêm da malha
					table.insert(list, part("Ellipsoid", { Size = d.Size * mesh.Scale, Color = d.Color }, cfs[d] * CFrame.new(mesh.Offset)))
					continue
				end
				table.insert(list, if skull then part("Head", { Size = V(1.2, 1.08, 1.2), Color = d.Color }, cfs[d]) else part(if d.Name == "Head" then "Head" elseif d:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid" else "Rounded", d, cfs[d]))
			end
		end
	end
	local head = model and model:FindFirstChild("Head")
	if head and not head:FindFirstChild("AparenciaOlhos", true) then -- olhos simples: o rosto de verdade é o do avatar, que só existe no Roblox
		local _, cfs = __MOCK_SOLVE(model)
		for _, e in ipairs({ { -0.2, 0.24, 0.34 }, { 0.2, 0.24, 0.34 } }) do
			table.insert(list, part("Ellipsoid", { Size = V(0.15, 0.3, 0.1), Color = rgb(24, 24, 32) }, cfs[head] * CFrame.new(e[1], 0.06, -(if LOOKS then 0.6 else head.Size.Z / 2))))
		end
	end
	local cam = workspace.CurrentCamera
	local eye, look = cam.CFrame.Position, cam.CFrame.Position + cam.CFrame.LookVector * 20
	local shell = head and head:FindFirstChild("OlharFolha", true)
	local face = if shell then litFace(shell, select(2, __MOCK_SOLVE(model))[head], j) else ""
	print(string.format('SCENE %s {' .. face .. '"cam":{"p":%s,"l":%s,"f":%.1f},"player":{"p":[0,3,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[%s],"moods":[{"haze":[44,92,132],"decay":[16,24,62],"shade":[74,104,150],"tint":[238,248,255],"clock":23,"night":1,"sun":0.55}]}',
		name, j({ eye.X, eye.Y, eye.Z }, "%.2f"), j({ look.X, look.Y, look.Z }, "%.2f"), cam.FieldOfView, table.concat(list, ","), table.concat(SIM.exportFx({ scene or Instance.new("Folder") }), ",")))
	snapshot(name .. (if PHONE then "_celular" else ""))
end
local function press(name)
	for _, d in ipairs(pg.MainMenuHUD:GetDescendants()) do
		if d.Name == name and d:IsA("GuiButton") then
			d.Activated:Fire()
			return
		end
	end
	error("botão não encontrado: " .. name)
end
if LOOKS then -- a página APARÊNCIA: o vestir é o módulo REAL do servidor
	-- a loja do Roblox não existe aqui: o cabelo comprado entra vazio (na foto ele só aparece no botão)
	game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, ask)
		local class = if (tonumber(ask.Shirt) or 0) > 0 then "Shirt" elseif (tonumber(ask.Pants) or 0) > 0 then "Pants" else nil
		if class then
			local m = Instance.new("Model")
			Instance.new(class).Parent = m
			return m
		end
		local m, x, h = Instance.new("Model"), Instance.new("Accessory"), Instance.new("Part")
		h.Name, h.Transparency, h.Parent, x.Parent = "Handle", 1, x, m
		return m
	end
	SIM.classMethods.Humanoid.AddAccessory = function(self, x)
		x.Parent = self.Parent
	end
	for _, s in ipairs(GAME.client) do
		if s.Name == "PiscaClient" then SIM.runScript(s) end
	end
	local Aparencia, Config = require(game:GetService("ServerScriptService").Social.Aparencia), require(RS.Modules.AparenciaConfig)
	remotes.AparenciaRequest.OnServerEvent:Connect(function(who, id, index)
		local look = Config.decode(who:GetAttribute("Aparencia"))
		Config.choose(look, id, index)
		who:SetAttribute("Aparencia", Config.encode(look))
		Aparencia.load(look)
		Aparencia.apply(who.Character, look)
		who:SetAttribute("AparenciaVez", (who:GetAttribute("AparenciaVez") or 0) + 1)
	end)
	local t = if PHONE then "lobac_" elseif LIT then "lobo_" else "loba_"
	frames(390, 1 / 30)
	press("Personagem")
	frames(60, 1 / 30)
	shoot(t .. "0_personagem")
	local function lids(shut) -- a piscada parada no ponto da foto
		local folder = workspace.Santuario.Personagem:FindFirstChild("Palpebras", true)
		require(RS.Modules.Palpebra).set(folder, shut)
	end
	press("Aparencia")
	if LIT then
		press("AbaOlhos") press("Olhos49") press("CorOlhos1") press("AbaBoca") press("Boca15") press("AbaOlhos")
		frames(110, 1 / 30)
		lids(0) shoot(t .. "1_apagado")
		local O, who = require(RS.Modules.OlharTempestade), workspace.Santuario.Personagem
		task.spawn(O.preload)
		for _ = 1, 4000 do
			frames(5, 1 / 30)
			if O.image("Respingo3") then break end
		end
		for i, stage in ipairs({ 3, 4, 6 }) do
			O.mask(who, false, stage)
			frames(3, 1 / 30)
			shoot(t .. (i + 1) .. "_aceso")
		end
		return
	end
	press("Cabelo5")
	frames(110, 1 / 30)
	shoot(t .. "1_cabelo")
	press("AbaOlhos") press("Olhos49") press("CorOlhos10")
	frames(110, 1 / 30)
	lids(0) shoot(t .. "2c_olhos_abertos")
	lids(0.55) shoot(t .. "2d_olhos_meio")
	lids(0.25) shoot(t .. "2d1_olhos") lids(0.8) shoot(t .. "2d2_olhos") -- quadros do vídeo da piscada
	lids(1) shoot(t .. "2e_olhos_fechados")
	press("Olhos12") -- olho de imagem: a folha da cor da pele desce por cima
	frames(110, 1 / 30)
	lids(0.55) shoot(t .. "2h_imagem_meio") lids(1) shoot(t .. "2i_imagem_fechado")
	press("Olhos49")
	press("AbaBoca") press("Boca13")
	frames(110, 1 / 30)
	lids(0) shoot(t .. "2f_boca")
	press("AbaRosto") press("Sobrancelha5")
	frames(110, 1 / 30)
	lids(0) shoot(t .. "2g_sobrancelha")
	press("AbaCabelo") press("CorCabelo13") press("Cabelo4") press("CorCabelo6")
	frames(110, 1 / 30)
	press("AbaCalca") press("Calca3")
	frames(110, 1 / 30)
	shoot(t .. "3b_calca")
	press("Calca2") press("AbaRoupa") press("Camisa5")
	frames(110, 1 / 30)
	shoot(t .. "3_roupa")
	press("AbaExtras") press("Mascara1") press("Cabeca1")
	frames(110, 1 / 30)
	shoot(t .. "4b_extras")
	press("Costas1")
	frames(110, 1 / 30)
	shoot(t .. "4_capa")
	press("AbaCorpo") press("Raca2") press("Pele9")
	frames(110, 1 / 30)
	shoot(t .. "5_corpo")
	return
end
local tag = if PHONE then "lobc_" elseif PART == "reserva" then "lobr_" else "lob_"
frames(390, 1 / 30)
shoot(tag .. "1_inicio")
press("Personagem")
frames(150, 1 / 30)
shoot(tag .. "2_personagem")
press("Hero2")
frames(110, 1 / 30)
shoot(tag .. "2b_nilo")
press("Hero3")
frames(110, 1 / 30)
shoot(tag .. "2c_yuna")
press("Voltar")
frames(60, 1 / 30)
press("Loja")
frames(150, 1 / 30)
shoot(tag .. "3_loja")
press("Voltar")
frames(60, 1 / 30)
press("Configuracoes")
frames(150, 1 / 30)
shoot(tag .. "4_ajustes")
press("Voltar")
frames(150, 1 / 30)
press("Jogar")
frames(26, 1 / 30)
shoot(tag .. "5_corrida")
frames(17, 1 / 30)
shoot(tag .. "6_salto")
