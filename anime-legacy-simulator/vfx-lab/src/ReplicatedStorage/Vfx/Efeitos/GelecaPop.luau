--!strict
-- Geleca Pop — aura simples e colorida (estilo brainrot). Nível 2.
-- Ideia: brinquedos de doceria pulam no ritmo de uma música. A graça vem do AMASSA-E-ESTICA, não de brilho: nada aqui usa Neon.
-- Técnicas: malhas próprias, ritmo por função seno, atraso ao andar, rastro que só liga em movimento.

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local C = Kit.Curvas
local BATIDA = 0.48 -- segundos por batida (125 BPM)

return function(ctx: Kit.Ctx)
	local cores, e = ctx.p.Cores :: { Color3 }, ctx.e
	local BRANCO, PRETO = Kit.rgb(255, 255, 255), Kit.rgb(30, 24, 40)

	-- chão: duas poças de borda ondulada
	local poca, poca2 = ctx.peca("Flor", cores[1]), ctx.peca("Flor", cores[1]:Lerp(BRANCO, 0.45))

	-- atrás: arco-íris com os pés em nuvens
	local arcos = {}
	for i = 1, 5 do
		arcos[i] = ctx.peca("Arco", cores[({ 1, 2, 3, 4, 5 })[i]])
	end
	local nuvens = {}
	for i = 1, 6 do
		nuvens[i] = ctx.peca("Ball", BRANCO)
	end

	-- em volta: cinco brinquedos
	type Brinquedo = { pecas: { Kit.Peca }, tam: number, lugar: Vector3, a: Attachment, b: Attachment, rastro: Trail, batia: number }
	local brinquedos: { Brinquedo } = {}
	local formas = { "EstrelaFofa", "Coracao", "Rosquinha", "RaioFofo", "Geleca" }
	local pinta = { cores[2], cores[1], Kit.rgb(232, 178, 112), cores[4], cores[3] }
	for i, forma in formas do
		local pecas = { ctx.peca(forma, pinta[i]) }
		if forma == "Rosquinha" then
			table.insert(pecas, ctx.peca("Cobertura", cores[5]))
		elseif forma == "Geleca" then -- a geleca tem cara
			for _ = 1, 2 do
				table.insert(pecas, ctx.peca("Ball", BRANCO))
				table.insert(pecas, ctx.peca("Ball", PRETO))
			end
		end
		local a, b = ctx.ponto(ctx.frente), ctx.ponto(ctx.frente)
		brinquedos[i] = { pecas = pecas, tam = ({ 1.05, 0.95, 1.05, 1.1, 1 })[i], lugar = ctx.frente.Position, a = a, b = b, batia = 0,
			rastro = ctx.rastro(a, b, { Color = Kit.cs(pinta[i]), Transparency = Kit.ns(0.15, 1), WidthScale = Kit.ns(1, 0.1), Lifetime = 0.35, LightEmission = 0, FaceCamera = true, Enabled = false }) }
	end

	local confete = ctx.emissor(ctx.ponto(ctx.frente), "Estrela", { Rate = 0, Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(7, 12), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -34, 0),
		Size = Kit.ns({ 0, 0.95 * e }, { 0.7, 0.8 * e }, { 1, 0 }), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200), Color = Kit.cs(cores[2]), LightEmission = 0.25 })
	local ondeConfete = confete.Parent :: Attachment

	local gira, andando = 0, 0
	ctx.quadro(function(dt)
		local base, n = ctx.base(), ctx.nivel
		local abre = if ctx.saindo then n else C.mola(n)
		local v = ctx.corpo.raiz.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		andando += (math.min(1, v.Magnitude / 14) - andando) * C.segue(6, dt)
		gira += dt * (0.9 + andando * 0.6)
		local batida = ctx.t / BATIDA
		local fase = batida % 1
		local tum = (1 - fase) ^ 3 -- forte na batida e some

		poca.poe(base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, gira * 0.5, 0), Vector3.new(3.5 + tum * 0.35, 1.4, 3.5 + tum * 0.35) * e * abre)
		poca2.poe(base * CFrame.new(0, 0.09, 0) * CFrame.Angles(0, -gira * 0.7, 0), Vector3.new(2.4 - tum * 0.25, 1.5, 2.4 - tum * 0.25) * e * abre)

		for i, arco in arcos do -- cada faixa cresce um pouquinho depois da outra e treme na batida
			local x = if ctx.saindo then n else C.mola(C.janela(n, (i - 1) * 0.1, 0.55 + (i - 1) * 0.1))
			local r = (4.7 - (i - 1) * 0.44) * e
			arco.poe(base * CFrame.new(0, 0.9 * e, 1.9 * e), Vector3.new(r * (1 + tum * 0.02), r * x * (1 + tum * 0.05), 3.6 * e * math.max(0.05, x)))
		end
		for i, nuvem in nuvens do
			local lado = if i <= 3 then 1 else -1
			local k = (i - 1) % 3
			local tam = ({ 1.9, 1.5, 1.35 })[k + 1] * e * abre
			nuvem.poe(base * CFrame.new(lado * (3.85 + ({ 0, 0.95, -0.85 })[k + 1]) * e, (0.85 + ({ 0.15, -0.1, -0.15 })[k + 1]) * e, (1.9 + k * 0.12) * e),
				Vector3.new(tam * (1 + tum * 0.1), tam * (0.86 - tum * 0.08), tam))
		end

		for i, b in brinquedos do
			local minha = (batida + i * 0.4) % 2 / 2 -- cada um cai numa batida diferente
			local pulo = math.sin(minha * math.pi)
			local amassa = (1 - C.janela(pulo, 0, 0.28)) * 0.32 - (pulo ^ 2) * 0.1 -- achata no chão, estica no ar
			local a = gira + i / 5 * 2 * math.pi
			local alvo = base * Vector3.new(math.cos(a) * 3.7 * e, (0.75 + pulo * 2.7) * e, math.sin(a) * 3.7 * e)
			if ctx.t < 0.1 then
				b.lugar = alvo
			end
			local antes = b.lugar
			b.lugar = Vector3.new(0, alvo.Y, 0) + (b.lugar * Vector3.new(1, 0, 1)):Lerp(alvo * Vector3.new(1, 0, 1), C.segue(16 - i * 1.6, dt)) -- atrasa no andar, nunca no pulo
			if minha < b.batia and n >= 1 then -- encostou no chão agora
				ondeConfete.WorldPosition = b.lugar - Vector3.yAxis * 0.4 * e
				confete.Color = Kit.cs(pinta[i])
				ctx.solta(confete, 5)
			end
			b.batia = minha
			local cf = CFrame.lookAt(b.lugar, base.Position + Vector3.yAxis * (b.lugar.Y - base.Y)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.sin(ctx.t * 2 + i) * 0.5, math.sin(minha * 2 * math.pi) * 0.25)
			local tam = b.tam * e * abre
			local forma = Vector3.new(1 + amassa * 0.6, 1 - amassa, 1 + amassa * 0.6) * tam
			if i == 3 then -- a rosquinha fica de pé, virada para fora
				cf *= CFrame.Angles(-math.pi / 2 + 0.3, 0, 0)
				forma = Vector3.new(1 + amassa * 0.5, 1, 1 - amassa) * tam
			end
			b.pecas[1].poe(cf, forma)
			if i == 3 then
				b.pecas[2].poe(cf, forma * 1.01)
			elseif i == 5 then
				local p1 = cf:PointToObjectSpace((workspace.CurrentCamera :: Camera).CFrame.Position)
				local olha = Vector3.new(math.clamp(p1.X * 0.02, -0.07, 0.07), math.clamp(p1.Y * 0.02, -0.07, 0.07), 0) -- a pupila acompanha a câmera
				for k, lado in { -1, 1 } do
					local olho = Vector3.new(lado * 0.27 * forma.X, 0.12 * forma.Y, -0.66 * forma.Z)
					b.pecas[k * 2].poe(cf * CFrame.new(olho), 0.42 * tam)
					b.pecas[k * 2 + 1].poe(cf * CFrame.new(olho + (olha + Vector3.new(0, 0, -0.13)) * tam), 0.24 * tam)
				end
			end
			local corre = andando > 0.35 and n >= 1
			if b.rastro.Enabled ~= corre then
				b.rastro.Enabled = corre
			end
			if corre then
				local rumo = (b.lugar - antes)
				local lado = if rumo.Magnitude > 1e-3 then rumo.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
				lado = if lado.Magnitude > 0.1 then lado.Unit else Vector3.xAxis
				b.a.WorldPosition, b.b.WorldPosition = b.lugar + lado * 0.42 * e, b.lugar - lado * 0.42 * e
			end
		end
	end)
end
