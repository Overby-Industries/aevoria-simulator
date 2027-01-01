extends RefCounted

## Buying the Commonwealth's food and water (supply_trade.gd) and the panel
## for it.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")
const SupplyTrade = preload("res://scripts/supply_trade.gd")
const SupplyTradePanel = preload("res://scripts/supply_trade_panel.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH
const FLOTILLA = LevelCatalog.NOMAD_FLOTILLA
const COMBINE = LevelCatalog.OLIGARCH_COMBINE
const UPKEEP = {"Food": 2.4, "Potable Water": 2.4, "Steel": 2.8}

var runner

func _home(faction_id: String, resources: Dictionary) -> Dictionary:
	var state = FactionHomeBase.new_state(faction_id)
	state["resources"] = resources
	return state

func _check_banked(state: Dictionary, resource: String, expected: float, what: String) -> void:
	var banked = float(state["resources"].get(resource, 0.0))
	runner.check(is_equal_approx(banked, expected), "%s: expected %s %s, got %s" % [what, expected, resource, banked])

func test_buying_pays_us() -> void:
	var us = _home(US, {"Food": 50.0, "H2O": 4.0, "PGM": 1.0})
	var them = _home(FLOTILLA, {"PGM": 12.0})
	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "Food"), 10.0, "Food bought")
	_check_banked(them, "Food", 10.0, "the buyer")
	_check_banked(us, "Food", 40.0, "us")
	_check_banked(them, "PGM", 2.0, "the buyer")
	_check_banked(us, "PGM", 11.0, "us")
	runner.check_equal(SupplyTrade.debt(them), 0.0, "nothing owed")

	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "H2O"), 2.5, "H2O for the last 2 PGM")
	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "Food"), 0.0, "nothing without PGM")
	_check_banked(them, "PGM", 0.0, "the buyer")

func test_we_keep_our_own_people_fed() -> void:
	var us = _home(US, {"Food": 5.4})
	var them = _home(COMBINE, {"PGM": 100.0})
	runner.check(is_equal_approx(SupplyTrade.buy(them, us, UPKEEP, "Food"), 3.0), "all but one cycle")
	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "Food"), 0.0, "and no more")
	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "Potable Water"), 0.0, "nor what we don't have")
	runner.check(SupplyTrade.needs(_home(FLOTILLA, {}), us, UPKEEP, UPKEEP).is_empty(), "on account neither")

func test_nobody_goes_hungry_for_want_of_pgm() -> void:
	var us = _home(US, {"Food": 50.0, "Potable Water": 50.0})
	var them = _home(FLOTILLA, {"Food": 1.0, "PGM": 0.8})
	var got = SupplyTrade.cover_needs(them, us, UPKEEP, UPKEEP)
	runner.check(is_equal_approx(got["Food"], 1.4) and is_equal_approx(got["Potable Water"], 2.4), "exactly what was lacking: %s" % [got])
	_check_banked(us, "PGM", 0.8, "they pay what they have")
	runner.check(is_equal_approx(SupplyTrade.debt(them), 3.0), "and owe the rest: %s" % SupplyTrade.debt(them))

	runner.check(SupplyTrade.cover_needs(them, us, UPKEEP, UPKEEP).is_empty(), "covered is covered")
	them["resources"]["Food"] = 0.0
	runner.check(is_equal_approx(SupplyTrade.cover_needs(them, us, UPKEEP, UPKEEP)["Food"], 2.4), "owing doesn't stop the next one")
	runner.check(is_equal_approx(SupplyTrade.debt(them), 5.4), "which is added: %s" % SupplyTrade.debt(them))

	them["resources"]["PGM"] = 5.0
	runner.check_equal(SupplyTrade.buy(them, us, UPKEEP, "Food"), 0.0, "anything more waits until it's paid")
	runner.check_equal(SupplyTrade.pay_debt(them, us), 5.0, "a part payment")
	them["resources"]["PGM"] = 5.0
	runner.check(is_equal_approx(SupplyTrade.pay_debt(them, us), 0.4), "the rest, and no more than that")
	runner.check(SupplyTrade.debt(them) == 0.0, "nothing owed: %s" % SupplyTrade.debt(them))
	runner.check(SupplyTrade.buy(them, us, UPKEEP, "Food") > 0.0, "and they can buy again")

## A state as it comes back from its save file.
func _reloaded(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))

## The tests above give the upkeep as typed numbers. The game works it out, and
## 6 people x 0.4 Food is 2.4000000000000004, which a save file gives back as
## 2.4. That sliver is no shortage.
func test_a_rounding_sliver_is_no_shortage() -> void:
	var upkeep = SolarSystemState.upkeep_for(6, 14)
	var us = _home(US, {"Food": 50.0, "Potable Water": 50.0})
	var them = _home(FLOTILLA, {"PGM": 10.0, "Steel": upkeep["Steel"]})
	SupplyTrade.cover_needs(them, us, upkeep, upkeep)
	them = _reloaded(them)
	runner.check(SupplyTrade.needs(them, us, upkeep, upkeep).is_empty(), "nothing more to ask for: %s" % [SupplyTrade.needs(them, us, upkeep, upkeep)])
	runner.check(FactionHomeBase.covers(them["resources"], upkeep), "and the next supply cycle is covered: %s" % [them["resources"]])

func test_paying_the_exact_bill_leaves_no_debt() -> void:
	var upkeep = SolarSystemState.upkeep_for(6, 14)
	var us = _home(US, {"Food": 50.0, "Potable Water": 50.0, "H2O": 50.0})
	var them = _home(FLOTILLA, {"PGM": 4.8})
	SupplyTrade.cover_needs(them, us, upkeep, upkeep)
	runner.check(SupplyTrade.debt(them) == 0.0, "nothing owed: %s" % SupplyTrade.debt(them))
	them["resources"]["PGM"] = 1.0
	runner.check(SupplyTrade.buy(them, us, upkeep, "H2O") > 0.0, "and they can still buy")

func test_we_can_sell_down_to_exactly_one_cycle() -> void:
	var upkeep = SolarSystemState.upkeep_for(6, 14)
	var us = _home(US, {"Food": 12.4, "Potable Water": 12.4, "Steel": 2.8})
	var them = _home(COMBINE, {"PGM": 100.0})
	SupplyTrade.buy(them, us, upkeep, "Food")
	SupplyTrade.buy(them, us, upkeep, "Potable Water")
	runner.check(FactionHomeBase.covers(_reloaded(us)["resources"], upkeep), "our own cycle is still covered: %s" % [us["resources"]])

## A save written before the fix can already hold a debt of a sliver.
func test_a_saved_sliver_of_debt_is_no_debt() -> void:
	var them = _home(FLOTILLA, {"PGM": 1.0})
	them["supply_debt"] = 8.881784197001252e-16
	runner.check(SupplyTrade.debt(them) == 0.0, "nothing owed: %s" % SupplyTrade.debt(them))
	runner.check(SupplyTrade.buy(them, _home(US, {"H2O": 5.0}), UPKEEP, "H2O") > 0.0, "and they can buy")

## What a trade or a supply cycle leaves a hair short of a price still pays it.
func test_a_sliver_short_still_pays() -> void:
	var state = _home(FLOTILLA, {InfrastructureCondition.PARTS: 5.0 - 1e-12})
	runner.check(FactionHomeBase.holds(state["resources"], InfrastructureCondition.PARTS, InfrastructureCondition.REPAIR_COST), "5 Steel")
	runner.check_equal(FactionHomeBase.settle(state["resources"][InfrastructureCondition.PARTS] - 5.0), 0.0, "and none is left over or owing")

func test_a_real_shortage_still_counts() -> void:
	var upkeep = SolarSystemState.upkeep_for(6, 14)
	var them = _home(FLOTILLA, {"Food": 2.39, "Potable Water": 2.4, "Steel": 2.8})
	runner.check(not FactionHomeBase.covers(them["resources"], upkeep), "0.01 short is short")
	var lacking = SupplyTrade.needs(them, _home(US, {"Food": 50.0}), upkeep, upkeep)
	runner.check(is_equal_approx(lacking.get("Food", 0.0), 0.01), "and can be asked for: %s" % [lacking])
	runner.check_equal(FactionHomeBase.amount_text(0.01), "0.01", "a small amount doesn't read as nothing")
	runner.check_equal(FactionHomeBase.amount_text(4.0), "4.0", "the usual amounts read as before")
	runner.check_equal(FactionHomeBase.amount_text(0.0), "0.0", "and nothing is nothing")

## A rich tier shouldn't be able to buy for less than nothing, and a trade
## makes nothing out of thin air.
func test_trades_balance() -> void:
	for tier in DifficultyTier.TIERS.size():
		var us = DifficultyTier.starting_home(US, tier)
		var them = DifficultyTier.starting_home(COMBINE, tier)
		var before = {}
		for resource in ["Food", "Potable Water", "H2O", "PGM"]:
			before[resource] = float(us["resources"].get(resource, 0.0)) + float(them["resources"].get(resource, 0.0))
		for i in 40:
			SupplyTrade.buy(them, us, UPKEEP, ["Food", "Potable Water", "H2O"][i % 3])
			SupplyTrade.cover_needs(them, us, UPKEEP, UPKEEP)
			SupplyTrade.pay_debt(them, us)
		for resource in before:
			var after = float(us["resources"].get(resource, 0.0)) + float(them["resources"].get(resource, 0.0))
			runner.check(absf(after - before[resource]) < 0.001, "%s at tier %d: %s, then %s" % [resource, tier, before[resource], after])
			runner.check(float(us["resources"].get(resource, 0.0)) >= 0.0 and float(them["resources"].get(resource, 0.0)) >= 0.0, "no %s below zero" % resource)

func test_panel_sells_and_shows_who_owes() -> void:
	var states = {US: _home(US, {"Food": 500.0, "Potable Water": 500.0, "H2O": 500.0}), FLOTILLA: _home(FLOTILLA, {"PGM": 4.0}), COMBINE: _home(COMBINE, {})}
	var panel = SupplyTradePanel.new(FLOTILLA)
	panel.use_save = false
	panel.states = states
	runner.add_child(panel)
	var trades = [0]
	panel.traded.connect(func(): trades[0] += 1)
	runner.check_equal(panel._buy_buttons["Food"].text, "Buy 4.0 Food for 4.0 PGM", "what 4 PGM buys")
	panel._buy_buttons["Food"].pressed.emit()
	runner.check(panel._buy_buttons["Food"].disabled and panel._buy_buttons["H2O"].disabled, "nothing left to pay with")
	runner.check(panel._needs_button.visible, "but people still need water")
	panel._needs_button.pressed.emit()
	runner.check(not panel._needs_button.visible, "now they have it")
	runner.check(panel._pay_button.visible and panel._pay_button.disabled, "the debt shows, and can't be paid yet")
	runner.check_equal(trades[0], 2, "trades")
	runner.check(SystemLog.get_recent(1)[0]["text"].begins_with("[Trade] "), "trades are published")

	var ours = SupplyTradePanel.new(US)
	ours.use_save = false
	ours.states = states
	runner.add_child(ours)
	var owed = SupplyTrade.debt(states[FLOTILLA])
	runner.check(owed > 0.0 and ours._label.text.contains("%s owes us %.1f PGM" % [LevelCatalog.faction_label(FLOTILLA), owed]), "we see who owes us: %s" % ours._label.text)
	runner.check(ours._buy_buttons.is_empty(), "and don't sell to ourselves")
	states[FLOTILLA]["resources"]["PGM"] = 100.0
	panel.refresh()
	panel._pay_button.pressed.emit()
	ours.refresh()
	runner.check(ours._label.text.contains("Nobody owes us anything"), "until it's paid")
	panel.queue_free()
	ours.queue_free()
	await runner.get_tree().process_frame

## The same for every number of people from 1 to 100.
func test_rounding_in_a_save_is_no_need_and_no_debt() -> void:
	for people in range(1, 101):
		var upkeep = SolarSystemState.upkeep_for(people, 14)
		var bill = float(JSON.parse_string(JSON.stringify(upkeep["Food"] + upkeep["Potable Water"])))
		var us = _home(US, {"Food": 500.0, "Potable Water": 500.0})
		var them = _home(FLOTILLA, {"PGM": bill})
		SupplyTrade.cover_needs(them, us, upkeep, UPKEEP)
		us = _reloaded(us)
		them = _reloaded(them)
		runner.check_equal(SupplyTrade.debt(them), 0.0, "owed by %d who had exactly the price" % people)
		runner.check(SupplyTrade.needs(them, us, upkeep, UPKEEP).is_empty(), "%d people have all they need" % people)
		for resource in ["Food", "Potable Water"]:
			runner.check(FactionHomeBase.holds(them["resources"], resource, upkeep[resource]), "and the next cycle finds %s for %d" % [resource, people])
		them["resources"]["PGM"] = 5.0
		runner.check(SupplyTrade.can_buy(them, us, UPKEEP, "Food") > 0.0, "%d people can buy more" % people)

## Saves from before the rounding was looked after can hold such a debt.
func test_an_old_sliver_of_debt_lets_go() -> void:
	var states = {US: _home(US, {"Food": 500.0, "Potable Water": 500.0, "H2O": 500.0}), FLOTILLA: _home(FLOTILLA, {"Food": 50.0, "Potable Water": 50.0, "PGM": 4.0}), COMBINE: _home(COMBINE, {})}
	states[FLOTILLA]["supply_debt"] = 8.88178419700125e-16
	var panels = []
	for faction in [FLOTILLA, US]:
		var panel = SupplyTradePanel.new(faction)
		panel.use_save = false
		panel.states = states
		runner.add_child(panel)
		panels.append(panel)
	runner.check(not panels[0]._label.text.contains("You owe them"), "nothing owed: %s" % panels[0]._label.text)
	runner.check(not panels[0]._buy_buttons["Food"].disabled and not panels[0]._pay_button.visible, "so they can buy")
	runner.check(panels[1]._label.text.contains("Nobody owes us anything"), "and we aren't owed: %s" % panels[1]._label.text)
	for panel in panels:
		panel.queue_free()
	await runner.get_tree().process_frame

## The days of supplies a tier starts with last that many days, with a save
## and a load after each.
func test_banked_days_last_as_long_as_they_should() -> void:
	for people in range(1, 41):
		var need = SolarSystemState.upkeep_for(people, 0)["Food"]
		var banked = {"Food": need * 10.0}
		for day in 10:
			banked = JSON.parse_string(JSON.stringify(banked))
			runner.check(FactionHomeBase.holds(banked, "Food", need), "day %d for %d people" % [day + 1, people])
			banked["Food"] = maxf(0.0, banked["Food"] - need)
		runner.check(not FactionHomeBase.holds(banked, "Food", need), "and no longer for %d" % people)
