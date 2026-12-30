# Método: de uma frase a um efeito testado

É para seguir sempre que chegar um pedido como "faz uma aura vermelha de demônio com seis espadas e raio preto".
`Efeitos/SeisPecados.luau` foi feito assim, com essa frase.

## Os 8 passos

**1. Interpretar.** Uma linha para cada item:
tipo (Aura, Golpe ou Cena) · estilo · força de 1 a 5 (tabela no guia, nível 7) · forma principal · cores (escuro, médio, claro) · a palavra que define o movimento · **o truque só dele**.

**2. Conferir o que já existe.** Abra `fotos/`. Se o novo parecer com um dos antigos no miniatura, mude a forma principal ou o ritmo.

**3. Decompor em camadas.** No máximo 6:

| Camada | Pergunta | Peça da caixa |
|---|---|---|
| Corpo | que pose o personagem faz? | `ctx.posa` |
| Forma principal | o que se vê de longe? | `ctx.peca` |
| Apoio | o que mostra o movimento? | `ctx.feixe`, `ctx.rastro`, `ctx.raio` |
| Tempero | o que é pequeno e numeroso? | `ctx.emissor` + `ctx.solta` |
| Mundo | como ele toca o chão e a luz? | `ctx.solo`, `ctx.luz`, `ctx.destroco` |
| Sensação | tremor, pausa, som, tela | `ctx.treme`, `ctx.pausa`, `Sons`, `Camera` |

**4. Linha do tempo.** Escreva os tempos no topo do arquivo antes do resto. Golpe: antecipação, carga, soltura, impacto, resíduo, limpeza. Aura: ativação, formação, parada, reação ao movimento, desativação.

**5. Escrever.** Uma ficha em `Config.Efeitos` e um arquivo em `Efeitos/` com o mesmo nome:

```lua
--!strict
local Kit = require(script.Parent.Parent:WaitForChild("Kit"))
local C = Kit.Curvas

return function(ctx: Kit.Ctx)
	local e = ctx.e -- tamanho: multiplique TODA medida por ele
	local cor = ctx.p.Cores[1]
	local anel = ctx.peca("Aro", cor, { Material = Enum.Material.Neon })
	ctx.em(0.2, function() -- acontece uma vez, nesse instante
		ctx.treme(0.3, 0.15)
	end)
	ctx.quadro(function(dt) -- acontece todo quadro
		local x = C.sai(C.janela(ctx.t, 0.2, 0.6))
		anel.poe(ctx.base(), (2 + 10 * x) * e)
		anel.some(x ^ 3)
	end)
end
```

Em aura, multiplique tudo por `ctx.nivel`: vai de 0 a 1 ao vestir e volta a 0 ao tirar.

**6. Testar.**

```bash
bash vfx-lab/tools/testar.sh <luau> <API-Dump.json>
python3 vfx-lab/tools/conferir.py <luau-analyze> <API-Dump.json>
python3 vfx-lab/tools/fotos.py <luau> <API-Dump.json> <node_modules> foto.jpg "MeuEfeito;R6;0.2,0.5,1.0"
```

O teste pega sozinho todo efeito que estiver em `Config`: R6 e R15, três qualidades, parada em três momentos, personagem que some.

**7. Olhar e melhorar.** Pelo menos duas rodadas. Em cada foto, responda:
- A forma se entende em miniatura? De costas? De dia e de noite?
- Alguma parte parece bloco, disco chapado ou mancha?
- O personagem e o alvo aparecem?
- O quadro do impacto é o mais forte de todos?
- Custa quanto? Compare com a tabela de força.

**8. Entregar.** Foto ou vídeo, o que foi testado e o que **não** foi, e o que falta o dono enviar.

## Como as peças se encaixam

```
Config        nomes, cores, tempos, dano, sons   (servidor e cliente leem)
Painel        a tela                             -> Laboratorio (cliente) -> Tocador
CombateLab    confere e aplica dano (servidor)   -> avisa os outros clientes -> Tocador
Tocador       liga, pausa, desliga e limpa
Efeitos/*     o desenho de cada um; só usam ctx
Kit           a caixa de ferramentas (ctx)
Malhas Texturas Corpo Camera Curvas Relogio Escopo Qualidade   as ferramentas
```

O que o pedido chamava de biblioteca de assets é `Malhas` + `Texturas`; sequenciador é `ctx.em` + `ctx.quadro`; presets de qualidade é `Qualidade`; depuração é o rodapé do painel + `testar.sh`. Nada além disso foi construído, porque nada além disso fez falta.

## Levar um efeito para o jogo

1. Copie a pasta `Vfx` para `ReplicatedStorage` do jogo.
2. No cliente, chame `Malhas.prepara()` uma vez ao entrar.
3. Quando o servidor do jogo confirmar o golpe, chame `Tocador.toca(id, personagem, { meu = true, alvo = ponto })`.
4. O dano continua no sistema do jogo. `CombateLab` é só do laboratório.

## Nunca

- Inventar propriedade, método ou número de asset.
- Dizer que testou no Studio sem ter aberto o Studio.
- Copiar imagem, malha, animação ou golpe reconhecível de outro jogo.
- Criar conexão ou peça fora do `ctx`.
- Usar VFX Forge.
