# Setup before load

`GridSheet.onBeforeLoad` sets the grid up with its own manager calls before
the first build: filters, conditions, search, sort, the page, columns, rows,
grouping, formats, selection rules or a saved view. The first frame already
shows the result.

Setting the grid up in `onLoaded` instead runs after the first frame: the
grid shows every row, then the filters rebuild it, with the loading
indicator and any row animation. That second build is the flicker
`onBeforeLoad` removes. On a server grid it also saves a fetch: the single
first request already carries the page, sort, filters and search.

- [Quick start](#quick-start)
- [Behavior](#behavior)
- [What can be set up](#what-can-be-set-up)
- [Events](#events)
- [Limitations](#limitations)
- [See also](#see-also)

---

## Quick start

```dart
late GridSheetManager gridManager;

GridSheet(
  columns: columns,
  rows: rows,
  onBeforeLoad: (gridManager) {
    gridManager.filters.add({regionKey: ['Europe']});
    gridManager.filters.addConditions(amountKey, const [
      GridSheetFilterCondition(GridSheetFilterComparison.greaterThan, 500),
    ]);
    gridManager.sorting.sortBy(amountKey, direction: GridSheetSortDirection.desc);
  },
  onLoaded: (event) => gridManager = event.gridManager,
)
```

The callback gets the same `GridSheetManager` the grid has later, so the
calls are the ones you already use. `GridSheetPivot` takes `onBeforeLoad`
too.

To open a saved view:

```dart
onBeforeLoad: (gridManager) => gridManager.snapshots.restore(savedView),
```

The demo page "Setup Before Load" switches between `onBeforeLoad` and
`onLoaded`, with "Reload grid" to compare the two.

---

## Behavior

`onBeforeLoad` runs once, before the first build, with the app's theme,
direction and localizations available. While it runs, the grid applies each
change silently:

| | Before load |
| --- | --- |
| Rebuilds | None. The first build shows everything. |
| Loading indicator | Not shown. |
| Row reveal, column reveal on page change, cell change flash | Not played. |
| Events (`onRowsSelected`, `onCellValueChanged`, ...) | Not sent: your code made the change. |
| Errors | Reach `onError` after the first frame. |
| Server grids | No fetch per change. The first fetch, after the first frame, asks for the page set (or page 1) with the sort, filters, condition filters and search. |
| `onLoaded` | Still fires, after the first frame. |

Call the manager's methods **without awaiting them**: each applies its
change at once. Code after an `await` in the callback runs after the first
build, so it would show as a second build again.

On a client grid a filter goes back to the first page, as it always does:
set the page (`pagination.goTo`) after the filters. A server grid keeps the
page you set either way.

---

## What can be set up

| Area | Calls |
| --- | --- |
| Filters | `filters.add`, `addConditions`, `setCustomFilter` |
| Search | `search.apply`, `search.setCustomMatcher` |
| Sorting | `sorting.sortBy`, `setComparator` |
| Pagination | `pagination.setRowsPerPage`, `goTo` |
| Columns | `hide`/`show`, pinning, `setOrder`, `setWidths`, `setWrap`, `setCellColor`, `setGroups`, `setParser`, `setFormatter` |
| Rows | `hide`/`show`, pinning, `setHeights`, row expansion |
| Row grouping | `grouping.rows.setGroupBy`, `setAggregates`, expand and collapse |
| Formatting | `formatting.setRules` |
| Editing and selection rules | `cells.setEditCondition`, `selection.setCanSelect`, an initial selection |
| Configuration | `config.updateGrid`, `config.updateStyle` |
| Saved views | `snapshots.restore` |
| Pivot (`GridSheetPivot`) | `pivotConfig.setConfiguration` and the field setters, its own `filters` and `sorting`, `expand`/`collapse` |

What needs the laid-out grid belongs in `onLoaded`:

- scrolling: `cells.scrollTo` and `grouping.rows.scrollTo` are ignored in
  `onBeforeLoad` (debug builds print a note);
- moving the cursor or focusing a cell;
- reading a server grid's rows: its first page hasn't arrived yet.

---

## Events

| Event | When |
| --- | --- |
| `onBeforeLoad(gridManager)` | Once, before the first build. |
| `onLoaded(event)` | Once, after the first frame (and after the first server fetch has started). |

---

## Limitations

- **Synchronous only.** Anything after an `await` in the callback runs after
  the first build.
- **No events for the setup.** If your app reacts to `onRowsSelected` or
  similar, apply that reaction yourself for the initial state.
- **Runs once.** A new widget with a different `onBeforeLoad` doesn't run
  again; give the grid a new key to set it up from scratch.

---

## See also

- [Filters](filters.md#filters-on-load-onbeforeload)
- [Snapshot & restore](snapshot.md#opening-a-saved-view-restore-in-onbeforeload)
- [Pagination](pagination.md) · [Sorting](sorting.md) · [Search](search.md)
