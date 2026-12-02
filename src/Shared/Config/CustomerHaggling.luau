-- CustomerHaggling.luau
-- Purpose: server tuning for refusal risk per customer type.
-- Owner: Dev 3 (Sean), balance tuning by Ace. Depends on existing customer type IDs.

-- Refusal probability is discount times the factor. These defaults retain the previous 0.8.
return {
	DefaultDeclineFactor = 0.8,
	DeclineFactorByType = { Kid = 0.8, Grandpa = 0.8, Collector = 0.8, Teen = 0.8 },
}
