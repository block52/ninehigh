---
title: "Two Forks: A Replayed Deposit, a Missed Halt, and the Gate That Came Out of It"
author: Nine High Studios
date: 2026-11-04
tags: [Build Log, Consensus, Security, Releases]
---

# Two Forks: A Replayed Deposit, a Missed Halt, and the Gate That Came Out of It

*The chain stopped twice, for about eleven and a half hours in all. The first fork was someone else's doing and the second was ours, and the rule that should have prevented ours now lives in the release pipeline instead of the runbook.*

Between **26 October and 1 November 2026** we merged **55 pull requests** across the three Block 52 repositories, adding **30,256 lines** and removing **11,265**. The engine cut **six releases**, the SDK **five** and the chain **thirteen**. The main chain forked on Monday, when one account replayed a single deposit through a flaw in our bridge, and again on Saturday, when we merged a consensus change without a coordinated halt.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 29 | 6,201 | 742 | 6,943 |
| **PVM** (the Poker Virtual Machine) | 13 | 19,005 | 9,159 | 28,164 |
| **Chain** (the settlement chain) | 13 | 5,050 | 1,364 | 6,414 |
| **Total** | **55** | **30,256** | **11,265** | **41,521** |

The honest footnote: **16,192** of the PVM's added lines and **8,753** of its removed lines are the generated multi-table golden corpus. Nearly all of that is one pull request, the 15-second pre-flop clock, which we reverted on 4 November, after the week closed. On the chain, the turn-timeout sweep and its revert cancel out, 695 lines each way. Leave out both and the week added 13,369 lines and removed 1,817.

## Fork one: a deposit paid 58 times

`MsgMint` credited an Ethereum deposit after looking it up on Ethereum. Nothing we ship sent it, because real deposits are credited by the deposit sync, but any account could. It had two flaws. Its duplicate check compared the transaction hash as raw text while Ethereum ignores case, so the same hash with different capitals passed both the lookup and the check. And it made that lookup live during block execution, so each validator's result depended on what its own provider returned at that moment.

Early on Monday 26 October, Brisbane time, one account used this on a real deposit of 0.41 USDC. Over 87 minutes it sent seven transactions: four single mints, then 3, then 50, then 200. The first six, 57 replays, succeeded on every validator and became agreed history. The seventh needed 200 lookups in one block. One validator's provider returned a rate-limit error on the 33rd, which failed the transaction there, while two others completed all 200. The four validators split two and two on the app hash, and at 06:17 the chain stopped.

It stayed down for **7 hours 25 minutes**. `MsgMint` is now refused before any state read or Ethereum call. Every node rolled back one block, so block 753,144 re-executed with the 200-mint transaction rejected everywhere. The 57 earlier replays could not be rolled back without erasing everyone else's play from those hours, so a one-time rule at block 753,145 burned **23.38 USDC** from that account, leaving its real 0.41. That balance had no USDC behind it in the bridge contract, and a withdrawal would have been paid from other players' deposits. The account had sent nothing but those mints, with no withdrawals, transfers or hands played, and no other player's balance changed.

An audit on 30 October of every place the chain calls Ethereum found one more public message with the same design, `MsgProcessDeposit`. It had never been sent on the main chain, and it is now refused too. The deposit sync still reads Ethereum during block execution, at a height pinned in state so every validator asks the same question. Taking that out of consensus is still open.

## Fork two: our merge

The turn-timeout sweep fixes a real gap. A stalled table needed somebody to call the clock, so a table with nobody left at it never moved and a sit-and-go's prize pool could stay locked. Multi-table tournaments have to finish with no client connected at all. So validators now apply the engine's timeout to any table ten seconds past its deadline, up to 16 tables per block, oldest first.

That changes what a validator computes, so it has to ship through a coordinated halt, and its own pull request said so. We merged it at 11:17 Brisbane time on Saturday 31 October without one. The auto-deploy rolled out one validator at a time: one ran the new binary from block 831,029, another from 831,039, and two were still on the old code. The likely mechanism is the sweep's one-time index. Each validator wrote it at a different height, and the chain's state tree hashes in the height each value was written, so the app hashes split even where the contents matched. The chain stalled at block 831,040 at 11:23. A plain revert, and one-block rollbacks on the two nodes that had run the new code, brought it back at 15:29, just over **four hours** later.

We had written this mistake down before. On 14 October an engine release merged four and a half minutes before its halt was armed, and nothing forked only because no hand-affecting transaction landed in the gap. We added a line to the runbook: confirm every host has stopped before anyone clicks merge. A line in a runbook only works if someone reads it at the moment it matters.

## The gate

So the rule moved into the pipeline, as two checks:

- **On the pull request.** Anything touching the paths that can alter block execution needs exactly one of two labels, `halt-required` or `no-halt-needed`.
- **Before the deploy.** A consensus-breaking release deploys only when every validator has the same halt height armed and its process stopped. Otherwise the GitHub release still publishes, nothing deploys, and the job fails with the command to re-run after arming. Recovery deploys onto a stalled chain have an explicit override.

Run against real tag ranges with `ssh` and `gh` stubbed, the gate blocked the release that forked us. It merged at 16:18 that afternoon. We armed the halt at 16:47, merged the sweep again at 17:00 on engine v1.0.34, and the gate passed and deployed it. It has passed two more releases since the week closed, each behind its own halt.

The second merge carries tests the first did not: a no-client golden that takes 16 sit-and-gos and 3 cash tables through 1,718 blocks where nobody acts, with every sit-and-go finishing and every entrant placed, and a fuzz target that ran 305,974 swept timeouts with no violations. Engine v1.0.34 fixes what they needed fixed: after hand 1, a hand's first small blind was never on the clock, so one absent player could stall the table.

## What else the chain was losing

The chain stores engine state by decoding it into its own struct and encoding it again, so any field the struct didn't declare was dropped on every action. When a player who had folded topped up mid-hand, the USDC went to escrow and the queued chips were dropped: four top-ups by two players on the main chain, **1.20 USDC**. The fix adds the fields and a test that fails if the chain's copy lacks any field of the engine's state, which caught two more within two days. It stops new losses; returning those funds to the two players is a separate step.

A contributor also found that the websocket relay, which runs inside the validator process, could panic the whole node if a browser closed its tab at the wrong moment. That is fixed.

## Six engine releases, five halts

Engine v1.0.29 went out during Monday's recovery, and v1.0.30 to v1.0.34 went through five coordinated halts. The rules they changed:

- **The price to call a short big blind is the full big blind.** A big blind all-in for 50 of a 100 blind used to set the call at 50, so the table limped in at half price.
- **A big blind all-in on the ante alone can win its ante back.** It used to be left out of every pot, so aces could lose a whole stack to kings heads-up.
- **A player who sits out owes the blinds they missed**, at cash tables: a dead small blind and a live big blind on return. A player back before any blind has passed them now plays on at no cost.
- **Every hand that reaches a showdown is tabled**, including one that busts, as TDA Rule 16 requires. All-in losers' cards had been staying face down on the main chain.
- **A queued sit-out can't start a one-player hand**, which used to leave a heads-up table stuck.
- **Doubling blinds round** once the big blind reaches 1,000, so level 7 of a 10/20 sit-and-go is 650/1,300 instead of 640/1,280.

## The time bank, and the clock we took back

Each player now carries a bank from hand to hand: 45 seconds on the first use, 30 on the second, then 5, refilling 5 seconds each time the button reaches them. Tapping the alarm clock on your own pill no longer eats your time: your clock runs to zero, then a fresh countdown runs on the bank.

The week's largest pull request set the pre-flop clock to 15 seconds. It merged on 1 November, went out as v1.0.35 on 2 November and came back out as v1.0.36 on 4 November, because players reported about seven seconds to act. The clock runs from the block time of the previous action, and a new state only becomes visible 5.5 to 7 seconds after that. Most of the 15 seconds was gone before the player saw the turn.

## The client

- **All-in run-outs.** With the next hand queued behind a run-out, the client's backpressure valve clamped every beat to half a second, so the bigger the moment, the faster it played. Tournament run-outs now have protected holds, about 11.8 seconds for a pre-flop all-in, and the auto-deal waits for them. Cash hands keep their speed.
- **The bet slider** moves in 1¢ steps from the legal minimum, and far right is exactly all-in. It used to step in big blinds, which could leave all-in out of reach.
- **Reconnects.** A phone switching between wifi and cellular could leave the table offline on a working socket, hiding the player's turn until a refresh.
- **Seats.** The dealer button sits beside the button seat's bet, and stacks can show in big blinds, with separate switches for cash and tournaments.

Twelve of the client's 29 pull requests came from two contributors, and one of them also wrote three of the engine's 13.

The lesson of the gate turned up here at smaller stakes. Coding agents kept opening client pull requests with hand-written null and length checks, despite a rule against them in the repository's instructions. A CI job now fails any pull request that adds one.

## Where that leaves it

The message that let one deposit be paid 58 times is gone, and so is the other of its kind. A consensus change can no longer reach a running validator set just by being merged. Validators now time out tables with nobody at them, which multi-table tournaments need before they can run on the chain. Registration and the tournament host are next, and they go through the gate like everything else.

---

*9 High Studios builds Block 52 — a provably fair, real-money poker platform where every hand is shuffled by verifiable randomness and settled on a public blockchain. Want to build a poker platform? [Get in touch.](https://ninehighstudios.com/contact.html)*
