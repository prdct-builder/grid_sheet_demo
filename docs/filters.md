# Filters

Filters narrow the rows column by column: each column has its own filter,
and a row shows only if it passes every one. Users type into the filter row
under the headers, using operators like `>100`, `10..50` or `=Apple`, and
the same filters can be set from code with any comparison.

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
  configuration: const GridSheetConfiguration(showColumnFilters: true),
)
```

```dart
await gridManager.filters.add({medalsKey: ['>2']});
await gridManager.filters.add({sportKey: ['Swimming', 'Athletics']},
    comparison: GridSheetFilterComparison.exact);
await gridManager.filters.clearAll();
```

---

## Configuration

On `GridSheetConfiguration`:

| Option | Default | Meaning |
| --- | --- | --- |
| `showColumnFilters` | `false` | Shows the filter row. |
| `layout` | `null` (`GridSheetLayout.standard`) | Where the filter row goes: below the column headers by default; list `GridSheetLayoutSlot.filterRow` before `columnHeaders` to put it above them. See [Layout order](layout-widgets.md#layout-order). |
| `filterHeight` | `30` | The filter row's height. |
| `blanksText` | `'(Blanks)'` | Typed as a filter, shows only blank cells. |
| `noBlanksText` | `'(Non-Blanks)'` | Typed as a filter, shows only non-blank cells. |

On `GridSheetColumn`:

| Property | Default | Meaning |
| --- | --- | --- |
| `filterHint` | `'Search..'` | The hint in the column's filter field. |

---

## Behavior

### Typing in the filter row

Type into a column's filter field and press **Enter**. Commas separate
several values, any of which can match (`Swimming, Athletics`). Clearing the
field and pressing Enter removes the filter. Enter applies every field
you've edited, not only the one you're in: move a filter by cutting it from
one field and pasting it into another. Filters set in code (`onBeforeLoad`
included) show in their fields.

### Operators

With no comparison given (`auto`, the default for the filter row and for
`filters.add`), what you type picks the comparison:

| Type | Comparison | Matches |
| --- | --- | --- |
| `app` | contains | `Apple`, `Application` |
| `=Apple` | exact | `Apple`, not `Apple Pie` |
| `!=Apple` | not equal | everything but `Apple` |
| `!app` | does not contain | `Orange` |
| `app%` | starts with | `Apple` |
| `%apple` | ends with | `Pineapple` |
| `>100`, `>=100`, `<100`, `<=100` | greater / less than | numbers, dates (`>2026-01-01`), or text in sort order (`>M`) |
| `10..50` | between, inclusive | `10`, `25`, `50`; a date range; text (`A..N`) |
| `!..10..50` | not between | below 10 or above 50; outside a date or text range |

Text matching ignores case. Number columns (integer, double) compare as
numbers and date columns as dates. A formula column compares each cell by
its result: a number as a number, text as text. Other columns (text,
dropdown, ...) compare as text. There the comparisons that need an order
(`>`, `<`, `>=`, `<=`, between, not between) follow the column's sort order,
as a spreadsheet's text filters do: case-insensitive, with numbers in the
text by value (`item 9` before `item 10`) and a number held as text as a
number. A range ends at its value itself: `A..M` leaves out `Mary`, which
sorts after `m`. `A..N` keeps every name starting with A to M (and a cell
that is exactly `N`), and `!..A..N` the others. A blank cell matches none
of them.

The filter row applies what you type when you press Enter. A range with a
side missing (`!..10`, `10..`) doesn't filter until it's complete. See also
[Formula columns](formula-columns.md#sorting-and-filtering).

### Combining values

| How | Means |
| --- | --- |
| Several values in the list (`['Swimming', 'Athletics']`) or commas in the filter row | Any of them (OR). |
| `||` inside one value (`'Swimming||Athletics'`) | OR. |
| `&&` inside one value (`'Amara&&Diallo'`) | AND: both in the same cell. |
| Filters on several columns | AND: a row must pass every column's filter. |

`&&` binds tighter than `||`: `'Urgent&&Billing||Pending&&Reviewed'` is
(Urgent and Billing) or (Pending and Reviewed).

### Blanks

Type the `blanksText` keyword (`(Blanks)` by default) to show only blank
cells, or `noBlanksText` (`(Non-Blanks)`) for the rest. Empty text, an empty
list and a list of empty items count as blank.

### Filters and the rest of the grid

- Filters combine with search: a row must pass both. See [Search](search.md).
- Pinned rows are never filtered out.
- Rows inserted or edited while filters are on (typing, the fill handle,
  paste, find and replace, `cells.update`) stay visible even when they no
  longer match, so a row you just changed doesn't vanish. They follow the
  filters again as soon as the filters or the search change.
- Filtering clears the selection and goes back to page 1.
- With `serverSidePagination` or `infiniteScroll`, filters go to your
  `onPageChange` instead (after a 400 ms pause in typing), by column
  name in `GridSheetPageRequest.filters` and `filterComparisons`
  (condition filters in `filterConditions`).
- With `animateRowsOnSortOrFilter`, rows cascade in after filtering.

---

## Runtime API

`gridManager.filters` (`GridSheetFiltersAPI`):

| Member | Description |
| --- | --- |
| `hasAny` | Whether any filter is active. |
| `active` | The active filters, by column key. |
| `add(filters, {comparison})` | Sets the filters of the given columns, replacing their previous ones. Other columns keep theirs. |
| `clear(key)` | Removes one column's filter. |
| `clearAll()` | Removes every filter. |
| `addConditions(key, conditions)` | Filters a column by conditions (`GridSheetFilterCondition`) instead of values. |
| `valuesOf(key, {ignoring})` | The values a filter list for the column offers, as the other filters leave them. |
| `focusColumn(name)` | Moves the focus to the column's filter field. |
| `setCustomFilter(key, filter)` | Your own matching for a column; `null` restores the grid's. See [Your own filtering](#your-own-filtering-filterssetcustomfilter). |

`comparison` defaults to `auto`, which reads operators from the values as
in the filter row. Passing any comparison, even `contains`, matches the
values literally, without reading operators:

```dart
await gridManager.filters.add({ageKey: ['>100']});                                   // auto
await gridManager.filters.add({ageKey: ['100']}, comparison: GridSheetFilterComparison.greaterThan);
await gridManager.filters.add({notesKey: ['>100']}, comparison: GridSheetFilterComparison.contains);
// the last one finds the text ">100"
```

The comparisons: `auto`, `contains`, `notContains`, `exact`, `notEquals`,
`greaterThan`, `greaterThanOrEqual`, `lessThan`, `lessThanOrEqual`,
`between`, `notBetween`, `startsWith`, `endsWith`, `like`, `notLike`
(`%` matches any text: `%apple%`).

Read the result through `gridManager.rows.filtered` and `filteredCount`.

---

## Events

None of their own. With server-side data, a failed filter request is
reported to `onError` with `GridSheetErrorSource.serverSideFilter`.

---

## Customization

A filter cell can be any widget: `GridSheet.cellBuilder` is called with
`GridSheetCellKind.filter`, gets `cell.filterController` (kept in step with
the active filter) and applies filters with `filters.add`. A dropdown of the
column's values is a common choice; see
[Custom cells](custom-cells.md#a-custom-filter).

### Your own filtering: filters.setCustomFilter

`filters.setCustomFilter(key, filter)` replaces the grid's matching for one
column with your own. The rows are filtered again at once. Pass `null` to
go back to the grid's matching.

```dart
// Region codes: "EU" matches "eu-west", "eu-north", …
gridManager.filters.setCustomFilter(regionKey, (value, {required filter,
    required row, required column}) {
  final code = '$value'.toLowerCase();
  return filter.values.any((v) => code.startsWith('$v'.toLowerCase()));
});

// Keep a row when its tags hold every word typed, in any order.
gridManager.filters.setCustomFilter(tagsKey, (value, {required filter,
    required row, required column}) {
  final typed = filter.values.join(' ').toLowerCase().split(' ');
  final tags = '$value'.toLowerCase();
  return typed.every(tags.contains);
});

gridManager.filters.setCustomFilter(regionKey, null); // the grid's again
```

| It gets | |
| --- | --- |
| `value` | The cell's value. |
| `filter` | The column's whole filter (`GridSheetFilterEntry`): its `values` as given to `filters.add` or typed in the filter row — unsplit, so `\|\|`, `&&`, `>` and `..` are yours to read — with their `comparison`, or its `conditions` (`filters.addConditions`). |
| `row`, `column` | The cell's row and column, to read other cells. |

Return `true` to keep the row, `false` to filter it out, or `null` to let
the grid match the value as it normally would.

- It decides for every kind of filter on the column: values, conditions,
  the filter row, and what `filters.valuesOf` lists for the other columns.
- It's kept by column: it lasts while filters are added and cleared, and
  follows a column rename.
- On a pivot (`gridManager.pivotConfig.filters`) it decides for a pivot
  column, with `row` the group's line and `value` the group's value.
- Over server rows (`serverSidePagination`, `infiniteScroll`, a server
  pivot) the server filters, so it isn't called.
- Set it in `onBeforeLoad` to have it apply from the first frame (see
  below).

The other hooks for your own logic are listed in
[Custom logic](custom-logic.md).

---

### Filters on load: onBeforeLoad

To open a grid already filtered, set the filters in `onBeforeLoad`. It runs
before the first build, so the first frame shows the filtered rows: no
second build, no flicker, and a server grid fetches once, with the filters.

```dart
GridSheet(
  columns: columns,
  rows: rows,
  onBeforeLoad: (gridManager) {
    gridManager.filters.add({statusKey: ['Open']});
    gridManager.filters.addConditions(amountKey, const [
      GridSheetFilterCondition(GridSheetFilterComparison.greaterThan, 100),
    ]);
  },
)
```

Call the methods without awaiting them. Set a page (`pagination.goTo`) after
the filters: a filter goes back to the first page.

## Limitations

- **No literal commas in the filter row.** A comma always separates
  values; use `filters.add` to match text containing a comma.
- **No parentheses** in `&&` / `||` combinations.
- **The filter row applies on Enter**, not as you type (on the client).

---

## See also

- [Search](search.md): searching across all columns
- [Sorting](sorting.md)
- [Pagination](pagination.md): server-side filtering
- [Custom cells](custom-cells.md#a-custom-filter)
