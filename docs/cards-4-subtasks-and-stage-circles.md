# Cards, area 4: the subtasks under a card, and the row of stage circles in the monthly plan

Worker 4 of seven on "the card is the same on the web, the phone and the PC".
This area only: the stage rows under a card, and the row of stage circles inside
the monthly plan with the current stage marked.

## What each surface did before this work

| Surface | Stage rows under the card | Stage circles in the monthly plan |
| --- | --- | --- |
| Web (`gempire`, `live-1.3.146-recovered`, 1.3.148) | Inside the opened card: one block per stage row, stage name + a neutral status chip, the person with a 👤, the review's "what the earlier stages did", previews and the attach/link controls. Always open. | In the months panel's plan list: 28px circles, number or the letters **OK**, connectors running edge to edge behind the circles, full stage names, the current one with a 2px accent ring. |
| Phone (`gempire-mobile`, 1.3.96) — the reference | "مراحل الكارت": one collapsible row per stage row, a coloured mark (green tick / amber dot / grey dot), the stage name, a photo icon when it has files, and one word: خلصت / مستنية المراجعة / شغالة. Opens onto the work, the files and the stage's buttons. | In the months column's plan list: 28px circles, a tick when finished, the current one ringed 2.6px in gold with a two-layer glow, short names under (ميديا, نشر), the reached labels gold, the current one bold, and a pill beside the title: "في <stage>" / "اتنشر". |
| PC (`gempire-releases`, `desktop/integration`) | **Nothing.** The card face is dot, project, title, status pill and the assignment line; opened it adds the content, the month and Assign/Move. | **Nothing.** The months strip is a switcher of month names; there is no plan list at all. |

## Differences, and what each one is

1. The PC has no stage rows under the card. **Missing piece.**
2. The PC has no monthly plan list, so no stage circles anywhere. **Missing piece.**
3. Web circles print **OK** in a 28px circle; the phone draws a tick. **Styling** (and the two letters never fitted).
4. Web connectors run behind the circles, edge to edge; the phone leaves a gap either side of each circle. **Styling.**
5. Web circle labels are the full department names; the phone shortens them under a 28px circle. **Styling** — the same words, sized for the space.
6. Web "at stage" pill carries the full name; the phone's carries the short one. **Styling**, follows 5.
7. Web stage row chip is neutral whatever the state; the phone colours the mark green / amber / grey. **Styling** (a chip that reads the same in all three states hides the state).
8. Web stage rows never collapse; the phone's do. **Structural**, left alone: what opens inside a row is the files and previews area (worker 3) and the card's actions (worker 5), not this one. The row itself — name, mark, word — is now the same everywhere.

## What changed

**PC** (`app/lib/src/screens/`):

- `board_pipeline.dart` (new): `BoardPipelineRow` (the circles) and `BoardStageRows` (the card's stage rows), both written from the phone's own drawing, plus `shortStageName`.
- `board_data.dart`: `BoardPostStage` (one stage row, with the phone's `_doneStage` / `_waitingStatuses` rules) and `BoardData.stagesOf(postId)`.
- `board_mirror.dart`: fills the stage rows from the sync mirror, or from the live board read when there is a line.
- `board_card.dart`: the card draws `BoardStageRows` when it is open.
- `board.dart`: the months panel is now the monthly plan: month chips, the plan's posts, each with its title, its "at stage" pill and its row of circles. It is an **overlay**, not a column: 420px capped at 92% of the board, on the board's start edge, lifted with `DesktopTokens.overlayLift`. That is the web's own behaviour - `.ws-months-panel` in app.css is `position:absolute; inset-inline-start:0; top:0; bottom:0; width:420px; z-index:45` inside a positioned board shell - so the stage columns keep their 344px and their positions whether the plan is open or closed. The 44px strip that carries the month is unchanged.

**Web** (`web-erp`):

- `Features/ProductionBoard/Pages/ProductionBoard.razor`: the circle label and the "at stage" pill use the short stage name; the stage row's chip carries a `pcard-chip-done|waiting|working` class (`StageShortLabel`, `StageState`).
- `wwwroot/css/app.css`: a tick instead of OK in a finished circle, segments with a gap, the current circle's 2.6px ring and two-layer glow in both display modes, one-line labels, gold labels for reached stages, and the three chip colours.

**Phone**: no change. It is the reference Hisham set (Dec 8 2026: "the app is right and the web is wrong"), and both other surfaces were brought to it.

## How it was proved

- PC: `flutter test` — 215 tests pass, including the new `test/board_plan_render_test.dart`, which renders the board at 1440 in the Arabic shell and writes `test/goldens/board_plan_1440.png` and `test/goldens/board_card_stages_1440.png`. Those are real renders of the widget tree, not mockups. There is no Windows toolchain in this sandbox, so the .exe was not built.
- Web: the stylesheet and the markup are real; the before/after pictures were rendered in Chrome from `tokens.css` + `app.css` with the row's real markup, because there is no .NET toolchain here to compile the Blazor app.
- Phone: read, not built here (no Android SDK or device).

## Open, for whoever picks this up

- **Performer names on the PC.** The mirror carries no employee directory, so a PC stage row says the stage and its state but not who is on it. The phone shows "المنفذ: <name>". Filling that needs the employee list in the mirror — a sync change, not a card change.
- **For area 1 (layout and geometry):** the board's columns were not touched. `_columnWidth` stays 344, the months strip stays 44, and the plan is drawn over the board in a Stack rather than as another child of the row, so nothing reflows when it opens or closes. The only new geometry is the overlay itself: 420 wide, capped at 92% of the board, full height, rounded 18, `overlayLift`.
- The web change is unbuilt here; it needs one `dotnet build` (or the next normal deploy) to confirm it compiles. Nothing was pushed to live and nothing was released.
