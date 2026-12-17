class_name InputBindings
extends RefCounted
## Mapeamento único das teclas de desenvolvimento (teclado). A entrada de toque
## continua baseada em gestos pelo `SwipeDetector`; centralizar aqui evita
## listas de teclas duplicadas entre `Game` e `PauseMenu`.

const JUMP_KEYS: Array[Key] = [KEY_SPACE, KEY_UP, KEY_W]
const SLIDE_KEYS: Array[Key] = [KEY_DOWN, KEY_S]
const PAUSE_KEYS: Array[Key] = [KEY_ESCAPE, KEY_P]


static func is_jump_key(keycode: Key) -> bool:
	return JUMP_KEYS.has(keycode)


static func is_slide_key(keycode: Key) -> bool:
	return SLIDE_KEYS.has(keycode)


static func is_pause_key(keycode: Key) -> bool:
	return PAUSE_KEYS.has(keycode)
