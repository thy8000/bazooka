# Bazooka

Endless runner 2D para dispositivos móveis, reconstruído do zero em **Godot 4 + GDScript** a partir da ideia original de 2019 e dos sprites originais da época.

O jogo é horizontal (landscape), pensado para telas 16:9 e adaptável a diferentes resoluções. O objetivo é correr o máximo possível, desviando de rochas, soldados, tanques e soldados pendurados, e superar o próprio recorde.

## Estado atual

O **MVP jogável** está implementado e testado localmente:

- Menu principal com cenário em movimento e personagem correndo.
- Personagem controlável com animações de corrida, pulo e escorregão.
- Controles por gestos de toque (swipe) e teclado para desenvolvimento.
- Cenário com rolagem contínua e paralaxe em 6 camadas.
- Geração procedural de obstáculos com dificuldade crescente e velocidade que aumenta continuamente sem teto (com aceleração maior, mais spawns, obstáculos duplos espaçados e sequências de cima/baixo após 1 min 30 s).
- Colisões e tela de Game Over.
- Pontuação por distância e salvamento local do recorde.
- Reinício da partida e volta ao menu.

Ainda não fazem parte desta etapa: áudio, exportação configurada para Android/iOS, ícone em alta resolução, moedas, skins, loja, anúncios e rankings online. Veja o [roadmap](docs/roadmap.md).

## Tecnologias

- **Engine:** Godot 4.8 (renderizador `gl_compatibility`, voltado a mobilidade).
- **Linguagem:** GDScript.
- **Plataformas-alvo:** Android (primeiro) e iOS (futuro).
- **Versionamento:** Git + GitHub.
- **Ferramentas de apoio:** scripts GDScript em `tools/` para extrair os assets e gerar as animações.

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
| Reiniciar (Game Over) | Botão **Jogar Novamente** | `R` ou `Enter` |
| Voltar ao menu (Game Over) | Botão **Menu Principal** | `Esc` |

Deslizar para baixo no ar acelera a queda e já inicia o escorregão ao pousar.

## Testes

Os testes rodam sem interface gráfica. O `smoke_test` valida 200 verificações e cobre salvamento do recorde (incluindo saves inválidos/corrompidos e escrita atômica), reconhecimento de swipe (`SwipeDetector`), movimentação do jogador, limites do dash, geometria dos obstáculos, geração procedural e integração da cena de jogo. O `stress_test` simula 10 minutos de partida para verificar geração/liberação de obstáculos:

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
│   ├── audio/             # Reservado para efeitos e música
│   ├── fonts/             # Reservado para fontes
│   └── sprites/
│       ├── background/    # 6 camadas tileáveis do cenário
│       ├── obstacles/     # Rochas, atirador, tanques e soldado pendurado
│       ├── player/        # Quadros de corrida, escorregão e pulo
│       └── ui/            # Ícone do aplicativo
├── docs/                  # Proposta, arquitetura, assets, roadmap e auditoria
├── scenes/
│   ├── main_menu.tscn     # Cena principal
│   ├── game.tscn          # Partida
│   ├── prefabs/           # Jogador, obstáculo e cenário rolante reutilizáveis
│   └── ui/                # HUD e Game Over
├── scripts/
│   ├── autoload/          # SaveData (recorde local)
│   ├── core/              # GameConfig, ObstacleTypes (configuração e tipos)
│   ├── game/              # Gameplay, obstáculos e spawner
│   ├── input/             # SwipeDetector (reconhecimento de gestos)
│   ├── player/            # Controle do personagem
│   ├── ui/                # Menu, HUD e Game Over
│   └── world/             # Cenário com paralaxe
├── tests/                 # Testes de fumaça e de estresse headless
├── tools/                 # Extração de assets e geração de animações
├── project.godot
└── .gitignore
```

## Documentação

- [Proposta inicial](docs/proposta.md)
- [Arquitetura e decisões técnicas](docs/arquitetura.md)
- [Inventário e pipeline de assets](docs/assets.md)
- [Roadmap por etapas](docs/roadmap.md)
- [Auditoria de segurança, performance e estabilidade](docs/auditoria.md)
- [Auditoria de clean code e arquitetura](docs/auditoria-arquitetura.md)

## Git

O repositório está configurado localmente com:

```text
user.name  = thy8000
user.email = thunaymoreiradesoares@gmail.com
remote     = https://github.com/thy8000/bazooka.git
```
