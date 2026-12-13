---
title: "Dealt Like a Dealer: A Week on the Flagship Table"
author: Nine High Studios
date: 2026-12-14
tags: [Build Log, Player App, Animation, Performance]
---

# Dealt Like a Dealer: A Week on the Flagship Table

*With the engine and the chain quiet, the week went to the client: the Flagship table now deals the board like a live dealer, posts antes before the blinds, runs at 60 frames a second, and building a new table takes one tap per step.*

Between **7 December and 13 December 2026** we merged **19 pull requests**, adding **5,656 lines** and removing **1,519**. Every one of them was in the client. The Poker Virtual Machine and the chain merged nothing, and none of the three repositories cut a release.

## The scoreboard

| Repository | Merged PRs | Lines added | Lines removed | Total changed |
|---|---:|---:|---:|---:|
| **UI** (the client) | 19 | 5,656 | 1,519 | 7,175 |
| **PVM** (the Poker Virtual Machine) | 0 | 0 | 0 | 0 |
| **Chain** (the settlement chain) | 0 | 0 | 0 | 0 |
| **Total** | **19** | **5,656** | **1,519** | **7,175** |

Generated files barely figure this week: a lockfile accounts for 32 added lines and 7 removed, so the totals without it are 5,624 and 1,512.

Last week the player app from the community fork merged into the main client and made **Block52 Flagship** the default look. This week was the follow-through: most of the pull requests are fixes and refinements to that table. No single change dominates, so this is a week of many small things, and we have kept it that way below.

## The board is dealt the way a dealer deals it

On the Flagship skin the flop used to drop in face up, one card after another. Now all three cards land as one face-down pile on the first spot, fan out to their places together, and turn over left to right. The turn and river each land face down on their own spot and then turn. The first version flipped the flop right to left; a follow-up the same week reversed it, slowed the fan to 540 ms so the three cards spread together, and hinged every flip on the card's left edge, the way a dealer rolls a card.

The timing matters because the client paces every street through its message bus, which waits up to 1,600 ms for a street's animation before moving on. The flop now finishes in 1,560 ms, inside that budget, so the speed of a hand is unchanged. Other skins keep the old deal, and reduced-motion settings turn the new one off.

## Antes first, then the blinds

Players said the ante animation felt jerky. Watched frame by frame on a 6-max sit-and-go, it did five things wrong: chips popped in, paused for 150 ms and zipped off, flew to the centre of the felt rather than the pot, the pot number jumped before any chip moved, and the blinds' antes landed on top of their blinds so a bet read "25100".

It is now one move in three steps: each ante slides out from the player, waits a beat on the bet spot, and glides into the pot pill itself, and the pot's number waits until the chips arrive. The order changed too. The engine posts the small blind on its own and the big blind together with every ante in a later update, about 3.5 seconds later at the test table, so the table used to show the small blind, a pause, then everything else at once. When a table has antes, the client now holds the posted blinds back until the antes have landed, then slides out the small blind and the big blind 220 ms after it. A table opened mid-hand shows the blinds as they are.

## Frames per second

Two measurements stand out. The Flagship table's turning rim light repainted its gradient ring, mask and shadow on every frame, which held the whole page at **28 fps**. It now turns in small steps, five moves a second, and the page runs at **60 fps**, with the slowest 5% of frames down from 75 ms to 17.7 ms. A still frame looks the same.

The table chat got the same treatment. It is taller, see-through so the player about to act stays visible, and draws its stickers a batch at a time. The first open of the panel went from 150 to 460 ms down to 19 to 27 ms on a production build. Both are measurements from a local table.

## Creating a table, one step at a time

Create New Table was one long form of dropdowns and number inputs. It is now a card in the Flagship look that shows one step at a time, answered with pills and bubbles, with no number inputs and no Next button: tapping an answer moves on, a back arrow steps back, and a "Ready to deal" summary ends it. The steps follow the game type, so cash tables ask for stakes, seats and buy-in, and tournaments add the start time, minimum players and late registration. Antes are offered as what the engine actually plays, a big blind ante from a chosen level. What the card sends to the chain is unchanged. While it is open the lobby's animated background pauses, which took the worst frame from 83 ms to 17 ms.

The same form gained **rebuy controls** for last week's tournament re-entries: an Allow rebuys switch, off by default, a maximum number of rebuys per player, and the blind level rebuys stay open until. A busted player now sees a **Rebuy** button on the result card, which registers them again through the same path a late entrant uses. Until the published SDK carries these fields the client sends them itself, and the button shows on any busted finish, with the chain refusing it once the window has closed.

## At the table

- **Top-ups.** A chip button in the table's top tools opens a Top up panel with an amount box, a MAX button and a slider. The engine only accepts a top-up when you are out of the hand, so one asked for mid-hand waits and goes through when you fold or the hand ends, never past the max buy-in. An auto top-up tick uses the existing auto re-buy.
- **Preferred seat.** On desktop you pick one of nine spots and every table turns so you sit there. Phones always seat you at 6 o'clock.
- **Layout.** The Flagship phone table now fits under the top bar, other players' cards are 5% bigger, and the table chat is off on phones until a phone design for it exists. On desktop your plate is one box with the turn clock inside it, action pills name the move without the amount, the winner's WINS box is gone, the sit-out boxes moved to the top-left corner, and seats and bets were nudged so nothing sits on the wordmark or in the pot.
- **Flagship touches.** The rising win amount, the hole cards in the table pills and bubbles, and the sit-and-go join card all now match the Flagship look. The join card is one compact card with a single "Take my seat" button.

## Elsewhere in the client

- **Wallet import.** The wallet page has an "Import a Block52 wallet" tile. If the wallet already on the device has ever held or moved money, it warns you to write down that recovery phrase first. Crypto deposits gained a tap-to-copy amount.
- **Lobby and welcome.** Cash stakes show their max buy-in in poker shorthand, such as 100NL, the game-type tabs show one screen at a time, and the welcome screen offers two choices: a fresh wallet, or one you already have.
- **Player awards.** The awards page now reads from the indexer's GraphQL API in pages of 1,000 rows instead of fetching every wallet's history four wallets at a time. It is the first of six steps, and it needs the indexer API key in the build; it was tested against mocks, not yet the live indexer.

## Where that leaves it

A week of polish on the table players see first, with the engine and the chain unchanged. Next are the SDK release that carries the rebuy fields, so the client can stop sending them itself and hide the Rebuy button when a tournament has none, the remaining steps of the awards move, and a chat designed for the phone.
