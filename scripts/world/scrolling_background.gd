class_name ScrollingBackground
extends Node2D
## Cenário com rolagem contínua e paralaxe, montado com as camadas originais.
##
## Cada camada é um Sprite2D repetido horizontalmente (a arte é um tile sem
## emenda de 2044 px). As camadas traseiras ficam em um CanvasLayer atrás do
## gameplay e a vegetação de primeiro plano em um CanvasLayer à frente.

@export var sky_texture: Texture2D
@export var mountains_texture: Texture2D
@export var midground_texture: Texture2D
@export var plants_texture: Texture2D
@export var ground_texture: Texture2D
@export var foreground_texture: Texture2D

## Velocidade de rolagem do mundo, em pixels por segundo. As camadas aplicam
## seus próprios fatores de paralaxe sobre este valor.
@export var scroll_speed: float = 0.0

## Fator de paralaxe do primeiro plano. Precisa ser bem maior que 1.0 (o
## fator do gameplay) para que as árvores atravessem a tela rápido e não
## escondam os obstáculos por muito tempo.
const FOREGROUND_PARALLAX_FACTOR := 1.9

var ground_y: float = GameConfig.VIEW_HEIGHT - GameConfig.GROUND_BOTTOM_MARGIN

var _back_canvas: CanvasLayer
var _front_canvas: CanvasLayer
var _sky_backdrop: ColorRect
var _layers: Array[Dictionary] = []


func _ready() -> void:
	_back_canvas = CanvasLayer.new()
	_back_canvas.name = "BackLayer"
	_back_canvas.layer = -10
	add_child(_back_canvas)

	_sky_backdrop = ColorRect.new()
	_sky_backdrop.name = "SkyBackdrop"
	_sky_backdrop.color = GameConfig.SKY_COLOR
	_sky_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back_canvas.add_child(_sky_backdrop)

	_front_canvas = CanvasLayer.new()
	_front_canvas.name = "FrontLayer"
	_front_canvas.layer = 5
	add_child(_front_canvas)

	_add_layer("sky", sky_texture, 0.04, "ground", -600.0, _back_canvas)
	_add_layer("mountains", mountains_texture, 0.12, "ground", -450.0, _back_canvas)
	_add_layer("midground", midground_texture, 0.25, "ground", -390.0, _back_canvas)
	_add_layer("plants", plants_texture, 0.42, "ground", -215.0, _back_canvas)
	_add_layer("ground", ground_texture, 1.0, "ground", -130.0, _back_canvas)
	_add_layer("foreground", foreground_texture, FOREGROUND_PARALLAX_FACTOR, "bottom", -723.0, _front_canvas)

	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if is_zero_approx(scroll_speed):
		return
	for layer in _layers:
		layer.offset = fposmod(layer.offset + scroll_speed * layer.factor * delta, layer.tile_width)
		_apply_positions(layer)


func _add_layer(
	layer_name: String,
	texture: Texture2D,
	factor: float,
	anchor: String,
	offset_y: float,
	canvas: CanvasLayer
) -> void:
	if texture == null:
		push_warning("Camada '%s' sem textura configurada." % layer_name)
		return
	# Cada camada recebe uma faixa própria de z_index para que as cópias
	# repetidas do tile nunca sejam desenhadas por cima de camadas da frente.
	var layer := {
		"name": layer_name,
		"texture": texture,
		"factor": factor,
		"anchor": anchor,
		"offset_y": offset_y,
		"canvas": canvas,
		"tile_width": float(texture.get_width()),
		"offset": 0.0,
		"y": 0.0,
		"base_z": _layers.size() * 10,
		"sprites": [] as Array[Sprite2D],
	}
	_layers.append(layer)


func _ensure_sprites(layer: Dictionary, view_width: float) -> void:
	var needed := int(ceil(view_width / layer.tile_width)) + 1
	var sprites: Array = layer.sprites
	var canvas: CanvasLayer = layer.canvas
	while sprites.size() < needed:
		var sprite := Sprite2D.new()
		sprite.texture = layer.texture
		sprite.centered = false
		sprite.z_index = layer.base_z + sprites.size()
		canvas.add_child(sprite)
		sprites.append(sprite)


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	ground_y = view_size.y - GameConfig.GROUND_BOTTOM_MARGIN

	for layer in _layers:
		if layer.anchor == "ground":
			layer.y = ground_y + layer.offset_y
		else:
			layer.y = view_size.y + layer.offset_y
		_ensure_sprites(layer, view_size.x)
		_apply_positions(layer)


func _apply_positions(layer: Dictionary) -> void:
	var sprites: Array = layer.sprites
	var tile_width: float = layer.tile_width
	for i in sprites.size():
		sprites[i].position = Vector2(-layer.offset + i * tile_width, layer.y)
