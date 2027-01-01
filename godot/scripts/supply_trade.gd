extends RefCounted

## What another faction pays for the Commonwealth's food and water. Every
## faction lives on its own supplies. Using ours is a choice, and it costs
## PGM. docs/FACTIONS.md has the reasons.
##
## Works on states from FactionHomeBase.load_state() and leaves saving them to
## the caller, so the tests can run it without touching a player's save.
##
## Nobody is refused food or water for want of money, so a faction that can't
## pay still gets what its people need for the next supply cycle, and owes the
## rest. A debt has no interest and touches no vote.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")

const CURRENCY := "PGM"

## For one unit. About what it takes to mine and make one yourself.
const PRICES := {"Food": 1.0, "Potable Water": 1.0, "H2O": 0.8}

## Most of a resource that one purchase buys.
const LOT := 10.0

static func debt(buyer: Dictionary) -> float:
	return _without_dust(float(buyer.get("supply_debt", 0.0)))

## What the Commonwealth can spare: all but its own people's next supply
## cycle, which is `our_upkeep` in SolarSystemState.upkeep_cost()'s terms.
static func for_sale(seller: Dictionary, our_upkeep: Dictionary, resource: String) -> float:
	return _without_dust(banked(seller, resource) - float(our_upkeep.get(resource, 0.0)))

## How much of a resource the buyer would get for its PGM now: a lot, or what
## there is, or what it can pay for. Nothing while it still owes.
static func can_buy(buyer: Dictionary, seller: Dictionary, our_upkeep: Dictionary, resource: String) -> float:
	if debt(buyer) > 0.0:
		return 0.0
	return _without_dust(minf(LOT, minf(for_sale(seller, our_upkeep, resource), banked(buyer, CURRENCY) / PRICES[resource])))

## Returns the amount bought.
static func buy(buyer: Dictionary, seller: Dictionary, our_upkeep: Dictionary, resource: String) -> float:
	var amount = can_buy(buyer, seller, our_upkeep, resource)
	_move(seller, buyer, resource, amount)
	_move(buyer, seller, CURRENCY, amount * PRICES[resource])
	return amount

## Food and Potable Water the buyer's people lack for their next supply cycle
## and the Commonwealth can spare. `upkeep` is the buyer's.
static func needs(buyer: Dictionary, seller: Dictionary, upkeep: Dictionary, our_upkeep: Dictionary) -> Dictionary:
	var lacking = {}
	for resource in ["Food", "Potable Water"]:
		var amount = _without_dust(minf(float(upkeep[resource]) - banked(buyer, resource), for_sale(seller, our_upkeep, resource)))
		if amount > 0.0:
			lacking[resource] = amount
	return lacking

## Hands over what needs() lists. The buyer pays what it can and owes the
## rest. Returns what it got.
static func cover_needs(buyer: Dictionary, seller: Dictionary, upkeep: Dictionary, our_upkeep: Dictionary) -> Dictionary:
	var supplied = needs(buyer, seller, upkeep, our_upkeep)
	for resource in supplied:
		_move(seller, buyer, resource, supplied[resource])
		buyer["supply_debt"] = debt(buyer) + supplied[resource] * PRICES[resource]
	pay_debt(buyer, seller)
	return supplied

## Returns the PGM paid.
static func pay_debt(buyer: Dictionary, seller: Dictionary) -> float:
	var paid = minf(debt(buyer), banked(buyer, CURRENCY))
	_move(buyer, seller, CURRENCY, paid)
	buyer["supply_debt"] = _without_dust(debt(buyer) - paid)
	return paid

static func banked(state: Dictionary, resource: String) -> float:
	return _without_dust(float(state["resources"].get(resource, 0.0)))

## Without this, what a save rounded off would be offered, sold and owed as
## "0.0 Food".
static func _without_dust(amount: float) -> float:
	return amount if amount > FactionHomeBase.DUST else 0.0

static func _move(from: Dictionary, to: Dictionary, resource: String, amount: float) -> void:
	if amount > 0.0:
		from["resources"][resource] = maxf(0.0, banked(from, resource) - amount)
		to["resources"][resource] = banked(to, resource) + amount
