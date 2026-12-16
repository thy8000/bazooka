# Plano de implementação em 3 sprints

Plano aprovado para evoluir o Bazooka do MVP jogável até a publicação na Google Play Store, priorizando a experiência de jogo antes de monetização.

| Sprint | Foco | Status | Branch |
|--------|------|--------|--------|
| 1 — Sentir bem | Polimento de gameplay e apresentação | **Concluída** | `dev-sprint-1-polimento` |
| 2 — Motivo para voltar | Retenção e progressão | Planejada | `dev-sprint-2-retencao` (a criar a partir da `dev`) |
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

## Sprint 2 — Motivo para voltar (planejada)

Objetivo: dar progressão e recompensas de longo prazo. Depende parcialmente de novos sprites do designer (moeda, ícones de power-up, skins).

### 2.1 Moedas e coletáveis
- Novo prefab `Coin` (`Area2D`) com sprite do designer (placeholder temporário gerado por código se necessário).
- `CoinSpawner`/padrões de arco integrados ao `ObstacleSpawner` (arcos sobre rochas, linhas baixas sob pendurados, recompensa por dash-cancel).
- Persistência em `SaveData`: seção `[economy] coins`, moedas ganhas por corrida somadas ao final; animação de coleta e SFX.
- HUD mostra moedas da corrida.

### 2.2 Power-ups
- **Bazooka** (temático): ao coletar, o personagem dispara por alguns segundos e destrói obstáculos à frente (projétil + explosão + tremor leve). Prefab `Projectile`/estado no `Player`.
- **Escudo**: absorve uma colisão, com feedback visual e sonoro; `Player` ganha estado `has_shield`.
- **Ímã de moedas** (opcional): atrai moedas próximas por tempo limitado.
- Spawner de power-ups com intervalo mínimo e peso próprio, evitando combinações injustas com sequências da prorrogação.

### 2.3 Missões diárias e medalhas
- 3 missões diárias (ex.: correr 2000 m, pular 20 obstáculos, fazer 5 quase colisões) com seed/data do dia e recompensa em moedas; estado persistido em `SaveData` com reset diário.
- Medalhas por marcos (500 m, 1 km, 1:30, 3:00, 5:00) exibidas no Game Over e desbloqueios cosméticos.

### 2.4 Skins, loja e histórico
- Loja simples no menu: skins de personagem (variações de paleta via `modulate`/shader) compradas com moedas; skin equipada persistida.
- Tela de histórico/estatísticas: top 5 corridas, total de corridas, distância acumulada, moedas totais.
- Configurações: som/música/vibração, idioma (PT/EN/ES via `TranslationServer`), resetar save.

### Critérios de aceite da Sprint 2
- Moedas e power-ups não tornam o jogo injusto: testes de spawner cobrem pesos, distâncias mínimas e interação com duplos/sequências.
- `SaveData` versionado e tolerante a saves antigos (novas seções opcionais).
- `smoke_test` cobrindo economia, missões, loja e power-ups; `stress_test` mantendo limite de nós vivos.
- Sprites finais fornecidos pelo designer substituem placeholders sem mudar código de gameplay.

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

## Próximos passos imediatos

1. Validar a Sprint 1 em aparelho/editor: ouvir os sons, sentir o tremor/partículas e ajustar volumes/constantes.
2. Designer: briefar sprites da Sprint 2 (moeda, ícone de escudo, bazooka/projétil, ícone de medalha, ícone adaptativo) com dimensões e estilos alinhados aos sprites originais.
3. Iniciar a Sprint 2 pela economia de moedas (base para loja, missões e recompensas), mantendo o spawner procedural como fonte única de geração.
