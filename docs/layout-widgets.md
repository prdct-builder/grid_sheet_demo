# Layout widgets

Slots on `GridSheet` for your own widgets around and in place of the
table. **Top and bottom bars** sit above and below it. **Placeholders**
replace it when there are no rows or no visible columns. A **loading
indicator** covers it while work is in progress.

- [Quick start](#quick-start)
- [Configuration](#configuration)
- [Behavior](#behavior)
- [Runtime API](#runtime-api)
- [Events](#events)
- [Customization](#customization)
- [Limitations](#limitations)
- [See also](#see-also)

---

## Quick start

```dart
GridSheet(
  columns: columns,
  rows: rows,
  topBarBuilder: (grid) => Padding(
    padding: const EdgeInsets.all(8),
    child: Text('Watchlist · ${grid.rows.count} tickers'),
  ),
  emptyRowsPlaceholder: const Center(child: Text('Nothing here yet')),
  loadingIndicator: const Center(child: CircularProgressIndicator()),
)
```

---

## Configuration

| `GridSheet` option | Type | Shown |
| --- | --- | --- |
| `topBarBuilder` | `Widget Function(GridSheetManager grid)` | Above the header row. |
| `bottomBarBuilder` | `Widget Function(GridSheetManager grid)` | Below the table, above the pagination bar, by default. See [Layout order](#layout-order). |
| `paginationBuilder` | `Widget Function(GridSheetManager grid)` | The pagination bar, in place of the built-in one. See [Pagination](pagination.md#your-own-bar). |
| `emptyRowsPlaceholder` | `Widget` | In place of the rows when the current page has none. Default: the localized "no rows" text. |
| `emptyColumnsPlaceholder` | `Widget` | In place of the whole table when every column is hidden. Default: the localized "no columns" text. |
| `loadingIndicator` | `Widget` | Over the whole grid while loading. Default: `null`, no overlay. |

On `GridSheetConfiguration`, `layout` (a `GridSheetLayout`; default `null`,
which is `GridSheetLayout.standard`) orders these parts: see
[Layout order](#layout-order).

Related style options: `GridSheetStyleConfiguration.loadingOverlayColor`
(the overlay's tint) and `bottomBarBorderColor` (the line above the
pagination bar).

---

## Behavior

### Layout order

From top to bottom, inside the grid's border and background, by default:

1. `topBarBuilder`
2. The column headers, with the column group bands above them
3. The filter row
4. The rows (pinned-top, scrolling with row group headers and summaries,
   pinned-bottom), which take the remaining height
5. `bottomBarBuilder`
6. The pagination bar (the built-in one, or `paginationBuilder`'s), while the
   grid pages

`GridSheetConfiguration.layout` puts them in another order: a
`GridSheetLayout` listing every `GridSheetLayoutSlot` once, top to bottom.

```dart
GridSheetConfiguration(
  layout: GridSheetLayout([
    GridSheetLayoutSlot.pagination,
    GridSheetLayoutSlot.topBar,
    GridSheetLayoutSlot.filterRow,
    GridSheetLayoutSlot.columnHeaders,
    GridSheetLayoutSlot.rows,
    GridSheetLayoutSlot.bottomBar,
  ]),
)
```

| Slot | The part |
| --- | --- |
| `topBar` | `topBarBuilder`'s bar. |
| `columnHeaders` | The column header row, with the column group bands above it: they move together, and hide together with `showColumnHeaderRow: false` (the grouping still applies). |
| `filterRow` | The filter row. |
| `rows` | The rows, row group headers and summaries included. |
| `bottomBar` | `bottomBarBuilder`'s bar. |
| `pagination` | The pagination bar. |

- **Every slot, once.** A list that misses one, or repeats one, throws an
  `ArgumentError`.
- **`columnHeaders` and `filterRow` come directly before `rows`**, in either
  order: they line up with the rows' columns and scroll sideways with them.
  Anything else throws an `ArgumentError`.
- **The bars go anywhere** above or below the table.
- **It only orders.** A part that doesn't show is skipped: no
  `topBarBuilder`, `showColumnHeaderRow: false`, `showColumnFilters: false`
  (the default), no `bottomBarBuilder`, a grid that doesn't page.
- **The default** is `GridSheetLayout.standard` (the order above). Any
  other order is a list of your own, e.g. the filter row above the column
  headers:

  ```dart
  layout: GridSheetLayout([
    GridSheetLayoutSlot.topBar,
    GridSheetLayoutSlot.filterRow,
    GridSheetLayoutSlot.columnHeaders,
    GridSheetLayoutSlot.rows,
    GridSheetLayoutSlot.bottomBar,
    GridSheetLayoutSlot.pagination,
  ]),
  ```
- **A layout of your own isn't `const`:** `GridSheetLayout([...])` checks its
  slots when it's created, so the `GridSheetConfiguration` holding it can't
  be `const` either. Keep it in a `final` (or `static final`) field and reuse
  it, rather than writing `const GridSheetConfiguration(layout: ...)`, which
  doesn't compile. `GridSheetLayout.standard` is `const`.
- It can change at runtime (`gridManager.config.updateGrid`), and a
  `GridSheetPivot` follows it, its bars included.
- **In the form layout** (narrow screens, see [Form layout](form-layout.md)),
  the cards take the table's place: they have no column header or filter
  row, so `columnHeaders` and `filterRow` show nothing there, while the top
  bar, the bottom bar and the pagination bar keep the layout's order around
  the cards.
- **`GridSheetConfiguration.effectiveLayout`** is the layout the grid uses:
  `layout`, or `GridSheetLayout.standard` when none is set. Read it (e.g.
  `gridManager.config.grid.effectiveLayout.slots`) to show or edit the
  current order.

The bars stay fixed while the table scrolls, and are rebuilt whenever the
grid rebuilds, so a count or status in them stays current.

### Placeholders

- **No rows**: shown below the header and filter row whenever the current
  page is empty, including when filters or search match nothing. The
  header and filters stay, so the user can clear a filter. The placeholder
  gets the remaining width and height, so a `LayoutBuilder` inside it gets
  real constraints.
- **No columns**: shown when every data column is hidden (the index column
  doesn't count). It replaces the header, filters and rows; the bars stay,
  so put the controls to show columns again there.

### Loading

- While loading, `loadingIndicator` is shown full-size over the grid, bars
  included, on a `loadingOverlayColor` tint.
- The grid shows it during its own async work (reload, snapshot restore,
  server pages, infinite scroll), between `loading.start()` and
  `loading.stop()`, and while `loading.run(...)` runs.
- Without `loadingIndicator`, nothing is shown, and `start()` does
  nothing.

---

## Runtime API

`gridManager.loading` (`GridSheetLoadingAPI`):

| Member | Description |
| --- | --- |
| `isActive` | Whether the grid is loading. |
| `start()` | Shows the loading indicator. |
| `stop()` | Hides it. |
| `run(operation)` | Runs `operation` with the indicator showing and returns its result. The indicator is drawn before the work starts, so a synchronous bulk update shows it too; it hides when the work ends or throws. |

```dart
gridManager.loading.start();
try {
  await api.syncPrices();
} finally {
  gridManager.loading.stop();
}
```

Loads are counted: each `start()` and each of the grid's own operations
adds one, and each `stop()` or finished operation removes one. The
indicator shows while any load is running, so pair every `start()` with
one `stop()`. A grid operation finishing doesn't hide your load, and an
extra `stop()` does nothing.

For work that changes many rows at once, `run` does the pairing for you,
and shows the indicator before the work starts. A plain `start()` followed
by synchronous work isn't painted until that work is done:

```dart
await gridManager.loading.run(() {
  for (final order in updatedOrders) {
    gridManager.rows.update(ValueKey(order.id), order.toRowData());
  }
});
```

While a synchronous loop runs, the UI thread is busy: the indicator is on
screen but doesn't animate. To keep it moving through very long work, add
an `await Future<void>.delayed(Duration.zero)` every few thousand rows. The
Layout widgets demo's **Bulk Update Prices** uses `run`.

---

## Events

None.

---

## Customization

The bars get the grid, so they can show its state and act on it:

```dart
bottomBarBuilder: (grid) => Row(children: [
  Text('${grid.rows.filteredCount} of ${grid.rows.count} rows'),
  const Spacer(),
  TextButton(
    onPressed: grid.changes.all.isEmpty ? null : () => save(grid.changes.all),
    child: const Text('Save changes'),
  ),
]),
```

A bar draws its own borders; the grid's `bottomBarBorderColor` applies only
to the built-in pagination bar.

---

## Limitations

- **No separate placeholder for "filters match nothing"**; check
  `grid.rows.count` in your placeholder to tell the cases apart.
- **No built-in toolbar.** The top bar is yours to fill.

---

## See also

- [Reload](reload.md): reloading rows with the loading indicator
- [Pagination](pagination.md): the built-in bar
- [Dialog](dialog.md): sizing the grid
- [Column operations](column-operations.md): hiding and showing columns
