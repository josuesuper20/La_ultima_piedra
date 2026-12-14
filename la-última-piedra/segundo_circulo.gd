extends Area2D

@export var tiempo_por_linea: float = 3.5
@export var velocidad_escritura: float = 34.0
@export var anim_quieto_fray: String = "quietoFrai"
@export var anim_transformacion_fray: String = "transformado"
@export var duracion_desaparicion_fray: float = 0.5

@onready var fray_nodo: Node2D = get_node_or_null("Fray")
@onready var fray_anim: AnimatedSprite2D = get_node_or_null("Fray/AnimatedSprite2D2")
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

var lineas_dialogo: Array[Dictionary] = [
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "No llegaré al alba, padre. Si esta piedra no se levanta hoy, todo está perdido.",
		"transformar": false
	},
	{
		"hablante": "Fraile (voz grave)",
		"retrato": "fraile",
		"texto": "El tiempo de los hombres se agota, Cantuña... pero la noche aún obedece a quien sabe pedir.",
		"transformar": false
	},
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "¿Qué dice? Sus ojos... usted no es el fraile.",
		"transformar": false
	},
	{
		"hablante": "Fraile Endemoniado",
		"retrato": "transformacion",
		"texto": "Soy la mano que terminará tu atrio antes del gallo. Dame tu alma y trae dos reliquias de mis umbrales: una de los Llanganates y otra del puerto.",
		"transformar": true
	},
	{
		"hablante": "Cantuña",
		"retrato": "cantuna",
		"texto": "Acepto el trato, con una condición: nadie tocará mi Cruz de Piedra. Yo mismo pondré el remate final.",
		"transformar": false
	},
	{
		"hablante": "Fraile Endemoniado",
		"retrato": "transformacion",
		"texto": "(Ríe) Carga con tu madero de piedra si quieres. Cruza el portal... que ni una sola pieza falte al amanecer.",
		"transformar": false,
		"desaparecer": true
	},
	{
		"hablante": "Cantuña (pensando)",
		"retrato": "cantuna",
		"texto": "No sabe lo que pesa esta Cruz... ni la última piedra que escondí dentro.",
		"transformar": false
	}
]


func _ready() -> void:
	if dialogo_capa:
		dialogo_capa.visible = false

	_reproducir_anim_fray(anim_quieto_fray, "quieto")

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _reproducir_anim_fray(nombre_preferido: String, respaldo: String = "") -> void:
	if fray_nodo and is_instance_valid(fray_nodo):
		fray_nodo.modulate.a = 1.0
		fray_nodo.visible = true
	if not fray_anim or not fray_anim.sprite_frames:
		return
	fray_anim.visible = true
	if fray_anim.sprite_frames.has_animation(nombre_preferido):
		fray_anim.play(nombre_preferido)
	elif respaldo != "" and fray_anim.sprite_frames.has_animation(respaldo):
		fray_anim.play(respaldo)


func _desaparecer_fray() -> void:
	if not fray_nodo or not is_instance_valid(fray_nodo) or not fray_nodo.visible:
		return

	for hijo in fray_nodo.get_children():
		if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
			hijo.set_deferred("disabled", true)

	if duracion_desaparicion_fray > 0.0:
		var tween: Tween = create_tween()
		tween.tween_property(fray_nodo, "modulate:a", 0.0, duracion_desaparicion_fray)
		await tween.finished

	if fray_nodo and is_instance_valid(fray_nodo):
		fray_nodo.visible = false
	if fray_anim and is_instance_valid(fray_anim):
		fray_anim.stop()
		fray_anim.visible = false


func _on_body_entered(body: Node) -> void:
	if ya_se_reprodujo or en_curso:
		return

	if body.name == "Cantuna" or body.is_in_group("jugador"):
		ya_se_reprodujo = true
		en_curso = true
		jugador_ref = body
		_iniciar_cinematica()


func _iniciar_cinematica() -> void:
	if jugador_ref and is_instance_valid(jugador_ref) and "en_cinematica" in jugador_ref:
		jugador_ref.en_cinematica = true
		if "velocity" in jugador_ref:
			jugador_ref.velocity = Vector2.ZERO

	_reproducir_anim_fray(anim_quieto_fray, "quieto")

	if dialogo_capa:
		dialogo_capa.visible = true

	for linea: Dictionary in lineas_dialogo:
		if not en_curso:
			break

		var anim_retrato: String = linea.get("retrato", "cantuna")
		if retrato and retrato.sprite_frames and retrato.sprite_frames.has_animation(anim_retrato):
			retrato.play(anim_retrato)

		if linea.get("transformar", false):
			_reproducir_anim_fray(anim_transformacion_fray, "transformacion")

		if nombre_label:
			nombre_label.text = linea.get("hablante", "")

		await _mostrar_frase(linea.get("texto", ""))

		if linea.get("desaparecer", false):
			await _desaparecer_fray()

	_finalizar_cinematica()


func _mostrar_frase(frase: String) -> void:
	if not texto_label:
		var t_sin_label: float = 0.0
		while t_sin_label < tiempo_por_linea and not avanzar_dialogo:
			await get_tree().process_frame
			t_sin_label += get_process_delta_time()
		avanzar_dialogo = false
		return

	texto_label.text = ""
	texto_escribiendose = true
	saltar_espera = false
	avanzar_dialogo = false

	var intervalo: float = 1.0 / max(velocidad_escritura, 1.0)
	var acumulador: float = 0.0
	var indice: int = 0

	while indice < frase.length() and not saltar_espera:
		await get_tree().process_frame
		if saltar_espera:
			break
		acumulador += get_process_delta_time()
		while acumulador >= intervalo and indice < frase.length():
			texto_label.text += frase[indice]
			indice += 1
			acumulador -= intervalo

	texto_label.text = frase
	texto_escribiendose = false
	saltar_espera = false

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < tiempo_por_linea and not avanzar_dialogo:
		await get_tree().process_frame
		tiempo_transcurrido += get_process_delta_time()

	avanzar_dialogo = false


func _finalizar_cinematica() -> void:
	en_curso = false

	if fray_nodo and is_instance_valid(fray_nodo):
		fray_nodo.visible = false
	if fray_anim and is_instance_valid(fray_anim):
		fray_anim.stop()
		fray_anim.visible = false

	if dialogo_capa:
		dialogo_capa.visible = false

	if jugador_ref and is_instance_valid(jugador_ref):
		if "en_cinematica" in jugador_ref:
			jugador_ref.en_cinematica = false

		if jugador_ref.has_method("activar_cordura"):
			jugador_ref.activar_cordura()


func _input(event: InputEvent) -> void:
	if not en_curso:
		return

	var es_clic_izquierdo: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var es_tecla_avanzar: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)

	if es_clic_izquierdo or es_tecla_avanzar:
		if texto_escribiendose:
			saltar_espera = true
		else:
			avanzar_dialogo = true
		get_viewport().set_input_as_handled()
