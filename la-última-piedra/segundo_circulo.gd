extends Area2D

@export var ruta_fray: NodePath
@export var ruta_label_dialogo: NodePath
@export var tiempo_por_linea: float = 4.0
@export var duracion_desvanecer_fray: float = 0.9

var fray: Node2D = null
var label_dialogo: Label = null
var cantuna: Node2D = null
var ya_entro: bool = false

func _ready() -> void:
	if ruta_fray != NodePath(""):
		fray = get_node_or_null(ruta_fray) as Node2D
	if ruta_label_dialogo != NodePath(""):
		label_dialogo = get_node_or_null(ruta_label_dialogo) as Label

	if fray:
		fray.visible = false
	if label_dialogo:
		label_dialogo.visible = false
		label_dialogo.text = ""

	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if ya_entro:
		return
	if body.name == "Cantuna":
		ya_entro = true
		cantuna = body
		_ejecutar_escena()

func _decir(texto: String, duracion: float = -1.0) -> void:
	_poner_cantuna_quieto()
	var espera: float = tiempo_por_linea if duracion < 0.0 else duracion
	if label_dialogo:
		label_dialogo.text = texto
		label_dialogo.visible = true
	await get_tree().create_timer(espera).timeout

func _ocultar_dialogo() -> void:
	if label_dialogo:
		label_dialogo.text = ""
		label_dialogo.visible = false

func _reproducir_anim(nodo: Node, nombre_anim: String) -> void:
	if not nodo:
		return
	var sprite := nodo.find_child("AnimatedSprite2D", true, false) as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(nombre_anim):
		sprite.speed_scale = 1.0
		sprite.play(nombre_anim)

func _poner_cantuna_quieto() -> void:
	if not cantuna:
		return
	var sprite := cantuna.find_child("AnimatedSprite2D", true, false) as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("quieto"):
		sprite.speed_scale = 1.0
		sprite.play("quieto")

func _desvanecer_fray() -> void:
	if not fray:
		return

	fray.visible = true
	var transcurrido: float = 0.0
	while transcurrido < duracion_desvanecer_fray:
		var delta: float = get_process_delta_time()
		transcurrido += delta
		var alpha: float = clamp(1.0 - (transcurrido / duracion_desvanecer_fray), 0.0, 1.0)
		fray.modulate.a = alpha
		_poner_cantuna_quieto()
		await get_tree().process_frame

	fray.visible = false
	fray.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _ejecutar_escena() -> void:
	# 1. Bloquear movimiento de Cantuña y dejarlo en "quieto"
	if cantuna and "en_cinematica" in cantuna:
		cantuna.en_cinematica = true
	_poner_cantuna_quieto()

	# 2. Aparece el Fray frente a Cantuña y le reclama
	if fray:
		fray.visible = true
		fray.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_reproducir_anim(fray, "walk_down")

	await _decir("FRAY: ¡Detente ahí, Cantuña! El plazo vence mañana al alba.", 4.5)
	await _decir("CANTUÑA: Padre, es imposible... las piedras no alcanzan.", 4.0)

	# 3. El Fray se da media vuelta y queda de espaldas
	if fray:
		_reproducir_anim(fray, "walk_up")

	await _decir("FRAY: No es mi problema. O terminas esta noche o vas preso.", 4.2)

	# 4. Posesión del Diablo (el Fray se oscurece y habla con voz grave)
	if fray:
		fray.modulate = Color(0.15, 0.15, 0.2, 1.0)

	await _decir("EL DIABLO: Yo levanto los muros antes del alba... a cambio de tu alma.", 4.8)
	await _decir("CANTUÑA: Hecho. Pero ni una sola piedra puede faltar.", 4.2)
	await _decir("EL DIABLO: Así será.", 3.2)

	# 5. El Fray vuelve a la normalidad, dice su última línea y se va desvaneciendo poco a poco
	if fray:
		fray.modulate = Color(1.0, 1.0, 1.0, 1.0)
		fray.visible = true
		_reproducir_anim(fray, "walk_down")

	await _decir("FRAY: ...¿Qué pasó? Mejor sigo mi camino.", 3.8)
	await _desvanecer_fray()
	_ocultar_dialogo()

	# 6. Devolver control a Cantuña
	if cantuna and "en_cinematica" in cantuna:
		cantuna.en_cinematica = false
