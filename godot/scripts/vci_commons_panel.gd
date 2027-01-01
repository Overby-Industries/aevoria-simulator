extends CanvasLayer

## Top-right dock: Vital Continuity Index + Commons (raw banked resources
## + the Critical Supply Chain meter), for whichever faction_id is passed
## in. Extracted from level_select.gd so every level can show the same
## live standing Level Select does -- previously only Level Select had
## this panel at all, so switching into a level meant losing sight of VCI/
## resources entirely. See level_chrome.gd, which bundles this with the
## account and system-log panels for any level that isn't Level Select
## itself (Level Select already has its own AccountHud/ConsoleLogPanel
## wired in LevelSelect.tscn/_ready(), so it uses this panel directly
## rather than going through LevelChrome).

const VCITracker = preload("res://scripts/vci_tracker.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")

## Set before add_child() -- see level_chrome.gd's matching flag.
var light_theme: bool = false

## The VCI list's height when there is room.
const VCI_HEIGHT := 340.0

var _faction_id: String
var _column: VBoxContainer
var _vci_scroll: ScrollContainer

func _init(faction_id: String) -> void:
	_faction_id = faction_id

func _ready() -> void:
	add_to_group(FactionHomeBase.COMMONS_PANEL_GROUP)
	var column = VBoxContainer.new()
	_column = column
	column.custom_minimum_size = Vector2(360, 0)
	column.add_theme_constant_override("separation", 12)
	add_child(column)

	refresh()

	# PRESET_MODE_MINSIZE's offset math reads get_combined_minimum_size(),
	# which for a Container reflects its CHILDREN's minimum sizes -- calling
	# this before column had any children (the original order here) meant
	# it read essentially zero width, anchoring the whole panel into a
	# sliver a couple pixels wide at the right edge with all its text
	# rendering off past the window boundary (confirmed via pixel-sampling
	# a screenshot: no left border was found anywhere near where a 360px-
	# wide panel should have one). Building all content first, then
	# applying the preset, is what makes MINSIZE mode compute a real size.
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.LayoutPresetMode.PRESET_MODE_MINSIZE, 20)
	# The preset alone leaves grow_horizontal at its default (END, i.e.
	# grows further right) -- for a right-docked column that grows the
	# minimum-size rect off the edge of the screen instead of leftward
	# from the anchor. Force it explicitly.
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	column.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	HudPanelTheme.watch(self, HudPanelTheme.ACCOUNT_GROUP, _fit)
	# Neither panel has its height until it is laid out.
	_fit.call_deferred()

## Keeps the column above the account panel. The VCI list scrolls already, so
## it is what gives up height; every Commons row stays on screen.
func _fit() -> void:
	HudPanelTheme.fit_list(_column, _vci_scroll, HudPanelTheme.clear_top(self, HudPanelTheme.ACCOUNT_GROUP), VCI_HEIGHT)

## Shows the faction's save as it is now. FactionHomeBase.save_state() calls
## this after every save, so buying, refining or growing shows here at once.
func refresh() -> void:
	show_state(FactionHomeBase.load_state(_faction_id))

func show_state(state: Dictionary) -> void:
	var scrolled = _vci_scroll.scroll_vertical if _vci_scroll else 0
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_build_vci_panel(_column, state)
	_build_commons_panel(_column, state)
	if scrolled > 0:
		# The new list has no height to scroll until it is laid out.
		_vci_scroll.get_v_scroll_bar().changed.connect(func(): _vci_scroll.scroll_vertical = scrolled, CONNECT_ONE_SHOT)

func _build_vci_panel(column: VBoxContainer, state: Dictionary) -> void:
	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = HudPanelTheme.panel_variation(light_theme)
	column.add_child(panel)

	HudPanelTheme.add_background(panel, light_theme, Color(0.05, 0.08, 0.15, 0.35), 1.0)

	# The full VCI breakdown (4 categories x several sub-measures each) is
	# taller than the window in a lot of cases -- same off-screen-content
	# lesson as the level list and AssemblyBay before it: cap the panel
	# height and scroll instead of letting it run off-screen.
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, VCI_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	panel.add_child(scroll)
	_vci_scroll = scroll

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	scroll.add_child(outer)

	var header = Label.new()
	header.text = "VITAL CONTINUITY INDEX"
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", HudPanelTheme.header_color(light_theme))
	outer.add_child(header)

	var vci = VCITracker.assess(state)
	var overall_label = Label.new()
	overall_label.text = "%.0f / 100 -- %s" % [vci["score"], vci["band_name"]]
	overall_label.add_theme_font_size_override("font_size", 22)
	overall_label.add_theme_color_override("font_color", _band_color(vci["band"]))
	outer.add_child(overall_label)

	outer.add_child(HSeparator.new())

	for category_label in vci["categories"].keys():
		var category = vci["categories"][category_label]
		var cat_label = Label.new()
		cat_label.text = "%s -- %.0f" % [category_label, category["score"]]
		cat_label.add_theme_font_size_override("font_size", 12)
		cat_label.add_theme_color_override("font_color", HudPanelTheme.header_color(light_theme))
		cat_label.custom_minimum_size = Vector2(330, 0)
		cat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		outer.add_child(cat_label)

		for measure in category["sub_measures"]:
			var m_label = Label.new()
			var suffix = "" if measure["tracked"] else "  (baseline -- not yet tracked)"
			m_label.text = "   - %s: %.0f%s" % [measure["label"], measure["score"], suffix]
			m_label.add_theme_font_size_override("font_size", 10)
			var tracked_color = HudPanelTheme.body_color(light_theme) if measure["tracked"] else HudPanelTheme.muted_color(light_theme)
			m_label.add_theme_color_override("font_color", tracked_color)
			# autowrap alone does nothing without an explicit width to wrap
			# within -- a Label's minimum size is otherwise however wide its
			# unwrapped text is, which pushed this panel past the window
			# edge before this was added (same fix _build_level_card's
			# objective label already needed).
			m_label.custom_minimum_size = Vector2(330, 0)
			m_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			outer.add_child(m_label)

func _build_commons_panel(column: VBoxContainer, state: Dictionary) -> void:
	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = HudPanelTheme.panel_variation(light_theme)
	column.add_child(panel)

	HudPanelTheme.add_background(panel, light_theme, Color(0.05, 0.08, 0.15, 0.35), 1.0)

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	panel.add_child(outer)

	var resources_header = Label.new()
	resources_header.text = "COMMONS (raw banked resources)"
	resources_header.add_theme_font_size_override("font_size", 12)
	resources_header.add_theme_color_override("font_color", HudPanelTheme.header_color(light_theme))
	outer.add_child(resources_header)

	# One bullet per resource, not one big comma-joined/wrapped paragraph --
	# far easier to scan at a glance. Resources vci_tracker.gd already has
	# a TARGETS entry for (the ones actually consumed somewhere -- Food/
	# Potable Water/O2/Steel/etc.) double as a color-changing health meter,
	# same band colors _supply_health_color() already uses for the
	# Critical Supply Chain section below, so the whole panel reads with
	# one consistent color language. Resources with no target yet (Nickel,
	# Regolith, UHPC Concrete, Shield Plating) stay a neutral color rather
	# than implying a health reading that doesn't exist.
	#
	# Used to be height-capped with a ScrollContainer here since one bullet
	# per line ran this panel into the Account panel docked below it -- the
	# user wants every bulleted resource visible without scrolling, and
	# account_panel.gd no longer carries the tall Skins/Badges content that
	# caused the overlap, so there's room to let this grow to its full
	# height uncapped now.
	var resources_vbox = VBoxContainer.new()
	resources_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(resources_vbox)

	var resources = state["resources"]
	var keys = resources.keys()
	keys.sort()
	for key in keys:
		var row = Label.new()
		var amount = float(resources[key])
		row.text = "•  %s: %s" % [key, FactionHomeBase.amount_text(amount)]
		row.add_theme_font_size_override("font_size", 11)
		row.custom_minimum_size = Vector2(330, 0)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if VCITracker.TARGETS.has(key):
			var pct = clamp(amount / float(VCITracker.TARGETS[key]) * 100.0, 0.0, 100.0)
			row.add_theme_color_override("font_color", _supply_health_color(pct))
		else:
			row.add_theme_color_override("font_color", HudPanelTheme.body_color(light_theme))
		resources_vbox.add_child(row)
	if resources.is_empty():
		var empty_label = Label.new()
		empty_label.text = "(nothing banked yet)"
		empty_label.add_theme_font_size_override("font_size", 11)
		empty_label.add_theme_color_override("font_color", HudPanelTheme.body_color(light_theme))
		resources_vbox.add_child(empty_label)

	outer.add_child(HSeparator.new())

	# Health meter for the two raw feedstocks everything else in the
	# commons is refined from (see vci_tracker.gd's critical_supply_health()
	# note on why H2O and PGM specifically) -- same color language as VCI's
	# bands above, so a glance at either panel reads the same way, but this
	# isn't an actual VCI sub-measure: it's a display-only early-warning
	# meter on the two inputs, not the downstream products VCI scores.
	var supply_header = Label.new()
	supply_header.text = "CRITICAL SUPPLY CHAIN"
	supply_header.add_theme_font_size_override("font_size", 12)
	supply_header.add_theme_color_override("font_color", HudPanelTheme.header_color(light_theme))
	outer.add_child(supply_header)

	for entry in VCITracker.critical_supply_health(state["resources"]):
		var row = Label.new()
		row.text = "%s: %.0f / %.0f -- %s" % [
			entry["resource"], entry["banked"], entry["target"], _supply_band_name(entry["pct"])]
		row.add_theme_font_size_override("font_size", 11)
		row.add_theme_color_override("font_color", _supply_health_color(entry["pct"]))
		row.custom_minimum_size = Vector2(330, 0)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		outer.add_child(row)

## Mirrors VitalContinuityBand's own thresholds (cur_capture_index.h:
## 0-19 Critical, 20-39 High Risk, 40-59 Elevated, 60-79 Observation,
## 80-100 Stable) and _band_color()'s colors for them, without spinning up
## a CURComplianceMonitor for what's ultimately just a percentage-of-target
## display convention.
func _supply_band_name(pct: float) -> String:
	if pct >= 80.0:
		return "Stable"
	elif pct >= 60.0:
		return "Observation"
	elif pct >= 40.0:
		return "Elevated"
	elif pct >= 20.0:
		return "High Risk"
	else:
		return "Critical"

func _supply_health_color(pct: float) -> Color:
	if pct >= 80.0:
		return HudPanelTheme.good_color(light_theme)
	elif pct >= 60.0:
		return HudPanelTheme.info_color(light_theme)
	elif pct >= 40.0:
		return HudPanelTheme.warn_color(light_theme)
	elif pct >= 20.0:
		return HudPanelTheme.high_risk_color(light_theme)
	else:
		return HudPanelTheme.bad_color(light_theme)

func _band_color(band: int) -> Color:
	match band:
		CURComplianceMonitor.VCB_STABLE:
			return HudPanelTheme.good_color(light_theme)
		CURComplianceMonitor.VCB_OBSERVATION:
			return HudPanelTheme.info_color(light_theme)
		CURComplianceMonitor.VCB_ELEVATED:
			return HudPanelTheme.warn_color(light_theme)
		CURComplianceMonitor.VCB_HIGH_RISK:
			return HudPanelTheme.high_risk_color(light_theme)
		_:
			return HudPanelTheme.bad_color(light_theme)

