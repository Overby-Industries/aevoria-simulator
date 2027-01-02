extends RefCounted

## The First Contact modifier (first_contact.gd): when the voice turns up, what
## the Code lets the player answer, and the window that asks.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const FirstContact = preload("res://scripts/first_contact.gd")
const FirstContactWindow = preload("res://scripts/first_contact_window.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const Modifiers = preload("res://scripts/modifiers.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

var runner

func _game() -> Dictionary:
	return DifficultyTier.starting_home(US, 0, [Modifiers.FIRST_CONTACT])

func _right(number: int) -> int:
	var answers: Array = FirstContact.QUESTIONS[number]["answers"]
	return answers.find_custom(func(answer): return answer.get("right", false))

func _wrong(number: int) -> int:
	return 1 if _right(number) == 0 else 0

## Steps until the next question.
func _wait_for_it(state: Dictionary) -> int:
	var steps := 0
	while FirstContact.due(state) == -1 and steps < 100:
		FirstContact.advance(state)
		steps += 1
	return steps

func test_every_question_has_one_answer_the_code_allows() -> void:
	for question in FirstContact.QUESTIONS:
		runner.check_equal(question["answers"].filter(func(answer): return answer.get("right", false)).size(), 1, "one right answer")
		for answer in question["answers"]:
			runner.check(answer["says"].contains("CUR-N.1 §1."), "'%s' names its rule" % answer["text"])
			runner.check(answer["says"].begins_with("The Court says no.") != answer.get("right", false), "'%s' says if it's allowed" % answer["text"])

func test_nobody_knows_when() -> void:
	var first := {}
	var later := {}
	for i in 200:
		var state = _game()
		first[_wait_for_it(state)] = true
		FirstContact.answer(state, _right(0))
		later[_wait_for_it(state)] = true
	for row in [[first, FirstContact.FIRST_WAIT], [later, FirstContact.NEXT_WAIT]]:
		var steps: Array = row[0].keys()
		steps.sort()
		runner.check_equal(steps, range(row[1][0], row[1][1] + 1), "every wait happens, and no other")

func test_only_with_the_modifier() -> void:
	for state in [FactionHomeBase.new_state(US), DifficultyTier.starting_home(US, 4, [Modifiers.HOSTILE_START])]:
		for i in 20:
			FirstContact.advance(state)
		runner.check_equal([FirstContact.due(state), state[FirstContact.ID]], [-1, {}], "nothing ever comes")
	var old = FactionHomeBase.new_state(US)
	old.erase(FirstContact.ID)
	FactionHomeBase.save_state(old)
	runner.check_equal(FirstContact.due(FactionHomeBase.load_state(US)), -1, "an older save loads without it")

func test_the_right_answers() -> void:
	var state = _game()
	for number in FirstContact.QUESTIONS.size():
		_wait_for_it(state)
		runner.check_equal(FirstContact.due(state), number, "in order")
		FirstContact.answer(state, _right(number))
		runner.check_equal(FirstContact.due(state), -1, "settled, and the next one takes a while")
	runner.check(FirstContact.is_over(state), "over")
	runner.check_equal(_wait_for_it(state), 100, "and it stays over")
	runner.check_equal([LastingResults.trust(state), LastingResults.daily(state)], [56, {"PGM": -0.5}], "trust, and what the signal costs")

func test_the_court_turns_the_others_down() -> void:
	var state = _game()
	for number in FirstContact.QUESTIONS.size():
		_wait_for_it(state)
		for choice in FirstContact.QUESTIONS[number]["answers"].size():
			if choice != _right(number):
				runner.check(FirstContact.answer(state, choice).begins_with("The Court says no."), "no")
				runner.check_equal(FirstContact.due(state), number, "the same question still waits")
		FirstContact.answer(state, _right(number))
	runner.check_equal([LastingResults.trust(state), LastingResults.daily(state)], [46, {"PGM": -0.5}], "it costs trust, and the voice gets its signal all the same")

func test_cycles_and_levels_bring_it_closer() -> void:
	var state = _game()
	state[FirstContact.ID]["wait"] = 3
	FactionHomeBase.save_state(state)
	LevelContext.start_level("governance_fourteen_days", US)
	LevelContext.finish_current_level({}, [])
	runner.check_equal(int(FactionHomeBase.load_state(US)[FirstContact.ID]["wait"]), 2, "a finished level is a step")
	var world = SolarSystemState.load_state()
	world["last_cycle_time"] = Time.get_unix_time_from_system() - 2.5 * SolarSystemState.SECONDS_PER_CYCLE
	SolarSystemState.save_state(world)
	SolarSystemState.process_due_cycles(US)
	runner.check_equal(FirstContact.due(FactionHomeBase.load_state(US)), 0, "and so are two supply cycles")
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

# --- the window -------------------------------------------------------------------------------

func test_the_window() -> void:
	for number in FirstContact.QUESTIONS.size():
		var state = _game()
		state[FirstContact.ID] = {"wait": 0, "answered": number, "refused": 0}
		FactionHomeBase.save_state(state)
		var window = FirstContactWindow.new()
		window.faction_id = US
		var closed := [0]
		window.closed.connect(func(): closed[0] += 1)
		runner.add_child(window)
		runner.check(window._close_button.disabled, "it waits for an answer")
		window._answer_buttons[_wrong(number)].pressed.emit()
		runner.check(window._says.text.begins_with("The Court says no.") and window._close_button.disabled, "turned down")
		runner.check(window._answer_buttons[_wrong(number)].disabled and not window._answer_buttons[_right(number)].disabled, "and it can't be given again")
		window._answer_buttons[_right(number)].pressed.emit()
		for i in 3:
			await runner.get_tree().process_frame
		var panel: Control = window._says.get_parent().get_parent()
		runner.check(panel.size.y <= 700.0, "question %d is %d high" % [number + 1, panel.size.y])
		runner.check_equal(int(FactionHomeBase.load_state(US)[FirstContact.ID]["answered"]), number + 1, "saved")
		if number == FirstContact.QUESTIONS.size() - 1:
			runner.check(window._says.text.contains("-0.5 PGM each cycle") and window._says.text.contains("-4 trust"), "what lasts: %s" % window._says.text)
		window._close_button.pressed.emit()
		runner.check_equal(closed[0], 1, "closed")
		await runner.get_tree().process_frame
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

func test_level_select_opens_it() -> void:
	for wait in [1, 0]:
		var state = _game()
		state[FirstContact.ID]["wait"] = wait
		FactionHomeBase.save_state(state)
		var screen = load("res://scenes/LevelSelect.tscn").instantiate()
		runner.add_child(screen)
		await runner.get_tree().process_frame
		var windows = screen.get_children().filter(func(child): return child is FirstContactWindow)
		runner.check_equal(windows.size(), 1 if wait == 0 else 0, "with %d steps to go" % wait)
		screen.queue_free()
		await runner.get_tree().process_frame
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))
