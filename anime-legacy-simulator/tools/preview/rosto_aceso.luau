-- O ROSTO ACESO (OlharTempestade) para as fotos: soma os desenhos que estão na casca de tiras e diz onde fica cada tira. Entra em export_combate e export_lobby
local function litFace(faceHost, headFrame, list)
	local grade = ""
	local eyes = faceHost and faceHost:FindFirstChild("OlharAcesos", true)
	if eyes then -- o rosto pintado na cabeca: os desenhos que estao nela neste instante, somados
		local N = eyes.ImageContent and eyes.ImageContent.Object.Size.X or 768
		local FULL = eyes.Size.X.Offset
		local R, G, B, A = table.create(N * N, 0), table.create(N * N, 0), table.create(N * N, 0), table.create(N * N, 0)
		for _, n in ipairs({ "Folhas", "Fechados", "Sangue", "Acesos", "IrisE", "IrisD", "Conta1", "Conta2", "HaloE", "HaloD" }) do -- na ordem em que o jogo empilha
			local d = faceHost:FindFirstChild("Olhar" .. n, true)
			local o = d and d.Visible and (d.ImageTransparency or 0) < 0.95 and d.ImageContent and d.ImageContent.Object
			if o and o.pixels then
				local ox, oy, w, h = 0, 0, N, N
				local seen, tint = 1 - (d.ImageTransparency or 0), d.ImageColor3 or Color3.new(1, 1, 1)
				local flat = d.Parent:FindFirstChild("OlharFechados")
				if flat and d.Size.Y.Offset ~= FULL then -- os olhos piscando (OlharTempestade.paper): a folha encolhe na altura
					oy, h = (d.Position.Y.Offset - flat.Position.Y.Offset) / FULL * N, d.Size.Y.Offset / FULL * N
				end
				if d:GetAttribute("X") then -- os desenhos pequenos: o lugar deles no rosto
					ox, oy = (d.Position.X.Offset + d:GetAttribute("X")) / FULL * N, (d.Position.Y.Offset + d:GetAttribute("Y")) / FULL * N
					w, h = d.Size.X.Offset / FULL * N, d.Size.Y.Offset / FULL * N
				end
				for y = math.max(0, math.floor(oy)), math.min(N - 1, math.ceil(oy + h)) do
					for x = math.max(0, math.floor(ox)), math.min(N - 1, math.ceil(ox + w)) do
						local u, v = (x + 0.5 - ox) / w * o.Size.X - 0.5, (y + 0.5 - oy) / h * o.Size.Y - 0.5
						u, v = math.floor(u + 0.5), math.floor(v + 0.5)
						if u >= 0 and v >= 0 and u < o.Size.X and v < o.Size.Y then
							local c = buffer.readu32(o.pixels, (v * o.Size.X + u) * 4)
							local k, i = bit32.rshift(c, 24) / 255 * seen, y * N + x + 1
							if k > 0 then
								local rest = A[i] * (1 - k)
								local sum = k + rest
								R[i], G[i], B[i] = (bit32.band(c, 255) * tint.R * k + R[i] * rest) / sum, (bit32.band(bit32.rshift(c, 8), 255) * tint.G * k + G[i] * rest) / sum, (bit32.band(bit32.rshift(c, 16), 255) * tint.B * k + B[i] * rest) / sum
								A[i] = sum
							end
						end
					end
				end
			end
		end
		local out = table.create(N * N)
		for i = 1, N * N do
			out[i] = if A[i] == 0 then "00000000" else string.format("%02x%02x%02x%02x", R[i], G[i], B[i], A[i] * 255)
		end
		local strips = {} -- cada tira: lugar, tamanho e o pedaço do desenho que ela mostra
		for _, s in ipairs(faceHost:GetChildren()) do
			local gu, at = s:FindFirstChildOfClass("SurfaceGui"), s:FindFirstChildOfClass("Weld").C0
			local l = gu.OlharFechados
			local W, H = l.Size.X.Offset, l.Size.Y.Offset
			local x, y = -l.Position.X.Offset, -l.Position.Y.Offset
			table.insert(strips, string.format('{"cf":%s,"s":%s,"uv":%s}', list({ (headFrame * at):GetComponents() }, "%.5f"), list({ s.Size.X, s.Size.Y, s.Size.Z }, "%.5f"), list({ x / W, y / H, (x + gu.CanvasSize.X) / W, (y + gu.CanvasSize.Y) / H }, "%.5f")))
		end
		grade ..= string.format('"rosto":{"px":"%s","tiras":[%s]},', table.concat(out), table.concat(strips, ","))
	end
	return grade
end
