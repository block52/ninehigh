---
title: "Playing Blind: A Black Table, Face-Down Cards and Seven Seconds to Act"
author: Nine High Studios
date: 2026-11-15
tags: [Build Log, Reliability, Tournaments, Side Pots]
---

# Playing Blind: A Black Table, Face-Down Cards and Seven Seconds to Act

*Three different bugs had the same effect: a player still had live betting buttons but couldn't see the hand. We fixed all three, and side pots finally reached the felt.*

Between **2 and 8 November 2026** we merged **25 pull requests** across the three Block 52 repositories, adding **24,472 lines** and removing **23,677**. The engine cut **three releases** and the SDK **two**. The chain cut **three**, and every one of them needed a coordinated halt.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 14 | 3,119 | 428 | 3,547 |
| **PVM** (the Poker Virtual Machine) | 8 | 17,572 | 19,599 | 37,171 |
| **Chain** (the settlement chain) | 3 | 3,781 | 3,650 | 7,431 |
| **Total** | **25** | **24,472** | **23,677** | **48,149** |

A note on those numbers: **12,218** of the PVM's added lines and **19,177** of its removed lines are the generated multi-table golden corpus, and most of the removals come from one revert. The chain's turn-sweep golden file changed by 3,460 lines in each direction, and a newly committed lockfile adds another 1,373. Without those generated files, the week added 7,421 lines and removed 1,040.

## Three ways to act without seeing the table

**The black table.** Players on Texas HODL, the white-label build of our client, reported the table going fully black mid-hand on MacBooks while their clicks still registered. That is what happens when the browser's GPU process resets: nothing gets painted, but the page keeps accepting input. We measured the table at about 795 MB of GPU memory at MacBook resolution. Most of it went to an animated background layer sixteen viewports in size, a shimmer, and a full-screen blur. The background is now static, the shimmer is half its old width and the blur is gone, which brings the table down to roughly 480–540 MB. A blind-click guard sits on top of that. When frames stop for more than 300 ms while timers are still running, nothing is being painted, so the table swallows clicks and shows a toast. Against real GPU crashes, it blocked every click from 300 ms into the outage until painting resumed.

**Face-down cards after an hour.** A table socket signed its query credentials once, and the chain refuses a timestamp more than an hour from block time. After that, the relay quietly fell back to the public state with every hole card masked. So an hour into a session, players saw their own cards face down while the betting buttons stayed live. Our hole-card watchdog missed it because it counted cards, and `["X","X"]` is still two cards. The client now re-signs on the same socket at 30 minutes, when a tab returns with a signature that is due, and whenever its own cards arrive masked. We reproduced the bug on a devnet with a shifted clock but haven't confirmed it in the production relay logs yet.

**Seven seconds to act.** Last week's 15-second pre-flop clock ran from the block time of the previous action. A new state only becomes visible 5.5–7 seconds after that, so players were getting about seven seconds. On top of that, the client kept its own copy of the 15 seconds, so a player's own browser folded them while the chain would have waited. We reverted both halves: the engine in v1.0.36, which shipped behind a halt, and the client's countdown in the same week. Every street now uses the table's full timeout again.

## Side pots, end to end

The showdown always split and paid side pots correctly, then threw away the breakdown, so the client could only ever draw one pot. Engine v1.0.35 now reports the main pot followed by each side pot, which seats are eligible for each, and which pot each winner took. Across 10,000 PHH reference hands, the payouts didn't change.

Last week we found the chain silently dropping engine fields its own struct didn't declare. This time the chain added the new fields explicitly when it pinned v1.0.35, and the parity test from that fix guards them. The client now shows Main Pot and Side Pot pills once there is more than one pot, and the winner banner lists each pot separately.

## Tournaments start when they say they will

The client created a scheduled tournament as a sit-and-go with a start time, because the chain refused the `tournament` format. On mainnet, **6 of the 33** scheduled tables that had started dealt before their start time, all with nine of nine seats filled, the earliest by 9 minutes 51 seconds. The chain now accepts `tournament` only with a future start time and always holds a full table until then, and a sit-and-go refuses a start time.

The chain change itself was originally meant to ship with no engine change. A real devnet run proved that wrong: a full tournament still dealt 2 minutes 17 seconds early, because the hold covered players joining but not players sitting in. Engine v1.0.37 fixes that, and the same chain pull request caught a tournament losing its creator's entry fee before it reached mainnet. The client's read side shipped first, then the halt and chain release, then the create forms and SDK 1.24.0.

The engine also now places players who bust on the same hand by start-of-hand stack, following TDA Rule 22 and WSOP Rule 126(b). Until now it went by seat order, which put 2nd and 3rd the wrong way round in a tournament on 7 November, worth **$4.32 and $2.88**. That result is already settled on chain. The fix changes what the chain settles, so it ships with the next engine release, behind a halt.

## Deposits without a database

The NOWPayments bridge is moving to a stateless TypeScript function that keeps no database. The chain serves as the ledger: each bridge transaction carries the payment ID in its calldata, and before paying, the function checks the chain for an earlier credit. A security review found six problems before the cutover, and all are fixed. The most important was that two creditors could each pick a nonce at send time and both get mined. The nonce is now pinned at the first check. The others: the function holds off for five blocks after any hot-wallet send, refuses payments it didn't create, commits its dependency lockfile, keeps the RPC key out of error responses, and treats a missing settled amount as still owed.

## The smaller things

- **`/awards`** puts the Nit, the Station and the Maniac table from our October article live in the explorer, with seven awards and registered NFT avatars. Biggest winner and loser are left out, because the indexer doesn't yet count sit-and-go payouts.
- **Guards.** The last of the hand-written `typeof` checks are now type guards, and CI flags any new ones. One refactor briefly broke the build on main; the live site was unaffected.
- The **time bank clock** moved to the left of the seat number, where an NFT avatar no longer covers it.

Two outside contributors wrote 4 of the client's 14 pull requests, and one of them also wrote one of the engine's 8.

## Where that leaves it

The three ways a player could end up acting on a hand they couldn't see are closed. Tournaments wait for their start time, and side pots show on the table. The same-hand bust fix and the NOWPayments cutover come next, and both go through the gate.
