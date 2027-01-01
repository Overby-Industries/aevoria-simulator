extends Node

## The game launches fullscreen by default (project.godot's
## display/window/size/mode) to avoid the fixed-position corner HUD
## panels overlapping each other at small windowed sizes. That would trap
## anyone who wants windowed mode without this -- F11 is the standard PC
## game convention for toggling it, so it's handled once here globally
## rather than duplicated in every level script.

## The HUD is laid out for a window at least this big. A smaller one shows it
## scaled down instead of letting the panels cover each other; a bigger one
## shows it at its normal size. The 3D scene behind is not scaled.
const HUD_SIZE := Vector2(1600, 900)

func _ready() -> void:
	get_window().size_changed.connect(_fit_window)
	_fit_window()

func _fit_window() -> void:
	var size := Vector2(get_window().size) / HUD_SIZE
	get_window().content_scale_factor = clampf(minf(size.x, size.y), 0.4, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window = get_window()
		if window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			window.mode = Window.MODE_WINDOWED
		else:
			window.mode = Window.MODE_FULLSCREEN
