extends Area2D

@export var tiempo_por_linea: float = 3.5
@export var velocidad_escritura: float = 34.0
@export var anim_transformacion_fray: String = "transformacion"

@onready var fray_anim: AnimatedSprite2D = $Fray/AnimatedSprite2D2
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
		"transformar": false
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
	if jugador_ref and is_instance_valid(jugador_ref) and "en_cinematica" in jugador_ref:
		jugador_ref.en_cinematica = true
		if "velocity" in jugador_ref:
			jugador_ref.velocity = Vector2.ZERO

	if dialogo_capa:
		dialogo_capa.visible = true

	for linea: Dictionary in lineas_dialogo:
		if not en_curso:
			break

		var anim_retrato: String = linea.get("retrato", "cantuna")
		if retrato and retrato.sprite_frames and retrato.sprite_frames.has_animation(anim_retrato):
			retrato.play(anim_retrato)

		if linea.get("transformar", false) and fray_anim and fray_anim.sprite_frames:
			if fray_anim.sprite_frames.has_animation(anim_transformacion_fray):
				fray_anim.play(anim_transformacion_fray)

		if nombre_label:
			nombre_label.text = linea.get("hablante", "")

		await _mostrar_frase(linea.get("texto", ""))

	_finalizar_cinematica()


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

		if jugador_ref.has_method("activar_cordura"):
			jugador_ref.activar_cordura()
func _input(event: InputEvent) -> void:
	if not en_curso:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if texto_escribiendose:
			saltar_espera = true
		else:
			avanzar_dialogo = true
