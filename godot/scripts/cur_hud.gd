extends CanvasLayer

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")

## Combines the compliance dashboard and the violation log into one overlay.
## The integrator calls set_monitor() once the CURComplianceMonitor it wants
## to watch exists -- this node does no NodePath resolution of its own.

@onready var fsm_display = $FSMDisplay
@onready var violation_log = $ViolationLog

func _ready():
	var save = FactionHomeBase.load_state(LevelContext.current_faction_id)
	fsm_display.hide_capture_risk = save["modifiers"].has(DifficultyTier.BLIND_GOVERNANCE)

func set_monitor(monitor: CURComplianceMonitor):
	fsm_display.set_monitor(monitor)
	violation_log.set_monitor(monitor)
