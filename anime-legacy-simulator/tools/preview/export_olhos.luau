-- Vídeo dos olhos: os módulos REAIS SeaPose, LandPose e Blink mexem os bichos e cada quadro é exportado. Uso: tools/preview/olhos.py
local Modules = game:GetService("ReplicatedStorage").Modules
local SeaMesh, SeaPose, LandPose = require(Modules.SeaMesh), require(Modules.SeaPose), require(Modules.LandPose)
local BirdPose = require(Modules.BirdPose)
local FPS, SECONDS = 30, 7
local keyOf, meshOf = {}, {}
local pieces, clone = SeaMesh.pieces, SeaMesh.clone
SeaMesh.pieces = function(name)
	local list = pieces(name)
	for key, piece in pairs(list) do
		keyOf[piece] = name .. "/" .. key
	end
	return list
end
SeaMesh.clone = function(piece, scale, parent)
	local p, offset = clone(piece, scale, parent)
	meshOf[p] = keyOf[piece]
	return p, offset
end
-- nome, de terra?, câmera (vezes o tamanho do olho até o bicho): lado, altura, frente; ritmo
local CAST = if NOVOS then { { { "PeixeEspada", false, 11, 2.5, -9, 0.7 }, { "AguaViva", false, 4, 0, -15, 0.45 }, { "PeixeEspada", false, 4, 1, -4, 0.7 }, { "AguaViva", false, 5, 7, -13, 0.7 } } } elseif BOCA then { { { "Tubarao", false, 7, 0.5, -9, 0.7 }, { "TubaraoBranco", false, 8, -2.5, -6, 0.7 }, { "TubaraoMartelo", false, 1, -3, -13, 0.6 }, { "Tubarao", false, 2.5, -1, -13, 0.7 } } } else {
	{ { "Tubarao", false, 8, 2.2, -10, 0.7 }, { "Orca", false, 6.5, 2, -8.5, 0.5 }, { "Golfinho", false, 3.8, 1, -4.6, 0.6 }, { "Palhaco", false, 3, 0.7, -3, 0.5 } },
	{ { "TubaraoBranco", false, 8, 2.2, -10, 0.7 }, { "Tartaruga", false, 5, 2, -6, 0.5 }, { "Polvo", false, 6, 2, -8, 0.4 }, { "Baleia", false, 11, 2.5, -10, 0.4 } },
	{ { "Coruja", true, 0.2, 0.5, -4.8, 0 }, { "Lobo", true, 4.2, 1.2, -6, 5 }, { "Tigre", true, 4.2, 1.2, -6, 4 }, { "Dragao", true, 5.5, 1.4, -7, 0 } },
}
math.randomseed(7)
local done = false
task.spawn(function()
for page, cast in ipairs(CAST) do
	local out = {}
	for _, c in ipairs(cast) do
		local name, land = c[1], c[2]
		local folder = Instance.new("Folder")
		folder.Parent = workspace
		local rig = SeaPose.new(name, 1, folder)
		local lid = SeaMesh.pieces(name).LidR
		if not lid then -- água-viva: sem olhos
			lid = { joint = Vector3.new(0, -2.4, 0) } :: any
		end
		local list, frames = {}, {}
		for i, part in ipairs(rig.Parts) do
			list[i] = string.format('["%s",%.4f,%.4f,%.4f]', meshOf[part], part.Size.X, part.Size.Y, part.Size.Z)
		end
		for i = -60, FPS * SECONDS - 1 do
			if i < 0 then
				if rig.Eyes then
					rig.Eyes.Next = 9
				end
			elseif i == 0 and rig.Eyes then -- no vídeo a primeira piscada vem logo; depois segue o ritmo do jogo
				rig.Eyes.Next = 0.3 + math.random() * 1.6
			end
			if name == "Coruja" then
				BirdPose.step(rig, CFrame.identity, 1 / FPS, 0)
			elseif land then
				LandPose.step(rig, CFrame.identity, 1 / FPS, c[6])
			else
				local t = i / FPS
				if string.sub(name, 1, 7) == "Tubarao" then -- uma mordida no fim do vídeo; no vídeo da boca, três
					rig.Bite = math.clamp(1.25 - math.abs((if BOCA then t % 2.3 - 1.4 else t - 4.6)) / 0.4, 0, 1)
				end
				SeaPose.swim(rig, CFrame.identity, 1 / FPS, c[6])
			end
			SeaPose.flush()
						if i >= 0 then
				local row = {}
				for k, part in ipairs(rig.Parts) do
					local p = part.CFrame.p
					local x, y, z, a, b, d, e, f, g, h, m, n = p.X, p.Y, p.Z, table.unpack(part.CFrame.r)
					row[k] = string.format("%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f", x, y, z, a, b, d, e, f, g, h, m, n)
				end
				table.insert(frames, "[" .. table.concat(row, ",") .. "]")
			end
		end
		table.insert(out, string.format('{"name":"%s","eye":[%.3f,%.3f,%.3f],"cam":[%.2f,%.2f,%.2f],"land":%s,"parts":[%s],"frames":[%s]}', name, lid.joint.X, lid.joint.Y, lid.joint.Z, c[3], c[4], c[5], tostring(land), table.concat(list, ","), table.concat(frames, ",")))
		folder:Destroy()
	end
	print("PAGINA " .. page .. " [" .. table.concat(out, ",") .. "]")
end
done = true
end)
for _ = 1, 4000 do -- montar as malhas leva alguns quadros
	if done or SIM.errors[1] then
		break
	end
	SIM.frames(1)
end
for _, e in ipairs({ SIM.errors[1], SIM.errors[2] }) do
	print("ERRO: " .. e)
end
