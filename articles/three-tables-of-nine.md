---
title: "Three Tables of Nine: Multi-Table Tournaments Ship in One Halt"
author: Nine High Studios
date: 2026-11-16
tags: [Build Log, Tournaments, Multi-Table, Provably Fair]
---

# Three Tables of Nine: Multi-Table Tournaments Ship in One Halt

*Registration, escrow, the tournament host, table breaks by random draw and a client that can play it all landed together, behind one coordinated halt.*

Between **9 and 15 November 2026** we merged **27 pull requests** across the three Block 52 repositories, adding **33,985 lines** and removing **8,042**. The engine cut **one release** and the SDK **one**. The chain cut **one**, and it needed a coordinated halt.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 22 | 10,351 | 1,029 | 11,380 |
| **PVM** (the Poker Virtual Machine) | 4 | 17,594 | 5,367 | 22,961 |
| **Chain** (the settlement chain) | 1 | 6,040 | 1,646 | 7,686 |
| **Total** | **27** | **33,985** | **8,042** | **42,027** |

A note on those numbers: **3,998** of the PVM's added lines and **3,540** of its removed lines are the regenerated multi-table golden corpus. The chain's turn-sweep golden file and `go.sum` account for another 883 added and 1,156 removed. Without those generated files, the week added 29,100 lines and removed 3,342. Even that figure flatters us: the SDK's regenerated protobuf types appear in two PVM pull requests, because the SDK work was stacked on the engine's integration branch, and the chain's own `.pb.go` files are generated too.

## Tournaments on the chain, in one halt

Multi-table tournaments have been arriving in pieces for weeks: registration and escrow, the tournament host, a seed taken from the block header. This week the chain's integration branch merged them in one pull request and pinned engine v1.0.38. Because the change is consensus-breaking, it went out the way the gate requires: the coordinated halt was armed first, then the merge, then pokerchain v0.1.209. Engine v1.0.38, the chain release and SDK 1.25.0 were all cut on the morning of 14 November.

The same branch fixed gasless transactions. The SDK's default ante chain was overwriting ours, so our gasless decorator never ran. The chain now skips the default ante handler, and the tournament messages are gasless.

The test that mattered was end to end: three validators, 27 bots, three tables of nine. The tournament ran to a winner, the payouts equalled the prize pool, **163 of 163** transactions succeeded at the default gas limit, and the nodes agreed on the app hash. The engine side has its own version of that run. A 3×9 test plays a tournament to a winner through two table breaks and replays it byte for byte, and a fuzzer plays seeded random legal moves and checks the invariants every block. In the bot smoke run, payouts came to 24,300,000, exactly the pool, with no failed actions.

Engine v1.0.38 also carries last week's promised fix: players who bust on the same hand are now placed by their start-of-hand stack, following TDA and WSOP rules. That one changes what the chain settles, which is why it waited for this halt.

All of this was tested on local testnets. The release is live, but we haven't yet run a real multi-table tournament on mainnet.

## Breaking a table by random draw

When the field shrinks, the highest-numbered table breaks. Until now, its players moved in seat order into the first free seat clockwise from the big blind, so nothing about where they landed was random. They are now seated by random draw, the way a tournament director deals seat cards. The players are shuffled from the transition's seed, each still goes to the table with the fewest players, and the seat is drawn from that table's free seats. The draw skips the seats between the next hand's button and small blind, the one position TDA says cannot be dealt in.

We checked the draw over **4,200 seeds**. A chi-square test across 60 player and seat combinations came to 53.6, against a 0.1% critical value of about 87. The engine also now refuses a seat draw with an empty seed, since an empty seed would have made the break and the final-table draws predictable. Balancing a table is deliberately unchanged: the player due the big blind still moves into the seat after the big blind.

## The client catches up

SDK 1.25.0 gives the client what it was missing: helpers to create, register for and unregister from a tournament, and a query for a tournament's record. The client merged most of its 22 pull requests around that.

There is now a `/tournaments` lobby with a card for each tournament, a register modal, and a create form whose checks mirror the engine's and the chain's own rules. The register modal is careful about money. The entry fee and protocol fee are taken at registration and are not refunded; unregistering, or a tournament cancelled for too few entrants, returns only the escrowed net. Refunds for cancelled tournaments are still an open decision. Once SDK 1.25.0 landed, the client created a tournament on a local chain and a bot registered for it, gasless.

The rest came from playing tournaments on a local testnet and fixing what we found:

- A tournament table **crashed the page**, because it looked for a blind schedule in the table's options. The schedule belongs to the tournament, and the table now reads it from there.
- A busted player saw a **sit-and-go buy-in modal** over the table. They now see their finish and their prize, paid straight to their wallet.
- A link to a table that had since been **broken up** showed a socket error. It now goes to the tournament page, which sends a seated player on to their current table.
- Tournaments have their own routes, the home lobby shows **one row per tournament** rather than each of its tables, and a tournament you're playing in has a **Take my seat** button.
- Empty seats stop saying "Open Seat" once registration closes, the blind schedule opens in a modal, the header counts runners instead of seats, and a tournament that is still registering counts down to its start.
- A bust-out's result is held behind the run-out, so the prize no longer shows before the river. That diagnosis comes from reading the code. We haven't yet reproduced it in a live tournament.

The lobby still discovers tournaments by searching transactions, newest 50 first, until the chain has a list query.

## Seats, blinds and a hand you can check

**Sit-and-go seats are drawn.** At a sit-and-go, the client now draws your seat at random from the empty ones, using rejection sampling so that no seat is favoured. Cash tables still let you pick. This is a client-side draw: the chain still accepts a seat in the join message, so a modified client can still choose one.

**Never a dead small blind.** On cash and sit-and-go tables, the small blind now always moves to the next active player, skipping anyone sitting out. Multi-table tables keep the TDA dead-button rule.

**Verify this hand.** Every hand's new-hand transaction carries a seed, and the chain shuffles the deck from it. A new Provably fair tab lets the browser rebuild that deck once a hand ends and check every card the table showed. Before shipping it, we recomputed **13 real mainnet hands** from 2 to 8 seats, and every board and shown hand matched. That run caught two details: the board is dealt after five cards are set aside, and when the next hand starts in the same block, the evidence has to come from the hand's completion event. While a hand is still running, nothing is fetched, because the seed would give away every card.

## All-in runouts

The engine deals a whole all-in runout inside one action, and three client fixes this week were about drawing it properly. In a Texas HODL sit-and-go on 4 November, the turn flash and countdown stayed on a player who had already folded. Every street of the runout now shows betting as closed. The call or all-in that closes the betting now appears in front of the seat before it slides into the pot, and win percentages appear as soon as the cards are face up, rather than only at the result. The river pause went from 1.8 to 2.6 seconds.

## The smaller things

- The client now says **network fee** and **fee rebate** instead of rake and rakeback on every screen. Field names in the SDK and chain change later.
- The **guards** accept readonly and typed arrays, and an unused WebSocket action path is gone.
- The **dashed outlines** for empty community-card slots are gone.

Two outside contributors wrote 3 of the client's 22 pull requests, and one of them also wrote one of the engine's 4.

## Where that leaves it

Multi-table tournaments are now in the chain, the engine, the SDK and the client, and they shipped through the gate. Next come the refund decision for cancelled tournaments, a chain query to list tournaments, late registration seated by the same random draw, and the first real tournament on mainnet.
