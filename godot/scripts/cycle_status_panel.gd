extends CanvasLayer

## Top-center dock: the shared cycle/day counter (solar_system_state.gd)
## plus a live read of this faction's population and supply-cycle
## upkeep, docked everywhere VCI/Commons/the account panel already are
## (see level_chrome.gd) so a starvation warning is visible no matter
## which level you're standing in, not just inside the Situation View
## itself (situation_view.gd's own Civil Engineering panel has the same
## numbers plus the actual Grow Population actions -- this is the
## always-on summary). The cycle number itself now advances on its own,
## once per real 24h day (SolarSystemState.process_due_cycles()) -- there
## is no manual "run a cycle" action anymore.
##
## Joins the "cycle_status_panel" group and exposes refresh() so
## situation_view.gd can push a live update after Grow Population, and
## level_chrome.gd can push one after an automatic cycle catch-up --
## otherwise this panel (built once in _ready(), unlike situation_view.gd's
## own Civil Engineering panel which rebuilds its own labels every action)
## would keep showing a stale cycle number until the next scene load.
## group broadcast (call_group), not a direct reference, since LevelChrome
## owns this panel's construction and never hands the instance back to the
## level that added it.
##
## Same styling convention as vci_commons_panel.gd -- GlassPanelFrame +
## GlassPanel.make() background, ThemeBootstrap.theme.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")
const SteadyDays = preload("res://scripts/steady_days.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")

const GROUP_NAME = "cycle_status_panel"

## Set before add_child() -- see level_chrome.gd's matching flag.
var light_theme: bool = false

var _faction_id: String
var _panel: PanelContainer
var _header: Label
var _pop_label: Label
var _status_label: Label
var _steady_label: Label
var _lasting_label: Label

func _init(faction_id: String) -> void:
	_faction_id = faction_id

func _ready() -> void:
	add_to_group(GROUP_NAME)

	var panel = PanelContainer.new()
	_panel = panel
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = HudPanelTheme.panel_variation(light_theme)
	panel.custom_minimum_size = Vector2(380, 0)
	add_child(panel)

	HudPanelTheme.add_background(panel, light_theme, Color(0.05, 0.08, 0.15, 0.35), 1.0)

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	panel.add_child(outer)

	_header = Label.new()
	_header.add_theme_font_size_override("font_size", 14)
	_header.add_theme_color_override("font_color", HudPanelTheme.header_color(light_theme))
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(_header)

	_pop_label = Label.new()
	_pop_label.add_theme_font_size_override("font_size", 11)
	_pop_label.add_theme_color_override("font_color", HudPanelTheme.body_color(light_theme))
	_pop_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(_pop_label)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(330, 0)
	outer.add_child(_status_label)

	_steady_label = Label.new()
	_steady_label.add_theme_font_size_override("font_size", 10)
	_steady_label.add_theme_color_override("font_color", HudPanelTheme.body_color(light_theme))
	_steady_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_steady_label.tooltip_text = "A day counts when its upkeep was paid and the Vital Continuity Index ended it above Elevated Risk."
	_steady_label.mouse_filter = Control.MOUSE_FILTER_STOP
	outer.add_child(_steady_label)

	_lasting_label = Label.new()
	_lasting_label.add_theme_font_size_override("font_size", 10)
	_lasting_label.add_theme_color_override("font_color", HudPanelTheme.body_color(light_theme))
	_lasting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lasting_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lasting_label.custom_minimum_size = Vector2(330, 0)
	_lasting_label.tooltip_text = "What you decided in the levels you finished. Level Select lists it on each level."
	_lasting_label.mouse_filter = Control.MOUSE_FILTER_STOP
	outer.add_child(_lasting_label)

	refresh()

	panel.minimum_size_changed.connect(_place)
	get_viewport().size_changed.connect(_place)
	# The level's own panels have no size until they are laid out.
	_place.call_deferred()

## Top center, or as far right of that as a level's own panel along the top
## (the violation log) makes it go.
func _place() -> void:
	# Moving a panel keeps the size it has, so shrink it to its text first.
	_panel.reset_size()
	var x = (get_viewport().get_visible_rect().size.x - _panel.size.x) * 0.5
	for other in get_tree().get_nodes_in_group(HudPanelTheme.TOP_ROW_GROUP):
		if other.is_visible_in_tree():
			x = maxf(x, other.get_global_rect().end.x + HudPanelTheme.GAP)
	_panel.position = Vector2(x, 20)

func refresh() -> void:
	var cycle = SolarSystemState.get_current_cycle()
	var totals = SolarSystemState.total_population(_faction_id)
	var cost = SolarSystemState.upkeep_cost(_faction_id)
	var state = FactionHomeBase.load_state(_faction_id)
	var short = not FactionHomeBase.covers(LastingResults.next_cycle(state), cost)

	_header.text = "CYCLE %d" % cycle
	_pop_label.text = "Population: %d biological, %d silicon-based" % [totals["biological"], totals["silicon"]]

	_steady_label.text = SteadyDays.status(state)
	var lasting = LastingResults.amounts_text(LastingResults.daily(state))
	var lines: Array = [] if lasting == "" else ["Your decisions each cycle: %s" % lasting]
	if not state["results"].is_empty():
		lines.append("Trust in the institutions: %d of 100" % LastingResults.trust(state))
	_lasting_label.visible = not lines.is_empty()
	_lasting_label.text = "\n".join(lines)
	_status_label.visible = totals["total"] > 0
	if short:
		_status_label.text = "WARNING: population at risk of starving -- supply cycle short on resources."
		_status_label.add_theme_color_override("font_color", HudPanelTheme.bad_color(light_theme))
	else:
		_status_label.text = "Supply cycle upkeep fully covered."
		_status_label.add_theme_color_override("font_color", HudPanelTheme.good_color(light_theme))
