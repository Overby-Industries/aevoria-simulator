extends RefCounted

## The Greenhouse Bay: the farm brought over from Aevoria Space Station
## Farming, what it takes from and gives to the faction's supplies, how it is
## kept between visits, and its training.

const CrewVoice = preload("res://scripts/farm/crew_voice.gd")
const Driver = preload("res://scripts/farm/training_driver.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const Greenhouse = preload("res://scripts/farm/greenhouse.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const Supplies = preload("res://scripts/greenhouse_supplies.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH
const LEVEL = "production_greenhouse_bay"

var runner

func _state(h2o: float) -> Dictionary:
	var state = FactionHomeBase.new_state(US)
	state["resources"] = {"H2O": h2o, "Food": 5.0}
	return state

## The room, on a state in memory. The skins are off because headless Godot
## logs an error when it frees an astronaut that has them.
func _enter(state: Dictionary) -> Node:
	var room = load("res://scenes/GreenhouseBay.tscn").instantiate()
	room.use_save = false
	room.state = state
	room.astronaut_recipe = {"skins": false}
	runner.add_child(room)
	await runner.get_tree().process_frame
	room.set_speed(0.0)          # the tests move time themselves
	room.voice.audio = false
	return room

func _close(node: Node) -> void:
	node.queue_free()
	await runner.get_tree().process_frame

func _find_button(node: Node, text: String) -> Button:
	for button in node.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null

# ---- the farm itself ----

func test_every_crop_grows_to_harvest() -> void:
	var any = Greenhouse.make_bay()
	var crops = any.get_species_list()
	any.free()
	runner.check_equal(crops.size(), 29, "crops")
	for crop in crops:
		var bay = Greenhouse.make_bay()
		bay.set_setting("auto_irrigate", true)
		bay.plant(0, 0, crop["key"])
		for day in 260:
			bay.advance_hours(24.0)
			bay.feed(0, 1.0)
			if bay.get_plant(0, 0)["ready"]:
				break
		var harvest = bay.harvest(0, 0)
		runner.check(harvest["ok"] and harvest["kg"] > 0.0, "%s ripens" % crop["key"])
		bay.free()

# ---- water in, food out ----

func test_water_comes_from_the_commons() -> void:
	var state = _state(15.0)
	var bay = Supplies.open_bay(state)
	runner.check_equal(bay.get_setting("tank_l"), 0.0, "a new tank is dry")
	runner.check_equal(Supplies.draw_water(state, bay, 10.0), 10.0, "moved")
	runner.check_equal(state["resources"]["H2O"], 5.0, "H2O left")
	runner.check_equal(bay.get_setting("tank_l"), 10.0, "litres in the tank")
	runner.check_equal(Supplies.draw_water(state, bay, 10.0), 5.0, "no more than is banked")
	runner.check_equal(Supplies.draw_water(state, bay, 10.0), 0.0, "nothing left to move")
	runner.check_equal(state["resources"]["H2O"], 0.0, "and never below zero")

	state["resources"]["H2O"] = 1000.0
	runner.check_equal(Supplies.draw_water(state, bay, INF), 185.0, "no more than fits")
	runner.check_equal(state["resources"]["H2O"], 815.0, "the rest stays banked")
	bay.free()

func test_harvest_is_banked_by_its_energy() -> void:
	var state = _state(0.0)
	var bay = Supplies.open_bay(state)
	# 770 and 150 kcal to the kilo.
	var potato = Supplies.bank_harvest(state, bay, {"species": "potato", "kg": 1.0})
	var lettuce = Supplies.bank_harvest(state, bay, {"species": "lettuce", "kg": 1.0})
	runner.check(is_equal_approx(potato, 7.7), "1 kg of potato is 7.7 Food: %s" % potato)
	runner.check(is_equal_approx(lettuce, 1.5), "1 kg of lettuce is 1.5 Food: %s" % lettuce)
	runner.check(is_equal_approx(state["resources"]["Food"], 5.0 + 9.2), "both are banked")
	bay.free()

## The farm is kept for good, so no crop may wear it out.
func test_nutrients_never_run_out() -> void:
	for crop in ["potato", "tomato", "zucchini", "radish"]:
		var bay = Greenhouse.make_bay()
		bay.set_setting("nutrient_stock", 2.0)
		bay.set_setting("auto_irrigate", true)
		bay.day_changed.connect(func(_day): Supplies.recycle(bay))
		var died = [0]
		bay.plant_died.connect(func(_bed, _slot): died[0] += 1)
		for day in 600:
			bay.set_setting("tank_l", 200.0)
			for bed in bay.get_bed_count():
				bay.feed(bed, 1.0)
				for slot in 8:
					bay.harvest(bed, slot)
					bay.plant(bed, slot, crop)
			bay.advance_hours(24.0)
		runner.check_equal(died[0], 0, "a bay full of %s for 600 days loses" % crop)
		bay.free()

# ---- kept between visits ----

func test_farm_survives_the_save_file() -> void:
	var state = _state(50.0)
	var bay = Supplies.open_bay(state)
	Supplies.draw_water(state, bay, 50.0)
	bay.set_setting("auto_irrigate", true)
	bay.set_bed_light_level(2, 0.35)
	for slot in 8:
		bay.plant(0, slot, "lettuce")
		bay.plant(1, slot, "wheat")
	bay.advance_hours(24.0 * 32.0)
	bay.harvest(0, 3)
	Supplies.keep_bay(state, bay)

	# Through JSON, which turns every number into a float.
	var again = Supplies.open_bay(JSON.parse_string(JSON.stringify(state)))
	runner.check_equal(JSON.stringify(again.get_state()), JSON.stringify(bay.get_state()), "the farm after saving and loading")
	runner.check(again.get_plant(0, 0)["ready"] and again.get_plant(0, 3)["empty"], "the lettuce is ripe, but for the one picked")

	bay.advance_hours(24.0 * 20.0)
	again.advance_hours(24.0 * 20.0)
	runner.check(is_equal_approx(again.get_plant(1, 5)["progress"], bay.get_plant(1, 5)["progress"]), "and it grows on the same")
	bay.free()
	again.free()

func test_saves_without_a_farm_get_a_new_one() -> void:
	var old = _state(0.0)
	old.erase("greenhouse")
	runner.check(not Supplies.has_bay(old), "a save from before the farm has none")
	# What a damaged file might hold.
	for greenhouse in [null, {}, 7.0, {"version": 99.0, "beds": [{}]}, {"version": 1.0, "beds": [1.0]},
			{"version": 1.0, "beds": [{"rows": 1.0}]}, {"version": 1.0, "beds": "none"}]:
		if greenhouse != null:
			old["greenhouse"] = greenhouse
		var bay = Supplies.open_bay(old)
		runner.check_equal(bay.get_bed_count(), 4, "beds with %s saved" % [greenhouse])
		runner.check(bay.get_plant(0, 0)["empty"] and bay.get_setting("tank_l") == 0.0, "and it's a new farm")
		bay.free()

func test_odd_values_in_a_save_are_contained() -> void:
	var bed = {"rows": 2.0, "cols": 4.0, "water_l": 900.0, "nutrient": "lots", "plants": [
		{"slot": 0.0, "species": "lettuce", "progress": 5.0, "health": 1.0},
		{"slot": 99.0, "species": "lettuce"}, {"slot": 1.0, "species": "triffid"}, "weed"]}
	var bay = Supplies.open_bay({"greenhouse": {"version": 1.0, "tank_l": 1e9, "beds": [bed, bed, bed, bed]}})
	runner.check_equal(bay.get_setting("tank_l"), 200.0, "a tank holds what it holds")
	runner.check_equal(bay.get_bed_info(0)["water_l"], bay.get_bed_info(0)["water_capacity_l"], "and so does a bed")
	runner.check(bay.get_plant(0, 0)["ready"], "the plant it can read is there")
	runner.check(bay.get_plant(0, 1)["empty"], "the crop it doesn't know isn't")
	bay.free()

# ---- the room ----

func test_a_visit_from_seed_to_food() -> void:
	var faction_before = LevelContext.current_faction_id
	var level_before = LevelContext.current_level_id
	LevelContext.current_faction_id = US
	LevelContext.current_level_id = LEVEL
	var room = await _enter(_state(64.0))
	runner.check(room._welcome != null and room.bay.paused, "the first visit offers the training, and time waits")
	_find_button(room, "Skip it").pressed.emit()
	runner.check(room._welcome == null and not room.bay.paused, "skipping it starts the clock")
	runner.check_equal(room.urgent_notes().size(), 1, "the crew asks for water")

	_find_button(room, "Add 10 H2O").pressed.emit()
	runner.check_equal(room.state["resources"]["H2O"], 54.0, "H2O after one press")
	_find_button(room, "Fill the tank").pressed.emit()
	runner.check_equal(room.state["resources"]["H2O"], 0.0, "H2O after filling the tank")
	runner.check(_find_button(room, "Fill the tank").disabled, "nothing left to draw")
	runner.check_equal(room.urgent_notes().size(), 0, "the crew is content")

	runner.check_equal(room.slot_buttons.press(0, 0), "sow", "the + sows")
	_find_button(room, "Sow the whole bed").pressed.emit()
	room._auto_check.button_pressed = true
	var days = Driver.run_until_kind(room, 0, 0, "harvest")
	runner.check(days > 25.0, "lettuce takes its 30 days or so: %s" % days)
	runner.check(not room.state["completed_levels"].has(LEVEL), "growing alone doesn't complete the level")
	runner.check_equal(room.slot_buttons.press(0, 0), "harvest", "the button harvests")
	runner.check(room.state["resources"]["Food"] > 5.0, "the harvest is banked")
	runner.check(room._harvest_text({"species": "radish", "kg": 0.028}).ends_with(": 0.04 Food for the Commons"), "a small harvest shows what it brought")
	runner.check_equal(room.state["completed_levels"], [LEVEL], "completed levels")
	room.slot_buttons.press(0, 1)
	runner.check_equal(room.state["completed_levels"], [LEVEL], "a second harvest doesn't complete it twice")

	var state = room.state
	await _close(room)
	room = await _enter(state)
	runner.check(room._welcome == null, "the second visit goes straight to the farm")
	runner.check(room.bay.get_plant(0, 0)["empty"] and room.bay.get_plant(0, 2)["ready"], "which is as it was left")
	runner.check(room._auto_check.button_pressed, "switches included")
	for label in ["Back to Hangar Deck", "Back to Level Select", "How to play"]:
		runner.check(_find_button(room, label) != null, label)
	await _close(room)
	LevelContext.current_faction_id = faction_before
	LevelContext.current_level_id = level_before

func test_the_crew_counts_one_and_many() -> void:
	runner.check_equal(CrewVoice.counted(1, "day"), "1 day", "one")
	runner.check_equal(CrewVoice.counted(12, "empty slot"), "12 empty slots", "many")

## At the size the HUD is laid out for, and scaled down to a small window.
func test_every_slot_can_be_reached() -> void:
	var window = runner.get_window()
	var size_before = window.size
	var scale_before = window.content_scale_factor
	for size in [Vector2i(1600, 900), Vector2i(1152, 648), Vector2i(1920, 1080)]:
		window.size = size
		var room = await _enter(_state(64.0))
		room.close_welcome()
		await runner.get_tree().process_frame
		await runner.get_tree().process_frame
		var panels = []
		for panel in room.find_children("*", "PanelContainer", true, false):
			if panel.is_visible_in_tree() and panel.get_parent().name != "CrewCaption":
				panels.append(panel.get_global_rect())
		runner.check(panels.size() >= 6, "the panels are up at %s: %d" % [size, panels.size()])
		for a in panels.size():
			for b in range(a + 1, panels.size()):
				runner.check(not panels[a].intersects(panels[b]), "panels apart at %s: %s and %s" % [size, panels[a], panels[b]])
		var view = room.get_viewport().get_visible_rect()
		for key in room.slot_buttons.buttons:
			var button = room.slot_buttons.buttons[key].get_global_rect()
			runner.check(view.encloses(button), "slot %s on screen at %s" % [key, size])
			for panel in panels:
				runner.check(not panel.intersects(button), "slot %s clear of the panels at %s" % [key, size])
		await _close(room)
		runner.check_equal(window.content_scale_factor, scale_before, "the next level's scale")
	window.size = size_before

func test_training_plays_through_by_itself() -> void:
	var training = load("res://scenes/GreenhouseTraining.tscn").instantiate()
	training.farm_recipe = {"skins": false}
	training.change_scene = false
	runner.add_child(training)
	await runner.get_tree().process_frame
	training.set_process(false)          # the test is the clock
	training.farm.bay.paused = true
	training.voice.set_process(false)
	training.voice.audio = false
	var lessons = []
	training.step_changed.connect(func(_index, id): lessons.append(id))
	training.toggle_watch()
	for i in 8000:
		training.tick(0.05)
		training.voice.tick(0.05)
		training.farm.bay.advance_hours(0.05 * training.farm.bay.time_scale)
		if i % 4 == 0:
			training.farm.slot_buttons.refresh()
		if training.current_id() == "finish":
			break
	runner.check_equal(lessons, ["sow", "grow", "dry", "harvest", "select", "ask", "finish"], "lessons")
	runner.check_equal(training.forced, 0, "lessons the demonstration couldn't do")
	runner.check(training.farm.bay.get_status()["harvested_kg"] > 0.0, "a crop was harvested")
	var done = [false]
	training.finished.connect(func(): done[0] = true)
	_find_button(training, "Open the greenhouse").pressed.emit()
	runner.check(done[0], "the last button ends it")
	await _close(training)
