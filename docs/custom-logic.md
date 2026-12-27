# Custom logic

Hooks on `gridManager` that put your own Dart logic in place of the grid's,
column by column: how values filter, sort, match a search, parse, show,
which cells can be edited, and what can be selected.

| Hook | Replaces | Guide |
| --- | --- | --- |
| `filters.setCustomFilter(key, filter)` | How a column's values match its filter | [Filters](filters.md#your-own-filtering-filterssetcustomfilter) |
| `sorting.setComparator(key, comparator)` | How a column's values sort | [Sorting](sorting.md#custom-comparators) |
| `search.setCustomMatcher(key, matcher)` | How a column's values match a search term | [Search](search.md#your-own-matching-searchsetcustommatcher) |
| `columns.setParser(key, parser)` | How typed, pasted and replaced text becomes the stored value (a pivot also reads text numbers with it) | [Column operations](column-operations.md#your-own-parsing-and-formatting) |
| `columns.setFormatter(key, formatter)` | The text a cell shows for its value | [Column operations](column-operations.md#your-own-parsing-and-formatting) |
| `cells.setEditCondition(key, condition)` | Which cells of a column the user can edit | [Conditional editability](conditional-edit.md#edit-conditions-in-dart-cellsseteditcondition) |
| `selection.setCanSelect(...)` | Which rows, columns and cells can be selected | [Selection](selection.md#what-can-be-selected-selectionsetcanselect) |

---

## Quick start

```dart
GridSheet(
  columns: columns,
  rows: rows,
  // Set hooks here: they apply from the first frame, with no rebuild.
  onBeforeLoad: (gridManager) {
    gridManager.filters.setCustomFilter(regionKey, (value, {required filter,
        required row, required column}) {
      final code = '$value'.toLowerCase();
      return filter.values.any((v) => code.startsWith('$v'.toLowerCase()));
    });

    gridManager.sorting.setComparator(priorityKey, (a, b, {required rowA,
        required rowB, required column}) {
      const rank = {'High': 0, 'Medium': 1, 'Low': 2};
      return (rank[a] ?? 3).compareTo(rank[b] ?? 3);
    });

    gridManager.search.setCustomMatcher(phoneKey, (value, term,
        {required row, required column}) {
      String digits(Object? s) => '$s'.replaceAll(RegExp(r'\D'), '');
      return digits(term).isEmpty ? null : digits(value).contains(digits(term));
    });

    gridManager.columns.setParser(weightKey, (text, {required parsed,
        required row, required column}) =>
        double.tryParse(text.replaceAll('kg', '').replaceAll(',', '.').trim()) ??
            parsed);

    gridManager.columns.setFormatter(weightKey, (value,
        {required row, required column}) =>
        value is num ? '${value.toStringAsFixed(1)} kg' : null);

    gridManager.cells.setEditCondition(amountKey,
        (row, column) => row.data[statusIndex] != 'Closed');

    gridManager.selection.setCanSelect(
      canSelectRow: (rowKey) => rowKey != totalRowKey,
    );
  },
)
```

---

## Configuration

None: every hook is set from code, on `gridManager`. Pass `null` to remove
one and go back to the grid's own behavior (`setCanSelect()` with no
arguments clears its rules).

---

## Behavior

### Returning null

Every hook that returns a decision — `setCustomFilter`, `setCustomMatcher`,
`setEditCondition`, `setFormatter` — can return `null` for "let the grid
decide" for that value. Handle only the cases you care about.
`setComparator` returns a number like `compareTo`. `setParser` gets the
grid's own result as `parsed`; return it to keep the grid's parsing.

### Per column, kept

Hooks are kept by column key: they last while filters, sorts and searches
change, and follow a column rename. Setting a new one replaces the old one.

### When they take effect

| Hook | Takes effect |
| --- | --- |
| `setCustomFilter` | At once: the rows are filtered again. |
| `setComparator` | On the next sort of the column; a column already sorted keeps its order until it's sorted again. |
| `setCustomMatcher` | On the next search (and at once if one is active). |
| `setParser` | For input from then on; stored values stay. A pivot recomputes. |
| `setFormatter` | At once: every cell of the column shows it. |
| `setEditCondition` | At once: editors open or not by it. API writes (`cells.update` and the like) still write any cell. |
| `setCanSelect` | At once: what the new rules forbid is deselected, and can't be selected again. |

### Server rows

With `serverSidePagination`, `infiniteScroll` or a server pivot, the server
filters, sorts and searches: `setCustomFilter`, `setComparator` and
`setCustomMatcher` aren't called there. The others still apply.

---

## Runtime API

The seven hooks in the table at the top. Each can be called any time:
in `onBeforeLoad`, in `onLoaded`, or later from a button.

---

## Events

None of their own. The grid's usual events (`onCellValueChanged`,
`onCellsSelected`, …) fire as the hooks allow.

---

## Customization

A hook is your logic, so this whole guide is customization. Keep hooks fast:
filters, matchers, formatters and edit conditions run once per cell they
decide for.

---

## Limitations

- Hooks are per column; there's no grid-wide filter or comparator. Set the
  same function on several columns instead.
- Server-side data skips the filter, sort and search hooks (see above).
- `setParser` doesn't change values already stored, and `cells.update`
  stores values as given.

---

## See also

- [Setup before load](before-load.md) — set hooks with no flicker.
- [Filters](filters.md), [Sorting](sorting.md), [Search](search.md),
  [Column operations](column-operations.md),
  [Conditional editability](conditional-edit.md), [Selection](selection.md).
