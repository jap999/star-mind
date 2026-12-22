extends Node
## Data dunia (394 cabang ilmu), progres dan skor pemain (XP, level, streak),
## kurva lupa, ulangan berjarak, kesulitan adaptif, Badai Sinaps, dan pengaturan.
## Dipakai sebagai autoload "GameState".

signal mode_changed(old_mode: int, new_mode: int)
signal xp_gained(amount: int, label: String)
signal level_up(level: int, title: String)
signal star_changed(node_id: String)
signal edges_changed
signal stats_changed
signal absorbed
signal setting_changed(key: String, value: Variant)

## FSM keadaan game (Pertemuan 10): satu keadaan aktif pada satu waktu.
enum Mode { START, EXPLORE, DISCOVER, REVIEW, STORM, BREATH, ATLAS, PAUSED }
const MODE_NAMES := ["START", "EXPLORE", "DISCOVER", "REVIEW", "STORM", "BREATH", "ATLAS", "PAUSED"]

const DATA_PATH := "res://data/ilmu.json"
const SETTINGS_PATH := "user://pengaturan.cfg"
const GOLDEN := 2.399963229728653
const TITLES := ["Percikan", "Neuron Muda", "Dendrit", "Akson", "Sinaps", "Sirkuit",
	"Jaringan", "Korteks", "Polimatik", "Bintang Polimatik", "Semesta"]
const S_START := 3.0           # kekuatan ingatan awal (menit)
const S_MAX := 60.0 * 24.0 * 90.0
const S_GOLD := 60.0           # bintang emas setelah S >= 60 menit
const DUE_R := 0.5
const SENSE_LABEL := {"aroma": "Penciuman", "rasa": "Pengecap", "raba": "Peraba",
	"dengar": "Pendengaran", "gerak": "Tubuh", "lihat": "Penglihatan"}
const DEFAULT_SETTINGS := {"suara": true, "musik": 0.8, "sfx": 1.0, "ui": 0.8,
	"getar": true, "gerak_dikurangi": false, "fps": false}

var mode: int = Mode.START
var domains: Array = []        # {k, name, hue, desc, pos, radius, nodes: [id]}
var nodes: Array = []          # {id, di, k, name, desc, pos, quest}
var by_id := {}
var quests := {}
var player_name := ""
var data := {}
var settings := DEFAULT_SETTINGS.duplicate()
var player_in_safe_zone := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	_ensure_input_map()
	load_world()
	load_settings()
	data = fresh_profile()


func load_world() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	var raw_domains: Array = parsed["domains"]
	quests = parsed["quests"]
	var nd := raw_domains.size()
	for di in nd:
		var d: Dictionary = raw_domains[di]
		var a := float(di) / nd * TAU - PI / 2.0
		var r := 2150.0 + 150.0 * sin(di * 2.3)
		var dom := {"k": d["k"], "name": d["name"], "hue": float(d["hue"]) / 360.0, "desc": d["desc"],
			"pos": Vector2(cos(a), sin(a)) * r, "radius": 0.0, "nodes": []}
		var items: Array = d["items"]
		for k in items.size():
			var ang := k * GOLDEN + di * 0.7
			var rr := 52.0 * sqrt(k + 0.9)
			var n := {"id": "%s%d" % [d["k"], k], "di": di, "k": k, "name": items[k]["name"],
				"desc": items[k]["desc"], "pos": dom["pos"] + Vector2(cos(ang), sin(ang)) * rr,
				"quest": quests.get(items[k]["name"], null)}
			nodes.append(n)
			by_id[n["id"]] = n
			dom["nodes"].append(n["id"])
			dom["radius"] = maxf(dom["radius"], rr)
		domains.append(dom)


func fresh_profile() -> Dictionary:
	return {"v": 2, "xp": 0, "skill": 0.3, "streak": 0, "best": 0, "disc": 0, "answers": 0,
		"correct": 0, "absorbed": 0, "storms": 0, "storms_pass": 0, "breaths": 0,
		"quests": {}, "nodes": {}, "edges": {}, "last": ""}


func set_mode(m: int) -> void:
	if m == mode:
		return
	var old := mode
	mode = m
	mode_changed.emit(old, m)


# ---------------- pengaturan ----------------
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in DEFAULT_SETTINGS:
			settings[k] = cfg.get_value("umum", k, DEFAULT_SETTINGS[k])


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("umum", k, settings[k])
	cfg.save(SETTINGS_PATH)
	setting_changed.emit(key, value)


# ---------------- waktu & kurva lupa ----------------
func now_min() -> float:
	return Time.get_unix_time_from_system() / 60.0


func retention_of(st: Dictionary) -> float:
	return exp(-(now_min() - float(st["t"])) / float(st["S"]))


func retention(id: String) -> float:
	return retention_of(data["nodes"][id]) if data["nodes"].has(id) else 0.0


## "new", "due", "lit", atau "gold"
func node_state(id: String) -> String:
	if not data["nodes"].has(id):
		return "new"
	var st: Dictionary = data["nodes"][id]
	if retention_of(st) < DUE_R:
		return "due"
	return "gold" if int(st["m"]) == 1 else "lit"


func counts() -> Dictionary:
	var c := {"found": 0, "gold": 0, "due": 0}
	for id in data["nodes"]:
		c["found"] += 1
		var s := node_state(id)
		if s == "gold":
			c["gold"] += 1
		elif s == "due":
			c["due"] += 1
	return c


func accuracy() -> float:
	return float(data["correct"]) / float(data["answers"]) if int(data["answers"]) > 0 else 0.0


# ---------------- skor: XP & level (Pertemuan 12) ----------------
func lvl_xp(level: int) -> int:
	return roundi(40.0 * pow(level - 1, 1.7))


func level_of(xp: int) -> int:
	var lv := 1
	while lvl_xp(lv + 1) <= xp:
		lv += 1
	return lv


func title_of(level: int) -> String:
	return TITLES[mini(level - 1, TITLES.size() - 1)]


func gain_xp(amount: int, label: String) -> void:
	var before := level_of(int(data["xp"]))
	data["xp"] = int(data["xp"]) + amount
	xp_gained.emit(amount, label)
	var after := level_of(int(data["xp"]))
	if after > before:
		level_up.emit(after, title_of(after))
	stats_changed.emit()


func adapt(ok: bool) -> void:
	data["answers"] = int(data["answers"]) + 1
	if ok:
		data["correct"] = int(data["correct"]) + 1
	data["skill"] = clampf(float(data["skill"]) + (0.03 if ok else -0.17), 0.05, 0.98)


# ---------------- sinaps ----------------
func link_to(id: String) -> int:
	var bonus := 0
	var last: String = data["last"]
	if last != "" and last != id and by_id.has(last):
		var pair := [last, id]
		pair.sort()
		var key: String = "%s|%s" % pair
		var first: bool = not data["edges"].has(key)
		data["edges"][key] = int(data["edges"].get(key, 0)) + 1
		if first and by_id[last]["di"] != by_id[id]["di"]:
			bonus = 10
		edges_changed.emit()
	data["last"] = id
	return bonus


# ---------------- menemukan bintang ----------------
func ignite(id: String) -> void:
	var n: Dictionary = by_id[id]
	var dom: Dictionary = domains[n["di"]]
	var first_in_dom := true
	for other in dom["nodes"]:
		if data["nodes"].has(other):
			first_in_dom = false
			break
	data["nodes"][id] = {"S": S_START, "t": now_min(), "r": 0, "ok": 0, "m": 0}
	data["disc"] = int(data["disc"]) + 1
	var bonus := link_to(id)
	gain_xp(10 + (10 if first_in_dom else 0), "Rumpun baru terbuka" if first_in_dom else "Bintang menyala")
	if bonus > 0:
		gain_xp(bonus, "Sinaps lintas ilmu")
	var complete := true
	for other in dom["nodes"]:
		if not data["nodes"].has(other):
			complete = false
			break
	if complete:
		gain_xp(100, "Rumpun %s lengkap" % dom["name"])
	star_changed.emit(id)
	SaveManager.save_current()


## Badai Sinaps muncul setiap 4 penemuan.
func storm_due() -> bool:
	return int(data["disc"]) > 0 and int(data["disc"]) % 4 == 0


func complete_quest(id: String) -> bool:
	if data["quests"].has(id):
		return false
	data["quests"][id] = 1
	gain_xp(15, "Misi indra")
	SaveManager.save_current()
	return true


# ---------------- ulangan ----------------
func _distractors(n: Dictionary, k: int) -> Array:
	var same: Array = []
	var other: Array = []
	for m in nodes:
		if m["id"] == n["id"] or m["name"] == n["name"]:
			continue
		if m["di"] == n["di"]:
			same.append(m)
		else:
			other.append(m)
	var res := {}
	var names := {n["name"]: true}
	var guard := 0
	var skill := float(data["skill"])
	while res.size() < k and guard < 400:
		guard += 1
		var pool: Array = same if rng.randf() < 0.15 + skill * 0.75 else other
		var known := pool.filter(func(m): return data["nodes"].has(m["id"]))
		if known.size() >= 2 and rng.randf() < 0.65:
			pool = known
		var pick: Dictionary = pool[rng.randi() % pool.size()]
		if names.has(pick["name"]):
			continue
		names[pick["name"]] = true
		res[pick["id"]] = pick
	return res.values()


func _domain_distractors(di: int, k: int) -> Array:
	var nd := domains.size()
	var res := {}
	var guard := 0
	while res.size() < k and guard < 200:
		guard += 1
		var j: int
		if rng.randf() < float(data["skill"]) * 0.8:
			j = (di + [-2, -1, 1, 2][rng.randi() % 4] + nd) % nd
		else:
			j = rng.randi() % nd
		if j != di:
			res[j] = true
	return res.keys()


## Membuat soal: tipe A (deskripsi -> nama cabang, 60%) atau B (nama cabang -> rumpun).
func make_question(id: String) -> Dictionary:
	var n: Dictionary = by_id[id]
	var q := {"id": id, "R": retention(id)}
	if rng.randf() < 0.6:
		var opts: Array = [n] + _distractors(n, 3)
		opts.shuffle()
		q["type"] = "A"
		q["prompt"] = "Cabang ilmu mana yang mempelajari..."
		q["body"] = n["desc"]
		q["options"] = opts.map(func(m): return m["name"])
		q["correct"] = opts.find(n)
	else:
		var opts2: Array = [n["di"]] + _domain_distractors(n["di"], 3)
		opts2.shuffle()
		q["type"] = "B"
		q["prompt"] = "Termasuk rumpun ilmu apa..."
		q["body"] = n["name"]
		q["options"] = opts2.map(func(j): return domains[j]["name"])
		q["correct"] = opts2.find(n["di"])
	return q


func review_factor(r: float) -> float:
	return 1.3 if r > 0.9 else 2.2 + 0.8 * (1.0 - r)


## Skor ulangan = (skor dasar + bonus ingatan redup) × pengali combo + bonus waktu.
func review_xp(r: float, streak: int, elapsed: float, limit: float) -> int:
	var speed := 8.0 * (1.0 - elapsed / limit) if elapsed < limit else 0.0
	return roundi((15.0 + 25.0 * (1.0 - r)) * (1.0 + mini(streak, 10) * 0.05) + speed)


func answer_review(q: Dictionary, choice: int, elapsed: float, limit: float) -> Dictionary:
	var id: String = q["id"]
	var n: Dictionary = by_id[id]
	var st: Dictionary = data["nodes"][id]
	var r: float = q["R"]
	var ok := choice == int(q["correct"])
	st["t"] = now_min()
	st["r"] = int(st["r"]) + 1
	var xp := 2
	var mastered := false
	if ok:
		st["S"] = minf(S_MAX, float(st["S"]) * review_factor(r))
		st["ok"] = int(st["ok"]) + 1
		data["streak"] = int(data["streak"]) + 1
		data["best"] = maxi(int(data["best"]), int(data["streak"]))
		xp = review_xp(r, int(data["streak"]), elapsed, limit)
		if int(st["m"]) == 0 and float(st["S"]) >= S_GOLD:
			st["m"] = 1
			mastered = true
	else:
		st["S"] = maxf(2.0, float(st["S"]) * 0.5)
		data["streak"] = 0
	adapt(ok)
	var bonus := link_to(id)
	gain_xp(xp, "Ingatan menguat" if ok else "Usaha dihitung")
	if bonus > 0:
		gain_xp(bonus, "Sinaps lintas ilmu")
	if mastered:
		gain_xp(50, "%s dikuasai" % n["name"])
	star_changed.emit(id)
	SaveManager.save_current()
	return {"ok": ok, "xp": xp, "S": float(st["S"]), "mastered": mastered,
		"answer": n["name"] if q["type"] == "A" else domains[n["di"]]["name"]}


func fmt_duration(minutes: float) -> String:
	if minutes < 60.0:
		return "%d menit" % maxi(1, roundi(minutes))
	if minutes < 1440.0:
		return "%d jam" % roundi(minutes / 60.0)
	return "%d hari" % roundi(minutes / 1440.0)


# ---------------- Badai Sinaps ----------------
func next_storm_kind() -> String:
	return "gema" if int(data["storms"]) % 2 == 0 else "kilat"


func gema_length() -> int:
	return 3 + roundi(float(data["skill"]) * 5.0)


func gema_sequence(length: int) -> Array:
	var seq: Array = []
	for i in length:
		var v := rng.randi() % 4
		while i >= 2 and v == seq[i - 1] and v == seq[i - 2]:
			v = rng.randi() % 4
		seq.append(v)
	return seq


## 14 nama: 6 dari rumpun sasaran, 8 pengecoh (makin mirip saat keterampilan tinggi).
func kilat_trials(target_di: int) -> Array:
	var nd := domains.size()
	var marks: Array = []
	for i in 14:
		marks.append(1 if i < 6 else 0)
	marks.shuffle()
	var trials: Array = []
	var skill := float(data["skill"])
	for t in marks:
		var di := target_di
		if t == 0:
			if rng.randf() < 0.3 + skill * 0.6:
				di = (target_di + [-1, 1, -2, 2][rng.randi() % 4] + nd) % nd
			else:
				while di == target_di:
					di = rng.randi() % nd
		var pool: Array = domains[di]["nodes"]
		trials.append({"id": pool[rng.randi() % pool.size()], "target": t == 1})
	return trials


func kilat_duration() -> float:
	return 1.7 - float(data["skill"]) * 0.8


func storm_result(passed: bool, xp: int) -> void:
	adapt(passed)
	data["storms"] = int(data["storms"]) + 1
	if passed:
		data["storms_pass"] = int(data["storms_pass"]) + 1
	gain_xp(xp, "Badai Sinaps" if passed else "Usaha dihitung")
	SaveManager.save_current()


func breath_done() -> void:
	data["breaths"] = int(data["breaths"]) + 1
	gain_xp(20, "Napas tenang")
	SaveManager.save_current()


# ---------------- Kabut Lupa ----------------
## Dipanggil saat Hitbox Kabut Lupa menyentuh pemain (penalti skor: streak hilang, ingatan melemah).
func fog_absorb() -> void:
	var last: String = data["last"]
	if last != "" and data["nodes"].has(last):
		data["nodes"][last]["S"] = maxf(2.0, float(data["nodes"][last]["S"]) * 0.8)
		star_changed.emit(last)
	data["streak"] = 0
	data["absorbed"] = int(data.get("absorbed", 0)) + 1
	absorbed.emit()
	stats_changed.emit()
	SaveManager.save_current()


# ---------------- Input Map cadangan ----------------
func _ensure_input_map() -> void:
	var defaults := {"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER], "cancel": [KEY_ESCAPE],
		"zoom_in": [KEY_EQUAL], "zoom_out": [KEY_MINUS],
		"answer_1": [KEY_1], "answer_2": [KEY_2], "answer_3": [KEY_3], "answer_4": [KEY_4],
		"atlas": [KEY_M], "napas": [KEY_B], "pause": [KEY_P], "debug_fps": [KEY_F3]}
	for action in defaults:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for code in defaults[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
