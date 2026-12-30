# Etapa 6: o que foi testado e o que falta

**Tudo aqui foi testado no simulador do projeto. Ninguém abriu o Roblox Studio.**

## Passou

`bash vfx-lab/tools/testar.sh` em 30/12/2026: R6 608, R15 608, jogo 22, sem malhas 13. Nenhuma falha.

- Cada efeito, em R6 e R15 e nas três qualidades: começa, acaba, não deixa peça, ponto, conexão, som, tremor nem luz para trás; o corpo e a câmera voltam ao normal.
- Parado no meio em três momentos. Trocado 12 vezes em seguida. Personagem apagado no meio. Erro de propósito no código do efeito: sai da tela e limpa.
- Propriedades escritas pelos efeitos existem no dump oficial e estão na faixa certa.
- Servidor: um golpe por recarga, dano dos três cortes = 36, mira longe demais puxada para o limite, pedidos inválidos ignorados, o outro jogador recebe o golpe uma vez só.
- Painel: escolher, tocar, vestir, tirar, arrastar controle, teclas T e Y.
- Permissão de malha desligada: nada quebra e nenhum bloco aparece no lugar.
- Lint: 1 aviso conhecido (tipos do Roblox que o analisador não conhece fora do Studio). API: 0 problemas.

## Quanto cada um pesa (máximo ao mesmo tempo)

| Efeito | Peças | Feixes | Partículas | Luzes | Na qualidade baixa |
|---|---|---|---|---|---|
| Geleca Pop | 24 | 0 | 20 | 0 | 24 peças, 0 feixes, 8 partículas |
| Manto do Eclipse | 42 | 84 | 36 | 1 | 42 peças, 52 feixes, 13 partículas |
| Fio da Maré | 71 | 0 | 44 | 0 | 71 peças, 0 feixes, 11 partículas |
| Mandíbula de Obsidiana | 112 | 0 | 71 | 1 | 84 peças, 0 feixes, 26 partículas |
| Crisálida da Aurora | 100 | 10 | 98 | 1 | 100 peças, 10 feixes, 35 partículas |
| Seis Lâminas do Abismo | 53 | 72 | 43 | 1 | 53 peças, 60 feixes, 16 partículas |

São contagens, não FPS. O FPS de verdade aparece no rodapé do painel, no Studio.

## Melhorado depois de olhar as fotos

| Efeito | Estava assim | Ficou assim |
|---|---|---|
| Geleca Pop | arco-íris com emenda torta, gota virada de lado | tubo contínuo, doces maiores |
| Manto do Eclipse | disco tapava a cabeça e a coroa quase não aparecia | subiu, e os raios nascem na beira |
| Fio da Maré | onda do chão parecia pena caída | fileira de línguas de água em pé |
| Mandíbula de Obsidiana | pedras iguais em fila, pretas demais | tamanhos e ângulos variados, vidro roxo com reflexo |
| Crisálida da Aurora | rachaduras fracas, asas longe da câmera | todas as frestas acendem, câmera mais perto |
| Seis Lâminas do Abismo | círculo vazio no chão, espadas sem brasa | línguas de fogo e fio em brasa |

## Só o Studio pode dizer

- FPS em celular e computador fraco.
- Brilho real do `Neon`, do bloom e das partículas. A prévia é aproximada.
- Volume e momento dos sons.
- A pose do corpo com a animação de andar tocando junto.
- Se o painel fica confortável no celular.

## Problemas conhecidos

1. **Malhas dependem de permissão.** Sem "Allow Mesh / Image APIs", as formas somem e sobram partículas, feixes e luz.
2. **Cinco texturas próprias não foram enviadas.** Estão em `texturas/`. Até o dono enviar e colar os números em `Texturas.luau`, entram imagens do próprio Roblox no lugar.
3. **Muitos feixes.** Manto do Eclipse e Seis Lâminas passam de 70. Com muita gente usando ao mesmo tempo, teste antes de pôr no jogo.
4. **A cena toma a câmera por 10 segundos.** Feito para transformação, não para luta entre jogadores.
5. **Pausa de impacto.** O desenho para até 0,1 s e o dano no servidor não espera: o último número pode sair um instante antes do desenho.
