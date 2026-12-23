extends Node2D
## A hired helper. They come out of the farmhouse at 7 am, do their one job inside their area all day
## (water, harvest, plant, tend animals, weed and guard, clear land, or fish), and walk home at 6 pm.
## Clearing land and fishing use the farmer's own axe, pickaxe and rod, so they need buying first; a better
## tool hits harder or catches fish more often. They walk tile by tile like the farmer
## and use the same farm actions; harvests and animal goods go straight into the farmer's backpack.

const D := preload("res://scripts/data.gd")
const STEP := 0.3  # seconds per tile
const ACT := 0.5  # seconds spent on each action
const COLUMNS := 7
const PIXELS_PER_POSE := 16.0 / 3.0
const ROW := {"down": 0, "up": 1, "side": 2}
const NONE := Vector2i(-1, -1)
const PLAYER := preload("res://scripts/player.gd")

var farm: Node
var data: Dictionary  # the worker's entry in game.workers
var tile := Vector2i.ZERO
var from_tile := Vector2i.ZERO
var facing := Vector2i.DOWN
var moving := false
var progress := 0.0
var walked := 0.0
var path: Array[Vector2i] = []
var target := NONE  # the tile to work on once the path is walked
var target_animal: Node2D
var wait := 0.0
var stuck := 0
var going_home := false
var doing := ""  # the job being done right now: the first job, or the second when the first has nothing to do
var recheck := 0.0  # fishing as the second job: time until looking for first-job work again
var fish_spot := NONE  # the water tile this worker is fishing, once settled on the bank
var bob_spot := NONE  # where the bobber floats: a tile further out when that is water too
var cast_t := 0.0  # time since the cast started; the rod swings like the farmer's, then holds still
var biting := false  # the bobber is dipping: a fish is on and lands at the next tick
var line: Line2D  # the fishing line from the rod's tip to the bobber
var bobber: Sprite2D
var mark: Label  # the "!" over their head when a fish bites
var plain_tex: Texture2D
var fish_tex: Texture2D  # the farmer's rod cast (farmer_use.png) drawn in this worker's look
var sprite: Sprite2D
var tag: Label


func _ready() -> void:
	sprite = Sprite2D.new()
	plain_tex = load("res://assets/people/%s.png" % data.skin)
	var fish_path := "res://assets/people/%s_fish.png" % data.skin
	fish_tex = load(fish_path) if ResourceLoader.exists(fish_path) else null
	sprite.texture = plain_tex
	sprite.hframes = COLUMNS
	sprite.vframes = 3
	sprite.centered = false
	sprite.offset = Vector2(-8, -21)
	add_child(sprite)
	tag = Label.new()
	tag.text = data.name
	tag.add_theme_font_size_override("font_size", 6)
	tag.add_theme_color_override("font_color", Color("e8ffd0"))
	tag.add_theme_color_override("font_outline_color", Color("2b1d1e"))
	tag.add_theme_constant_override("outline_size", 2)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size = Vector2(40, 8)
	tag.position = Vector2(-20, -30)
	add_child(tag)
	wait = randf_range(0.1, 0.6)


func place(c: Vector2i) -> void:
	tile = c
	from_tile = c
	position = farm.tile_to_feet(c)
	farm.occupy(c, self)


func _process(delta: float) -> void:
	if farm.game.paused or farm.sleeping:
		_animate()
		return
	if moving:
		progress += delta / STEP
		walked += 16.0 * delta / STEP
		if progress >= 1.0:
			farm.release(from_tile, self)
			from_tile = tile
			moving = false
			progress = 0.0
			if "tend" in jobs() and not going_home and farm.game.products.has(tile) and _in_area(tile):
				farm.collect(tile)
			if not path.is_empty():
				_step()
	elif wait > 0.0:
		wait -= delta
	else:
		_think()
	position = farm.tile_to_feet(from_tile).lerp(farm.tile_to_feet(tile), progress if moving else 1.0)
	if fish_spot != NONE:
		_fishing_frame(delta)
	_animate()


func _in_area(c: Vector2i) -> bool:
	return (data.area as Rect2i).has_point(c)


func _think() -> void:
	if not going_home and farm.game.minutes >= D.WORK_END:
		going_home = true
		path.clear()
		target = NONE
		_stop_fishing()
	if fish_spot != NONE:
		_fish_tick()
		return
	if going_home:
		if tile.distance_to(farm.home_door) <= 1.0:
			farm.worker_went_home(data.name)
			return
		path = _route(func(c): return c == farm.home_door or c.distance_to(farm.home_door) <= 1.0)
		if path.is_empty():
			wait = 1.0
		else:
			_step()
		return
	if not path.is_empty():
		# still on the way (someone stepped in front of us for a moment): keep walking, don't work from here
		_step()
		return
	if target != NONE:
		_work()
		return
	var r: Rect2i = data.area
	if jobs().is_empty() or r.size == Vector2i.ZERO:
		_wander(Rect2i(farm.home_door - Vector2i(3, -1), Vector2i(7, 3)))
		return
	if _find_task():
		if path.is_empty():
			_work()
		else:
			_step()
		return
	# nothing to do: stay in the area and wait
	if not _in_area(tile):
		path = _route(func(c): return r.has_point(c))
		if not path.is_empty():
			_step()
			return
	_wander(r)


## Takes one step along the path, or waits a moment if someone is in the way.
func _step() -> void:
	if path.is_empty():
		return
	var next: Vector2i = path[0]
	facing = next - tile
	if not farm.is_free(next):
		stuck += 1
		wait = 0.25
		if stuck >= 2 and stuck % 2 == 0 and _detour():
			return  # found a way round whoever is standing there
		if stuck > 6:
			# nobody is moving (two workers face to face in a gate): give up, step aside and think again
			stuck = 0
			path.clear()
			target = NONE
			target_animal = null
			_step_aside(next)
		return
	stuck = 0
	path.remove_at(0)
	farm.occupy(next, self)
	from_tile = tile
	tile = next
	moving = true


## Someone has stood on the next tile for a moment: walk round them to the same place, if there's a way.
func _detour() -> bool:
	var goal: Vector2i = path.back()
	if goal == path[0]:
		return false  # they are standing on the very tile we're going to
	var found := _search(func(c: Vector2i) -> Vector2i: return c if c == goal else NONE, true)
	if found.is_empty() or found.path.is_empty() or not farm.is_free(found.path[0]):
		return false
	path = found.path
	stuck = 0
	wait = 0.0
	_step()
	return true


## Steps off the way, to a free tile that isn't the one we were heading for, so whoever is there can pass.
func _step_aside(blocked_at: Vector2i) -> void:
	wait = randf_range(0.4, 1.2)
	var away := tile - (blocked_at - tile)
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	dirs.shuffle()
	dirs.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return int(tile + p == away) < int(tile + q == away))  # backing off is the last resort
	for d in dirs:
		var c := tile + d
		if c != blocked_at and farm.is_free(c):
			path = [c]
			_step()
			return


func _wander(r: Rect2i) -> void:
	wait = randf_range(1.0, 2.5)
	if randf() < 0.5:
		return
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	dirs.shuffle()
	for d in dirs:
		if r.has_point(tile + d) and farm.is_free(tile + d):
			path = [tile + d]
			_step()
			return


## The worker's jobs in order: the first, then the second (paid for with the higher wage).
func jobs() -> Array:
	var out := []
	for j: String in [str(data.job), str(data.get("job2", ""))]:
		if j != "" and not j in out:
			out.append(j)
	return out


## Finds the nearest work in the area, first job first, and the path to stand next to it.
func _find_task() -> bool:
	for j: String in jobs():
		if _find_job(j):
			doing = j
			return true
	return false


## Whether the first job has work in the area right now that the worker can walk to.
func _first_job_waiting() -> bool:
	return _find_job(str(data.job), true)


## What one job could work on in the area: [tasks, pickups, animals].
func _gather(job: String) -> Array:
	var r: Rect2i = data.area
	var g = farm.game
	var tasks := {}  # tile -> true for things to work on
	var pickups := {}  # tiles to walk onto
	var animals := {}  # tile -> animal node
	match job:
		"water":
			for c: Vector2i in g.soil:
				if r.has_point(c) and not g.soil[c] and g.crops.has(c):
					tasks[c] = true
		"harvest":
			for c: Vector2i in g.crops:
				if r.has_point(c) and g.crop_stage(c) == 3:
					tasks[c] = true
		"plant":
			if _seed() != "":
				for c: Vector2i in g.soil:
					if r.has_point(c) and not g.crops.has(c):
						tasks[c] = true
		"tend":
			for a: Node2D in farm.animal_nodes:
				if a.data.owned and not a.data.tended and r.has_point(a.tile):
					animals[a.tile] = a
			for c: Vector2i in g.products:
				if r.has_point(c):
					pickups[c] = true
		"clear":
			for c: Vector2i in g.wild:
				if r.has_point(c) and g.owns(c) and g.has_tool(D.WILD[g.wild[c]].tool):
					tasks[c] = true
		"fish":
			if g.has_tool("rod"):
				for c: Vector2i in farm.water_cells:
					if farm.can_fish(c) and r.grow(1).has_point(c):
						tasks[c] = true
		"weed":
			for c: Vector2i in g.weeds:
				if r.has_point(c):
					tasks[c] = true
			# a crow pecking in the area: walk over to it, which scares it off
			for crow: Node2D in farm.crows:
				if crow.state == "peck" and r.has_point(crow.target):
					tasks[crow.target] = true
	return [tasks, pickups, animals]


## Finds the nearest work for one job and the path to stand next to it (or on it, for things to pick up).
## With only_look, just says whether there is any, and changes nothing.
func _find_job(job: String, only_look := false) -> bool:
	var w := _gather(job)
	var tasks: Dictionary = w[0]
	var pickups: Dictionary = w[1]
	var animals: Dictionary = w[2]
	if tasks.is_empty() and pickups.is_empty() and animals.is_empty():
		return false
	var found := _search(func(c: Vector2i) -> Vector2i:
		if pickups.has(c):
			return c
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if tasks.has(c + d) or animals.has(c + d):
				return c + d
		return c if tasks.has(c) else NONE)
	if found.is_empty():
		return false
	if only_look:
		return true
	path = found.path
	target = found.target
	target_animal = animals.get(target)
	if pickups.has(target):
		target = NONE  # walking onto it picks it up
		if path.is_empty():
			farm.collect(tile)
	return true


## Breadth-first search over walkable tiles. goal(c) returns the tile to work on from c, or NONE.
## With round_people, also keeps off tiles someone is standing on close by (within 4 steps), to walk round them.
func _search(goal: Callable, round_people := false) -> Dictionary:
	var start := tile
	var came := {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var limit: int = farm.map_size.x * farm.map_size.y
	while head < queue.size() and head < limit:
		var c := queue[head]
		head += 1
		var t: Vector2i = goal.call(c)
		if t != NONE:
			var p: Array[Vector2i] = []
			var k := c
			while k != start:
				p.push_front(k)
				k = came[k]
			return {"path": p, "target": t}
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if came.has(n) or not farm.in_map(n) or farm.blocked.has(n):
				continue
			var who = farm.occupied.get(n)
			if who != null and who != self and who.has_method("set_present"):
				continue  # villagers never move, so walk around them
			if round_people and who != null and who != self and absi(n.x - start.x) + absi(n.y - start.y) <= 4:
				continue
			came[n] = c
			queue.append(n)
	return {}


func _route(goal: Callable) -> Array[Vector2i]:
	var found := _search(func(c: Vector2i) -> Vector2i: return c if goal.call(c) else NONE)
	return found.path if not found.is_empty() else ([] as Array[Vector2i])


func _seed() -> String:
	var g = farm.game
	if data.seed != "" and g.count("seed:" + data.seed) > 0 and g.in_season(data.seed):
		return data.seed
	if data.seed != "":
		return ""
	for id: String in g.seeds_owned():
		if g.in_season(id):
			return id
	return ""


func _work() -> void:
	var t := target
	target = NONE
	wait = ACT
	if target_animal:
		t = target_animal.tile
		if absi(t.x - tile.x) + absi(t.y - tile.y) != 1:
			target_animal = null
			wait = 0.1  # it wandered off; look again
			return
	if t != tile and absi(t.x - tile.x) + absi(t.y - tile.y) != 1:
		# not next to it (the walk was cut short): look for work again from here
		target_animal = null
		wait = 0.1
		return
	if t != tile:
		facing = t - tile
		facing = Vector2i(signi(facing.x), 0) if absi(facing.x) >= absi(facing.y) else Vector2i(0, signi(facing.y))
	var did := false
	match doing:
		"water":
			did = farm.water(t)
		"harvest":
			did = farm.harvest(t)
		"plant":
			var s := _seed()
			did = s != "" and farm.plant(t, s)
		"tend":
			if target_animal:
				did = farm.tend(target_animal)
		"weed":
			did = farm.pull_weed(t)
		"clear":
			if farm.game.wild.has(t):
				var tool: String = D.WILD[farm.game.wild[t]].tool
				# a copper tool lands two hits each swing, a gold one three
				for i in 1 + maxi(int(farm.game.tools.get(tool, 0)), 0):
					did = farm.hit_wild(t, tool) > 0 or did
				if did:
					farm.audio.sfx_at("crack" if tool == "pick" else "chop", self, -4.0)
		"fish":
			if farm.can_fish(t) and farm.game.has_tool("rod"):
				_start_fishing(t)
	target_animal = null
	if did:
		var tw := create_tween()
		tw.tween_property(sprite, "position:y", -2.0, 0.08)
		tw.tween_property(sprite, "position:y", 0.0, 0.12)


## Settle on the bank and cast, the same way the farmer does: the rod swings out, the bobber lands, then
## it bobs until a fish bites.
func _start_fishing(t: Vector2i) -> void:
	if absi(t.x - tile.x) + absi(t.y - tile.y) != 1:
		return  # only from the bank right next to the water
	fish_spot = t
	facing = t - tile
	bob_spot = t + facing if farm.can_fish(t + facing) else t
	if line == null:
		line = Line2D.new()
		line.width = 1.0
		line.default_color = Color(1, 1, 1, 0.75)
		line.z_index = 1
		add_child(line)
		bobber = Sprite2D.new()
		bobber.texture = preload("res://assets/sprites/bobber.png")
		bobber.z_index = 1
		add_child(bobber)
		mark = Label.new()
		mark.text = "!"
		mark.add_theme_font_size_override("font_size", 12)
		mark.add_theme_color_override("font_color", Color("ffd648"))
		mark.add_theme_color_override("font_outline_color", Color("2b1d1e"))
		mark.add_theme_constant_override("outline_size", 3)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.size = Vector2(16, 14)
		add_child(mark)
	_cast()


func _cast() -> void:
	cast_t = 0.0
	biting = false
	line.visible = false
	bobber.visible = false
	mark.visible = false
	wait = _cast_time() + _fish_every()


## How long the rod's swing takes, from the farmer's timings.
func _cast_time() -> float:
	var times: Array = PLAYER.USE.rod["side" if facing.x != 0 else "front"]
	var sum := 0.0
	for x: float in times:
		sum += x
	return sum


func _fish_every() -> float:
	return D.ROD_WORKER_EVERY[clampi(int(farm.game.tools.get("rod", 0)), 0, 2)] * randf_range(0.8, 1.2)


## Each few seconds on the bank a fish may bite: the bobber dips, then it lands in the farmer's backpack.
func _fish_tick() -> void:
	if not "fish" in jobs() or not farm.game.has_tool("rod") or not data.area.grow(1).has_point(fish_spot):
		_stop_fishing()
		return
	if biting:
		var f: String = farm.fishing.pick_fish(bob_spot)
		farm.game.add(f)
		farm.game.fish_caught[f] = int(farm.game.fish_caught.get(f, 0)) + 1
		farm.game.changed.emit()
		farm._pop_item(preload("res://assets/sprites/fish.png"), Rect2(int(D.FISH[f].icon) * 16, 0, 16, 16), position)
		farm.ground_fx.spawn("splash", _bobber_home() + position + Vector2(0, 2))
		farm.audio.sfx_at("catch", self, -6.0)
		_cast()  # and cast again
	elif randf() < D.WORKER_CATCH:
		biting = true
		cast_t = maxf(cast_t, _cast_time())
		farm.ground_fx.spawn("splash", _bobber_home() + position + Vector2(0, 2))
		farm.audio.sfx_at("bite", self, -8.0)
		wait = 0.7
	else:
		farm.ground_fx.spawn("ripple", _bobber_home() + position + Vector2(0, 3))
		wait = _fish_every()


## The bobber, line and "!" while fishing, like fishing.gd draws them for the farmer.
func _fishing_frame(delta: float) -> void:
	if not farm.game.paused and not farm.sleeping:
		cast_t += delta
		if data.job != "fish" and not biting:
			recheck -= delta
			if recheck <= 0.0:
				recheck = 3.0
				if _first_job_waiting():
					# back to the first job: reel in
					_stop_fishing()
					wait = 0.2
					return
	var landed := cast_t >= _cast_time()
	if landed and not bobber.visible:
		bobber.visible = true
		line.visible = true
		farm.audio.sfx_at("cast", self, -8.0)
		farm.ground_fx.spawn("ripple", _bobber_home() + position + Vector2(0, 3))
	if not landed:
		return
	var home := _bobber_home()
	bobber.position = home + (Vector2(0, 2.0 + roundf(sin(cast_t * 30.0))) if biting else Vector2(0, roundf(sin(cast_t * 3.0) * 0.6)))
	mark.visible = biting
	mark.position = Vector2(-8, -44 + roundf(sin(cast_t * 12.0)))
	# the line sags a little between the rod's tip and the bobber
	var a := _rod_tip()
	var b := bobber.position - Vector2(0, 2)
	var mid := (a + b) / 2.0 + Vector2(0, 2 if biting else 6)
	var pts := PackedVector2Array()
	for i in 9:
		var k := i / 8.0
		pts.append(a.lerp(mid, k).lerp(mid.lerp(b, k), k))
	line.points = pts


func _bobber_home() -> Vector2:
	return farm.tile_to_feet(bob_spot) - Vector2(0, 7) - position


## The rod's tip in the cast's last frame, as in fishing.gd.
func _rod_tip() -> Vector2:
	if facing.x != 0:
		return Vector2(13.0 * facing.x, 2)
	return Vector2(0, 6) if facing.y > 0 else Vector2(0, -28)


func _stop_fishing() -> void:
	fish_spot = NONE
	biting = false
	if line:
		line.visible = false
		bobber.visible = false
		mark.visible = false


func _animate() -> void:
	var row := "side" if facing.x != 0 else ("down" if facing.y > 0 else "up")
	sprite.flip_h = facing.x < 0
	if fish_spot != NONE and fish_tex and not moving:
		# the farmer's rod cast in this worker's look: swing out, then hold the last frame
		_show(fish_tex, 4, 9, Vector2(-20, -31))
		var times: Array = PLAYER.USE.rod["side" if facing.x != 0 else "front"]
		var pose := times.size() - 1
		var left := cast_t
		for i in times.size():
			left -= times[i]
			if left < 0.0:
				pose = i
				break
		var tier := clampi(int(farm.game.tools.get("rod", 0)), 0, 2)
		sprite.frame = (tier * 3 + ROW[row]) * 4 + pose
		return
	_show(plain_tex, COLUMNS, 3, Vector2(-8, -21))
	var col := 0
	if moving:
		col = 1 + int(walked / PIXELS_PER_POSE) % (COLUMNS - 1)
	else:
		walked = 0.0
	sprite.frame = ROW[row] * COLUMNS + col


func _show(tex: Texture2D, h: int, v: int, off: Vector2) -> void:
	if sprite.texture != tex:
		sprite.texture = tex
		sprite.hframes = h
		sprite.vframes = v
		sprite.offset = off
