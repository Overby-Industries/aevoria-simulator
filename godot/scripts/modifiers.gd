extends RefCounted

## The seven difficulty modifiers of docs/difficulty-architecture.md, which the
## New Game window offers on top of a tier. A game keeps the ones it was started
## with in its save. docs/DIFFICULTY_TIERS.md says what each of them changes.
##
## Resource Scarcity and Legacy Systems only change the start
## (difficulty_tier.gd), and First Contact has a file of its own
## (first_contact.gd). The others are asked about where they matter, and the
## numbers are there.

const RESOURCE_SCARCITY = "resource_scarcity"
const LEGACY_SYSTEMS = "legacy_systems"
const BLIND_GOVERNANCE = "blind_governance"
const HOSTILE_START = "hostile_start"
const INTERNAL_DISSENT = "internal_dissent"
const ACCELERATED_THREATS = "accelerated_threats"
const FIRST_CONTACT = "first_contact"

const ALL = {
	RESOURCE_SCARCITY: {"name": "Resource Scarcity", "effect": "Half of those supplies"},
	LEGACY_SYSTEMS: {"name": "Legacy Systems", "effect": "Half of those ships start broken"},
	BLIND_GOVERNANCE: {"name": "Blind Governance", "effect": "Capture Risk isn't shown"},
	HOSTILE_START: {"name": "Hostile Start", "effect": "The other factions work against you until trust reaches 65"},
	INTERNAL_DISSENT: {"name": "Internal Dissent", "effect": "Some of your own citizens side with the Combine"},
	ACCELERATED_THREATS: {"name": "Accelerated Threats", "effect": "Threats come sooner or twice as often"},
	FIRST_CONTACT: {"name": "First Contact", "effect": "Somebody from beyond Earth turns up, and nobody knows when"},
}

## Whether a save's game was started with this modifier.
static func on(state: Dictionary, modifier: String) -> bool:
	return state["modifiers"].has(modifier)
