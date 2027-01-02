extends Node

## The game's front door: pick a level (hardware build vs governance/CUR
## walkthrough) or see faction standing. Login
## (account_panel.gd / AccountHud) is declared as a sibling node in
## LevelSelect.tscn so it's available from the hub too. Docked top-left;
## the resource/status readout is a separate small panel docked top-right,
## the account panel (with Exit Game) docks bottom-right, and the system
## log (console_log_panel.gd) docks bottom-left.

const LevelCatalog = preload("res://scripts/level_catalog.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const GlassPanel = preload("res://scripts/glass_panel.gd")
const FoundersMonument = preload("res://scripts/founders_monument.gd")
const HeroBackdrop = preload("res://scripts/hero_backdrop.gd")
const ConsoleLogPanel = preload("res://scripts/console_log_panel.gd")
const VCICommonsPanel = preload("res://scripts/vci_commons_panel.gd")
const CycleStatusPanel = preload("res://scripts/cycle_status_panel.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")
const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FirstContact = preload("res://scripts/first_contact.gd")
const FirstContactWindow = preload("res://scripts/first_contact_window.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const Modifiers = preload("res://scripts/modifiers.gd")
const TierPicker = preload("res://scripts/tier_picker.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")

## The roster's height and the monument's top when the window has room.
const ROSTER_HEIGHT := 500.0
const MONUMENT_Y := 630.0

const FACTION_IDS = [
	LevelCatalog.AEVORIA_COMMONWEALTH,
	LevelCatalog.OLIGARCH_COMBINE,
	LevelCatalog.NOMAD_FLOTILLA,
]

var _faction_id = LevelCatalog.AEVORIA_COMMONWEALTH
var _founders_monument: CanvasLayer
var _roster_panel: PanelContainer
var _roster_scroll: ScrollContainer

func _ready() -> void:
	if LevelContext.faction_override != "":
		_faction_id = LevelContext.faction_override
	# Level Select is the game's front door and doesn't route through
	# LevelChrome (see class comment above), so it needs its own catch-up
	# of the real-time cycle clock -- otherwise a player who only ever
	# looks at this screen and Situation View's own scenes would never see
	# the very first catch-up happen before entering a level.
	SolarSystemState.log_due_cycles(SolarSystemState.process_due_cycles(_faction_id))
	add_child(HeroBackdrop.new())
	add_child(ConsoleLogPanel.new())
	SystemLog.log("Level Select loaded.")
	_build_ui()
	# Docked permanently in embedded_mode -- no more auto-popup-on-load with
	# a Close button to click through every visit (see founders_monument.gd).
	_founders_monument = FoundersMonument.new()
	_founders_monument.embedded_mode = true
	add_child(_founders_monument)
	_build_situation_view_button()
	get_viewport().size_changed.connect(_fit_left_column)
	_founders_monument.panel().minimum_size_changed.connect(_fit_left_column)
	HudPanelTheme.watch(self, HudPanelTheme.SYSTEM_LOG_GROUP, _fit_left_column)
	# Nothing in the column has its height until it is laid out.
	_fit_left_column.call_deferred()
	if FirstContact.due(FactionHomeBase.load_state(_faction_id)) != -1:
		var contact = FirstContactWindow.new()
		contact.faction_id = _faction_id
		# The screen behind it shows what the last answer changed.
		contact.closed.connect(func(): get_tree().reload_current_scene())
		add_child(contact)

## The left column is the roster, then the monument, then the system log. The
## log is docked to the bottom, so on a short screen the monument moves up and
## the roster, which scrolls, ends sooner.
func _fit_left_column() -> void:
	var monument = _founders_monument.panel()
	# Moving a panel keeps the height it has, which before its wrapped text has
	# a width is far too tall.
	monument.reset_size()
	monument.position.y = minf(MONUMENT_Y, HudPanelTheme.clear_top(self, HudPanelTheme.SYSTEM_LOG_GROUP) - monument.size.y)
	HudPanelTheme.fit_list(_roster_panel, _roster_scroll, monument.position.y - HudPanelTheme.GAP, ROSTER_HEIGHT)

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = "GlassPanelFrame"
	panel.custom_minimum_size = Vector2(420, 0)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(20, 20)
	canvas.add_child(panel)
	_roster_panel = panel

	var panel_bg = GlassPanel.make(Color(0.05, 0.08, 0.15, 0.35), 1.0)
	panel.add_child(panel_bg)

	# The level roster no longer fits a fixed-height window now that
	# there are five cards -- same off-screen-content bug that hit
	# AssemblyBay earlier, same fix: cap the panel height and scroll.
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, ROSTER_HEIGHT)
	_roster_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	panel.add_child(scroll)

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	scroll.add_child(outer)

	var header = Label.new()
	header.text = "%s — LEVEL SELECT" % LevelCatalog.faction_label(_faction_id).to_upper()
	outer.add_child(header)

	outer.add_child(_build_faction_row())

	var state = FactionHomeBase.load_state(_faction_id)
	if _faction_id == LevelCatalog.AEVORIA_COMMONWEALTH:
		outer.add_child(_build_tier_row(state["tier"], state["modifiers"]))

	outer.add_child(HSeparator.new())

	# Each faction only ever sees its own levels -- the Commonwealth
	# shouldn't see Boardroom Capture any more than the Combine should
	# see The Reef's Advocate. See docs/FACTIONS.md for why the three
	# rosters are genuinely different playthroughs, not one shared list.
	for level in LevelCatalog.build_levels():
		if level["faction_id"] != _faction_id:
			continue
		outer.add_child(_build_level_card(level, state))

	add_child(VCICommonsPanel.new(_faction_id))
	add_child(CycleStatusPanel.new(_faction_id))

## A standalone panel, separate from the level-roster card list, docked
## near the bottom-center of the screen -- roughly below where
## HeroBackdrop's fixed camera frames the torus station (hero_backdrop.gd
## never moves its camera, so a hand-placed screen position is stable
## here the same way SUN_POSITION is hand-placed there). This is the
## user's requested "click here for solar system table" entry point;
## there's no raycast/Area3D picking anywhere in this codebase to make
## the torus mesh itself clickable, so a button is the consistent choice.
func _build_situation_view_button() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = "GlassPanelFrame"
	panel.custom_minimum_size = Vector2(380, 0)
	# Must be in the tree, with its content already built, before
	# set_anchors_and_offsets_preset() -- otherwise PRESET_MODE_MINSIZE
	# computes the offset against a stale/zero size instead of the panel's
	# real height, which is what put this panel's bottom margin at ~160px
	# instead of the 20px every other docked panel uses (see
	# vci_commons_panel.gd's matching fix/comment).
	canvas.add_child(panel)

	var panel_bg = GlassPanel.make(Color(0.05, 0.08, 0.15, 0.35), 1.0)
	panel.add_child(panel_bg)

	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	panel.add_child(inner)

	var label = Label.new()
	label.text = "Click here for the Solar System Table -- expand and view sectors"
	label.add_theme_font_size_override("font_size", 11)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(360, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(label)

	var button = Button.new()
	button.text = "Solar System Table"
	button.theme_type_variation = "GlassButton"
	button.pressed.connect(func():
		LevelContext.start_level("situation_view", _faction_id)
		get_tree().change_scene_to_file("res://scenes/SituationView.tscn")
	)
	inner.add_child(button)

	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.LayoutPresetMode.PRESET_MODE_MINSIZE, 20)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

## Row of buttons for switching which faction the player is browsing/
## playing as -- a real gameplay feature in every build, not just debug
## ones, since it's what makes the level roster below actually faction-
## specific (see _build_ui()'s filter). Rebuilds the whole scene on
## change (simplest way to propagate the new faction into every already-
## built panel/card) rather than trying to patch every affected label in
## place.
func _build_faction_row() -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var label = Label.new()
	label.text = "FACTION:"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	row.add_child(label)

	for faction_id_option in FACTION_IDS:
		var button = Button.new()
		button.text = LevelCatalog.faction_label(faction_id_option)
		button.theme_type_variation = "GlassButton"
		button.add_theme_font_size_override("font_size", 10)
		button.disabled = faction_id_option == _faction_id
		button.tooltip_text = "You're already viewing the %s roster." % LevelCatalog.faction_label(faction_id_option) if button.disabled else ""
		var faction_id = faction_id_option
		button.pressed.connect(func():
			LevelContext.faction_override = faction_id
			SystemLog.log("Switched faction to %s." % LevelCatalog.faction_label(faction_id))
			get_tree().reload_current_scene()
		)
		row.add_child(button)

	return row

## Which difficulty tier this game started at, and the way to start another.
func _build_tier_row(tier: int, modifiers: Array) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var label = Label.new()
	label.text = DifficultyTier.title(tier).to_upper()
	if not modifiers.is_empty():
		label.text += "  +%d" % modifiers.size()
		label.tooltip_text = "\n".join(modifiers.map(func(modifier): return Modifiers.ALL[modifier]["name"]))
		label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	row.add_child(label)

	var button = Button.new()
	button.text = "New Game"
	button.theme_type_variation = "GlassButton"
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(_open_tier_picker.bind(tier))
	row.add_child(button)
	return row

func _open_tier_picker(tier: int) -> void:
	var picker = TierPicker.new()
	picker.tier = tier
	picker.replaces_save = FactionHomeBase.has_save(_faction_id)
	picker.picked.connect(func(new_tier, modifiers):
		DifficultyTier.start_new_game(_faction_id, new_tier, modifiers)
		get_tree().reload_current_scene())
	add_child(picker)

func _build_level_card(level: Dictionary, state: Dictionary) -> PanelContainer:
	var card = PanelContainer.new()
	card.theme_type_variation = "GlassPanelFrame"
	var card_bg = GlassPanel.make(Color(0.05, 0.08, 0.15, 0.3), 1.0)
	card.add_child(card_bg)

	var inner = VBoxContainer.new()
	card.add_child(inner)

	var complete = state["completed_levels"].has(level["id"])
	var title = Label.new()
	var is_goal = _faction_id == LevelCatalog.AEVORIA_COMMONWEALTH and level["id"] == DifficultyTier.goal(state["tier"])
	title.text = "%s%s%s" % [level["title"], "  [TIER %d GOAL]" % state["tier"] if is_goal else "", "  [DONE]" if complete else ""]
	inner.add_child(title)

	var objective = Label.new()
	objective.text = level["objective"]
	objective.add_theme_font_size_override("font_size", 11)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.custom_minimum_size = Vector2(380, 0)
	inner.add_child(objective)

	var lasting = _lasting_text(state, level["id"])
	if lasting != "":
		var lasts = Label.new()
		lasts.text = lasting
		lasts.add_theme_font_size_override("font_size", 11)
		lasts.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
		lasts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lasts.custom_minimum_size = Vector2(380, 0)
		inner.add_child(lasts)

	var launch_button = Button.new()
	launch_button.text = "Launch"
	launch_button.theme_type_variation = "GlassButton"
	var level_id = level["id"]
	# _build_ui() already filters cards to level["faction_id"] == _faction_id,
	# so this is never a mismatch -- using _faction_id directly (rather than
	# level["faction_id"]) keeps the faction switcher the single source of
	# truth for who's playing.
	var faction_id = _faction_id
	var scene_path = level["scene_path"]
	launch_button.pressed.connect(func():
		LevelContext.start_level(level_id, faction_id)
		get_tree().change_scene_to_file(scene_path)
	)
	inner.add_child(launch_button)

	return card

## What other levels change in this one, and what this one left behind the last
## time it was finished. Says that it can where it hasn't yet, which goes for
## levels finished in an older save too.
func _lasting_text(state: Dictionary, level_id: String) -> String:
	var lines = LastingResults.links_text(state, level_id)
	if LastingResults.is_recorded(state, level_id):
		lines.append_array(LastingResults.of_level(state, level_id).map(func(result):
			var effect = LastingResults.effect_text(result)
			return result["text"] + ("" if effect == "" else " (%s)" % effect)))
	elif LastingResults.can_last(level_id):
		lines.append("What you decide here lasts.")
	return "\n".join(lines)
