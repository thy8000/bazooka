# Plano de implementação em 3 sprints

Plano aprovado para evoluir o Bazooka do MVP jogável até a publicação na Google Play Store, priorizando a experiência de jogo antes de monetização.

| Sprint | Foco | Status | Branch |
|--------|------|--------|--------|
| 1 — Sentir bem | Polimento de gameplay e apresentação | **Concluída** | `dev-sprint-1-polimento` |
| 2 — Motivo para voltar | Retenção e progressão | **Concluída** | `dev-sprint-2-retencao` |
| 3 — Publicar | Build Android, loja e monetização | Planejada | `dev-sprint-3-publicacao` (a criar a partir da `dev`) |

Cada sprint é desenvolvida em sua própria branch, criada a partir da `dev`, e integrada à `dev` ao final da sprint.

---

## Sprint 1 — Sentir bem (concluída)

Objetivo: fazer o jogo "responder" melhor ao toque, com som, impacto visual, pausa, onboarding e transições — sem depender de novos sprites do designer.

### Entregas

- [x] **Áudio**
  - `tools/generate_audio.gd` sintetiza WAVs 16-bit mono (22.050 Hz) de forma reproduzível, sem licenças de terceiros:
    - SFX: `jump`, `slide`, `dash`, `land`, `hit`, `near_miss`, `new_record`, `click`.
    - Músicas em loop: `menu_theme` e `run_theme`.
  - Autoload `AudioManager` (`scripts/autoload/audio_manager.gd`): pool fixo de 8 `AudioStreamPlayer` para SFX, player dedicado para música com fade-in, troca de faixa sem estourar, pausa lógica no Game Over e som de clique nos botões. Volumes-base iniciais (`-4 dB` para SFX, `-12 dB` para música, sem overrides); a equalização é feita no gerador, que normaliza os WAVs para RMS `0,15` (`0,11` em clique e quase/no limite, `0,06` no dash, com passa-baixa e envelopes suaves) e teto de pico `0,85`. SFX importados como PCM para evitar artefatos de compressão.
  - Em execuções headless (testes/CI) os arquivos são carregados e validados, mas a saída física não é iniciada (o driver Dummy segura playbacks em loop até o encerramento).
  - Os arquivos podem ser substituídos por sons licenciados mantendo os mesmos nomes/caminhos.
- [x] **Feedback visual e tátil**
  - `PlayerFx` (`scripts/player/player_fx.gd`): poeira ao pular, pousar, escorregar e usar o dash, além de trilha leve enquanto corre (2 `CPUParticles2D` com textura circular gerada em código).
  - `ScreenShake` (`scripts/fx/screen_shake.gd`): câmera fixa ancorada no canto superior esquerdo usada só para tremor de tela na colisão.
  - Flash de impacto (`ImpactFlash` no HUD) ao colidir.
  - Vibração no Android (`Input.vibrate_handheld`): leve no dash, mais forte na colisão.
  - `Player` ganhou os sinais `dash_started` e o helper `get_hit_rect()`; os sinais `jumped`/`landed`/`slide_started` (antes sem ouvintes) agora alimentam áudio e partículas.
- [x] **Pausa**
  - Botão `II` no HUD, teclas `Esc`/`P` e pausa automática ao perder o foco do app.
  - `PauseMenu` (`scenes/ui/pause_menu.tscn`, `PROCESS_MODE_ALWAYS`): Continuar, Reiniciar e Menu Principal.
  - `get_tree().paused` controla a parada; `game.gd` garante despausar ao sair/reiniciar.
- [x] **Tutorial contextual persistido**
  - Dicas exibidas uma única vez cada e salvas no `SaveData` (seção `[tutorial]`):
    - primeiro obstáculo: "Deslize para cima para pular";
    - primeiro soldado pendurado: "Deslize para baixo para escorregar";
    - primeiro obstáculo após 1 min 30 s: "No ar, deslize para baixo para cair rápido".
- [x] **Bônus de passagem (pulo por folga e quase colisão)**
  - `Obstacle.get_hit_rects()` expõe as hitboxes ativas (corpo + corda no pendurado).
  - `game.gd` acompanha toda a sobreposição horizontal e guarda a menor folga vertical da passagem (`Obstacle.record_pass_gap`/`consume_pass`), evitando o bug em que o pulo só era medido no fim da passagem (quando o jogador já estava alto ou pousando). O cálculo puro das faixas vive em `PassBonus` (`scripts/game/pass_bonus.gd`), testável sem instanciar a cena; o retângulo varrido do obstáculo cobre tunneling em velocidades extremas.
  - Pulos rendem bônus por risco: `PULO SEGURO` +5 (folga > 110 px), `PULO APERTADO` +15 (61–110 px) e `PULO NO LIMITE!` +30 (≤ 60 px), com aviso no HUD e som de quase colisão na faixa mais arriscada.
  - Escorregões raspando sob o soldado pendurado continuam rendendo `QUASE!` +10 (folga ≤ 44 px).
- [x] **Transições entre cenas**
  - Autoload `SceneTransition` (`scripts/autoload/scene_transition.gd`): fade escuro de 0,22 s na saída e 0,25 s na entrada, bloqueio de cliques durante a transição e recuperação/sinal `transition_failed` se a troca falhar.
  - Usado pelo menu (Jogar), Game Over (Jogar Novamente / Menu) e menu de pausa.
- [x] **Game Over e menu**
  - Painel de Game Over com fade-in, botões com som de clique.
  - Música do menu e música de corrida dedicadas.

### Arquivos principais

| Arquivo | Papel |
|---------|-------|
| `tools/generate_audio.gd` | Gera SFX e músicas procedurais em `assets/audio/` |
| `scripts/autoload/audio_manager.gd` | Pool de SFX, música com fade e loop, clique de botões |
| `scripts/autoload/scene_transition.gd` | Fade entre cenas (troca e reload) |
| `scripts/autoload/save_data.gd` | Recorde + dicas de tutorial persistidas |
| `scripts/fx/screen_shake.gd` | Tremor de tela |
| `scripts/player/player_fx.gd` | Partículas de poeira do jogador |
| `scenes/ui/pause_menu.tscn` + `scripts/ui/pause_menu.gd` | Menu de pausa |
| `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` | Botão de pausa, dicas e aviso de bônus |
| `scripts/game/game.gd` | Pausa, tutorial, near-miss, shake/flash/vibração, transições |
| `scripts/game/obstacle.gd` | Retângulos de colisão para near-miss |
| `scripts/game/obstacle_spawner.gd` | Bônus de pontuação |
| `scripts/player/player.gd` | Sinal de dash e hitbox global |

### Validação

- `tests/smoke_test.tscn`: **322 verificações, 0 falhas** (eram 200), incluindo áudio equalizado, pausa (botão/`Esc`/guarda de `resume()`), tutorial, bônus de pulo nas três faixas via `PassBonus`, quase colisão, tunneling em alta velocidade, partículas, caminho inválido de transição, tremor, transições de estado e menu. A troca válida de cena é validada fora da suíte (cena temporária descartada), pois trocar de cena substituiria a própria cena de testes.
- `tests/stress_test.tscn`: **8 verificações, 0 falhas** (10 min simulados).
- `main_menu.tscn` e `game.tscn` executados headless por 120/240 frames sem erros ou avisos.
- Fluxo real de transição validado: menu → jogo → reload com fade, sem transição presa.

### Pendências de validação manual (dependem de dispositivo/uso humano)

- **Trocar o som do dash:** o áudio provisório atual (`assets/audio/sfx/dash.wav`) ainda não agradou; substituir por um novo som mantendo o nome/caminho e equalizando o arquivo (RMS alvo atual do dash: `0,06`).
- Ouvir e ajustar volumes/arranjos no aparelho (os sons são provisórios).
- Perceber a intensidade de partículas, tremor e vibração em um Android real.
- Playtest de sensibilidade e hitboxes em aparelho físico (Etapa 3 do roadmap).

---

## Sprint 2 — Motivo para voltar (concluída)

Objetivo: dar progressão e recompensas de longo prazo. Os visuais novos são placeholders desenhados por código (`_draw`), substituíveis pelos sprites do designer sem mudar o gameplay.

### Entregas
- [x] **2.1 Moedas e coletáveis**
  - `Coin` (`scripts/game/coin.gd`, `scenes/prefabs/coin.tscn`): disco dourado girando, recolhido ao encostar no jogador, com SFX próprio (`coin.wav`, RMS suave).
  - Padrões integrados ao `ObstacleSpawner` (45% das ondas): arco de 5 moedas centrado no obstáculo do chão, seguindo a parábola do pulo na velocidade atual (coleta 5/5 de 420 a 1600 px/s); linha de 5 moedas a 44 px sob o soldado pendurado (alcançável escorregando); e 4 moedas neutras em linha no chão no meio do intervalo entre ondas (70% das ondas, coletáveis correndo).
  - Carteira em `SaveData` (`[economy] coins`): moedas da corrida creditadas uma única vez no Game Over (`record_run`); HUD mostra `MOEDAS` da corrida.
- [x] **2.2 Power-ups** (timer próprio: 1º aos 10 s, depois a cada 16–26 s; pesos escudo 40% / bazooka 35% / ímã 25%; pairam a 150 px do chão)
  - **Bazooka** (6 s): dispara a cada 0,7 s (`Projectile`); foguetes destroem obstáculos do chão à frente (+15 `BOOM!`, explosão + tremor leve). Não alcança o pendurado (altura do tiro).
  - **Escudo**: `Player.has_shield` + anel visual no `PlayerFx`; absorve um golpe (destrói o obstáculo, som/vibração) e abre 45 frames de invulnerabilidade.
  - **Ímã** (8 s): moedas a até 260 px são puxadas ao jogador.
- [x] **2.3 Missões diárias e medalhas**
  - 4 missões definidas (2000 m / 25 obstáculos / 50 moedas / 5 riscos), 3 sorteadas por dia com seed da data do sistema; progresso por corrida acumulado em `record_run` e resgate manual no painel de Missões; virada do dia zera progresso/resgates.
  - Medalhas por pontuação da corrida — Bronze 500, Prata 1500, Ouro 3000, Diamante 6000 — exibidas no Game Over e contadas nas Estatísticas.
- [x] **2.4 Skins, loja, histórico e configurações** (painel `MetaMenu` construído em código, aberto pelos botões LOJA/MISSÕES/ESTATÍSTICAS/CONFIGURAÇÕES do menu)
  - 4 skins por paleta (`SkinCatalog`: Clássico grátis, Verde 150, Deserto 300, Dourado 600) aplicadas via `modulate` no menu e na partida; compra já equipa; posse/equipamento persistem.
  - Estatísticas: partidas, distância total, moedas ganhas, recorde, top 5 e medalhas.
  - Configurações persistidas e aplicadas na hora: som (`AudioManager`), música (liga/desliga com retomada da faixa) e vibração (respeitada em `Game._vibrate`), além de reset total do progresso.
- [ ] **Idioma PT/EN/ES** — pendência registrada: exige `TranslationServer` + arquivos de tradução para todas as telas; não entregar versão parcial misturada.

### Arquivos principais
| Arquivo | Papel |
|---------|-------|
| `scripts/core/skin_catalog.gd` | Skins (nome/preço/paleta) em fonte única |
| `scripts/game/coin.gd` / `power_up.gd` / `projectile.gd` | Coletáveis, power-ups e foguete (placeholders por `_draw`) |
| `scripts/ui/meta_menu.gd` | Painel loja/missões/estatísticas/configurações |
| `scripts/autoload/save_data.gd` | Economia, stats, missões, medalhas, skins e settings (seções novas opcionais) |
| `scripts/game/game.gd` | Coleta, escudo/bazooka/ímã, `record_run` no Game Over |
| `tools/generate_audio.gd` | Novos SFX: `coin`, `powerup`, `shield`, `shoot`, `explosion` |

### Validação
- `tests/smoke_test.tscn`: **430 verificações, 0 falhas**, incluindo menu principal dentro de 720 px, congelamento do cenário/coletáveis no Game Over, save da Sprint 2 (economia/record_run/finish_run/missões diárias/virada do dia/loja/skin/reset com confirmação/recuperação de `.tmp` e `.bak`), toggles de áudio sincronizados por sinal, coleta de moeda e de power-up físico, padrões de moeda e coleta física no pulo/rasteira/moeda neutra, taxa de spawn pós-1:30 (2–3 inimigos na tela), absorção do escudo, foguete destruindo obstáculo, ímã aproximando moeda, crédito da carteira/top 5 no Game Over e ações reais dos painéis do menu (comprar, equipar, resgatar, toggle e reset em dois toques).
- `tests/stress_test.tscn`: **14 verificações, 0 falhas** (10 min com obstáculos, moedas, power-ups, foguetes e ímã; máx. ~37 nós vivos, 0 órfãos).
- `tests/stress_test.tscn`: sem regressão no limite de nós vivos (spawner sem cenas de moeda/power-up nos testes de stress mantém o comportamento anterior).

### Pendências
- **Idioma PT/EN/ES** via `TranslationServer` (todas as telas) — ver acima.
- **Sprites do designer:** moeda, ícones de power-up e foguete são placeholders por `_draw`; skins são paletas `modulate`.
- **Balanceamento em aparelho:** preços de skins (150/300/600), cadência de power-ups e chance de padrões de moeda (45%) precisam de playtest para não quebrar a economia/justiça.

---

## Sprint 3 — Publicar (planejada)

Objetivo: build Android assinado, loja configurada e monetização opcional.

### 3.1 Build Android
- Instalar Android Studio/SDK, JDK e templates de exportação do Godot 4.8.
- `export_presets.cfg` para Android (fora do versionamento de credenciais), pacote `com.thy8000.bazooka`.
- Ícone em alta resolução + ícone adaptativo Android (depende do designer).
- Safe areas (entalhes/notch), orientação landscape, splash e testes em aparelho físico.
- AAB assinado e teste de instalação.

### 3.2 Loja e conformidade
- Política de privacidade e ficha na Google Play Console (classificação, screenshots, descrição).
- Ajustes finais de ícone, fonte e proporções 20:9 / 19.5:9 / 4:3.

### 3.3 Monetização
- Anúncios recompensados opcionais via plugin Android (ex.: continuar/reviver uma vez, dobrar moedas) — nunca interrompendo a corrida.
- Compras no app para remover anúncios e/ou pacotes de moedas (quando definido).
- Ranking online (Play Games Services) e conquistas como evolução pós-lançamento.

### Critérios de aceite da Sprint 3
- Build AAB instalável e jogável em aparelho físico sem erros.
- Ficha da loja aprovada e política de privacidade publicada.
- Anúncios recompensados e compras testados em ambiente de teste da Play Console.

---

### Ajustes pós-auditoria das 4 lentes (17/12/2026)

- Extraídos `PowerUpSystem`, `TutorialCoach`, `RunResultFlow`, `ScoreCounter`, `Collectible`, `InputBindings` e regras puras (`MissionRules`, `MedalRules`, `StatsRules`) para reduzir responsabilidades de `Game`/`SaveData`/`ObstacleSpawner`/`MetaMenu`.
- `SaveData.finish_run` grava recorde + estatísticas em um único save; reset exige confirmação; resgate valida missão do dia; leitura recupera `.bak`/`.tmp`, limita tamanho/entradas; settings sincronizam o `AudioManager` por sinal.
- Performance: fundos grandes em compressão VRAM, overlays full-screen ocultos quando ociosos, shape de obstáculo compartilhado, redraw de coletáveis só quando visíveis, `stress_test` estendido para cobrir os sistemas da Sprint 2.
- Limitações assumidas: profiling em Android físico (frame time/GPU) e validação visual das texturas comprimidas ainda pendentes; `smoke_test` segue monolítico; `Theme` compartilhado entre cenas de UI não foi extraído.

## Próximos passos imediatos

1. Validar em aparelho/editor: ouvir sons, sentir tremor/partículas/vibração, conferir texturas comprimidas e rodar o profiling Android (frame time, memória de vídeo, draw calls).
2. Designer: briefar sprites finais (moeda, ícones de power-up, foguete, medalha, ícone adaptativo) para substituir os placeholders por `_draw` e as skins por paleta.
3. Iniciar a Sprint 3 pela configuração de release Android (keystore/AAB, ícone adaptativo, safe areas/orientação landscape) e depois Play Console/anúncios/compras.
