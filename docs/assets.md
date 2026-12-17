# Inventário e pipeline de assets

Os materiais originais de 2019 foram recebidos em `ARQUIVOS PARA THUNA 1280X720.rar`. As folhas de origem foram preservadas em `art_source/` (com um `.gdignore` para o Godot não tentar importá-las) e os arquivos utilizados pelo jogo são gerados em `assets/`.

## Arquivos de origem

| Arquivo em `art_source/` | Origem no RAR | Dimensões | Conteúdo |
|--------------------------|---------------|-----------|----------|
| `background_sheet.png` | `CENARIO 1280X720 PARA ANIMAR.png` | `2044 × 5719` | Camadas do cenário + composição de referência |
| `sprites_sheet.png` | `SPRITES 1280X720.png` | `2000 × 1838` | Corrida, escorregão, obstáculos, tanques e soldado pendurado |
| `jump_sheet.png` | `SPRITES PULO 1280X720.png` | `833 × 323` | 4 quadros da animação de pulo |
| `icon.png` | `ICONE.png` | `100 × 100` | Ícone do aplicativo |

O RAR também continha `EXEMPLOS/exemplo resolução.jpg`, `EXEMPLOS/teste.gif` e uma composição de referência dentro da folha de cenário. Eles serviram de guia visual para montar o layout e não são carregados pelo jogo.

## Como os assets foram extraídos

Os sprites estavam em folhas com vários quadros e rótulos em texto. Em vez de recortar manualmente, foi criado um pipeline reproduzível:

1. `tools/extract_assets.gd` lê as folhas de `art_source/` e grava PNGs RGBA em `assets/sprites/`:
   - **Jogador:** todos os quadros são normalizados em um canvas uniforme de `190 × 150 px`, com a base alinhada a `6 px` da borda inferior. Assim as animações não tremem ao trocar de quadro.
   - **Tanques:** canvas fixo por animação (`284 × 184` para `tank_drive`, `294 × 224` para `tank_wave`), base alinhada a `4 px` da borda.
   - **Soldado pendurado:** canvas de `64 × 1000 px`. A corda original tem ~`488 px`; o trecho inicial é repetido para cima (tile vertical de 24 linhas) para que ela venha de fora do topo da tela mesmo em telas 4:3.
   - **Rochas e atirador:** recorte justo da área opaca.
   - **Cenário:** as 6 camadas são recortadas da folha original, cada uma com `2044 px` de largura.
   - **Ícone:** copiado diretamente.
2. `godot --headless --path . --import` importa os PNGs gerados.
3. `tools/build_animations.gd` monta os recursos `SpriteFrames` (`.tres`) em `assets/animations/`.

### Comandos para regenerar tudo

Na raiz do projeto:

```bash
godot --headless --path . --script res://tools/extract_assets.gd
godot --headless --path . --import
godot --headless --path . --script res://tools/build_animations.gd
```

## Mapa das folhas originais

### Personagem (`sprites_sheet.png` e `jump_sheet.png`)

| Animação | Quadros | Recorte na folha | Arquivos gerados |
|----------|---------|------------------|------------------|
| Correndo | 12 | Linha superior de `sprites_sheet.png` | `assets/sprites/player/run/run_01..12.png` |
| Rasteira (escorregão) | 7 | Faixa intermediária | `assets/sprites/player/slide/slide_01..07.png` |
| Pulo | 4 | `jump_sheet.png` (saída do chão, subindo, altura máxima, caindo) | `assets/sprites/player/jump/jump_01..04.png` |
| Tanque | 5 | Linha "Animação tanque" (superior) | `assets/sprites/obstacles/tank_drive/tank_drive_01..05.png` |
| Tanque com soldado | 4 | Linha "Animação tanque" (inferior) | `assets/sprites/obstacles/tank_wave/tank_wave_01..04.png` |
| Soldado pendurado | 9 | Base da folha | `assets/sprites/obstacles/hanging/hanging_01..09.png` |
| Rocha pequena | 1 | "Obstáculos" | `assets/sprites/obstacles/rock_pile_a.png` |
| Rocha grande | 1 | "Obstáculos" | `assets/sprites/obstacles/rock_pile_b.png` |
| Soldado atirador | 1 | "Obstáculos" | `assets/sprites/obstacles/shooter.png` |

### Cenário (`background_sheet.png`)

| Camada | Recorte (x, y, largura, altura) | Uso no jogo | Fator de paralaxe |
|--------|----------------------------------|-------------|-------------------|
| `foreground.png` | `0, 0, 2044, 723` | Vegetação e cipó em primeiro plano | `1.90` |
| `ground.png` | `0, 1303, 2044, 266` | Faixa de terra e cerca baixa | `1.00` |
| `plants.png` | `0, 1871, 2044, 256` | Bazucas/plantas verdes | `0.42` |
| `midground.png` | `0, 2283, 2044, 561` | Rochas, postes e placas "BAZOOKA" | `0.25` |
| `mountains.png` | `0, 3090, 2044, 573` | Montanhas ao fundo | `0.12` |
| `sky.png` | `0, 3812, 2044, 541` | Céu com nuvens | `0.04` |

As camadas têm `2044 px` de largura e são tileáveis horizontalmente (a primeira e a última coluna coincidem, verificado durante a análise). O jogo usa repetição horizontal com `fposmod`, sem emendas visíveis.

Posicionamento vertical no jogo (referência para `1280 × 720`, com `ground_y = 602`):

| Camada | Topo na tela |
|--------|--------------|
| Céu | `ground_y - 600 = 2` |
| Montanhas | `ground_y - 450 = 152` |
| Meio-fundo | `ground_y - 390 = 212` |
| Plantas | `ground_y - 215 = 387` |
| Chão | `ground_y - 130 = 472` |
| Primeiro plano | `altura_tela - 723 = -3` |

## Recursos de animação gerados

| Recurso | Animações | Velocidade | Loop |
|---------|-----------|------------|------|
| `assets/animations/player_frames.tres` | `run`, `slide`, `jump` | 13 / 12 / manual | sim / sim / não |
| `assets/animations/hanging_frames.tres` | `hang` | 8 fps | sim |
| `assets/animations/tank_drive_frames.tres` | `drive` | 8 fps | sim |
| `assets/animations/tank_wave_frames.tres` | `wave` | 8 fps | sim |

## Áudio procedural (provisório)

O pacote original não tinha áudio. Para não atrasar o polimento nem depender de licenças, `tools/generate_audio.gd` sintetiza WAVs 16-bit mono a 22.050 Hz de forma reproduzível (seed fixa):

| Pasta | Arquivo | Uso | Duração |
|-------|---------|-----|---------|
| `assets/audio/sfx/` | `jump.wav` | Pulo (e dash-cancel) | 0,20 s |
| | `slide.wav` | Escorregão | 0,30 s |
| | `dash.wav` | Dash aéreo | 0,26 s |
| | `land.wav` | Pouso | 0,14 s |
| | `hit.wav` | Colisão | 0,45 s |
| | `near_miss.wav` | Bônus de pulo no limite e quase colisão | 0,28 s |
| | `new_record.wav` | Novo recorde | 0,85 s |
| | `click.wav` | Clique em botões | 0,10 s |
| | `coin.wav` | Coleta de moeda | 0,18 s |
| | `powerup.wav` | Coleta de power-up | 0,35 s |
| | `shield.wav` | Escudo absorvendo golpe | 0,20 s |
| | `shoot.wav` | Disparo da bazooka | 0,18 s |
| | `explosion.wav` | Explosão do foguete | 0,45 s |
| `assets/audio/music/` | `menu_theme.wav` | Música do menu (loop) | 17,88 s |
| | `run_theme.wav` | Música da corrida (loop) | 14,01 s |

Para regenerar e importar:

```bash
godot --headless --path . --script res://tools/generate_audio.gd
godot --headless --path . --import
```

Os arquivos são **provisórios** e **equalizados na geração**: `tools/generate_audio.gd` normaliza a maioria das faixas para RMS `0,15`, clique, moeda e quase/no limite para RMS `0,11` e o dash para RMS `0,06`, todos com teto de pico `0,85` e sem saturação. Pulo, dash, clique e quase/no limite usam seno/triangular com ataques e releases suaves, ruído bem filtrado e passa-baixa para não soar estourados; os SFX são importados como PCM (`compress/mode=0`) e as músicas em QOA. Podem ser substituídos por sons licenciados ou produzidos sob medida mantendo os mesmos nomes e caminhos — nesse caso, equalize os novos arquivos também (o `AudioManager` usa `-4 dB` para SFX e `-12 dB` para música, sem overrides por som).

## Observações e pendências de arte

- **Áudio pendente:** trocar o som do dash (`assets/audio/sfx/dash.wav`) — o provisório sintetizado ainda não agradou; manter o mesmo nome e equalizar o substituto (RMS alvo `0,06` ou ajustar no gerador/AudioManager).
- O ícone original é `100 × 100 px`; para Google Play/App Store será preciso produzir um ícone em alta resolução (ex.: `512 × 512`) e o ícone adaptativo Android.
- Não havia fontes no pacote; a interface usa a fonte padrão do Godot. `assets/fonts/` segue reservado para quando uma fonte personalizada for definida.
- Os áudios atuais são procedurais/provisórios (ver seção acima); a Sprint 2 precisará de sprites novos do designer (moeda, ícones de power-up, medalha e ícone adaptativo) — ver `docs/plano-sprints.md`.
- **Texturas (memória de GPU):** os 6 fundos grandes (`assets/sprites/background/*.png.import`) são importados como **VRAM comprimido** (`compress/mode=2`, usando ETC2/ASTC habilitado no projeto) para reduzir a memória de vídeo; sprites pequenos (jogador, obstáculos, UI) permanecem em lossless. A qualidade visual dos fundos comprimidos precisa ser conferida em aparelho real.
- Os arquivos `.import` e `.uid` gerados pelo Godot fazem parte do projeto e devem ser versionados junto com os assets.
