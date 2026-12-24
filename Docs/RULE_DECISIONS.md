# Rule Decisions & Edge-Case Specification — Thulla Master

This document resolves all gameplay ambiguities and edge cases deterministically in the pure Dart `game_engine` module.

## 1. Core Deck & Dealing
- **Standard Deck**: 52 cards (4 suits: Spades, Hearts, Diamonds, Clubs; ranks `2..10, J, Q, K, A` where Ace is highest = 14, 2 is lowest = 2). Every card has a unique `cardId` (e.g., `d0_AS`, `d1_AS` in double-deck mode).
- **Double-Deck Mode** (optional, 6–7 players): 104 cards (`deckIndex` 0 and 1).
  - **Double-Deck Opening Rule**: The player holding `d0_AS` (the first Ace of Spades in dealing order) leads Trick 1 with `d0_AS`. If both Aces of Spades are dealt to the same player, `d0_AS` is still the mandatory opening card.
  - **Duplicate Rank Tie-Break**: When two identical rank+suit cards are played in the same trick in double-deck mode, the **later-played** card strictly outranks the earlier-played card.

## 2. Opening Trick (Trick 1)
- **Default (`firstTurnPickup = false`)**:
  - Holder of `d0_AS` must play `d0_AS`.
  - Subsequent active players clockwise must follow Spades if they hold any Spade; otherwise they may play any card without triggering Thulla.
  - Every active player plays exactly 1 card.
  - All played cards go to the discard pile.
  - The opening leader (`d0_AS` holder) leads Trick 2. (In the extreme 2-player or edge case where they somehow have 0 cards, leadership passes clockwise to the next active player.)
- **Hardcore Variant (`firstTurnPickup = true`)**:
  - An off-suit card on Trick 1 immediately triggers standard Thulla pickup resolution (highest Spade played so far picks up all trick cards and leads next).

## 3. Standard Clean Trick & Thulla Interruption
- **Following Suit**: A player MUST play a card of `ledSuit` if they hold at least one card of `ledSuit`. Both client UI and host engine enforce this.
- **Clean Trick**: If all trick participants follow `ledSuit`, all cards move to `discardPile`. Winner = highest card of `ledSuit` (with later-played tie-break in double-deck).
- **Thulla (Off-Suit Play)**:
  - Immediately halts the trick; remaining seats do NOT play.
  - Pickup candidate = highest `ledSuit` card played so far by an **eligible (still-active)** player (see Section 4 for empty-hand protection and Section 5 for 1v1 override).
  - Pickup player receives ALL cards in `currentTrick` (including the off-suit Thulla card) and leads the next trick.

## 4. Endgame & Elimination (Tricks Starting with ≥ 3 Active Players)
Participant list is snapshotted at the start of each trick (`trickParticipants`) so mid-trick eliminations never mutate who is expected to play in the current trick.
- **Final card is NOT highest**: Player becomes `safe` immediately upon emptying their hand, receives next finishing rank (`1st`, `2nd`, ...), and trick continues normally.
- **Final card IS highest in a clean trick**:
  - Default (`emptyHandPowerPickup = false`): Player becomes `safe`. Next leader = next-highest `ledSuit` card holder who is still active. If all `ledSuit` holders in the trick became safe, leadership passes clockwise from the winning seat to the next active player.
  - Variant (`emptyHandPowerPickup = true`): Player does NOT become safe; they draw 1 random card from `discardPile` and lead next. **Empty Discard Pile Fallback**: If `discardPile` is empty, draw 1 random card from the next active player clockwise with cards; if none exist, player becomes safe.
- **Final card IS highest when another player gives a Thulla**:
  - Default: The empty-hand player remains `safe` (already out of cards before the Thulla). Pickup falls to the next-highest active `ledSuit` card holder.
  - **Empty Pickup Candidate Fallback**: If NO active `ledSuit` card holder remains (e.g., all prior `ledSuit` players emptied their hands on this trick), the Thulla giver themselves picks up the trick (if they still have cards); otherwise the next active player clockwise from the Thulla giver picks up.
- **Empty-hand player receives leadership**: Leadership passes clockwise to the next active player.
- **3-to-2 Transition**: If a trick starts with 3 active players and 1 becomes safe mid-trick, the current trick finishes under the ≥3-player rules; the **next** trick begins under 1v1 Showdown rules.

## 5. Final Two Players — 1v1 Showdown (Tricks Starting with Exactly 2 Active Players)
- **Winning on Power Restriction**:
  - If a player empties their hand and wins a clean trick, they CANNOT win on power:
    - Clean trick cards move to `discardPile`.
    - Under default (`finalTwoDrawSource = opponentHand`): they draw 1 random card from the opponent's remaining hand (using host PRNG) and lead the next trick.
    - Under variant (`finalTwoDrawSource = discardPile`): they draw 1 random card from `discardPile` (if empty, falls back to opponent's hand) and lead the next trick.
    - **Simultaneous Empty Hands**: If BOTH players played their final card in the same clean 1v1 trick, the player who **ducked** (played the lower card of `ledSuit`) wins and becomes safe, while the player who won on power draws 1 random card from `discardPile` (if available) or is declared the Bhabhi directly (since they had the winning-on-power restriction and opponent ducked cleanly).
- **Valid 1v1 Victory — Ducking**:
  - Opponent leads, follower plays their final card of `ledSuit` with lower rank -> follower becomes safe and wins immediately; opponent is Bhabhi.
- **Valid 1v1 Victory — Forcing a Thulla**:
  - Leader plays their final card -> follower has no `ledSuit` and plays off-suit -> **1v1 override**: follower (the Thulla giver) collects ALL cards in the trick, leader becomes safe and wins immediately, follower is Bhabhi!
- **Reverse Case — Follower Gives Thulla with Final Card**:
  - Leader plays a card (and still has cards) -> follower plays their **final** card off-suit -> normal Thulla resolution applies: leader (highest `ledSuit` card) picks up all cards in the trick, follower becomes safe and wins immediately, leader is Bhabhi!
  - If leader ALSO played their final card AND follower plays their final card off-suit -> 1v1 forced-Thulla override applies: follower collects the trick and becomes Bhabhi; leader wins!

## 6. Turn Timer & Auto-Play
- Default: `unlimited` (0s). Optional: 15s, 30s, 60s.
- Deterministic legal auto-play on timeout:
  - Opening trick leader: plays `d0_AS`.
  - Following suit: plays the **lowest legal card** of `ledSuit`.
  - Leading or off-suit (no `ledSuit`): plays the **highest card** in hand (off-suit Thulla) or **lowest card** when leading (deterministic by rank then suit order).
