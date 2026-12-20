class_name PauseScreen
extends Control
## Pause card. Small on purpose: resume, locker (spend the coins you just made), quit.

signal resume_pressed
signal locker_pressed
signal quit_pressed

var _score: Label
var _card: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.03, 0.66)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := UI.panel(0.94, 32, Color(1, 1, 1, 0.10))
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	_card = card

	var v := UI.vbox(10)
	card.add_child(v)
	v.add_child(UI.title("PAUSED", 64))
	_score = UI.label("0", 30, Tuning.COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_score)
	v.add_child(UI.spacer(14))

	var resume := UI.button("RESUME", true, 88, 30)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	v.add_child(resume)

	var locker_btn := UI.button("LOCKER", false, 76, 26)
	locker_btn.pressed.connect(func() -> void: locker_pressed.emit())
	v.add_child(locker_btn)

	var quit := UI.button("QUIT RUN", false, 76, 26)
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	v.add_child(quit)


func show_pause(score: int) -> void:
	_score.text = "SCORE %d" % score
	UI.spring_in(_card, 0.9)
