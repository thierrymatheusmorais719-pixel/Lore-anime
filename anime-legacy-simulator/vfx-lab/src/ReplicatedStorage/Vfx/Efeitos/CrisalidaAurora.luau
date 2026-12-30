--!strict
-- Crisálida da Aurora — transformação de cinema (12,5 s). Nível 5.
-- Atos: 0-1.4 o mundo escurece e o vento é sugado · 1.4-3.4 vinte telhas de vidro fecham o casulo · 3.4-5.2 silêncio, a luz vaza pelas frestas
--       5.2 ESTOURO · 5.3-7.6 as asas abrem pena por pena · 7.6-10.6 pose e a câmera volta · 10.6-12.5 as penas se soltam e somem.
-- Técnicas: icosaedro de telhas iguais, câmera em trilha, cor da tela, feixes de luz pelas frestas, asa por conta (sem animação enviada).
-- Só o dono vê a câmera e a cor da tela mudarem. Quem está perto vê o efeito no mundo, com a câmera livre.

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local Corpo = require(script.Parent.Parent:WaitForChild("Corpo"))
local Camera = require(script.Parent.Parent:WaitForChild("Camera"))
local Malhas = require(script.Parent.Parent:WaitForChild("Malhas"))
local C = Kit.Curvas
local A = CFrame.Angles
local rad = math.rad

local FECHA, RACHA, ESTOURA, ABRE, VOLTA, SOLTA, FIM = 1.4, 3.4, 5.2, 5.35, 9.4, 10.6, 12.5

return function(ctx: Kit.Ctx)
	local vidro, luzCor, raizPena, pontaPena = table.unpack(ctx.p.Cores :: { Color3 })
	local e, s = ctx.e, ctx.sorte
	local neon = { Material = Enum.Material.Neon }
	local altura = ctx.corpo.altura
	local chao = ctx.base()

	local function flutua(t: number): number -- quanto o corpo sai do chão (só no desenho; a física não muda)
		return (3.2 * C.macio(C.janela(t, 0.3, 2.6)) + 1.4 * C.sai(C.janela(t, ESTOURA, ESTOURA + 0.8)) - 4.6 * C.macio(C.janela(t, VOLTA, VOLTA + 1.4))) * e
	end
	local function meio(t: number): CFrame -- centro do casulo e do peito
		return chao * CFrame.new(0, altura + 0.2 * e + flutua(t), 0)
	end

	-- ATO 1: vento sugado para dentro (a peça invisível dá o volume; Sphere só funciona direito em peça, não em Attachment)
	local volume = ctx.peca("Ball", luzCor, { Transparencia = 1 })
	volume.poe(meio(1.2), 26 * e)
	local vento = ctx.emissor(volume.parte, "Risco", { Rate = 46, Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(13, 19), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Orientation = Enum.ParticleOrientation.VelocityParallel, Size = Kit.ns({ 0, 0 }, { 0.4, 0.5 * e }, { 1, 0.1 }), Squash = Kit.ns(1.6), Color = Kit.cs(vidro:Lerp(luzCor, 0.7), luzCor), LightEmission = 0.8, Transparency = Kit.ns({ 0, 1 }, { 0.3, 0.3 }, { 1, 0.5 }) })
	local pChao = ctx.ponto(chao * CFrame.new(0, 0.3, 0))
	local folhas = ctx.emissor(pChao, "Fumaca", { Rate = 12, Lifetime = NumberRange.new(0.9, 1.4), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(85, 85), Drag = 2, Size = Kit.ns({ 0, 1 * e }, { 1, 3.6 * e }), Transparency = Kit.ns({ 0, 0.8 }, { 0.4, 0.3 }, { 1, 1 }), Color = Kit.cs(Kit.rgb(190, 196, 200)), LightInfluence = 1 })

	-- ATO 2: casulo
	local telhas = {}
	for i, giro in Malhas.Telhas do
		local alto = (giro.UpVector.Y + 1) / 2 -- fecha de baixo para cima
		telhas[i] = { p = ctx.peca("Telha", vidro, { Material = Enum.Material.Glass, Transparencia = 0.06, Reflexo = 0.06 }), giro = giro, quando = FECHA + alto * 1.25 + s:NextNumber(0, 0.15), encaixou = false,
			roda = s:NextUnitVector(), foge = s:NextNumber(20, 34), solta = s:NextUnitVector() }
	end
	local miolo = ctx.peca("Ball", luzCor, { Material = Enum.Material.Neon, Transparencia = 1 }) -- logo atrás das telhas: é ele que acende TODAS as frestas de uma vez
	local coracao = ctx.peca("Ball", luzCor, { Material = Enum.Material.Neon, Transparencia = 1 })
	local pMeio = ctx.ponto(meio(0))
	local encaixe = ctx.emissor(pMeio, "Estrela", { Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(0, 3), SpreadAngle = Vector2.new(180, 180), Size = Kit.ns({ 0, 0 }, { 0.2, 1.8 * e }, { 1, 0 }), Color = Kit.cs(luzCor), LightEmission = 1 })
	local pEncaixe = ctx.ponto(meio(0))
	encaixe.Parent = pEncaixe

	-- ATO 3: luz pelas frestas
	local frestas = {}
	for i = 1, 11 do
		local d = Malhas.Telhas[i].RightVector:Lerp(Malhas.Telhas[i].UpVector, 0.55).Unit
		local a, b = ctx.ponto(meio(0)), ctx.ponto(meio(0))
		frestas[i] = { d = d, a = a, b = b, quando = RACHA + 0.25 + i * 0.13, f = ctx.feixe(a, b, { Color = Kit.cs(luzCor, raizPena), LightEmission = 1, Segments = 4, Width0 = 0.4 * e, Width1 = 4.2 * e, Transparency = Kit.ns(1), Enabled = false }) }
	end
	local luz = ctx.luz(pMeio, luzCor, 0, 34 * e)

	-- ATO 4: estouro
	local ondas = { ctx.peca("AroFino", luzCor, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Aro", raizPena, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Onda", Kit.rgb(168, 162, 158), { Transparencia = 1 }) }
	local brilhos = ctx.emissor(pMeio, "Brilho", { Lifetime = NumberRange.new(0.8, 1.8), Speed = NumberRange.new(16, 46), SpreadAngle = Vector2.new(180, 180), Drag = 2.4, Acceleration = Vector3.new(0, -5, 0), Size = Kit.ns({ 0, 0.5 * e }, { 1, 0 }), Color = Kit.cs(luzCor, pontaPena), LightEmission = 1 })
	local poeira = ctx.emissor(pChao, "Fumacinha", { Lifetime = NumberRange.new(0.8, 1.5), Speed = NumberRange.new(18, 34), SpreadAngle = Vector2.new(88, 88), Drag = 3, Size = Kit.ns({ 0, 1.6 * e }, { 1, 6 * e }), Transparency = Kit.ns({ 0, 0 }, { 0.5, 0.3 }, { 1, 1 }), Color = Kit.cs(Kit.rgb(196, 190, 186)), LightInfluence = 1 })

	-- ATO 5: asas. Cada lado: 9 penas longas e 6 curtas por cima; cada pena tem uma de fora (cor) e uma de dentro (clara)
	local penas = {}
	for _, lado in { -1, 1 } do
		for fila = 1, 2 do
			local n = if fila == 1 then 9 else 6
			for i = 1, n do
				local u = (i - 1) / (n - 1)
				local tom = raizPena:Lerp(pontaPena, u)
				table.insert(penas, { lado = lado, fila = fila, u = u, fora = ctx.peca("Pena", tom, { Material = Enum.Material.Neon, Transparencia = 0.12 }), dentro = ctx.peca("Pena", luzCor, neon),
					comp = (if fila == 1 then 8.6 - 3.9 * math.abs(u - 0.18) ^ 0.9 else 3.7 - 1.1 * u) * e, solta = SOLTA + (1 - u) * 0.7 + s:NextNumber(0, 0.25), vai = Vector3.new(s:NextNumber(-2, 2), s:NextNumber(1.5, 4), s:NextNumber(-2, 2)) })
			end
		end
	end
	local halo = ctx.peca("AroFino", luzCor, neon)
	local setas = {}
	for i = 1, 12 do
		setas[i] = ctx.peca("Lamina", luzCor, neon)
	end
	local queda = ctx.emissor(pMeio, "Estrela", { Rate = 16, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -2.5, 0), Drag = 1, Size = Kit.ns({ 0, 0 }, { 0.15, 0.5 * e }, { 1, 0 }), Color = Kit.cs(luzCor, pontaPena), LightEmission = 1 })

	-- poses
	local encolhe = { BracoD = A(rad(75), 0, rad(-48)), BracoE = A(rad(75), 0, rad(48)), PernaD = A(rad(48), 0, 0), PernaE = A(rad(34), 0, 0), Cabeca = A(rad(-30), 0, 0) }
	local explode = { BracoD = A(rad(-16), 0, rad(96)), BracoE = A(rad(-16), 0, rad(-96)), PernaD = A(rad(-14), 0, rad(5)), PernaE = A(rad(16), 0, rad(-5)), Cabeca = A(rad(24), 0, 0), Tronco = A(rad(12), 0, 0) }
	local gloria = { BracoD = A(rad(8), 0, rad(38)), BracoE = A(rad(8), 0, rad(-38)), PernaD = A(rad(-10), 0, 0), PernaE = A(rad(20), 0, 0), Cabeca = A(rad(4), 0, 0) }
	local trilha = { { 0, {} }, { 1, { BracoD = A(0, 0, rad(22)), BracoE = A(0, 0, rad(-22)), Cabeca = A(rad(18), 0, 0) } }, { 2.4, encolhe }, { ESTOURA - 0.02, encolhe }, { ESTOURA + 0.12, explode, "seco" }, { 7, explode }, { 7.9, gloria }, { VOLTA + 1, gloria }, { VOLTA + 1.7, {} } }
	ctx.posa(function()
		local t = ctx.t
		local pose = Corpo.trilha(trilha, t)
		local saida = table.clone(pose)
		saida.Tronco = CFrame.new(0, flutua(t), 0) * (pose.Tronco or CFrame.new())
		return saida, C.arco(t, 0, 0.2, VOLTA + 1.3, VOLTA + 1.7)
	end)

	-- câmera e tela: só para o dono
	local tela: Camera.Tela? = nil
	if ctx.meu then
		local t2, limpa = Camera.tela()
		tela = t2
		ctx.escopo:guarda(limpa)
		-- { tempo, giro em graus (0 = de frente), distância, altura, altura para onde olha, campo de visão }
		local chaves = { { 0, 30, 17, 5, 3.4, 62 }, { 1.4, 14, 14, 2.2, 4.6, 58 }, { 3.4, -24, 15, 3, 6.4, 56 }, { 5.1, -38, 9.5, 5.4, 6.8, 46 }, { 5.22, -38, 10, 5, 6.8, 52 }, { 5.75, -14, 24, 2.4, 8.2, 72 }, { 7.4, 6, 16, 2.6, 8, 62 }, { 9.2, 18, 15, 4, 7.6, 60 }, { 10.4, 30, 18, 7, 4, 66 } }
		local solta = Camera.toma(function()
			local t = math.min(ctx.t, chaves[#chaves][1])
			local i = 2
			while i < #chaves and t > chaves[i][1] do
				i += 1
			end
			local a, b = chaves[i - 1], chaves[i]
			local x = C.macio(C.janela(t, a[1], b[1]))
			local function m(k: number): number
				return C.mistura(a[k], b[k], x)
			end
			local g = rad(m(2))
			local de = chao * Vector3.new(math.sin(g) * m(3) * e, m(4) * e, -math.cos(g) * m(3) * e)
			return CFrame.lookAt(de, chao * Vector3.new(0, m(5) * e, 0)), m(6)
		end)
		ctx.escopo:guarda(solta)
		ctx.em(10.4, solta) -- a câmera volta antes do efeito acabar: o jogador já pode andar
	end

	ctx.em(0.1, function()
		vento.Enabled, folhas.Enabled = true, true
	end)
	ctx.em(RACHA, function()
		vento.Enabled, folhas.Enabled = false, false -- o silêncio antes do estouro
	end)
	for _, f in frestas do
		ctx.em(f.quando, function()
			f.f.Enabled = true
			ctx.treme(0.12, 0.12)
		end)
	end
	ctx.em(ESTOURA, function()
		ctx.solta(brilhos, 70)
		ctx.solta(poeira, 28)
		ctx.treme(1.3, 0.9)
		ctx.pausa(0.08)
		for _, f in frestas do
			f.f.Enabled = false
		end
	end)
	ctx.em(ABRE + 0.6, function()
		queda.Enabled = true
	end)
	ctx.em(SOLTA + 0.6, function()
		queda.Enabled = false
	end)

	ctx.quadro(function()
		local t = ctx.t
		local m = meio(t)
		pMeio.WorldPosition = m.Position
		-- casulo
		local pressao = C.entra(C.janela(t, RACHA + 0.4, ESTOURA))
		local raio = 4.3 * e * (1 - 0.05 * C.arco(t, RACHA, RACHA + 0.3, RACHA + 0.3, RACHA + 0.6) + 0.07 * pressao)
		local roda = A(0, t * 0.25, 0)
		for _, x in telhas do
			local entra = C.sai(C.janela(t, x.quando - 0.45, x.quando))
			local cf: CFrame
			local tam = raio
			if t < ESTOURA then
				local treme = pressao * 0.03
				cf = m * roda * x.giro * CFrame.new(0, (1 - entra) * 15 * e, 0) * A((1 - entra) * x.roda.X * 5 + s:NextNumber(-treme, treme), 0, (1 - entra) * x.roda.Z * 5)
				if entra <= 0 then
					tam = 0.02
				else
					tam *= math.min(1, entra * 1.6)
				end
				if entra >= 1 and not x.encaixou then
					x.encaixou = true
					pEncaixe.WorldPosition = (cf * CFrame.new(0, raio, 0)).Position
					encaixe:Emit(1)
				end
			else
				local y = t - ESTOURA
				local anda = C.sai(C.janela(y, 0, 1.5))
				cf = m * roda * x.giro * CFrame.new(0, anda * x.foge * e, 0) * CFrame.new(0, raio, 0) * CFrame.fromAxisAngle(x.solta, y * 5) * CFrame.new(0, -raio, 0) + Vector3.yAxis * -9 * y * y
				tam = raio * math.max(0.005, 1 - C.janela(y, 0.7, 1.4))
			end
			x.p.poe(cf, tam)
			x.p.parte.Color = vidro:Lerp(luzCor, pressao * 0.55)
		end
		local clarao = C.janela(t, ESTOURA, ESTOURA + 0.16)
		miolo.some(if t < RACHA or t >= ESTOURA then 1 else 1 - C.macio(C.janela(t, RACHA + 0.2, RACHA + 1.1)))
		miolo.poe(m, raio * 1.86)
		coracao.some(if t < RACHA or clarao >= 1 then 1 else math.max(0.1, 0.75 - pressao * 0.65) + clarao * 0.25)
		coracao.poe(m, (2 + 4.4 * pressao + 6 * C.sai(clarao)) * e)
		if luz then
			luz.Brightness = 3 * pressao + 5 * C.arco(t, ESTOURA - 0.05, ESTOURA, ESTOURA + 0.2, ESTOURA + 1.4) + 1.2 * C.arco(t, ABRE, ABRE + 1, SOLTA, SOLTA + 1)
		end
		if t > RACHA and t < ESTOURA + 0.1 then
			for i, f in frestas do
				local x = C.sai(C.janela(t, f.quando, f.quando + 0.25))
				local d = (m * roda):VectorToWorldSpace(f.d)
				f.a.WorldPosition, f.b.WorldPosition = m.Position + d * raio * 0.8, m.Position + d * raio * (1 + (3 + 1.4 * math.sin(i * 1.9)) * x)
				if x > 0 then
					f.f.Transparency = Kit.ns({ 0, 1 - 0.95 * x }, { 0.4, 1 - 0.4 * x }, { 1, 1 })
				end
			end
		end

		for i, o in ondas do
			local x = C.janela(t, ESTOURA + (i - 1) * 0.05, ESTOURA + 0.75 + i * 0.1)
			o.some(if x <= 0 or x >= 1 then 1 else (if i == 3 then 0.45 else 0.1) + (if i == 3 then 0.55 else 0.9) * x ^ 2)
			if x > 0 and x < 1 then
				local r = ({ 34, 22, 26 })[i] * e * C.sai(x)
				o.poe(if i == 3 then chao * CFrame.new(0, 0.05, 0) else m * A(rad(({ 14, -70, 0 })[i]), 0, rad(({ 8, 20, 0 })[i])), Vector3.new(r, if i == 3 then 7 * e * (1 - x) else r * 0.6, r))
			end
		end

		-- asas
		local costas = m * CFrame.new(0, 0.9 * e, 0.6 * e)
		local bate = math.sin((t - ABRE) * 1.7) * 0.07 * C.janela(t, 7, 8) + 0.34 * C.arco(t, 7.9, 8.25, 8.25, 8.8) -- respira e dá uma batida
		for _, p in penas do
			local ini = ABRE + p.u * 0.75 + (if p.fila == 2 then 0.35 else 0)
			local x = C.mola(C.janela(t, ini, ini + 0.7))
			local cai = C.janela(t, p.solta, p.solta + 1.1)
			if t < ini or cai >= 1 then
				p.fora.poe(m * CFrame.new(0, -400, 0))
				p.dentro.poe(m * CFrame.new(0, -400, 0))
			else
				-- a raiz de cada pena anda pelo "osso" da asa; o ângulo abre em leque de quase vertical até para baixo
				local osso = Vector3.new((0.35 + 3.1 * p.u ^ 0.8) * x, 1.9 * math.sin(p.u * 2.3) * x, 0.25 * p.u) * e
				local ang = rad(C.mistura(168, (if p.fila == 1 then 24 else 40) + 104 * p.u, x)) + bate * (0.4 + p.u)
				local cf = costas * A(0, if p.lado < 0 then math.pi else 0, 0)
				local z = if p.lado < 0 then -1 else 1 -- o lado esquerdo está virado: o "para trás" dele é o contrário
				cf = cf * CFrame.new(osso.X, osso.Y, (osso.Z + (if p.fila == 2 then -0.18 else 0) + p.u * 0.02) * z) * A(0, rad(-16) * z, 0) * A(0, 0, -ang)
				if cai > 0 then
					cf = (cf + p.vai * cai * 1.6 * e) * A(cai * 2, 0, cai * 1.5)
				end
				local tam = p.comp * math.max(0.02, math.min(1, x)) * (1 - C.entra(cai))
				p.fora.poe(cf, Vector3.new(1.55, 1, 1.4) * tam)
				p.dentro.poe(cf * CFrame.new(0, 0.02, 0), Vector3.new(0.62, 0.8, 2.6) * tam)
			end
		end
		local hx = C.mola(C.janela(t, 6.6, 7.3)) * (1 - C.entra(C.janela(t, SOLTA, SOLTA + 0.6)))
		local hcf = m * CFrame.new(0, 2.6 * e, 1.0 * e)
		halo.poe(hcf * A(math.pi / 2, 0, 0), 1.55 * e * math.max(0.01, hx))
		for i, seta in setas do
			local comp = (if i % 3 == 0 then 1.15 else 0.6) * e
			seta.poe(hcf * A(0, 0, i / 12 * 2 * math.pi + t * 0.15) * CFrame.new(0, 1.75 * e * hx, 0) * A(math.pi / 2, 0, 0), Vector3.new(2, 2, comp) * math.max(0.01, hx))
		end

		if tela then
			local escuro = C.arco(t, 0, 1.6, ESTOURA - 0.02, ESTOURA + 0.02)
			local quente = C.arco(t, ESTOURA, ESTOURA + 0.05, 7, 10.2)
			tela.cor.Brightness = -0.13 * escuro
			tela.cor.Saturation = -0.4 * escuro + 0.12 * quente
			tela.cor.Contrast = 0.12 * escuro + 0.06 * quente
			tela.cor.TintColor = Color3.new(1, 1, 1):Lerp(Kit.rgb(168, 200, 226), escuro):Lerp(Kit.rgb(255, 240, 222), quente)
			tela.bloom.Intensity = 0.5 * quente
			tela.faixas(C.arco(t, 0.1, 0.8, VOLTA, 10.3))
			tela.clarao(C.arco(t, ESTOURA - 0.03, ESTOURA + 0.01, ESTOURA + 0.02, ESTOURA + 0.24), luzCor)
		end
		if t > FIM then
			return
		end
	end)
end
