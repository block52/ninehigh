---
title: "No ETH Required: Gasless USDC Deposits Take Shape"
author: Nine High Studios
date: 2026-11-23
tags: [Build Log, Deposits, Tournaments, Releases]
---

# No ETH Required: Gasless USDC Deposits Take Shape

*A contract, a relayer and a live function so a player can deposit USDC without holding ETH, plus late registration for multi-table tournaments and antes on the create form.*

Between **16 and 22 November 2026** we merged **13 pull requests** across the three Block 52 repositories, adding **4,969 lines** and removing **1,578**. The engine cut **one release** and the SDK **one**. The chain cut **two**, neither of them consensus-breaking.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 5 | 2,292 | 1,125 | 3,417 |
| **PVM** (the Poker Virtual Machine) | 6 | 2,282 | 451 | 2,733 |
| **Chain** (the settlement chain) | 2 | 395 | 2 | 397 |
| **Total** | **13** | **4,969** | **1,578** | **6,547** |

Generated files barely figure this week: two lines added and two removed in the multi-table golden corpus. Most of the UI's removed lines are utilities that moved into a shared package, covered below.

## Depositing without ETH

Until now, putting USDC on Block 52 meant sending it to the bridge on Ethereum, and that meant holding ETH for gas. On 14 November we decided that EIP-3009 gasless deposits would replace the NOWPayments USDC path, with NOWPayments kept for BTC for now. Four of the engine repository's six pull requests this week were that work.

**The contract.** `GaslessDepositor` takes a `ReceiveWithAuthorization` that the player signs in their wallet. A relayer submits it and pays the gas, and the USDC goes from the player straight into CosmosBridge, which emits its usual `Deposited` event. The chain needs no change. The Block 52 address being credited is committed into the signed nonce, so a relayer cannot take the same signature and credit someone else. The contract has no owner, no upgrade path and holds no balance.

It has 24 tests: a relayer cannot redirect the credit, change the amount, pull from another account or replay a signature, and expired windows, malformed receivers and contract wallets are all covered. We also checked that the tests bite. Removing the receiver binding fails seven or more of them. A fork test against real mainnet USDC confirmed the signed domain matches the token's and that replay and redirect both revert.

The fork also gave us an honest gas number: about **276k** for a first deposit and **225k** after that. The design had estimated 130k to 170k. The difference is CosmosBridge storing the receiver string for every deposit. At 10 gwei and $3,000 ETH that is roughly $6.75 a deposit, which is a cost we pay, so it sets the minimum deposit.

**The relayer.** A second pull request added the endpoints that take a signed authorization and return a transaction hash, plus a status check. It uses its own ETH-only sponsor key, never the NOWPayments hot wallet. It checks the signature off-chain before any RPC call, runs a gas estimate first so a bad or used authorization never costs gas, sets a 5 USDC minimum, stops sponsoring above 30 gwei, and refuses when the sponsor wallet runs low. On a mainnet fork, a player holding **0 ETH** deposited 20 USDC and the bridge received it.

A third pull request moved the relayer into its own DigitalOcean function in the Block 52 team, so the sponsor key never sits beside the hot wallet. That function is live, with 0.01 ETH in its sponsor wallet as the hard cap on abuse. A fourth added the module to deploy the contract on mainnet, rehearsed on a fork.

What is not done yet: the contract's mainnet deploy is an owner action that none of these pull requests performs, a review of the contract is still open on the security checklist, and **no real deposit has been sent yet**. The next step is a small deposit from the desktop wallet with no ETH in it.

## Late registration for multi-table tournaments

Last week's article ended with late registration on the list. The engine and SDK half merged this week. A tournament created with a late-registration level keeps registration open through the end of that blind level. A late entrant gets the full starting stack, and re-entry is refused. The prize pool and payouts are recomputed for the larger field, and every earlier bust moves one place down, since they finished below someone who entered after them.

Late entrants are seated only at a table boundary, like every other transfer: at the live table with the fewest players and a free seat, or at a new table when every table is full. Registration also closes at the first paid place, because a payout someone may already have claimed on chain must never change, and while the final table is forming. In the simulator, five late entrants joined a 20-entrant field and played to a winner with every existing invariant holding, and the run replays byte for byte.

The client added its half of the form: a late-registration field pre-filled with 15 levels, with a preview of the cut-off time, and a lobby line that reads "Late reg: until level N". None of this is live yet. The chain does not yet accept the setting or a registration once a tournament is running. That work is consensus-breaking and will need a halt. Engine v1.0.39 and SDK 1.26.0 carry the engine side, and the chain still pins v1.0.38.

## Antes on the create form

The sit-and-go and tournament create form now has ante controls: on or off, the level they start at, and the size as a percentage of the big blind, with quick choices of 10%, 50% and 100%. The level preview shows the schedule before you create, the lobby row says "Antes from level N" or "No antes", and the table header shows the ante once it is active. Choosing a preset fills the controls from it, and the custom text and the controls stay in sync both ways.

The default is on from level 4 at 100% of the big blind. That follows from how the engine plays antes today: one big-blind ante, posted for the table by the player in the big blind. A 10% ante per player, as some sites run it, needs per-player ante posting in the engine, which isn't built.

## Smaller things

- **Rebalancing notice.** A table waiting for a rebalance used to look stalled. Players now see a small notice that the tables are being rebalanced, or that they are being moved to a named table, and it closes on its own when play resumes. Level breaks don't trigger it.
- **A Blockchain Poker table.** A fourth table appearance for blockchain.poker, which is built on Block 52, with its own felt, logo and card back. Building it turned up a memo bug that left opponents' cards on the old back after switching appearance.
- **Shared helpers.** The client's guards and a few utilities moved to the shared `@block52/ui-sdk` package, so the web and desktop apps stop keeping copies that drift. About 150 files changed their imports, and the four local files went, which is where most of the UI's removed lines came from.
- **Release binaries.** Each chain release now carries builds for macOS, Windows and linux/arm64, with a `SHA256SUMS` file signed by cosign and verified by the workflow itself. macOS and Windows code signing is still to come.
- **Public gRPC.** A script sets up the gRPC proxy on port 9443 for nodes whose NGINX predates it. It is the repeatable form of a fix we had already made by hand on node1. That opens the node's whole gRPC API, unauthenticated, as REST and RPC already are. Restricting it is still to do.

## A rule we took back

On 4 November we wrote that a player who sits out at a cash table owes the blinds they missed. This week we reverted that change. A returning player now posts one big blind, never a small blind, and nothing is posted dead. The revert changes the player data the chain settles, so it is consensus-breaking and reaches the chain only with the next engine pin and halt.

## Where that leaves it

The gasless pieces are built and the relayer is running, but the first real deposit is still ahead of us. Next come that deposit, the contract review and deploy, the chain half of late registration behind a halt, and per-player antes in the engine.
