extends RefCounted

## Shared light/dark text-color pairs for every LevelChrome-hosted HUD
## panel (vci_commons_panel.gd, account_panel.gd, cycle_status_panel.gd,
## console_log_panel.gd). Each of those panels can render either against
## GlassPanelFrame (dark frosted glass, blurring whatever 3D scene is
## behind it) or AevoriaPanel (the opaque white card main_hangar_deck.gd's
## own panel already uses) via its own `light_theme` flag -- see
## level_chrome.gd's matching flag, which is how a level opts every panel
## it hosts into one look or the other.
##
## Centralized here instead of duplicated per panel: every panel needs the
## same header/body/muted/status-band set, and a light pastel tuned to
## read on near-black glass (e.g. Color(0.6, 0.8, 0.95)) is nowhere near
## dark enough to read on white -- that decision should only be made once,
## not drift slightly different across four files.
##
## It also holds what the panels use to keep out of each other's way.

const GlassPanel = preload("res://scripts/glass_panel.gd")

## Panels that others have to keep clear of join these groups, so the ones
## with room to give can measure them (see clear_top()).
const ACCOUNT_GROUP := "hud_account_panel"
const SYSTEM_LOG_GROUP := "hud_system_log"
## Level panels along the top that the cycle readout must not sit on.
const TOP_ROW_GROUP := "hud_top_row"

## Space left between two panels that stack.
const GAP := 12.0
## A list that scrolls is never squeezed shorter than this.
const LIST_MIN_HEIGHT := 100.0

## Sets the height of the list in `panel` so that the panel ends by `bottom`,
## without making the list taller than `most`. The panel has to be anchored to
## the top of the screen.
static func fit_list(panel: Control, scroll: ScrollContainer, bottom: float, most: float) -> void:
	var other = panel.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = clampf(bottom - panel.position.y - other, minf(LIST_MIN_HEIGHT, most), most)
	# A panel keeps its old height when something in it gets shorter. This lets
	# go of it. Setting size would also fix the panel's x where it is now, which
	# on a window being resized is not yet where a right-docked one belongs.
	panel.offset_bottom = panel.offset_top

## Calls `changed` whenever `group`'s panel moves or changes size.
static func watch(node: Node, group: String, changed: Callable) -> void:
	var other := node.get_tree().get_first_node_in_group(group) as Control
	if other:
		other.item_rect_changed.connect(changed)

## The y a panel stacked above `group`'s panel has to end by, or the bottom
## margin of the screen when the level has no such panel.
static func clear_top(node: Node, group: String) -> float:
	var below := node.get_tree().get_first_node_in_group(group) as Control
	if below == null:
		return node.get_viewport().get_visible_rect().size.y - 20.0
	return below.get_global_rect().position.y - GAP

static func panel_variation(light: bool) -> String:
	return "AevoriaPanel" if light else "GlassPanelFrame"

static func button_variation(light: bool) -> String:
	return "AevoriaButton" if light else "GlassButton"

## Adds the frosted-glass background child a GlassPanelFrame panel needs --
## a no-op under light_theme, since AevoriaPanel already paints its own
## opaque stylebox (theme_builder.gd's _build_aevoria_civil()); adding the
## blur child on top of that would just waste a draw call on nothing.
static func add_background(panel: PanelContainer, light: bool, tint: Color, inset: float = 1.0) -> void:
	if light:
		return
	panel.add_child(GlassPanel.make(tint, inset))

static func header_color(light: bool) -> Color:
	return Color("1a1f26") if light else Color(0.85, 0.92, 1.0)

static func body_color(light: bool) -> Color:
	return Color("3a4048") if light else Color(0.75, 0.85, 0.95)

static func muted_color(light: bool) -> Color:
	return Color("70757c") if light else Color(0.5, 0.53, 0.58)

## Status-band colors -- same semantic ladder VCI/supply-chain readouts
## already used (good/info/warn/high-risk/bad), just re-picked dark enough
## to hold contrast on white instead of the original glass-tuned pastels.
static func good_color(light: bool) -> Color:
	return Color("1f8a4c") if light else Color(0.45, 0.85, 0.55)

static func info_color(light: bool) -> Color:
	return Color("2563a8") if light else Color(0.6, 0.8, 0.95)

static func warn_color(light: bool) -> Color:
	return Color("b3690a") if light else Color(0.95, 0.75, 0.35)

static func high_risk_color(light: bool) -> Color:
	return Color("c0491f") if light else Color(0.95, 0.55, 0.3)

static func bad_color(light: bool) -> Color:
	return Color("c0392b") if light else Color(0.95, 0.35, 0.35)

static func badge_color(light: bool) -> Color:
	return Color("8a6d1f") if light else Color(0.95, 0.82, 0.4)

## console_log_panel.gd's terminal-green log lines -- kept green in both
## modes (that's the "reads as a console" cue), just darkened for light.
static func console_color(light: bool) -> Color:
	return Color("1f7a4a") if light else Color(0.55, 0.95, 0.75)
