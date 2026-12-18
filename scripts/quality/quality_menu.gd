# The "Graphics quality" drop-down for the Settings menu. Attach to an OptionButton.
extends OptionButton

func _ready() -> void:
	clear()
	for i in Quality.NAMES.size():
		add_item(Quality.NAMES[i], i)
	select(Quality.level)
	item_selected.connect(func(i: int): Quality.set_level(i as Quality.Level))
	Quality.changed.connect(func(l): select(l))   # follows the automatic step-down too
