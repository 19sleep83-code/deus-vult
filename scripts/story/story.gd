class_name Story
extends RefCounted
## Story scripts (cutscenes and events). Each script is an async function taking the World.
## Texts are translation keys (i18n/game.csv).

const IDS := ["prologue_intro", "prologue_w1_done", "prologue_bailey", "prologue_karrok", "prologue_karrok2",
	"prologue_escape", "aldric_dead"]


## Called when the prologue level is entered (new game or a loaded save): continue where the story stands.
static func resume_prologue(w: World) -> void:
	if not GameState.flag("pro_escape"):
		w.set_blocker("postern", Vector3(-0.3, 0, 23), Vector3(0.6, 2.5, 2.2), true)
	if not GameState.flag("intro_started"):
		GameState.set_flag("intro_started")
		await prologue_intro(w)
		return
	GameState.set_flag("lying:aldric")
	GameState.set_flag("aldric_dead")
	if not GameState.flag("killedtag:w1"):
		var fires := [w.add_fire(19, 10, true), w.add_fire(20, 11, true)]
		w.set_blocker("gate_fire", Vector3(20, 0, 11), Vector3(2, 2, 2), true)
		w.add_enemy("orc", 15, 8, "w1"); w.add_enemy("orc", 25, 7, "w1")
		Cast.music("battle")
		await w.wait_tag_cleared("w1")
		for f in fires:
			if is_instance_valid(f):
				f.queue_free()
		await prologue_w1_done(w)
		return
	if GameState.flag("trig:pro_bailey") and not GameState.flag("killedtag:w2"):
		GameState.set_flag("trig:pro_bailey", false)   # walking back into the bailey starts the fight again
	if GameState.flag("trig:pro_karrok") and not GameState.flag("pro_escape"):
		GameState.set_flag("trig:pro_karrok", false)
	if GameState.flag("pro_escape"):
		w.add_fire(17, 21, true); w.add_fire(20, 20, true); w.add_fire(23, 21, true)
		w.show_hint(w.tr("HINT_FLEE"), 6)


static func has(id: String) -> bool:
	return id in IDS


static func run(id: String, w: World) -> void:
	match id:
		"prologue_intro": await prologue_intro(w)
		"prologue_w1_done": await prologue_w1_done(w)
		"prologue_bailey": await prologue_bailey(w)
		"prologue_karrok": await prologue_karrok(w)
		"prologue_karrok2": await prologue_karrok2(w)
		"prologue_escape": await prologue_escape(w)
		"aldric_dead": await aldric_dead(w)


static func _say(w: World, who: String, name_key: String, text_key: String) -> void:
	await w.say(who, w.tr(name_key) if name_key != "" else "", w.tr(text_key))


# ================================================================== PROLOGUE
static func prologue_intro(w: World) -> void:
	GameState.set_flag("lying:aldric")
	w.set_cutscene(true)
	# the gate to the outer bailey is blocked by fire until the first orcs fall
	var fires := [w.add_fire(19, 10, true), w.add_fire(20, 11, true)]
	w.set_blocker("gate_fire", Vector3(20, 0, 11), Vector3(2, 2, 2), true)
	w.player.aim = 0.0
	await w.wait(900)
	w.hud.region_title(w.tr("REGION_HOHENWACHT"))
	await w.wait(1600)
	await _say(w, "", "", "PRO_1")
	await _say(w, "aldric", "N_ALDRIC", "PRO_2")
	await _say(w, "knight", "N_HALVARD", "PRO_3")
	await _say(w, "aldric", "N_ALDRIC", "PRO_4")
	await _say(w, "aldric", "N_ALDRIC", "PRO_5")
	await _say(w, "knight", "N_HALVARD", "PRO_6")
	await _say(w, "aldric", "N_ALDRIC", "PRO_7")
	Cast.music("sad")
	await _say(w, "aldric", "N_ALDRIC", "PRO_8")
	await _say(w, "aldric", "N_ALDRIC", "PRO_9")
	await w.wait(1200)
	GameState.set_flag("aldric_dead")
	await _say(w, "knight", "N_HALVARD", "PRO_10")
	await w.wait(500)
	Cast.sfx("orc_grunt"); w.shake(0.12, 0.3)
	await _say(w, "", "", "PRO_11")
	Cast.music("battle")
	w.add_enemy("orc", 15, 8, "w1")
	w.add_enemy("orc", 25, 7, "w1")
	w.set_cutscene(false)
	w.show_hint(w.tr("HINT_ATTACK"), 9)
	await w.wait_tag_cleared("w1")
	for f in fires:
		if is_instance_valid(f):
			f.queue_free()
	await prologue_w1_done(w)


static func prologue_w1_done(w: World) -> void:
	await w.wait(600)
	w.set_blocker("gate_fire", Vector3.ZERO, Vector3.ZERO, false)
	Cast.sfx("torch_light", -2.0, 0.6)
	await _say(w, "", "", "PRO_W1_DONE")
	Cast.music("prologue")
	w.show_hint(w.tr("HINT_SPIN"), 9)
	SaveSystem.save()


static func prologue_bailey(w: World) -> void:
	Cast.sfx("orc_grunt")
	w.add_enemy("orc_archer", 29, 20, "w2")
	w.add_enemy("orc_archer", 11, 22, "w2")
	w.add_enemy("orc", 20, 18, "w2")
	Cast.music("battle")
	await _say(w, "knight", "N_HALVARD", "PRO_ARCHERS")
	w.show_hint(w.tr("HINT_BLOCK"), 10)


static func prologue_karrok(w: World) -> void:
	if not GameState.flag("killedtag:w2"):
		GameState.set_flag("trig:pro_karrok", false)   # try again once the archers are dead
		return
	w.set_cutscene(true)
	var k := w.add_npc("karrok", "karrok", 19, 28, -PI / 2)
	Cast.sfx("slam"); w.shake(0.16, 0.4)
	Cast.music("karrok")
	await w.pan_to(w.tile(19, 24), 900)
	await k.walk_to(w.tile(19, 24), 1.6)
	k.face = -PI / 2
	Cast.sfx("troll_roar", 0.0, 1.3)
	await _say(w, "karrok", "N_KARROK", "PRO_K1")
	await _say(w, "karrok", "N_KARROK", "PRO_K2")
	await _say(w, "knight", "N_HALVARD", "PRO_K3")
	await _say(w, "karrok", "N_KARROK", "PRO_K4")
	k.anim = "raise"
	Cast.sfx("orc_grunt"); w.shake(0.1, 0.2)
	await _say(w, "karrok", "N_KARROK", "PRO_K5")
	k.anim = "idle"
	w.add_enemy("orc", 15, 23, "w3")
	w.add_enemy("orc", 24, 23, "w3")
	w.add_enemy("orc", 19, 22, "w3")
	await w.pan_back(600)
	Cast.music("battle")
	w.set_cutscene(false)
	w.show_hint(w.tr("HINT_SURROUNDED"), 8)
	await w.wait_tag_cleared("w3")
	await prologue_karrok2(w)


static func prologue_karrok2(w: World) -> void:
	await w.wait(700)
	w.set_cutscene(true)
	var k := w.npc("karrok")
	if k:
		await w.pan_to(k.global_position, 700)
		await _say(w, "karrok", "N_KARROK", "PRO_K6")
		await _say(w, "karrok", "N_KARROK", "PRO_K7")
		await k.walk_to(w.tile(19, 29), 1.9)
		k.queue_free()
	Cast.sfx("beam_fall"); w.shake(0.2, 0.5)
	w.add_fire(17, 21, true); w.add_fire(20, 20, true); w.add_fire(23, 21, true)
	await _say(w, "", "", "PRO_BEAM")
	GameState.set_flag("pro_escape")
	GameState.set_flag("trig:pro_postern", false)
	await w.pan_back(600)
	Cast.music("prologue")
	w.set_cutscene(false)
	w.show_hint(w.tr("HINT_FLEE"), 6)


static func prologue_escape(w: World) -> void:
	if not GameState.flag("pro_escape"):
		GameState.set_flag("trig:pro_postern", false)
		w.set_cutscene(true)
		await _say(w, "", "", "PRO_POSTERN_EARLY")
		await w.player.walk_to(w.player.global_position + Vector3(1.5, 0, 0), 3.0)
		w.set_cutscene(false)
		return
	w.set_cutscene(true)
	w.set_blocker("postern", Vector3.ZERO, Vector3.ZERO, false)
	await w.player.walk_to(Vector3(-0.6, 0, w.player.global_position.z), 3.0)
	await w.hud.fade_out(900)
	Cast.music("", 0.6)
	Cast.ambient("", 0.6)
	await w.hud.card(PackedStringArray([w.tr("PRO_END_1"), "", w.tr("PRO_END_2"), w.tr("PRO_END_3"), "", w.tr("PRO_END_4")]))
	GameState.s.chapter = 1
	GameState.s.map = "prologue"
	GameState.s.spawn = "postern"
	GameState.set_flag("prologue_done")
	SaveSystem.save()
	w.cutscene = false
	w.get_tree().call_group("main", "back_to_title")


static func aldric_dead(w: World) -> void:
	if GameState.flag("aldric_dead"):
		await _say(w, "", "", "ALDRIC_DEAD")
