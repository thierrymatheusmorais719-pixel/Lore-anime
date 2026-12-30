--!strict
-- Fio da Maré — combo de espada em três cortes (ritmo de duelo). Nível 3.
-- Ideia: leitura acima de tudo. Cada corte dura 0,3 s, tem três tons chapados (tinta, cor, claro) e some rasgando.
-- Técnicas: FOLHA DE MALHAS (6 desenhos de arco trocados em sequência, sem textura), pausa de impacto, trilha de poses, corte que corre no chão.

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local Corpo = require(script.Parent.Parent:WaitForChild("Corpo"))
local Config = require(script.Parent.Parent:WaitForChild("Config"))
local C = Kit.Curvas
local A = CFrame.Angles
local rad = math.rad

local QUADROS = { 0, 0.03, 0.07, 0.125, 0.18, 0.235, 0.3 } -- quando cada desenho do arco entra; o último número é o fim

return function(ctx: Kit.Ctx)
	local tinta, cor, claro = table.unpack(ctx.p.Cores :: { Color3 })
	local e, corpo = ctx.e, ctx.corpo
	local golpes = Config.Efeitos.FioDaMare.Golpes :: { Config.Golpe }
	local neon = { Material = Enum.Material.Neon }

	-- espada na mão
	local lamina, fio, punho = ctx.peca("Lamina", Kit.rgb(196, 208, 220), { Material = Enum.Material.Metal, Reflexo = 0.15 }), ctx.peca("Lamina", claro, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Punho", tinta)
	local pontaA, pontaB = ctx.ponto(ctx.frente), ctx.ponto(ctx.frente)
	local rastro = ctx.rastro(pontaA, pontaB, { Color = Kit.cs(claro, cor), Transparency = Kit.ns(0.5, 1), Lifetime = 0.07, LightEmission = 0.4, Enabled = false })

	-- a folha de malhas: 6 desenhos x 3 tons, reaproveitados nos três cortes
	local folha = {}
	for i = 1, 6 do
		folha[i] = { ctx.peca("Corte" .. i, tinta, { Transparencia = 1 }), ctx.peca("Corte" .. i, cor, { Transparencia = 1 }), ctx.peca("Corte" .. i, claro, { Material = Enum.Material.Neon, Transparencia = 1 }) }
	end
	-- lugar de cada corte em relação ao pé: { quando, posição, giro, raio }
	local cortes = {
		{ t = golpes[1].t - 0.06, cf = CFrame.new(0, 3.1 * e, -0.6 * e) * A(rad(6), 0, rad(168)), r = 6.4 * e },
		{ t = golpes[2].t - 0.06, cf = CFrame.new(0, 3.2 * e, -0.6 * e) * A(0, 0, rad(38)), r = 6.4 * e },
		{ t = golpes[3].t - 0.08, cf = CFrame.new(0.3 * e, 3.4 * e, -1.4 * e) * A(0, 0, rad(-90)), r = 7.6 * e },
	}

	-- brilho que avisa o último golpe
	local pontoBrilho = ctx.ponto(ctx.frente)
	local brilho = ctx.emissor(pontoBrilho, "Estrela", { Lifetime = NumberRange.new(0.22), Speed = NumberRange.new(0), Size = Kit.ns({ 0, 0 }, { 0.35, 5 * e }, { 1, 0 }), Rotation = NumberRange.new(20), RotSpeed = NumberRange.new(160), Color = Kit.cs(claro), LightEmission = 1, LockedToPart = true })

	-- faíscas: riscos alinhados com a velocidade, saem no sentido do corte
	local pontoFaisca = ctx.ponto(ctx.frente)
	local faisca = ctx.emissor(pontoFaisca, "Risco", { Lifetime = NumberRange.new(0.12, 0.3), Speed = NumberRange.new(26, 62), SpreadAngle = Vector2.new(24, 24), Drag = 5, Size = Kit.ns({ 0, 0.75 * e }, { 1, 0 }), Squash = Kit.ns(1.6),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Color = Kit.cs(claro, cor), LightEmission = 0.8 })
	local estouros = { ctx.peca("Estouro1", claro, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Estouro2", claro, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Estouro3", cor, { Transparencia = 1 }) }
	local batida, ondeBate, giraBate = -1, ctx.frente.Position, 0

	-- corte no chão: um rasgo que corre e lâminas de água que levantam dos dois lados
	local ultimo = golpes[3].t
	local origem = ctx.frente
	local rasgo, rasgoCor = ctx.peca("Lamina", tinta), ctx.peca("Lamina", cor, neon)
	local PASSOS = 11
	local laminas = {}
	for i = 1, PASSOS do
		for _, lado in { -1, 1 } do
			table.insert(laminas, { i = i, lado = lado, fora = ctx.peca("Lingua", cor), dentro = ctx.peca("Lingua", claro, neon), tam = (1.8 + 3 * math.sin(i / PASSOS * math.pi * 0.85)) * e, torce = ctx.sorte:NextNumber(-0.25, 0.25) })
		end
	end
	local pontoAgua = ctx.ponto(ctx.frente)
	local agua = ctx.emissor(pontoAgua, "Brilho", { Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(14, 30), SpreadAngle = Vector2.new(38, 38), Acceleration = Vector3.new(0, -80, 0), Size = Kit.ns({ 0, 0.5 * e }, { 1, 0.1 }), Squash = Kit.ns(0.8),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Color = Kit.cs(claro, cor), LightEmission = 0.3 })

	-- poses: antecipação -> golpe seco -> segura -> próximo
	local t1, t2, t3 = golpes[1].t, golpes[2].t, golpes[3].t
	local parado = { BracoD = A(rad(25), 0, rad(12)) }
	local trilha = {
		{ 0, parado },
		{ t1 - 0.08, { BracoD = A(rad(70), 0, rad(88)), BracoE = A(rad(-25), 0, rad(-18)), Tronco = A(0, rad(-38), 0), PernaD = A(rad(-22), 0, 0), PernaE = A(rad(20), 0, 0) } },
		{ t1 + 0.05, { BracoD = A(rad(78), 0, rad(-62)), BracoE = A(rad(-40), 0, rad(-35)), Tronco = A(rad(-8), rad(40), 0), PernaD = A(rad(24), 0, 0), PernaE = A(rad(-24), 0, 0) }, "seco" },
		{ t2 - 0.09, { BracoD = A(rad(30), 0, rad(-52)), BracoE = A(rad(-30), 0, rad(-30)), Tronco = A(rad(-12), rad(46), 0), PernaD = A(rad(24), 0, 0), PernaE = A(rad(-24), 0, 0) } },
		{ t2 + 0.05, { BracoD = A(rad(130), 0, rad(58)), BracoE = A(rad(-35), 0, rad(-40)), Tronco = A(rad(4), rad(-34), 0), PernaD = A(rad(-20), 0, 0), PernaE = A(rad(22), 0, 0) }, "seco" },
		{ t3 - 0.12, { BracoD = A(rad(205), 0, rad(8)), BracoE = A(rad(190), 0, rad(-8)), Tronco = A(rad(14), 0, 0), PernaD = A(rad(-26), 0, 0), PernaE = A(rad(28), 0, 0) } },
		{ t3 + 0.04, { BracoD = A(rad(52), 0, rad(-10)), BracoE = A(rad(48), 0, rad(10)), Tronco = A(rad(-30), 0, 0) + Vector3.new(0, -0.5, 0), PernaD = A(rad(48), 0, 0), PernaE = A(rad(-34), 0, 0) }, "seco" },
		{ t3 + 0.6, { BracoD = A(rad(50), 0, rad(-10)), BracoE = A(rad(46), 0, rad(10)), Tronco = A(rad(-28), 0, 0) + Vector3.new(0, -0.5, 0), PernaD = A(rad(46), 0, 0), PernaE = A(rad(-32), 0, 0) } },
		{ t3 + 1.05, parado },
	}
	ctx.posa(function()
		return Corpo.trilha(trilha, ctx.t), C.arco(ctx.t, 0, 0.08, t3 + 0.8, t3 + 1.1)
	end)

	ctx.em(t3 - 0.28, function()
		brilho:Emit(1)
	end)
	for i, g in golpes do
		ctx.em(g.t, function()
			local b = ctx.base()
			local alvo = ctx.alvo
			if alvo then -- só estoura e congela se acertou alguma coisa
				ondeBate, batida, giraBate = alvo, ctx.t, ctx.sorte:NextNumber(0, 6)
				local rumo = ({ -b.RightVector, (b.RightVector + Vector3.yAxis).Unit, Vector3.new(0, -0.4, 0) + b.LookVector })[i]
				pontoFaisca.WorldCFrame = CFrame.lookAt(alvo, alvo + rumo) * A(-math.pi / 2, 0, 0) -- o emissor solta para o +Y do ponto
				ctx.solta(faisca, 16)
				ctx.pausa(if i == 3 then 0.11 else 0.055)
			end
			ctx.treme(if i == 3 then 0.75 else 0.25, if i == 3 then 0.4 else 0.18)
			if i == 3 then
				origem = b
			end
		end)
	end
	for i = 1, PASSOS do
		ctx.em(ultimo + 0.02 + i * 0.018, function()
			pontoAgua.WorldPosition = origem * Vector3.new(0, 0.3, -(2.5 + i * 1.8) * e)
			ctx.solta(agua, 4)
		end)
	end

	ctx.quadro(function()
		local t = ctx.t
		local base = ctx.base()
		-- espada
		local mao = corpo.mao("MaoD") * A(rad(24), 0, 0)
		local aparece = C.arco(t, 0, 0.08, t3 + 0.95, t3 + 1.15)
		local tam = Vector3.new(4.6, 4.6, 4.6 * math.max(0.02, aparece)) * e
		lamina.poe(mao, tam)
		fio.poe(mao, tam * Vector3.new(1.15, 0.6, 1.02))
		punho.poe(mao, 4.6 * e * math.max(0.02, aparece))
		local aviso = C.arco(t, t3 - 0.34, t3 - 0.2, t3 + 0.1, t3 + 0.5)
		fio.some(1 - 0.85 * aviso)
		pontaA.WorldPosition, pontaB.WorldPosition = mao * Vector3.new(0, 0, -4.5 * e), mao * Vector3.new(0, 0, -3.7 * e)
		pontoBrilho.WorldPosition = mao * Vector3.new(0, 0, -3.4 * e)
		local cortando = false

		-- arcos: um desenho por vez
		for i = 1, 6 do
			for k, p in folha[i] do
				p.some(1)
			end
		end
		for _, c in cortes do
			local x = t - c.t
			if x >= 0 and x < QUADROS[7] then
				cortando = cortando or x < 0.12
				local q = 1
				while q < 6 and x >= QUADROS[q + 1] do
					q += 1
				end
				local cf = base * c.cf * A(0, rad(x * 60), 0) -- o arco continua escorregando um pouco: nunca fica parado
				local r = c.r * (1 + x * 0.35)
				folha[q][1].some(0)
				folha[q][1].poe(cf, Vector3.new(r * 1.045, r * 0.5, r * 1.045))
				folha[q][2].some(0)
				folha[q][2].poe(cf, Vector3.new(r, r * 0.9, r))
				local miolo = math.min(6, q + 1) -- o claro usa o desenho seguinte, mais fino: sobra cor em volta dele
				folha[miolo][3].some(if q >= 5 then 1 else 0)
				folha[miolo][3].poe(cf, Vector3.new(r * 0.985, r * 1.5, r * 0.985))
			end
		end
		if rastro.Enabled ~= cortando then
			rastro.Enabled = cortando
		end

		-- estouro do acerto, de frente para a câmera
		local cam = workspace.CurrentCamera
		local xb = if batida >= 0 then t - batida else 9
		for i, p in estouros do
			local meu = xb >= (i - 1) * 0.045 and xb < i * 0.045 + (if i == 3 then 0.05 else 0)
			p.some(if meu then 0 else 1)
			if meu and cam then
				p.poe(CFrame.lookAt(ondeBate, cam.CFrame.Position) * CFrame.new(0, 0, -1.6) * A(0, 0, giraBate), (2.6 + i * 0.5) * e)
			end
		end

		-- rasgo no chão
		local xr = t - ultimo
		if xr < 0 then
			rasgo.poe(base * CFrame.new(0, -400, 0))
			rasgoCor.poe(base * CFrame.new(0, -400, 0))
			for _, l in laminas do
				l.fora.poe(base * CFrame.new(0, -400, 0))
				l.dentro.poe(base * CFrame.new(0, -400, 0))
			end
			return
		end
		local corre, fecha = C.sai(C.janela(xr, 0, 0.24)), 1 - C.macio(C.janela(xr, 0.75, 1.25))
		local comp = 23 * e * math.max(0.02, corre)
		local cf = origem * CFrame.new(0, 0.07, -1.2 * e)
		rasgo.poe(cf, Vector3.new(15 * e * fecha, 3, comp))
		rasgoCor.poe(cf * CFrame.new(0, 0.03, -0.5 * e), Vector3.new(7 * e * fecha * (1 - C.janela(xr, 0.35, 0.9)), 3, comp * 0.96))
		for _, l in laminas do
			local x = xr - 0.02 - l.i * 0.018
			local sobe = C.sai(C.janela(x, 0, 0.09)) * (1 - C.entra(C.janela(x, 0.16, 0.42)))
			local lugar = origem * CFrame.new(l.lado * (0.35 + 0.9 * C.janela(x, 0, 0.4)) * e, -0.1, -(2.2 + l.i * 1.8) * e) * A(0, if l.lado < 0 then math.pi else 0, 0) * A(l.torce, l.torce * 2, rad(-8 - 24 * C.janela(x, 0.1, 0.42)))
			l.fora.poe(lugar, Vector3.new(1.5, 1, 1.5) * l.tam * math.max(0.01, sobe))
			l.dentro.poe(lugar * CFrame.new(0.02 * l.tam, 0, 0), Vector3.new(0.75, 0.72, 1.7) * l.tam * math.max(0.01, sobe))
		end
	end)
end
