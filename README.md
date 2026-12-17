# Bazooka

Endless runner 2D para dispositivos móveis, reconstruído do zero em **Godot 4 + GDScript** a partir da ideia original de 2019 e dos sprites originais da época.

O jogo é horizontal (landscape), pensado para telas 16:9 e adaptável a diferentes resoluções. O objetivo é correr o máximo possível, desviando de rochas, soldados, tanques e soldados pendurados, e superar o próprio recorde.

## Estado atual

O **MVP jogável** está implementado; a **Sprint 1 (polimento)** e a **Sprint 2 (retenção e progressão)** foram concluídas:

- Menu principal com cenário em movimento, personagem correndo e música própria.
- Personagem controlável com animações de corrida, pulo e escorregão.
- Controles por gestos de toque (swipe) e teclado para desenvolvimento.
- Cenário com rolagem contínua e paralaxe em 6 camadas.
- Geração procedural de obstáculos com dificuldade crescente e velocidade que aumenta continuamente sem teto (com aceleração maior, mais spawns, obstáculos duplos espaçados e sequências de cima/baixo após 1 min 30 s).
- Colisões e tela de Game Over com fade-in.
- Pontuação por distância + bônus de **pulo por folga** (+5 seguro, +15 apertado, +30 no limite) e **quase colisão** ao escorregar sob o pendurado (+10), com salvamento local do recorde.
- **Áudio** completo com sons e músicas provisórios procedurais (pool de SFX, música em loop com fade, clique nos botões).
- **Feedback** de pulo, pouso, escorregão e dash: partículas de poeira, tremor de tela e flash na colisão, vibração no Android.
- **Pausa** pelo botão `II` no HUD, teclas `Esc`/`P` ou automaticamente ao perder o foco do app, com menu de pausa (Continuar, Reiniciar, Menu).
- **Tutorial contextual** persistido: dicas de pulo, escorregão e dash-cancel aparecem uma única vez cada.
- **Transições** com fade entre menu, jogo, reinício e Game Over.
- Reinício da partida e volta ao menu.
- **Moedas** em padrões centrados por onda (arco que acompanha o pulo na velocidade atual sobre obstáculos do chão e linha baixa ao alcance do escorregão sob o pendurado), mais linhas neutras entre ondas; creditadas na carteira ao fim da corrida; HUD mostra as moedas da corrida atual.
- **Dificuldade após 1:30:** intervalos de spawn caem para `0,74–0,94 s` e encurtam em 2 min até `0,58–0,78 s`, mantendo em média 2–3 inimigos visíveis na tela (com 50% de duplos/sequências no início da prorrogação).
- **Power-ups**: escudo (absorve um golpe), bazooka (foguetes que destroem obstáculos do chão por 6 s) e ímã (atraí moedas por 8 s).
- **Missões diárias** (3 por dia, com recompensa em moedas), **medalhas** por pontuação (Bronze→Diamante) no Game Over e **estatísticas** (partidas, distância, top 5).
- **Loja de skins** no menu (4 paletas via `modulate`, compradas/equipadas com moedas) e **configurações** de som, música e vibração (persistidas); reset total do progresso disponível.

Ainda não fazem parte: publicação Android/iOS (Sprint 3 — há apenas preset/APK debug local), ícone em alta resolução, idioma PT/EN/ES, sprites finais do designer (moeda/power-ups são placeholders por desenho em código), anúncios e rankings online. O plano das sprints está em [docs/plano-sprints.md](docs/plano-sprints.md) e o [roadmap](docs/roadmap.md).

## Tecnologias

- **Engine:** Godot 4.8 (renderizador `gl_compatibility`, voltado a mobilidade).
- **Linguagem:** GDScript.
- **Plataformas-alvo:** Android (primeiro) e iOS (futuro).
- **Versionamento:** Git + GitHub.
- **Ferramentas de apoio:** scripts GDScript em `tools/` para extrair os assets, gerar as animações e sintetizar os áudios provisórios.

## Como executar

Pré-requisitos: Godot 4.8 ou mais recente na linha 4.x.

1. Abra a pasta do repositório no Godot (importe o `project.godot`).
2. Execute o projeto com **F5** (a cena principal é `scenes/main_menu.tscn`).

Pela linha de comando:

```bash
godot --path .            # roda o jogo
godot --headless --path . --import   # reimporta os assets
```

### Controles

| Ação | Toque (mobile) | Teclado (desenvolvimento) |
|------|----------------|---------------------------|
| Pular | Deslizar para cima | `Espaço`, `W` ou `↑` |
| Escorregar | Deslizar para baixo | `S` ou `↓` |
| Pausar / retomar | Botão `II` no HUD; **Continuar** no menu de pausa | `Esc` ou `P` |
| Reiniciar (Game Over) | Botão **Jogar Novamente** | `R` (ou `Enter` no botão focado) |
| Reiniciar (Pausa) | Botão **Reiniciar** no menu de pausa | Somente pelo botão (`Esc`/`P` apenas continua) |
| Voltar ao menu (Game Over/Pausa) | Botão **Menu Principal** | `Esc` |

Deslizar para baixo no ar acelera a queda (dash) e já inicia o escorregão ao pousar. Perder o foco do app durante a partida pausa automaticamente. Cada pulo rende bônus conforme a menor folga vertical durante a passagem: **PULO SEGURO** +5 (mais de 110 px), **PULO APERTADO** +15 (61–110 px) ou **PULO NO LIMITE!** +30 (até 60 px). Escorregar raspando sob o soldado pendurado rende **QUASE!** +10.

## Testes

Os testes rodam sem interface gráfica. O `smoke_test` valida 430 verificações e cobre salvamento do recorde, dicas e progressão da Sprint 2 (economia, estatísticas, missões diárias/virada do dia, loja/skins, `finish_run` em save único, reset com confirmação, recuperação de `.tmp`/`.bak`; incluindo saves inválidos/corrompidos e escrita atômica), reconhecimento de swipe (`SwipeDetector`), cálculo puro de bônus (`PassBonus`), áudio (`AudioManager`, incluindo equalização de RMS, picos e toggles sincronizados por sinal), movimentação do jogador, limites do dash, geometria dos obstáculos, tremor de tela, geração procedural, padrões de moeda (arco centrado no pulo, linha do escorregão e moedas neutras, com coleta física em várias velocidades), taxa de spawn pós-1:30, escudo/bazooka/ímã, coleta física de power-up, pausa (botão, `Esc` e guarda de transição), bônus de pulo (três faixas), quase colisão, tunneling em alta velocidade, tutorial contextual (`TutorialCoach`), partículas (`PlayerFx`), caminho inválido/guarda de `SceneTransition`, ações reais dos painéis de meta-jogo (comprar/equipar/resgatar/toggle/reset) e integração das cenas de jogo e menu. O `stress_test` simula 10 minutos de partida com obstáculos, moedas, power-ups, foguetes e ímã para verificar limites de nós vivos, ausência de órfãos e liberação (14 verificações):

```bash
godot --headless --path . res://tests/smoke_test.tscn
godot --headless --path . res://tests/stress_test.tscn
```

A saída termina com `Testes concluídos: N verificações, nenhuma falha.` (ou `Estresse concluído: ...`).

## Estrutura do projeto

```text
bazooka/
├── art_source/            # Folhas originais de 2019 (ignoradas pelo importador)
├── assets/
│   ├── animations/        # Recursos SpriteFrames (.tres) gerados
│   ├── audio/
│   │   ├── music/         # Músicas procedurais em loop (menu_theme, run_theme)
│   │   └── sfx/           # Efeitos sonoros procedurais (jump, slide, dash, ...)
│   ├── fonts/             # Reservado para fontes
│   └── sprites/
│       ├── background/    # 6 camadas tileáveis do cenário
│       ├── obstacles/     # Rochas, atirador, tanques e soldado pendurado
│       ├── player/        # Quadros de corrida, escorregão e pulo
│       └── ui/            # Ícone do aplicativo
├── docs/                  # Proposta, arquitetura, assets, roadmap, plano de sprints e auditorias
├── scenes/
│   ├── main_menu.tscn     # Cena principal
│   ├── game.tscn          # Partida
│   ├── prefabs/           # Jogador, obstáculo, moeda, power-up e cenário rolante
│   └── ui/                # HUD, Game Over, menu de pausa e MetaMenu
├── scripts/
│   ├── autoload/          # SaveData, AudioManager e SceneTransition
│   ├── core/              # GameConfig, ObstacleTypes, InputBindings, SkinCatalog, Mission/Medal/StatsRules
│   ├── fx/                # ScreenShake (tremor de tela)
│   ├── game/              # Game, obstáculos/spawner, PowerUpSystem, Collectible (Coin/PowerUp), Projectile, PassBonus, TutorialCoach, RunResultFlow, ScoreCounter
│   ├── input/             # SwipeDetector (reconhecimento de gestos)
│   ├── player/            # Controle do personagem e PlayerFx (partículas)
│   ├── ui/                # Menu, HUD, Game Over, menu de pausa e MetaMenu
│   └── world/             # Cenário com paralaxe
├── tests/                 # Testes de fumaça e de estresse headless
├── tools/                 # Extração de assets, animações e geração de áudio
├── project.godot
└── .gitignore
```

### Gerar novamente os áudios provisórios

```bash
godot --headless --path . --script res://tools/generate_audio.gd
godot --headless --path . --import
```

Os WAVs podem ser substituídos por sons licenciados mantendo os mesmos nomes (ver [docs/assets.md](docs/assets.md)).

## Documentação

- [Proposta inicial](docs/proposta.md)
- [Arquitetura e decisões técnicas](docs/arquitetura.md)
- [Inventário e pipeline de assets](docs/assets.md)
- [Roadmap por etapas](docs/roadmap.md)
- [Plano de implementação em 3 sprints](docs/plano-sprints.md)
- [Auditoria de segurança, performance e estabilidade](docs/auditoria.md)
- [Auditoria de clean code e arquitetura](docs/auditoria-arquitetura.md)

## Git

O repositório está configurado localmente com:

```text
user.name  = thy8000
user.email = thunaymoreiradesoares@gmail.com
remote     = https://github.com/thy8000/bazooka.git
```
