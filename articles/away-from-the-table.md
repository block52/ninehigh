---
title: "Away From the Table: Tournaments Stop Waiting on Absent Players"
author: Nine High Studios
date: 2026-12-21
tags: [Build Log, Game Engine, Tournaments, Fairness]
---

# Away From the Table: Tournaments Stop Waiting on Absent Players

*A short week with one big engine change: a tournament or Sit & Go player who lets the clock run out is now marked away and played at once, instead of costing the table a full clock on every turn.*

Between **14 December and 20 December 2026** we merged **6 pull requests**, adding **8,908 lines** and removing **8,002**. The client merged four, the Poker Virtual Machine one and the chain one. The client tagged the first release of its headless core package, the Poker Virtual Machine released SDK 1.29.0 and engine v1.0.41, and the chain released v0.1.216.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 4 | 405 | 160 | 565 |
| **PVM** (the Poker Virtual Machine) | 1 | 8,315 | 7,842 | 16,157 |
| **Chain** (the settlement chain) | 1 | 188 | 0 | 188 |
| **Total** | **6** | **8,908** | **8,002** | **16,910** |

Most of those lines are not hand-written. The engine's tournament golden corpus was regenerated, which accounts for 7,636 added lines and 7,826 removed. Without it the week comes to 1,272 lines added and 176 removed, and the engine's own share to 679 and 16.

It was a quiet week by count. One change matters more than the rest, so we start there.

## Away, not sitting out

In a tournament or Sit & Go, a player who walks away stays in the game. Until now every one of their turns cost the whole table a full action clock, hand after hand, until they were blinded off. With several absent players, most of a level can be spent waiting.

The engine now marks a player **away** once the clock is called on them. From then on, whenever the action reaches them, the engine plays the forced default at once: check if it can, otherwise fold; post the blind they owe; muck at showdown if it can, otherwise show. These turns are recorded at the timestamp of the action that triggered them, using the same mechanism the engine already uses to post blinds when a hand starts.

The design choice we cared most about is that away is a **flag, not a status**. An away player is still active: dealt in, posting blinds and antes, blinded off and busted like anyone else. Moving them to sitting out would take them out of the deal, and that is the route by which a heads-up Sit & Go could fail to finish, a problem we have hit before. Keeping them in the deal means a tournament still ends the way it should.

A new **I'm back** action clears the flag. It is only legal while the player is away and is offered in their legal actions. It records a turn that moves no chips, does not advance the betting order and does not move the clock, so coming back cannot reset another player's timer. Any betting action the player sends themselves clears the flag too.

A few edges are handled explicitly:

- **How many timeouts.** A new game option, `awayAfterTimeouts`, sets how many timeouts in a row mark a player away. It is absent on existing tables and means one; zero turns the feature off. Cash tables never use it.
- **Nobody present.** If every player left at a table is away, the engine stops playing for them and the table runs on the clock as it does today. Without that rule every hand would finish inside the action that started it, no time would pass, and the blinds would never rise. Our simulated three-table tournament, played by the clock alone, never finished until this was in.
- **Determinism.** The tests run through the same JSON boundary the chain uses, and two applications of the same input give identical bytes. A state where nobody has timed out serialises exactly as before.

The change also touched the tournament simulator. With away players played at once, the simulated clock only moves while a present player thinks, so present players now take two seconds a turn instead of one millisecond; at one millisecond the blinds never rose and two fixed-strategy bots left heads-up never finished. That is why the golden corpus was regenerated.

**What is not live yet.** The engine and SDK 1.29.0 carry the new fields and the `im-back` action, and engine v1.0.41 was tagged the same day. Because this changes the state the engine produces for the same inputs, it reaches players only through an engine pin and a coordinated chain halt, and the matching chain change and the client's Away badge and I'm back button are still open. The away flag also does not yet travel with a player when a multi-table tournament moves them to another table; they are marked away again at their first timeout there.

## A million shuffles

The indexer's fairness page reported a failing chi-squared of 81.1 for card frequencies on live data. We traced it to the indexer counting some revealed cards twice, about 30% duplicate rows. With the duplicates removed the figure is 59.6, a comfortable pass. The shuffle itself was never at fault, and the fix belongs to the indexer.

While checking, we added permanent, stronger coverage on the chain's VRF shuffle. A fuzz target feeds it arbitrary bytes and checks the deck is always a valid 52-card permutation that replays exactly; it ran 927,227 inputs clean in a 60-second local run. A second test performs **1,000,000 shuffles** from fixed inputs and checks every card position a two-player hand touches. Each position's chi-squared landed between 37.4 and 64.9, against a failure threshold of 86.66, and suit counts over 9 million draws stayed within 1.0 standard deviation. Because the inputs are fixed, the numbers are fixed too, so the test cannot flake. It is test-only; chain v0.1.216 is the automatic release that followed it.

## In the client

- **A publishable core.** The client's headless core, which holds the message bus, bet maths and blind schedules, can now be released as `@block52/poker-ui-core`, so the desktop app can stop carrying its own copies. Its build now loads in plain Node, and CI loads all 78 built modules on every pull request. The first release, core-v0.1.0, failed at the npm upgrade step because the newest npm refuses our pinned Node; a follow-up pins it to npm 11. The tarball is attached to the release; publishing to the npm registry still waits on a one-time setup there.
- **Player profile on GraphQL.** The profile page and session history now read from the indexer's GraphQL API, the second step in moving indexer reads off REST. The figures were checked against the live indexer for a real wallet and match REST exactly.
- **A shorter first visit.** New players no longer have to retype some of their 24 recovery words before continuing. After the words are shown, "I've written them down" saves the wallet and goes straight to adding money.

## Where that leaves it

One engine change carried the week, and it is not on the table yet. Next are the chain pin and halt for the away state, the Away badge and I'm back button in the client, and npm publishing for the core package.
