extends CharacterBody2D

@onready var animation = $AnimatedSprite2D

const SPEED = 100.0
const RUN_SPEED = 170.0


func _physics_process(delta: float) -> void:

	var Velocidad_actual = SPEED

	if Input.is_action_pressed("correr"):
		Velocidad_actual = RUN_SPEED

	var directiony := Input.get_axis("ui_up", "ui_down")
	var direction := Input.get_axis("ui_left", "ui_right")

	velocity.y = directiony * Velocidad_actual
	velocity.x = direction * Velocidad_actual

	move_and_slide()

	Animaciones(direction, directiony)


func Animaciones(direction, directiony):

	if directiony > 0:
		animation.play("Down_Cantuña")
	elif directiony < 0:
		animation.play("Up_Cantuña")
	elif direction < 0:
		animation.play("Left_Cantuña")
	elif direction > 0:
		animation.play("Right_Cantuña")
	else:
		animation.play("Idle_Cantuña")

	
