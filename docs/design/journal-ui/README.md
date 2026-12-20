# Journal UI concept boards

These boards set the visual direction for the `journalUi` OpenSpec series: `journalui-1` to `journalui-6` under `openspec/changes/`. They were generated during the redesign exploration on 2026-12-20.

They show hierarchy, tone and layout. They are not pixel specifications. Where a board and a spec disagree, the spec wins.

## Direction

The owner chose **D, Hybrid**: Pawisdom's journal identity with the clear training numbers of a lifting app.

| Element | Direction |
| --- | --- |
| Header | Deep forest green `#285C49` |
| Reading surface | Warm ivory `#F8F5ED` |
| Emphasis | Soft mint, for the rest countdown, selection and progress |
| Headings | Editorial serif |
| Training numbers | Bold sans-serif with tabular digits |
| Note | Ruled journal paper |

`journalui-1` owns the theme roles and the dark palette.

## Boards

| File | Shows | Owning change |
| --- | --- | --- |
| [01-style-directions.png](01-style-directions.png) | A Journal, B Performance, C Wellness and D Hybrid on the same workout screen | `journalui-1` |
| [02-today-states.png](02-today-states.png) | Today while writing freely, resting and typing | `journalui-3` |
| [03-primary-tabs.png](03-primary-tabs.png) | History, Progress and Profile | `journalui-2`, `journalui-4` |
| [04-supporting-flows.png](04-supporting-flows.png) | Connect Firebase, Import weigh-ins and the timed Finish confirmation | `journalui-5` |

## Shown on a board but out of scope

Do not build these from the boards:

- **Enter details manually** on Connect Firebase. Setup keeps Google discovery and `google-services.json` import only.
- **+15s** and **End rest** on the rest timer. The series adds no timer controls.

## Not yet shown

These need an owner-approved reference before the screen that uses them is built:

- **Dark appearance.** Every board is light.
- **Training guidance in Today.** No board shows Last time, a pending target proposal with its reason, Accept target, Repeat last time, Hard or Accept revision. `journalui-3` keeps the pending proposal and its reason visible, and its first task produces this reference.
- **Typing during rest with a planned set.** Board 02 shows the timer in the collapsed header but no next target. `journalui-3` keeps the next target in that header.
- **Large text and narrow screens.** All boards use default text size.

Record each new reference and its approval in `inventory.md` in this folder. `journalui-1` creates that file.
