--!strict
-- Seis Lâminas do Abismo — feita pelo MÉTODO (docs/METODO.md) a partir de um pedido de uma linha:
--   "aura vermelha de demônio com seis espadas flutuando e raio preto".
-- Interpretar: ameaça contida · Decompor: 6 espadas em leque + chifres (silhueta), raio preto (energia), chão rasgado (base), fumaça e brasa (ar)
-- Técnicas: raio preto = feixe preto com LightEmission 0 por cima de um feixe vermelho mais largo (preto não existe em mistura aditiva).

local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local C = Kit.Curvas
local A = CFrame.Angles
local rad = math.rad

return function(ctx: Kit.Ctx)
	local sangue, brasa, preto = table.unpack(ctx.p.Cores :: { Color3 })
	local e, corpo = ctx.e, ctx.corpo
	local neon, aco = { Material = Enum.Material.Neon }, { Material = Enum.Material.Metal, Reflexo = 0.05 }

	local espadas = {}
	for i = 1, 6 do
		local lado = if i <= 3 then -1 else 1
		local k = (i - 1) % 3 -- 0 perto da cabeça, 2 embaixo
		espadas[i] = { lamina = ctx.peca("LaminaTorta", preto:Lerp(sangue, 0.18), aco), fio = ctx.peca("LaminaTorta", brasa, neon), cabo = ctx.peca("Punho", preto, aco), lado = lado, k = k, ang = rad(26 + k * 39), comp = (4.6 - k * 0.45) * e, cf = ctx.frente, ponta = ctx.frente.Position }
	end
	local chifres = { ctx.peca("Chifre", preto, aco), ctx.peca("Chifre", preto, aco), ctx.peca("Chifre", brasa, neon), ctx.peca("Chifre", brasa, neon) }
	local chao = {}
	for i = 1, 6 do
		chao[i] = ctx.peca("Corte" .. (if i <= 3 then 4 else 5), if i <= 3 then preto else sangue, if i <= 3 then {} else neon)
	end

	-- línguas: sobem em volta do pé uma depois da outra, vermelhas por fora e pretas por dentro
	local linguas = {}
	for i = 1, 12 do
		linguas[i] = { fora = ctx.peca("Lingua", sangue, neon), dentro = ctx.peca("Lingua", preto), a = i / 12 * 2 * math.pi, fase = (i * 0.618) % 1, alto = (1.7 + (i * 0.37) % 1 * 1.5) * e }
	end

	-- raios: { borda vermelha, miolo preto } numa passada só, porque os dois feixes dividem os mesmos pontos
	local raios = {}
	for i = 1, 4 do
		raios[i] = { r = ctx.raio(sangue, 0.24 * e, { Nucleo = preto, Emissao = 0, Torto = 0.1, Troca = 0.055, Galhos = if i <= 2 then 1 else 0, Trechos = 10 }), de = 1, ate = 2, ini = 0, fim = 0, chao = i > 2, onde = Vector3.zero }
	end

	local pe = ctx.ponto(ctx.frente)
	local fumaca = ctx.emissor(pe, "Fumaca", { Rate = 16, Lifetime = NumberRange.new(1.1, 1.8), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(62, 62), Size = Kit.ns({ 0, 1.2 * e }, { 1, 3.4 * e }), Transparency = Kit.ns({ 0, 1 }, { 0.25, 0 }, { 1, 1 }),
		Color = Kit.cs(preto:Lerp(sangue, 0.55), preto), LightEmission = 0, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), ZOffset = -1.5, Enabled = true })
	local fagulha = ctx.emissor(pe, "Brilho", { Rate = 12, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(48, 48), Acceleration = Vector3.new(0, 3, 0), Drag = 0.8, Size = Kit.ns({ 0, 0.3 * e }, { 1, 0 }), Color = Kit.cs(brasa, sangue), LightEmission = 0.9, Enabled = true })
	ctx.luz(pe, sangue, 1.6, 13 * e)
	ctx.escopo:guarda(fumaca)
	ctx.escopo:guarda(fagulha)

	local giro, inclina = 0, 0
	ctx.quadro(function(dt)
		local base, n = ctx.base(), ctx.nivel
		giro += dt
		local vel = corpo.raiz.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		inclina += (math.min(1, vel.Magnitude / 16) - inclina) * C.segue(5, dt)
		pe.WorldPosition = base * Vector3.new(0, 0.3, 0)

		local costas = base * CFrame.new(0, corpo.altura + 0.7 * e, 1.5 * e)
		for i, x in espadas do
			local abre = if ctx.saindo then n else C.mola(C.janela(n, x.k * 0.15, 0.6 + x.k * 0.18))
			local flutua = math.sin(giro * 1.6 + i * 1.1) * 0.14 * e
			-- parado: leque com a ponta para fora; correndo: todas deitam para trás como asas fechadas
			local ang = x.ang * (0.35 + 0.65 * abre) + math.sin(giro * 0.9 + i) * 0.04
			local alvo = costas * A(rad(-48) * inclina, 0, 0) * A(0, 0, -x.lado * ang) * CFrame.new(0, (1.7 + 0.25 * x.k) * e * abre + flutua, x.k * 0.22 * e) * A(math.pi / 2, 0, 0) * A(0, 0, if x.lado < 0 then math.pi else 0)
			x.cf = if ctx.t < 0.05 then alvo else x.cf:Lerp(alvo, C.segue(18 - x.k * 3, dt))
			local tam = Vector3.new(1.75, 1.6, 1) * x.comp * math.max(0.02, abre)
			x.lamina.poe(x.cf, tam)
			x.fio.poe(x.cf * CFrame.new(0.05 * x.comp, 0, -0.03 * x.comp), tam * Vector3.new(0.85, 0.5, 1))
			x.cabo.poe(x.cf, x.comp * math.max(0.02, abre))
			x.ponta = x.cf * Vector3.new(0, 0, -x.comp * 0.93)
		end

		local cabeca = corpo.parte("Cabeca")
		local topo = cabeca.CFrame * CFrame.new(0, cabeca.Size.Y * 0.42, -cabeca.Size.Z * 0.1)
		for i, h in chifres do
			local lado = if i % 2 == 1 then 1 else -1
			local cf = topo * CFrame.new(lado * cabeca.Size.Y * 0.42, 0, 0) * A(0, if lado < 0 then math.pi else 0, 0)
			local tam = 1.35 * corpo.escala * math.max(0.02, C.mola(n))
			if i <= 2 then
				h.poe(cf, tam)
			else -- brasa só na ponta do chifre: a mesma forma, mais fina e um pouco mais comprida
				h.poe(cf * CFrame.new(0.004, 0.02, 0), Vector3.new(1.02, 1.04, 1.02) * tam)
				h.some(0.35 + 0.35 * math.sin(giro * 3) * 0.5)
				h.poe(cf * CFrame.new(0.32 * tam, 0.62 * tam, 0), Vector3.new(0.3, 0.42, 0.3) * tam)
			end
		end

		for i, c in chao do
			local k = (i - 1) % 3
			local sentido = if i <= 3 then 1 else -1
			c.poe(base * CFrame.new(0, 0.06 + (if i > 3 then 0.03 else 0), 0) * A(0, giro * 0.5 * sentido + k * 2 * math.pi / 3, 0), Vector3.new(1, 0.9, 1) * (if i <= 3 then 3.7 else 3.2) * e * math.max(0.02, C.mola(n)))
		end

		for _, l in linguas do
			local x = (giro * 0.95 + l.fase) % 1
			local tam = C.sai(math.min(1, x * 2.2)) * (1 - C.entra(x)) * n
			local cf = base * A(0, l.a + giro * 0.25, 0) * CFrame.new(0, -0.05 + C.entra(x) * 1.6 * e, -(2.5 + 0.5 * x) * e) * A(0, math.pi / 2 + 0.6, 0) * A(0, 0, math.sin(giro * 5 + l.a * 3) * 0.12)
			local gordo = 1.25 * (1 - x * 0.75)
			l.fora.poe(cf, Vector3.new(gordo, 1, gordo) * l.alto * math.max(0.01, tam))
			l.dentro.poe(cf * CFrame.new(0, -0.02, 0), Vector3.new(gordo * 0.62, 0.72, gordo * 1.25) * l.alto * math.max(0.01, tam))
		end

		-- raio preto: salta de espada para espada (ou para o chão), dura pouco e descansa. O vazio entre eles é o que dá medo
		for i, x in raios do
			if ctx.t > x.fim then
				x.ini = ctx.t + ctx.sorte:NextNumber(0.1, 0.7)
				x.fim = x.ini + ctx.sorte:NextNumber(0.14, 0.32)
				x.de = ctx.sorte:NextInteger(1, 6)
				x.ate = x.de % 6 + 1
				local a = ctx.sorte:NextNumber(0, 6.28)
				x.onde = Vector3.new(math.cos(a) * 3.4 * e, 0.1, math.sin(a) * 3.4 * e)
			end
			local aceso = ctx.t >= x.ini and n > 0.9
			x.r.poe(espadas[x.de].ponta, if x.chao then base * x.onde else espadas[x.ate].cf * Vector3.new(0, 0, -espadas[x.ate].comp * 0.5), if aceso then 1 else 0)
		end
	end)
end
