# Rule Verification Report — Thulla Master

Every gameplay rule from Section 8 of the specification is implemented in the pure Dart module `lib/game_engine/` (zero Flutter dependencies) and verified by automated unit and 600-match property-based simulation tests:

| Rule Area | Implemented | Verified by Test |
|---|:---:|:---:|
| Standard 52-card deck & unique card IDs | Yes | Yes |
| Optional 104-card Double Deck (6–7 players) + later-played tie-break | Yes | Yes |
| Exact clockwise dealing for 2–7 players | Yes | Yes |
| Mandatory Ace of Spades (`d0_AS`) opening lead | Yes | Yes |
| Opening trick off-suit protection (default) & Hardcore Pickup variant | Yes | Yes |
| Strict follow-suit validation (client UI + host engine) | Yes | Yes |
| Immediate Thulla interruption & full trick pickup | Yes | Yes |
| Empty-hand safety, second-highest leadership & pickup | Yes | Yes |
| 3-to-2 player transition into 1v1 Showdown | Yes | Yes |
| 1v1 Winning on Power restriction (opponent hand / discard pile draw) | Yes | Yes |
| 1v1 Ducking victory | Yes | Yes |
| 1v1 Forced Thulla victory + Reverse follower final-card Thulla | Yes | Yes |
| 1v1 Simultaneous empty hands fallback | Yes | Yes |
| Empty-Hand Power Pickup house rule & empty discard fallback | Yes | Yes |
| Turn Timer (0/15/30/60s) & deterministic legal auto-play | Yes | Yes |
| 600 randomized full-match invariant simulations (2–7 players) | Yes | Yes |
