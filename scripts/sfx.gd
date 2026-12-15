extends Node
## Sonidos: efectos cortos y ambiente en bucle (lluvia, pájaros).

const SOUNDS := {
	"exito": preload("res://assets/sfx/exito.wav"),
	"fallo": preload("res://assets/sfx/fallo.wav"),
	"aviso": preload("res://assets/sfx/aviso.wav"),
}
var rain := _loop(preload("res://assets/sfx/lluvia.wav"), -8.0)
var birds := _loop(preload("res://assets/sfx/pajaros.wav"), -14.0)


func _ready() -> void:
	add_child(rain)
	add_child(birds)


func play(name_: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SOUNDS[name_]
	p.volume_db = -6.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Enciende o apaga el ambiente sin cortarlo si ya sonaba.
func set_ambience(is_raining: bool, birds_on: bool) -> void:
	_toggle(rain, is_raining)
	_toggle(birds, birds_on)


func _toggle(p: AudioStreamPlayer, on: bool) -> void:
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()


func _loop(wav: AudioStreamWAV, db: float) -> AudioStreamPlayer:
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = wav.data.size() / 2 # 16 bits mono: 2 bytes por muestra
	var p := AudioStreamPlayer.new()
	p.stream = wav
	p.volume_db = db
	return p
