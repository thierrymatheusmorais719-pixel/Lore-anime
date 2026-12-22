# Anime Legacy Simulator (Roblox / Luau)

Simulador de anime: o jogador treina para aumentar o **Ki**, gira a roleta (Gacha) para despertar **Poderes/Auras**,
usa a **Skill** do poder (tecla E ou F), derrota **inimigos e bosses** para ganhar **Ienes** e faz **Rebirth** para
liberar novas **ilhas**.

Sistemas de combate (tudo decidido no servidor):
- **Combo:** golpes seguidos dentro de 1,6 s somam +3% de dano cada, até +75%.
- **Crítico:** 12% de chance de dano x2,5, com o número vermelho "CRÍTICO".
- **Despertar (Q):** cada acerto enche a energia. Com 100%, o jogador desperta por 15 s: dano x2, Ki x2, recarga do
  Golpe Final pela metade, aura reforçada, tela tingida e cut-in de anime.
- **Golpe Final (R):** um raio em linha na direção da câmera, com nome e recarga próprios por poder. Por exemplo,
  "Lança do Trovão" tem 56 studs de alcance e dano x13.
- **Boss:**
  - marca um círculo vermelho no chão e, 1,4 s depois, dá uma pancada que empurra quem estiver dentro;
  - abaixo de 50% de vida, fica enfurecido: pega fogo, anda mais rápido e ataca mais vezes.
- **Poder Secreto (0,5%):** "Vazio Celeste".

> **Status:** as 4 partes estão escritas. **Nada disto foi aberto no Roblox Studio ainda.** O código foi
> conferido fora do Roblox de três jeitos:
> - o analisador oficial do Luau;
> - uma checagem de nomes de classes, propriedades e Enums contra o dump oficial da API do Roblox;
> - 119 cenários rodando os scripts reais num simulador (veja "Testes fora do Studio").
>
> As imagens em [`preview/`](preview) foram geradas por esse simulador e desenhadas com three.js. **Não são
> capturas do Roblox:** a luz, os materiais e o avatar são aproximações.

Entrega em partes:
- **Parte 1 e Parte 2:** arquitetura e ModuleScripts de configuração.
- **Parte 3:** `DataManager`, `CombatAndTrainServer`, `GachaAndRebirthServer` (+ `MapBuilder`, mapa inicial opcional).
- **Parte 4:** `ClientController` e o guia de montagem da HUD.

![As cinco skins, modeladas no Blender](preview/12_skins.png)

![Prévia: Golpe Final com cut-in de anime, desperto](preview/09_golpe_final.png)

| Golpe Final (visto de lado) | Arena do boss: aviso da pancada |
|---|---|
| ![](preview/11_raio_lateral.png) | ![](preview/10_boss_arena.png) |

---

## PARTE 1 — Arquitetura e configuração no Roblox Studio

### 1.1 Árvore do Explorer

```
Workspace
├── Islands                      (Folder)
│   ├── Vila                     (Folder — o nome é o Id da ilha em GameConfig.Islands)
│   │   ├── Spawn                (Part, Anchored — onde o jogador chega ao viajar para a ilha)
│   │   ├── EnemySpawns          (Folder)
│   │   │   ├── Spawn1           (Part, Anchored, CanCollide off, Transparency 1)  atributo EnemyId = "Bandido"
│   │   │   └── Spawn2 ...       (quantos quiser; um inimigo por Part)
│   │   └── Portal               (Part, Anchored)  atributo IslandId = "Floresta"   (leva para a próxima ilha)
│   ├── Floresta                 (mesma estrutura; EnemyId = "NinjaRenegado"; Portal IslandId = "Templo")
│   ├── Templo                   (mesma estrutura; EnemyId = "CapitaoEspiritual"; Portal IslandId = "Palacio")
│   └── Palacio                  (mesma estrutura; EnemyId = "BossImperador"; sem Portal)
└── Enemies                      (Folder — vazio; o servidor coloca os inimigos vivos aqui)

ReplicatedStorage
├── Modules                      (Folder)
│   ├── GameConfig               (ModuleScript — Parte 2)
│   └── NumberFormat             (ModuleScript — Parte 2)
└── Remotes                      (Folder — ver 1.2)

ServerStorage
├── EnemyTemplates               (Folder — skins dos inimigos, importadas de modelos/; ver 1.5)
│   └── Bandido, NinjaRenegado, CapitaoEspiritual, BossImperador
└── PlayerSkins                  (Folder — OPCIONAL)
    └── Heroi

ServerScriptService
├── DataManager                  (ModuleScript — Parte 3)
├── CombatAndTrainServer         (Script — Parte 3)
├── GachaAndRebirthServer        (Script — Parte 3)
├── EnemyRig                     (ModuleScript — monta as skins importadas: juntas, detalhes, Neon)
├── PlayerSkin                   (Script — opcional: todos jogam com a skin Heroi)
├── LightingSetup                (Script — opcional: céu de fim de tarde, Bloom, SunRays, nuvens e oceano de Terrain)
└── MapBuilder                   (Script — opcional: monta as 4 ilhas se Workspace.Islands não existir)

StarterPlayer
└── StarterPlayerScripts
    ├── ClientController         (LocalScript — Parte 4)
    └── EnemyAnimator            (LocalScript — anima os inimigos: respiração, passada, pancada do boss)

StarterGui
└── MainHUD                      (ScreenGui — montagem na Parte 4)
```

**Sem as skins importadas, os inimigos aparecem como bonecos de blocos.** Veja a seção 1.5. Também dá para usar um rig
próprio: crie no **Avatar > Rig Builder**, dê a ele o nome do Id (por exemplo `Bandido`) e coloque na pasta.

### 1.2 Remotes: criar em `ReplicatedStorage > Remotes`

| Nome | Tipo | Direção | Argumentos | Para quê |
|---|---|---|---|---|
| `TrainRequest` | RemoteEvent | cliente → servidor | (nenhum) | um treino manual de Ki |
| `AttackRequest` | RemoteEvent | cliente → servidor | `enemy: Model` | golpe num inimigo |
| `SkillRequest` | RemoteEvent | cliente → servidor | (nenhum) | Skill do poder equipado (dano em área em volta do jogador) |
| `SetAutoTrain` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Train |
| `SetAutoFarm` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Farm |
| `TeleportRequest` | RemoteEvent | cliente → servidor | `islandId: string` | viajar para uma ilha liberada |
| `AwakenRequest` | RemoteEvent | cliente → servidor | (nenhum) | Despertar (só com a energia cheia) |
| `UltimateRequest` | RemoteEvent | cliente → servidor | `direction: Vector3` | Golpe Final (a direção é achatada e validada; inválida = frente do personagem) |
| `DamageIndicator` | RemoteEvent | servidor → cliente | `position: Vector3, amount: number, kind: "hit"/"skill"/"ult", crit: boolean` | número de dano flutuante |
| `PowerEffect` | RemoteEvent | servidor → todos | `player: Player?, powerId: string, kind: string, position: Vector3?, extra: Vector3?` | efeitos: Hit, Skill, Ultimate, Awaken, BossSlam, BossRage, Rebirth… |
| `Notify` | RemoteEvent | servidor → cliente | `text: string, color: Color3?` | avisos na tela |
| `SpinGacha` | RemoteFunction | cliente → servidor | (nenhum) | gira a roleta; devolve o resultado |
| `RequestRebirth` | RemoteFunction | cliente → servidor | (nenhum) | faz Rebirth; devolve `{ ok, message }` |
| `UnlockIsland` | RemoteFunction | cliente → servidor | `islandId: string` | compra a ilha com Ienes; devolve `{ ok, message }` |

O servidor confere cada argumento (tipo, valor, distância, cooldown). Se faltar algum Remote, o servidor cria e
avisa no Output. Mesmo assim, crie todos para o Explorer ficar igual ao desta lista.

### 1.3 Atributos (Attributes)

**Criar à mão** (Properties > Attributes > `+`):

| Onde | Atributo | Tipo | Exemplo |
|---|---|---|---|
| cada Part dentro de `Islands/<Ilha>/EnemySpawns` | `EnemyId` | string | `Bandido` |
| cada `Portal` | `IslandId` | string | `Floresta` |

**Criados pelo servidor** (não crie; a lista é para você saber o que existe):

| Onde | Atributo | Tipo | Significado |
|---|---|---|---|
| Player | `Ki`, `Yen`, `Rebirths` | number | valores atuais (a HUD lê daqui) |
| Player | `EquippedPower` | string | Id do poder equipado |
| Player | `UnlockedIslands` | string | Ids separados por vírgula, ex. `Vila,Floresta` |
| Player | `AutoTrain`, `AutoFarm` | boolean | estado dos automáticos |
| Player | `SkillReadyAt` | number | horário do servidor em que a Skill volta (para a barra de recarga) |
| Player | `UltimateReadyAt` | number | horário do servidor em que o Golpe Final volta |
| Player | `Combo` | number | acertos seguidos (a HUD mostra "12 HITS") |
| Player | `Energy` | number | energia do Despertar (0 a 100) |
| Player | `Awakened`, `AwakenedUntil` | boolean, number | Despertar ativo e até quando |
| Model do inimigo | `Enraged` | boolean | boss enfurecido (abaixo de 50% de vida) |
| Model do inimigo | `EnemyId` | string | Id em GameConfig.Enemies |
| Model do inimigo | `IsBoss` | boolean | mostra a barra de boss |

Também é o servidor que cria o `leaderstats` (Ki, Ienes, Rebirths), com os números já formatados.

### 1.4 Configurações do jogo

1. **File > Publish to Roblox** (o DataStore só funciona num jogo publicado).
2. **Game Settings > Security > Enable Studio Access to API Services**: liga o DataStore no Play do Studio.
3. **Lighting > Technology = Future** (ou ShadowMap). Essa propriedade **não pode ser mudada por script**, então o
   `LightingSetup` não consegue fazer isso. Com `Future`, as lanternas, braseiros e cristais iluminam o chão.
4. Em **Workspace**, deixe `StreamingEnabled` desligado nesta base. Os inimigos e portais precisam existir no cliente
   para a mira e o Auto-Farm. Com streaming ligado, as partes longe do jogador não chegam ao cliente.

### 1.5 Skins (modelos 3D)

A pasta [`modelos/`](modelos) tem cinco personagens originais feitos no Blender, com a textura dentro do arquivo:

| Arquivo | Quem é | Onde colocar no Studio |
|---|---|---|
| `Bandido.glb` | inimigo da Vila | `ServerStorage > EnemyTemplates` |
| `NinjaRenegado.glb` | inimigo da Floresta | `ServerStorage > EnemyTemplates` |
| `CapitaoEspiritual.glb` | inimigo do Templo | `ServerStorage > EnemyTemplates` |
| `BossImperador.glb` | boss do Palácio | `ServerStorage > EnemyTemplates` |
| `Heroi.glb` | jogador (opcional) | `ServerStorage > PlayerSkins` |

Para cada arquivo:
1. No Studio, abra **Import 3D** e escolha o `.glb`. Mantenha as malhas separadas (não use "Merge Meshes" nem importe
   como uma malha só) e deixe o tipo de rig em **No Rig**.
2. Confira se o Model tem o nome do arquivo (por exemplo `Bandido`) e arraste-o para a pasta da tabela.

Não é preciso criar juntas, Humanoid nem ajustar tamanho ou direção: o `EnemyRig` faz isso ao iniciar o jogo, usando a
malha `Raiz` como referência. Se faltar alguma malha, ele avisa no Output e usa o boneco de blocos.

Para mudar o visual, edite [`tools/blender/skins.py`](tools/blender/skins.py) e rode `python tools/blender/build_skins.py`
(precisa de `pip install bpy pillow`).

---

## PARTE 2 — ModuleScripts de configuração (ReplicatedStorage > Modules)

- [`GameConfig`](src/ReplicatedStorage/Modules/GameConfig.luau): raridades, poderes/auras (chance, multiplicador de
  Ki, cor da aura, Skill com cooldown, dano e raio), ilhas, inimigos/bosses (vida, Ienes, Ki recomendado, respawn),
  treino, combate, Gacha, Rebirth (custo progressivo e multiplicador), sons e nome do DataStore. Também traz as
  funções de busca e `validate()`, que o servidor roda ao iniciar.
- [`NumberFormat`](src/ReplicatedStorage/Modules/NumberFormat.luau): `short(1500) = "1.5K"`, até `Dc` (10^33).
  Também tem `commas(1234567) = "1,234,567"`.

Para adicionar um poder novo, acrescente uma entrada em `GameConfig.Powers` e ajuste as chances para a soma
continuar 100. Para um inimigo novo, acrescente em `GameConfig.Enemies` e ponha uma Part com o atributo
`EnemyId` na pasta `EnemySpawns` da ilha.

Os sons usam caminhos internos do Roblox (`rbxasset://sounds/...`), que existem em qualquer instalação do Studio.
Para usar sons seus, troque por `rbxassetid://<id>`.

---

## PARTE 3 — Servidor (ServerScriptService)

Copie cada arquivo para o objeto de mesmo nome. O tipo do objeto está no nome do arquivo: `.server.luau` é um
**Script** e `.luau` sem sufixo é um **ModuleScript**.

| Arquivo | Objeto no Studio | O que faz |
|---|---|---|
| [`DataManager.luau`](src/ServerScriptService/DataManager.luau) | ModuleScript `DataManager` | Veja abaixo. |
| [`CombatAndTrainServer.server.luau`](src/ServerScriptService/CombatAndTrainServer.server.luau) | Script `CombatAndTrainServer` | Treino e combate (veja abaixo). |
| [`GachaAndRebirthServer.server.luau`](src/ServerScriptService/GachaAndRebirthServer.server.luau) | Script `GachaAndRebirthServer` | Gacha, Rebirth e ilhas (veja abaixo). |
| [`MapBuilder.server.luau`](src/ServerScriptService/MapBuilder.server.luau) | Script `MapBuilder` (opcional) | Monta as 4 ilhas (veja abaixo). |

**DataManager** cuida do salvamento:
- Lê e salva no DataStore com `pcall` e 3 tentativas, mais autosave e `BindToClose`.
- Guarda Ki, Ienes, Rebirths, poder equipado, poderes obtidos, ilhas liberadas e abates.
- Se a leitura falhar, o jogador joga com um perfil temporário que **não** é salvo, para nunca apagar o
  progresso real.
- Espelha os valores em Attributes e no `leaderstats`, com os números formatados.

**CombatAndTrainServer** cuida do treino e do combate:
- Treino com cooldown e Auto-Treino.
- Nascimento e IA simples dos inimigos.
- Golpe com distância e cooldown conferidos no servidor.
- Skill em área com recarga por poder.
- Recompensas e renascimento dos inimigos.
- O Auto-Farm do lado do servidor.

**GachaAndRebirthServer** cuida do Gacha, do Rebirth e das ilhas:
- Roleta com peso, sorteada no servidor.
- Aura com ParticleEmitter, Highlight e PointLight.
- Anúncio das raridades altas.
- Rebirth com custo progressivo.
- Compra de ilhas, viagem e Portais.

**MapBuilder** monta as 4 ilhas: chão, Spawn, pontos de inimigos e Portais. Só age se `Workspace.Islands`
**não** existir: com o seu mapa no lugar, ele não faz nada. Cada ilha tem uma base de rochas, pedras flutuando em
volta e lanternas com luz ao longo do caminho, além da decoração do tema:

| Ilha | Decoração |
|---|---|
| Vila | cerejeiras com pétalas caindo |
| Floresta | bambus, uma árvore anciã e vaga-lumes |
| Templo | cristais com luz e um orbe espiritual com partículas |
| Palácio | braseiros com `Fire`, estandartes, obeliscos com runas e brasas subindo |

**LightingSetup** (opcional) monta o visual de fim de tarde:
- `Atmosphere`, `Bloom`, `SunRays`, `ColorCorrection`, `DepthOfField` e `Clouds`;
- um oceano de água do Terrain, preenchido aos poucos com `FillBlock`.

Se você já tem a sua iluminação, não copie este script.

**Segurança (anti-exploit):**
- O cliente só *pede* as ações. Quem decide o Ki, os Ienes, o dano, o sorteio e o Rebirth é o servidor.
- Cada pedido tem cooldown por jogador no servidor:

  | Pedido | Cooldown |
  |---|---|
  | treino | 0,25 s |
  | golpe | 0,35 s |
  | Skill | 4 a 8 s |
  | Golpe Final | 20 a 30 s (metade se desperto) |
  | Gacha | 1,5 s |
  | Rebirth | 3 s |
  | viagem | 2 s |

- Combo, crítico, energia e Despertar são calculados e guardados só no servidor. O cliente apenas lê os Attributes.
- Os argumentos são validados:
  - o alvo precisa ser um inimigo vivo da pasta `Enemies` e estar dentro do alcance;
  - booleanos precisam ser booleanos;
  - o id da ilha precisa existir e estar liberado.
- A física dos inimigos fica com o servidor (`SetNetworkOwner(nil)`), então o cliente não consegue puxar nem
  teleportar NPCs.
- A vida real do inimigo fica numa tabela do servidor; o `Humanoid` do NPC não recebe dano.

---

## PARTE 4 — Cliente e HUD

### 4.1 ClientController (LocalScript)

Copie [`ClientController.client.luau`](src/StarterPlayerScripts/ClientController.client.luau) para um **LocalScript**
chamado `ClientController` em `StarterPlayer > StarterPlayerScripts`. Ele cuida de:

- **Entrada:**
  - clique ou toque golpeia o inimigo sob o cursor (ou o mais perto no alcance);
  - **E** ou **F** usam a Skill;
  - **R** solta o Golpe Final na direção da câmera;
  - **Q** desperta;
  - os botões da HUD chamam os Remotes.
- **Juice:**
  - números de dano flutuantes: os da Skill são dourados, os do Golpe Final azuis e os críticos vermelhos, com
    "CRÍTICO";
  - **Golpe Final:**
    - esfera carregando, depois um raio Neon com casca de ForceField, anéis ao longo do caminho e explosão na
      ponta;
    - flash de tela e **cut-in de anime**: faixa inclinada com linhas de velocidade e o nome do golpe;
  - **Despertar:** coluna de luz, cut-in, `ColorCorrectionEffect` local na câmera e borda colorida na tela;
  - contador de combo ("12 HITS · +36% dano");
  - barra de energia (vira o botão "DESPERTAR! [Q]" quando enche) e botão do Golpe Final com recarga;
  - pancada do boss: onda vermelha. Quem estiver dentro é empurrado pelo próprio cliente, que é dono da física do
    personagem.
  - tremor de câmera leve via `Humanoid.CameraOffset`;
  - sons locais e partículas de golpe;
  - onda de choque e esfera da Skill na cor do poder;
  - coluna de luz no Rebirth;
  - "+Ki" subindo da barra de Ki;
  - roleta do Gacha passando pelos nomes;
  - avisos no topo da tela.
- **Auto-Farm:** anda até o inimigo mais perto. Quem ataca é o servidor, com o mesmo cooldown do clique.

### 4.2 Montagem da HUD no StarterGui

**Atalho:** se você não montar nada, o `ClientController` cria a HUD inteira sozinho (é a que aparece nas imagens).
Para montar a sua no Studio e mudar o visual, siga os passos abaixo. Os scripts acham cada elemento **pelo nome**, em
qualquer profundidade dentro de `MainHUD`. O que faltar é criado com o visual padrão.

1. Em **StarterGui**, crie uma **ScreenGui** chamada `MainHUD`. Desligue `ResetOnSpawn` e deixe `ZIndexBehavior =
   Sibling`.
2. **Painel de status** (canto superior esquerdo):
   - Crie um **Frame** `StatsFrame` com Position `{0,16},{0,16}`, Size `{0,250},{0,220}`, BackgroundTransparency 1
     e um **UIListLayout** (Padding 8, SortOrder LayoutOrder).
   - Dentro dele, um **Frame** por linha, com 40 px de altura, cor `24,22,40`, **UICorner** 20 e **UIStroke**
     preto de 3.
   - Em cada linha, um **TextLabel** com estes nomes exatos: `KiLabel`, `YenLabel`, `RebirthLabel` e
     `PowerLabel`. Use TextScaled, fonte FredokaOne e um **UITextSizeConstraint** com MaxTextSize 24.
   - Por fim, um **Frame** `RebirthBar` (22 px de altura) com um **Frame** filho `Fill`, que é a barra (Size
     `{0,0},{1,0}`), e um **TextLabel** filho `Text`.
3. **Barra de botões** (embaixo, no centro):
   - Crie um **Frame** `ButtonsFrame` com AnchorPoint `0.5,1`, Position `{0.5,0},{1,-16}`, Size `{0,830},{0,64}` e
     um **UIListLayout** horizontal, centralizado, com Padding 10.
   - Dentro, crie seis **TextButton** de 128×60: `TrainButton` ("Treinar"), `SpinButton` ("Girar ¥500"),
     `AutoTrainButton`, `AutoFarmButton`, `RebirthButton` e `IslandsButton`.
   - Sugestão de visual: UICorner 12, UIStroke de 3, UIGradient branco → cinza (90°) e UITextSizeConstraint 28.
     Os botões Auto ficam verdes quando ligados (o script troca a cor).
4. **Skill, Golpe Final e Despertar:**
   - Crie um **TextButton** `SkillButton` de 96×96 com AnchorPoint `1,1`, Position `{1,-24},{1,-24}` e
     UICorner `{0.5,0}`.
   - Dentro dele, um **Frame** `Cooldown` com AnchorPoint `0,1`, Position `{0,0},{1,0}`, fundo preto e
     transparência 0,45. É a sombra da recarga.
   - Fora do botão, um **TextLabel** `SkillName` acima dele.
   - Um **TextButton** `UltimateButton` de 84×84 à esquerda da Skill, com o seu próprio **Frame** `Cooldown`.
   - Um **TextButton** `AwakenButton` de 260×26 acima dos botões. Dentro dele, um **Frame** `Fill` (a barra de
     energia) e um **TextLabel** `Text`.
   - Um **TextLabel** `ComboLabel` no meio da direita. Um **TextLabel** `ComboSub` no mesmo pai mostra o bônus.
5. **Avisos:** um **TextLabel** `NotifyLabel` no topo, com AnchorPoint `0.5,0`, Position `{0.5,0},{0,18}` e Size
   `{0,620},{0,34}`.
6. **Gacha:**
   - Crie um **Frame** `GachaFrame` no centro, de 420×170, com `Visible = false`.
   - Dentro, crie os **TextLabel** `Title`, `ResultLabel` (o nome grande do poder), `RarityLabel` e `InfoLabel`.
7. **Ilhas:**
   - Crie um **Frame** `IslandsFrame` no centro, de 460×330, com `Visible = false`.
   - Dentro, crie um **TextLabel** `Title`, um **Frame** `List` com UIListLayout (o script cria uma linha por
     ilha) e um **TextButton** `Close`.

Imagens da HUD, geradas pela prévia:

| Luta | Golpe Final | Boss | Gacha | Ilhas |
|---|---|---|---|---|
| ![](preview/01_luta.png) | ![](preview/09_golpe_final.png) | ![](preview/10_boss_arena.png) | ![](preview/02_gacha.png) | ![](preview/03_ilhas_menu.png) |

| Mapa | Vila | Floresta | Templo | Palácio (boss) |
|---|---|---|---|---|
| ![](preview/04_mapa.png) | ![](preview/05_vila.png) | ![](preview/07_floresta.png) | ![](preview/06_templo.png) | ![](preview/08_palacio.png) |

---

## Testes fora do Studio

Ferramentas em [`tools/`](tools):

- `python3 tools/lint.py <luau-analyze>`: roda o analisador oficial do Luau. Os avisos que só aparecem por faltarem
  as definições do Roblox são filtrados.
- `python3 tools/api_check.py <API-Dump.json>`: confere Enums, propriedades e métodos contra o dump da API
  ([Roblox-Client-Tracker](https://github.com/MaximumADHD/Roblox-Client-Tracker)).
- `python3 tools/run_sim.py <luau>`: roda os scripts **reais** de `src/` num simulador com relógio virtual, com
  DataStore em memória e física mínima. Executa os 119 cenários de [`tools/sim_scenarios.luau`](tools/sim_scenarios.luau):
  - treino e autoclicker;
  - golpe de longe e alvos falsos;
  - recompensas e renascimento;
  - recarga da Skill e Auto-Farm;
  - combo, críticos e a taxa de crítico em 400 golpes;
  - Despertar: recusado sem energia, dano x2, Ki x2 e fim no tempo certo;
  - Golpe Final:
    - acerta só quem está dentro do raio;
    - respeita a recarga;
    - não quebra com uma direção inválida (texto ou NaN);
  - boss: pancada com aviso e fúria abaixo de 50%;
  - Gacha: cobrança, cooldown e a distribuição de 3000 giros contra as chances;
  - Rebirth;
  - ilhas e portais;
  - salvamento, e o DataStore fora do ar;
  - a HUD do cliente.
- `python3 tools/run_sim.py <luau> tools/sim_skins.luau`: 31 cenários das skins, com as medidas reais dos `.glb`: montagem
  com o modelo girado ou em outra escala, skin incompleta, animação de andar e braços do boss na pancada.
- `python3 tools/preview/make_preview.py <luau> <node_modules>`: gera as imagens de `preview/`. Precisa de
  three.js, das fontes do @fontsource e do Playwright.

O simulador **não é o Roblox**: não tem renderização, colisão de verdade, rede, replicação nem o motor de física.
Ainda é preciso testar no Studio, de preferência com **Test > Start** usando 2 jogadores.
