extends VBoxContainer

## Where a faction buys the Commonwealth's food and water (supply_trade.gd),
## in the Situation View. Played as the Commonwealth, it shows the prices and
## who owes us.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")
const SupplyTrade = preload("res://scripts/supply_trade.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH
const OTHERS = [LevelCatalog.OLIGARCH_COMBINE, LevelCatalog.NOMAD_FLOTILLA]

## After a trade, so the level can show the new supplies.
signal traded

## Off in the tests, which must not touch a player's save: the states then
## stay in `states`, by faction.
var use_save := true
var states := {}

var _faction_id: String
var _label: Label
var _result: Label
var _buy_buttons := {}
var _needs_button: Button
var _pay_button: Button

func _init(faction_id: String) -> void:
	_faction_id = faction_id

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var header = Label.new()
	header.text = "SUPPLIES WE SELL" if _faction_id == US else "BUY FROM THE COMMONWEALTH"
	header.add_theme_font_size_override("font_size", 12)
	add_child(header)
	_label = _make_label(Color(0.75, 0.85, 0.95))
	if _faction_id != US:
		for resource in SupplyTrade.PRICES:
			_buy_buttons[resource] = _make_button(_on_buy.bind(resource))
		_needs_button = _make_button(_on_cover_needs)
		_pay_button = _make_button(_on_pay)
		_result = _make_label(Color(0.6, 0.85, 0.7))
	refresh()

func refresh() -> void:
	if _faction_id == US:
		var lines = ["Every faction lives on its own supplies. One that wants ours pays in %s: %s." % [SupplyTrade.CURRENCY, _price_list()]]
		for other in OTHERS:
			var owed = SupplyTrade.debt(_state(other))
			if owed > 0.0:
				lines.append("%s owes us %s %s." % [LevelCatalog.faction_label(other), FactionHomeBase.amount_text(owed), SupplyTrade.CURRENCY])
		if lines.size() == 1:
			lines.append("Nobody owes us anything.")
		_label.text = "\n".join(lines)
		return

	var buyer = _state(_faction_id)
	var seller = _state(US)
	var our_upkeep = SolarSystemState.upkeep_cost(US)
	var debt = SupplyTrade.debt(buyer)
	_label.text = "Your own supplies are yours. Theirs cost %s: %s." % [SupplyTrade.CURRENCY, _price_list()]
	if debt > 0.0:
		_label.text += "\nYou owe them %s %s. Until it's paid, they only supply what your people need." % [FactionHomeBase.amount_text(debt), SupplyTrade.CURRENCY]
	for resource in _buy_buttons:
		var amount = SupplyTrade.can_buy(buyer, seller, our_upkeep, resource)
		var button: Button = _buy_buttons[resource]
		button.disabled = amount <= 0.0
		if amount > 0.0:
			button.text = "Buy %s %s for %s %s" % [FactionHomeBase.amount_text(amount), resource, FactionHomeBase.amount_text(amount * SupplyTrade.PRICES[resource]), SupplyTrade.CURRENCY]
			button.tooltip_text = ""
		else:
			button.text = "Buy %s" % resource
			if debt > 0.0:
				button.tooltip_text = "Pay what you owe first."
			elif SupplyTrade.for_sale(seller, our_upkeep, resource) <= 0.0:
				button.tooltip_text = "The Commonwealth has none to spare."
			else:
				button.tooltip_text = "You have no %s." % SupplyTrade.CURRENCY

	var needs = SupplyTrade.needs(buyer, seller, SolarSystemState.upkeep_cost(_faction_id), our_upkeep)
	_needs_button.visible = not needs.is_empty()
	_needs_button.text = "Get what your people need: %s. Pay what you can, owe the rest" % _amounts(needs)
	_pay_button.visible = debt > 0.0
	_pay_button.disabled = float(buyer["resources"].get(SupplyTrade.CURRENCY, 0.0)) <= 0.0
	_pay_button.text = "Pay what you owe"

func _on_buy(resource: String) -> void:
	_trade(func(buyer, seller, our_upkeep):
		var amount = SupplyTrade.buy(buyer, seller, our_upkeep, resource)
		return "" if amount <= 0.0 else "bought %s %s from the Commonwealth for %s %s" % [
			FactionHomeBase.amount_text(amount), resource, FactionHomeBase.amount_text(amount * SupplyTrade.PRICES[resource]), SupplyTrade.CURRENCY])

func _on_cover_needs() -> void:
	_trade(func(buyer, seller, our_upkeep):
		var supplied = SupplyTrade.cover_needs(buyer, seller, SolarSystemState.upkeep_cost(_faction_id), our_upkeep)
		return "" if supplied.is_empty() else "got %s from the Commonwealth and owes it %s" % [_amounts(supplied), _owed(buyer)])

func _on_pay() -> void:
	_trade(func(buyer, seller, _our_upkeep):
		var paid = SupplyTrade.pay_debt(buyer, seller)
		return "" if paid <= 0.0 else "paid the Commonwealth %s %s and owes it %s" % [
			FactionHomeBase.amount_text(paid), SupplyTrade.CURRENCY, _owed(buyer)])

## Runs `deal` on fresh states. It returns what the faction did, or "" if
## nothing changed hands. Every trade is published in the system log, which
## the Code asks for (CUR-X.6 section 6.6).
func _trade(deal: Callable) -> void:
	var buyer = _state(_faction_id)
	var seller = _state(US)
	var done: String = deal.call(buyer, seller, SolarSystemState.upkeep_cost(US))
	if done != "":
		if use_save:
			FactionHomeBase.save_state(seller)
			FactionHomeBase.save_state(buyer)
		_result.text = "%s %s." % [LevelCatalog.faction_label(_faction_id), done]
		SystemLog.log("[Trade] " + _result.text)
		traded.emit()
	refresh()

func _state(faction_id: String) -> Dictionary:
	return FactionHomeBase.load_state(faction_id) if use_save else states[faction_id]

func _price_list() -> String:
	var parts = []
	for resource in SupplyTrade.PRICES:
		parts.append("%s for a unit of %s" % [String.num(SupplyTrade.PRICES[resource], 1), resource])
	return ", ".join(parts)

func _amounts(supplies: Dictionary) -> String:
	var parts = []
	for resource in supplies:
		parts.append("%s %s" % [FactionHomeBase.amount_text(supplies[resource]), resource])
	return " and ".join(parts)

func _owed(buyer: Dictionary) -> String:
	var owed = SupplyTrade.debt(buyer)
	return "nothing" if owed <= 0.0 else "%s %s" % [FactionHomeBase.amount_text(owed), SupplyTrade.CURRENCY]

func _make_label(color: Color) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(330, 0)
	add_child(label)
	return label

func _make_button(action: Callable) -> Button:
	var button = Button.new()
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(action)
	add_child(button)
	return button
