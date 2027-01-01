extends RefCounted

## DirectDemocracyOS: every voter gets one equal vote on a proposal.

var runner

func _votes(assembly: DirectDemocracyOS, index: int) -> Array:
	var proposal: Dictionary = assembly.get_active_proposals()[index]
	return [proposal["upvotes"], proposal["downvotes"]]

func test_one_vote_each() -> void:
	var assembly := DirectDemocracyOS.new()
	assembly.submit_proposal("Habitat", "Build one", "author")
	assembly.submit_proposal("Depot", "Build one", "author")
	runner.check(assembly.vote_on_proposal("Habitat", "a", true), "a's first vote")
	runner.check(assembly.vote_on_proposal("Habitat", "b", false), "b's first vote")
	runner.check(not assembly.vote_on_proposal("Habitat", "a", true), "a can't vote twice")
	runner.check(not assembly.vote_on_proposal("Habitat", "b", true), "b can't vote both ways")
	runner.check_equal(_votes(assembly, 0), [1, 1], "votes counted")
	runner.check(assembly.vote_on_proposal("Depot", "a", true), "a still has a vote on another proposal")
	runner.check(not assembly.vote_on_proposal("Depot", "", true), "a vote needs a voter")
	runner.check(not assembly.vote_on_proposal("Nothing", "a", true), "no such proposal")
	assembly.free()

## A hundred presses from one person used to pass a proposal.
func test_one_person_cannot_pass_a_proposal() -> void:
	var assembly := DirectDemocracyOS.new()
	assembly.submit_proposal("Habitat", "Build one", "author")
	for i in 100:
		assembly.vote_on_proposal("Habitat", "a", true)
	assembly.check_and_pass_proposals()
	runner.check_equal(assembly.get_archived_proposals().size(), 0, "one person's presses")
	for i in 99:
		assembly.vote_on_proposal("Habitat", "voter-%d" % i, true)
	assembly.check_and_pass_proposals()
	runner.check_equal(assembly.get_archived_proposals().size(), 1, "a hundred people's votes")
	assembly.free()
