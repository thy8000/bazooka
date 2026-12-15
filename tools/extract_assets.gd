extends SceneTree
## Extrai os sprites e camadas de cenário a partir das folhas originais de 2019.
##
## Uso (na raiz do projeto):
##   godot --headless --path . --script res://tools/extract_assets.gd
##
## As folhas de origem ficam em res://art_source/ (ignoradas pelo importador do
## Godot) e os arquivos gerados vão para res://assets/sprites/.

const SRC_BG := "res://art_source/background_sheet.png"
const SRC_SPRITES := "res://art_source/sprites_sheet.png"
const SRC_JUMP := "res://art_source/jump_sheet.png"
const SRC_ICON := "res://art_source/icon.png"

const OUT_PLAYER := "res://assets/sprites/player"
const OUT_OBSTACLES := "res://assets/sprites/obstacles"
const OUT_BACKGROUND := "res://assets/sprites/background"
const OUT_UI := "res://assets/sprites/ui"

# Canvas uniforme para todas as animações do jogador (alinha os pés na base).
const PLAYER_CANVAS := Vector2i(190, 150)
const PLAYER_BOTTOM_MARGIN := 6

const TANK_DRIVE_CANVAS := Vector2i(284, 184)
const TANK_WAVE_CANVAS := Vector2i(294, 224)
const TANK_BOTTOM_MARGIN := 4

const HANGING_CANVAS := Vector2i(64, 1000)
const HANGING_ROPE_PERIOD := 24

# --- Mapeamento das folhas originais --------------------------------------
# Retângulos (x, y, largura, altura) obtidos a partir dos componentes opacos
# das folhas. Cada lista mantém a ordem original dos quadros.

const RUN_FRAMES := [
	Rect2i(7, 93, 118, 92),
	Rect2i(155, 101, 111, 106),
	Rect2i(299, 106, 102, 120),
	Rect2i(434, 121, 89, 123),
	Rect2i(561, 120, 106, 107),
	Rect2i(693, 105, 109, 106),
	Rect2i(836, 92, 121, 99),
	Rect2i(977, 102, 115, 106),
	Rect2i(1129, 118, 111, 106),
	Rect2i(1272, 123, 89, 123),
	Rect2i(1416, 114, 100, 120),
	Rect2i(1556, 106, 109, 106),
]

const SLIDE_FRAMES := [
	Rect2i(29, 367, 142, 66),
	Rect2i(192, 367, 153, 66),
	Rect2i(375, 366, 169, 67),
	Rect2i(568, 366, 168, 65),
	Rect2i(758, 365, 169, 67),
	Rect2i(954, 364, 169, 67),
	Rect2i(1149, 364, 131, 67),
]

const JUMP_FRAMES := [
	Rect2i(11, 172, 111, 108),
	Rect2i(212, 170, 125, 102),
	Rect2i(437, 172, 118, 108),
	Rect2i(650, 171, 113, 109),
]

const ROCK_A_RECT := Rect2i(31, 831, 73, 34)
const ROCK_B_RECT := Rect2i(143, 826, 89, 41)
const SHOOTER_RECT := Rect2i(262, 795, 81, 72)

const TANK_DRIVE_FRAMES := [
	Rect2i(461, 703, 268, 165),
	Rect2i(781, 697, 255, 171),
	Rect2i(1097, 692, 245, 176),
	Rect2i(1415, 697, 256, 171),
	Rect2i(1714, 703, 268, 165),
]

const TANK_WAVE_FRAMES := [
	Rect2i(461, 913, 279, 206),
	Rect2i(781, 905, 267, 214),
	Rect2i(1112, 903, 262, 215),
	Rect2i(1429, 905, 267, 214),
]

const HANGING_FRAMES := [
	Rect2i(38, 1291, 54, 488),
	Rect2i(138, 1291, 55, 487),
	Rect2i(243, 1291, 56, 487),
	Rect2i(357, 1291, 55, 487),
	Rect2i(454, 1291, 53, 488),
	Rect2i(561, 1291, 53, 488),
	Rect2i(661, 1291, 53, 488),
	Rect2i(771, 1291, 54, 488),
	Rect2i(879, 1291, 54, 488),
]

# Camadas do cenário no sentido de trás para frente.
const BACKGROUND_LAYERS := {
	"sky": Rect2i(0, 3812, 2044, 541),
	"mountains": Rect2i(0, 3090, 2044, 573),
	"midground": Rect2i(0, 2283, 2044, 561),
	"plants": Rect2i(0, 1871, 2044, 256),
	"ground": Rect2i(0, 1303, 2044, 266),
	"foreground": Rect2i(0, 0, 2044, 723),
}


func _init() -> void:
	var background := _load_image(SRC_BG)
	var sprites := _load_image(SRC_SPRITES)
	var jump := _load_image(SRC_JUMP)
	if background == null or sprites == null or jump == null:
		quit(1)
		return

	for dir in [OUT_PLAYER, OUT_OBSTACLES, OUT_BACKGROUND, OUT_UI]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))

	var count := 0
	count += _extract_player(sprites, jump)
	count += _extract_obstacles(sprites)
	count += _extract_tanks(sprites)
	count += _extract_hanging(sprites)
	count += _extract_background(background)
	count += _extract_icon()

	print("Extração concluída: %d imagens geradas em res://assets/sprites/." % count)
	quit(0)


func _load_image(path: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		push_error("Não foi possível abrir %s" % path)
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


func _save(image: Image, path: String) -> int:
	var abs_path := ProjectSettings.globalize_path(path)
	var err := image.save_png(abs_path)
	if err != OK:
		push_error("Falha ao salvar %s (erro %d)" % [path, err])
		return 0
	print("  -> ", path)
	return 1


func _blank(size: Vector2i) -> Image:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	return image


func _blit_centered_bottom(src: Image, rect: Rect2i, canvas_size: Vector2i, bottom_margin: int) -> Image:
	var canvas := _blank(canvas_size)
	var dest := Vector2i(
		(canvas_size.x - rect.size.x) / 2,
		canvas_size.y - bottom_margin - rect.size.y
	)
	canvas.blit_rect(src, rect, dest)
	return canvas


func _extract_player(sprites: Image, jump: Image) -> int:
	var count := 0
	var groups := {
		"run": [sprites, RUN_FRAMES],
		"slide": [sprites, SLIDE_FRAMES],
		"jump": [jump, JUMP_FRAMES],
	}
	for anim_name in groups:
		var source: Image = groups[anim_name][0]
		var rects: Array = groups[anim_name][1]
		var dir_path := "%s/%s" % [OUT_PLAYER, anim_name]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		for i in rects.size():
			var frame := _blit_centered_bottom(source, rects[i], PLAYER_CANVAS, PLAYER_BOTTOM_MARGIN)
			count += _save(frame, "%s/%s_%02d.png" % [dir_path, anim_name, i + 1])
	return count


func _extract_obstacles(sprites: Image) -> int:
	var count := 0
	var items := {
		"rock_pile_a": ROCK_A_RECT,
		"rock_pile_b": ROCK_B_RECT,
		"shooter": SHOOTER_RECT,
	}
	for item_name in items:
		var rect: Rect2i = items[item_name]
		var image := _blank(rect.size)
		image.blit_rect(sprites, rect, Vector2i.ZERO)
		count += _save(image, "%s/%s.png" % [OUT_OBSTACLES, item_name])
	return count


func _extract_tanks(sprites: Image) -> int:
	var count := 0
	var anims := {
		"tank_drive": [TANK_DRIVE_FRAMES, TANK_DRIVE_CANVAS],
		"tank_wave": [TANK_WAVE_FRAMES, TANK_WAVE_CANVAS],
	}
	for anim_name in anims:
		var rects: Array = anims[anim_name][0]
		var canvas_size: Vector2i = anims[anim_name][1]
		var dir_path := "%s/%s" % [OUT_OBSTACLES, anim_name]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		for i in rects.size():
			var frame := _blit_centered_bottom(sprites, rects[i], canvas_size, TANK_BOTTOM_MARGIN)
			count += _save(frame, "%s/%s_%02d.png" % [dir_path, anim_name, i + 1])
	return count


func _extract_hanging(sprites: Image) -> int:
	var count := 0
	var dir_path := "%s/hanging" % OUT_OBSTACLES
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	for i in HANGING_FRAMES.size():
		var rect: Rect2i = HANGING_FRAMES[i]
		var canvas := _blank(HANGING_CANVAS)
		var dest := Vector2i((HANGING_CANVAS.x - rect.size.x) / 2, HANGING_CANVAS.y - rect.size.y)
		canvas.blit_rect(sprites, rect, dest)

		# Estende a corda para cima repetindo o trecho inicial (tile vertical),
		# para que o obstáculo possa ficar pendurado a partir do topo da tela.
		var scratch := _blank(rect.size)
		scratch.blit_rect(sprites, rect, Vector2i.ZERO)
		for y in range(0, dest.y):
			var src_row := posmod(y - dest.y, HANGING_ROPE_PERIOD)
			for x in range(rect.size.x):
				var pixel := scratch.get_pixel(x, src_row)
				if pixel.a > 0.0:
					canvas.set_pixel(dest.x + x, y, pixel)

		count += _save(canvas, "%s/hanging_%02d.png" % [dir_path, i + 1])
	return count


func _extract_background(background: Image) -> int:
	var count := 0
	for layer_name in BACKGROUND_LAYERS:
		var rect: Rect2i = BACKGROUND_LAYERS[layer_name]
		var image := _blank(rect.size)
		image.blit_rect(background, rect, Vector2i.ZERO)
		count += _save(image, "%s/%s.png" % [OUT_BACKGROUND, layer_name])
	return count


func _extract_icon() -> int:
	var icon := _load_image(SRC_ICON)
	if icon == null:
		return 0
	return _save(icon, "%s/icon.png" % OUT_UI)
