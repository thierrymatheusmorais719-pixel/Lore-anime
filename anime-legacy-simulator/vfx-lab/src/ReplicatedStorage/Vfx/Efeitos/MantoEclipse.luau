--!strict
-- Manto do Eclipse — aura rara (inspirada na SENSAÇÃO das auras de RNG: grande, calma e cara). Nível 4.
-- Ideia: um eclipse nas costas, instrumentos de navegar em volta e uma capa cujos pontos de costura são estrelas.
-- Técnicas: capa simulada (Verlet: 25 pontos presos por distância), feixes entre pontos, malhas de aro, evento raro a cada 9 s.

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local C = Kit.Curvas
local COLUNAS, LINHAS = 5, 6

return function(ctx: Kit.Ctx)
	local metal, estrela, escuro, coroa = table.unpack(ctx.p.Cores :: { Color3 })
	local e, raiz = ctx.e, ctx.corpo.raiz
	local neon, ferro = { Material = Enum.Material.Neon }, { Material = Enum.Material.Metal }
	local altura = ctx.corpo.altura -- do pé até o meio do corpo

	-- capa: pontos com posição atual e anterior
	local agora, antes = {} :: { Vector3 }, {} :: { Vector3 }
	local function id(c: number, l: number): number
		return (l - 1) * COLUNAS + c
	end
	local function ombro(c: number): Vector3
		local u = (c - 1) / (COLUNAS - 1) * 2 - 1
		return raiz.CFrame * Vector3.new(u * 1.05 * e, (1.0 - math.abs(u) * 0.18) * e, 0.62 * e)
	end
	local function descanso(c: number, l: number): Vector3
		local u = (c - 1) / (COLUNAS - 1) * 2 - 1
		return raiz.CFrame * Vector3.new(u * (1.05 + (l - 1) * 0.3) * e, (1 - (l - 1) * 0.72) * e, (0.62 + (l - 1) * 0.26) * e)
	end
	for l = 1, LINHAS do
		for c = 1, COLUNAS do
			agora[id(c, l)] = descanso(c, l)
			antes[id(c, l)] = agora[id(c, l)]
		end
	end
	local nos, estrelas = {} :: { Attachment }, {} :: { Kit.Peca }
	for i = 1, COLUNAS * LINHAS do
		nos[i] = ctx.ponto(CFrame.new(agora[i]))
		estrelas[i] = ctx.peca("Ball", estrela, neon)
	end
	local ligas = {} :: { { a: number, b: number, d: number } } -- costuras (distância fixa)
	local tecido, linhas = {} :: { Beam }, {} :: { Beam }
	for l = 1, LINHAS do
		for c = 1, COLUNAS do
			local i = id(c, l)
			if l < LINHAS then
				local j = id(c, l + 1)
				table.insert(ligas, { a = i, b = j, d = (agora[i] - agora[j]).Magnitude })
				local larg = function(k: number): number
					return (0.62 + (k - 1) * 0.2) * e
				end
				table.insert(tecido, ctx.feixe(nos[i], nos[j], { Color = Kit.cs(escuro, escuro:Lerp(metal, 0.12)), LightEmission = 0, Segments = 1, ZOffset = -0.15, Width0 = larg(l), Width1 = larg(l + 1),
					Transparency = Kit.ns(0.12 + (l - 1) * 0.1, 0.12 + l * 0.1) }))
			end
			if c < COLUNAS then
				table.insert(ligas, { a = i, b = id(c + 1, l), d = (agora[i] - agora[id(c + 1, l)]).Magnitude })
			end
			-- nem todas as estrelas se ligam: é isso que faz parecer constelação e não grade
			local desenha = { { c < COLUNAS and (c + l) % 2 == 0, 1, 0 }, { l < LINHAS and (c * 2 + l) % 3 ~= 0, 0, 1 }, { c < COLUNAS and l < LINHAS and (c + l * 2) % 4 == 0, 1, 1 } }
			for _, d in desenha do
				if d[1] and not (ctx.q.Nome == "Baixa" and #linhas % 2 == 1) then
					table.insert(linhas, ctx.feixe(nos[i], nos[id(c + (d[2] :: number), l + (d[3] :: number))], { Color = Kit.cs(estrela), LightEmission = 0.9, Segments = 1, Width0 = 0.05 * e, Width1 = 0.05 * e, ZOffset = 0.2, Transparency = Kit.ns(1) }))
				end
			end
		end
	end

	-- eclipse
	local disco, borda = ctx.peca("Ball", Kit.rgb(6, 5, 12), { Material = Enum.Material.SmoothPlastic }), ctx.peca("AroFino", coroa, neon)
	local fatia = ctx.peca("Corte3", coroa, neon)
	local centro = ctx.ponto(ctx.frente)
	local raios = {}
	for i = 1, 26 do
		local a = i / 26 * 2 * math.pi
		local p = ctx.ponto(ctx.frente)
		raios[i] = { p = p, a = a, comp = 0.35 + 0.65 * math.abs(math.sin(i * 2.4)), f = ctx.feixe(centro, p, { Color = Kit.cs(coroa), LightEmission = 1, Segments = 2, ZOffset = -0.4, Width0 = 0.36 * e, Width1 = 0, Transparency = Kit.ns(1) }) }
	end
	-- o brilho macio em volta: três partículas paradas, sempre presentes, em vez de um monte passando
	ctx.emissor(centro, "Brilho", { Rate = 3, Lifetime = NumberRange.new(1), Speed = NumberRange.new(0), Size = Kit.ns(8.5 * e), Transparency = Kit.ns({ 0, 1 }, { 0.5, 0.72 }, { 1, 1 }), Color = Kit.cs(coroa), LightEmission = 1, LockedToPart = true, ZOffset = -1.2, Enabled = true })
	ctx.luz(centro, coroa, 1.2, 12 * e)

	-- instrumentos: três aros marcados, cada um com o seu planeta
	local aros = {}
	for i = 1, 3 do
		aros[i] = { aro = ctx.peca("AroMarcado", metal, ferro), bola = ctx.peca("Ball", if i == 2 then coroa else metal, if i == 2 then neon else ferro), r = (2.9 + i * 0.62) * e,
			x = ({ 0.35, -0.55, 1.15 })[i], z = ({ 0.5, -0.3, 0.12 })[i], vel = ({ 0.5, -0.36, 0.24 })[i], giro = i * 2.1 }
	end
	local chao1, chao2 = ctx.peca("AroFino", coroa, { Material = Enum.Material.Neon, Transparencia = 0.25 }), ctx.peca("AroMarcado", metal, ferro)

	local nevoa = ctx.emissor(ctx.ponto(ctx.frente), "Fumaca", { Rate = 5, Lifetime = NumberRange.new(2.2, 3.4), Speed = NumberRange.new(0.4, 1.2), SpreadAngle = Vector2.new(180, 180), Size = Kit.ns({ 0, 1.6 * e }, { 1, 4.4 * e }),
		Transparency = Kit.ns({ 0, 1 }, { 0.3, 0.72 }, { 1, 1 }), Color = Kit.cs(escuro:Lerp(coroa, 0.25), escuro), LightEmission = 0.15, RotSpeed = NumberRange.new(-16, 16), Rotation = NumberRange.new(0, 360), ZOffset = -2.5, Enabled = true })
	local poeira = ctx.emissor(raiz, "Estrela", { Rate = 7, Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(0.3, 1), Size = Kit.ns({ 0, 0 }, { 0.2, 0.34 * e }, { 0.7, 0.2 * e }, { 1, 0 }),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.7, 0), Color = Kit.cs(estrela), LightEmission = 1, Enabled = true })
	ctx.escopo:guarda(poeira) -- este mora no corpo, fora da pasta do efeito

	local vento, giro, sobra = Vector3.zero, 0, 0
	ctx.quadro(function(dt)
		local base, n = ctx.base(), ctx.nivel
		local vel = raiz.AssemblyLinearVelocity
		vento = vento:Lerp(vel, C.segue(4, dt))
		-- a cada 9 s os três aros se alinham e a coroa se abre: a recompensa de quem fica olhando
		local ciclo = ctx.t % 9
		local alinha = C.arco(ciclo, 6.2, 7.2, 7.9, 8.8)
		giro += dt * (1 + alinha * 2.2)

		-- capa (passo fixo: o tecido se comporta igual em 30 ou 144 FPS)
		sobra = math.min(sobra + dt, 0.07)
		while sobra >= 1 / 60 do
			sobra -= 1 / 60
			for i = COLUNAS + 1, COLUNAS * LINHAS do
				local p = agora[i]
				local s = C.ruido(ctx.t * 0.7 + p.Y * 0.2, i % COLUNAS)
				local sopro = -base.LookVector * (5 + 4 * s) + base.RightVector * s * 5 - vento * 0.9
				agora[i] = p + (p - antes[i]) * 0.94 + (Vector3.yAxis * -17 + sopro) * (1 / 3600) * e
				antes[i] = p
			end
			for c = 1, COLUNAS do
				agora[c] = ombro(c)
				antes[c] = agora[c]
			end
			for _ = 1, 3 do
				for _, k in ligas do
					local d = agora[k.b] - agora[k.a]
					local m = d.Magnitude
					if m > 1e-4 then
						local corrige = d * ((m - k.d) / m)
						if k.a <= COLUNAS then -- a gola não cede
							agora[k.b] -= corrige
						else
							agora[k.a] += corrige * 0.5
							agora[k.b] -= corrige * 0.5
						end
					end
				end
			end
			for i = COLUNAS + 1, COLUNAS * LINHAS do -- não entra no corpo nem no chão
				local q = raiz.CFrame:PointToObjectSpace(agora[i])
				if q.Z < 0.6 * e then
					agora[i] = raiz.CFrame * Vector3.new(q.X, q.Y, 0.6 * e)
				end
				if agora[i].Y < base.Y + 0.15 then
					agora[i] = Vector3.new(agora[i].X, base.Y + 0.15, agora[i].Z)
				end
			end
		end
		for i, no in nos do
			no.WorldPosition = agora[i]
			local pisca = 0.75 + 0.25 * math.sin(ctx.t * (1.3 + i % 4 * 0.5) + i * 1.7)
			estrelas[i].poe(CFrame.new(agora[i]), (if i % 4 == 0 then 0.24 else 0.13) * e * pisca * C.janela(n, (i // COLUNAS) * 0.12, 0.4 + (i // COLUNAS) * 0.12))
		end
		if n < 1 or ctx.t < 1.5 then -- transparência de feixe só muda enquanto aparece ou some
			for i, f in tecido do
				local l = (i - 1) // COLUNAS
				f.Transparency = Kit.ns(1 - (0.9 - l * 0.1) * n, 1 - (0.9 - (l + 1) * 0.1) * n)
			end
			for _, f in linhas do
				f.Transparency = Kit.ns(1 - 0.75 * n)
			end
		end

		-- eclipse
		local face = base * CFrame.new(0, altura + 3.9 * e, 2.3 * e)
		local r = 1.65 * e * C.mola(n)
		disco.poe(face, Vector3.new(2, 2, 0.12) * r)
		borda.poe(face * CFrame.Angles(math.pi / 2, 0, 0), r * 1.03)
		fatia.poe(face * CFrame.Angles(0, 0, giro * 0.12) * CFrame.Angles(math.pi / 2, 0, 0), Vector3.new(1.16, 1.1, 1.16) * r)
		centro.WorldPosition = face * Vector3.new(0, 0, 0.1)
		for i, x in raios do
			local comp = r * (1.25 + x.comp * (0.8 + 0.25 * math.sin(ctx.t * 1.7 + i * 2.2)) * (1 + alinha * 0.9))
			x.p.WorldPosition = face * Vector3.new(math.cos(x.a + giro * 0.06) * comp, math.sin(x.a + giro * 0.06) * comp, 0.1)
			if n < 1 or i % 3 == math.floor(ctx.t * 20) % 3 then -- em rodízio: 9 mudanças por quadro em vez de 26
				local beira = math.clamp(r / math.max(0.01, comp), 0.1, 0.9) -- o raio só aparece da beira do disco para fora
				x.f.Transparency = Kit.ns({ 0, 1 }, { beira - 0.03, 1 }, { beira, 1 - 0.85 * n }, { 1, 1 })
			end
		end

		-- aros: pendem para trás quando corre
		local pende = base:VectorToObjectSpace(vento) * 0.018
		local meio = base * CFrame.new(0, altura + 0.1 * e, 0) * CFrame.Angles(math.clamp(pende.Z, -0.4, 0.4), 0, math.clamp(-pende.X, -0.4, 0.4))
		for i, x in aros do
			local plano = CFrame.Angles(x.x * (1 - alinha), giro * x.vel, x.z * (1 - alinha))
			local cf = meio * plano
			local abre = C.mola(C.janela(n, i * 0.12, 0.5 + i * 0.16))
			x.aro.poe(cf, Vector3.new(1, 1.6, 1) * x.r * math.max(0.02, abre))
			local a = giro * x.vel * 2.4 + x.giro
			x.bola.poe(cf * CFrame.new(math.cos(a) * x.r * abre, 0, math.sin(a) * x.r * abre), (if i == 2 then 0.34 else 0.5) * e * abre)
		end
		chao1.poe(base * CFrame.new(0, 0.08, 0), (3.3 + 0.5 * alinha) * e * C.mola(n))
		chao2.poe(base * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, -giro * 0.2, 0), 2.9 * e * C.mola(n))
		;(nevoa.Parent :: Attachment).WorldPosition = base * Vector3.new(0, altura, 1.6 * e)
	end)
end
