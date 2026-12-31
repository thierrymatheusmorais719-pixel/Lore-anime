-- Testes da explosão da Bijudama: a do arquivo do dono do jogo, branca e dourada (VfxExplosaoRosa), e a cúpula de reserva (VfxDomoLuz), para quando o modelo não chegou.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS = game:GetService("ReplicatedStorage")
local list = require(RS.Modules.PowerConfig).SunKits.Vendaval
local p = SIM.addPlayer("Dono", 974)
SIM.setupClient(p, 1600, 900)
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "LocalFx", workspace
require(RS.Modules.Vfx).start(folder)
SIM.frames(120)
print("EXPLOSÃO")
do
	local Boom, Cine, K = require(RS.Modules.VfxBijudama), require(RS.Modules.CameraCine), require(RS.Modules.LutaKit)
	SIM.run(8)
	local ground = p.Character.HumanoidRootPart.Position + V(0, -3, -120)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(ground + V(0, 40, 260), ground)
	local scene = { element = "Sombra", ability = list[3], c = Color3.new(1, 0, 1), hot = Color3.new(1, 1, 1), model = p.Character, pos = ground, dir = V(0, 0, -1), more = "tiro", time = 60 }
	-- a explosão do arquivo do dono do jogo, branca e dourada
	do
		local Dome, Pink = require(RS.Modules.VfxDomoLuz), require(RS.Modules.VfxExplosaoRosa)
		check(Dome.pink(), "a explosão do arquivo está pronta para tocar")
		task.spawn(Boom.boom, scene, ground, ground, list[3].Size)
		local seen, groups, burst, beamFrom, beamTo, beamWide, top, last, wild, oldDome, far, shaken = {}, {}, 0, nil, 0, 0, 0, 0, 0, false, 0, 0
		local all, blue = 0, 0
		for i = 1, 60 * (Boom.Last + 2) do
			SIM.frames(1)
			workspace.CurrentCamera.CFrame = CFrame.lookAt(ground + V(0, 40, 260), ground)
			local t = i / 60
			if Cine.rumble().Magnitude > 0.001 then shaken = t end
			oldDome = oldDome or workspace:FindFirstChild("DomoMiolo", true) ~= nil or workspace:FindFirstChild("FogoBijudama", true) ~= nil
			local model = workspace:FindFirstChild(Pink.Name, true)
			if model then
				last = t
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("MeshPart") and d.Transparency < 0.95 then
						seen[d.Name] = true
						groups[d.Parent.Name] = groups[d.Parent.Name] or t
						if math.max(d.Size.X, d.Size.Y, d.Size.Z) > 2048 or d.Size.X ~= d.Size.X then wild += 1 end
					elseif d:IsA("ParticleEmitter") and d.Enabled then
						burst = math.max(burst, d.Rate)
					elseif d:IsA("Beam") and d.Enabled and d.Attachment1 and d.Attachment1.Name == "." then
						beamFrom, beamTo, beamWide, top = beamFrom or t, t, math.max(beamWide, d.Width0), math.max(top, d.Attachment1.Position.Magnitude)
					end
					if i == 1 then
						local c = if d:IsA("MeshPart") then d.Color elseif (d:IsA("ParticleEmitter") or d:IsA("Beam")) then d.Color.Keypoints[1].Value else nil
						if c then
							all += 1
							if c.B > c.G + 0.02 and c.B > 0.3 then blue += 1 end
						end
					end
				end
			end
			if i % 20 == 0 then
				for _, d in ipairs(workspace:GetDescendants()) do
					if d.Name == "OndaDePoeira" then far = math.max(far, ((d.Position - ground) * V(1, 0, 1)).Magnitude) end
				end
			end
		end
		local n = 0
		for _ in pairs(seen) do n += 1 end
		check(groups.Toque and groups.Orbe and groups.Coluna and groups.Toque < groups.Orbe and groups.Orbe < groups.Coluna, "as três partes tocam na ordem: toque, esfera e coluna", tostring(groups.Toque) .. " " .. tostring(groups.Orbe) .. " " .. tostring(groups.Coluna))
		check(n == 13, "todas as malhas do arquivo aparecem", n)
		check(all > 100 and blue == 0, "nada ficou azul, roxo nem rosa: tudo branco, amarelo claro ou dourado", blue .. " de " .. all)
		check(beamFrom ~= nil and beamFrom > Boom.Last * 0.4 and beamFrom < Boom.Last * 0.5 and beamTo > Boom.Last - 0.4 and beamTo < Boom.Last + 0.2, "a coluna de luz sobe no meio e dura até o fim", tostring(beamFrom) .. " a " .. beamTo)
		check(beamWide > list[3].Size * 2.4 and top > list[3].Size * 8, "larga como a área do golpe e alta até o céu", beamWide .. ", " .. top)
		check(wild == 0, "nenhuma peça passa do limite do Roblox")
		check(burst <= 60, "as partículas ficam dentro do limite", burst)
		check(not oldDome, "a cúpula e o fogo laranja de antes não aparecem por cima")
		check(last > Boom.Last - 0.1 and last < Boom.Last + 0.9 and workspace:FindFirstChild(Pink.Name, true) == nil and workspace:FindFirstChild("PeDaColuna", true) == nil, "dura " .. Boom.Last .. " segundos e some por completo", last)
		check(shaken > Boom.Last - 0.4 and shaken < Boom.Last + 0.2 and far > list[3].Size * 4, "o chão treme do começo ao fim e a onda de poeira corre longe", shaken .. ", " .. far)
		SIM.run(8)
		RS.Modelos:FindFirstChild(Pink.Name).Name = "Guardada" -- daqui para baixo, a explosão de reserva: o modelo não chegou
		check(not Dome.pink(), "sem o modelo, entra a cúpula de reserva")
	end
	task.spawn(Boom.boom, scene, ground, ground, list[3].Size)
	local radius, until_, shaken, far, first = 0, 0, 0, 0, nil
	local fireFrom, fireTo, fireWide, flames = nil, 0, 0, 0 -- o fogo do arquivo (FogoBijudama)
	local domeAt, domeWide, domeTop, broke, mushroom = nil, 0, 0, nil, false
	for i = 1, 60 * (Boom.Last + 2) do
		SIM.frames(1)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(ground + V(0, 40, 260), ground)
		local t = i / 60
		local power = Cine.rumble().Magnitude
		if power > 0.001 then shaken = t end
		local fireball = workspace:FindFirstChild("FogoBijudama", true)
		if fireball then
			local lit = 0
			for _, d in ipairs(fireball:GetDescendants()) do
				if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end
				if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.X > 4 then
					fireFrom, fireWide = fireFrom or t, math.max(fireWide, d.Size.X)
				end
				if d:IsA("Beam") and d.Enabled then fireTo = t end -- a bola se desfaz antes; as colunas de fogo ficam até o fim
			end
			flames = math.max(flames, lit)
		end
		local core = workspace:FindFirstChild("DomoMiolo", true)
		if core and core.Transparency < 0.5 then
			domeWide, domeTop = math.max(domeWide, core.Size.X), math.max(domeTop, core.Position.Y + core.Size.Y / 2 - ground.Y)
			if core.Size.X > list[3].Size * 1.8 then domeAt = domeAt or t end
			broke = t
		end
		if not mushroom and i % 10 == 0 then
			for _, d in ipairs(workspace:GetDescendants()) do -- o cogumelo de antes: nuvem no alto, acima da cúpula
				if d:IsA("BasePart") and d.Name:match("^NuvemNuvem") and d.Transparency < 0.95 and d.Position.Y - ground.Y > list[3].Size then mushroom = true break end
			end
		end
		if core then until_ = t end
		if i % 20 == 0 then
			for _, d in ipairs(workspace:GetDescendants()) do
				if d.Name == "OndaDePoeira" then far = math.max(far, ((d.Position - ground) * V(1, 0, 1)).Magnitude) end
			end
		end
	end
	check(until_ > Boom.Last - 0.5 and until_ < Boom.Last + 0.7, "a de reserva dura o mesmo tempo", until_)
	check(shaken > Boom.Last - 0.4 and shaken < Boom.Last + 0.2, "e o chão treme do começo ao fim", shaken)
	check(domeAt ~= nil and domeAt < 0.6, "a cúpula de luz abre de uma vez", domeAt)
	check(domeWide > list[3].Size * 2.2 and domeTop > list[3].Size, "e engole a área inteira do golpe", domeWide .. ", " .. domeTop)
	check(broke ~= nil and broke > Boom.Last * 0.47 and broke < Boom.Last * 0.6, "ela segura aberta e rompe no meio da explosão", broke)
	check(not mushroom, "não tem mais cogumelo")
	check(fireFrom ~= nil and fireFrom > Boom.Last * 0.35 and fireFrom < Boom.Last * 0.58 and fireTo > Boom.Last * 0.75 and fireTo < Boom.Last + 0.2, "o fogo aparece quando a cúpula rompe e queima até o fim", tostring(fireFrom) .. " a " .. fireTo)
	check(fireWide > list[3].Size * 1.8 and flames == 9, "a bola de fogo é do tamanho da explosão, com as 9 chamas do arquivo", fireWide .. ", " .. flames)
	check(workspace:FindFirstChild("FogoBijudama", true) == nil, "o fogo some por completo")
	check(far > list[3].Size * 4, "a onda de poeira corre muito além da explosão", far)
	check(Cine.rumble().Magnitude == 0, "depois a câmera fica quieta")
	SIM.run(8)
	local left_ = 0
	for _, d in ipairs(workspace:GetDescendants()) do if d.Name == "OndaDePoeira" or d.Name:match("^NuvemNuvem") or d.Name:match("^NuvemMiolo") or d.Name:match("^Domo") or d.Name:match("^EstouroLuz") then left_ += 1 end end
	check(left_ == 0, "e a poeira não deixa sobra", left_)
	RS.Modelos.Guardada.Name = "ExplosaoRosa"
end
print(string.format("RESULTADO EXPLOSAO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
