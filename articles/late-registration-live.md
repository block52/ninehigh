---
title: "Late Registration Reaches the Chain"
author: Nine High Studios
date: 2026-11-30
tags: [Build Log, Tournaments, Chain, Architecture]
---

# Late Registration Reaches the Chain

*Multi-table tournaments now take entries after the first hand, end to end across chain, SDK and client, and the web app's game logic moved into a headless package the desktop app can share.*

Between **23 and 29 November 2026** we merged **7 pull requests** across the three Block 52 repositories, adding **2,617 lines** and removing **828**. The chain cut **one release**, behind a coordinated halt, and the SDK **one**. The engine cut none.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 4 | 1,898 | 619 | 2,517 |
| **PVM** (the Poker Virtual Machine) | 2 | 203 | 20 | 223 |
| **Chain** (the settlement chain) | 1 | 516 | 189 | 705 |
| **Total** | **7** | **2,617** | **828** | **3,445** |

A smaller week by count, and generated files barely figure: six lines added and four removed in `yarn.lock` and `go.sum`, so the totals without them are 2,611 added and 824 removed. Most of the UI's lines come from one refactor that moved 76 modules with `git mv`, covered below.

## Late registration, end to end

Last week the engine and SDK half of late registration merged, and we wrote that the chain did not yet accept the setting or a registration once a tournament was running. This week four of the seven pull requests closed that gap, one per layer.

**The chain.** `MsgCreateTournament` gains `late_registration_levels` (field 11, 0 means off), which passes straight to the engine's tournament options, and the engine validates it. The real change is in `RegisterTournament`. On a running tournament it first dry-runs the engine's late entry, so a refused registration takes no money. It then takes the buy-in exactly as before: the net to escrow, the protocol cut to validators, the entry fee to the creator. Finally it runs the entry as a tournament host input, so whatever seats the entrant applies in the same transaction as the registration. That is a transfer into a table at its boundary, or a new table plus the transfer when every table is full. If neither applies, the entrant waits and the next hand-ended event seats them.

The shuffle seed for a late seating gets its own `late` purpose in the header-hash derivation, with the player in its inputs, and the `tournament_registered` event now carries a `late` attribute. Unregistering stays pre-start only, because the engine refuses it once a tournament is running.

The chain's new tests cover the option being stored and off by default, a late entry paying the standard split and growing the pool by one net buy-in, an entrant waiting mid-hand and being seated at a boundary, a third table opening when the first two are full, refusals after the cut-off level or for a second entry (none of which take money), and a run to a winner with two late entrants in which every entrant is placed once and each is paid exactly its payout from escrow.

The same pull request carries the engine pin from v1.0.38 to v1.0.39 and drops the missed-blind fields that last week's revert left orphaned. The pin and the new state transition are both consensus-breaking, so one coordinated halt was armed before the merge and covered the two. The chain released **v0.1.212** the same afternoon.

**The SDK.** SDK 1.26.0 had the late-registration helpers but no way to put the level into a create message. **SDK 1.27.0** adds `lateRegistrationLevels` to `MsgCreateTournament` and to `CreateTournamentParams`, where it is optional, omitted means off, and anything else must be a positive whole number. A new test checks that it is off by default, survives an encode and decode, and that zero and fractions are refused.

**A three-node rehearsal.** Before the halt, we added late registrants to the bot smoke run for multi-table tournaments and ran it against a three-validator devnet on the chain branch's head. Thirty bots: 27 registered before the start, filling three tables of nine, and three were held back. Once the tournament was running they registered three seconds apart. Each `tournament_registered` event carried `late=true`, and each grew the prize pool by exactly one net buy-in, from 24.3 to 25.2 to 26.1 to 27.0 USDC. With every table full, the first late entry opened a fourth table and was seated at once, and the other two joined it.

The run finished with 30 places, payouts equal to the 27 USDC pool, 545 actions and 0 failures. All three nodes ended at height 450 with the same app hash and no consensus errors in their logs. That is a devnet result; we have not yet watched a late registration in a real tournament on mainnet.

**The client.** The web app first moved to SDK 1.27.0, which let a 79-line local copy of the tournament types become re-exports from the SDK. Then the join flow: a running tournament whose late window is open shows **Late register** on its lobby card, with "Late registration open until level N" and the cut-off time, then "Late reg closed". The window is read through the SDK's helpers, so the client shows what the engine decides. The register dialog says a late entrant is seated at the next hand boundary and cannot unregister, and the card and tournament page show "Waiting for a seat" until a table is assigned. The engine also closes the window while the final table forms. The lobby can't see that, so a registration that races it gets the chain's own error.

## A headless core for the client

The largest UI change has no visible effect. The web app's pure game logic now lives in a workspace package, `@block52/poker-ui-core`, with no React, CSS or browser state in it, so the desktop app can share it rather than keep a copy. That is 76 modules and 63 tests: the formatting, chip, pot, raise, blind, tournament and hand-evaluation utilities, the constants and types, and the message bus that orders and paces table updates. They moved with `git mv`, so their history came with them.

The bus had to be untangled to move. It used to read local storage and the reduced-motion setting itself. Now the app passes both in, and without them the bus assumes no local player and no reduced motion. A purity test fails the build if React, router or wallet libraries, app imports, browser storage or `import.meta` enter the package, and the guard check that blocks hand-written null checks now covers it too. All 203 test suites and 2,878 tests passed on the merge commit. Publishing the package and moving the desktop app onto it are still to do.

## Player profiles

A player's session history now names each session's game, such as "Sit & Go · Texas Hold'em", and a menu filters the history by game. The menu is built from the indexer's per-game session counts, so it doesn't depend on which page is loaded. That needs an indexer change that wasn't deployed when this merged; until it is, rows show the game id as before and the menu stays hidden.

A session with no leave block yet shows an **Open** badge, and its cash-out stays a dash rather than $0.00. Each playing-style figure gets an explanation that opens on hover, or on tap on a phone, reworded to match how the indexer actually computes it: the showdown rate is showdowns over all hands dealt, not over hands that saw the flop. With no hands to count, a tile shows a dash instead of 0.00%. The Players list and profiles also refresh in the background when the tab comes back, and a slow refresh can no longer overwrite a newer page or filter.

## Where that leaves it

Late registration is built, tested and released at every layer, and the next step is a real late entry in a running tournament. The headless core needs publishing before the desktop app can use it, and the gasless deposit work from last week is still waiting on its first real deposit.
