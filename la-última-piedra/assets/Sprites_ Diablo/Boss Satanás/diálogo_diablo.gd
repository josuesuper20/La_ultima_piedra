
extends Area2D

@export var tiempo_por_linea: float = 3.5
@export var velocidad_escritura: float = 34.0

@export var anim_diablo_hablando: String = "Caminar_izquierda"
@export var anim_diablo_quieto: String = "RESET"
@export var anim_retrato_diablo: String = "satanás"

@export var escala_retrato_cantuna: Vector2 = Vector2(2.0, 2.0)
@export var escala_retrato_diablo: Vector2 = Vector2(0.109, 0.107)

@export var distancia_movimiento_diablo: float = 180.0
@export var velocidad_movimiento_diablo: float = 45.0

@onready var diablo: Node2D = $Diablo
@onready var fray_anim: AnimatedSprite2D = $Diablo/AnimatedSprite2D2

@onready var dialogo_capa: CanvasLayer = $"../DialogoCapa"
@onready var retrato: AnimatedSprite2D = $"../DialogoCapa/Retrato"
@onready var nombre_label: Label = $"../DialogoCapa/NombreHablante"
@onready var texto_label: Label = $"../DialogoCapa/TextoDialogo"

var ya_se_reprodujo: bool = false
var en_curso: bool = false
var jugador_ref: Node = null

var texto_escribiendose: bool = false
var saltar_espera: bool = false
var avanzar_dialogo: bool = false

var diablo_moviendo: bool = false
var escala_original_diablo: Vector2
var tween_diablo: Tween

var posicion_final_diablo: Vector2
var movimiento_iniciado: bool = false


var lineas_dialogo: Array[Dictionary] = [
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "He cumplido mi parte del trato. Las reliquias están aquí... y la obra está terminada.",
		"mover_diablo": false
	},
	{
		"hablante": "Diablo",
		"retrato": "satanás",
		"texto": "Vaya, vaya... Parece que nuestro pequeño trato ha llegado a su fin.",
		"mover_diablo": false
	},
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "Ahora cumple tu palabra. Yo he cumplido la mía.",
		"mover_diablo": false
	},
	{
		"hablante": "Diablo",
		"retrato": "satanás",
		"texto": "¿De verdad creíste que podrías engañarme, Cantuña?",
		"mover_diablo": false
	},
	{
		"hablante": "Diablo",
		"retrato": "satanás",
		"texto": "Listillo... escondiste la última piedra pensando que no me daría cuenta.",
		"mover_diablo": true
	},
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "¡Esa piedra no formaba parte del trato! ¡Nunca dije que te la entregaría!",
		"mover_diablo": false
	},
	{
		"hablante": "Diablo",
		"retrato": "satanás",
		"texto": "No juegues conmigo, humano. Tu astucia no cambia lo que me prometiste.",
		"mover_diablo": false
	},
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "¡Hice todo lo que pediste! ¡No tienes derecho a llevarte mi alma!",
		"mover_diablo": false
	},
	{
		"hablante": "Diablo",
		"retrato": "satanás",
		"texto": "Los pactos tienen un precio, Cantuña... y ha llegado la hora de pagar.",
		"mover_diablo": false
	},
	{
		"hablante": "Cantuña (pensando)",
		"retrato": "cantuna",
		"texto": "No... todavía tengo una oportunidad. Mientras esa piedra permanezca oculta, no podrá reclamar su victoria.",
		"mover_diablo": false
	}
]


func _ready() -> void:
	escala_original_diablo = diablo.scale

	if dialogo_capa:
		dialogo_capa.visible = false

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if ya_se_reprodujo or en_curso:
		return

	if body.name == "Cantuna" or body.is_in_group("jugador"):
		ya_se_reprodujo = true
		en_curso = true
		jugador_ref = body
		_iniciar_cinematica()


func _iniciar_cinematica() -> void:
	if jugador_ref and is_instance_valid(jugador_ref):
		if "en_cinematica" in jugador_ref:
			jugador_ref.en_cinematica = true

		if "velocity" in jugador_ref:
			jugador_ref.velocity = Vector2.ZERO

	if dialogo_capa:
		dialogo_capa.visible = true

	for linea: Dictionary in lineas_dialogo:
		if not en_curso:
			break

		var es_diablo: bool = linea.get("hablante", "") == "Diablo"
		var anim_retrato: String = linea.get("retrato", "cantuna")

		if retrato and retrato.sprite_frames and retrato.sprite_frames.has_animation(anim_retrato):
			retrato.play(anim_retrato)

			if anim_retrato == "cantuna":
				retrato.scale = escala_retrato_cantuna
			elif anim_retrato == "satanás":
				retrato.scale = escala_retrato_diablo

		if es_diablo:
			_reproducir_animacion_diablo()

		if nombre_label:
			nombre_label.text = linea.get("hablante", "")

		if linea.get("mover_diablo", false):
			_iniciar_movimiento_diablo()

		await _mostrar_frase(linea.get("texto", ""))

		if not diablo_moviendo:
			_detener_animacion_diablo()

	# IMPORTANTE:
	# Antes de finalizar el diálogo, esperamos obligatoriamente
	# a que el Diablo termine su movimiento.

	if movimiento_iniciado and diablo_moviendo:
		if tween_diablo and tween_diablo.is_running():
			await tween_diablo.finished

		diablo.global_position = posicion_final_diablo
		diablo_moviendo = false

	_detener_animacion_diablo()

	diablo.scale = escala_original_diablo

	_finalizar_cinematica()


func _reproducir_animacion_diablo() -> void:
	if not fray_anim or not fray_anim.sprite_frames:
		return

	if fray_anim.sprite_frames.has_animation(anim_diablo_hablando):
		fray_anim.play(anim_diablo_hablando)


func _detener_animacion_diablo() -> void:
	if not fray_anim or not fray_anim.sprite_frames:
		return

	if fray_anim.sprite_frames.has_animation("idle"):
		fray_anim.play("idle")
	else:
		fray_anim.stop()


func _iniciar_movimiento_diablo() -> void:
	if diablo_moviendo or not is_instance_valid(diablo):
		return

	diablo_moviendo = true
	movimiento_iniciado = true

	var direccion: float = -1.0 if jugador_ref.global_position.x < diablo.global_position.x else 1.0

	posicion_final_diablo = diablo.global_position + Vector2(
		distancia_movimiento_diablo * direccion,
		0
	)

	var duracion: float = distancia_movimiento_diablo / max(velocidad_movimiento_diablo, 1.0)

	_reproducir_animacion_diablo()

	if tween_diablo and tween_diablo.is_running():
		tween_diablo.kill()

	tween_diablo = create_tween()

	tween_diablo.tween_property(
		diablo,
		"global_position",
		posicion_final_diablo,
		duracion
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween_diablo.finished

	diablo.global_position = posicion_final_diablo
	diablo_moviendo = false

	_detener_animacion_diablo()


func _mostrar_frase(frase: String) -> void:
	if not texto_label:
		await get_tree().create_timer(tiempo_por_linea).timeout
		return

	texto_label.text = ""
	texto_escribiendose = true
	saltar_espera = false
	avanzar_dialogo = false

	var intervalo: float = 1.0 / max(velocidad_escritura, 1.0)

	for i in range(frase.length()):
		if saltar_espera:
			break

		texto_label.text += frase[i]
		await get_tree().create_timer(intervalo).timeout

	texto_label.text = frase
	texto_escribiendose = false

	var tiempo_transcurrido: float = 0.0

	while tiempo_transcurrido < tiempo_por_linea and not avanzar_dialogo:
		await get_tree().create_timer(0.05).timeout
		tiempo_transcurrido += 0.05

	avanzar_dialogo = false


func _finalizar_cinematica() -> void:
	en_curso = false

	if dialogo_capa:
		dialogo_capa.visible = false

	if jugador_ref and is_instance_valid(jugador_ref):
		if "en_cinematica" in jugador_ref:
			jugador_ref.en_cinematica = false

		if "velocity" in jugador_ref:
			jugador_ref.velocity = Vector2.ZERO

	if diablo and is_instance_valid(diablo):
		diablo.global_position = posicion_final_diablo if movimiento_iniciado else diablo.global_position

	if diablo.has_method("iniciar_pelea"):
		diablo.iniciar_pelea()


func _input(event: InputEvent) -> void:
	if not en_curso:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if texto_escribiendose:
			saltar_espera = true
		else:
			avanzar_dialogo = true
