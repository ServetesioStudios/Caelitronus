extends Node

@onready var hover_sound: AudioStreamPlayer = $HoverSound

func play_hover() -> void:
	if hover_sound.playing:
		hover_sound.stop()

	hover_sound.play()
