--!strict
-- Mandíbula de Obsidiana — poder especial de elemento (peso e crueldade de jogo de luta, elemento original: vidro vulcânico). Nível 4.
-- Linha do tempo: 0 agacha e o braço vira pedra · 0.8 soco no chão · 0.8-1.25 a rachadura corre · 1.32 MORDE · 2.02 ESTILHAÇA · até 5.6 esfria e afunda.
-- Técnicas: peças que se montam no braço, erupção em sequência, cor que esfria com o tempo (lava -> brasa -> vidro), detritos calculados.

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local Corpo = require(script.Parent.Parent:WaitForChild("Corpo"))
local Config = require(script.Parent.Parent:WaitForChild("Config"))
local C = Kit.Curvas
local A = CFrame.Angles
local rad = math.rad
local SOCO = 0.8

return function(ctx: Kit.Ctx)
	local vidro, lava, miolo = table.unpack(ctx.p.Cores :: { Color3 })
	local e, corpo, s = ctx.e, ctx.corpo, ctx.sorte
	local golpes = Config.Efeitos.MandibulaObsidiana.Golpes :: { Config.Golpe }
	local MORDE, QUEBRA = golpes[1].t, golpes[2].t
	local casca = { Material = Enum.Material.Glass, Reflexo = 0.12 }
	local neon = { Material = Enum.Material.Neon }

	-- rumo travado no começo: o poder não faz curva atrás do alvo
	local inicio = ctx.base()
	local alvo = ctx.solo(ctx.alvo or inicio * Vector3.new(0, 0, -20))
	local reto = (alvo - inicio.Position) * Vector3.new(1, 0, 1)
	local rumo = CFrame.lookAt(inicio.Position, inicio.Position + (if reto.Magnitude > 4 then reto else inicio.LookVector))
	local longe = math.max(8, reto.Magnitude)

	-- a lava esfria: idade 0 = miolo claro, 1 = vidro apagado
	local function esfria(x: number): Color3
		if x < 0.2 then
			return miolo:Lerp(lava, x / 0.2)
		elseif x < 0.6 then
			return lava:Lerp(lava:Lerp(Color3.new(0, 0, 0), 0.65), (x - 0.2) / 0.4)
		end
		return lava:Lerp(Color3.new(0, 0, 0), 0.65):Lerp(vidro, (x - 0.6) / 0.4)
	end

	-- 1. braço de pedra: 9 lascas voam do chão e se encaixam
	local lascas = {}
	for i = 1, 9 do
		local a = i * 2.4
		lascas[i] = { p = ctx.peca("Lasca", vidro, casca), de = rumo * Vector3.new(math.cos(a) * 3.4 * e, 0.1, math.sin(a) * 3.4 * e), a = a, desce = (i - 1) / 8, quando = 0.06 + i * 0.045 }
	end
	local veia = ctx.peca("Estaca1", lava, neon)

	-- 2. rachaduras em estrela no pé
	local rachas = {}
	for i = 1, 7 do
		rachas[i] = { p = ctx.peca("Lamina", miolo, neon), cf = rumo * CFrame.new(0, 0.06, -1.6 * e) * A(0, i / 7 * 2 * math.pi + s:NextNumber(-0.25, 0.25), 0), comp = s:NextNumber(3.4, 6.2) * e }
	end
	local pedras = {}
	for i = 1, ctx.nivelar(8) do
		local a = i / 8 * 2 * math.pi + s:NextNumber(0, 0.5)
		pedras[i] = { p = ctx.peca("Rocha", Kit.rgb(92, 84, 82)), lugar = rumo * Vector3.new(math.cos(a) * s:NextNumber(3, 4.6) * e, 0, math.sin(a) * s:NextNumber(3, 4.6) * e), tam = s:NextNumber(0.35, 0.75) * e, sobe = s:NextNumber(1, 2.4) * e }
	end

	-- 3. rachadura que corre e estacas dos lados
	local PASSOS = 8
	local trechos, estacas = {}, {}
	for i = 1, PASSOS do
		local quando = SOCO + 0.02 + i * 0.05
		local z = -(2 + (longe - 6) * i / PASSOS)
		trechos[i] = { p = ctx.peca("Lamina", miolo, neon), quando = quando, cf = rumo * CFrame.new(s:NextNumber(-0.5, 0.5) * e, 0.07, z + 1.6) * A(0, s:NextNumber(-0.3, 0.3), 0), comp = ((longe - 6) / PASSOS * 1.7 + 1) }
		for _, lado in { -1, 1 } do
			local h = (2.2 + 3 * i / PASSOS) * s:NextNumber(0.6, 1.3) * e
			table.insert(estacas, { p = ctx.peca(if (i + lado) % 3 == 0 then "Estaca2" else "Estaca1", vidro, casca), quando = quando + s:NextNumber(0, 0.03), h = h, some = 3.1 + i * 0.08,
				cf = rumo * CFrame.new(lado * s:NextNumber(0.9, 2.2) * e, -0.1, z + s:NextNumber(-0.7, 0.7)) * A(0, s:NextNumber(0, 6), 0) * A(s:NextNumber(-0.15, 0.15), 0, 0), pende = lado, deita = s:NextNumber(0.35, 0.85) })
		end
	end

	-- 4. a mandíbula: oito presas em volta do alvo, fechando para dentro
	local boca = CFrame.new(alvo) * rumo.Rotation
	local presas = {}
	for i = 1, 8 do
		local a = i / 8 * 2 * math.pi + 0.2
		local h = (if i % 2 == 0 then 9.5 else 7.2) * e
		presas[i] = { p = ctx.peca(if i % 2 == 0 then "Estaca1" else "Estaca2", vidro, casca), dentro = ctx.peca("Estaca1", lava, neon), h = h, a = a }
	end
	local bola = ctx.peca("Ball", miolo, { Material = Enum.Material.Neon, Transparencia = 1 })
	local ondas = { ctx.peca("Onda", Kit.rgb(120, 108, 102), { Transparencia = 1 }), ctx.peca("Onda", Kit.rgb(120, 108, 102), { Transparencia = 1 }), ctx.peca("AroFino", miolo, { Material = Enum.Material.Neon, Transparencia = 1 }) }
	local estouro = { ctx.peca("Estouro1", miolo, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Estouro2", lava, { Material = Enum.Material.Neon, Transparencia = 1 }), ctx.peca("Estouro3", vidro, { Transparencia = 1 }) }

	local pPe, pAlvo = ctx.ponto(rumo * CFrame.new(0, 0.4, -1.6 * e)), ctx.ponto(CFrame.new(alvo + Vector3.yAxis * 1.5 * e))
	local poeiraProps = { Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(9, 20), SpreadAngle = Vector2.new(80, 80), Drag = 3.4, Size = Kit.ns({ 0, 2 * e }, { 1, 6.5 * e }), Transparency = Kit.ns({ 0, 0 }, { 0.5, 0.25 }, { 1, 1 }),
		Color = Kit.cs(Kit.rgb(116, 104, 98)), LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40) }
	local poeira1, poeira2 = ctx.emissor(pPe, "Fumacinha", poeiraProps), ctx.emissor(pAlvo, "Fumacinha", poeiraProps)
	local brasaProps = { Lifetime = NumberRange.new(0.6, 1.5), Speed = NumberRange.new(12, 34), SpreadAngle = Vector2.new(65, 65), Acceleration = Vector3.new(0, -26, 0), Drag = 1.2, Size = Kit.ns({ 0, 0.42 * e }, { 1, 0 }), Color = Kit.cs(miolo, lava, lava), LightEmission = 0.9 }
	local brasa1, brasa2 = ctx.emissor(pPe, "Brilho", brasaProps), ctx.emissor(pAlvo, "Brilho", brasaProps)
	local vapor = ctx.emissor(pAlvo, "Fumaca", { Rate = 9, Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(40, 40), Size = Kit.ns({ 0, 1.6 * e }, { 1, 4.5 * e }), Transparency = Kit.ns({ 0, 1 }, { 0.2, 0.15 }, { 1, 1 }), Color = Kit.cs(Kit.rgb(70, 64, 70)), LightInfluence = 1 })
	local luz = ctx.luz(pAlvo, lava, 0, 26 * e)

	local agacha = { BracoD = A(rad(-50), 0, rad(24)), BracoE = A(rad(48), 0, rad(-14)), Tronco = A(rad(-20), rad(-30), 0) + Vector3.new(0, -0.55, 0), PernaD = A(rad(-18), 0, 0), PernaE = A(rad(52), 0, 0) }
	local ergue = { BracoD = A(rad(195), 0, rad(18)), BracoE = A(rad(40), 0, rad(-34)), Tronco = A(rad(10), rad(-18), 0), PernaD = A(rad(-14), 0, 0), PernaE = A(rad(20), 0, 0) }
	local soca = { BracoD = A(rad(68), 0, rad(-6)), BracoE = A(rad(-40), 0, rad(-40)), Tronco = A(rad(-48), 0, 0) + Vector3.new(0, -1.15, 0), PernaD = A(rad(78), 0, 0), PernaE = A(rad(-18), 0, 0) }
	local trilha = { { 0, {} }, { 0.3, agacha }, { 0.52, agacha }, { SOCO - 0.09, ergue }, { SOCO, soca, "seco" }, { QUEBRA + 0.1, soca }, { QUEBRA + 0.7, {} } }
	ctx.posa(function()
		return Corpo.trilha(trilha, ctx.t), C.arco(ctx.t, 0, 0.1, QUEBRA + 0.4, QUEBRA + 0.7)
	end)

	ctx.em(SOCO, function()
		ctx.solta(poeira1, 22)
		ctx.solta(brasa1, 14)
		ctx.treme(0.6, 0.45)
		ctx.pausa(0.05)
	end)
	ctx.em(MORDE, function()
		ctx.solta(poeira2, 22)
		ctx.treme(0.9, 0.5)
		ctx.pausa(0.07)
		for _ = 1, ctx.nivelar(9) do
			local d = Vector3.new(s:NextNumber(-1, 1), 0, s:NextNumber(-1, 1)).Unit
			ctx.destroco("Rocha", Kit.rgb(92, 84, 82), alvo + d * 5 * e + Vector3.yAxis, d * s:NextNumber(5, 15) + Vector3.yAxis * s:NextNumber(18, 36), s:NextNumber(0.4, 0.9) * e, 1.5)
		end
	end)
	ctx.em(QUEBRA, function()
		ctx.solta(brasa2, 30)
		ctx.solta(poeira2, 24)
		vapor.Enabled = true
		ctx.treme(1.1, 0.6)
		for i = 1, ctx.nivelar(30) do
			local d = Vector3.new(s:NextNumber(-1, 1), 0, s:NextNumber(-1, 1)).Unit
			local quente = i % 5 == 0
			ctx.destroco(if i % 3 == 0 then "Estaca1" else "Lasca", if quente then lava else vidro, alvo + d * s:NextNumber(1, 4) * e + Vector3.yAxis * s:NextNumber(1, 6) * e, d * s:NextNumber(12, 36) + Vector3.yAxis * s:NextNumber(10, 36), s:NextNumber(0.6, 1.7) * e, 1.7, if quente then neon else casca)
		end
	end)
	ctx.em(3.4, function()
		vapor.Enabled = false
	end)

	ctx.quadro(function()
		local t = ctx.t
		local mao = corpo.mao("MaoD")
		for _, l in lascas do
			local x = C.macio(C.janela(t, l.quando, l.quando + 0.22))
			local solta = C.entra(C.janela(t, SOCO, SOCO + 0.18))
			local no = mao * CFrame.new(0, 0, l.desce * 1.7 - 0.25) * A(0, 0, l.a) * CFrame.new(0.52, 0, 0) * A(0, 0, -1.2)
			local lugar = CFrame.new(C.bezier2(l.de, l.de + Vector3.yAxis * 4 * e, no.Position, x)) * no.Rotation * A((1 - x) * 6, (1 - x) * 4, 0)
			l.p.poe(lugar, 1.15 * corpo.escala * math.max(0.01, x) * (1 - solta))
		end
		veia.poe(mao * CFrame.new(0, 0, 1.1) * A(-math.pi / 2, 0, 0), Vector3.new(3.2, 1.9, 3.2) * corpo.escala * math.max(0.01, C.janela(t, 0.35, 0.6)) * (1 - C.janela(t, SOCO, SOCO + 0.1)))

		for _, r in rachas do
			local abre = C.sai(C.janela(t, 0.12, 0.5)) * 0.45 + C.sai(C.janela(t, SOCO, SOCO + 0.1)) * 0.55
			local fecha = 1 - C.janela(t, 3.2, 4.2)
			r.p.poe(r.cf, Vector3.new(6.5 * e * fecha * abre, 2.4, r.comp * math.max(0.02, abre)))
			r.p.parte.Color = esfria(C.janela(t, SOCO, SOCO + 2.4))
		end
		for i, p in pedras do
			local sobe = C.arco(t, 0.12, 0.55, SOCO - 0.08, SOCO) * p.sobe
			p.p.poe(CFrame.new(p.lugar + Vector3.yAxis * (sobe + 0.15 * e)) * A(t * 1.3 + i, i, t), p.tam * math.max(0.01, C.janela(t, 0.05, 0.25) * (1 - C.janela(t, 2.6, 3.2))))
		end

		for _, r in trechos do
			local x = C.sai(C.janela(t, r.quando, r.quando + 0.08))
			r.p.poe(r.cf, Vector3.new(10 * e * x * (1 - C.janela(t, 3.6, 4.6)), 2.4, r.comp * math.max(0.02, x)))
			r.p.parte.Color = esfria(C.janela(t, r.quando + 0.1, r.quando + 2.6))
		end
		for _, x in estacas do
			local sobe = C.mola(C.janela(t, x.quando, x.quando + 0.13)) * (1 - C.entra(C.janela(t, x.some, x.some + 0.7)))
			x.p.poe(CFrame.new(0, -(1 - math.min(1, sobe)) * x.h * 0.5, 0) * x.cf * CFrame.fromAxisAngle(x.cf:VectorToObjectSpace(rumo.LookVector), x.pende * x.deita), Vector3.new(1.2, 1, 1.2) * x.h * math.max(0.01, sobe))
		end

		-- presas: aparecem afastadas, fecham juntas, esquentam por dentro e somem quando estilhaçam
		local fecha = C.entra(C.janela(t, MORDE - 0.1, MORDE))
		local quente = C.macio(C.janela(t, MORDE + 0.12, QUEBRA))
		local vivo = t >= MORDE - 0.24 and t < QUEBRA
		for i, x in presas do
			if vivo then
				local sobe = C.sai(C.janela(t, MORDE - 0.24, MORDE - 0.05))
				local treme = quente * 0.05
				local cf = boca * A(0, x.a, 0) * CFrame.new(0, -0.3, -(5.2 - 0.5 * fecha) * e) * A(rad(-22) + rad(50) * fecha + s:NextNumber(-treme, treme), s:NextNumber(-treme, treme), 0)
				x.p.poe(cf, Vector3.new(0.95, 1, 0.95) * x.h * math.max(0.01, sobe))
				x.p.parte.Color = vidro:Lerp(lava, quente * 0.5)
				x.dentro.poe(cf * CFrame.new(0, 0.15, 0), Vector3.new(0.95, 0.97, 0.95) * x.h * (0.9 + 0.13 * quente) * math.max(0.01, sobe))
				x.dentro.some(1 - quente * 0.55)
			else
				x.p.poe(boca * CFrame.new(0, -400, 0))
				x.dentro.poe(boca * CFrame.new(0, -400, 0))
			end
		end
		local clarao = C.janela(t, QUEBRA, QUEBRA + 0.16)
		bola.some(if t < MORDE + 0.1 or clarao >= 1 then 1 else 0.05 + clarao * 0.9)
		bola.poe(CFrame.new(alvo + Vector3.yAxis * 3 * e), (1 + 2 * quente + 9 * C.sai(clarao)) * e)
		if luz then
			luz.Brightness = 5 * quente * (1 - C.janela(t, QUEBRA + 0.1, QUEBRA + 0.9))
		end

		for i, o in ondas do
			local ini = ({ SOCO, QUEBRA, QUEBRA })[i]
			local x = C.janela(t, ini, ini + (if i == 3 then 0.3 else 0.5))
			local meio = if i == 1 then rumo * CFrame.new(0, 0.05, -1.6 * e) else boca * CFrame.new(0, if i == 3 then 0.4 else 0.05, 0)
			o.some(if x <= 0 or x >= 1 then 1 else if i == 3 then x ^ 3 else 0.35 + 0.65 * x)
			if x > 0 and x < 1 then
				local r = ({ 9, 15, 19 })[i] * e * C.sai(x)
				o.poe(meio * A(0, i, 0), Vector3.new(r, (if i == 3 then r * 0.6 else 6 * e * (1 - x)), r))
			end
		end
		local cam = workspace.CurrentCamera
		for i, p in estouro do
			local x = t - QUEBRA
			local meu = x >= (i - 1) * 0.05 and x < i * 0.05 + (if i == 3 then 0.04 else 0)
			p.some(if meu then 0 else 1)
			if meu and cam then
				p.poe(CFrame.lookAt(alvo + Vector3.yAxis * 3.4 * e, cam.CFrame.Position) * CFrame.new(0, 0, -3 * e), (7.5 + i * 1.6) * e)
			end
		end
	end)
end
