--!strict
-- Kit (ModuleScript) — ReplicatedStorage > Vfx > Kit. Só no CLIENTE.
-- O `ctx` que cada efeito recebe: as ferramentas de montar (peça, emissor, feixe, rastro, raio, luz) já ligadas à limpeza,
-- à qualidade e ao relógio do próprio efeito. O tempo do efeito (`ctx.t`) respeita Velocidade, câmera lenta e pausa de impacto.

local Escopo = require(script.Parent:WaitForChild("Escopo"))
local Relogio = require(script.Parent:WaitForChild("Relogio"))
local Qualidade = require(script.Parent:WaitForChild("Qualidade"))
local Texturas = require(script.Parent:WaitForChild("Texturas"))
local Malhas = require(script.Parent:WaitForChild("Malhas"))
local Curvas = require(script.Parent:WaitForChild("Curvas"))
local Corpo = require(script.Parent:WaitForChild("Corpo"))
local Camera = require(script.Parent:WaitForChild("Camera"))

local Kit = {}

export type Peca = {
	parte: BasePart,
	poe: (lugar: CFrame, escala: (number | Vector3)?) -> (), -- move (e muda o tamanho, se vier)
	some: (transparencia: number) -> (),
}
export type Raio = { poe: (de: Vector3, ate: Vector3, forca: number) -> () }
export type Parametros = { [string]: any }
export type Ctx = {
	corpo: Corpo.Corpo, meu: boolean, p: Parametros, q: Qualidade.Nivel, escopo: Escopo.Escopo, pasta: Folder, chao: Vector3, frente: CFrame, alvo: Vector3?,
	t: number, nivel: number, e: number, saindo: boolean, parado: number, emissores: { ParticleEmitter }, luzes: number, passos: { (dt: number) -> () }, marcas: { { quando: number, faz: () -> () } },
	base: () -> CFrame, quadro: (passo: (dt: number) -> ()) -> (), em: (quando: number, faz: () -> ()) -> (), pausa: (segundos: number) -> (),
	peca: (forma: string, cor: Color3, opcoes: { [string]: any }?) -> Peca, ponto: (lugar: CFrame) -> Attachment,
	emissor: (dono: Instance, textura: string, props: { [string]: any }) -> ParticleEmitter, solta: (e: ParticleEmitter, quantos: number) -> (),
	feixe: (a: Attachment, b: Attachment, props: { [string]: any }) -> Beam, rastro: (a: Attachment, b: Attachment, props: { [string]: any }) -> Trail,
	raio: (cor: Color3, largura: number, opcoes: { [string]: any }?) -> Raio, luz: (dono: Instance, cor: Color3, brilho: number, alcance: number) -> PointLight?,
	destroco: (forma: string, cor: Color3, lugar: Vector3, rumo: Vector3, tamanho: number, vida: number, opcoes: { [string]: any }?) -> (), nivelar: (n: number) -> number,
	posa: (atual: () -> (Corpo.Pose?, number)) -> (), treme: (forca: number, dura: number) -> (), solo: (lugar: Vector3) -> Vector3, sorte: Random, avisa: (nome: string, dado: any?) -> (),
}

-- atalhos para as sequências, para o código dos efeitos caber na tela
function Kit.ns(...: any): NumberSequence -- ns(1) constante · ns(0, 1) reta · ns({0, 0}, {0.2, 1}, {1, 0}) pontos
	local a = { ... }
	if type(a[1]) == "number" then
		return NumberSequence.new(a[1], a[2] or a[1])
	end
	local k = {}
	for _, v in a do
		table.insert(k, NumberSequenceKeypoint.new(v[1], v[2], v[3] or 0))
	end
	return NumberSequence.new(k)
end
function Kit.cs(...: Color3): ColorSequence -- cores espalhadas por igual
	local a = { ... }
	if #a == 1 then
		return ColorSequence.new(a[1])
	end
	local k = {}
	for i, c in a do
		table.insert(k, ColorSequenceKeypoint.new((i - 1) / (#a - 1), c))
	end
	return ColorSequence.new(k)
end
function Kit.rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local procura = RaycastParams.new()
procura.FilterType = Enum.RaycastFilterType.Exclude

function Kit.novo(corpo: Corpo.Corpo, p: Parametros, meu: boolean, raizPasta: Instance): Ctx
	local escopo = Escopo.novo()
	local pasta = Instance.new("Folder")
	pasta.Name = "Efeito"
	pasta.Parent = raizPasta
	escopo:guarda(pasta)

	-- uma única peça invisível carrega todos os pontos (Attachment) do efeito
	local carro = Instance.new("Part")
	carro.Name, carro.Size, carro.Transparency = "Pontos", Vector3.one * 0.1, 1
	carro.Anchored, carro.CanCollide, carro.CanTouch, carro.CanQuery, carro.CastShadow = true, false, false, false, false
	carro.CFrame = corpo.raiz.CFrame
	carro.Parent = pasta

	local e = corpo.escala * (p.Tamanho or 1)
	local ctx = {} :: any
	ctx.corpo, ctx.meu, ctx.p, ctx.q, ctx.escopo, ctx.pasta = corpo, meu, p, Qualidade.nivel(), escopo, pasta
	ctx.t, ctx.nivel, ctx.e, ctx.saindo, ctx.parado, ctx.luzes = 0, 1, e, false, 0, 0
	ctx.emissores, ctx.passos, ctx.marcas = {}, {}, {}
	ctx.sorte = Random.new()
	ctx.avisa = function() end

	function ctx.base(): CFrame -- pé do personagem, em pé e virado para onde ele olha
		local r = corpo.raiz.CFrame
		local o = r.LookVector * Vector3.new(1, 0, 1)
		local lugar = r.Position - Vector3.yAxis * corpo.altura
		return if o.Magnitude > 0.05 then CFrame.lookAt(lugar, lugar + o) else CFrame.new(lugar)
	end
	ctx.frente = ctx.base()
	ctx.chao = ctx.frente.Position

	function ctx.solo(lugar: Vector3): Vector3 -- onde fica o chão embaixo deste ponto (não sobe em personagens nem em efeitos)
		procura.FilterDescendantsInstances = { corpo.modelo, raizPasta, workspace:FindFirstChild("Bonecos") or pasta }
		local achou = workspace:Raycast(lugar + Vector3.yAxis * 6, Vector3.yAxis * -24, procura)
		return if achou then achou.Position else Vector3.new(lugar.X, ctx.chao.Y, lugar.Z)
	end

	function ctx.quadro(passo: (dt: number) -> ())
		table.insert(ctx.passos, passo)
	end
	function ctx.em(quando: number, faz: () -> ())
		table.insert(ctx.marcas, { quando = quando, faz = faz })
	end
	function ctx.pausa(segundos: number)
		ctx.parado = math.max(ctx.parado, segundos)
	end

	function ctx.peca(forma: string, cor: Color3, opcoes: { [string]: any }?): Peca
		local o: { [string]: any } = opcoes or {}
		local parte, molde = Malhas.pega(forma)
		parte.Color, parte.Material = cor, o.Material or Enum.Material.SmoothPlastic
		parte.Transparency, parte.Reflectance = o.Transparencia or 0, o.Reflexo or 0
		parte.CastShadow = o.Sombra == true
		if molde.some then
			parte.Transparency = 1
		end
		parte.CFrame = ctx.frente * CFrame.new(0, -400, 0) -- nasce escondida: quem monta põe no lugar no mesmo quadro
		parte.Parent = pasta
		escopo:guarda(function()
			Malhas.devolve(forma, parte)
		end)
		local centro, tamanho = molde.centro, molde.tamanho
		local ultima: any = nil
		return {
			parte = parte,
			poe = function(lugar: CFrame, escala: (number | Vector3)?)
				if escala then
					local v = if type(escala) == "number" then Vector3.one * escala else escala :: Vector3
					if not ultima or (v - ultima).Magnitude > 0.002 then -- mudar Size custa caro: só quando muda de verdade
						ultima = v
						parte.Size = (tamanho * v):Max(Vector3.one * 0.05)
					end
				end
				Relogio.move(parte, lugar * CFrame.new(centro * (ultima or Vector3.one)))
			end,
			some = function(x: number)
				parte.Transparency = if molde.some then 1 else math.clamp(x, 0, 1)
			end,
		}
	end

	function ctx.ponto(lugar: CFrame): Attachment
		local a = Instance.new("Attachment")
		a.Parent = carro
		a.WorldCFrame = lugar
		return a
	end

	function ctx.emissor(dono: Instance, textura: string, props: { [string]: any }): ParticleEmitter
		local em = Instance.new("ParticleEmitter")
		local imagem, folha = Texturas.pega(textura)
		em.Texture, em.FlipbookLayout = imagem, folha
		if folha ~= Enum.ParticleFlipbookLayout.None then
			em.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		end
		em.Enabled = false
		for nome, valor in props do
			(em :: any)[nome] = valor
		end
		em.Rate *= ctx.q.Particulas * (p.Intensidade or 1)
		em.TimeScale = math.clamp(p.Velocidade or 1, 0, 1)
		em.Parent = dono
		table.insert(ctx.emissores, em)
		return em
	end
	function ctx.solta(em: ParticleEmitter, quantos: number)
		em:Emit(math.max(1, math.round(quantos * ctx.q.Particulas * (p.Intensidade or 1))))
	end

	function ctx.feixe(a: Attachment, b: Attachment, props: { [string]: any }): Beam
		local f = Instance.new("Beam")
		f.Attachment0, f.Attachment1, f.FaceCamera, f.LightInfluence = a, b, true, 0
		for nome, valor in props do
			(f :: any)[nome] = valor
		end
		f.Parent = pasta
		return f
	end
	function ctx.rastro(a: Attachment, b: Attachment, props: { [string]: any }): Trail
		local r = Instance.new("Trail")
		r.Attachment0, r.Attachment1, r.LightInfluence = a, b, 0
		for nome, valor in props do
			(r :: any)[nome] = valor
		end
		r.Parent = pasta
		return r
	end

	-- Raio: uma linha quebrada de feixes que muda de forma algumas vezes por segundo, com galhos na qualidade alta.
	-- opcoes: Trechos (6), Torto (0.16 do comprimento), Troca (0.05 s), Galhos (2), Nucleo (cor do miolo ou nil), Emissao (0..1)
	function ctx.raio(cor: Color3, largura: number, opcoes: { [string]: any }?): Raio
		local o: { [string]: any } = opcoes or {}
		local trechos = o.Trechos or 6
		local galhos = math.min(o.Galhos or 2, ctx.q.Ramos)
		local feixes = {} :: { { f: Beam, larg: number } }
		local function linha(n: number, larg: number): { Attachment }
			local nos = {}
			for i = 0, n do
				nos[i + 1] = ctx.ponto(ctx.frente)
			end
			for i = 1, n do
				local k0, k1 = 1 - (i - 1) / n * 0.6, 1 - i / n * 0.6
				local function um(c: Color3, l: number, z: number)
					local f = ctx.feixe(nos[i], nos[i + 1], { Color = Kit.cs(c), LightEmission = o.Emissao or 1, Segments = 1, ZOffset = z, Enabled = false, Width0 = l * k0, Width1 = l * k1 })
					table.insert(feixes, { f = f, larg = l })
				end
				um(cor, larg, 0)
				if o.Nucleo then
					um(o.Nucleo, larg * 0.4, 0.1)
				end
			end
			return nos
		end
		local tronco = linha(trechos, largura)
		local ramos = {}
		for i = 1, galhos do
			ramos[i] = linha(3, largura * 0.5)
		end
		local proxima, acesa = 0, false
		return { poe = function(de: Vector3, ate: Vector3, forca: number)
			local acende = forca > 0.02
			if acende ~= acesa then
				acesa = acende
				for _, x in feixes do
					x.f.Enabled = acende
				end
			end
			if not acende then
				return
			end
			if ctx.t < proxima then
				return
			end
			proxima = ctx.t + (o.Troca or 0.05)
			local eixo = ate - de
			local torto = eixo.Magnitude * (o.Torto or 0.16)
			for i, no in tronco do
				local u = (i - 1) / trechos
				local solto = math.sin(u * math.pi) -- as duas pontas ficam presas
				no.WorldPosition = de + eixo * u + ctx.sorte:NextUnitVector() * torto * solto
			end
			for _, nos in ramos do
				local sai = tronco[ctx.sorte:NextInteger(2, #tronco - 1)].WorldPosition
				local rumo = (eixo.Unit + ctx.sorte:NextUnitVector() * 0.9).Unit * eixo.Magnitude * 0.14
				for i, no in nos do
					no.WorldPosition = sai + rumo * (i - 1) + ctx.sorte:NextUnitVector() * torto * 0.35 * math.min(1, i - 1)
				end
			end
			for _, x in feixes do
				x.f.Transparency = Kit.ns(1 - math.clamp(forca, 0, 1))
			end
		end }
	end

	function ctx.luz(dono: Instance, cor: Color3, brilho: number, alcance: number): PointLight?
		if ctx.luzes >= ctx.q.Luzes then
			return nil
		end
		ctx.luzes += 1
		local l = Instance.new("PointLight")
		l.Color, l.Brightness, l.Range, l.Shadows = cor, brilho, alcance, false -- sombra em luz de efeito custa caro e quase não aparece
		l.Parent = dono
		return l
	end

	-- Detritos: queda calculada (sem física do Roblox), um pulo no chão e encolhem no fim. Uma só função cuida de todos.
	local soltos = {} :: { any }
	function ctx.nivelar(n: number): number
		return math.max(1, math.round(n * ctx.q.Detritos))
	end
	function ctx.destroco(forma: string, cor: Color3, lugar: Vector3, rumo: Vector3, tamanho: number, vida: number, opcoes: { [string]: any }?)
		if #soltos == 0 and not (ctx :: any).cuidaSoltos then
			(ctx :: any).cuidaSoltos = true
			ctx.quadro(function(dt: number)
				for i = #soltos, 1, -1 do
					local d = soltos[i]
					d.t += dt
					if d.t >= d.vida then
						d.peca.some(1)
						d.peca.poe(CFrame.new(d.p.X, d.p.Y - 400, d.p.Z))
						table.remove(soltos, i)
					else
						d.v -= Vector3.yAxis * 70 * dt
						d.p += d.v * dt
						if d.p.Y < d.chao and d.v.Y < 0 then
							d.p = Vector3.new(d.p.X, d.chao, d.p.Z)
							d.v = if d.v.Y < -9 then Vector3.new(d.v.X * 0.45, d.v.Y * -0.3, d.v.Z * 0.45) else Vector3.zero
							d.gira *= 0.35
						end
						d.r *= CFrame.Angles(d.gira.X * dt, d.gira.Y * dt, d.gira.Z * dt)
						d.peca.poe(CFrame.new(d.p) * d.r, d.tam * (1 - Curvas.janela(d.t, d.vida * 0.7, d.vida) * 0.97))
					end
				end
			end)
		end
		local s = ctx.sorte
		table.insert(soltos, { peca = ctx.peca(forma, cor, opcoes), p = lugar, v = rumo, r = CFrame.Angles(s:NextNumber(0, 6), s:NextNumber(0, 6), 0), t = 0, vida = vida * s:NextNumber(0.75, 1.1),
			gira = s:NextUnitVector() * s:NextNumber(4, 14), tam = tamanho, chao = ctx.solo(lugar).Y + tamanho * 0.2 })
	end

	function ctx.posa(atual: () -> (Corpo.Pose?, number))
		escopo:guarda(Corpo.posa(corpo, atual))
	end
	function ctx.treme(forca: number, dura: number) -- quem está longe sente menos; a 90 studs não sente nada
		local cam = workspace.CurrentCamera
		local longe = if cam then (cam.CFrame.Position - corpo.raiz.Position).Magnitude else 0
		local k = math.clamp(1 - (longe - 20) / 70, 0, 1) * (if meu then 1 else 0.6)
		if k > 0.05 then
			Camera.treme(forca * k, dura)
		end
	end
	return ctx
end

-- Conta tudo o que um efeito tem ligado agora (painel de depuração e testes).
function Kit.conta(raiz: Instance): { [string]: number }
	local n = { Pecas = 0, Emissores = 0, Feixes = 0, Rastros = 0, Luzes = 0, Pontos = 0 }
	for _, d in raiz:GetDescendants() do
		if d:IsA("BasePart") then
			n.Pecas += 1
		elseif d:IsA("ParticleEmitter") then
			n.Emissores += 1
		elseif d:IsA("Beam") then
			n.Feixes += if d.Enabled then 1 else 0
		elseif d:IsA("Trail") then
			n.Rastros += 1
		elseif d:IsA("Light") then
			n.Luzes += 1
		elseif d:IsA("Attachment") then
			n.Pontos += 1
		end
	end
	return n
end

Kit.Curvas = Curvas
return Kit
