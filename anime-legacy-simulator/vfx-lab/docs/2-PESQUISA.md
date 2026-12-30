# Etapa 2: o que a documentação oficial diz

Fonte: `Roblox/creator-docs`, cópia de 29/12/2026, mais o dump oficial da API. Cada linha foi lida no arquivo, não lembrada.
Páginas: [partículas](https://create.roblox.com/docs/effects/particle-emitters) · [feixes](https://create.roblox.com/docs/effects/beams) · [rastros](https://create.roblox.com/docs/effects/trails) · [luzes](https://create.roblox.com/docs/effects/light-sources) · [Highlight](https://create.roblox.com/docs/effects/highlighting) · [EditableMesh](https://create.roblox.com/docs/reference/engine/classes/EditableMesh) · [desempenho](https://create.roblox.com/docs/performance-optimization/improve) · [importar](https://create.roblox.com/docs/studio/importer)

## Partículas (`ParticleEmitter`)

- Em uma peça, nasce no volume ou na superfície dela. Em um `Attachment`, nasce num ponto. As formas esfera e cilindro não aparecem direito em `Attachment`.
- `Rate`: até 400 por segundo por emissor, e **100 por segundo no celular**. `Lifetime`: até 20 s.
- `Emit(n)` solta de uma vez. Sem número, solta 16.
- `LightEmission` 0 = tinta normal, 1 = soma luz. `LightInfluence` 1 = o ambiente escurece a partícula.
- `Drag`: freio. Quanto maior, mais rápido a partícula perde velocidade (a perda é exponencial, pela metade de cada vez).
- `Squash` acima de 0 deixa alta e fina, abaixo de 0 deixa larga e baixa.
- `ZOffset` em studs, para frente ou para trás da câmera.
- `LockedToPart` gruda a partícula na peça. `VelocityInheritance` só empresta a velocidade.
- `TimeScale` vai de 0 a 1: serve para câmera lenta, nunca para acelerar.
- `VelocitySpread` é antigo. Use `SpreadAngle`.
- Flipbook: 2x2, 4x4, 8x8 ou personalizado, até 30 quadros por segundo, modos `Loop`, `OneShot`, `PingPong` e `Random`. `OneShot` ignora a velocidade e ocupa a vida inteira da partícula. Deixe espaço vazio entre os quadros. Aparelho com pouca memória pode desligar o flipbook: o primeiro quadro precisa ficar bom parado.
- `ShapePartial` fecha cilindro em cone, abre buraco no disco e corta a esfera.

## Feixes (`Beam`)

- Liga dois `Attachment`. A curva é de Bézier: os pontos do meio saem no eixo +X do primeiro e −X do segundo, à distância de `CurveSize0` e `CurveSize1`.
- `Segments` começa em 10. Precisa de pelo menos (pontos do degradê − 1).
- Sem textura vira uma fita lisa. `TextureMode`: `Stretch`, `Wrap` ou `Static`.
- Baixar a qualidade gráfica do jogador **não** diminui os segmentos.

## Rastros (`Trail`)

- Dois `Attachment` na mesma peça marcam a largura. Só desenha quando a peça anda.
- `MinLength` é o passo mínimo para um novo pedaço. `MaxLength` 0 = sem limite. `WidthScale` afina ao longo da vida.

## Luz, contorno e tela

- `PointLight`, `SpotLight` e `SurfaceLight`. Aumentar `Brightness` não aumenta o alcance: quem manda é `Range`.
- `Highlight`: no máximo 255 ao mesmo tempo por cliente, e os desligados também contam. O primeiro é o que mais pesa. Mude propriedades em vez de criar e apagar.

## Malha por código (`EditableMesh`)

- Precisa da opção **Allow Mesh / Image APIs** ligada (Studio: Experience Settings > Security). Sem ela, a criação dá erro.
- Limite de 60.000 vértices e 20.000 triângulos, com pouca memória disponível no cliente. O caminho leve: criar, transformar em malha comum com `CreateDataModelContentAsync`, apagar o `EditableMesh`.
- A frente da face é no sentido anti-horário. `MeshPart.DoubleSided` mostra os dois lados.
- `AddNormal()` sem número calcula a normal sozinho. Uma por face = canto vivo.
- `EditableImage` até 1024×1024, e só uma é atualizada por quadro.

## Tempo, movimento e rede

- Ordem do quadro: `PreRender` → `PreAnimation` → `PreSimulation` → física → `PostSimulation` → `Heartbeat`.
- `Motor6D.Transform` escrito em `PreSimulation` vale naquele quadro.
- `UnreliableRemoteEvent` é para o que pode se perder sem problema. Pedido de golpe e dano usam `RemoteEvent`.
- Desempenho: camadas transparentes uma em cima da outra são o maior peso (o mesmo pixel é pintado várias vezes). Partículas não são agrupadas entre si. Mudar propriedade de emissor a cada quadro pode sair caro.

## Existe, mas ainda não dá para confiar

- `ParticleEmitter` ganhou `AlphaErosion`, `Warp...` e `Detail...`; `Highlight` ganhou `LineThickness`. Estão no dump, com escrita permitida, mas **sem explicação na documentação que eu li**. Nada aqui usa. Prometem dissolver e distorcer partícula sem flipbook: vale testar no Studio.
- Não achei confirmação de que um `EditableImage` funcione em `ParticleEmitter.TextureContent`.
