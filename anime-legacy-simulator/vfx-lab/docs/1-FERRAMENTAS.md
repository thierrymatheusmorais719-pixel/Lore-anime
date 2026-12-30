# Etapa 1: com o que dá para trabalhar

Conferido em 30/12/2026, na sessão em que este laboratório foi feito.

## Tem e foi usado

| Ferramenta | Para quê | Onde |
|---|---|---|
| `luau` e `luau-analyze` | rodar o código e achar erro de digitação | simulador e lint |
| Rojo | juntar tudo em `VfxLab.rbxl` | `default.project.json` |
| Dump oficial da API do Roblox | conferir se cada propriedade, método e Enum existe | `tools/conferir.py` e `tools/sim_lab.luau` |
| Documentação oficial (cópia do repositório `Roblox/creator-docs`) | regras, limites e valores padrão | `2-PESQUISA.md` |
| Simulador do projeto | rodar os efeitos de verdade, quadro a quadro, sem o Studio | `tools/rodar.py` |
| three.js + Chromium + ffmpeg | fotos e vídeos do que o simulador produziu | `tools/fotos.py` |
| Python com numpy e Pillow | desenhar as texturas próprias | `tools/texturas.py` |
| Blender como módulo do Python | modelos e animações, quando um efeito precisar | não foi preciso aqui |

## Não tem

- **Roblox Studio.** Ninguém abriu o Studio nesta sessão. Tudo o que está marcado como testado foi testado no simulador.
- **Enviar arquivos ao Roblox.** Imagens, sons e malhas só o dono da conta envia. Por isso as formas são criadas por código e as imagens usadas são as que já vêm com o Roblox.
- **Ouvir os sons.** Os números usados já estavam conferidos no jogo, mas o volume foi escolhido no papel.
- **VFX Forge.** Fora do projeto por decisão do dono. Nada aqui depende dele.

## O que isso muda no jeito de fazer

1. Forma vem antes de brilho: malha criada por código (`Malhas.luau`) no lugar de imagem que não dá para enviar.
2. Nada pode depender de imagem própria. Cada textura do dono tem uma reserva que já existe no Roblox.
3. A foto do simulador serve para ver forma, tempo, cor e posição. Brilho e FPS de verdade, só no Studio.
