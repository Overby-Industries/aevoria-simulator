extends RefCounted

## The First Contact modifier (modifiers.gd): a voice from beyond Earth turns up
## after a while, nobody knows when, and asks three times whether the Code really
## goes for everybody. CUR-N.1 covers "beings known only by what they
## communicate", and this is one. Every supply cycle and every finished level is
## a step closer (advance()), and Level Select opens the question when it's due
## (first_contact_window.gd).
##
## The save keeps {"wait": steps left, "answered": questions, "refused": answers
## the Court turned down} under "first_contact", and {} without the modifier.
## The last answer leaves lasting results behind, under this id:
const ID = "first_contact"

## Steps until the first question, and until each later one.
const FIRST_WAIT = [2, 6]
const NEXT_WAIT = [1, 3]

const LastingResults = preload("res://scripts/lasting_results.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

## Only one answer to each is allowed by the Code. The others are turned down
## and can't be given again, and the public record keeps them.
const QUESTIONS = [
	{
		"text": "A survey ship called into an empty stretch of space, and something answered. It sent the ship's own number back, plus one. There's nothing there to see. Nobody can say what the voice is made of, or if it's made of anything.\n\nWhat does the Commonwealth do first?",
		"answers": [
			{"text": "Find out what it is, and then decide",
				"says": "The Court says no. Nothing waits because it's unclear what kind of being somebody is. Until that's settled, it has every protection that might apply (CUR-N.1 §1.3)."},
			{"text": "Protect it, starting now", "right": true,
				"says": "So the ship stays where it is and touches nothing. First contact counts from the first moment, and nobody has to be recognized before they're protected (CUR-N.1 §1.7). The voice counts one further."},
			{"text": "Treat it as a threat until we know better",
				"says": "The Court says no. Nobody is presumed hostile because of what they are, and nobody is presumed kind either (CUR-N.1 §1.4)."},
		],
	},
	{
		"text": "The voice knows a few hundred of our words now, and some members are afraid of it. A company says its instruments could look into its mind from here and settle what it really wants. It would never notice.\n\nWhat do you tell them?",
		"answers": [
			{"text": "Look, but only this once",
				"says": "The Court says no. Entering a mind without consent is a violation, whoever does it. Curiosity, security and fear are no exceptions (CUR-N.1 §1.4)."},
			{"text": "Have it list everything it could do to us",
				"says": "The Court says no. Nobody has to declare an ability that they haven't used against anyone (CUR-N.1 §1.5)."},
			{"text": "Ask it, and hear it out", "right": true,
				"says": "So somebody asks. It tells you what it is, as far as it knows. That counts as evidence, and not as proof (CUR-N.1 §1.3). Then it asks what we are, and that takes much longer."},
		],
	},
	{
		"text": "The voice is getting weaker. It doesn't eat, drink or breathe, and it has no word for what's missing. It isn't on any supply list, because nobody ever thought of somebody like it.\n\nWhat do you do?",
		"answers": [
			{"text": "Find out what it needs, and send that", "right": true,
				"says": "It needs a steady signal, and one of your relays can send it, for a little PGM each cycle. What somebody needs to live isn't withheld. Where nobody knows what that is, finding out is part of the duty (CUR-N.1 §1.4). It has a name for itself, and the register uses it from today."},
			{"text": "Help it once it has joined",
				"says": "The Court says no. What somebody needs to live isn't withheld from them, whoever they are and whatever they're made of (CUR-N.1 §1.4)."},
			{"text": "Help it in return for what it knows",
				"says": "The Court says no. You can ask what it knows, but staying alive can't be the price of the answer (CUR-N.1 §1.4)."},
		],
	},
]

## What a new game starts with.
static func at_start(modifiers: Array) -> Dictionary:
	if not modifiers.has(Modifiers.FIRST_CONTACT):
		return {}
	return {"wait": randi_range(FIRST_WAIT[0], FIRST_WAIT[1]), "answered": 0, "refused": 0}

## The number of the question that waits for an answer, or -1.
static func due(state: Dictionary) -> int:
	var contact: Dictionary = state[ID]
	if contact.is_empty() or is_over(state) or int(contact["wait"]) > 0:
		return -1
	return int(contact["answered"])

static func is_over(state: Dictionary) -> bool:
	return int(state[ID].get("answered", 0)) >= QUESTIONS.size()

## A supply cycle or a finished level has passed. A question that's due waits.
static func advance(state: Dictionary) -> void:
	var contact: Dictionary = state[ID]
	if not contact.is_empty() and not is_over(state):
		contact["wait"] = maxi(0, int(contact["wait"]) - 1)

## Answers the question that's due and returns what comes of it. Whether that
## settled the question is in due().
static func answer(state: Dictionary, choice: int) -> String:
	var contact: Dictionary = state[ID]
	var chosen: Dictionary = QUESTIONS[due(state)]["answers"][choice]
	if not chosen.get("right", false):
		contact["refused"] = int(contact["refused"]) + 1
		return chosen["says"]
	contact["answered"] = int(contact["answered"]) + 1
	contact["wait"] = randi_range(NEXT_WAIT[0], NEXT_WAIT[1])
	if is_over(state):
		LastingResults.record(state, ID, ["signal", "welcomed" if int(contact["refused"]) == 0 else "doubted"])
	return chosen["says"]
