class_name Main
extends Node2D
## Game state, input, player, spawning (from the wave timeline), drops and level-ups.
## Weapons / enemies / projectiles / pickups / fx keep their own state and draw themselves.

enum State { PLAY, LEVELUP, OVER, WON, PAUSED }

const P_RADIUS := 16.0
const PICKUP_RADIUS := 26.0
const HURT_IFRAMES := 0.45
const JOY_R := 90.0                  ## joystick throw in px
const BASE_SPEED := 205.0
const BASE_HP := 100.0
const BASE_MAGNET := 120.0
const FOOD_HEAL := 30.0
const FOOD_CHANCE := 0.006
const VACUUM_CHANCE := 0.0025
const BOSS_ORB_SPEED := 140.0

var rng := RandomNumberGenerator.new()
var waves: WaveTimeline = GameData.WAVES
var state: State = State.PLAY
var t := 0.0
var kills := 0

# player
var p_pos := Vector2.ZERO
var p_face := Vector2.RIGHT
var p_hp := BASE_HP
var p_max_hp := BASE_HP
var p_speed := BASE_SPEED
var p_magnet := BASE_MAGNET
var p_hurt_t := 0.0                  ## invulnerable while > 0
var hurt_flash := 0.0

# light (see GameData: fuel is both vision and power)
var fuel := GameData.FUEL_MAX
var flare_t := 0.0                   ## > 0 while a flare keeps the light wide
var flare_cd := 0.0
var flares_used := 0
var cold_time := 0.0                 ## seconds spent with an empty lantern (stats / balance)
# meta (village + hero)
var hero: CharacterDef
var char_hp_mul := 1.0
var char_speed_mul := 1.0
var drain_mul := 1.0                 ## Oil Press makes the lantern burn slower
var bosses_killed := 0
var embers_gained := 0               ## awarded when the run ends (after the Market bonus)
var embers_parts := {}
var _awarded := false
# juice
var trauma := 0.0                    ## screen shake 0..1 (decays)
var auto_pause := true               ## pause when the app loses focus (tools turn this off)
var levelup_age := 0.0               ## seconds since the level-up cards opened (slide-in)
var _xp_streak := 0
var _xp_streak_t := 0.0
const PAUSE_OPTIONS := ["resume", "sfx", "music", "numbers", "shake", "quit"]
var fire_buff := -1                  ## Braziers.FIRES index of the lit brazier you stand in (-1 = none)
var magnet_mul := 1.0                ## Moon Fire raises pickup range while you stand in it

## Passive totals. Weapons read might/area/cooldown/amount; the rest feed player stats.
var mods := {"might": 1.0, "area": 1.0, "cooldown": 1.0, "amount": 0.0,
	"move": 1.0, "magnet": 1.0, "max_hp": 0.0, "regen": 0.0}
var passives := {}                   ## passive id -> level

# progression
var level := 1
var xp := 0
var xp_next := GameData.xp_to_next(1)
var pending_levelups := 0
var choices: Array = []

# messages
var banner := ""
var banner_col := Color.WHITE
var banner_t := 0.0

# spawning
var _spawn_acc := 0.0
var _event_i := 0

# input
var joy_active := false
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var _joy_index := -1
var ui_lock := 0.0                   ## ignore UI taps until this reaches 0

@onready var braziers: Braziers = $Braziers
@onready var enemies: Enemies = $Enemies
@onready var weapons: Weapons = $Weapons
@onready var shots: Shots = $Shots
@onready var hazards: Hazards = $Hazards
@onready var gems: Gems = $Gems
@onready var fx: Fx = $Fx
@onready var camera: Camera2D = $Camera
@onready var hud = $HUD/HUDDraw
@onready var shade: ColorRect = $Dark/Shade


func _ready() -> void:
	rng.randomize()
	braziers.setup(rng.randi())
	_apply_meta()
	weapons.add(GameData.weapon(hero.start_weapon), self)
	enemies.on_hit = _on_enemy_hit
	fx.numbers_on = Save.setting("numbers")
	Sfx.music()


## Chosen hero and permanent village bonuses from the save.
func _apply_meta() -> void:
	Save.ensure()
	hero = GameData.hero(Save.hero())
	char_hp_mul = hero.hp_mul
	char_speed_mul = hero.speed_mul
	mods["might"] = float(mods["might"]) + Save.bonus("might")
	mods["max_hp"] = float(mods["max_hp"]) + Save.bonus("max_hp")
	mods["magnet"] = float(mods["magnet"]) + Save.bonus("magnet")
	drain_mul = maxf(0.2, 1.0 - Save.bonus("drain"))
	_recalc()
	p_hp = p_max_hp


func _process(delta: float) -> void:
	if ui_lock > 0.0:
		ui_lock -= delta
	if state == State.LEVELUP:
		levelup_age += delta
	trauma = maxf(0.0, trauma - delta * 1.6)
	_xp_streak_t -= delta
	if _xp_streak_t <= 0.0:
		_xp_streak = 0
	if banner_t > 0.0:
		banner_t -= delta
	if state == State.PLAY:
		step(minf(delta, 1.0 / 30.0))


## One simulation tick. Called every frame while playing (and directly by tests).
func step(dt: float) -> void:
	t += dt
	if t >= GameData.RUN_TIME:
		_end(State.WON)
		return
	var dir := move_input()
	p_pos += dir * p_speed * dt
	if dir != Vector2.ZERO:
		p_face = dir.normalized()
	heal(float(mods["regen"]) * dt)
	if p_hurt_t > 0.0:
		p_hurt_t -= dt
	_light_tick(dt)

	_timeline(dt)
	enemies.step(dt, p_pos, P_RADIUS, light_radius(), braziers.lit_lights(), braziers.lit_positions())
	fire_buff = -1
	magnet_mul = 1.0
	braziers.step(dt, self)
	_boss_attacks()
	var touch := enemies.contact_mul(p_pos, P_RADIUS)
	if touch > 0.0:
		damage_player(GameData.contact_damage(t) * touch)
	weapons.step(dt)
	shots.step(dt, enemies, p_pos)
	var orb := hazards.step(dt, p_pos, P_RADIUS)
	if orb > 0.0:
		damage_player(orb)
	for d in enemies.compact():
		_on_enemy_died(d)
	var got := gems.step(dt, p_pos, p_magnet * magnet_mul, PICKUP_RADIUS)
	if got > 0:
		_xp_streak += 1
		_xp_streak_t = 0.6
		Sfx.play("xp", -12.0, 1.0 + minf(0.8, _xp_streak * 0.03))
	add_xp(got)
	for k in gems.collected:
		_on_pickup(k)
	fx.step(dt)
	if p_hp <= 0.0:
		p_hp = 0.0
		_end(State.OVER)
	_update_view(dt)


func move_input() -> Vector2:
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
			- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
			- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO:
		return k.normalized()
	return joy_vec.limit_length(1.0)


func heal(amount: float) -> void:
	p_hp = minf(p_max_hp, p_hp + amount)


func damage_player(amount: float) -> void:
	if p_hurt_t > 0.0 or state != State.PLAY:
		return
	p_hp -= amount
	p_hurt_t = HURT_IFRAMES
	hurt_flash = 1.0
	fx.ring(p_pos, 30.0, Color(1.0, 0.35, 0.35, 0.9))
	Sfx.play("hurt")
	shake(0.35)


## Add screen shake (if enabled in settings).
func shake(amount: float) -> void:
	if Save.setting("shake"):
		trauma = minf(1.0, trauma + amount)


func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSED
	_joy_release()
	Sfx.play("click")


func resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAY
	ui_lock = 0.2
	Sfx.play("click")


## Pause menu actions, in PAUSE_OPTIONS order.
func pause_option(i: int) -> void:
	if i < 0 or i >= PAUSE_OPTIONS.size():
		return
	match PAUSE_OPTIONS[i]:
		"resume": resume()
		"sfx": Save.toggle_setting("sfx")
		"music":
			Save.toggle_setting("music")
			Sfx.music(Save.setting("music"))
		"numbers": fx.numbers_on = Save.toggle_setting("numbers")
		"shake":
			Save.toggle_setting("shake")
			trauma = 0.0
		"quit":
			_award_embers(false)
			restart()
	if PAUSE_OPTIONS[i] in ["sfx", "music", "numbers", "shake"]:
		Sfx.play("click")


## Losing focus (app switched away, phone call, window unfocused) pauses the run.
func _notification(what: int) -> void:
	if auto_pause and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
			NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		pause()


func _on_enemy_hit(at: Vector2, dmg: float, lit: bool) -> void:
	fx.number(at, dmg, lit)
	Sfx.play("hit", -10.0, randf_range(0.9, 1.15))


## Current light radius in world px (fuel level, widened during a flare).
func light_radius() -> float:
	return GameData.light_radius(fuel, flare_t / GameData.FLARE_TIME)


func add_fuel(amount: float) -> void:
	fuel = clampf(fuel + amount, 0.0, GameData.FUEL_MAX)


func can_flare() -> bool:
	return state == State.PLAY and fuel >= GameData.FLARE_COST and flare_cd <= 0.0


## Burn fuel for a burst of light: damages and pushes back everything in the (widened) light
## and burns away boss orbs inside it. Returns false if it couldn't fire.
func flare() -> bool:
	if not can_flare():
		return false
	fuel -= GameData.FLARE_COST
	flare_t = GameData.FLARE_TIME
	flare_cd = GameData.FLARE_COOLDOWN
	flares_used += 1
	var r := light_radius()
	var dmg := GameData.flare_damage(level)
	for j in enemies.query(p_pos, r):
		enemies.hit(j, dmg, (enemies.pos[j] - p_pos).normalized() * GameData.FLARE_KNOCKBACK)
	hazards.clear_within(p_pos, r)
	fx.ring(p_pos, r * 0.5, Color(1.0, 0.85, 0.4, 1.0))
	fx.ring(p_pos, r * 0.8, Color(1.0, 0.95, 0.7, 0.8))
	Sfx.play("flare")
	shake(0.5)
	return true


func show_banner(text: String, col := Color("ffd36b"), secs := 2.5) -> void:
	banner = text
	banner_col = col
	banner_t = secs


# ---------- progression ----------

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = GameData.xp_to_next(level)
		pending_levelups += 1
		add_fuel(GameData.LEVELUP_FUEL)
	if pending_levelups > 0 and state == State.PLAY:
		_open_levelup()


func pick(i: int) -> void:
	if state != State.LEVELUP or i < 0 or i >= choices.size():
		return
	apply_choice(choices[i])
	pending_levelups -= 1
	if pending_levelups > 0:
		_open_levelup()
	else:
		state = State.PLAY
		p_hurt_t = maxf(p_hurt_t, 0.6)   # a moment of grace after the menu


## Apply a level-up choice: "w:<weapon>", "p:<passive>" or GameData.FALLBACK.
func apply_choice(id: String) -> void:
	if id == GameData.FALLBACK:
		heal(FOOD_HEAL)
	elif id.begins_with("w:"):
		var wid := id.substr(2)
		var w := weapons.get_weapon(wid)
		if w:
			w.level += 1
		else:
			weapons.add(GameData.weapon(wid), self)
	elif id.begins_with("p:"):
		var d := GameData.passive(id.substr(2))
		passives[d.id] = int(passives.get(d.id, 0)) + 1
		mods[d.stat] = float(mods[d.stat]) + d.per_level
		_recalc()
		if d.stat == "max_hp":
			heal(d.per_level)


## Name, description, tag and colour of a level-up choice, for the cards.
func describe_choice(id: String) -> Dictionary:
	if id == GameData.FALLBACK:
		return {"name": "Rest by the Flame", "desc": "Heal %d HP" % FOOD_HEAL, "tag": "", "color": Color("ff8fab"),
			"icon": "food"}
	if id.begins_with("w:"):
		var d := GameData.weapon(id.substr(2))
		var w := weapons.get_weapon(d.id)
		if w == null:
			return {"name": d.name, "desc": d.desc, "tag": "NEW WEAPON", "color": d.color, "icon": d.icon}
		return {"name": d.name, "desc": d.level_desc[w.level - 1],
			"tag": "Lv %d > %d" % [w.level, w.level + 1], "color": d.color, "icon": d.icon}
	var p := GameData.passive(id.substr(2))
	var lv := int(passives.get(p.id, 0))
	return {"name": p.name, "desc": p.desc, "tag": "NEW ITEM" if lv == 0 else "Lv %d > %d" % [lv, lv + 1],
		"color": p.color, "icon": p.icon}


## Chest: evolve a ready weapon if there is one, otherwise a free level-up.
func open_chest() -> void:
	var w := weapons.first_evolvable()
	if w:
		w.evolve()
		show_banner("EVOLVED: " + w.def.name, w.def.color, 3.0)
		Sfx.play("evolve")
		shake(0.3)
	else:
		show_banner("TREASURE!")
		Sfx.play("chest")
		pending_levelups += 1
		if state == State.PLAY:
			_open_levelup()


## Back to the village (Embers were saved when the run ended).
func restart() -> void:
	get_tree().change_scene_to_file("res://village.tscn")


# ---------- input ----------

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			match state:
				State.PLAY:
					if hud.pause_hit(e.position):
						pause()
					elif hud.flare_hit(e.position):
						flare()
					elif not joy_active:
						joy_active = true
						_joy_index = e.index
						joy_origin = e.position
						joy_vec = Vector2.ZERO
				State.LEVELUP:
					if ui_lock <= 0.0:
						pick(hud.card_at(e.position))
				State.PAUSED:
					pause_option(hud.pause_option_at(e.position))
				_:
					if ui_lock <= 0.0:
						restart()
		elif e.index == _joy_index:
			_joy_release()
	elif e is InputEventScreenDrag and joy_active and e.index == _joy_index:
		var off: Vector2 = e.position - joy_origin
		if off.length() > JOY_R:            # floating stick: base follows the finger
			joy_origin = e.position - off.normalized() * JOY_R
		joy_vec = (e.position - joy_origin) / JOY_R
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_P]:
			if state == State.PLAY:
				pause()
			elif state == State.PAUSED:
				resume()
		elif state == State.PLAY and e.keycode in [KEY_F, KEY_SPACE]:
			flare()
		elif state == State.LEVELUP and e.keycode >= KEY_1 and e.keycode <= KEY_3:
			pick(e.keycode - KEY_1)
		elif (state == State.OVER or state == State.WON) and e.keycode in [KEY_ENTER, KEY_SPACE]:
			restart()


func _joy_release() -> void:
	joy_active = false
	_joy_index = -1
	joy_vec = Vector2.ZERO


# ---------- internals ----------

func _recalc() -> void:
	p_speed = BASE_SPEED * float(mods["move"]) * char_speed_mul
	p_magnet = BASE_MAGNET * float(mods["magnet"])
	p_max_hp = (BASE_HP + float(mods["max_hp"])) * char_hp_mul


func _light_tick(dt: float) -> void:
	if flare_t > 0.0:
		flare_t = maxf(0.0, flare_t - dt)
	if flare_cd > 0.0:
		flare_cd -= dt
	fuel = maxf(0.0, fuel - GameData.FUEL_DRAIN * drain_mul * dt)
	if fuel > 0.0 and fuel < GameData.FUEL_MAX * 0.15:
		Sfx.play("warn", -8.0)
	if fuel <= 0.0 and braziers.lit_lights().all(func(l): return p_pos.distance_to(l[0]) > l[1]):
		cold_time += dt
		p_hp -= GameData.COLD_DPS * dt        # the cold ignores i-frames


func _open_levelup() -> void:
	if state != State.LEVELUP:
		levelup_age = 0.0
		Sfx.play("levelup")
	state = State.LEVELUP
	choices = GameData.roll_choices(rng, weapons.levels(), passives, 3)
	ui_lock = 0.42                   # cards finish sliding in first
	_joy_release()


func _end(s: State) -> void:
	state = s
	ui_lock = 0.8
	_joy_release()
	_award_embers(s == State.WON)


## Turn the run into Embers for the village, once.
func _award_embers(won: bool) -> void:
	if _awarded:
		return
	_awarded = true
	var r := GameData.embers_for_run(minf(t, GameData.RUN_TIME), kills, bosses_killed, braziers.lit_total, won)
	embers_parts = r[1]
	embers_gained = int(round(int(r[0]) * (1.0 + Save.bonus("embers"))))
	Save.record_run(embers_gained, minf(t, GameData.RUN_TIME), won)


func _timeline(dt: float) -> void:
	var ph := waves.phase_at(t)
	_spawn_acc += GameData.spawn_rate(t) * float(ph["rate"]) * dt
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		var id := WaveTimeline.pick_kind(ph["weights"], rng.randf())
		_spawn_at(p_pos + Vector2.from_angle(rng.randf() * TAU) * _spawn_dist(), id)
	while _event_i < waves.events.size() and float(waves.events[_event_i]["t"]) <= t:
		run_event(waves.events[_event_i])
		_event_i += 1


func run_event(e: Dictionary) -> void:
	var kind: String = e["kind"]
	var n := int(e["count"])
	var dist := _spawn_dist()
	match e["type"]:
		"ring":
			for i in n:
				_spawn_at(p_pos + Vector2.from_angle(TAU * i / n) * dist * 0.85, kind)
		"swarm":
			var a0 := rng.randf() * TAU
			for i in n:
				var a := a0 + rng.randf_range(-0.35, 0.35)
				_spawn_at(p_pos + Vector2.from_angle(a) * (dist + rng.randf_range(0, 120)), kind)
		"elite":
			for i in n:
				_spawn_at(p_pos + Vector2.from_angle(rng.randf() * TAU) * dist, kind, true)
		"boss":
			var d: EnemyDef = enemies.defs[enemies.def_index[kind]]
			enemies.spawn(p_pos + Vector2.from_angle(rng.randf() * TAU) * dist * 0.8, kind, GameData.enemy_hp(t))
			show_banner(d.name.to_upper() + " APPROACHES", Color("ff6b81"), 3.5)
			Sfx.play("boss")
			shake(0.6)


func _spawn_at(at: Vector2, id: String, is_elite := false) -> void:
	if enemies.count() < GameData.MAX_ENEMIES or is_elite:
		enemies.spawn(at, id, GameData.enemy_hp(t), is_elite)


func _spawn_dist() -> float:
	return get_viewport_rect().size.length() * 0.5 + 60.0


func _boss_attacks() -> void:
	for r in enemies.requests:
		var d: EnemyDef = enemies.defs[r[2]]
		if r[0] == "burst":
			hazards.ring(r[1], d.burst_count, BOSS_ORB_SPEED, GameData.contact_damage(t), rng.randf() * TAU)
		else:
			for i in d.summon_count:
				_spawn_at(r[1] + Vector2.from_angle(TAU * i / d.summon_count) * 110.0, "shade")
	enemies.requests.clear()


func _on_enemy_died(d: Array) -> void:
	var at: Vector2 = d[0]
	kills += 1
	gems.add(at, d[1])
	fx.burst(at, enemies.defs[d[2]].body, 10 if d[3] or d[4] else 5)
	Sfx.play("kill", -14.0, randf_range(0.85, 1.2))
	var big: bool = d[3] or d[4]
	fx.ring(at, 50.0 if big else 22.0, Color(0.75, 0.6, 1.0, 0.9))
	if big:
		gems.add(at + Vector2(0, -30), 0, Gems.CHEST)
		gems.add(at + Vector2(-26, 10), 0, Gems.OIL)
		gems.add(at + Vector2(26, 10), 0, Gems.OIL)
		shake(0.8 if d[4] else 0.3)
		if d[4]:
			bosses_killed += 1
			show_banner(enemies.defs[d[2]].name.to_upper() + " FALLS", Color("ffd36b"), 3.0)
	else:
		var oil_chance := GameData.OIL_PITY_CHANCE if fuel < GameData.OIL_PITY_BELOW else GameData.OIL_CHANCE
		var roll := rng.randf()
		if rng.randf() < oil_chance:
			gems.add(at + Vector2(8, 0), 0, Gems.OIL)
		if roll < FOOD_CHANCE:
			gems.add(at, 0, Gems.FOOD)
		elif roll < FOOD_CHANCE + VACUUM_CHANCE:
			gems.add(at, 0, Gems.VACUUM)


func _on_pickup(k: int) -> void:
	match k:
		Gems.CHEST: open_chest()
		Gems.VACUUM: gems.vacuum()
		Gems.OIL:
			add_fuel(GameData.OIL_FUEL)
			Sfx.play("oil")
		Gems.FOOD:
			heal(FOOD_HEAL)
			Sfx.play("oil", 0.0, 1.4)


func _update_view(dt: float) -> void:
	camera.position = p_pos
	var k := trauma * trauma
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * k * 22.0
	hurt_flash = maxf(0.0, hurt_flash - dt * 3.0)
	var mat := shade.material as ShaderMaterial
	var vs := get_viewport_rect().size
	mat.set_shader_parameter("hurt", hurt_flash)
	mat.set_shader_parameter("light", light_radius() / minf(vs.x, vs.y))
	mat.set_shader_parameter("cold", 1.0 if fuel <= 0.0 else 0.0)
	var extra := []
	for l in braziers.lit_lights():
		if extra.size() >= 8:
			break
		var uv: Vector2 = ((l[0] as Vector2) - p_pos) / vs + Vector2(0.5, 0.5)
		extra.append(Vector4(uv.x, uv.y, float(l[1]) / minf(vs.x, vs.y), 0.0))
	while extra.size() < 8:
		extra.append(Vector4.ZERO)
	mat.set_shader_parameter("lights", extra)
	mat.set_shader_parameter("light_count", mini(8, braziers.lit_lights().size()))
