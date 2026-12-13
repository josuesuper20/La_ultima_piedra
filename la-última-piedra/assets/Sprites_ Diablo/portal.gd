
extends Area2D

@onready var animacion: AnimatedSprite2D = $AnimatedSprite2D

func _ready():
	animacion.play()
