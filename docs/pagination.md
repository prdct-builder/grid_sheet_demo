# Pagination

`GridSheet` pages its rows three ways: **client-side** (all rows loaded,
shown a page at a time), **server-side** (each page fetched on demand
through `onPageChange`), and **infinite scroll** (more rows loaded as the
user nears the bottom). The pagination bar is built in, and can be
replaced by your own.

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

Client-side pagination is on by default, 30 rows per page:

```dart
GridSheet(
  columns: columns,
  rows: rows,
  configuration: const GridSheetConfiguration(rowsPerPage: 25),
)
```

Server-side:

```dart
GridSheet(
  columns: columns,
  rows: const [], // the first page is fetched on mount
  configuration: const GridSheetConfiguration(serverSidePagination: true, rowsPerPage: 25),
  onPageChange: (request) async {
    final page = await api.orders(offset: request.offset, limit: request.rowsPerPage);
    return GridSheetPageData(rows: page.rows, totalCount: page.total);
  },
)
```

---

## Configuration

On `GridSheetConfiguration`:

| Option | Default | Meaning |
| --- | --- | --- |
| `enablePagination` | `true` | Pages the rows, with a pagination bar. `false` shows every row on one page. |
| `layout` | `null` (`GridSheetLayout.standard`) | Where the pagination bar goes, among the grid's parts: below the bottom bar by default; list `GridSheetLayoutSlot.pagination` elsewhere in a layout of your own (above the bottom bar, at the top, ...). See [Layout order](layout-widgets.md#layout-order). Can change at runtime (`config.updateGrid`). |
| `rowsPerPage` | `30` | Rows per page. |
| `serverSidePagination` | `false` | Fetches each page through `onPageChange`. |
| `infiniteScroll` | `false` | Fetches more rows through `onPageChange` as the user scrolls down; no page bar. |
| `infiniteScrollThreshold` | `200` | How close, in pixels, to the bottom the next fetch starts. |
| `selectOnlyCurrentPageRows` | `true` | The Select All checkbox covers the current page only. See [Selection](selection.md). |
| `selectColumnAcrossAllPages` | `false` | A selected column covers every page. |

On `GridSheet`:

| Option | Meaning |
| --- | --- |
| `onPageChange` | `Future<GridSheetPageData> Function(GridSheetPageRequest)`. Required for server-side pagination and infinite scroll. |
| `paginationBuilder` | `Widget Function(GridSheetManager)`: the pagination bar, in place of the built-in `GridSheetPagination`. `null` (the default) shows the built-in one. See [Your own bar](#your-own-bar). |
| `bottomBarBuilder` | Builds a bar of your own below the table (totals, actions). The pagination bar goes below it, unless `layout` says otherwise. |

To show every row on one page, turn pagination off with
`enablePagination: false`. Server-side pagination and infinite scroll page
whatever it says.

The pagination bar shows whenever the grid pages (`enablePagination`,
`serverSidePagination`), but not with infinite scroll:

```
┌──────────────────────┐
│ topBarBuilder        │
│ table                │
│ bottomBarBuilder     │  ← the default order; `layout` puts the parts
│ pagination bar       │    in another (e.g. pagination on top)
└──────────────────────┘
```

---

## Behavior

### Client-side

All rows are in the grid; the page only decides which are shown. Sorting,
filtering and search apply to every row, and the pages follow. The bar
hides itself when there's only one page.

These go back to **page 1**: sorting, filtering, searching and changing the
rows per page.

### Server-side

The grid shows one page at a time, fetched from your `onPageChange`:

- It's called on mount when `rows` is empty, and for every page change,
  sort, filter or search (filters and search after a 400 ms pause).
- Return the page's rows and the **total** row count; the grid works out
  the number of pages from it.
- Each page replaces the previous one, so the selection is cleared.
- The rows are numbered by position (the index column counts across pages).
- A page's row keys must be unique and differ from pinned rows'.

`GridSheetPageRequest` carries everything a backend needs:

| Field | Meaning |
| --- | --- |
| `page` | The 1-based page number. |
| `rowsPerPage` | The page size. |
| `offset` | `(page - 1) * rowsPerPage`: usable as SQL `OFFSET` or a REST `skip`. |
| `sortKeys` | The sort, in priority order (`GridSheetSortState`: `key`, `name`, `direction`). |
| `filters` / `filterComparisons` | The column filters and their comparisons, **by column name**. |
| `searchItems` / `searchExactMatch` / `searchSmartSyntax` | The search. |
| `gridManager` | The grid. |

### Infinite scroll

When the user scrolls within `infiniteScrollThreshold` pixels of the
bottom, `onPageChange` is called for the next batch, and the returned rows
are **appended**. A row whose key is already loaded is skipped. Fetching
stops once the loaded rows reach `totalCount` (`pagination.hasMore` turns
`false`). Sorting, filtering and search start over from the first batch.

### Failures

If `onPageChange` throws, the grid stays on its current page (or keeps its
rows), and the error goes to `onError`: `GridSheetErrorSource.pageChange`,
`serverSideSort`, `serverSideFilter` or `infiniteScrollFetch`.

---

## Runtime API

`gridManager.pagination` (`GridSheetPaginationAPI`):

| Member | Description |
| --- | --- |
| `current` | The current page, from 1. |
| `totalPages` | The number of pages. |
| `rowsPerPage` | The page size. |
| `isEnabled` | Whether pagination is on. |
| `hasMore` / `serverTotalCount` | Server modes: whether more rows can be fetched, and the total the server reported. |
| `goTo(page)` | Goes to a page, clamped to `1..totalPages`. |
| `next()` / `previous()` | One page forward or back; nothing at the ends. |
| `setRowsPerPage(n)` | Changes the page size and goes back to page 1. Throws an `ArgumentError` below 1. |

```dart
await gridManager.pagination.goTo(3);
await gridManager.pagination.setRowsPerPage(50);
gridManager.rows.currentPage; // the rows on this page
```

In server-side mode, `next()` and `previous()` start a fetch and return at
once; `goTo` and `setRowsPerPage` complete when the page has loaded.

---

## Events

| Callback | When |
| --- | --- |
| `GridSheet.onPageChange` | The grid needs rows from your server: see [Server-side](#server-side). |
| `GridSheet.onError` | A fetch failed. |

---

## Customization

### Your own bar

Build a `GridSheetPagination` set up your way (or any widget) in
`paginationBuilder`. It takes the built-in bar's place, with the same
position:

```dart
configuration: const GridSheetConfiguration(rowsPerPage: 8),
paginationBuilder: (manager) => GridSheetPagination(
  gridManager: manager,
  maxPageButtons: 3,
  showRowsPerPageSelector: false,
  paginationConfiguration: PaginationConfiguration(
    backgroundColor: Colors.grey.shade100,
    selectionColor: Colors.indigo,
  ),
),
```

| `GridSheetPagination` | Default | Meaning |
| --- | --- | --- |
| `compactMode` | `false` | A minimal, icon-only layout. |
| `maxPageButtons` | `5` | Page-number buttons shown. |
| `rowsPerPageOptions` | `[25, 50, 100, 200, 500]` | The page-size choices. |
| `showRowCount` | `true` | "Showing 1–25 of 100 rows". |
| `showSelectedCount` | `true` | "Selected: n". |
| `showColumnStatistics` | `true` | The selected column's statistics. |
| `showRowsPerPageSelector` | `true` | The page-size picker. |
| `showPageNumbers` | `true` | The page-number buttons. |
| `showGoToPage` | `true` | A field to type a page number. Once it holds one, it follows the current page as you move with the other controls. |
| `height` | `30` | The bar's height. |
| `additionalInfo` | `null` | Your own widget after the row count, before the page controls (compact mode too), e.g. totals of the selected rows. It shrinks first. |
| `totalTime` | `null` | A time you measured (e.g. your query's), shown after the row count. The grid measures nothing itself. |
| `showOnSinglePage` | `false` | Keep the bar when the rows fit on one page: the row count, `totalTime`, `additionalInfo`, page-size menu and statistics stay, the page navigation goes. |
| `paginationConfiguration` | `PaginationConfiguration()` | Colors (`backgroundColor`, `selectionColor`, `selectedTextColor`, `disabledColor`, `borderColor`), `textStyle`, `padding`, `iconSize`, `showBorder`, and `hideAggregateStats` (Blanks, Non-Blanks and Median by default). |

The Pagination demo's custom bar shows the selected count in `additionalInfo`, a `totalTime`, and stays on a single page (`showOnSinglePage`).

- The builder is called again when the page, the rows or the selection
  change, so a bar showing `gridManager.pagination` or the selected count
  stays current.
- Return `SizedBox.shrink()` for no bar at all, and place a
  `GridSheetPagination(gridManager: ...)` (or your own controls over
  `gridManager.pagination`) anywhere else in your layout. Placed elsewhere
  (`topBarBuilder`, or outside the grid), it follows the page and the rows
  as the grid rebuilds, but not a selection change on its own: rebuild it
  from `onRowsSelected` and the like if it shows the selected count.
- On a `GridSheetPivot`, the builder builds the pivot's bar while
  `GridSheetPivotConfiguration.rowsPerPage` pages it; `gridManager.pagination`
  is the pivot's pages.

```dart
// A bar of your own, in a toolbar above the grid.
GridSheet(
  columns: columns,
  rows: rows,
  paginationBuilder: (_) => const SizedBox.shrink(),
  topBarBuilder: (manager) => GridSheetPagination(gridManager: manager, compactMode: true),
)
```

### Text

The bar's text comes from `GridSheetLocalizations` (`rowRange`,
`selectedCount`, and so on).

---

## Limitations

- **The built-in bar's options are fixed.** To change its parts, build
  your own `GridSheetPagination` in `paginationBuilder`.
- **`enablePagination` is fixed after mount**, like the other paging
  options (`serverSidePagination`, `infiniteScroll`, `rowsPerPage`): to
  switch it, give the grid a new key. `layout` can change at any time.
- **Infinite scroll has no page bar** and doesn't page backwards: rows stay
  loaded until a sort, filter, search or reload starts over.
- **Pinned rows are on every page**, outside the paging.

---

## See also

- [Reload](reload.md): refreshing server data
- [Sorting](sorting.md) · [Filters](filters.md) · [Search](search.md): sent to the server in server mode
- [Selection](selection.md): selection across pages
- [Layout widgets](layout-widgets.md): the bars above and below the grid
