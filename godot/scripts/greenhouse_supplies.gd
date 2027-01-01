extends RefCounted

## What passes between a faction's save and its farm in the Greenhouse Bay:
## banked H2O into the water tank, harvests into banked Food, and the farm
## itself, so it is still there on the next visit.
##
## Works on a state from FactionHomeBase.load_state() and leaves saving it to
## the caller, so the tests can run it without touching a player's save.

const Greenhouse = preload("res://scripts/farm/greenhouse.gd")

## One unit of H2O is one litre in the tank.
const LITRES_PER_H2O := 1.0

## Harvests count by their food energy, as they do in the farming game: a
## potato feeds people far better than a lettuce. At 100 kcal to a unit of
## Food, 10 H2O grow about 8 Food with a typical crop, from about 2 with
## radishes to 19 with carrots. The racks this farm replaced gave 6.
const KCAL_PER_FOOD := 100.0

## Every crop takes more nutrients than its own compost gives back, so a farm
## that goes on from visit to visit would run out for good. The station's
## recycled waste makes it up: this much each of the farm's days, a little
## more than the hungriest full bay uses, until the stock is back to what a
## new bay starts with.
const NUTRIENTS_PER_DAY := 0.2
const NUTRIENTS_KEPT := 20.0

## The faction's farm as it was left, or a new one. A new one starts with a
## dry tank: what its beds hold is enough to get the first seeds up.
static func open_bay(state: Dictionary) -> FarmBay:
	var bay = Greenhouse.make_bay()
	var saved = state.get("greenhouse")
	if typeof(saved) == TYPE_DICTIONARY and bay.set_state(saved):
		if _fits_the_room(bay):
			return bay
		bay.free()
		bay = Greenhouse.make_bay()
	bay.set_setting("tank_l", 0.0)
	return bay

static func keep_bay(state: Dictionary, bay: FarmBay) -> void:
	state["greenhouse"] = bay.get_state()

static func has_bay(state: Dictionary) -> bool:
	return typeof(state.get("greenhouse")) == TYPE_DICTIONARY and not state["greenhouse"].is_empty()

## Moves up to `amount` of banked H2O into the tank, as much as there is and
## as fits. Returns what it moved.
static func draw_water(state: Dictionary, bay: FarmBay, amount: float) -> float:
	var banked = float(state["resources"].get("H2O", 0.0))
	var tank: float = bay.get_setting("tank_l")
	var room = (float(bay.get_setting("tank_capacity_l")) - tank) / LITRES_PER_H2O
	var moved = maxf(0.0, minf(amount, minf(banked, room)))
	if moved > 0.0:
		state["resources"]["H2O"] = banked - moved
		bay.set_setting("tank_l", tank + moved * LITRES_PER_H2O)
	return moved

static func recycle(bay: FarmBay) -> void:
	var stock: float = bay.get_setting("nutrient_stock")
	if stock < NUTRIENTS_KEPT:
		bay.set_setting("nutrient_stock", minf(NUTRIENTS_KEPT, stock + NUTRIENTS_PER_DAY))

## Banks what FarmBay.harvest() returned. Returns the Food it came to.
static func bank_harvest(state: Dictionary, bay: FarmBay, harvest: Dictionary) -> float:
	var food = 0.0
	for species in bay.get_species_list():
		if species["key"] == harvest.get("species"):
			food = float(harvest["kg"]) * float(species["kcal_per_kg"]) / KCAL_PER_FOOD
	state["resources"]["Food"] = float(state["resources"].get("Food", 0.0)) + food
	return food

static func _fits_the_room(bay: FarmBay) -> bool:
	if bay.get_bed_count() != Greenhouse.BED_CENTERS.size():
		return false
	for bed in bay.get_bed_count():
		var info = bay.get_bed_info(bed)
		if info["rows"] != Greenhouse.BED_ROWS or info["cols"] != Greenhouse.BED_COLS:
			return false
	return true
