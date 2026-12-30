# ROBLOX VFX: DO ZERO AO MESTRE

Guia prático. Faça na ordem: cada nível tem projetos que usam o anterior. As fichas têm sempre os mesmos 13 itens.

**Abra o Studio com:** Explorer, Properties e Output à vista (menu Window). Abra um lugar novo do tipo Baseplate.

**Três regras que valem para tudo**

1. Forma primeiro, movimento depois, brilho por último. Se ficar bonito sem brilho, está pronto.
2. Todo efeito tem começo, meio, fim e limpeza.
3. O servidor decide o dano. O cliente desenha.

# NÍVEL 1: O BÁSICO DO STUDIO

**Projeto 1: a fogueira de uma peça só**

1. Aba Home > Part. Em Properties, marque `Anchored`. A peça fica parada.
2. No Explorer, passe o mouse na peça, clique no **+** e escolha `ParticleEmitter`. Já sai partícula.
3. Clique no emissor. Mude `Texture` para `rbxasset://textures/particles/fire_main.dds`.
4. `Lifetime` 0.5, 0.9. `Rate` 25. `Speed` 4, 6. `LightEmission` 0.6.
5. Em `Size`, clique nos três pontinhos: comece em 1.5 e termine em 0.
6. Aperte Play. Ande em volta. Aperte Stop.

**O que você aprendeu:** peça (Part), filho no Explorer, propriedade, sequência e Play.

### Attachment (o ponto invisível)

1. **O que é.** Um ponto com posição e direção, preso a uma peça.
2. **Por que existe.** Efeito quase nunca sai do meio da peça: sai da ponta da espada, da palma da mão, do pé.
3. **Quando usar.** Sempre que a origem precisa ser exata, e em todo `Beam` e `Trail`.
4. **Instâncias.** `Part` com um `Attachment` dentro.
5. **Onde criar.** Explorer > a peça > **+** > `Attachment`. Em personagem: dentro de `Right Arm` (R6) ou `RightHand` (R15).
6. **Propriedades que você muda.** `Position`, `Orientation`. Para vê-lo: menu View > Show Constraint Details.
7. **Valores para começar.** Palma da mão R6: `Position` 0, -1, 0. Ponta de uma lâmina de 5 studs: 0, 0, -2.5.
8. **Código.** 
   ```lua
   local ponto = Instance.new("Attachment")
   ponto.Position = Vector3.new(0, -1, 0)
   ponto.Parent = braco
   ```
9. **Como testar.** Coloque um emissor dentro e gire a peça: o efeito tem de girar junto.
10. **Erros comuns.** Criar o ponto no `Workspace` solto. Esquecer que `Position` é medida a partir do meio da peça.
11. **Como consertar.** Arraste para dentro de uma peça. Para usar posição do mundo, escreva em `WorldPosition` depois de definir o `Parent`.
12. **Combina com.** Tudo: partículas, feixes, rastros e luzes.
13. **Como deixar leve.** Uma peça invisível só pode carregar todos os pontos de um efeito. É o que faz `Kit.novo`.

# NÍVEL 2: PARTÍCULAS

### ParticleEmitter (o que sai sem parar)

1. **O que é.** Uma fábrica de figurinhas 2D que nascem, andam, mudam e somem.
2. **Por que existe.** Fumaça, brasa e poeira têm centenas de pedaços. Fazer com peças seria pesado demais.
3. **Quando usar.** Coisa pequena, macia e numerosa. **Não** use para a forma principal do golpe.
4. **Instâncias.** `ParticleEmitter` em uma `Part` (nasce no volume) ou em um `Attachment` (nasce num ponto).
5. **Onde criar.** Explorer > peça ou ponto > **+** > `ParticleEmitter`.
6. **Propriedades que você muda.** `Texture`, `Rate`, `Lifetime`, `Speed`, `Size`, `Transparency`, `Color`, `Drag`, `Acceleration`, `SpreadAngle`, `LightEmission`, `ZOffset`, `Rotation`, `RotSpeed`.
7. **Valores para começar.** Brasa: `Rate` 12 · `Lifetime` 1, 1.6 · `Speed` 2, 4 · `Size` 0.2 → 0 · `Acceleration` 0, 3, 0 · `Drag` 1 · `LightEmission` 1.
8. **Código.** 
   ```lua
   local e = Instance.new("ParticleEmitter")
   e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
   e.Rate, e.Lifetime = 12, NumberRange.new(1, 1.6)
   e.Size = NumberSequence.new(0.2, 0)
   e.Parent = ponto
   ```
9. **Como testar.** Olhe de perto, de longe e contra o céu claro. Troque o `Rate` por 1 para ver uma partícula sozinha.
10. **Erros comuns.** Tudo some de repente no fim. Vira uma mancha branca. Nada aparece.
11. **Como consertar.** Some de repente: termine `Transparency` em 1. Mancha branca: baixe `LightEmission` e `Rate`. Nada: veja se `Enabled` está ligado e se a peça está no `Workspace`.
12. **Combina com.** Uma luz fraca para a brasa iluminar o chão. Uma malha como forma principal.
13. **Como deixar leve.** Menos partículas e maiores. No celular o teto é 100 por segundo por emissor. Várias camadas transparentes grandes são o que mais pesa.

### Emit (o estouro)

1. **O que é.** Soltar um número certo de partículas de uma vez só.
2. **Por que existe.** Pancada é um instante. `Rate` espalha no tempo e o golpe fica mole.
3. **Quando usar.** Impacto, pulo, coleta, clarão.
4. **Instâncias.** O mesmo `ParticleEmitter`, com `Enabled` desligado.
5. **Onde criar.** No ponto do impacto. Desmarque `Enabled` em Properties.
6. **Propriedades que você muda.** `Speed`, `Drag`, `Lifetime`, `SpreadAngle` 180, 180 para todos os lados.
7. **Valores para começar.** Faísca: `Emit(10)` · `Speed` 20, 40 · `Drag` 6 · `Lifetime` 0.2, 0.4 · `Size` 0.4 → 0.
8. **Código.** 
   ```lua
   emissor:Emit(10)
   ```
9. **Como testar.** Barra de comandos (menu Window > Command Bar), com o emissor selecionado: `game.Selection:Get()[1]:Emit(10)`.
10. **Erros comuns.** Chamar `Emit` no mesmo instante em que o servidor criou o emissor: o cliente ainda não tem. Apagar a peça na mesma hora: as partículas somem junto.
11. **Como consertar.** Crie e chame `Emit` no cliente. Apague só depois do maior `Lifetime`.
12. **Combina com.** Pausa de impacto de 0.05 s, tremor leve e um estouro de malha.
13. **Como deixar leve.** Reaproveite o emissor. 8 faíscas rápidas com `Drag` alto parecem mais fortes que 60 lentas.

### Forma, direção e grude

1. **O que é.** De onde a partícula nasce e para onde vai.
2. **Por que existe.** Um anel de poeira e um jato de vapor usam a mesma imagem. O que muda é a forma.
3. **Quando usar.** Energia sendo puxada (esfera para dentro), poeira rente ao chão (disco), chuva (caixa alta).
4. **Instâncias.** `Part` invisível com o `ParticleEmitter` dentro. Esfera e cilindro não ficam certos em `Attachment`.
5. **Onde criar.** Peça `Anchored`, `CanCollide` desligado, `Transparency` 1. O tamanho da peça é o tamanho da área.
6. **Propriedades que você muda.** `Shape`, `ShapeStyle`, `ShapeInOut`, `ShapePartial`, `EmissionDirection`, `LockedToPart`, `VelocityInheritance`.
7. **Valores para começar.** Energia puxada: `Sphere` · `Surface` · `Inward` · `Speed` 8 · `Lifetime` = raio ÷ velocidade.
8. **Código.** 
   ```lua
   e.Shape = Enum.ParticleEmitterShape.Sphere
   e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
   e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
   ```
9. **Como testar.** Diminua a velocidade do jogo ou use `TimeScale` 0.2 e veja o caminho de cada uma.
10. **Erros comuns.** As partículas atravessam o centro e saem do outro lado. A aura fica para trás quando o personagem corre.
11. **Como consertar.** Diminua o `Lifetime`. Para a aura, ligue `LockedToPart`; para rastro natural, deixe desligado.
12. **Combina com.** Um núcleo de malha crescendo no centro enquanto a energia entra.
13. **Como deixar leve.** Uma área grande com `Rate` 10 parece mais cheia do que uma pequena com 40.

### Flipbook (desenho animado dentro da partícula)

1. **O que é.** Uma imagem com vários quadros em grade. A partícula passa por eles.
2. **Por que existe.** Fumaça que se desfaz não dá para fingir só mudando tamanho e transparência.
3. **Quando usar.** Fumaça, fogo, líquido e faísca elétrica vistos de perto.
4. **Instâncias.** `ParticleEmitter` com uma imagem 2x2, 4x4 ou 8x8.
5. **Onde criar.** Desenhe a folha em PNG com fundo transparente, importe pelo Asset Manager e cole o número em `Texture`.
6. **Propriedades que você muda.** `FlipbookLayout`, `FlipbookMode`, `FlipbookFramerate`, `FlipbookStartRandom`, `FlipbookBlendFrames`.
7. **Valores para começar.** Fumaça que nasce e morre: `Grid4x4` + `OneShot`. Papel picado: `Grid2x2` + `Random`. Fogo: `Loop` a 20 quadros.
8. **Código.** 
   ```lua
   e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
   e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
   ```
9. **Como testar.** `Rate` 1, `Size` 8 e `Lifetime` 3: olhe quadro por quadro.
10. **Erros comuns.** Pedaço do quadro vizinho aparece na borda. Todas iguais ao mesmo tempo.
11. **Como consertar.** Deixe uma borda vazia em cada quadro. Varie `Rotation` e ligue `FlipbookStartRandom` (não no `OneShot`).
12. **Combina com.** Onda de malha embaixo e pedrinhas de peça em cima.
13. **Como deixar leve.** Uma folha só para vários efeitos, mudando a cor. Aparelho fraco pode mostrar só um quadro: faça o primeiro ficar bom.

# NÍVEL 3: FEIXES, RASTROS E RAIOS

### Beam (a fita entre dois pontos)

1. **O que é.** Uma fita desenhada de um ponto a outro.
2. **Por que existe.** Ligar duas coisas que se mexem sem montar uma peça comprida todo quadro.
3. **Quando usar.** Laser, corrente, fio, raio de sol, constelação.
4. **Instâncias.** Um `Beam` e dois `Attachment`.
5. **Onde criar.** Crie os pontos em peças diferentes, depois o `Beam` em uma delas e escolha `Attachment0` e `Attachment1`.
6. **Propriedades que você muda.** `Width0`, `Width1`, `CurveSize0`, `CurveSize1`, `Segments`, `Texture`, `TextureSpeed`, `TextureMode`, `FaceCamera`, `LightEmission`.
7. **Valores para começar.** Laser: larguras 0.4 · `FaceCamera` ligado · `LightEmission` 1 · `Transparency` 0. Fio pendurado: `CurveSize0` 3 · `Segments` 12.
8. **Código.** 
   ```lua
   local b = Instance.new("Beam")
   b.Attachment0, b.Attachment1 = a0, a1
   b.Width0, b.Width1, b.FaceCamera = 0.4, 0.4, true
   b.Transparency = NumberSequence.new(0)
   b.Parent = a0.Parent
   ```
9. **Como testar.** Mexa um dos pontos com Play ligado.
10. **Erros comuns.** Não aparece. Some de lado. A curva sai para o lado errado.
11. **Como consertar.** Não aparece: falta um ponto ou `Transparency` está alta. Some de lado: ligue `FaceCamera`. Curva errada: gire o ponto, porque ela sai pelo eixo X dele (a seta amarela).
12. **Combina com.** Dois feixes um dentro do outro: o de fora colorido e largo, o de dentro claro e fino.
13. **Como deixar leve.** `Segments` 2 em feixe reto. O jogador baixar a qualidade não reduz segmentos.

### Trail (o rastro)

1. **O que é.** Uma fita que fica por onde dois pontos passaram.
2. **Por que existe.** Mostra o caminho de um movimento rápido que o olho perderia.
3. **Quando usar.** Lâmina, corrida, projétil. Para o corte principal, prefira a malha (Nível 4).
4. **Instâncias.** `Trail` e dois `Attachment` **na mesma peça**.
5. **Onde criar.** Um ponto na base da lâmina, outro na ponta, o `Trail` dentro da espada.
6. **Propriedades que você muda.** `Lifetime`, `WidthScale`, `Color`, `Transparency`, `MinLength`, `LightEmission`.
7. **Valores para começar.** Espada: `Lifetime` 0.08 a 0.15 · `MinLength` 0.05 · `Transparency` 0.4 → 1.
8. **Código.** 
   ```lua
   rastro.Enabled = true -- no começo do golpe
   rastro.Enabled = false -- no fim; o que já saiu some sozinho
   ```
9. **Como testar.** Toque a animação em câmera lenta. A fita deve seguir a lâmina sem quina.
10. **Erros comuns.** Rastro cortado em pedaços retos. Um risco gigante quando o personagem se teleporta.
11. **Como consertar.** Movimento muito rápido tem poucos quadros: use `Lifetime` curto e cubra com um corte de malha. Antes do teleporte, chame `rastro:Clear()`.
12. **Combina com.** Corte de malha por cima, faísca na ponta.
13. **Como deixar leve.** Desligue sempre que não houver golpe. Um rastro parado não ajuda em nada.

### Raio elétrico

1. **O que é.** Uma linha quebrada que muda de forma várias vezes por segundo.
2. **Por que existe.** Um feixe reto não convence como eletricidade. O que convence é o tremido irregular.
3. **Quando usar.** Trovão, energia instável, raio preto de aura.
4. **Instâncias.** N pontos e N−1 `Beam`, com `Segments` 2.
5. **Onde criar.** Por código: os pontos ficam em uma peça invisível.
6. **Propriedades que você muda.** Número de trechos, quanto entorta, a cada quanto tempo troca, quantos galhos.
7. **Valores para começar.** 8 a 10 trechos · desvio de 10% do comprimento · troca a cada 0.05 s · 1 ou 2 galhos.
8. **Código.** 
   ```lua
   local lado = rumo:Cross(Vector3.yAxis).Unit
   for i = 1, n - 1 do
   	local u = i / n
   	local forca = math.sin(u * math.pi) * comprimento * 0.1 -- zero nas pontas
   	pontos[i].WorldPosition = de:Lerp(ate, u) + lado * (math.random() * 2 - 1) * forca
   end
   ```
9. **Como testar.** Pare o jogo no meio: a forma parada já deve parecer raio.
10. **Erros comuns.** Vira minhoca (troca devagar e lisa) ou chuvisco (troca todo quadro).
11. **Como consertar.** Troque a forma inteira de uma vez, a cada 0.04 a 0.07 s, e segure parada no intervalo.
12. **Combina com.** Clarão de um quadro na ponta, luz que pisca junto, pausa sem raio nenhum entre um e outro.
13. **Como deixar leve.** Na qualidade baixa, corte os galhos. Raio preto: `LightEmission` 0 no miolo, borda colorida por fora. Pronto em `ctx.raio`.

### Luz (PointLight)

1. **O que é.** Uma luz de verdade que ilumina peças em volta.
2. **Por que existe.** É ela que prende o efeito no mundo: sem luz no chão, parece colado na tela.
3. **Quando usar.** No momento forte e em auras, uma por efeito.
4. **Instâncias.** `PointLight` em `Attachment` ou peça.
5. **Onde criar.** Dentro do ponto do efeito.
6. **Propriedades que você muda.** `Color`, `Brightness`, `Range`, `Shadows`.
7. **Valores para começar.** Aura: `Brightness` 1 · `Range` 12. Explosão: sobe a 4 em 0.03 s e cai a 0 em 0.4 s. `Shadows` desligado.
8. **Código.** 
   ```lua
   luz.Brightness = 4
   TweenService:Create(luz, TweenInfo.new(0.4), { Brightness = 0 }):Play()
   ```
9. **Como testar.** Olhe o chão e o corpo do personagem, não a luz.
10. **Erros comuns.** Aumentar `Brightness` esperando iluminar mais longe. Dez luzes no mesmo lugar.
11. **Como consertar.** Quem aumenta a distância é `Range`. Junte tudo em uma luz só.
12. **Combina com.** Peças `Neon`: elas brilham, mas não iluminam. A luz faz essa parte.
13. **Como deixar leve.** Zero luz na qualidade baixa, uma na média, duas na alta. É o que `Qualidade.luau` faz.

### Highlight (contorno)

1. **O que é.** Contorno e preenchimento por cima de um modelo.
2. **Por que existe.** Destacar um personagem sem mexer nas peças dele.
3. **Quando usar.** Alvo marcado, clarão branco de um quadro no golpe.
4. **Instâncias.** `Highlight` com `Adornee` apontando para o modelo.
5. **Onde criar.** Em uma pasta sua, no cliente.
6. **Propriedades que você muda.** `FillTransparency`, `OutlineTransparency`, `FillColor`, `DepthMode`.
7. **Valores para começar.** Clarão de acerto: `FillColor` branco, `FillTransparency` 0.2 → 1 em 0.12 s, `OutlineTransparency` 1.
8. **Código.** 
   ```lua
   marca.Adornee = modelo
   marca.FillTransparency = 0.2
   TweenService:Create(marca, TweenInfo.new(0.12), { FillTransparency = 1 }):Play()
   ```
9. **Como testar.** Atrás de uma parede: `Occluded` esconde, `AlwaysOnTop` mostra.
10. **Erros comuns.** Um por inimigo. Passa de 255 e param de aparecer.
11. **Como consertar.** Crie um só e troque o `Adornee`. Os desligados também contam no limite.
12. **Combina com.** Pausa de impacto.
13. **Como deixar leve.** O primeiro na tela é o mais caro. Se nenhum for essencial, não use.

# NÍVEL 4: FORMAS 3D

**Projeto:** abra `Efeitos/FioDaMare.luau` e a foto `fotos/3-FioDaMare.jpg` lado a lado. O corte, o estouro e as ondas são malhas; as partículas são só o tempero.

### Malha de efeito

1. **O que é.** Uma peça 3D feita só para o efeito: arco de corte, anel de choque, estouro, pena.
2. **Por que existe.** Dá uma silhueta clara, de qualquer ângulo. Partícula nenhuma faz isso.
3. **Quando usar.** A forma principal de quase todo golpe bom.
4. **Instâncias.** `MeshPart` com `Material` `Neon` (luz) ou `SmoothPlastic` (tinta).
5. **Onde criar.** Feita no Blender e importada, ou criada por código (próxima ficha).
6. **Propriedades que você muda.** `Size`, `CFrame`, `Color`, `Transparency`, `Material`. Sempre: `Anchored` ligado; `CanCollide`, `CanTouch`, `CanQuery` e `CastShadow` desligados.
7. **Valores para começar.** Anel de choque: tamanho 2 → 18 em 0.35 s, some nos últimos 40%.
8. **Código.** 
   ```lua
   local x = Curvas.sai(Curvas.janela(ctx.t, 0.3, 0.65)) -- 0 a 1
   anel.poe(chao, 2 + 16 * x)
   anel.some(x ^ 3)
   ```
9. **Como testar.** Gire a câmera em volta com o efeito em câmera lenta.
10. **Erros comuns.** Some quando olhada por trás. Aparece um bloco cinza. Cresce em velocidade constante e parece balão.
11. **Como consertar.** Ligue `DoubleSided`. Bloco cinza: a malha não carregou, veja a permissão do asset. Balão: comece rápido e freie.
12. **Combina com.** Uma cópia escura maior atrás dá contorno de desenho. Uma clara e menor por dentro dá o miolo.
13. **Como deixar leve.** Guarde e reaproveite (`Malhas.pega` e `Malhas.devolve`). Prefira malha opaca que encolhe a malha transparente que desbota.

### Malha criada por código (EditableMesh)

1. **O que é.** Pontos e triângulos escritos em Luau que viram uma `MeshPart`.
2. **Por que existe.** Não precisa enviar arquivo, e dá para mudar a forma por número.
3. **Quando usar.** Formas matemáticas: anel, arco, cristal, pena, estrela.
4. **Instâncias.** `EditableMesh`, criado por `AssetService`, depois transformado em `MeshPart` comum.
5. **Onde criar.** ModuleScript em `ReplicatedStorage`. Aqui: `Malhas.luau`.
6. **Propriedades que você muda.** Pontos, faces e se a normal é lisa ou facetada.
7. **Valores para começar.** 100 a 600 triângulos por forma já ficam ótimos.
8. **Código.** 
   ```lua
   local m = AssetService:CreateEditableMesh()
   local a = m:AddVertex(Vector3.new(0, 1, 0))
   local b = m:AddVertex(Vector3.new(-1, 0, 0))
   local c = m:AddVertex(Vector3.new(1, 0, 0))
   m:AddTriangle(a, b, c) -- sentido anti-horário visto de frente
   ```
9. **Como testar.** `python3 vfx-lab/tools/fotos.py` mostra a forma sem o Studio.
10. **Erros comuns.** "EditableMesh APIs are not enabled". Travada na primeira vez que o golpe é usado.
11. **Como consertar.** Ligue **Allow Mesh / Image APIs** em Experience Settings > Security. Crie todas ao entrar (`Malhas.prepara`), não na hora do golpe.
12. **Combina com.** Tudo do nível 4.
13. **Como deixar leve.** Transforme em malha comum e apague o `EditableMesh`: ele ocupa muita memória.

### Flipbook de malha (o corte que muda de forma)

1. **O que é.** Várias malhas parecidas mostradas uma de cada vez.
2. **Por que existe.** Um arco que só desbota parece adesivo. Um que afina e se rasga parece tinta viva.
3. **Quando usar.** Cortes, estouros e respingos no estilo de desenho.
4. **Instâncias.** 3 a 6 `MeshPart`, uma visível por vez.
5. **Onde criar.** Todas no mesmo lugar, as outras fora da tela ou invisíveis.
6. **Propriedades que você muda.** Quanto tempo cada uma fica.
7. **Valores para começar.** Corte: 6 desenhos em 0.3 s; o primeiro, mais cheio e claro, fica só 0.04 s.
8. **Código.** 
   ```lua
   local qual = math.clamp(math.floor(x * 6) + 1, 1, 6)
   for i, m in cortes do
   	m.some(if i == qual then 0 else 1)
   end
   ```
9. **Como testar.** Passe quadro a quadro com `Velocidade` 0.1 no painel.
10. **Erros comuns.** Piscada vazia entre dois desenhos. Desenhos que não combinam.
11. **Como consertar.** Troque os dois no mesmo quadro. Mude só uma coisa entre um e outro: primeiro afina, depois rasga.
12. **Combina com.** Pausa de impacto no segundo desenho.
13. **Como deixar leve.** Uma visível por vez pesa o mesmo que uma só.

# NÍVEL 5: TEXTURAS PRÓPRIAS

### Desenhar e importar uma textura

1. **O que é.** Uma imagem PNG sua, com transparência.
2. **Por que existe.** As que vêm com o Roblox são poucas e todo mundo usa.
3. **Quando usar.** Quando a forma da partícula aparece: folha, pena, risco, papel picado.
4. **Instâncias.** `ParticleEmitter.Texture`, `Beam.Texture`, `Trail.Texture`, `Decal`.
5. **Onde criar.** Desenhe em qualquer programa ou por código (`tools/texturas.py`). Importe em Window > Asset Manager > Import.
6. **Propriedades que você muda.** Cor, transparência, tamanho e espaço nas bordas.
7. **Valores para começar.** 256×256 para partícula simples, 512 ou 1024 para folha de quadros. **Desenhe em branco e cinza**: a cor vem do efeito.
8. **Código.** 
   ```lua
   Texturas.Suas.Risco = "rbxassetid://COLE_O_NUMERO_AQUI"
   ```
9. **Como testar.** Ponha sobre fundo claro e escuro. Aumente 4 vezes e olhe as bordas.
10. **Erros comuns.** Borda preta em volta. Quadrado aparecendo. Imagem vazia por horas.
11. **Como consertar.** Borda preta: a cor embaixo do transparente precisa ser branca. Quadrado: a imagem encosta na borda. Vazia: ainda está na moderação.
12. **Combina com.** Flipbook, `Squash` e `Orientation` `VelocityParallel` para riscos.
13. **Como deixar leve.** Poucas imagens, muitas cores. Metade do tamanho = um quarto da memória.

### Ruído que emenda

1. **O que é.** Uma mancha irregular cujas bordas se encaixam.
2. **Por que existe.** Feixe com textura anda para sempre. Se não emendar, aparece um corte passando.
3. **Quando usar.** Energia correndo num feixe, névoa, água.
4. **Instâncias.** `Beam` com `TextureMode` `Wrap` ou `Static`.
5. **Onde criar.** `texturas/Nevoa.png` já emenda nos quatro lados.
6. **Propriedades que você muda.** `TextureSpeed`, `TextureLength`.
7. **Valores para começar.** Energia: `TextureSpeed` 1.5 · `TextureLength` 6. Névoa: 0.1.
8. **Código.** 
   ```lua
   b.Texture, b.TextureMode = Texturas.pega("Nevoa"), Enum.TextureMode.Wrap
   b.TextureSpeed, b.TextureLength = 1.5, 6
   ```
9. **Como testar.** Coloque a imagem lado a lado com ela mesma, 2×2. Você não pode achar a emenda.
10. **Erros comuns.** Repetição fácil de perceber.
11. **Como consertar.** Dois feixes com velocidades e tamanhos que não combinam (1.5 e 0.9).
12. **Combina com.** Um feixe liso e claro no meio.
13. **Como deixar leve.** Uma textura de ruído serve para tudo.

# NÍVEL 6: EFEITO COM CÓDIGO

### TweenService (de A para B)

1. **O que é.** O Roblox muda uma propriedade aos poucos por você.
2. **Por que existe.** Fazer na mão gera código comprido e conexões esquecidas.
3. **Quando usar.** Uma mudança simples: luz que apaga, botão que cresce.
4. **Instâncias.** `TweenService` e `TweenInfo`.
5. **Onde criar.** `LocalScript` ou `ModuleScript` usado pelo cliente.
6. **Propriedades que você muda.** Tempo, `EasingStyle`, `EasingDirection`.
7. **Valores para começar.** Impacto: `Quart` `Out` 0.3 s. Sumir: `Quad` `In` 0.2 s. Pulinho: `Back` `Out` 0.25 s.
8. **Código.** 
   ```lua
   TweenService:Create(peca, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = grande }):Play()
   ```
9. **Como testar.** Troque `Out` por `In` e sinta a diferença.
10. **Erros comuns.** Dois tweens brigando pela mesma propriedade. Tween no servidor.
11. **Como consertar.** Cancele o anterior com `:Cancel()`. Tween de efeito é no cliente.
12. **Combina com.** `Completed` para começar o próximo passo.
13. **Como deixar leve.** Ótimo para poucas coisas. Para 50 peças sincronizadas, use um relógio só (próxima ficha).

### Um relógio só (RunService)

1. **O que é.** Uma função que roda a cada quadro e calcula tudo pelo tempo do efeito.
2. **Por que existe.** Efeito sincronizado precisa que tudo olhe o mesmo relógio. Assim dá câmera lenta, pausa e parada.
3. **Quando usar.** Aura, golpe com várias fases, tudo que segue um corpo.
4. **Instâncias.** `RunService.PreRender`, uma conexão para o jogo inteiro.
5. **Onde criar.** `Relogio.luau`.
6. **Propriedades que você muda.** Início e fim de cada fase.
7. **Valores para começar.** `janela(t, 0.2, 0.5)` vai de 0 a 1 entre 0.2 e 0.5 s.
8. **Código.** 
   ```lua
   ctx.quadro(function(dt)
   	local x = Curvas.sai(Curvas.janela(ctx.t, 0.2, 0.5))
   	peca.poe(base, 1 + 5 * x)
   end)
   ```
9. **Como testar.** Painel com `Velocidade` 0.1: nada pode pular nem dessincronizar.
10. **Erros comuns.** Uma conexão por efeito, nunca desligada. Mover `x = x + 0.1` sem usar `dt`.
11. **Como consertar.** Guarde tudo em um escopo que limpa junto. Multiplique por `dt` ou calcule pelo tempo.
12. **Combina com.** Curvas, Bézier e ruído (abaixo).
13. **Como deixar leve.** Mova tudo de uma vez com `workspace:BulkMoveTo`. Não escreva propriedade que não mudou.

### Curvas, Bézier e ruído

1. **O que é.** Contas curtas que transformam tempo em movimento bom.
2. **Por que existe.** Movimento em linha reta e velocidade constante parece máquina.
3. **Quando usar.** Projétil que faz curva, fumaça que balança, coisa que cresce e assenta.
4. **Instâncias.** Nenhuma: é matemática.
5. **Onde criar.** `Curvas.luau`.
6. **Propriedades que você muda.** Pontos da curva, força e velocidade do ruído.
7. **Valores para começar.** `sai` para impacto, `entra` para carregar, `mola` para brotar, `ruido(t * 2, i)` × 0.3 para flutuar.
8. **Código.** 
   ```lua
   local lugar = Curvas.bezier2(mao, alto, alvo, x)
   local balanco = math.noise(t * 2, i * 7.3) * 0.3
   ```
9. **Como testar.** Ponha bolinhas ao longo do caminho e olhe a distância entre elas: mais juntas = mais devagar.
10. **Erros comuns.** `math.noise` sempre dá zero. Tudo balança igual.
11. **Como consertar.** Com números inteiros ele dá zero: use frações. Dê um número diferente para cada peça.
12. **Combina com.** Rastro no projétil.
13. **Como deixar leve.** Conta é barata. O caro é o que você escreve nas peças depois.

### Câmera e tela

1. **O que é.** Tremor, câmera de cena, cor da tela, faixas de cinema.
2. **Por que existe.** Um tremor pequeno faz o golpe pesar mais do que cem partículas.
3. **Quando usar.** Tremor em acerto. Câmera de cena só em transformação do próprio jogador.
4. **Instâncias.** `Camera`, `ColorCorrectionEffect`, `BloomEffect`, `ScreenGui`.
5. **Onde criar.** Só no cliente. Efeitos de tela em `Lighting`.
6. **Propriedades que você muda.** Força, duração, `FieldOfView`, `CameraType`.
7. **Valores para começar.** Golpe leve: 0.3 por 0.15 s. Explosão: 1 por 0.5 s. Clarão: no máximo 80%, por menos de 0.2 s.
8. **Código.** 
   ```lua
   if ctx.meu then -- só para quem fez
   	ctx.treme(0.4, 0.2)
   end
   ```
9. **Como testar.** Pare a cena no meio: a câmera tem de voltar na hora.
10. **Erros comuns.** Câmera presa para sempre. Enjoo.
11. **Como consertar.** Devolva a câmera na limpeza, nunca só no fim da linha do tempo. Respeite `GuiService.ReducedMotionEnabled`.
12. **Combina com.** Pausa de impacto e grave no som.
13. **Como deixar leve.** Quem está assistindo de fora não deve receber nada disso.

### Pose do corpo (Motor6D)

1. **O que é.** Girar juntas do personagem por código.
2. **Por que existe.** O golpe nasce do corpo. Efeito bonito em boneco parado parece erro.
3. **Quando usar.** Poses curtas de efeito quando não há animação publicada.
4. **Instâncias.** `Motor6D` do próprio personagem.
5. **Onde criar.** R6: dentro de `Torso` e `HumanoidRootPart`. R15: em cada parte do corpo.
6. **Propriedades que você muda.** `Transform`, e só ela.
7. **Valores para começar.** Antecipação 0.12 s, golpe 0.06 s, segura 0.15 s, volta 0.3 s.
8. **Código.** 
   ```lua
   RunService.PreSimulation:Connect(function()
   	junta.Transform = CFrame.Angles(math.rad(-90), 0, 0)
   end)
   ```
9. **Como testar.** Nos dois bonecos do laboratório, R6 e R15.
10. **Erros comuns.** Mudar `C0` e nunca devolver. Escrever em `Heartbeat` e nada acontecer.
11. **Como consertar.** `Transform` volta sozinha quando você para. Escreva em `PreSimulation`, que roda depois da animação.
12. **Combina com.** Rastro na mão, corte no mesmo instante do quadro rápido.
13. **Como deixar leve.** `Corpo.luau` já traduz a mesma pose para R6 e R15.

### Rede e dano

1. **O que é.** Quem faz o quê: o servidor confere e aplica, cada cliente desenha.
2. **Por que existe.** Se o cliente decidir o dano, qualquer trapaceiro mata todo mundo.
3. **Quando usar.** Todo golpe de verdade.
4. **Instâncias.** `RemoteEvent` em `ReplicatedStorage`.
5. **Onde criar.** `CombateLab.server.luau` escuta; `Laboratorio.client.luau` pede.
6. **Propriedades que você muda.** Recarga, alcance, tamanho da caixa, momento do dano.
7. **Valores para começar.** Em `Config.Golpes`: `t` 0.2 · `frente` 5 · `comprido` 9 · `largo` 11 · `dano` 8.
8. **Código.** 
   ```lua
   remoto.OnServerEvent:Connect(function(player, tipo, id)
   	local ficha = type(id) == "string" and Config.Efeitos[id]
   	if not ficha or os.clock() < (livre[player] or 0) then
   		return -- desconhecido ou em recarga
   	end
   	livre[player] = os.clock() + ficha.Recarga
   end)
   ```
9. **Como testar.** Studio > Test > 2 jogadores. Aperte sem parar: só pode sair um por recarga.
10. **Erros comuns.** Mandar o dano pelo remote. Criar partículas no servidor.
11. **Como consertar.** O cliente manda só **qual** golpe. O servidor sabe o dano.
12. **Combina com.** Quem ataca desenha na hora, sem esperar. Os outros recebem o aviso.
13. **Como deixar leve.** Uma mensagem por golpe, nunca por quadro. Efeito que pode se perder: `UnreliableRemoteEvent`.

### Som

1. **O que é.** Camadas curtas: ar, batida e grave.
2. **Por que existe.** Metade do peso de um golpe é som.
3. **Quando usar.** Todo golpe. Aura, só um toque ao vestir.
4. **Instâncias.** `Sound` dentro de uma peça (o volume cai com a distância).
5. **Onde criar.** No corpo do personagem. Aqui: a lista `Sons` de cada efeito em `Config`.
6. **Propriedades que você muda.** `SoundId`, `Volume`, `PlaybackSpeed`, `RollOffMaxDistance`.
7. **Valores para começar.** Volume 0.4 a 0.7. `PlaybackSpeed` com sorteio de 5% para não cansar.
8. **Código.** 
   ```lua
   som.PlaybackSpeed = 1.1 * sorte:NextNumber(0.95, 1.05)
   som:Play()
   ```
9. **Como testar.** Feche os olhos: dá para saber quando acertou?
10. **Erros comuns.** O som começa atrasado. Sem permissão para o jogo.
11. **Como consertar.** Atraso: pule o silêncio do começo com `TimePosition`. Permissão: use som público da biblioteca ou enviado por você.
12. **Combina com.** O momento do dano.
13. **Como deixar leve.** Apague depois de tocar. Limite quantos tocam juntos.

### Limpeza e reaproveitamento

1. **O que é.** Uma lista de tudo o que o efeito criou, apagada de uma vez.
2. **Por que existe.** O que sobra não aparece, só vai travando o jogo.
3. **Quando usar.** Em todo efeito, desde o primeiro dia.
4. **Instâncias.** Nenhuma: é uma tabela com uma função.
5. **Onde criar.** `Escopo.luau`.
6. **Propriedades que você muda.** O que entra na lista: peças, conexões e funções.
7. **Valores para começar.** Tudo que você criar passa por `ctx` ou por `ctx.escopo:guarda(...)`.
8. **Código.** 
   ```lua
   local escopo = Escopo.novo()
   escopo:guarda(peca)
   escopo:guarda(sinal:Connect(f))
   escopo:limpa()
   ```
9. **Como testar.** Toque 20 vezes e pare no meio. O rodapé do painel precisa voltar a zero.
10. **Erros comuns.** Limpar só no fim da linha do tempo. O personagem morre no meio e tudo fica.
11. **Como consertar.** Limpe em quatro casos: fim, parada, personagem sumiu e erro no código.
12. **Combina com.** `Tocador.luau`, que faz os quatro.
13. **Como deixar leve.** Peça muito usada volta para o estoque em vez de ser apagada, com limite de 48 por forma.

# NÍVEL 7: PENSAR COMO ARTISTA

**A linha do tempo de um golpe**

| Fase | Tempo | O que o jogador sente |
|---|---|---|
| Antecipação | 0.1 a 0.4 s | "vem coisa" |
| Carga | 0 a 1 s | "é forte" |
| Soltura | 0.03 a 0.08 s | "foi" |
| Impacto | 0.05 a 0.15 s, com pausa | "acertou" |
| Resíduo | 0.3 a 2 s | "olha o estrago" |
| Limpeza | até 1 s | a tela fica livre para o próximo |

Aura: ativação → formação → parada → reação ao movimento → desativação.

**Oito princípios**

1. **Uma forma principal.** Aperte os olhos: dá para dizer o que é? Se não, tire coisas.
2. **Contraste de tempo.** Devagar e depois muito rápido. Tudo rápido parece nada.
3. **Três valores.** Um escuro, um médio e um claro. O claro ocupa no máximo 20%.
4. **Brilho é tempero.** O branco puro dura menos de 0.1 s.
5. **Assimetria.** Tamanhos, ângulos e tempos levemente diferentes.
6. **O corpo manda.** O efeito sai de onde o movimento aponta.
7. **O jogo vem antes.** Ninguém pode sumir atrás do efeito por mais de 0.2 s.
8. **Cada efeito tem um truque só dele.** Aqui: ritmo de música, capa de constelação, onda no chão, boca de vidro, casulo que racha.

**Força do efeito (níveis 1 a 5)**

| Nível | Exemplo | Peças | Partículas vivas | Luzes | Câmera |
|---|---|---|---|---|---|
| 1 | toque, passo | 0 a 3 | até 10 | 0 | não |
| 2 | golpe comum, aura simples | até 25 | até 25 | 0 | não |
| 3 | habilidade | até 75 | até 50 | 1 | tremor leve |
| 4 | especial, aura rara | até 120 | até 80 | 1 | tremor |
| 5 | transformação | até 120 | até 120 | 2 | cena |

**Por estilo**

| Estilo | Forma | Cor | Movimento | Evite |
|---|---|---|---|---|
| Brainrot e simulador | redonda e fofa | chapada, viva | pulinho com amasso | brilho e fumaça |
| Aura rara (RNG) | geometria exata | 2 cores mais o escuro | lento e contínuo | cobrir o corpo |
| Espada | arco fino e pontudo | escuro, cor e claro | 1 quadro rápido, depois segura | partícula demais |
| Poder de luta | matéria pesada: pedra, vidro | material com uma cor quente | sobe, trava, quebra | magia sem peso |
| Fantasia e anime | silhueta grande | uma cor do herói | espera longa, soltura curta | copiar golpe famoso |
| Ambiente | repetida e discreta | a do cenário | lento | chamar atenção |
| Cinema | uma ideia por tomada | muda junto com a história | cortes no impacto | câmera presa |

**Projeto final:** faça o seu usando `4-METODO.md`. O modelo pronto é `Efeitos/SeisPecados.luau`, feito a partir de uma frase.
