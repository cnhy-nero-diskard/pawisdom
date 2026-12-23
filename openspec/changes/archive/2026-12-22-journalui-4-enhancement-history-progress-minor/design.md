# Design

## Context

After `journalui-2`, History and Progress are separate destinations that read the same sorted, filtered records.

- **Timeline.** It renders one `ListTile` per record, with `date · source · waiting to sync` as the subtitle.
- **Body weight.** `HistoryProgress` draws `_WeightTrend` in an 88 dp `CustomPaint` with no axes, then a `ListTile` for every dated weigh-in, then lifting progress as one `ExpansionTile` per exercise, station and attachment.
- **Record detail.** `SessionDetail` shows the original note or paste, interpretation review, recovery notes, watch heart detail, relabel and removal.

## Goals / Non-Goals

**Goals**

- Long histories stay fast and scannable.
- The weight trend and lifting progress are both readable without scrolling past raw data.

**Non-Goals**

- Search.
- New metrics.
- Changes to comparison rules or units.

## Decisions

### 1. Lazy, grouped timeline

Build the timeline with slivers: a day header, then the day's entries, built lazily. Undated records follow under an Undated heading, in batch and source order. Loading, empty and failed reads use the `journalui-1` notice component; the failure notice adds Retry, which resubscribes to the shared read.

**Alternative considered.** Grouping inside one eager `ListView` builds every row on open and stutters on long histories.

### 2. Keep the custom painter for the chart

Extend `_WeightTrend` with:

- labeled value and date axes
- the latest value, shown as a metric with its unit
- the display-unit conversion already in use

Wrap the chart in `Semantics` that reads the latest value, range and direction. Put the dated readings, each with its original unit, in an expandable section below.

Only draw the midpoint date when its formatted label differs from both endpoints, so short ranges do not repeat a date.

**Alternative considered.** A chart package adds a dependency for one simple line chart.

### 3. Lifting groups

Each group header shows the exercise, the setup and the latest change, for example "+1 rep". Combine matching setup lines from one workout before comparing with the previous workout; omit the badge when there is no previous workout. Expanding a group lists those workout-level results, which open the source record. Comparisons keep the existing rules: compatible station and setup, known units, and explicit or resolved values. Name added or dropped sets rather than reporting "Same reps".

### 4. Record detail

Restyle with shared components. Returning from a detail restores the originating destination's scroll position, which `journalui-2` keeps. Relabel and removal keep their existing dialogs and effects.

## Risks / Trade-offs

- **The chart can be hard to read at 320 dp and 200% text.** Fewer axis ticks and wrapped labels, checked by golden cases.
- **Mixed units could confuse readers.** The trend uses one display unit and the detail keeps the original. Test with mixed kg and lb.

## Migration Plan

This changes presentation only. Roll back by restoring the previous History and Progress widgets.
