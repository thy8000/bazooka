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

O jogador fica em uma posição X fixa e o mundo se move até ele (simplifica o controle, o cenário rolante e o posicionamento dos obstáculos). A única `Camera2D` é a do tremor de tela (`ScreenShake`, ancorada na origem e usada só para `offset`), sem deslocar a visão.

## Configuração do projeto (`project.godot`)

| Configuração | Valor | Motivo |
|--------------|-------|--------|
| Resolução base | `1280 × 720` | Proporção 16:9 de referência. |
| Stretch | `canvas_items` + `expand` | A interface escala mantendo nitidez e o viewport ganha área extra em telas mais largas/altas, sem tarjas pretas. |
| Orientação | Pendente (sem chave em `project.godot`) | Jogo é horizontal; fixar landscape entra na configuração de exportação da Sprint 3. |
| Renderizador | `gl_compatibility` | Maior compatibilidade com GPUs móveis antigas e intermedirárias. |
| `emulate_mouse_from_touch` | `false` | Evita disparar o mesmo gesto duas vezes (toque + mouse emulado). |
| Autoloads | `SaveData`, `AudioManager`, `SceneTransition` | Persistência local; central de áudio (SFX/música); fade entre cenas. |

Toda a lógica de layout usa o tamanho real do viewport (`get_visible_rect().size`) em vez de constantes fixas: a linha do chão fica sempre a `118 px` da borda inferior (`GameConfig.GROUND_BOTTOM_MARGIN`) e o jogador fica entre `150` e `260 px` da esquerda.

## Cenas e scripts

| Arquivo | Responsabilidade |
|---------|------------------|
| `scenes/main_menu.tscn` + `scripts/ui/main_menu.gd` | Menu com cenário em paralaxe, personagem correndo, recorde e botão de início. |
| `scenes/game.tscn` + `scripts/game/game.gd` | Mediador da partida: layout, entrada, pontuação/HUD, pausa, tutorial, passagem (bônus), feedback, Game Over e transições; delega power-ups a `PowerUpSystem`, dicas a `TutorialCoach`, liquidação a `RunResultFlow` e gestos a `SwipeDetector`/`InputBindings`. |
| `scripts/game/powerup_system.gd` | Timers e efeitos de escudo/bazooka/ímã, foguetes (`Projectile`) e magnetismo; emite sinais de ativação/explosão para o `Game`. |
| `scripts/game/tutorial_coach.gd` | Regras puras das dicas contextuais (pulo/escorregão/dash) por tipo de obstáculo e tempo de jogo. |
| `scripts/game/run_result_flow.gd` | Ponto único de liquidação do fim de corrida (`SaveData.finish_run`: recorde + estatísticas em um único save). |
| `scripts/game/score_counter.gd` | Contador puro de distância/bônus/pontuação usado pelo `ObstacleSpawner` (propriedades `distance`/`bonus_score` mantidas como fachada). |
| `scripts/game/collectible.gd` | Base de coletáveis (movimento, despawn, congelamento e contato com jogador); `Coin` e `PowerUp` herdam dela. |
| `scripts/input/swipe_detector.gd` | Reconhecedor puro de swipe (toque/mouse), sem dependência de cena; testável isoladamente. |
| `scripts/core/input_bindings.gd` | Mapeamento único das teclas de teclado (pular, escorregar, pausar) compartilhado por `Game` e `PauseMenu`. |
| `scripts/core/mission_rules.gd` | Regras puras das missões diárias: catálogo, sorteio determinístico por data e definições. |
| `scripts/core/medal_rules.gd` | Regras puras das medalhas por pontuação (Bronze→Diamante). |
| `scripts/core/stats_rules.gd` | Regras puras de estatísticas: conversão 20 px = 1 m e manutenção do top 5. |
| `scripts/core/obstacle_types.gd` | Identificadores canônicos dos tipos de obstáculo e agrupamentos (duplos, sequências do chão, todos). |
| `scenes/prefabs/player.tscn` + `scripts/player/player.gd` | `CharacterBody2D` com máquina de estados simples (correndo, no ar, escorregando), sinais de ação (`jumped`, `landed`, `slide_started`, `dash_started`) e helper `get_hit_rect()`. |
| `scripts/player/player_fx.gd` | Nó filho do jogador com partículas de poeira (pulo, pouso, escorregão, dash e trilha de corrida). |
| `scripts/fx/screen_shake.gd` | `Camera2D` fixa ancorada no canto superior esquerdo usada só para tremor de tela. |
| `scenes/prefabs/obstacle.tscn` + `scripts/game/obstacle.gd` | Um único prefab `Area2D` configurado por `setup()` para todos os tipos de obstáculo; expõe `get_hit_rects()` para quase colisões. |
| `scripts/game/pass_bonus.gd` | Cálculo puro do bônus de passagem (folga vertical → pontos/rótulo/som das faixas de pulo e do quase colisão), testável sem instanciar a cena. |
| `scripts/game/obstacle_spawner.gd` | Velocidade progressiva, pontuação por distância + bônus, desbloqueio e pesos dos obstáculos, intervalos aleatórios; padrões de moedas por onda e timer de power-ups. |
| `scripts/game/coin.gd` + `scenes/prefabs/coin.tscn` | Moeda coletável (`Area2D`, disco dourado desenhado em código, giro por `_draw`). |
| `scripts/game/power_up.gd` + `scenes/prefabs/power_up.tscn` | Power-up coletável (escudo/bazooka/ímã, ícones placeholder por `_draw`). |
| `scripts/game/projectile.gd` | Foguete da bazooka (visual por `_draw`; colisão retangular gerenciada pelo `PowerUpSystem`). |
| `scripts/core/skin_catalog.gd` | Catálogo de skins (nome, preço e paleta `Color` por ID) em fonte única. |
| `scripts/ui/meta_menu.gd` | Painel de meta-jogo do menu (loja, missões, estatísticas, configurações), montado em código. |
| `scenes/prefabs/scrolling_background.tscn` + `scripts/world/scrolling_background.gd` | Cria e rola as camadas do cenário em dois `CanvasLayer`s (trás e frente do gameplay). |
| `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` | Pontuação, recorde, botão de pausa, dicas contextuais e aviso de bônus. |
| `scenes/ui/pause_menu.tscn` + `scripts/ui/pause_menu.gd` | Painel de pausa (Continuar, Reiniciar, Menu) com `PROCESS_MODE_ALWAYS`. |
| `scenes/ui/game_over.tscn` + `scripts/ui/game_over.gd` | Painel de fim de jogo com pontuação, recorde, "Novo recorde!", botões e fade-in. |
| `scripts/autoload/save_data.gd` | Fachada persistente (recorde, dicas, economia, estatísticas, skins, settings, missões e medalhas) com `ConfigFile` em `user://save.cfg`, escrita atômica, backup `.bak` e recuperação `.tmp`; regras puras em `MissionRules`/`MedalRules`/`StatsRules`/`SkinCatalog`. |
| `scripts/autoload/audio_manager.gd` | Pool de SFX, música com fade-in/loop, clique de botões e sincronização de settings via sinal `settings_changed` do `SaveData`. |
| `scripts/autoload/scene_transition.gd` | Fade escuro entre cenas (troca e reload) com bloqueio de cliques e sinal de falha. |
| `scripts/core/game_config.gd` | Constantes centralizadas de layout, cenas, cor do céu e helpers (`ground_y_for`, `player_x_for`, `format_score`). |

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
- Intervalo entre obstáculos: começa entre `1,55–2,4 s` e cai gradualmente ao longo de `85 s` até `0,9–1,15 s`. O mínimo de `0,9 s` mantém tempo para um pulo completo, mas a velocidade maior reduz bastante a janela de reação no fim da partida. Ao entrar na prorrogação (`90 s`) o intervalo já cai para `0,74–0,94 s` e continua encurtando (ver abaixo), mantendo em média 2–3 inimigos visíveis na tela.
- Os dois primeiros obstáculos são sempre `rock_a` e `rock_b`, para apresentar o pulo.
- Desbloqueios por pontuação: atirador (`60`), soldado pendurado (`160`), tanque (`320`), tanque com soldado (`600`).
- Pesos: rochas `3.0` cada, atirador `2.2`, pendurado `2.4`, tanque `1.5`, tanque com soldado `1.1`.
- No Game Over, o spawner para e congela obstáculos/coletáveis (inclusive animações e giro), o cenário zera `scroll_speed`, foguetes pendentes são liberados, o jogador é congelado e a pontuação é enviada ao `SaveData`. O `_physics_process` volta a checar o estado logo após `_check_obstacle_passes()` para não reescrever `background.scroll_speed` no mesmo frame em que a colisão encerrou a partida.

#### Prorrogação (após 1 min 30 s) e velocidade infinita

A velocidade cresce durante toda a partida, sem teto:

- **0–78 s:** `420 → 1200 px/s` a `10 px/s²`.
- **78 s–1 min 30 s:** continua subindo a `3 px/s²` (`MID_SPEED_ACCELERATION`), chegando a `1236 px/s` em `90 s`.
- **1 min 30 s–3 min:** acelera a `4 px/s²` (`OVERTIME_SPEED_ACCELERATION`), chegando a `1596 px/s` aos 3 min.
- **Após 3 min:** acelera a `5 px/s²` (`LATE_SPEED_ACCELERATION`) para sempre, sem velocidade máxima. Exemplos: `1896 px/s` aos 4 min, `2196 px/s` aos 5 min, `3696 px/s` aos 10 min e `18696 px/s` após 1 hora.

Além da velocidade, a partir de `90 s` (`OVERTIME_START`):

- **Intervalos:** ao entrar na prorrogação (`1:30`, velocidade `1236 px/s`) os intervalos caem de `0,9–1,15 s` para `0,74–0,94 s` (`OVERTIME_GAP_START_MIN/MAX`) e encurtam ao longo de `120 s` até `0,58–0,78 s` (piso atingido aos `3 min 30 s`). A faixa inicial mantém em média ~2,8 inimigos visíveis na tela aos 1:30 (`(1280 + 160 + 520) / 1236 ≈ 1,59 s` de travessia ÷ intervalo médio de `0,84 s`, com 50% de duplos/sequências somando um inimigo extra por onda); a ~3 min são ~2,8 e aos 5 min ~2,4. Como um pulo completo dura cerca de `0,83 s`, intervalos abaixo disso exigem cancelar o pulo com o dash (swipe para baixo no ar) para pousar e já escorregar/pular de novo a tempo; o mínimo de `0,58 s` foi validado para continuar sendo possível com essa mecânica.
- **Obstáculo duplo no chão:** a chance de surgir uma rocha ou o soldado atirador como segundo obstáculo do chão é de `50%` já em `1 min 30 s`, sobe linearmente para `75%` aos 3 min e `100%` aos 5 min, permanecendo em `100%` depois. O segundo surge `0,82–0,90 s` depois do principal — distância em pixels proporcional à velocidade (ex.: `~1013–1112 px` a `1236 px/s`). Esse intervalo não cabe em um pulo simples (tempo de voo de `~0,83 s`), então o jogador precisa pular o primeiro, **cancelar o pulo com o dash**, pousar e pular o segundo. Duplos só aparecem em ondas do chão, mantendo as ondas de cima (pendurado) limpas.
- **Sequências de reação (cima ↔ baixo):** seguem a mesma tabela de chance (`50%` em 1:30 → `75%` aos 3 min → `100%` aos 5 min). Se o principal é do chão (pulo), surge um soldado pendurado `0,60–0,68 s` depois; se o principal é pendurado (escorregão), surge uma rocha, atirador ou tanque no chão no mesmo intervalo. Isso obriga o jogador a ler rápido se o obstáculo é de cima ou de baixo e a alternar pulo ↔ dash-cancelado/escorregão. A sequência não entra na mesma onda de um obstáculo duplo (com 100% em ondas do chão, estas viram sempre duplos; ondas penduradas viram sempre sequência cima → baixo).
- O intervalo até a próxima onda é contado a partir do último obstáculo da sequência, então as sequências não se sobrepõem à onda seguinte.
- Depois dos 5 min, intervalos (piso aos 3:30) e modificadores especiais ficam no nível máximo, mas a velocidade continua aumentando a `5 px/s²` indefinidamente — a corrida só termina quando o jogador colide.

### Áudio

`AudioManager` (autoload) carrega os WAVs de `assets/audio/sfx/` e `assets/audio/music/` na inicialização:

- **SFX:** pool fixo de 8 `AudioStreamPlayer` em round-robin (`play_sfx(nome, variação_de_pitch)`), sem alocar nós por som. Sons ausentes são ignorados sem erro.
- **Música:** um `AudioStreamPlayer` dedicado com fade-in, loop contínuo (`AudioStreamWAV.LOOP_FORWARD`) e troca de faixa entre menu e corrida. `stop_music()` faz fade-out no Game Over; `play_music()` repetindo a faixa atual não reinicia.
- **Botões:** `bind_button()` associa o som de clique a qualquer `BaseButton`.
- **Volumes:** todos os SFX usam o volume-base `SFX_VOLUME_DB = -4 dB` e todas as músicas usam `MUSIC_VOLUME_DB = -12 dB` (sem overrides por som). A equalização de intensidade é feita na origem: `tools/generate_audio.gd` normaliza a maioria dos WAVs para RMS `0,15`, clique e quase/no limite para RMS `0,11` e o dash para RMS `0,06`, sempre com teto de pico `0,85`, filtro passa-baixa e envelopes suaves. Os SFX são importados como PCM (`compress/mode=0`) para não introduzir artefatos de compressão em sons curtos; as músicas seguem em QOA.
- **Headless:** em testes/CI (`DisplayServer.get_name() == "headless"`) os streams são carregados e validados, mas a saída física não é iniciada (o driver Dummy segura playbacks em loop até o encerramento). O `_exit_tree` libera players e streams.
- **Origem dos sons:** `tools/generate_audio.gd` sintetiza todos os arquivos de forma procedural e reproduzível, normalizando-os para RMS `0,15` (`0,11` em clique e quase/no limite; `0,06` no dash) com teto de pico `0,85` para que soem equivalentes e sem saturar; podem ser substituídos por sons licenciados mantendo os nomes (desde que também estejam equalizados).

### Feedback visual, tátil e quase colisão

- **Poeira:** `PlayerFx` escuta `jumped`, `landed`, `slide_started` e `dash_started` e dispara rajadas de `CPUParticles2D` (textura radial gerada em código). Enquanto o jogador corre no chão, uma trilha suave fica emitindo.
- **Tremor de tela:** `ScreenShake` é uma `Camera2D` com `anchor_mode = FIXED_TOP_LEFT` na origem (não desloca a visão) usada apenas para `offset` aleatório decrescente. A colisão dispara `shake(14 px, 0,35 s)`.
- **Flash de impacto:** `ImpactFlash` (ColorRect no `CanvasLayer` de UI) pulsa até transparente em 0,28 s na colisão.
- **Vibração:** `Input.vibrate_handheld` (sem efeito em desktop/headless): 18 ms no dash e 120 ms na colisão.
- **Bônus de passagem (pulo por folga e quase colisão):** `Obstacle.get_hit_rects()` devolve os retângulos globais das hitboxes ativas (corpo e, no soldado pendurado, também a corda). `game._check_obstacle_passes()` acompanha a sobreposição horizontal a cada frame e registra em `Obstacle` (via `record_pass_gap`/`consume_pass`) a **menor folga vertical** durante toda a passagem (não apenas no instante final, que em pulos já está grande ou zerada após o pouso). O cálculo puro das faixas vive em `PassBonus.evaluate()` (pontos/rótulo/som); o `Game` só aplica os efeitos via `ObstacleSpawner.add_bonus_points()`:
  - **Pulo sobre obstáculo de chão:** `PULO NO LIMITE!` `+30` (folga ≤ `60 px`), `PULO APERTADO` `+15` (folga ≤ `110 px`) ou `PULO SEGURO` `+5` (folga maior); o som de `near_miss` toca apenas na faixa mais arriscada.
  - **Escorregão sob soldado pendurado:** `QUASE!` `+10` (folga ≤ `44 px`, valor real `39 px` da geometria).
  - Se a sobreposição não foi amostrada (ex.: passo grande ou teste), usa-se como fallback a folga no instante em que o obstáculo já passou.
  - **Anti-tunneling:** `Obstacle.get_swept_hit_rects()` estica cada hitbox do passo anterior até o atual; cruzar o jogador emite `try_hit()` uma única vez, cobrindo velocidades extremas da rampa sem teto (acima de ~5.280 px/s um passo a 60 Hz saltaria sobre o atirador).

### Pausa e tutorial contextual

- `game.gd` tem o estado `PAUSED` (`State { PLAYING, GAME_OVER, PAUSED }`), acionado pelo botão `II` do HUD, por `Esc`/`P`, ou automaticamente ao perder o foco do app (`NOTIFICATION_APPLICATION_FOCUS_OUT` / `WM_WINDOW_FOCUS_OUT` / `APPLICATION_PAUSED`). A pausa usa `get_tree().paused = true`; o `PauseMenu` roda com `PROCESS_MODE_ALWAYS` (garantido no `_ready` e na cena), trata `Esc`/`P` e emite `resume_requested`, `restart_requested` ou `menu_requested`. `resume()` ignora chamadas durante a saída (`_leaving`/transição em andamento) para não recolocar a partida em `PLAYING` atrás do fade de reinício/menu. Ao sair da cena, `_exit_tree` garante a árvore despausada.
- O tutorial é contextual e persistido: cada dica aparece uma única vez (seção `[tutorial]` do save) no primeiro obstáculo (`jump`), no primeiro soldado pendurado (`slide`) e no primeiro obstáculo após 1 min 30 s (`dash`). O `HUD.show_hint()` anima entrada, permanência e saída.

### Transições entre cenas

`SceneTransition` (autoload) é um `CanvasLayer` em `layer = 100` com um `ColorRect` que cobre a tela. `change_scene(path)` e `reload_scene()` escurecem em 0,22 s, bloqueiam cliques, trocam/reiniciam a cena e clareiam em 0,25 s. Se a troca falhar, o fade é revertido e o sinal `transition_failed` libera o botão de origem. Menu, Game Over e menu de pausa usam esse fluxo.

### Economia, power-ups e meta-jogo (Sprint 2)

- **Moedas:** o spawner cria padrões centrados no obstáculo principal (45% das ondas): sobre obstáculos do chão, arco de 5 moedas em `±124/±62/0 px` cuja altura segue a parábola do pulo na velocidade atual (`_arc_coin_height`: ápice de 215 px + 40 px de folga, gravidade do `Player`), garantindo coleta das 5 num pulo bem cronometrado de 420 a 1600 px/s; sob o soldado pendurado, linha de 5 moedas a `44 px` do chão (a hitbox de escorregão vai até 38 px + 15 px do raio da moeda), centrada no obstáculo. Além disso, em 70% das ondas nascem 4 moedas neutras (linha reta a 52 px do chão, coletáveis correndo) no meio do intervalo entre o último obstáculo da onda e a próxima. O `Game` conta as moedas da corrida (`run_coins`, HUD `MOEDAS`) e só credita na carteira uma vez, no Game Over, via `SaveData.record_run(score, distance_px, coins, cleared, near)`.
- **Power-ups:** timer próprio do spawner (primeiro aos 10 s; depois 16–26 s; pesos escudo 40% / bazooka 35% / ímã 25%), pairando a 150 px do chão. Efeitos no `Game`/`Player`:
  - **Escudo** (`Player.has_shield` + anel no `PlayerFx`): absorve um golpe em `_on_player_hit(obstacle)` (destrói o obstáculo via guard `try_hit`/fila, som `shield`, tremor leve) e abre 45 frames de invulnerabilidade (`_invuln_frames_left`, contado por frame de física — não por relógio).
  - **Bazooka** (6 s, disparo a cada 0,7 s): `Projectile` (Node2D) movido e colidido manualmente pelo `Game` contra `Obstacle.get_hit_rects()` (+15 `BOOM!`); a altura do tiro (centro a 35 px do chão, hitbox de 48×48 px) só alcança obstáculos do chão, não o pendurado.
  - **Ímã** (8 s): moedas a até 260 px são puxadas (`move_toward`, 900 px/s) ao centro do jogador.
- **Missões/medalhas:** 4 missões definidas em `SaveData.MISSION_DEFS`; 3 por dia sorteadas deterministicamente pela data do sistema (`Time.get_date_string_from_system` → `hash`), com virada de dia zerando progresso/resgates. Medalhas Bronze/Prata/Ouro/Diamante a partir de 500/1500/3000/6000 pontos, exibidas no Game Over (`GameOver.medals_label`) e persistidas como desbloqueadas.
- **Skins/loja:** `SkinCatalog` define nome/preço/paleta; compra debita a carteira, já equipa, e a paleta é aplicada via `sprite.modulate` (`Player.apply_skin`, runner do menu).
- **Meta-jogo:** `MetaMenu` (montado em código na cena do menu) abre LOJA/MISSÕES/ESTATÍSTICAS/CONFIGURAÇÕES e apenas renderiza/consulta o domínio (`SaveData.get_skin_shop_status`, `get_daily_missions`, `StatsRules`, `MedalRules`). Configurações de som/música/vibração persistem no `SaveData`; `AudioManager` escuta `settings_changed` (sem sincronização manual pela UI) e `Game._vibrate` respeita a vibração. O reset de progresso exige confirmação em dois toques. Idioma PT/EN/ES segue pendente (exige `TranslationServer` em todas as telas).

### Persistência

`SaveData` usa `ConfigFile` em `user://save.cfg`:

- `[progress] high_score`: recorde (validado quanto a tipo e faixa `0` a `999.999.999`).
- `[tutorial] seen_jump`, `seen_slide`, `seen_dash`: dicas já exibidas (apenas `bool` verdadeiro é aceito; valores inválidos são ignorados).
- `[economy] coins`: carteira de moedas (teto `999.999.999`).
- `[stats] total_runs`, `total_distance_px`, `total_coins_earned`, `top_scores`: histórico (top 5 ordenado, valores inválidos filtrados).
- `[skins] owned`/`equipped`: posse/equipamento validados contra o `SkinCatalog` (clássica sempre garantida).
- `[settings] music_enabled`, `sfx_enabled`, `vibration_enabled`: toggles (não-bool volta ao padrão ligado).
- `[missions] day`, `progress_<id>`, `claimed_<id>`: missões diárias com virada automática de dia.
- `[medals] unlocked`: medalhas já alcançadas (IDs validados contra a tabela).

O caminho fica em uma variável (`save_path`) para permitir testes com arquivos temporários sem tocar no save real. A gravação é atômica (`.tmp` + rename; no fallback direto o `.tmp` só é apagado se a gravação direta funcionar) e mantém um backup `.bak` do último save válido; a leitura tenta principal → `.bak` → `.tmp`, rejeita arquivo acima de 256 KB e limita a quantidade de itens lidos em arrays. O fim de corrida é liquidado em um único save (`SaveData.finish_run` via `RunResultFlow`). Saves antigos (seções ausentes, ID antigo de skin `"classic"`, etc.) continuam válidos; o resgate de missão só aceita as 3 sorteadas do dia. O save é texto claro editável por desenho (jogo offline): a validação é sanidade contra corrupção, não integridade — nunca usá-lo como fonte autoritativa de placar online/economia sem validação no servidor.

### Testes

`tests/smoke_test.gd` é uma cena headless que valida 430 verificações (além dos testes de estresse abaixo):

- `SaveData`: novo recorde, empate/valor menor, persistência e recarga, rejeição de negativo, limite de sanidade, escrita atômica sem `.tmp` residual, tratamento de saves com tipo inválido, `NaN`, infinito, valor gigante e arquivo corrompido, recuperação de `.tmp` e `.bak`; dicas de tutorial (marcar, persistir, recarregar, ID desconhecido e valor inválido); Sprint 2 — `record_run` (carteira/stats/top 5/medalhas), `finish_run` (liquidação única), missões (progresso, completar, resgatar uma vez, 3/dia via `MissionRules`, recusa de missão fora do dia, virada de dia com data injetada), loja/skins (recusa sem saldo, compra+equipa, persistência, IDs canônicos/migração) e reset total.
- `AudioManager` (config.): toggles de SFX/música desligam, religar retoma a faixa pedida, e settings do `SaveData` propagam via `settings_changed`.
- `SwipeDetector`: estado inativo/ativo, um ponteiro por vez, limiar mínimo, direção vertical/horizontal, uma ação por toque, soltura sem drag, cancelamento e ID de mouse.
- `PassBonus`: folga vertical (separado/simétrico/sobreposição) e faixas de bônus nas bordas (limite/apertado/seguro, quase colisão do escorregão, folga zero/infinita) sem instanciar a cena.
- `AudioManager`: todos os SFX e músicas carregados, loop da música, play/stop, troca de faixa, repetição sem reiniciar, efeito inexistente ignorado, pool de tamanho fixo, volumes-base originais (`-4 dB`/`-12 dB`) e níveis de RMS dos 15 WAVs (0,15 padrão, 0,11 para clique/moeda/quase e 0,06 para dash, sem saturação).
- `Player`: pulo, bloqueio de pulo duplo, altura mínima, pouso, escorregão e troca de hitbox, `get_hit_rect()`, sinal de dash aéreo, queda acelerada, teto do dash aéreo repetido, preservação da altura ao mudar a linha do chão, `freeze()` e presença do `Fx`.
- `Obstacle`: tipos, visuais, animações, `get_hit_rects()` (1 ou 2 hitboxes), geometria que garante que escorregar passa sob o pendurado, ficar em pé colide, o pulo cobre os tanques e a hitbox da corda derruba o jogador (teste funcional de colisão só com a corda).
- `ScrollingBackground`: 6 camadas, primeiro plano mais rápido que o gameplay e ordem de `z_index` preservada mesmo com cópias extras na tela e após rolagem.
- `ScreenShake`: câmera ancorada no canto superior esquerdo, ativação, deslocamento e decaimento até zero.
- `PlayerFx`: rajada e trilha de poeira criadas, trilha emitindo no chão e rajada disparando no pulo.
- `Padrões de moedas` (cobertura adicionada no ajuste pós-Sprint 2): altura/curvatura do arco por velocidade, padrão do pendurado centrado e na linha baixa (≤ 53 px), arco centrado no obstáculo, moedas neutras no meio do intervalo, coleta física real das 5 moedas no pulo a 420 e 1236 px/s, rasteira sob o pendurado e moedas neutras correndo.
- `ObstacleSpawner`: `stop()` também congela moedas e power-ups; velocidade, pontuação, bônus, limites, primeiros obstáculos, desbloqueios, pesos, aumento contínuo da velocidade sem teto com aceleração de 5 px/s² após 3 min (inclusive após horas de jogo), intervalos da dificuldade máxima, prorrogação após 1 min 30 s (aceleração maior, intervalos mais curtos, chances de 50%/75%/100% para duplos e sequências, duplos no chão espaçados para exigir dash-cancel + novo pulo, sequências cima ↔ baixo e cadência de geração), e `stop()` (incluindo pausa do processamento dos obstáculos).
- Integração da `game.tscn`: estado inicial, HUD, dicas e bônus, pausa pelo botão/`Esc`/Continuar e retomada, guarda de `resume()` durante a saída, reset de toque e pausa automática ao perder foco, tutorial contextual persistido via `TutorialCoach`, bônus de pulo nas três faixas (usando a menor folga durante a sobreposição, uma vez por obstáculo, com bônus e aviso), fallback de passagem não amostrada, quase colisão de escorregão (uma vez por obstáculo), tunneling a 10.000 px/s (hit varrido único), coleta de moeda (+HUD), coleta física de `PowerUp` pelo `Area2D`, escudo absorvendo golpe + invulnerabilidade expirando, foguete da bazooka destruindo obstáculo (+bônus via `PowerUpSystem`), ímã aproximando moeda, colisão → Game Over (tremor, parada da música e do cenário — congelado após 10 frames, moedas creditadas, corrida nas estatísticas/top 5, medalha conforme a faixa, pontuação final no HUD e no painel, recorde salvo e persistido).
- Integração do menu principal: árvore despausada, menu compacto dentro dos 720 px lógicos (654 px, dica de teclado oculta em touch), personagem correndo, botão JOGAR, música do menu, camada de transição ociosa, caminho inválido emitindo `transition_failed` sem travar e pedido duplicado durante transição ignorado (a troca válida é validada fora da suíte, pois substituiria a cena de testes); painéis de estatísticas/loja/missões/configurações abrem com conteúdo, botões reais de comprar/equipar/resgatar/toggle/reset funcionam, reset exige confirmação em dois toques, toggles sincronizam o `AudioManager`, e a carteira/recorde atualizam no menu ao fechar.

`tests/stress_test.gd` simula 10 minutos na prorrogação completa (36.000 passos de física, ~404 ondas) com obstáculos, moedas, power-ups, bazooka/ímã e foguetes: limita nós vivos por tipo e no total (máx. observado ~37: 4 obstáculos, 35 moedas, 1 power-up, 3 foguetes), verifica ausência de acúmulo de nós órfãos, liberação total após sair da tela e evolução de velocidade/pontuação (14 verificações).

## Decisões que facilitam as próximas etapas

- **Android/iOS:** nada usa APIs exclusivas de desktop; entrada é tratada por eventos de toque nativos do Godot. O renderizador `gl_compatibility` e a ausência de shaders pesados favorecem desempenho móvel. Vibração usa `Input.vibrate_handheld` (sem efeito em desktop/headless).
- **Novos obstáculos:** basta adicionar quadros em `assets/sprites/obstacles/`, registrar uma animação em `tools/build_animations.gd`, um caso em `Obstacle.setup()` e uma entrada no pool do spawner.
- **Áudio:** `AudioManager` concentra todo o áudio; o gameplay só chama `play_sfx(&"nome")` e `play_music(&"faixa")`. Novos sons exigem apenas registrar o nome em `SFX_TRACKS`/`MUSIC_TRACKS` e adicionar o WAV em `assets/audio/`. A arte/sons provisórios podem ser trocados sem tocar no código.
- **Moedas/skins/loja:** `SaveData` pode ganhar novas seções no mesmo `ConfigFile`; o spawner já centraliza a geração procedural. O padrão de `mark_hint_seen`/`has_seen_hint` mostra como persistir flags validadas.
- **Feedback reutilizável:** `PlayerFx` escuta sinais do `Player`; novos efeitos (ex.: escudo, bazooka) podem seguir o mesmo padrão de sinais, e `HUD.show_bonus`/`show_hint` já servem para avisos de power-ups e missões.
- **Exportação:** há um preset Android **local** em `export_presets.cfg` (ignorado pelo `.gitignore`, junto com `build/`) que gera `build/bazooka-debug.apk` com SDK/templates já instalados; o build release/AAB assinado, ícone adaptativo, safe areas e ficha da Play Store seguem na Sprint 3 (ver `docs/plano-sprints.md`).

## Limitações conhecidas do protótipo

- Os sons e músicas atuais são provisórios (sintetizados por `tools/generate_audio.gd`) e precisam de validação/ajuste de mixagem em dispositivo real e, se desejado, substituição por material licenciado.
- Ícone original tem apenas `100 × 100 px`; será necessário gerar versões maiores para as lojas.
- O tutorial é contextual por dicas (sem tela interativa passo a passo).
- O recorde é único e local; não há perfis ou sincronização.
- Em telas muito largas (aspecto maior que ~21:9), o cenário continua cobrindo o viewport, mas o balanceamento não foi ajustado especificamente para esse formato.
- O tremor de tela desloca apenas a camada de gameplay (jogador/obstáculos); o cenário em `CanvasLayer` permanece fixo.
- Alocações por tick de física remanescentes (`get_children()` em Game/Spawner e arrays de retângulos por obstáculo) não causam problema nos limites atuais (stress com máx. ~37 nós vivos), mas o impacto real em frame time/GPU só pode ser confirmado com profiling em Android físico; já foram aplicadas otimizações seguras: shape de obstáculo compartilhado por tipo, varredura sem chamada duplicada, descarte de obstáculos fora da tela à direita, overlays full-screen ocultos quando ociosos, fundos grandes em compressão VRAM ETC2/ASTC e redraw de coletáveis só quando visíveis.
- Os `StyleBox` de painel/botões continuam duplicados entre `pause_menu.tscn`, `game_over.tscn` e `main_menu.tscn` (o `MetaMenu` já usa fábrica própria no estilo do menu); extrair um `Theme` compartilhado .tres exige validação visual no editor ainda não feita.
- O `smoke_test` segue em arquivo único com muitos acessos a membros privados (alguns getters públicos foram expostos, como `get_spawn_count`, `get_distance`, `get_content_text`/`get_action_buttons` no `MetaMenu`); dividir em suítes por domínio é dívida de manutenção incremental.
- Moeda, ícones de power-up e foguete são placeholders desenhados em código (`_draw`) e as skins são paletas `modulate` — aguardando sprites do designer; preços de skins, cadência de power-ups e chance de padrões de moeda ainda não foram balanceados em aparelho.
- Idioma PT/EN/ES (`TranslationServer`) ainda não implementado: textos seguem hardcoded em PT-BR (pendência registrada no plano de sprints).
