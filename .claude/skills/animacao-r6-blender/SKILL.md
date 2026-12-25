---
name: animacao-r6-blender
description: Cria, ajusta e exporta animações R6 do jogador do Anime Legacy Simulator usando o Blender (corrida, parado, pulo, esquivas, golpes, reações). Use quando pedirem uma animação nova, para mudar uma existente, ou para ver as poses em foto.
---

# Animações R6 com o Blender

As animações do jogador são desenhadas em `anime-legacy-simulator/tools/anim/clipes.py`, viram curvas de verdade no Blender
(`r6.py`) e são gravadas em dois formatos:

- `src/ReplicatedStorage/Modules/AnimationSystem/AnimationDefinitions.luau`: o que o jogo toca.
- `tools/anim/AnimacoesR6.rbxmx`: as mesmas como `KeyframeSequence`, para publicar no Roblox.

## Passo a passo

1. Precisa do Blender 4 ou mais novo, ou do módulo `bpy` do Python (`pip install bpy`), e do `numpy`.
2. Mude ou crie o clipe em `clipes.py`. O começo do arquivo explica cada canal.
3. Veja as poses antes de exportar, e olhe a foto de verdade:
   `python tools/anim/r6.py foto saida.png Run Punch3`
4. Exporte: `python tools/anim/r6.py exportar`
5. Teste: `python3 tools/run_sim.py <luau> tools/sim_animacao.luau`. Tem de dar 0 FALHAS.
6. Para editar à mão no Blender: `python tools/anim/r6.py blend saida.blend`. Esse arquivo serve para olhar e experimentar; o que
   vale para o jogo é sempre o `clipes.py`.

## Regras do R6

- São seis peças, sem joelho nem cotovelo. Quem dá vida é o tronco: incline, gire o quadril, compense com a cabeça.
- O pé é uma meta no chão (`rf`, `lf`), não um ângulo. A perna se calcula sozinha, e encolhe para dentro do tronco quando dobra.
- Em ciclos (`walk`), o pé apoiado anda em linha reta (`LINEAR`) na velocidade do corpo. `Stride` é quantos studs uma volta percorre:
  mude os dois juntos, ou o pé escorrega.
- Golpe: preparação até 15% do tempo, impacto perto de 31% (é quando o servidor dá o dano) e recuperação até o fim.
- Clipe em volta: a última chave é igual à primeira. O `r6.py` acerta a inclinação da emenda.
- Nunca grave em C0 ou C1. Só o `R6AnimationController` escreve nas juntas, e sempre em `Motor6D.Transform`.

## Usar um clipe novo no jogo

- Golpe, esquiva ou reação: `HeroMoves.clip(modelo, "Nome", tempo, prendePernas, prioridade)`.
- Estado do corpo (andar, cair): acrescente em `AnimationStateMachine` e o tempo de entrada em `AnimationConfig.Transicao`.
- Velocidades, inclinação e tamanho dos movimentos: `AnimationConfig`, sem refazer nada no Blender.

## Publicar no Roblox

O jogo não precisa disto: toca as poses direto. Se um dia quiser IDs, abra o jogo no Studio, vá em
`ServerStorage > AnimacoesR6`, clique com o botão direito numa animação e escolha **Save to Roblox**. Só a conta dona do jogo pode fazer
isso. Nunca invente um AnimationId.

## Originalidade

Outros jogos e animes são referência de qualidade. Não copie arquivos nem sequências de poses de ninguém.
