# Laboratório de VFX

Um lugar separado do jogo para criar, ver e testar efeitos. **Não mexe em nada do Anime Legacy Simulator.**

## Abrir

1. Abra `VfxLab.rbxl` no Roblox Studio.
2. Ligue **Allow Mesh / Image APIs** em File > Experience Settings > Security (pode ser preciso publicar o lugar antes). Sem isso as formas 3D ficam invisíveis.
3. Aperte Play. Escolha um efeito no painel e toque em **Tocar** ou **Vestir**. Teclas: **T** toca, **Y** para.

No painel dá para mudar quem faz (você, boneco R6, boneco R15), cor, tamanho, intensidade, velocidade (0.10 é câmera lenta) e qualidade. O rodapé mostra FPS e o que está vivo na tela.

## Os efeitos

| | Efeito | Tipo | O truque dele |
|---|---|---|---|
| 1 | Geleca Pop | aura brainrot | doces no ritmo de música, sem brilho |
| 2 | Manto do Eclipse | aura rara | capa de constelações com pano de verdade |
| 3 | Fio da Maré | espada, 3 golpes | corte desenhado quadro a quadro e onda no chão |
| 4 | Mandíbula de Obsidiana | poder especial | presas de vidro que fecham, esquentam e estouram |
| 5 | Crisálida da Aurora | transformação | casulo de 20 telhas que racha de luz |
| 6 | Seis Lâminas do Abismo | aura, exemplo do método | seis espadas e raio preto, feito de uma frase |

## Ler

[1 Ferramentas](docs/1-FERRAMENTAS.md) · [2 Pesquisa](docs/2-PESQUISA.md) · [3 Guia do zero ao mestre](docs/3-GUIA.md) · [4 Método](docs/4-METODO.md) · [5 Testes e limites](docs/5-TESTES.md)

Montar de novo: `rojo build default.project.json -o VfxLab.rbxl`
O guia é gerado de `docs/guia.txt` por `docs/guia.py`, que recusa técnica sem os 13 itens.
