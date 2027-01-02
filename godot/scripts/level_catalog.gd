extends RefCounted

## The level roster. Started as just two Commonwealth levels (build
## hardware vs. handle governance) and has grown a level per faction beyond
## that -- faction_id is plumbed through FactionHomeBase/LevelContext, so
## each faction's levels are just more catalog entries, not a new system.
## See docs/FACTIONS.md for why the Combine and Flotilla each get a
## structurally different mechanic (Capture Risk vs. Vital Continuity)
## instead of a reskinned copy of the Commonwealth's.

enum Kind { EXTRACTION, GOVERNANCE, PRODUCTION }

const AEVORIA_COMMONWEALTH = "aevoria_commonwealth"

# Not Commonwealth citizens -- see docs/FACTIONS.md. Also the canonical
# ids part_catalog.gd's faction-exclusive hulls gate against.
const OLIGARCH_COMBINE = "oligarch_combine"
const NOMAD_FLOTILLA = "nomad_flotilla"

const FACTION_LABELS = {
	AEVORIA_COMMONWEALTH: "Commonwealth",
	OLIGARCH_COMBINE: "Oligarch Combine",
	NOMAD_FLOTILLA: "Nomad Flotilla",
}

## Single source of truth for display names -- level_select.gd's faction
## switcher and assembly_bay.gd's shared-scene log lines both read off
## this instead of keeping their own copies in sync by hand.
static func faction_label(faction_id: String) -> String:
	return FACTION_LABELS.get(faction_id, faction_id)

## Each faction's own name for its hardware/production hub, used both as
## main_hangar_deck's card title in build_levels() and as
## main_hangar_deck.gd's own header -- see docs/FACTIONS.md for why these
## aren't just "Hangar Deck" with a faction label stapled on: the
## Commonwealth's is a station bay, the Combine's a corporate floor, the
## Flotilla's a shared deck with no ownership implied.
const HANGAR_DECK_LABELS = {
	AEVORIA_COMMONWEALTH: "Main Hangar Deck",
	OLIGARCH_COMBINE: "Combine Production Floor",
	NOMAD_FLOTILLA: "Flotilla Common Deck",
}

static func hangar_deck_label(faction_id: String) -> String:
	return HANGAR_DECK_LABELS.get(faction_id, "Hangar Deck")

## The Assembly Bay entry differs per faction only in which faction-
## exclusive hull it calls out (part_catalog.gd) -- the scene itself
## (assembly_bay.gd) already faction-filters its own part list, so this is
## flavor text and level-id/reward tracking, not a different scene per
## faction. Ids match what shipped before the Hangar Deck consolidation
## (extraction_prospector_run predates it) so nobody's completed-levels
## history resets for the Commonwealth.
const ASSEMBLY_LEVEL_BY_FACTION = {
	AEVORIA_COMMONWEALTH: {
		"id": "extraction_prospector_run",
		"title": "Assembly Bay",
		"objective": "Assemble a mining ship -- attach a drill arm and a thruster to the hull -- then save it.",
		"scene_path": "res://scenes/AssemblyBay.tscn",
	},
	OLIGARCH_COMBINE: {
		"id": "oligarch_fabrication_yard",
		"title": "Assembly Bay",
		"objective": "Assemble a mining ship -- attach a drill arm and a thruster to the Tube Rocket Hull, the Combine's own faction-exclusive hull -- then save it.",
		"scene_path": "res://scenes/AssemblyBay.tscn",
	},
	NOMAD_FLOTILLA: {
		"id": "nomad_refit_deck",
		"title": "Assembly Bay",
		"objective": "Assemble a mining ship -- attach a drill arm and a thruster to the Drift Hull, the Flotilla's own faction-exclusive hull -- then save it.",
		"scene_path": "res://scenes/AssemblyBay.tscn",
	},
}

## The production bays are already faction-agnostic (greenhouse_bay.gd/
## refinery_bay.gd/electrolysis_bay.gd/repair_bay.gd all spend/bank through
## LevelContext.current_faction_id, never a hardcoded faction) -- one set of
## ids shared by every faction. FactionHomeBase already namespaces
## completed_levels/resources by faction_id, so the same level id
## completed by two different factions doesn't collide.
const PRODUCTION_LEVELS = [
	{
		"id": "production_greenhouse_bay",
		"title": "Greenhouse Bay",
		"objective": "Grow crops under LEDs with banked H2O, and harvest them to bank Food.",
		"scene_path": "res://scenes/GreenhouseBay.tscn",
	},
	{
		"id": "production_refinery_bay",
		"title": "Refinery Bay",
		"objective": "Smelt banked PGM into Gold, Platinum, and Steel.",
		"scene_path": "res://scenes/RefineryBay.tscn",
	},
	{
		"id": "production_electrolysis_bay",
		"title": "Electrolysis Bay",
		"objective": "Split banked H2O into Potable Water and O2.",
		"scene_path": "res://scenes/ElectrolysisBay.tscn",
	},
	{
		"id": "production_repair_bay",
		"title": "Repair Bay",
		"objective": "Spend Steel to repair ships that failed when spare parts ran short.",
		"scene_path": "res://scenes/RepairBay.tscn",
	},
]

## What main_hangar_deck.gd shows as sub-options for the given faction --
## Assembly Bay first (that's the one with a faction-specific flavor),
## then the shared production bays.
static func hangar_levels(faction_id: String) -> Array:
	var levels: Array = [ASSEMBLY_LEVEL_BY_FACTION.get(faction_id, ASSEMBLY_LEVEL_BY_FACTION[AEVORIA_COMMONWEALTH])]
	levels.append_array(PRODUCTION_LEVELS)
	return levels

## A level's title on its card in build_levels().
static func level_title(level_id: String) -> String:
	for level in build_levels():
		if level["id"] == level_id:
			return level["title"]
	return level_id

static func build_levels() -> Array:
	return [
		{
			"id": "main_hangar_deck",
			"kind": Kind.PRODUCTION,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": HANGAR_DECK_LABELS[AEVORIA_COMMONWEALTH],
			"objective": "Head inside the station: build ships in the Assembly Bay, grow Food, process metals, or split water for O2 -- everything the Commonwealth's hardware side does lives behind this one door now.",
			"scene_path": "res://scenes/MainHangarDeck.tscn",
		},
		{
			"id": "oligarch_hangar_deck",
			"kind": Kind.PRODUCTION,
			"faction_id": OLIGARCH_COMBINE,
			"title": HANGAR_DECK_LABELS[OLIGARCH_COMBINE],
			"objective": "Head inside Combine holdings: build ships, grow Food, process metals, or split water for O2 -- the Combine's own hardware side, same floor plan as the Commonwealth's.",
			"scene_path": "res://scenes/MainHangarDeck.tscn",
		},
		{
			"id": "nomad_hangar_deck",
			"kind": Kind.PRODUCTION,
			"faction_id": NOMAD_FLOTILLA,
			"title": HANGAR_DECK_LABELS[NOMAD_FLOTILLA],
			"objective": "Head into whichever hull is serving as the Flotilla's common deck this leg: build ships, grow Food, process metals, or split water for O2.",
			"scene_path": "res://scenes/MainHangarDeck.tscn",
		},
		{
			"id": "governance_day_one",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Day One",
			"objective": "A world war has left every government in disarray, and the Code was written before it. You have 15 days to keep six places going and win two thirds of everybody's votes for it, and then you have to give the power back.",
			"scene_path": "res://scenes/FoundingLevel.tscn",
		},
		{
			"id": "governance_first_violation",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "First Violation",
			"objective": "Walk a mining charter through the Code of Universal Regulations and see what happens when it breaks its debris limit.",
			"scene_path": "res://scenes/GovernanceLevel.tscn",
		},
		{
			"id": "governance_reef_advocate",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "The Reef's Advocate",
			"objective": "Appoint an advocate for a reef habitat that can't speak for itself before a mining expansion determination can proceed -- CUR-E §1.6.",
			"scene_path": "res://scenes/AdvocateLevel.tscn",
		},
		{
			"id": "governance_standing_review",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "The Standing Review",
			"objective": "Watch what happens when a routine restriction review is never filed -- CUR-H.7 §7.12(c)(3)/(d), the built-in test no guard could catch.",
			"scene_path": "res://scenes/ObligationLevel.tscn",
		},
		{
			"id": "governance_graceful_decommissioning",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Graceful Decommissioning",
			"objective": "Retire a Tier 3 silicon-based mind by the book: notice, its right to contest, an independent review, and its memory passed on. The off switch is there from day 0 -- CUR-S.4 decides when it works.",
			"scene_path": "res://scenes/DecommissionLevel.tscn",
		},
		{
			"id": "governance_price_of_a_vote",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "The Price of a Vote",
			"objective": "The Combine is paying Treasury Assembly seats to vote its way. Read the record, find the bought seats, and get through four decisions with none of them for sale.",
			"scene_path": "res://scenes/TreasuryVoteLevel.tscn",
		},
		{
			"id": "governance_forty_eight_hours",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Forty-Eight Hours",
			"objective": "Twelve miners are trapped and a crisis council has 48 hours to reach them. Get everyone out with the three actions it's allowed, then give the power back.",
			"scene_path": "res://scenes/CrisisLevel.tscn",
		},
		{
			"id": "governance_seventy_two_hours",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Seventy-Two Hours",
			"objective": "The water recycler is down and the tank won't last. Ration what people can live without, never what they can't, and keep life support running until it's fixed.",
			"scene_path": "res://scenes/ShortageLevel.tscn",
		},
		{
			"id": "governance_twenty_four_hours",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Twenty-Four Hours",
			"objective": "False reports say the water is poisoned, and citizens have stopped drinking it. Win them back in a day with facts, open data and one alert. You can't take a post down, and one of the reports is true.",
			"scene_path": "res://scenes/MisinformationLevel.tscn",
		},
		{
			"id": "governance_drawn_by_lot",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Drawn by Lot",
			"objective": "The oxygen plant has stopped, and the council for it has to be drawn by lot within 12 hours. Somebody wants to pick its members. Run a draw that nobody can steer and everybody can check.",
			"scene_path": "res://scenes/DrawLevel.tscn",
		},
		{
			"id": "governance_fourteen_days",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Fourteen Days",
			"objective": "Take the tunnel repair to the General Assembly. Hear the citizens out, write a text most of them can back, and win the vote in one session, with one vote each and no shortcuts.",
			"scene_path": "res://scenes/GeneralAssemblyLevel.tscn",
		},
		{
			"id": "governance_fine_print",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "The Fine Print",
			"objective": "The platform is losing money and the Combine offers a loan that looks kind. Read the annex, hold the vote, and close the year owing nobody.",
			"scene_path": "res://scenes/FinePrintLevel.tscn",
		},
		{
			"id": "governance_only_housekeeping",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Only Housekeeping",
			"objective": "Seven changes to your constitution arrive at once, filed as housekeeping. You have ten days to find out which ones aren't and take them to the Court.",
			"scene_path": "res://scenes/HousekeepingLevel.tscn",
		},
		{
			"id": "governance_until_its_over",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Until It's Over",
			"objective": "The Combine attacks from every side, and somebody in office is helping it. Keep the stations running, find out who it is, and get them a public hearing before the Assembly votes on emergency powers.",
			"scene_path": "res://scenes/SiegeLevel.tscn",
		},
		{
			"id": "governance_quiet_years",
			"kind": Kind.GOVERNANCE,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "The Quiet Years",
			"objective": "The siege is long over and nothing is wrong, which is when people stop looking. Run the Anti-Capture Compliance Office for 48 years, and see that the Commonwealth still works at the end of them.",
			"scene_path": "res://scenes/QuietYearsLevel.tscn",
		},
		{
			"id": "oligarch_boardroom_capture",
			"kind": Kind.GOVERNANCE,
			"faction_id": OLIGARCH_COMBINE,
			"title": "Boardroom Capture",
			"objective": "Run the Combine's quarter: three decisions, each with a clean option and a corrupt one. The same Capture Risk Index the Commonwealth is scored on scores the Combine too -- it just tolerates a much higher number before anything happens.",
			"scene_path": "res://scenes/OligarchBoardroom.tscn",
		},
		{
			"id": "oligarch_good_standing",
			"kind": Kind.GOVERNANCE,
			"faction_id": OLIGARCH_COMBINE,
			"title": "In Good Standing",
			"objective": "The owners want a full vault in two years, and the license to sell in the Commons is the one thing they don't own. See how far the Combine can go before it loses it, or find out what pays better.",
			"scene_path": "res://scenes/StandingLevel.tscn",
		},
		{
			"id": "nomad_long_drift",
			"kind": Kind.GOVERNANCE,
			"faction_id": NOMAD_FLOTILLA,
			"title": "The Long Drift",
			"objective": "Run three legs of a supply route with no charter and no home base: a safe choice and a risky one each leg, spending the Flotilla's own Vital Continuity Index instead of anyone else's trust.",
			"scene_path": "res://scenes/TheLongDrift.tscn",
		},
		{
			"id": "nomad_who_would_come",
			"kind": Kind.GOVERNANCE,
			"faction_id": NOMAD_FLOTILLA,
			"title": "Who Would Come",
			"objective": "Bring five old ships to the winter port, eight legs away. Nobody protects the Flotilla and nobody comes when it calls, except the ones who remember that it came for them.",
			"scene_path": "res://scenes/FavorsLevel.tscn",
		},
		{
			"id": "prospecting_run",
			"kind": Kind.EXTRACTION,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Prospecting Run",
			"objective": "Scan the deep-space situation table for asteroids (PGM) and comets (H2O), inspect the ones worth a closer look, and direct your ship to mine them.",
			"scene_path": "res://scenes/SituationTable.tscn",
		},
		{
			"id": "swarm_rotation",
			"kind": Kind.EXTRACTION,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Swarm Rotation",
			"objective": "Run three AI miner swarms through a twelve-shift tour. Decide who mines and who rests each shift, and bring in the quota without a mining failure.",
			"scene_path": "res://scenes/SwarmRotation.tscn",
		},
		{
			"id": "crossed_signals",
			"kind": Kind.EXTRACTION,
			"faction_id": AEVORIA_COMMONWEALTH,
			"title": "Crossed Signals",
			"objective": "Somebody is lying to your miner swarms. Give them a rule for what to do when their voices disagree, bring in the quota without an accident, and find what makes the voices lie.",
			"scene_path": "res://scenes/CrossedSignals.tscn",
		},
		{
			"id": "oligarch_prospecting_run",
			"kind": Kind.EXTRACTION,
			"faction_id": OLIGARCH_COMBINE,
			"title": "Prospecting Run",
			"objective": "Scan the deep-space situation table for asteroids (PGM) and comets (H2O), inspect the ones worth a closer look, and direct your ship to mine them.",
			"scene_path": "res://scenes/SituationTable.tscn",
		},
		{
			"id": "nomad_prospecting_run",
			"kind": Kind.EXTRACTION,
			"faction_id": NOMAD_FLOTILLA,
			"title": "Prospecting Run",
			"objective": "Scan the deep-space situation table for asteroids (PGM) and comets (H2O), inspect the ones worth a closer look, and direct your ship to mine them.",
			"scene_path": "res://scenes/SituationTable.tscn",
		},
	]
