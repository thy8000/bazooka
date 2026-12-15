class_name ScrollingBackground
extends Node2D
## Cenário com rolagem contínua e paralaxe, montado com as camadas originais.
##
## Cada camada é um Sprite2D repetido horizontalmente (a arte é um tile sem
## emenda de 2044 px). As camadas traseiras ficam em um CanvasLayer atrás do
## gameplay e a vegetação de primeiro plano em um CanvasLayer à frente.


## Estado de uma camada de paralaxe (em vez de um Dictionary de chaves
## mágicas): campos tipados deixam o código mais legível e seguro.
class BackgroundLayer:
	extends RefCounted

	var name: String
	var texture: Texture2D
	var factor: float
	var follows_ground: bool
	var offset_y: float
	var canvas: CanvasLayer
	var tile_width: float
	var offset: float = 0.0
	var y: float = 0.0
	var base_z: int
	var sprites: Array[Sprite2D] = []

	func _init(
		layer_name: String,
		layer_texture: Texture2D,
		parallax_factor: float,
		anchor_to_ground: bool,
		vertical_offset: float,
		layer_canvas: CanvasLayer,
		z_base: int
	) -> void:
		name = layer_name
		texture = layer_texture
		factor = parallax_factor
		follows_ground = anchor_to_ground
		offset_y = vertical_offset
		canvas = layer_canvas
		tile_width = float(layer_texture.get_width())
		base_z = z_base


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

var ground_y: float = GameConfig.ground_y_for(GameConfig.VIEW_HEIGHT)

var _back_canvas: CanvasLayer
var _front_canvas: CanvasLayer
var _sky_backdrop: ColorRect
var _layers: Array[BackgroundLayer] = []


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

	_add_layer("sky", sky_texture, 0.04, true, -600.0, _back_canvas)
	_add_layer("mountains", mountains_texture, 0.12, true, -450.0, _back_canvas)
	_add_layer("midground", midground_texture, 0.25, true, -390.0, _back_canvas)
	_add_layer("plants", plants_texture, 0.42, true, -215.0, _back_canvas)
	_add_layer("ground", ground_texture, 1.0, true, -130.0, _back_canvas)
	_add_layer("foreground", foreground_texture, FOREGROUND_PARALLAX_FACTOR, false, -723.0, _front_canvas)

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
	follows_ground: bool,
	offset_y: float,
	canvas: CanvasLayer
) -> void:
	if texture == null:
		push_warning("Camada '%s' sem textura configurada." % layer_name)
		return
	# Cada camada recebe uma faixa própria de z_index para que as cópias
	# repetidas do tile nunca sejam desenhadas por cima de camadas da frente.
	_layers.append(BackgroundLayer.new(
		layer_name,
		texture,
		factor,
		follows_ground,
		offset_y,
		canvas,
		_layers.size() * 10
	))


func _ensure_sprites(layer: BackgroundLayer, view_width: float) -> void:
	var needed := int(ceil(view_width / layer.tile_width)) + 1
	while layer.sprites.size() < needed:
		var sprite := Sprite2D.new()
		sprite.texture = layer.texture
		sprite.centered = false
		sprite.z_index = layer.base_z + layer.sprites.size()
		layer.canvas.add_child(sprite)
		layer.sprites.append(sprite)


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	ground_y = GameConfig.ground_y_for(view_size.y)

	for layer in _layers:
		if layer.follows_ground:
			layer.y = ground_y + layer.offset_y
		else:
			layer.y = view_size.y + layer.offset_y
		_ensure_sprites(layer, view_size.x)
		_apply_positions(layer)


func _apply_positions(layer: BackgroundLayer) -> void:
	for i in layer.sprites.size():
		layer.sprites[i].position = Vector2(-layer.offset + i * layer.tile_width, layer.y)
