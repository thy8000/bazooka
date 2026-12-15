# Arquitetura e decisões técnicas

Este documento registra como o protótipo está organizado e o porquê das principais escolhas.

## Visão geral do fluxo

```text
main_menu.tscn
   │  botão "JOGAR"
   ▼
game.tscn ── colisão com obstáculo ──► Game Over (overlay)
   │                                     │
   │                                     ├─ "Jogar Novamente" → recarrega game.tscn
   │                                     └─ "Menu Principal"  → volta para main_menu.tscn
   ▼
SaveData (autoload) grava o recorde em user://save.cfg
```

Não há `Camera2D`: o jogador fica em uma posição X fixa e o mundo se move até ele. Isso simplifica o controle, o cenário rolante e o posicionamento dos obstáculos.

## Configuração do projeto (`project.godot`)

| Configuração | Valor | Motivo |
|--------------|-------|--------|
| Resolução base | `1280 × 720` | Proporção 16:9 de referência. |
| Stretch | `canvas_items` + `expand` | A interface escala mantendo nitidez e o viewport ganha área extra em telas mais largas/altas, sem tarjas pretas. |
| Orientação | Landscape (`0`) | Jogo horizontal no Android/iOS. |
| Renderizador | `gl_compatibility` | Maior compatibilidade com GPUs móveis antigas e intermedirárias. |
| `emulate_mouse_from_touch` | `false` | Evita disparar o mesmo gesto duas vezes (toque + mouse emulado). |
| Autoload | `SaveData` | Único ponto de acesso ao recorde persistido. |

Toda a lógica de layout usa o tamanho real do viewport (`get_visible_rect().size`) em vez de constantes fixas: a linha do chão fica sempre a `118 px` da borda inferior (`GameConfig.GROUND_BOTTOM_MARGIN`) e o jogador fica entre `150` e `260 px` da esquerda.

## Cenas e scripts

| Arquivo | Responsabilidade |
|---------|------------------|
| `scenes/main_menu.tscn` + `scripts/ui/main_menu.gd` | Menu com cenário em paralaxe, personagem correndo, recorde e botão de início. |
| `scenes/game.tscn` + `scripts/game/game.gd` | Orquestra a partida: layout responsivo, teclado, pontuação, Game Over e transições de cena (gestos delegados ao `SwipeDetector`). |
| `scripts/input/swipe_detector.gd` | Reconhecedor puro de swipe (toque/mouse), sem dependência de cena; testável isoladamente. |
| `scripts/core/obstacle_types.gd` | Identificadores canônicos dos tipos de obstáculo e agrupamentos (duplos, sequências do chão, todos). |
| `scenes/prefabs/player.tscn` + `scripts/player/player.gd` | `CharacterBody2D` com máquina de estados simples (correndo, no ar, escorregando). |
| `scenes/prefabs/obstacle.tscn` + `scripts/game/obstacle.gd` | Um único prefab `Area2D` configurado por `setup()` para todos os tipos de obstáculo. |
| `scripts/game/obstacle_spawner.gd` | Velocidade progressiva, pontuação por distância, desbloqueio e pesos dos obstáculos, intervalos aleatórios. |
| `scenes/prefabs/scrolling_background.tscn` + `scripts/world/scrolling_background.gd` | Cria e rola as camadas do cenário em dois `CanvasLayer`s (trás e frente do gameplay). |
| `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` | Pontuação e recorde durante a partida. |
| `scenes/ui/game_over.tscn` + `scripts/ui/game_over.gd` | Painel de fim de jogo com pontuação, recorde, "Novo recorde!" e botões. |
| `scripts/autoload/save_data.gd` | Carrega/salva o recorde com `ConfigFile` em `user://save.cfg`. |
| `scripts/core/game_config.gd` | Constantes centralizadas de layout, cenas, cor do céu e helpers (`ground_y_for`, `player_x_for`). |

A regra de layout fica centralizada em `GameConfig`: `ground_y_for(view_height)` calcula a linha do chão e `player_x_for(view_width)` posiciona o jogador/menu; os caminhos das cenas principais também ficam em `GameConfig`. Nenhum script repete a fórmula `altura - margem` nem os números `0.16/150/260`.

### Por que um único prefab de obstáculo?

Os obstáculos compartilham o mesmo comportamento (mover para a esquerda, detectar o jogador e avisar a cena de jogo). Em vez de criar várias cenas quase idênticas, `Obstacle.setup(type_id, ...)` seleciona:

- **Rochas e atirador:** `Sprite2D` estático apoiado no chão, com hitbox retangular própria.
- **Soldado pendurado:** `AnimatedSprite2D` (9 quadros) com a corda estendida até acima da tela e **duas hitboxes**: a do soldado (`44 × 50`) e a da corda (`36 px` de largura, cobrindo a oscilação da animação, do topo do canvas até dentro da hitbox do soldado). Encostar na corda também derruba o jogador, então não é possível pular por cima: em pé o jogador colide, escorregando passa sob o soldado e sob a corda (`76 px` de vão).
- **Tanques (`tank_drive` e `tank_wave`):** `AnimatedSprite2D` reduzido para `0.72`, apoiado no chão, com hitbox folgada em relação à arte.

As hitboxes são propositalmente um pouco menores que os sprites para dar sensação de justiça ao jogador.

### Jogador

- Origem do nó nos pés; o canvas das animações tem tamanho uniforme (`190 × 150`) e alinhamento inferior, então os quadros não "tremem" ao trocar de animação.
- `StandingShape` (`46 × 86`) e `SlidingShape` (`96 × 38`) são alternadas conforme o estado.
- Pulo com gravidade `2600 px/s²` e impulso `-1080 px/s` → altura máxima medida nos testes de aproximadamente `215 px`, suficiente para passar pelos tanques (maior hitbox: `128 px`).
- A animação de pulo tem 4 quadros (saída do chão, subindo, altura máxima, caindo) escolhidos pela velocidade vertical.
- Swipe para baixo no ar adiciona impulso de queda e agenda um escorregão automático para o pouso.
- `freeze()` desliga controles e pausa a animação no Game Over.

### Entrada (swipe e teclado)

A leitura dos eventos e a tradução em ação ficam em `game.gd`, fora do jogador, para manter o personagem independente da plataforma. A detecção do gesto em si fica em `scripts/input/swipe_detector.gd` (`SwipeDetector`), uma classe pura sem dependência de cena:

- `InputEventScreenTouch` / `InputEventScreenDrag` para toque real (mobile).
- `InputEventMouseButton` / `InputEventMouseMotion` para testar com mouse no desktop.
- Teclas: `Espaço`/`W`/`↑` pulam; `S`/`↓` escorregam; `R` reinicia e `Esc` volta ao menu no Game Over.
- Um gesto só dispara ação quando o deslocamento vertical passa de `45 px` lógicos e é maior que o horizontal; cada toque executa no máximo uma ação e um swipe horizontal é consumido sem ação.
- `SwipeDetector` mantém um único ponteiro ativo, resolve o gesto também no evento de soltura (dispositivos sem drag) e pode ser cancelado em perda de foco/colisão.
- Eventos de UI (botões) são consumidos antes de chegar a `_unhandled_input`, então cliques em botões não disparam pulo/escorregão.

### Cenário e paralaxe

`ScrollingBackground` monta as camadas em tempo de execução a partir de texturas exportadas:

- `CanvasLayer` em `layer = -10` para céu, montanhas, meio-fundo, plantas e chão (atrás do jogador/obstáculos).
- `CanvasLayer` em `layer = 5` para a vegetação em primeiro plano (à frente do gameplay e atrás da UI, que usa `layer = 10`).
- Cada camada é um `BackgroundLayer` (classe interna tipada com campos nomeados, em vez de `Dictionary` de chaves mágicas): nome, textura, fator de paralaxe, `follows_ground`, deslocamento vertical, `CanvasLayer`, largura do tile, offset, `y`, `z_index` base e a lista tipada de `Sprite2D`s.
- Cada camada é desenhada como `Sprite2D` repetido horizontalmente. A arte original tem `2044 px` de largura e é tileável de ponta a ponta (verificado pixel a pixel); o script posiciona cópias suficientes para cobrir a largura do viewport.
- Cada camada recebe uma faixa própria de `z_index` (`base_z = índice * 10`, mais o índice da cópia). Sem isso, as cópias extras de camadas de trás poderiam ser desenhadas por cima das camadas da frente quando entrassem na tela.
- A rolagem usa `fposmod` para dar a volta sem emenda.
- As camadas também têm fatores de paralaxe próprios. O primeiro plano usa `1.9` (antes era `1.28`), então as árvores atravessam a tela quase duas vezes mais rápido que os obstáculos e não escondem os inimigos por muito tempo. Fatores de paralaxe: céu `0.04`, montanhas `0.12`, meio-fundo `0.25`, plantas `0.42`, chão `1.0` e primeiro plano `1.9`.
- A velocidade do cenário acompanha a velocidade do spawner, então o chão rola junto com os obstáculos (sem sensação de deslizamento).
- Em telas mais altas que 16:9 (ex.: tablets 4:3), um `ColorRect` com a cor do topo do céu preenche a área acima da textura.

### Dificuldade e pontuação

Definidas em `obstacle_spawner.gd`:

- Velocidade: `420 px/s` inicial, aceleração de `10 px/s²` até `1200 px/s` aos `78 s`. Depois disso a velocidade **nunca para de subir**: continua a `3 px/s²` até 1 min 30 s, `4 px/s²` até 3 min e `5 px/s²` daí em diante, sem teto (detalhes na prorrogação abaixo).
- Pontuação: `1 ponto` a cada `20 px` percorridos.
- Intervalo entre obstáculos: começa entre `1,55–2,4 s` e cai gradualmente ao longo de `85 s` até `0,9–1,15 s`. O mínimo de `0,9 s` mantém tempo para um pulo completo, mas a velocidade maior reduz bastante a janela de reação no fim da partida.
- Os dois primeiros obstáculos são sempre `rock_a` e `rock_b`, para apresentar o pulo.
- Desbloqueios por pontuação: atirador (`60`), soldado pendurado (`160`), tanque (`320`), tanque com soldado (`600`).
- Pesos: rochas `3.0` cada, atirador `2.2`, pendurado `2.4`, tanque `1.5`, tanque com soldado `1.1`.
- No Game Over, o spawner para e imobiliza os obstáculos existentes; o jogador é congelado; a pontuação é enviada ao `SaveData`.

#### Prorrogação (após 1 min 30 s) e velocidade infinita

A velocidade cresce durante toda a partida, sem teto:

- **0–78 s:** `420 → 1200 px/s` a `10 px/s²`.
- **78 s–1 min 30 s:** continua subindo a `3 px/s²` (`MID_SPEED_ACCELERATION`), chegando a `1236 px/s` em `90 s`.
- **1 min 30 s–3 min:** acelera a `4 px/s²` (`OVERTIME_SPEED_ACCELERATION`), chegando a `1596 px/s` aos 3 min.
- **Após 3 min:** acelera a `5 px/s²` (`LATE_SPEED_ACCELERATION`) para sempre, sem velocidade máxima. Exemplos: `1896 px/s` aos 4 min, `2196 px/s` aos 5 min, `3696 px/s` aos 10 min e `18696 px/s` após 1 hora.

Além da velocidade, a partir de `90 s` (`OVERTIME_START`):

- **Intervalos:** continuam encurtando ao longo de `180 s` até `0,58–0,78 s` (piso atingido por volta de `4 min 30 s`). Como um pulo completo dura cerca de `0,83 s`, intervalos abaixo disso exigem cancelar o pulo com o dash (swipe para baixo no ar) para pousar e já escorregar/pular de novo a tempo; o mínimo de `0,58 s` foi validado para continuar sendo possível com essa mecânica.
- **Obstáculo duplo no chão:** a chance de surgir uma rocha ou o soldado atirador como segundo obstáculo do chão é de `50%` já em `1 min 30 s`, sobe linearmente para `75%` aos 3 min e `100%` aos 5 min, permanecendo em `100%` depois. O segundo surge `0,82–0,90 s` depois do principal — distância em pixels proporcional à velocidade (ex.: `~1013–1112 px` a `1236 px/s`). Esse intervalo não cabe em um pulo simples (tempo de voo de `~0,83 s`), então o jogador precisa pular o primeiro, **cancelar o pulo com o dash**, pousar e pular o segundo. Duplos só aparecem em ondas do chão, mantendo as ondas de cima (pendurado) limpas.
- **Sequências de reação (cima ↔ baixo):** seguem a mesma tabela de chance (`50%` em 1:30 → `75%` aos 3 min → `100%` aos 5 min). Se o principal é do chão (pulo), surge um soldado pendurado `0,60–0,68 s` depois; se o principal é pendurado (escorregão), surge uma rocha, atirador ou tanque no chão no mesmo intervalo. Isso obriga o jogador a ler rápido se o obstáculo é de cima ou de baixo e a alternar pulo ↔ dash-cancelado/escorregão. A sequência não entra na mesma onda de um obstáculo duplo (com 100% em ondas do chão, estas viram sempre duplos; ondas penduradas viram sempre sequência cima → baixo).
- O intervalo até a próxima onda é contado a partir do último obstáculo da sequência, então as sequências não se sobrepõem à onda seguinte.
- Depois dos 5 min, intervalos (piso às 4:30) e modificadores especiais ficam no nível máximo, mas a velocidade continua aumentando a `5 px/s²` indefinidamente — a corrida só termina quando o jogador colide.

### Persistência

`SaveData` usa `ConfigFile` em `user://save.cfg`, seção `[progress]`, chave `high_score`. O caminho fica em uma variável (`save_path`) para permitir testes com arquivos temporários sem tocar no save real. A gravação é atômica (`.tmp` + rename) e a leitura valida tipo e faixa do valor (`0` a `999.999.999`), ignorando saves corrompidos/editados sem lançar erro. Falhas de leitura/escrita não interrompem o jogo (apenas aviso no log).

### Testes

`tests/smoke_test.gd` é uma cena headless que valida 200 verificações:

- `SaveData`: novo recorde, empate/valor menor, persistência e recarga, rejeição de negativo, limite de sanidade, escrita atômica sem `.tmp` residual e tratamento de saves com tipo inválido, `NaN`, infinito, valor gigante e arquivo corrompido.
- `SwipeDetector`: estado inativo/ativo, um ponteiro por vez, limiar mínimo, direção vertical/horizontal, uma ação por toque, soltura sem drag, cancelamento e ID de mouse.
- `Player`: pulo, bloqueio de pulo duplo, altura mínima, pouso, escorregão e troca de hitbox, queda acelerada, teto do dash aéreo repetido, preservação da altura ao mudar a linha do chão, `freeze()`.
- `Obstacle`: tipos, visuais, animações, geometria que garante que escorregar passa sob o pendurado, ficar em pé colide, o pulo cobre os tanques e a hitbox da corda derruba o jogador (teste funcional de colisão só com a corda).
- `ScrollingBackground`: 6 camadas, primeiro plano mais rápido que o gameplay e ordem de `z_index` preservada mesmo com cópias extras na tela e após rolagem.
- `ObstacleSpawner`: velocidade, pontuação, limites, primeiros obstáculos, desbloqueios, pesos, aumento contínuo da velocidade sem teto com aceleração de 5 px/s² após 3 min (inclusive após horas de jogo), intervalos da dificuldade máxima, prorrogação após 1 min 30 s (aceleração maior, intervalos mais curtos, chances de 50%/75%/100% para duplos e sequências, duplos no chão espaçados para exigir dash-cancel + novo pulo, sequências cima ↔ baixo e cadência de geração), e `stop()` (incluindo pausa do processamento dos obstáculos).
- Integração da `game.tscn`: estado inicial, HUD, reset de toque ao perder foco, colisão → Game Over → pontuação final no HUD e no painel, recorde salvo e persistido.

`tests/stress_test.gd` simula 10 minutos na prorrogação completa (36.000 passos de física, 398 ondas) e verifica que o número de obstáculos vivos fica limitado (máximo observado: 7), que todos são liberados após sair da tela e que velocidade/pontuação evoluem corretamente.

## Decisões que facilitam as próximas etapas

- **Android/iOS:** nada usa APIs exclusivas de desktop; entrada é tratada por eventos de toque nativos do Godot. O renderizador `gl_compatibility` e a ausência de shaders pesados favorecem desempenho móvel.
- **Novos obstáculos:** basta adicionar quadros em `assets/sprites/obstacles/`, registrar uma animação em `tools/build_animations.gd`, um caso em `Obstacle.setup()` e uma entrada no pool do spawner.
- **Áudio:** `assets/audio/` já está reservado. A forma mais simples será um autoload `AudioManager` com pools de `AudioStreamPlayer`, sem acoplar os scripts de gameplay ao player.
- **Moedas/skins/loja:** `SaveData` pode ganhar novas seções no mesmo `ConfigFile`; o spawner já centraliza a geração procedural.
- **Exportação:** ainda não há `export_presets.cfg` nem templates Android/iOS configurados nesta máquina; isso entra na etapa de build.

## Limitações conhecidas do protótipo

- Sem áudio (não havia arquivos de som no pacote original).
- Ícone original tem apenas `100 × 100 px`; será necessário gerar versões maiores para as lojas.
- Não há tela de pausa nem tutorial interativo.
- O recorde é único e local; não há perfis ou sincronização.
- Em telas muito largas (aspecto maior que ~21:9), o cenário continua cobrindo o viewport, mas o balanceamento não foi ajustado especificamente para esse formato.
