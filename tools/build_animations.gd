extends SceneTree
## Gera os recursos SpriteFrames (.tres) a partir dos quadros extraídos.
##
## Uso (na raiz do projeto, após extrair os assets e importá-los no Godot):
##   godot --headless --path . --import
##   godot --headless --path . --script res://tools/build_animations.gd

const OUTPUT_DIR := "res://assets/animations"

const RESOURCES := {
	"player_frames.tres": {
		"run": {"dir": "res://assets/sprites/player/run", "speed": 13.0, "loop": true},
		"slide": {"dir": "res://assets/sprites/player/slide", "speed": 12.0, "loop": true},
		"jump": {"dir": "res://assets/sprites/player/jump", "speed": 1.0, "loop": false},
	},
	"hanging_frames.tres": {
		"hang": {"dir": "res://assets/sprites/obstacles/hanging", "speed": 8.0, "loop": true},
	},
	"tank_drive_frames.tres": {
		"drive": {"dir": "res://assets/sprites/obstacles/tank_drive", "speed": 8.0, "loop": true},
	},
	"tank_wave_frames.tres": {
		"wave": {"dir": "res://assets/sprites/obstacles/tank_wave", "speed": 8.0, "loop": true},
	},
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var failed := false

	for file_name in RESOURCES:
		var animation_defs: Dictionary = RESOURCES[file_name]
		var frames := SpriteFrames.new()
		if frames.has_animation(&"default"):
			frames.remove_animation(&"default")

		for anim_name in animation_defs:
			var def: Dictionary = animation_defs[anim_name]
			var paths := _list_pngs(def.dir)
			if paths.is_empty():
				push_error("Nenhum quadro encontrado em %s" % def.dir)
				failed = true
				continue

			frames.add_animation(anim_name)
			frames.set_animation_loop(anim_name, def.loop)
			frames.set_animation_speed(anim_name, def.speed)
			for path in paths:
				var texture := load(path) as Texture2D
				if texture == null:
					push_error("Falha ao carregar textura %s" % path)
					failed = true
					continue
				frames.add_frame(anim_name, texture)

		var out_path := "%s/%s" % [OUTPUT_DIR, file_name]
		var err := ResourceSaver.save(frames, out_path)
		if err != OK:
			push_error("Falha ao salvar %s (erro %d)" % [out_path, err])
			failed = true
		else:
			print("  -> ", out_path)

	if failed:
		quit(1)
		return
	print("Animações geradas com sucesso.")
	quit(0)


func _list_pngs(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return result
	for file_name in dir.get_files():
		if file_name.ends_with(".png"):
			result.append("%s/%s" % [dir_path, file_name])
	result.sort()
	return result
