extends Node
## UI showcase: the courtyard look test behind the HUD, dialog, title, slots, pause, options, controls and
## chapter card. tools/shot.gd calls shot_setup(i); run the scene directly and use 1-9 / 0 to switch states.

const STATES := ["hud", "dialog", "choice", "title", "slots", "pause", "options", "controls", "card", "confirm", "hud_pad"]

var world: Node
var hud: Hud
var pause: PauseMenu
var title: TitleScreen
var portrait: Texture2D
var potion: Texture2D
var state := ""


func _ready() -> void:
	Controls.ensure_actions()
	UiTheme.ensure_translations()
	if ResourceLoader.exists("res://scenes/look_test.tscn"):
		world = load("res://scenes/look_test.tscn").instantiate()
		add_child(world)
	else:
		var bg := ColorRect.new()
		bg.color = Color("1a1410")
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	portrait = _make_portrait()
	potion = ImageTexture.create_from_image(_potion_img())
	hud = Hud.new()
	add_child(hud)
	pause = PauseMenu.new()
	add_child(pause)
	pause.set_location("Hohenwacht  ·  " + tr("UI_CHAPTER").format({"n": "I"}))
	title = TitleScreen.new()
	add_child(title)
	title.close()
	pause.quit_to_title.connect(func() -> void: shot_setup(3))
	title.new_game.connect(func(_s: int) -> void: shot_setup(0))
	title.continue_game.connect(func(_s: int) -> void: shot_setup(0))
	if not OS.get_cmdline_user_args().size() > 0:
		shot_setup(0)


func _clear() -> void:
	Controls.using_pad = false
	hud.show_gameplay(true, 0)
	for t in hud._toasts.get_children():
		t.queue_free()
	title.close()
	pause.resume()
	hud.dialog.close_now()
	hud._card.visible = false
	hud._card_waiting = false
	hud.hide_hint()
	hud._region.modulate.a = 0.0
	if hud._region_tw:
		hud._region_tw.kill()


func shot_setup(i: int) -> void:
	# optional 6th screenshot argument: comma separated list of state indices to shoot
	var a := OS.get_cmdline_user_args()
	if a.size() > 5:
		var pick := a[5].split(",")
		i = int(pick[i % pick.size()])
	_clear()
	state = STATES[i % STATES.size()]
	match state:
		"hud", "hud_pad":
			Controls.using_pad = state == "hud_pad"
			hud.set_hearts(27 if state == "hud" else 3, 40)
			hud.set_coins(128)
			hud.set_keys(2)
			hud.set_item(potion, tr("DEMO_ITEM_POTION"))
			hud.set_marker(Vector2(0.56, 0.47), 0.6)
			if state == "hud":
				hud.region_title("Hohenwacht", tr("DEMO_REGION_SUB"))
				hud.toast("DEMO_TOAST_KEY", 999.0)
				hud.show_hint("DEMO_HINT_COMBAT")
			else:
				hud.show_hint("DEMO_HINT_SWITCH")
				hud.toast("DEMO_TOAST_LOW", 999.0)
		"dialog":
			hud.set_hearts(27, 40)
			hud.say(portrait, "Ser Halvard", "DEMO_DLG_1")
			hud.dialog._finish_typing()
		"choice":
			Controls.using_pad = true
			hud.choose(portrait, "Ser Halvard", "DEMO_DLG_2", PackedStringArray(["DEMO_CHOICE_1", "DEMO_CHOICE_2", "DEMO_CHOICE_3"]))
			hud.dialog._finish_typing()
		"title":
			hud.show_gameplay(false, 0)
			title.open()
		"slots":
			hud.show_gameplay(false, 0)
			title.open()
			title._open_sub("new")
		"pause":
			pause.open()
		"options":
			pause.open()
			pause._open_sub("options")
		"controls":
			pause.open()
			pause._open_sub("controls")
		"card":
			hud.card(PackedStringArray(["DEMO_CARD_CAPTION", "DEMO_CARD_TITLE", "DEMO_CARD_BODY"]))
		"confirm":
			hud.show_gameplay(false, 0)
			title.open()
			title._open_sub("new")
			await get_tree().process_frame
			title.slots._on_card(title.slots._cards.get_child(0))


## Keep timed elements in place so screenshots do not depend on the frame rate.
func _process(_dt: float) -> void:
	match state:
		"hud":
			if hud._region_tw:
				hud._region_tw.kill()
			hud._region.modulate.a = 1.0
			hud._region_div.custom_minimum_size.x = 760
			hud._region_title.scale = Vector2.ONE
		"title", "slots", "confirm":
			title._title_block.modulate.a = 1.0
			title._menu.modulate.a = 1.0
			title._title.scale = Vector2.ONE
		"card":
			hud._card.modulate.a = 1.0
			hud._card_page.modulate.a = 1.0
			hud._card_page.scale = Vector2.ONE
			hud._card_prompt.modulate.a = 1.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_0 and e.keycode <= KEY_9 and not PauseMenu.is_open:
		shot_setup((e.keycode - KEY_0 + 9) % 10)


# --- placeholder art -------------------------------------------------------------------------------

## Renders Ser Halvard's bust into a viewport texture (what the real game portraits will look like).
func _make_portrait() -> Texture2D:
	var sv := SubViewport.new()
	sv.size = Vector2i(460, 560)
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var knight: Node3D = KnightBuilder.build()
	sv.add_child(knight)
	knight.rotation.y = deg_to_rad(18)
	var aabb := _aabb(knight)
	var head := Vector3(aabb.get_center().x, aabb.position.y + aabb.size.y * 0.78, aabb.get_center().z)
	var cam := Camera3D.new()
	cam.fov = 26
	var dist := aabb.size.y * 1.55
	cam.position = head + Vector3(0.0, aabb.size.y * 0.04, dist)
	sv.add_child(cam)
	cam.look_at(head - Vector3(0, aabb.size.y * 0.05, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffd9a8")
	key.light_energy = 1.6
	key.rotation_degrees = Vector3(-30, -35, 0)
	sv.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("8fb0ff")
	rim.light_energy = 1.4
	rim.rotation_degrees = Vector3(-20, 150, 0)
	sv.add_child(rim)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("4a3a30")
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	sv.add_child(env)
	return sv.get_texture()


func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else _local_xform(mi, n) * mi.get_aabb()
		if first:
			box = b; first = false
		else:
			box = box.merge(b)
	if first:
		box = AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.2, 0.6))
	return box


func _local_xform(n: Node3D, root: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p and p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## A small red healing draught for the item slot.
func _potion_img() -> Image:
	var S := 96
	var cv := UiCanvas.new(S, S)
	var c := Vector2(48, 60)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var body := (p - c).length() - 25.0
			var neck := UiCanvas.sd_box(p - Vector2(48, 30), Vector2(8, 10), 2)
			var glass := minf(body, neck)
			var cork := UiCanvas.sd_box(p - Vector2(48, 17), Vector2(9.5, 6), 2.5)
			if cork < 0.8:
				var cc := Color("8a5a32").lerp(Color("c48b55"), clampf((p.x - 40.0) / 16.0, 0.0, 1.0) * 0.6)
				cv.set_c(x, y, Color(cc, UiCanvas.cov(cork)))
				continue
			if glass < 0.8:
				var a := UiCanvas.cov(glass)
				var col := Color(0.75, 0.85, 0.9, 0.35)
				if p.y > 50.0 + sin(p.x * 0.25) * 1.5 and body < 0.0:
					var t := clampf((p.y - 50.0) / 34.0, 0.0, 1.0)
					col = Color("e0362a").lerp(Color("6e0a0a"), t)
					col = col.lerp(Color("ff9a7a"), clampf(1.0 - (p - Vector2(38, 62)).length() / 10.0, 0.0, 1.0) * 0.6)
				if glass > -2.2:
					col = Color(0.92, 0.95, 1.0, 0.85)
				var hl := (p - Vector2(37, 48)).length()
				if hl < 5.0:
					col = col.lerp(Color(1, 1, 1, 1), (1.0 - hl / 5.0) * 0.8)
				col.a *= a
				cv.set_c(x, y, col)
	cv.drop_shadow(2, 3, 3, 0.7)
	return cv.image()
