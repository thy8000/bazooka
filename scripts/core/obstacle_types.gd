class_name ObstacleTypes
extends RefCounted
## Identificadores canônicos dos tipos de obstáculo.
##
## Os valores continuam sendo strings (usados em cenas, save/testes e chamadas
## de `Obstacle.setup()`); centralizar aqui evita erros de digitação e mantém
## uma única fonte de verdade para os nomes.

const ROCK_A := "rock_a"
const ROCK_B := "rock_b"
const SHOOTER := "shooter"
const HANGING := "hanging"
const TANK_DRIVE := "tank_drive"
const TANK_WAVE := "tank_wave"

## Tipos estáticos no chão que podem servir de obstáculo extra (duplo).
const COMPANION_TYPES: Array[String] = [ROCK_A, ROCK_B, SHOOTER]

## Tipos do chão que podem seguir um soldado pendurado em uma sequência.
const SEQUENCE_GROUND_TYPES: Array[String] = [ROCK_A, ROCK_B, SHOOTER, TANK_DRIVE, TANK_WAVE]

## Todos os tipos válidos, na ordem de registro.
const ALL_TYPES: Array[String] = [ROCK_A, ROCK_B, SHOOTER, HANGING, TANK_DRIVE, TANK_WAVE]
