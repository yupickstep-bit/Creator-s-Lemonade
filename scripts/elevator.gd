extends Control
## The elevator (port of elevUI): go straight to any floor you've reached. You keep everything you carry.
## Orange numbers are boss floors, and you can ride up to Aldmoor.

var g
var font: Font
var buttons: Array = []
var hover := -1


func _ready() -> void:
	font = UIFont.body()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open() -> void:
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and e.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_G]:
		close(); get_viewport().set_input_as_handled()


func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIKit.note(self, p, s, size)
	UIFont.text(self, p, s, size, c, 4, 0.8)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	var top: int = max(g.best_floor, Saves.load_prog(g.slot).get("best", 0)) if g.slot > 0 else g.best_floor
	var rows := int(ceil(top / 10.0))
	var bw := 600.0   # the box's width; its description wraps 20 in from each side
	var about := UIKit.wrap_lines("Go straight to any floor you have reached. You keep everything you carry. Orange numbers are boss floors.", bw - 40.0, 13)
	var extra := (about.size() - 1) * 18.0   # the description wraps on a narrow box: the floors move down under it
	var R := Rect2(V.x / 2 - bw / 2.0, V.y / 2 - 90 - rows * 22 - extra / 2.0, bw, 150 + rows * 44 + extra)
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.5))
	UIKit.panel(self, R)
	_txt(R.position + Vector2(20, 34), "The Elevator", 24, Color("#f6cf4e"))
	_txt(R.position + Vector2(28 + UIKit.measure("The Elevator", 24), 34), "you are on floor %d" % g.floor_n, 15, Color("#a8a2b4"))
	for k in about.size(): _txt(R.position + Vector2(20, 60 + k * 18), about[k], 13, Color("#c9c4d4"))
	var up := Rect2(R.end.x - 230, R.position.y + 16, 210, 32)
	buttons.append({"rect": up, "f": -1})
	UIKit.button(self, up, "Ride up to Aldmoor", true, true, hover == 0, 15)
	for f in range(1, top + 1):
		var i := f - 1
		var r := Rect2(R.position.x + 20 + (i % 10) * 56, R.position.y + 80 + extra + (i / 10) * 44, 50, 36)
		var here: bool = f == g.floor_n
		buttons.append({"rect": r, "f": f})
		UIKit.button(self, r, str(f), true, here, hover == buttons.size() - 1 and not here, 15, Color("#ffb347") if f % 5 == 0 else (Color("#8a8494") if here else Color(0, 0, 0, 0)))
	_txt(Vector2(R.get_center().x, R.end.y - 14), "Esc to close", 12, Color(1, 1, 1, 0.4), true)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b.rect.has_point(e.position) and b.f == -1:
				close(); Sfx.play("stairs"); g.enter_town(true)
				g.say("The lift carries you up to Aldmoor.", Color("#ffcf5a"))
				accept_event(); return
			if b.rect.has_point(e.position) and b.f != g.floor_n:
				close()
				g.floor_n = b.f
				Sfx.play("stairs")
				g.start_floor()
				g.say("The elevator takes you to floor %d." % b.f, Color("#ffcf5a"))
				accept_event(); return
