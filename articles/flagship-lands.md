---
title: "The Flagship Lands: A New Player App, and Deposits That Ride in the Block"
author: Nine High Studios
date: 2026-12-07
tags: [Build Log, Player App, Bridge, Tournaments]
---

# The Flagship Lands: A New Player App, and Deposits That Ride in the Block

*The player app from the community fork merged into the main client, bridge deposits moved into the block so a node no longer needs Ethereum to follow the chain, and tournaments gained re-entries and a rebuy window.*

Between **30 November and 6 December 2026** we merged **19 pull requests** across the three Block 52 repositories, adding **85,739 lines** and removing **2,568**. The engine cut **one release** and the SDK **two**. The chain cut **three**, two of them consensus-breaking.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 3 | 65,854 | 1,377 | 67,231 |
| **PVM** (the Poker Virtual Machine) | 13 | 18,204 | 79 | 18,283 |
| **Chain** (the settlement chain) | 3 | 1,681 | 1,112 | 2,793 |
| **Total** | **19** | **85,739** | **2,568** | **88,307** |

Two caveats on those numbers. In the engine repository, 14,402 of the added lines are two generated golden corpora for the new equity and hand-wording code, so the totals without generated files are 71,335 added and 2,564 removed. And almost all of the UI's lines are one pull request, the player app below, a large share of which is translation tables and table-skin stylesheets.

## The player app comes home

The biggest change of the week is one pull request. The player app built on the `Dzeezbtc/ui` fork merged into the main client, 488 files of it, so the work that has been running on the fork's demo site now sits on `main`. It was merged against everything main had gained in the meantime, including last week's headless `@block52/poker-ui-core` package.

**The look.** **Block52 Flagship** becomes the default: a new lobby, violet inner pages and the Flagship table. The old look stays as **Traditional**, with a switch in the header. The table picker now holds Flagship, Chip and a Chair, two 3D skins built on three.js (Bad Beat and Maison 52), and main's Blockchain Poker look, and a `?style=` parameter on a table link opens straight into a skin. The lobby shows tables as pictures of the felt, grouped by game.

**At the table**, the headline is multi-tabling: several tables live at once, each with its own state and its own submissions, and on a phone or tablet you swipe between them. Chips now slide to the bet spot and sweep into the pot, and the sweep is skipped when main's closing-bet collection has already moved them, so nothing moves twice. Players get chat bubbles, notes and tags, and the app now speaks 23 languages.

**New pages** include the wallet, your hands, players, a block explorer, nodes, an FAQ and a page called "Is the deck fair?". That page, a shield in the Flagship skins and a Verify button on your hands use the fork's fuller fairness check, which verifies the ECVRF proof and the shuffle against the chain's test vectors and real mainnet hands. The check main already had is unchanged, and folding the two into one is a follow-up.

The merge kept main's rules: fork imports moved onto the shared packages and the guard check is clean. Before merging, 291 test suites and 3,694 tests passed, and 51 end-to-end specs passed against the stub. The fork's Circle screens are not in it; they wait until the Circle service runs on Block 52.

## Deposits travel in the block

The most important chain change this week is smaller and consensus-breaking. Until now, every 50 blocks each node asked **its own Ethereum RPC** which deposits the bridge contract held, and minted them in `EndBlock`. That had three failure modes. A read-only node without an RPC, such as the desktop app's, minted nothing where the validators minted and forked at the first deposit; one desktop node stopped exactly that way. An RPC alone wasn't enough either, because the replay key used a contract address read-only nodes leave empty. And a validator whose RPC failed panicked, which with three validators halts the chain.

Now the proposer reads the deposits when it pins the Ethereum height, at most 20 in a block and strictly in sequence, and carries them in the block. Each voting validator checks them against its own view of Ethereum, and the check fails closed: a validator that can't verify votes against the proposal, which costs a round rather than halting the chain. Every node then credits exactly the list the block carries, without reading Ethereum or its own config. `EndBlock` no longer touches Ethereum at all. A block that mints needs more than two-thirds of the voting power to have confirmed its deposits.

On a devnet of three validators, a fake Ethereum and a fourth node set up like the desktop app's, the old binary forked the fourth node at the first deposit, while the new one kept all four on the same app hash. With one validator's RPC down, the old binary halted the chain; the new one committed blocks without the deposit, waited while only two of three validators could confirm it, and credited it on all four nodes once the RPC came back. That is a devnet result. The change shipped as chain **v0.1.213**. Validators keep their Ethereum settings; full nodes, including the desktop app's, need none.

## Re-entries and a rebuy window

Late registration reached the chain last week. This week tournaments gained the next piece: a player who busts can buy back in. With re-entries enabled, a busted player pays the buy-in again, gets a fresh starting stack and is seated like a late entrant. Each re-entry adds a full entry to the prize pool and the payouts resize, the busted result is kept and moves down a place like any earlier bust, and a re-entry doesn't count against the field cap. Without the option, tournaments stay freezeouts. This engine change came from the same contributor as the player app.

A stacked change adds `rebuyUntilLevel`, a rebuy window separate from late registration, so rebuys can stay open after late registration closes or close before it. Rebuy cost and chips stay equal to the buy-in and starting stack for now; making them configurable would break the payout code's assumption of a uniform buy-in on a money path, so that is a deliberate follow-up.

Both reached every layer within the week: engine **v1.0.40**, the SDK's create path, and the chain's `MsgCreateTournament`, released as chain **v0.1.215** behind a coordinated halt. The chain needed no new money flow, because its register path already dry-runs the engine's late entry and collects the full buy-in. SDK **1.28.0** was tagged after the SDK change merged.

One fix belongs here too. The client's create form showed a late-registration field defaulting to 15 levels but never sent it, so every tournament created from the UI had late registration off. It is sent now. Tournaments already on mainnet keep the setting they were created with.

## All-in equity in the Go engine

The engine gained `CalculateEquity`: each hand's share of the pot when the rest of the board is dealt from the unseen cards, for Hold'em and Omaha, two to ten hands, with dead cards. It scores every runout with the same showdown functions the engine uses, so it can't disagree about who wins. It enumerates exactly up to 50,000 runouts and samples beyond that with a seed the caller must supply. A second commit ported the SDK's hand wording, such as "Full House, Eights over Sevens". Both are presentation only; nothing consensus reads them. The two golden corpora check them against SDK 1.27.0: 21 equity spots, which agree within sampling error, and 660 hand descriptions, which match exactly.

## Smaller things

- **Club mode for bots.** The Go bot and the Telegram bot manager can now play as accounts in the centralised club, signing through its custodial signer instead of holding keys, and `/newclubbot` creates one.
- **Zero-knowledge shuffle design.** A design record, docs only, recommends one player and one validator shuffling each hand with ElGamal re-encryption and a Groth16 proof, which measured about 14 times faster to prove than PLONK, and a multi-party ceremony before mainnet. Four decisions are still open, including what happens when a shuffler stalls after betting has opened.
- **SDK exports.** The REST response types, the tournament queries among them, were missing from the SDK's root. **SDK 1.27.1** exports them.
- **Publishing.** Publishing the SDK to npm with a token had been failing, so 1.27.1 and 1.28.0 had not reached npm. The workflow now uses npm Trusted Publishing, which needs a one-time setup on npm before those releases go out.
- **Explainer videos.** All three repositories now require a short animated explainer at the top of any complex pull request. Two of this week's engine changes already carry one.

## Where that leaves it

The player app is on `main`, deposits no longer depend on every node's Ethereum view, and tournaments can take re-entries and rebuys at every layer. Next are a real late entry and re-entry in a running tournament on mainnet, folding the two fairness checks into one, the SDK's first Trusted Publishing release, and the open decisions in the zero-knowledge shuffle design.
