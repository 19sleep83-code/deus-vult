extends SceneTree
## Smoke test of the UI flows with simulated keyboard / pad input:
## godot --headless --path . -s tools/ui_test.gd

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)
	var r := e.duplicate() as InputEventKey
	r.pressed = false
	root.push_input(r)


func pad(button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	root.push_input(e)
	var r := e.duplicate() as InputEventJoypadButton
	r.pressed = false
	root.push_input(r)


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func focus() -> Control:
	return root.gui_get_focus_owner()


func _init() -> void:
	UiBridge._save_backend = SaveSystemStub  # never touch real save files
	Controls.ensure_actions()
	await frames(1)
	Settings.ensure_loaded()
	UiTheme.ensure_translations()
	check(tr("UI_NEW_GAME") == "Neues Spiel", "translations loaded (%s)" % tr("UI_NEW_GAME"))
	check(not Settings.english_available(), "english greyed while untranslated")

	# --- HUD ---
	var hud := Hud.new()
	root.add_child(hud)
	await frames()
	hud.set_hearts(13, 24)
	check(hud._hearts.get_child_count() == 6, "6 heart containers for max 24")
	check((hud._hearts.get_child(3) as TextureRect).texture == UiTheme.tex("heart_1"), "quarter heart")
	hud.set_hearts(30, 40)
	check(hud._hearts.get_child_count() == 10, "hearts grow")
	hud.set_keys(0)
	check(not hud._keys_box.visible, "keys hidden at 0")
	hud.set_keys(3)
	check(hud._keys_box.visible, "keys shown")
	hud.show_hint("{ATTACK} Angreifen {SWITCH} Wechseln")
	check(hud._hint_line.get_child_count() >= 4, "hint line built with icons")
	hud.flash(Color.WHITE, 0.5, 100)
	await hud.fade_out(50)
	check(hud._fade.color.a > 0.99, "fade_out awaitable")
	await hud.fade_in(50)
	check(hud._fade.color.a < 0.01, "fade_in awaitable")

	# dialog: say -> skip -> continue
	var done := [false]
	var run := func() -> void:
		await hud.say(null, "Ser Halvard", "Ein Test. Noch ein Satz.")
		done[0] = true
	run.call()
	await frames()
	check(hud.dialog.active, "dialog active")
	key(KEY_SPACE)  # skip to end
	await frames()
	check(not hud.dialog._typing, "typewriter skipped")
	key(KEY_SPACE)  # continue
	await frames()
	check(done[0], "say() returned after confirm")
	await frames(4)
	check(not hud.dialog.active, "dialog closed")

	# choices with the pad
	var picked := [-1]
	var run2 := func() -> void:
		picked[0] = await hud.choose(null, "Anselm", "Wohin?", PackedStringArray(["A", "B", "C"]))
	run2.call()
	await frames()
	pad(JOY_BUTTON_A)  # finish text
	await frames(4)
	pad(JOY_BUTTON_DPAD_DOWN)
	await frames()
	pad(JOY_BUTTON_A)
	await frames(3)
	check(picked[0] == 1, "choose() returned 1 (got %d)" % picked[0])

	# card
	var card_done := [false]
	var run3 := func() -> void:
		await hud.card(PackedStringArray(["Kapitel I", "Titel", "Text"]))
		card_done[0] = true
	run3.call()
	await create_timer(0.5).timeout
	key(KEY_ENTER)  # skips the intro
	await frames(3)
	check(hud._card_waiting, "card intro skippable")
	key(KEY_ENTER)
	await create_timer(1.3).timeout
	check(card_done[0], "card() returned after confirm")

	# --- pause menu ---
	var pm := PauseMenu.new()
	root.add_child(pm)
	await frames()
	key(KEY_ESCAPE)
	await frames(4)
	check(paused and PauseMenu.is_open, "Esc opens pause and pauses the tree")
	check(focus() != null and focus().get("text") == "UI_RESUME", "focus on Fortsetzen")
	key(KEY_DOWN); key(KEY_DOWN)
	await frames()
	check(focus().get("text") == "UI_OPTIONS", "navigate to Optionen")
	key(KEY_ENTER)
	await frames(4)
	check(pm.options.is_top(), "options page open")
	check(focus() is UiSelector, "selector focused")
	var q := Settings.quality
	key(KEY_RIGHT)
	await frames()
	check(Settings.quality == (q + 1) % 4 or Settings.quality == q + 1, "quality changed to %d" % Settings.quality)
	key(KEY_LEFT)
	await frames()
	check(Settings.quality == q, "quality restored")
	check(FileAccess.file_exists(Settings.PATH), "settings saved")
	key(KEY_ESCAPE)
	await frames(4)
	check(pm.main.is_top() and pm.options.is_open == false, "Esc back to pause main")
	check(focus() != null and focus().get("text") == "UI_OPTIONS", "focus restored on Optionen")
	pad(JOY_BUTTON_B)
	await frames(4)
	check(not paused and not PauseMenu.is_open, "B resumes")

	# to title with confirmation
	var to_title := [false]
	pm.quit_to_title.connect(func() -> void: to_title[0] = true)
	pm.open()
	await frames(3)
	pm._ask_title()
	await frames(3)
	check(pm.confirm.is_top(), "confirm shown")
	check(focus() != null and focus().get("text") == "UI_NO", "default focus on Nein")
	key(KEY_LEFT)
	await frames()
	key(KEY_ENTER)
	await frames(3)
	check(to_title[0] and not paused, "quit_to_title after Ja")
	pm.queue_free()
	hud.queue_free()

	# --- title screen ---
	var ts := TitleScreen.new()
	var got := [-1]
	ts.new_game.connect(func(s: int) -> void: got[0] = s)
	root.add_child(ts)
	await frames(4)
	check(focus() != null and focus().get("text") == "UI_CONTINUE", "title focus on Fortsetzen (saves exist)")
	key(KEY_UP)
	await frames()
	key(KEY_ENTER)
	await frames(4)
	check(ts.slots.is_top() and ts.slots.new_game, "slot page (new game)")
	key(KEY_RIGHT); key(KEY_RIGHT)
	await frames()
	key(KEY_ENTER)  # empty slot 3 -> no confirmation
	await frames(3)
	check(got[0] == 3, "new_game(3) emitted (got %d)" % got[0])
	key(KEY_LEFT); key(KEY_LEFT)
	await frames()
	key(KEY_DELETE)
	await frames(3)
	check(ts.slots._confirm.is_top(), "delete asks first")
	key(KEY_LEFT)
	await frames()
	key(KEY_ENTER)
	await frames(4)
	check(UiBridge.save_summary(1).is_empty(), "slot 1 deleted")
	key(KEY_ESCAPE)
	await frames(4)
	check(ts.main.is_top(), "back to title main")
	print("RESULT: ", "all passed" if fails == 0 else "%d failed" % fails)
	quit(1 if fails > 0 else 0)
