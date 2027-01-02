extends RefCounted

## Draws the citizens of a crisis council when a protocol triggers, for the
## levels in which somebody else has taken care of it. Drawn by Lot
## (draw_level.gd) is the one where the player runs the draw.

const CITIZENS = 260  # as in the General Assembly level
const WITNESSES = 5

## The five drawn, as places on the list from 0. They go in the public log.
static func for_crisis() -> PackedInt32Array:
	var draw := CitizenDraw.new()
	draw.correct_list(CITIZENS)
	draw.publish_list()
	var envelopes: Array = range(WITNESSES).map(func(_i): return [randi() % CitizenDraw.NUMBERS, randi()])
	for envelope in envelopes:
		draw.bring_sealed(CitizenDraw.seal_of(envelope[0], envelope[1]))
	for i in WITNESSES:
		draw.open(i, envelopes[i][0], envelopes[i][1])
	draw.draw()
	draw.seat()
	SystemLog.log("[Crisis] Drawn by lot from %d citizens: %s. With %d experts and %d auditors, the council can sit." % [
		CITIZENS, names(draw.get_members()), CitizenDraw.COUNCIL_EXPERTS, CitizenDraw.COUNCIL_AUDITORS])
	return draw.get_members()

## "no. 12, 45 and 201"
static func names(members: PackedInt32Array) -> String:
	var numbers := Array(members).map(func(place): return str(place + 1))
	var last: String = numbers.pop_back()
	return "no. %s and %s" % [", ".join(numbers), last]
