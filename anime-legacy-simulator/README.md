# Anime Legacy Simulator (Roblox / Luau)

Simulador de anime: o jogador treina para aumentar o **Ki**, gira a roleta (Gacha) para despertar **Poderes/Auras**,
usa a **Skill** do poder (tecla E ou F), derrota **inimigos e bosses** para ganhar **Ienes** e faz **Rebirth** para
liberar novas **ilhas**.

> **Status:** o código desta pasta foi conferido fora do Roblox, com o analisador oficial do Luau e um teste da
> configuração e da formatação de números. **Ainda não foi aberto no Roblox Studio.** Confira no Studio seguindo
> este guia.

Entrega em partes:
- **Parte 1 e Parte 2:** prontas (este arquivo e `src/ReplicatedStorage/Modules`).
- **Parte 3 e Parte 4:** depois da sua confirmação.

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
└── EnemyTemplates               (Folder — OPCIONAL)
    └── Bandido ...              (Model com Humanoid + HumanoidRootPart, nome = Id do inimigo)

ServerScriptService
├── DataManager                  (ModuleScript — Parte 3)
├── CombatAndTrainServer         (Script — Parte 3)
└── GachaAndRebirthServer        (Script — Parte 3)

StarterPlayer
└── StarterPlayerScripts
    └── ClientController         (LocalScript — Parte 4)

StarterGui
└── MainHUD                      (ScreenGui — montagem na Parte 4)
```

Sem modelo em `ServerStorage > EnemyTemplates`, o servidor monta sozinho um boneco simples (R6 de blocos) com o
tamanho e a cor de `GameConfig.Enemies`. Para usar modelos próprios, crie um rig no **Avatar > Rig Builder**, dê a ele
o nome do Id (por exemplo `Bandido`) e coloque na pasta.

### 1.2 Remotes: criar em `ReplicatedStorage > Remotes`

| Nome | Tipo | Direção | Argumentos | Para quê |
|---|---|---|---|---|
| `TrainRequest` | RemoteEvent | cliente → servidor | (nenhum) | um treino manual de Ki |
| `AttackRequest` | RemoteEvent | cliente → servidor | `enemy: Model` | golpe num inimigo |
| `SkillRequest` | RemoteEvent | cliente → servidor | (nenhum) | Skill do poder equipado (dano em área em volta do jogador) |
| `SetAutoTrain` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Train |
| `SetAutoFarm` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Farm |
| `TeleportRequest` | RemoteEvent | cliente → servidor | `islandId: string` | viajar para uma ilha liberada |
| `DamageIndicator` | RemoteEvent | servidor → cliente | `position: Vector3, amount: number, isSkill: boolean` | número de dano flutuante |
| `PowerEffect` | RemoteEvent | servidor → todos | `player: Player, powerId: string, kind: string` | efeito da Skill/aura nos clientes |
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
| Model do inimigo | `EnemyId` | string | Id em GameConfig.Enemies |
| Model do inimigo | `IsBoss` | boolean | mostra a barra de boss |

Também é o servidor que cria o `leaderstats` (Ki, Ienes, Rebirths), com os números já formatados.

### 1.4 Configurações do jogo

1. **File > Publish to Roblox** (o DataStore só funciona num jogo publicado).
2. **Game Settings > Security > Enable Studio Access to API Services**: liga o DataStore no Play do Studio.
3. Em **Workspace**, deixe `StreamingEnabled` desligado nesta base. Os inimigos e portais precisam existir no cliente
   para a mira e o Auto-Farm. Com streaming ligado, as partes longe do jogador não chegam ao cliente.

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
