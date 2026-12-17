# Roadmap por etapas

O desenvolvimento foi dividido em etapas pequenas, priorizando um núcleo jogável antes de qualquer funcionalidade extra.

## Etapa 0 — Ambiente e estrutura (concluída)

- [x] Git local configurado com identidade `thy8000 <thunaymoreiradesoares@gmail.com>`.
- [x] Godot 4.8 instalado via `winget` (`GodotEngine.GodotEngine`).
- [x] Estrutura de diretórios separando assets, animações, áudio, cenas, scripts, prefabs e documentação.
- [x] `project.godot` configurado para landscape, 16:9, `canvas_items` + `expand` e `gl_compatibility`.
- [x] Documentação inicial (`proposta`, `arquitetura`, `assets`, `roadmap`).

## Etapa 1 — Análise dos assets e extração (concluída)

- [x] Inspeção das folhas originais de 2019.
- [x] Script reproduzível de extração (`tools/extract_assets.gd`).
- [x] Normalização dos quadros do jogador em canvas uniforme.
- [x] Recorte das 6 camadas do cenário e verificação de tileabilidade.
- [x] Geração dos recursos `SpriteFrames` (`tools/build_animations.gd`).
- [x] Preservação das folhas originais em `art_source/`.

## Etapa 2 — Protótipo jogável / MVP (concluída)

- [x] Menu principal com cenário animado e recorde.
- [x] Personagem correndo, pulando e escorregando com animações originais.
- [x] Controles por swipe (toque) + teclado/mouse para desenvolvimento.
- [x] Cenário com rolagem contínua em 6 camadas de paralaxe.
- [x] Geração procedural de 6 variações de obstáculos com dificuldade crescente.
- [x] Sistema de colisão justo (hitboxes ajustadas).
- [x] Pontuação por distância e recorde salvo localmente.
- [x] Tela de Game Over com reinício e retorno ao menu.
- [x] Testes de fumaça headless (200 verificações na época; 430 atualmente) e teste de estresse de 10 min simulados (14 verificações atuais).
- [x] Auditoria de clean code e arquitetura (ver `docs/auditoria-arquitetura.md`).
- [x] Validação visual em 1280×720 (menu, gameplay, pulo, escorregão, Game Over e todos os obstáculos).

## Etapa 3 — Polimento de gameplay e apresentação (em andamento)

- [ ] Playtest em dispositivo Android real e ajuste fino de velocidade, gravidade, intervalos e hitboxes.
- [x] Adicionar áudio: efeitos de pulo, escorregão, dash, pouso, colisão, quase colisão, novo recorde e clique; músicas de menu e corrida (`tools/generate_audio.gd` + autoload `AudioManager`). Sons provisórios procedurais, substituíveis por material licenciado mantendo os nomes.
- [x] Feedback visual extra: partículas de poeira (pulo, pouso, escorregão, dash e corrida), tremor de tela e flash no impacto, vibração no Android, transições com fade entre cenas e animação de entrada do Game Over.
- [ ] Trocar o som do dash (áudio provisório atual em `assets/audio/sfx/dash.wav` ainda não agradou; substituir mantendo o nome e equalizando o novo arquivo).
- [ ] Ícone em alta resolução e ícone adaptativo Android.
- [ ] Avaliar fonte personalizada para a interface.
- [x] Tela de pausa (botão no HUD, `Esc`/`P` e pausa automática ao perder foco) e tutorial contextual persistido (dicas de pulo, escorregão e dash-cancel).
- [ ] Testar em proporções 20:9, 19.5:9 e 4:3.
- [x] Bônus de passagem com aviso no HUD: pulo por folga (`PULO SEGURO` +5, `PULO APERTADO` +15, `PULO NO LIMITE!` +30) e quase colisão ao escorregar (+10).
- [x] Auditoria de segurança, performance e estabilidade (ver `docs/auditoria.md` — snapshot de 15/12) e revisão de qualidade/segurança/performance/arquitetura em 4 lentes (17/12), com correções aplicadas e documentadas em `docs/arquitetura.md`/`docs/plano-sprints.md`.

> Plano detalhado das 3 sprints (polimento → retenção → publicação): [plano-sprints.md](plano-sprints.md).

## Etapa 4 — Build Android e publicação

- [x] SDK Android, JDK 17 e templates do Godot 4.8 instalados nesta máquina.
- [x] Preset Android local (`export_presets.cfg`, ignorado pelo git) gerando `build/bazooka-debug.apk`.
- [ ] Configurar pacote/versão definitivos e assinatura de release (keystore própria, AAB).
- [ ] Adaptar ícone adaptativo, splash, orientação landscape e safe areas (entalhes/notch).
- [ ] Gerar AAB assinado e testar em aparelho físico.
- [ ] Criar política de privacidade e ficha na Google Play Console.

## Etapa 5 — iOS (futura)

- [ ] Validar projeto no exportador iOS (requer macOS + Xcode).
- [ ] Configurar ícone, launch screen, orientação e assinatura.
- [ ] TestFlight e submissão à App Store.

## Pós-MVP (Sprint 2 e 3 — ver `docs/plano-sprints.md`)

- [x] Moedas e coletáveis durante a corrida (Sprint 2).
- [x] Power-ups (Bazooka, escudo, ímã), missões diárias e medalhas (Sprint 2).
- [x] Skins e loja (Sprint 2; idioma PT/EN/ES pendente).
- [ ] Anúncios recompensados (integração com plugin Android/iOS).
- [ ] Rankings online e conquistas.
- [ ] Novos cenários e obstáculos.
