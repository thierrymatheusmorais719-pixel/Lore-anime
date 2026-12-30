---
name: roblox-vfx
description: Cria, ajusta e testa efeitos visuais (VFX) para Roblox no laboratório do projeto - auras, golpes de espada, poderes, transformações, ambiente. Use quando pedirem um efeito novo por uma frase ("faz uma aura vermelha com seis espadas e raio preto"), para mudar um efeito, ver foto de um efeito ou aprender VFX.
---

# VFX para Roblox

Tudo fica em `anime-legacy-simulator/vfx-lab/`. Não usa VFX Forge (decisão do dono).

1. Leia `docs/4-METODO.md` e siga os 8 passos. O modelo é `src/ReplicatedStorage/Vfx/Efeitos/SeisPecados.luau`.
2. Dúvida sobre propriedade ou limite: `docs/2-PESQUISA.md`; se não estiver lá, a documentação oficial. Nunca de memória.
3. Um efeito novo = uma ficha em `Config.luau` + um arquivo em `Efeitos/` com o mesmo nome, só com funções do `ctx` (lista no tipo `Ctx` de `Kit.luau`).
4. Rode `tools/testar.sh` e `tools/conferir.py`, tire foto com `tools/fotos.py` e **olhe a foto** antes de dizer que está pronto. Pelo menos duas rodadas de melhoria.
5. Diga sempre o que foi testado no simulador e o que só o Studio mostra.

Ferramentas necessárias: `luau` e `luau-analyze` (releases de `luau-lang/luau`), `API-Dump.json` (repositório `MaximumADHD/Roblox-Client-Tracker`), Rojo, `three` pelo npm, Playwright e ffmpeg.

O que aprendi fazendo os seis primeiros:

- Forma de malha vale mais que partícula. O golpe de espada tem 71 peças e no máximo 44 partículas.
- Cor muito escura vira silhueta preta: clareie a base e deixe a luz fazer o contraste.
- Nada de disco grande atrás da cabeça na altura da câmera do jogador: suba até passar da cabeça.
- Feixe que nasce no centro de um disco vaza pelo outro lado: deixe transparente até a beira.
- Espinho em fila vira cerca. Varie tamanho, ângulo e distância da linha.
- Clarão de tela com mais de 0.2 s parece erro.
