# Auditoria de clean code e arquitetura

> **Snapshot histórico (15/12/2026):** números de testes, achados e recomendações referem-se ao estado do projeto nessa data e não refletem as sprints/correções posteriores.

**Data:** 15/12/2026  
**Branch:** `dev-auditoria-arquitetura` (criada a partir de `dev` em `e0a0e71`)  
**Escopo:** todo o código-fonte, cenas, ferramentas e testes do projeto Bazooka (Godot 4.8, GDScript).

> Esta auditoria é complementar à [auditoria de segurança, performance e estabilidade](auditoria.md): o foco aqui é legibilidade, coesão, acoplamento, duplicação, nomenclatura, organização de módulos e facilidade de manutenção/evolução. Nenhuma regra de negócio ou funcionalidade foi alterada.

## 1. Resumo executivo

Foram identificados **10 pontos de clean code/arquitetura** (0 críticos, 4 médios e 6 baixos/recomendações). Os quatro problemas de maior impacto foram corrigidos com refatorações seguras e cobertos pela suíte existente + novos testes:

1. **Configuração de layout, posicionamento e caminhos de cena duplicados** em vários scripts, com números mágicos e constantes de cor mortas → centralizados em `GameConfig`.
2. **Reconhecimento de swipe acoplado e duplicado em `game.gd`** → extraído para a classe pura `SwipeDetector`, testável isoladamente.
3. **Camadas de paralaxe em `Dictionary` não tipado com chaves string mágicas** → classe interna tipada `BackgroundLayer`.
4. **Identificadores de obstáculos como strings mágicas (41 ocorrências) e configuração de tanques em `if/elif`** → constantes canônicas em `ObstacleTypes` e configuração data-driven (`TANK_TYPES`).

**Validação:** todas as funcionalidades preservadas; **200 verificações de fumaça** e **8 verificações de estresse** passando; cenas `main_menu.tscn` e `game.tscn` executadas headless por 120 frames sem erros/avisos.

## 2. Metodologia

- Revisão manual de todos os scripts, cenas, `project.godot`, ferramentas e testes.
- Mapa de dependências e responsabilidades por módulo.
- Busca por: duplicação, números/strings mágicas, código morto, baixo coesão, alto acoplamento, nomes pouco claros, funções longas e responsabilidades misturadas.
- Refatorações incrementais preservando APIs públicas (ex.: `Obstacle.setup(type_id, ...)`, `SwipeDetector` encapsula o estado que antes ficava em `game.gd`, constantes de balanceamento intactas).
- Execução da suíte completa após cada etapa de refatoração.

## 3. Arquitetura antes × depois

| Área | Antes | Depois |
|------|-------|--------|
| Layout/config | Fórmula `view_height - margem` repetida em 6 scripts; regra X do jogador duplicada em `game.gd` e `main_menu.gd`; caminhos de cena literais em dois scripts; cores `COLOR_*` sem uso | `GameConfig.ground_y_for()`, `GameConfig.player_x_for()`, `SCENE_*`, `SKY_COLOR`; constantes mortas removidas |
| Entrada | Estado de 4 campos e lógica de limiar/direção duplicada em `_update_pointer`/`_end_pointer` dentro de `game.gd` | `SwipeDetector` (`scripts/input/swipe_detector.gd`) com API própria e testes unitários; `game.gd` só aplica a ação |
| Cenário | `_layers: Array[Dictionary]` com chaves `"name"`, `"factor"`, `"anchor"`, `"sprites"` etc. | Classe interna tipada `BackgroundLayer` com campos nomeados e `follows_ground: bool`; `Array[BackgroundLayer]` |
| Obstáculos | Strings `"rock_a"`, `"hanging"` etc. repetidas em `obstacle.gd`/`obstacle_spawner.gd`; tanques configurados em `if/elif` com vetores no call-site | `ObstacleTypes` com constantes/agrupamentos; `TANK_TYPES` data-driven; constantes nomeadas para hitbox da corda/corpo e margem dos tanques |
| Testes | 182 verificações (fumaça) + 8 (estresse) | 200 verificações (fumaça, +18 do `SwipeDetector`) + 8 (estresse) |

## 4. Achados e correções

### MÉDIOS

#### AC1 — Layout, posicionamento e caminhos de cena duplicados; código morto em `GameConfig`
- **Arquivos/local:** `scripts/core/game_config.gd`; `scripts/game/game.gd`; `scripts/ui/main_menu.gd`; `scripts/world/scrolling_background.gd`; `scripts/player/player.gd`; `scripts/game/obstacle_spawner.gd`.
- **Descrição:** `view_height - GameConfig.GROUND_BOTTOM_MARGIN` repetido em 6 lugares; regra do X do jogador (`0.16`, `150`, `260`) duplicada em `game.gd` e `main_menu.gd`; caminhos `res://scenes/*.tscn` repetidos; constantes `COLOR_CREAM`, `COLOR_GOLD`, `COLOR_DARK`, `COLOR_GREEN`, `COLOR_GREEN_LIGHT`, `COLOR_GREEN_DARK` declaradas e nunca usadas.
- **Causa provável:** configuração espalhada conforme cada módulo foi criado.
- **Impacto:** risco de divergência visual/regra entre menu e jogo; manutenção mais custosa; código morto confundindo leitura.
- **Gravidade:** MÉDIO.
- **Solução implementada:** `GameConfig` recebeu `ground_y_for()`, `player_x_for()`, `PLAYER_X_*`, `SCENE_MAIN_MENU`, `SCENE_GAME`, mantendo `VIEW_*`, `GROUND_BOTTOM_MARGIN` e `SKY_COLOR`; helpers e constantes usados em todos os módulos; cores não utilizadas removidas.
- **Validação:** suíte completa (200 verificações) + cenas headless sem erros.

#### AC2 — Detecção de swipe acoplada ao orquestrador e com lógica duplicada
- **Arquivos/local:** `scripts/game/game.gd` (`_start_pointer`, `_update_pointer`, `_end_pointer`, `_reset_pointer`) → novo `scripts/input/swipe_detector.gd`.
- **Descrição:** `game.gd` mantinha quatro variáveis de estado de ponteiro e repetia a checagem de limiar/direção em `_update_pointer` e `_end_pointer`; a regra de gesto só podia ser testada junto da cena completa.
- **Causa provável:** ausência de separação de responsabilidades (SRP) entre orquestração da partida e reconhecimento de gesto.
- **Impacto:** baixa coesão, lógica duplicada, maior chance de bug ao ajustar sensibilidade/gestos e testes menos focados.
- **Gravidade:** MÉDIO.
- **Solução implementada:** `SwipeDetector` (RefCounted) com `begin/update/end/cancel`, `enum Action { NONE, JUMP, SLIDE }`, `tracks(pointer_id)`, `is_active()`, `min_distance = 45 px`, IDs de mouse/toque encapsulados. `game.gd` delega o estado e aplica a ação em um único `_apply_swipe_action()`. Comportamento preservado: um toque = no máximo uma ação; swipe horizontal consome o gesto sem ação; soltura sem drag resolve o gesto; perda de foco cancela.
- **Validação:** +18 verificações unitárias do `SwipeDetector` no `smoke_test` + teste de integração de perda de foco.

#### AC3 — Camadas de paralaxe em `Dictionary` não tipado
- **Arquivos/local:** `scripts/world/scrolling_background.gd`.
- **Descrição:** cada camada era um `Dictionary` acessado por chaves string (`layer["name"]`, `layer["sprites"]`, `layer.offset`, `layer["base_z"]`, âncora `"ground"`/`"bottom"`).
- **Causa provável:** construção dinâmica das camadas em tempo de execução.
- **Impacto:** erros de digitação em chaves só apareceriam em runtime; menos legibilidade e sem checagem de tipos; código menos autoexplicativo.
- **Gravidade:** MÉDIO.
- **Solução implementada:** classe interna tipada `BackgroundLayer` (RefCounted) com construtor explícito e campos `name`, `texture`, `factor`, `follows_ground`, `offset_y`, `canvas`, `tile_width`, `offset`, `y`, `base_z`, `sprites: Array[Sprite2D]`; `_layers: Array[BackgroundLayer]`; parâmetro booleano `follows_ground` no lugar do enum implícito por string. *(O nome `ParallaxLayer` foi evitado por conflitar com classe nativa do Godot 4.8.)*
- **Validação:** testes de camadas/ordem de `z_index`/rolagem atualizados para propriedades tipadas; cena headless sem erros.

#### AC4 — Tipos de obstáculo como strings mágicas e configuração de tanques espalhada
- **Arquivos/local:** novo `scripts/core/obstacle_types.gd`; `scripts/game/obstacle.gd`; `scripts/game/obstacle_spawner.gd`; `tests/smoke_test.gd`.
- **Descrição:** 41 ocorrências de literais `"rock_a"`, `"rock_b"`, `"shooter"`, `"hanging"`, `"tank_drive"`, `"tank_wave"` entre scripts e testes; `setup()` de `Obstacle` usava `if/elif` para tanques passando `frames`, animação, canvas e hitbox como argumentos soltos; números como `44`, `50`, `26` e `4.0` espalhados.
- **Causa provável:** crescimento incremental por tipos sem um catálogo central.
- **Impacto:** risco de divergência/erro de digitação; adicionar um obstáculo exige editar múltiplos pontos; legibilidade reduzida.
- **Gravidade:** MÉDIO.
- **Solução implementada:** `ObstacleTypes` centraliza constantes e agrupamentos (`COMPANION_TYPES`, `SEQUENCE_GROUND_TYPES`, `ALL_TYPES`) mantendo os valores string para compatibilidade; `Obstacle` ganhou `TANK_TYPES` (dicionário data-driven com `frames`, `animation`, `canvas_size`, `hitbox_size`), constantes nomeadas (`HANGING_BODY_SIZE`, `HANGING_BODY_CENTER_Y`, `TANK_BOTTOM_MARGIN`, `FALLBACK_TYPE`) e `_setup_tank(spec)`; spawner e testes usam `ObstacleTypes` em vez de listas/strings duplicadas.
- **Validação:** todos os testes de obstáculos/spawner/estresse passam; comportamento de hitboxes e animações idêntico (valores preservados).

### BAIXOS / DÍVIDA TÉCNICA REMANESCENTE (não alterados)

#### AC5 — Estilos de botão duplicados nas cenas de UI
- **Arquivos/local:** `scenes/main_menu.tscn` e `scenes/ui/game_over.tscn`.
- **Descrição:** ambos definem manualmente sub-recursos `StyleBoxFlat` muito parecidos (`BtnGreenNormal/Hover/Pressed/Focus`, e `BtnDark*` no Game Over), com pequenas diferenças de margem/raio.
- **Impacto:** manutenção/consistência visual (risco de drift entre telas), sem impacto funcional.
- **Gravidade:** BAIXO.
- **Recomendação:** extrair um `Theme`/recursos `StyleBoxFlat` compartilhados em `assets/ui/` em uma tarefa dedicada de UI, com validação visual. Não alterado agora para evitar regressão visual/UX fora do escopo da auditoria de código.

#### AC6 — `tests/smoke_test.gd` monolítico
- **Arquivos/local:** `tests/smoke_test.gd`.
- **Descrição:** arquivo único concentra runner, helpers e todas as suítes (save, swipe, player, obstáculos, cenário, spawner, integração), passando de 850 linhas.
- **Impacto:** manutenção e navegação mais difíceis; testes de módulos diferentes acoplados no mesmo arquivo.
- **Gravidade:** BAIXO.
- **Recomendação:** dividir em `tests/suites/*.gd` com uma classe base/runner comum. Não alterado para não arriscar a cobertura existente; a suíte `SwipeDetector` já foi adicionada como função isolada e pode ser extraída primeiro.

#### AC7 — Atalhos de teclado fixos em `game.gd`
- **Arquivos/local:** `scripts/game/game.gd` → `_handle_key()`.
- **Descrição:** teclas (`Espaço`, `W`, `↑`, `S`, `↓`, `R`, `Esc`) tratadas diretamente por `keycode`, em vez de ações do `InputMap`.
- **Impacto:** dificulta remapeamento/ajustes futuros de controles; sem impacto funcional atual.
- **Gravidade:** BAIXO.
- **Recomendação:** migrar para ações do `InputMap` (`jump`, `slide`, `restart`, `menu`) mantendo os mesmos padrões atuais.

#### AC8 — Sinais do jogador sem ouvintes atuais
- **Arquivos/local:** `scripts/player/player.gd` → `jumped`, `slide_started`, `landed`.
- **Descrição:** sinais emitidos, porém nenhum nó os conecta no momento.
- **Impacto:** nenhum em runtime; podem ser úteis para áudio/partículas futuros.
- **Gravidade:** BAIXO.
- **Recomendação:** conectar quando áudio/feedback forem implementados ou remover se não forem mais necessários.

#### AC9 — `ObstacleSpawner` concentra ajuste de dificuldade e geração
- **Arquivos/local:** `scripts/game/obstacle_spawner.gd`.
- **Descrição:** constantes de balanceamento, regras de desbloqueio, formação de ondas e seleção de tipos ficam na mesma classe (~290 linhas).
- **Impacto:** coesão aceitável para o tamanho atual; pode ficar difícil de manter se surgirem modos de jogo, chefes ou novos padrões.
- **Gravidade:** BAIXO.
- **Recomendação:** se crescer, extrair catálogo de padrões/tuning (ex.: `DifficultyTuning`/`WaveBuilder`). Não alterado para não movimentar regras de balanceamento sem necessidade.

#### AC10 — Dicionários de configuração de obstáculos ainda sem tipagem forte
- **Arquivos/local:** `scripts/game/obstacle.gd` (`STATIC_TYPES`, `TANK_TYPES`).
- **Descrição:** os mapas usam `Dictionary` com chaves string (`texture`, `size`, `center`, `frames`, etc.).
- **Impacto:** legibilidade já melhor que a versão anterior, mas ainda sujeita a erro de chave em runtime.
- **Gravidade:** BAIXO.
- **Recomendação:** se novos tipos/propriedades aparecerem, migrar para recursos `.tres` ou classes internas tipadas. Não alterado agora para manter a refatoração pequena e segura.

## 5. Pontos positivos verificados

- Nomes de classes, métodos e variáveis descritivos e consistentes; comentários e docstrings em português explicando decisões.
- Separação clara de pastas por responsabilidade (`autoload`, `core`, `game`, `input`, `player`, `ui`, `world`, `tests`, `tools`, `docs`).
- Baixo acoplamento entre cenas e regras: `Obstacle`, `Player` e `ScrollingBackground` são prefabs reutilizáveis e independentes; `game.gd` coordena o fluxo.
- Constantes de balanceamento nomeadas e documentadas em `ObstacleSpawner`/`Player`.
- Boa cobertura de testes para regras de negócio, com testes de estresse e de integração.
- Ferramentas de pipeline (`tools/`) isoladas do runtime.

## 6. Testes executados

| Teste | Resultado |
|-------|-----------|
| `tests/smoke_test.tscn` | **200 verificações, 0 falhas** (182 anteriores + 18 de `SwipeDetector`) |
| `tests/stress_test.tscn` | **8 verificações, 0 falhas** (10 min simulados, 398 ondas, máx. 7 obstáculos vivos) |
| `main_menu.tscn` e `game.tscn` headless (120 frames cada) | 0 erros/avisos |
| Importação do projeto (`godot --headless --path . --import`) | Classes `SwipeDetector` e `ObstacleTypes` registradas; sem erros |

Comandos:

```bash
godot --headless --path . res://tests/smoke_test.tscn
godot --headless --path . res://tests/stress_test.tscn
```

## 7. Arquivos modificados nesta auditoria

- `scripts/core/game_config.gd` (centralização de layout/cenas; remoção de constantes mortas)
- `scripts/core/obstacle_types.gd` (novo)
- `scripts/input/swipe_detector.gd` (novo)
- `scripts/game/game.gd` (usa `SwipeDetector` e `GameConfig`)
- `scripts/game/obstacle.gd` (usa `ObstacleTypes`, `TANK_TYPES`, constantes nomeadas)
- `scripts/game/obstacle_spawner.gd` (usa `ObstacleTypes` e helpers de `GameConfig`)
- `scripts/player/player.gd` (linha do chão via `GameConfig`)
- `scripts/ui/main_menu.gd` (layout/cena via `GameConfig`)
- `scripts/world/scrolling_background.gd` (classe tipada `BackgroundLayer` e `GameConfig`)
- `tests/smoke_test.gd` (+ suíte `SwipeDetector`, acesso tipado às camadas, uso de `ObstacleTypes`)
- `docs/auditoria-arquitetura.md` (este relatório), `docs/arquitetura.md`, `docs/roadmap.md`, `README.md`

## 8. Recomendações de continuidade

1. Extrair tema/estilos compartilhados para as telas de UI (AC5) com validação visual.
2. Dividir `tests/smoke_test.gd` em suítes menores (AC6) antes que cresça mais.
3. Migrar teclas para `InputMap` (AC7) e conectar os sinais do jogador quando áudio/feedback forem adicionados (AC8).
4. Se `ObstacleSpawner` ganhar novos modos/padrões, extrair `DifficultyTuning`/`WaveBuilder` (AC9).
5. Tipar de forma forte as configurações de obstáculos com recursos/classes quando novos tipos forem adicionados (AC10).
