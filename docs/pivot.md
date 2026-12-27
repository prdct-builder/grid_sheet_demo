# Pivot tables

`GridSheetPivot` shows rows as a pivot table, like Excel's PivotTable:
**row fields** group the rows into lines down the side, **column fields**
group them into columns across the top, and **values** are computed from the
rows each line and column share. It can also add grand totals, subtotals and
averages.

`GridSheetPivot` is a `GridSheet` without the editing features. It takes the
same parameters (rows and columns or `data`, `indexColumn`, `configuration`,
styling, builders, events, data loading), plus `pivotConfiguration`. Its
state is a `GridSheetState`, so its manager is a `GridSheetManager` and its
events are the grid's own: switching between a table and a pivot is just the
widget's name. Only how the rows and columns are grouped on screen differs.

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
const regionKey = ValueKey<String>('region');
const dateKey = ValueKey<String>('date');
const amountKey = ValueKey<String>('amount');

late final GridSheetManager gridManager;

GridSheetPivot(
  columns: columns,
  rows: rows,
  pivotConfiguration: GridSheetPivotConfiguration(
    rowFields: [GridSheetGroupDescriptor(columnKey: regionKey)],
    columnFields: [GridSheetGroupDescriptor.date(dateKey, GridSheetGroupDatePart.year)],
    values: [GridSheetAggregateSpec.sum(amountKey)],
  ),
  onLoaded: (event) => gridManager = event.gridManager,
)
```

| # | Row Labels | 2024 | 2025 | Grand Total |
| -: | ---------- | ---: | ---: | ----------: |
| 1 | EU         | 150  | 200  | 350         |
| 2 | US         | 300  |      | 300         |
|   | **Grand Total** | 450 | 200 | 650     |

The pivot updates when its rows are added, edited or removed (through a
table on the same `GridSheetData`, or `gridManager.cells`/`rows`).

---

## Configuration

### The widget

`GridSheetPivot` takes `GridSheet`'s parameters except the editing and
table-only ones (`viewMode`, `formConfiguration`, `rowExpansionConfiguration`,
`rowSwipeConfiguration`, `autoFillConfiguration`, `groupingConfiguration`,
`conditionalFormatRules`, `dynamicGenerationConfiguration`, `cellBuilder`,
the row-state, drag and reorder builders, `onCellValueChanged`,
`onInputRejected`, `onRowReorder`, `onColumnReorder`). Its own:

| Parameter | |
| --- | --- |
| `pivotConfiguration` | What the pivot summarizes and how (required). See [GridSheetPivotConfiguration](#gridsheetpivotconfiguration). |
| `pivotCellBuilder` | A cell's content; see [Custom cells](#custom-cells-pivotcellbuilder). |
| `onPivotRequest` | The pivot's values from a server; see [Rows from a server](#rows-from-a-server-onpivotrequest). |

Like a table, it shows the **index column** by default (numbering the lines,
and holding the filter row's clear-all button); pass `indexColumn: null` for
none. `configuration` decides selection as for a table: cells
(`enableCellSelection`), lines from the index column
(`enableRowSelectionOnFirstColumnTap`) and columns from their headers
(`enableColumnSelection`).

To show the same rows as a table and as a pivot (for example behind a
toggle), give both widgets one `GridSheetData` (`data:`): filters, search and
sort set in either apply to both, and the table's edits show in the pivot.

The data object can be read and changed on its own too. `data.query` is
what narrows and orders the rows (`filters`, `search`, `sort`), with labels
ready to show (`filter.label`, `searchLabel`, `sort.label`: `Amount ↓`);
`data.replaceRows(rows)` loads new rows for both views, like a reload, and
keeps the query. The Pivot demo's **Show query** and **New orders** use them.

The table shows instead of the pivot, and the grid reports why **once**
through `onError` (`GridSheetErrorSource.pivot`), when:

- the configuration has no `values` (for example after
  `gridManager.pivotConfig.setValues(const [])`);
- the rows come from a server (`serverSidePagination` or `infiniteScroll`)
  and `onPivotRequest` isn't set. See
  [Rows from a server](#rows-from-a-server-onpivotrequest).

### GridSheetPivotConfiguration

```dart
const GridSheetPivotConfiguration({
  List<GridSheetGroupDescriptor> rowFields = const [],
  List<GridSheetGroupDescriptor> columnFields = const [],
  List<GridSheetAggregateSpec> values = const [],
  bool showRowGrandTotal = true,
  bool showColumnGrandTotal = true,
  bool showRowSubtotals = true,
  bool showColumnSubtotals = true,
  bool showRowAverage = false,
  bool showColumnAverage = false,
  int maxColumns = 500,
  bool expandedByDefault = true,
  List<GridSheetConditionalFormatRule> conditionalFormatRules = const [],
  int? rowsPerPage,
  bool showBlanksAsEmpty = false,
  bool showRowItemsWithNoData = false,
  bool showColumnItemsWithNoData = false,
  Map<ValueKey<String>, List<Object?>> fieldItems = const {},
  Map<ValueKey<String>, GridSheetPivotTopN> topN = const {},
  GridSheetPivotSubtotalPosition rowSubtotalPosition =
      GridSheetPivotSubtotalPosition.top,
  bool repeatRowLabels = false,
  bool valuesOnRows = false,
  Map<ValueKey<String>, double> rowHeaderWidths = const {},
  double? valueColumnWidth,
  bool excludeTotalsFromSelection = false,
  Set<int> rowLevelsWithoutSubtotals = const {},
  Set<int> columnLevelsWithoutSubtotals = const {},
  bool enableRowExpansion = true,
  bool enableColumnCollapse = true,
  bool exportCollapsedGroups = false,
  Set<ValueKey<String>> hiddenFields = const {},
  bool enableLineResize = false,
  bool wrapText = false,
  bool wrapRowLabels = false,
  bool rowHeadersInSeparateColumns = false,
  bool showColumnHeaderTitles = false,
  bool boldRowLabels = false,
  TextAlign bandTitleAlign = TextAlign.center,
})
```

Every option is optional, so later releases can add options without breaking
this constructor. It is immutable, with value equality and `copyWith`.

| Option | Default | Meaning |
| --- | --- | --- |
| `rowFields` | `[]` | Row fields, outermost first. One line per group, nested. Empty means a single Grand Total line, as in Excel. |
| `columnFields` | `[]` | Column fields, outermost first. One column per bucket (and per value), under stacked headers. Empty means the values appear once per line, as their grand total. |
| `values` | `[]` | What's computed where a line and a column meet. **At least one is needed** for the pivot to show. |
| `showRowGrandTotal` | `true` | A **Grand Total column** at the right: each line's value over all column buckets. |
| `showColumnGrandTotal` | `true` | A **Grand Total line** at the bottom: each column's value over all row groups. |
| `showRowSubtotals` | `true` | With 2+ row fields, an outer group's line shows its subtotals. When `false`, it shows only its label. |
| `showColumnSubtotals` | `true` | With 2+ column fields, each outer bucket gets a **Total** column after its inner buckets, inside its header band. |
| `showRowAverage` | `false` | An **Average column** at the right, before the Grand Total: an average of each line across its buckets (see How averages are computed). |
| `showColumnAverage` | `false` | An **Average line** at the bottom, above the Grand Total: an average of each column across the outermost row groups (see How averages are computed). |
| `maxColumns` | `500` | The most bucket and subtotal columns shown (must be ≥ 1). Beyond it, the first ones in sort order are shown, and the cut is reported through `onError`. Totals and averages still count every bucket. |
| `showRowItemsWithNoData` | `false` | Every item of every row field under every parent, even with no rows there — including items the grid's filters or search removed. Their cells and totals are empty. Lines a pivot filter hides stay hidden. See [Items with no data](#items-with-no-data). |
| `showColumnItemsWithNoData` | `false` | The same for the column fields: every item as a column. `maxColumns` still caps them. |
| `fieldItems` | `{}` | Items a field always shows, by column key, even when no row has them — e.g. all 12 months. |
| `topN` | `{}` | Top N / Bottom N, by field column key — see [Top N / Bottom N](#top-n--bottom-n). |
| `rowSubtotalPosition` | `top` | Where an expanded group's subtotals show: on its own line (`top`), or on a "EU Total" line below its inner groups (`bottom`). See [Layout](#layout-subtotals-repeated-labels-values-on-rows). |
| `repeatRowLabels` | `false` | With `rowHeadersInSeparateColumns`, every line repeats its outer groups' labels. |
| `valuesOnRows` | `false` | Several values as rows instead of columns: one line per value under each group. |
| `expandedByDefault` | `true` | Whether row groups start expanded. |
| `conditionalFormatRules` | `[]` | Conditional formatting for pivot cells. See [Formatting](#formatting). |
| `rowsPerPage` | `null` | Pages the pivot's lines with a pagination bar (apart from the table's `rowsPerPage`): the built-in one or `GridSheetPivot.paginationBuilder`'s, placed among the bars as `configuration.layout` says (below the `bottomBarBuilder`'s bar by default). The Grand Total and Average lines stay in view on every page; when the lines no longer reach the current page, the pivot starts over on page 1. `null`: no paging. |
| `showBlanksAsEmpty` | `false` | Blank field values show as empty labels instead of "(Blanks)". Display only: `lines`, `columns` and filters keep the blanks text. |
| `rowHeaderWidths` | `{}` | The row labels column's width by row field (column key): the widest of those given. Unset, the row fields' own columns' widths. A resize or `pivotConfig.setColumnWidths` wins. |
| `valueColumnWidth` | `null` | Every value column's width. Unset, each is as wide as its value's source column. A resize or `pivotConfig.setColumnWidths` wins. |
| `excludeTotalsFromSelection` | `false` | Totals can't be selected — the Grand Total and Average lines, subtotal lines, and the subtotal, Average and Grand Total columns — by a tap, a line or column selection, select all or the selection API. A selected line or column highlights only its other cells. |
| `rowLevelsWithoutSubtotals` | `{}` | Row field levels (0 the outermost) whose groups show no subtotals even with `showRowSubtotals`: their lines show only their labels. |
| `columnLevelsWithoutSubtotals` | `{}` | Column field levels (0 the outermost) whose buckets get no subtotal columns even with `showColumnSubtotals`. |
| `enableRowExpansion` | `true` | Row groups can be collapsed and expanded. `false`: every group expanded, no chevron, and `pivotConfig.expand` / `collapse` do nothing. |
| `enableColumnCollapse` | `true` | An outer column bucket's band can be collapsed to its subtotals. `false`: every band expanded, no chevron. |
| `exportCollapsedGroups` | `false` | `pivotConfig.toMaps` and `toCsv` also write the lines collapsed groups hide (as `allLines`), and `pivotConfig.formatting.styles()` gives their conditional formats. Off, they write the lines shown. |
| `hiddenFields` | `{}` | Row and column fields (by column key) that group the pivot without showing: their labels show nowhere (screen, exports, `pivotConfig.filters.valuesOf`) and can't be filtered on. A hidden row field's groups get no line of their own. With every row field hidden, the innermost field's groups stay the lines, and the row labels column goes (on screen and in exports). |
| `enableLineResize` | `false` | The user can drag the pivot's line heights. A dragged height lasts across rebuilds (a filter, a sort, an expansion) by line; new data clears it. |
| `wrapText` | `false` | Row labels and values wrap onto more lines; each line is as tall as its tallest cell. A dragged height (`enableLineResize`) wins. |
| `wrapRowLabels` | `false` | Only the row labels wrap (with `wrapText` off); lines grow to fit the labels. |
| `rowHeadersInSeparateColumns` | `false` | With two or more row fields shown, each gets a pinned label column of its own (Excel's tabular form) instead of one indented column (compact form). Keys: `GridSheetPivotColumn.rowLabelsKeyAt(level)`; `pivotConfig.rowLabelKeys` lists them. |
| `showColumnHeaderTitles` | `false` | The bands above the row labels show the column fields' titles, one band row per column field (`Year` over `Quarter`). |
| `boldRowLabels` | `false` | Every row label in bold. Off, only the summary lines', the outer groups' and their "Total" lines' labels are. |
| `bandTitleAlign` | `TextAlign.center` | Where the value columns' bands put their titles, e.g. `TextAlign.start` to line up with the row labels. The column fields' title bands stay centered. |

#### Items with no data

```dart
GridSheetPivotConfiguration(
  rowFields: [regionField, productField],
  columnFields: [monthField],            // month bucketer on a date column
  values: [GridSheetAggregateSpec.sum(amountKey)],
  showRowItemsWithNoData: true,          // every product under every region
  fieldItems: {
    dateKey: [for (var m = 1; m <= 12; m++) DateTime(2025, m)],
  },
)
```

- `fieldItems` values are cell values, bucketed as the field buckets them
  (one date per month for a month bucketer) and ordered by the field's
  sort. A custom bucketer that reads other columns of the row sees an empty
  row for them.
- An item with no data shows empty cells and totals, not 0.
- The Average line counts empty lines (as 0 for a sum or a count), so
  "per product" divides by every product.
- Server pivots (`onPivotRequest`) show what the server returns; these
  options don't add items there.

#### Layout: subtotals, repeated labels, values on rows

```dart
GridSheetPivotConfiguration(
  rowFields: [regionField, productField],
  values: [
    GridSheetAggregateSpec.sum(amountKey),
    GridSheetAggregateSpec.count(amountKey),
  ],
  rowSubtotalPosition: GridSheetPivotSubtotalPosition.bottom,
  rowHeadersInSeparateColumns: true,
  repeatRowLabels: true,
  valuesOnRows: true,
)
```

**Subtotals at the bottom** (`rowSubtotalPosition: bottom`): an expanded
group's line shows only its label, and an "EU Total" line follows its inner
groups with the group's values (`GridSheetPivotLine.isSubtotal`, key
`<group key>#total`). A collapsed group shows its values on its own line.
Only where subtotals show (`showRowSubtotals`, `rowLevelsWithoutSubtotals`).

| Top (default) | Bottom |
| --- | --- |
| **EU** 350 · A 300 · B 50 | **EU** · A 300 · B 50 · **EU Total** 350 |

**Repeated labels** (`repeatRowLabels`, with `rowHeadersInSeparateColumns`):
each line shows its outer groups' labels in their columns (`EU | B`), not
only the outer group's own line (`   | B`), so every line reads on its own,
for example when copied.

**Values on rows** (`valuesOnRows`, two or more values): each line is
followed by one line per value, labelled with it ("Sum", "Count"), and the
line itself shows only its label. The columns are the column buckets only,
without a value level.

- A value line's `GridSheetPivotLine.value` is its value; its key is
  `<line key>#value=<value id>`. `pivotConfig.value`, `textAt`, `rowsAt`
  and the exports read it as the line's value.
- Each value line formats with its own value (`formatter`, `showAs`,
  decimals).
- In separate columns, a value line's label shows in the last label
  column.
- `pivotConfig.columns` lists the first value's columns: a pivot filter or
  sort on a value column reads the first value.
- With bottom subtotals, the value lines go under the Total line.

#### Top N / Bottom N

```dart
GridSheetPivotConfiguration(
  rowFields: [regionField, productField],
  values: [GridSheetAggregateSpec.sum(revenueKey)],
  topN: {
    // The top 10 products of each region by revenue.
    productKey: GridSheetPivotTopN(10,
        by: GridSheetAggregateSpec.sum(revenueKey)),
  },
)
```

- Works on any row or column field, ranking the items within each parent.
  `bottom: true` keeps the smallest instead.
- `by` is the value items are ranked by. It doesn't need to be shown (rank
  by units while showing revenue). Calculated values aren't supported.
- Like a filter, it removes the other items' rows: subtotals and grand
  totals add up only what's shown.
- Ties at the cut all show, so a top 2 can show 3 items. Items without a
  value never count.
- It applies after the pivot's filters ("top 2 of the products the label
  filter keeps"). Items with no data are dropped. Server pivots ignore it.

**How totals are computed.** A grand total or subtotal is computed from the
**rows** with the value's own aggregator, not by adding up the cells. That
makes it correct for averages, minimums and maximums too: the average of a
total is the average of all its rows.

**How averages are computed** (the Average column and line), by aggregator:

| Value | Average column / line |
| --- | --- |
| `average` | The true average of the rows covered (as its Grand Total), never an average of averages. |
| `sum`, `count`, `distinctCount`, `countNumbers` | The mean per column bucket / per row group; an empty one counts as **0**, so "per month" divides by every month. |
| `min`, `max`, `distinct`, `median`, `stdDev`, `variance`, `product`, `first`, `last`, calculated values | Empty: an average of them means nothing. |
| Your own aggregator | The mean of the values shown. |

### Fields: GridSheetGroupDescriptor

A field groups rows by one column. The same type is used by row grouping, so
everything below works in both.

```dart
// By exact value (the default bucketer); groups in first-appearance order.
GridSheetGroupDescriptor(columnKey: regionKey)

// Sorted by value, with a title for the row-labels header.
GridSheetGroupDescriptor(
  columnKey: regionKey,
  title: 'Region',
  sort: const GridSheetGroupSort.value(),
)

// Dates by year / quarter / month / day (sorted chronologically).
GridSheetGroupDescriptor.date(dateKey, GridSheetGroupDatePart.quarter)

// Numbers by range: < 0, 0 – 100, 100 – 500, ≥ 500.
GridSheetGroupDescriptor.range(amountKey, [0, 100, 500])
```

| Member | Meaning |
| --- | --- |
| `columnKey` | The grouped column. Fields naming an unknown column are ignored. |
| `bucketer` | Decides each row's group (see below). Default: `GridSheetGroupValueBucketer()`. |
| `sort` | How sibling groups are ordered. Default: `GridSheetGroupSort.firstAppearance()`. |
| `title` | Shown in the row-labels header. Row field titles are joined with ` / `, and the column's own title is used when this is null. |

#### Bucketers

| Bucketer | Groups by | Label example |
| --- | --- | --- |
| `GridSheetGroupValueBucketer` | Exact value. Strings are trimmed; `1` and `1.0` share a group. | `EU` |
| `GridSheetGroupDateBucketer(part)` | `DateTime` or ISO-8601 text by `year`, `quarter`, `month`, `day`. | `2024`, `Q1 2024`, `Jan 2024`, `2024-01-31` |
| `GridSheetGroupRangeBucketer(boundaries, labels:)` | Numeric ranges; each includes its lower bound. | `0 – 100`, `≥ 500` |
| `GridSheetGroupCustomBucketer((value, row) => bucket)` | Your function. Create it once, never inline in `build()`. | anything |

Blank values, or values a built-in bucketer can't read, fall into one group
labelled `GridSheetConfiguration.blanksText` (`(Blanks)`).

#### Group sorting (`GridSheetGroupSort`)

| Constructor | Order |
| --- | --- |
| `.firstAppearance()` | The order the groups' first rows appear in (the grid's current sort). The default. |
| `.value({direction = asc})` | By the groups' values; blanks last. |
| `.count({direction = desc})` | By number of rows. |
| `.aggregate(id, {direction = desc})` | By an aggregate's value, e.g. `'sum:amount'`. In a pivot, a row group sorts by its line total and a column bucket by its column total. |
| `.custom(comparator)` | By your comparator over `GridSheetGroupSortEntry` (`label`, `sortValue`, `count`, `aggregate(id)`). |

The user can also re-sort the row groups by tapping a header. See
[Sorting](#sorting).

### Values: GridSheetAggregateSpec

```dart
GridSheetAggregateSpec.sum(amountKey)              // id 'sum:amount', label 'Sum'
GridSheetAggregateSpec.count(productKey)           // non-blank values
GridSheetAggregateSpec.distinctCount(customerKey) // distinct values, a number
GridSheetAggregateSpec.median(amountKey)           // also stdDev, variance (sample, n - 1)
GridSheetAggregateSpec.countNumbers(amountKey)     // numeric values only (COUNT; count is COUNTA)
GridSheetAggregateSpec.product(amountKey)
GridSheetAggregateSpec.first(statusKey)            // first / last non-blank, in row order
GridSheetAggregateSpec.average(amountKey)          // id 'avg:amount'
GridSheetAggregateSpec.min(amountKey)
GridSheetAggregateSpec.max(amountKey, label: 'Highest')
GridSheetAggregateSpec(columnKey: k, aggregator: myAggregator)
```

| Member | Meaning |
| --- | --- |
| `columnKey` | The summarized column. Values naming an unknown column are ignored. |
| `aggregator` | `GridSheetAggregators.sum` / `count` / `countNumbers` / `distinctCount` / `average` / `median` / `stdDev` / `variance` / `min` / `max` / `product` / `first` / `last` / `distinct`, or your own `GridSheetAggregator` (e.g. `GridSheetCustomAggregator`). |
| `label` | Overrides the aggregator's label in headers. |
| `formatter` | `(value) => text`: the value's text your own way (currency, %, separators). Display only; sorting, filters and exports read the value. Never called for an empty cell. |
| `showAs` | How the value shows — see [Show values as](#show-values-as). Default `GridSheetPivotShowAs.value`. |
| `id` | `'<aggregator id>:<column key>'`, e.g. `sum:amount`, plus `:<showAs>` when `showAs` isn't `value`. This is the key of a value everywhere: sorting, server cells. |

#### Numbers stored as text

Sums, averages and the other numeric values read plain numbers, including
text like `"20"`. Text such as `"1,234"` or `"$5"` isn't a plain number (in
some locales `1,234` means 1.234), so it's read with the column's parser:

```dart
gridManager.columns.setParser(amountKey,
    (text, {required parsed, required row, required column}) =>
        num.tryParse(text.replaceAll(',', '').replaceAll('\$', '')) ?? parsed);
```

The pivot recomputes when a parser is set or cleared. Text that still isn't
a number is left out of sums and averages but counted by `count`, and the
pivot reports it once per column through `onError`, as a notice: for
example `2 text values in "Amount" aren't numbers and were left out of the
pivot's sums and averages …`.

#### Calculated values

A value computed from other values of the same cell, such as a margin:

```dart
GridSheetAggregateSpec.calculated(
  name: 'margin',                       // id 'calc:margin'
  label: 'Margin',
  inputs: const [
    GridSheetAggregateSpec.sum(profitKey),
    GridSheetAggregateSpec.sum(revenueKey),
  ],
  calculate: (v) => v[0] is num && v[1] is num && v[1] != 0
      ? (v[0] as num) / (v[1] as num)
      : null,
  formatter: (v) => '${((v as num) * 100).toStringAsFixed(1)}%',
)
```

- The inputs are computed over the cell's rows. A total's inputs are
  computed over all of the total's rows, so a total margin is the ratio of
  the total sums, never a sum or an average of the cells' margins.
- `calculate` gets the inputs' values in order (`null` for an empty one).
  It returns the cell's value, or `null` for an empty cell. It isn't
  called when every input is empty, and an infinite or NaN result shows
  empty.
- The inputs aren't shown unless you add them as values too.
- `name` identifies the value: the pivot recomputes when the name or the
  inputs change, not when only `calculate` does. Rename it to change the
  formula.
- `showAs` and `formatter` work as on any value. The Average line and
  column are empty for it.
- An input naming an unknown column drops the value. Group rows ignore
  calculated values.
- With `onPivotRequest`, the server returns the inputs' values (by their
  ids, e.g. `sum:profit`); the pivot does the calculation.

#### Show values as

Set `showAs` on a value to show it relative to other cells. Add the same
value twice to show both the amount and its share (their ids differ:
`sum:amount` and `sum:amount:percentOfGrandTotal`).

```dart
values: [
  GridSheetAggregateSpec.sum(amountKey,
      formatter: (v) => '\$${(v as num).toStringAsFixed(2)}'),
  GridSheetAggregateSpec.sum(amountKey,
      label: '% of total', showAs: GridSheetPivotShowAs.percentOfGrandTotal),
],
```

| `GridSheetPivotShowAs` | Shows |
| --- | --- |
| `value` | The computed value (default). |
| `percentOfGrandTotal` | ÷ the whole pivot's grand total. |
| `percentOfRowTotal` | ÷ the line's grand total. |
| `percentOfColumnTotal` | ÷ the column's grand total. |
| `percentOfParentRowTotal` | ÷ the parent row group's value in the same column (the Grand Total line for a top-level group). |
| `differenceFromPrevious` | − the previous column bucket (same parent). Empty for the first bucket and total columns. |
| `percentDifferenceFromPrevious` | (value − previous) ÷ previous. Empty when the previous is empty or 0. |
| `runningTotal` | Sum of the buckets up to this one (same parent). Empty for total columns. |
| `rank` | Rank among sibling row groups in the column, 1 = largest; ties share a rank. |

Percentages are fractions (`0.25`) in the API and exports, shown as `25.00%`
unless a `formatter` is set. The Average line and column are empty for any
option but `value`.

Numbers are read the same way as everywhere else in the grid: `.` as the
decimal point and no thousands separators.

### Rows from a server: onPivotRequest

With `serverSidePagination` or `infiniteScroll`, the grid holds only a page
of rows, so it can't summarize them itself. Set `GridSheetPivot.onPivotRequest`
and the **server** summarizes all of them, while the grid lays them out,
sorts, expands, totals the averages and exports just as for client rows.

```dart
final Future<GridSheetPivotData> Function(GridSheetPivotRequest request)? onPivotRequest;
```

It is ignored when the rows are on the client.

#### When the grid asks

| Triggers a request | Doesn't |
| --- | --- |
| The pivot starts showing | Showing/hiding totals, subtotals, averages |
| `rowFields`, `columnFields` or `values` change | `maxColumns`, `expandedByDefault` |
| Filters or search change (after the grid's server-filter debounce) | Sorting, expanding, collapsing |
| `gridManager.reload()` | Switching to the table and back without changes |

- **Requests are made after the frame**, so `onPivotRequest` may set state.
- **Only the latest request's answer is kept.** An older one that arrives
  late is dropped.
- **While it runs**, the grid shows `GridSheet.loadingIndicator` (if set)
  over the previous values. It shows the empty layout if there are no
  previous values yet.
- **On failure**, the error is reported to `onError`
  (`GridSheetErrorSource.pivot`) and the previous values stay. The same
  query isn't retried automatically; `reload()` retries it.

#### GridSheetPivotRequest

| Member | Description |
| --- | --- |
| `GridSheetPivotConfiguration configuration` | The fields and values. Read each field's `columnKey`, `bucketer` (e.g. `GridSheetGroupDateBucketer.part`, `GridSheetGroupRangeBucketer.boundaries`) and the values' `id`. |
| `Map<String, List<dynamic>> filters` | Active filters by column **name**, as in `GridSheetPageRequest`. |
| `Map<String, GridSheetFilterComparison> filterComparisons` | As in `GridSheetPageRequest`. |
| `List<dynamic> searchItems`, `bool searchExactMatch`, `bool searchSmartSyntax` | The search, as in `GridSheetPageRequest`. |
| `GridSheetManager gridManager` | The grid. |
| `groupingSets` | Every grouping the grid needs (see below). |

`groupingSets` is a `List<GridSheetPivotGroupingSet>`, each a
`({List<GridSheetGroupDescriptor> rowFields, List<GridSheetGroupDescriptor> columnFields})`
record. The list has every leading part of the row fields (none, the first, the
first two, …) combined with every leading part of the column fields. That is
SQL's:

```sql
GROUP BY ROLLUP(row1, row2, ...), ROLLUP(col1, col2, ...)
```

With rowFields `[region, product]` and columnFields `[year]`:

| rowFields | columnFields | gives |
| --- | --- | --- |
| – | – | the overall grand total |
| – | year | the Grand Total line's cells |
| region | – | each region's Grand Total column |
| region | year | each region's cells |
| region, product | – | each product line's Grand Total column |
| region, product | year | each product line's cells |

The grid needs **one cell per group of every set**. A missing one shows as
empty.

#### GridSheetPivotData and GridSheetPivotCellData

```dart
const GridSheetPivotData({required List<GridSheetPivotCellData> cells});

const GridSheetPivotCellData({
  List<Object?> rowGroupKeys = const [],    // one per row field, outermost first
  List<Object?> columnGroupKeys = const [], // one per column field, outermost first
  required Map<String, Object?> values, // by GridSheetAggregateSpec.id
});
```

**Each value must be computed over the group's rows.** Totals are not
summed from cells, so averages, minimums and maximums come out right.

**Keys.** A key is **any value in the group**. The grid buckets it with the
field's own bucketer, exactly as it would a row's value. Labels, sorting and
group ids therefore match a client pivot, and expansion state carries over.

| Field | Return as the key |
| --- | --- |
| By value | The value (`'EU'`); `null` for the blank group. |
| By date part | Any date in the period, e.g. its first day: `date_trunc('quarter', order_date)` → `DateTime` or ISO text. |
| By range | Any number in the range, e.g. its lower bound. |
| Custom bucketer reading other columns | A `GridSheetGroupBucket(id:, label:, sortValue:)`. The grid can't run the bucketer without the row, so it falls back to grouping by the key's value. |

You can return a `GridSheetGroupBucket` for any field to set the id, label and
sort value yourself.

Other rules:

- **Order:** cells can come in any order. Groups whose field sorts by
  `firstAppearance` show in the order they first appear in `cells`.
- **Count sort:** row counts aren't sent, so `GridSheetGroupSort.count`
  keeps the server's order. Sort by an aggregate (e.g. a count value)
  instead.
- **Ignored:** cells with more keys than fields, and value ids that aren't
  in the configuration.

#### Example: SQL

```sql
SELECT region,
       date_trunc('year', order_date) AS year,
       SUM(amount) AS sum_amount
FROM orders
WHERE ...filters from request.filters...
GROUP BY ROLLUP(region), ROLLUP(date_trunc('year', order_date));
```

```dart
onPivotRequest: (request) async {
  final result = await api.pivot(request); // runs the query above
  return GridSheetPivotData(cells: [
    for (final r in result)
      GridSheetPivotCellData(
        // In a ROLLUP, NULL marks "all", so leave rolled-up fields out. Use
        // SQL's GROUPING() to tell a rolled-up NULL from a blank value.
        rowGroupKeys: [if (!r.regionRolledUp) r.region],
        columnGroupKeys: [if (!r.yearRolledUp) r.year],
        values: {'sum:amount': r.sumAmount},
      ),
  ]);
},
```

#### Example: any backend (one query per grouping set)

```dart
onPivotRequest: (request) async {
  final cells = <GridSheetPivotCellData>[];
  for (final set in request.groupingSets) {
    final groups = await api.groupBy(
      fields: [...set.rowFields, ...set.columnFields].map((f) => f.columnKey.value),
      values: request.configuration.values.map((v) => v.id),
      filters: request.filters,
    );
    for (final g in groups) {
      cells.add(GridSheetPivotCellData(
        rowGroupKeys: g.keys.sublist(0, set.rowFields.length),
        columnGroupKeys: g.keys.sublist(set.rowFields.length),
        values: g.values,
      ));
    }
  }
  return GridSheetPivotData(cells: cells);
},
```

#### Drill-down on a server pivot

`pivotConfig.rowsAt` is empty because the rows are on the server. Use the
cell's group keys instead (`pivotConfig.groupKeysAt`): they are exactly what
the server returned for that cell.

```dart
onCellsSelected: (event) async {
  if (event.cells.length != 1) return;
  final cell = event.cells.single;
  final pivot = event.gridManager.pivotConfig;
  final keys = pivot.groupKeysAt(cell.rowKey, cell.columnKey);
  final orders = await api.ordersWhere(
    rowFields: pivot.rowFields, rowGroupKeys: keys.rowGroupKeys,
    columnFields: pivot.columnFields, columnGroupKeys: keys.columnGroupKeys,
  );
  showOrdersDialog(orders);
},
```

---

## Behavior

### What the table shows

#### Columns

From left to right:

1. **Row labels.** Its header is the row field titles (or `Row Labels`), also in exports. Its
   key is `GridSheetPivotColumn.rowLabelsKey`.
2. **Bucket columns**, depth-first. With nested column fields, an outer
   bucket's **Total** (subtotal) columns follow its inner buckets inside its
   band.
3. **Average** columns (`showRowAverage`, with column fields).
4. **Grand Total** columns (`showRowGrandTotal`, or always when there are no
   column fields).

With **one** value, a column's title is its bucket label (`Q3`, under the
band `2025`). With **several** values, each bucket gets one column per value,
titled `Sum of Amount`, under the bucket's labels.

A header, band label (bucket, Total, Grand Total, column field title) or
row labels title too long for its width is cut with an ellipsis and shows
its whole text in a tooltip on hover or long-press. Titles that fit get no
tooltip.

#### Lines

From top to bottom:

1. **Row groups**, nested by the row fields, following expansion.
2. **Average** line (`showColumnAverage`, with row fields).
3. **Grand Total** line (`showColumnGrandTotal`, or always when there are no
   row fields).

The summary lines stay pinned at the bottom.

#### Cells

- An empty cell (no rows to aggregate) shows nothing; `blanksText` labels blank row and column field values only.
- Whole doubles show without decimals, and other doubles with up to 2
  decimals.
- Outer group and summary lines show in bold.

### Interactions

#### Expanding row groups

A row group with inner groups has a chevron: tap it to expand or collapse
the group. The same can be done through the API (`expand`, `collapse`,
`expandAll`, `collapseAll`). Expansion state is kept by group id, so it
survives edits, filters and re-sorting.

#### Sorting

Double-tap a header to sort the row groups by that column, within each
level: ascending, then descending, then back to the fields' own order. The
table's sort icon shows the direction. (A single tap selects the column,
with `enableColumnSelection`.)

- The row-labels header sorts by label.
- Empty values go last in both directions.
- Grand Total and Average lines stay at the bottom.

Sorting is done in the grid: a server pivot isn't requested again for it.
The pivot's sort is `gridManager.pivotConfig.sorting`, the same
`GridSheetSortingAPI` as a table's, keyed by pivot column key.
(`gridManager.sorting` sorts the source rows, which a pivot doesn't show in
order.)

```dart
final sorting = gridManager.pivotConfig.sorting;
await sorting.sortBy(columnKey);                        // asc, or desc if already asc
await sorting.sortBy(columnKey, direction: GridSheetSortDirection.desc);
await sorting.sortBy(GridSheetPivotColumn.rowLabelsKey); // by label
sorting.keys;      // List<GridSheetSortState>, in priority order
await sorting.clear();
```

#### Collapsing column bands

With nested column fields and `showColumnSubtotals`, tap an outer band (e.g.
`2024`) to collapse it to its **Total** column, and tap again to expand it.
With `showColumnHeaderRow: false` the pivot's column bands (and the value
columns' titles) don't show; the columns, their values and a collapsed
band's state stay as they are.

#### Drill-down

With `enableCellSelection`, select a value or a row label, and read what's
behind it in `onCellsSelected`: its fields and their values, and its rows.

```dart
onCellsSelected: (event) {
  if (event.cells.length != 1) return;
  final cell = event.cells.single;
  final pivot = event.gridManager.pivotConfig;
  // What the row and column headers say about the cell, by column name.
  final fields = pivot.fieldValuesAt(cell.rowKey, cell.columnKey);
  fields.rowFields;    // {'REGION': 'Europe', 'CATEGORY': 'Hardware'}
  fields.columnFields; // {'ORDER_DATE': 'Q1 2024'}
  // The source rows behind it.
  final orders = pivot.rowsAt(cell.rowKey, cell.columnKey);
  showOrdersDialog(fields, orders);
},
```

`event.data` lists the same fields too: besides each selected column's
values, every row and column field of the selected cells, by column name,
with their labels (`{'REGION': ['Europe'], 'ORDER_DATE': ['Q1 2024'], ...}`).
A subtotal line or column has only its outer fields; the Grand Total and
Average lines and the total and average columns have none. A masked field
shows the mask.

A cell's row key is its line's key, its column key the pivot column's key
(`GridSheetPivotColumn.rowLabelsKey` for a row label, which gives all of the
line's rows). On a server pivot, `rowsAt` is empty: see
[Drill-down on a server pivot](#drill-down-on-a-server-pivot).
`fieldValuesAt` works there too.

### Snapshots

`gridManager.snapshots.create()` also captures the pivot's state
(`GridSheetSnapshot.pivot`, a `GridSheetPivotSnapshot`), and
`gridManager.pivotConfig.createSnapshot()` captures it alone:

| `GridSheetPivotSnapshot` | |
| --- | --- |
| `configuration` | Fields, values, totals and format rules. |
| `sortKeys` | The pivot's sort (`pivotConfig.sorting.keys`). |
| `filters`, `filterComparisons`, `conditions` | The pivot's own filters (`pivotConfig.filters`). |
| `toggledLineKeys` | Row groups whose expansion differs from `expandedByDefault`. |
| `columnWidths` | Widths set by the user or the API. |
| `hiddenColumnKeys` | Hidden pivot columns. |

`snapshots.restore(snapshot)` (or `pivotConfig.restoreSnapshot`) brings them
back, so the pivot shows as it was. A snapshot whose `pivot` is `null` (e.g.
built by hand) leaves it as it is. The selection isn't captured, the same as
a table's.

### Errors and limits

| Situation | Behavior |
| --- | --- |
| No values / server rows without `onPivotRequest` | The table shows; reported once through `onError`. |
| A field or value naming an unknown column | Ignored. |
| More bucket columns than `maxColumns` | The first `maxColumns` show; `isTruncated` is `true`; reported once. Totals still count everything. |
| `onPivotRequest` throws | Reported; previous values stay. |
| Editing in the pivot | Not possible: the pivot is read-only. |

Cost on the client: one grouping pass per row group over that group's rows,
O(rows × row levels × column levels). The result is cached until the rows,
their values, filters, columns or configuration change.

---

## Runtime API

A `GridSheetPivot`'s manager is a `GridSheetManager`, obtained as for any
grid: `onLoaded: (event) => gridManager = event.gridManager`, a
`GlobalKey<GridSheetState>`, or any event's `gridManager`.

### The grid's facets on a pivot

| Facet | On a `GridSheetPivot` |
| --- | --- |
| `filters`, `search`, `sorting` | The **source rows**, as on a table; the pivot is computed again from the rows that pass. `gridManager.filters.add({categoryKey: ['Hardware']})` summarizes Hardware orders only. |
| `selection` | The **pivot's** selection (the same as `pivotConfig.selection`): line keys and pivot column keys. |
| `pagination` | The pivot's pages (`GridSheetPivotConfiguration.rowsPerPage`). |
| `cells`, `rows`, `data` | The source rows (for example `cells.update` changes a value the pivot summarizes). |
| `loading`, `reload`, `snapshots`, `config` | As on a table. |
| `pivotConfig` | Everything about the pivot itself: below. |

On a plain `GridSheet`, `pivotConfig.isActive` is `false` and its reads return
nothing.

### `gridManager.pivotConfig`

A `GridSheetPivotAPI`. Changes made here replace
`GridSheetPivot.pivotConfiguration` until the parent passes a **different**
one. Pass the configuration once (e.g. a `final` field) and drive later
changes through this API. Reads return empty results while `isActive` is
`false`.

### Configuration

| Member | Description |
| --- | --- |
| `GridSheetPivotConfiguration? configuration` | The current configuration. |
| `rowFields`, `columnFields`, `values` | Its row fields, column fields and values (empty with no configuration). |
| `bool isActive` | Whether the pivot shows: a configuration with a value is set, and the rows are on the client or `onPivotRequest` is set. |
| `void setConfiguration(GridSheetPivotConfiguration? c)` | Replaces the whole configuration; `null` removes it. |
| `void setRowFields(List<GridSheetGroupDescriptor> rowFields)` | Replaces the row fields. |
| `void setColumnFields(List<GridSheetGroupDescriptor> columnFields)` | Replaces the column fields. |
| `void setValues(List<GridSheetAggregateSpec> values)` | Replaces the values. |

```dart
final pivot = gridManager.pivotConfig;
pivot.setColumnFields([GridSheetGroupDescriptor.date(dateKey, GridSheetGroupDatePart.quarter)]);
pivot.setConfiguration(pivot.configuration!.copyWith(showRowAverage: true));
```

### Reading

| Member | Description |
| --- | --- |
| `List<GridSheetPivotColumn> columns` | The value columns, left to right (after the row labels). |
| `List<GridSheetPivotLine> lines` | The lines shown, top to bottom, following expansion and sorting. |
| `bool isTruncated` | Whether column buckets were cut at `maxColumns`. |
| `Object? value(ValueKey<String> lineKey, ValueKey<String> columnKey)` | The value at a line and column, as computed (not formatted); `null` when empty. |
| `List<GridSheetRow> rowsAt(ValueKey<String> lineKey, ValueKey<String> columnKey)` | The source rows behind a value, in the grid's row order. With `rowLabelsKey`: all of the line's rows. Empty for the Average line, for unknown cells and **always for a server pivot**. |
| `GridSheetPivotGroupKeys groupKeysAt(ValueKey<String> lineKey, ValueKey<String> columnKey)` — a `({rowGroupKeys, columnGroupKeys})` record | The group keys behind a value, outermost first. For a server pivot, these are the keys the server returned; on the client, each group's value (its bucket's sort value, e.g. `'2024-Q1'` for a quarter). Empty for summary lines and columns. |
| `GridSheetPivotFieldValues fieldValuesAt(ValueKey<String> lineKey, ValueKey<String> columnKey)` — a `({rowFields, columnFields})` record | The row and column fields behind a cell, by source column name, outermost first, each with the cell's group label as shown: `{'REGION': 'Europe', 'CATEGORY': 'Hardware'}` and `{'ORDER_DATE': 'Q1 2024'}`. Outer fields only for subtotals; empty for the Grand Total and Average lines and total columns. Also in `onCellsSelected`'s `event.data`. |

```dart
final eu = gridManager.pivotConfig.lines.firstWhere((l) => l.label == 'EU');
final y2024 = gridManager.pivotConfig.columns.firstWhere((c) => c.path.join() == '2024');
gridManager.pivotConfig.value(eu.key, y2024.key);   // 150
gridManager.pivotConfig.rowsAt(eu.key, y2024.key);  // the 2 EU rows of 2024
```

### Sorting

`sorting`, a `GridSheetSortingAPI` keyed by pivot column key. See
[Sorting](#sorting). The pivot's own filters (by row label or value column,
`GridSheetPivotColumn.rowLabelsKey` or a pivot column key) are `filters`, a
`GridSheetFiltersAPI`, and the filter row (`showColumnFilters`) sets them.

### Expansion

| Member | Description |
| --- | --- |
| `bool isExpanded(ValueKey<String> lineKey)` | Whether a row group shows its inner groups. |
| `void expand(List<ValueKey<String>> lineKeys)` / `collapse(...)` | Expands or collapses those groups. |
| `void expandAll()` / `collapseAll()` | Expands or collapses every group with inner groups. |

### Selection and copy

`pivotConfig.selection` is a `GridSheetSelectionAPI`, the same API as
`gridManager.selection`, but in pivot keys. A row key is a line's
`GridSheetPivotLine.key`, and a column key is a pivot column's
`GridSheetPivotColumn.key` (or `rowLabelsKey`). Its rows are the pivot's
lines: the label, then the values as shown. Its range methods
(`selectCellRange` and the others) run over the lines and columns as shown,
following expansion and sorting.

```dart
final eu = const ValueKey<String>('/region=EU');
final q1 = gridManager.pivotConfig.columns.first.key;
gridManager.pivotConfig.selection.selectCells([GridSheetCell(eu, q1)]);
gridManager.pivotConfig.selection.cellKeys; // [GridSheetCell(eu, q1)]
```

- Selection follows `GridSheetPivot.configuration`, as in a table: cells
  (`enableCellSelection`, `enableMultiSelectWithCtrl`), lines from the index
  column (`enableRowSelectionOnFirstColumnTap`) and columns from their
  headers (`enableColumnSelection`).
- `gridManager.selection` is this same selection. It's empty while the pivot
  isn't showing.
- The grid's selection events report it: `onCellsSelected`,
  `onRowsSelected` (line keys) and `onColumnsSelected` (pivot column keys),
  with the pivot's manager as `event.gridManager`.

| Member | Description |
| --- | --- |
| `GridSheetSelectionAPI selection` | The pivot's selection, as above. |
| `String selectedText({String delimiter = '\t', bool includeHeaders = false})` | The selected cells as text, like `cells.selectedText`. It has one line per line with a selected cell and one field per column with one, **both in display order**. Unselected cells in that block are empty. Values are as computed (`1234.5`); labels as shown. With `includeHeaders`, the first line holds the headers, as in `toCsv`. It only returns the text; it doesn't touch the clipboard. |
| `Future<String> copy({String delimiter = '\t', bool includeHeaders = false})` | Copies the selected cells to the system clipboard, formatted as `selectedText`, and returns the text. With nothing selected, it returns `''` and leaves the clipboard as it was. |

### Formatting

`pivotConfig.formatting` is a `GridSheetFormattingAPI`, the same API as
`gridManager.formatting` (`rules`, `add`, `setRules`, `clear`, `styles`).
Its rules are `GridSheetPivotConfiguration.conditionalFormatRules`, so they
last across recomputes, view switches and snapshots. Changing them through
the API replaces the configuration's.

**What a rule covers:**

| Rule | Covers |
| --- | --- |
| `scope: GridSheetFormatScope.cell`, `name: 'sum:amount'` (a value id) | Every column showing that value: buckets, subtotals, totals and averages. |
| `scope: GridSheetFormatScope.cell`, `name: 'pivot:label'` | The row labels. |
| `scope: GridSheetFormatScope.row` (any name) | Whole lines. |

A cell rule names a **value id** rather than a column because pivot columns
are generated from the data. One value id covers all the columns showing
that value, today's and those that appear later.

**Variables** an expression reads, besides the usual ones:

| Variable | Value |
| --- | --- |
| `_cell_value` | The value **as computed**: a number, not the formatted text. A text or date field's distinct values read as the one value (`leave == "V"`), several as the cell shows them (`"V, S"`). |
| `_column_kind` | `bucket`, `subtotal`, `grandTotal` or `average`; `null` for the row labels. Per cell. |
| `_line_kind` | `group`, `grandTotal` or `average`. |
| `_level` | A row group's nesting depth; 0 for the outermost groups and summary lines. |

```dart
await gridManager.pivotConfig.formatting.setRules([
  // Totals in bold: the Grand Total line and column.
  const GridSheetConditionalFormatRule(
    name: 'totals',
    expression: '_line_kind == "grandTotal" || _column_kind == "grandTotal"',
    textStyle: TextStyle(fontWeight: FontWeight.bold),
  ),
  // Large quarters in green.
  const GridSheetConditionalFormatRule(
    name: 'sum:amount',
    scope: GridSheetFormatScope.cell,
    expression: '_column_kind == "bucket" && _cell_value >= 5000 ? "#C8E6C9" : null',
  ),
]);
```

- Rules cover the row labels and the summary lines too, whatever the
  `conditionalFormatIncludesPinned…` settings. Pinning is the pivot's layout
  there, not the user's choice.
- `styles()` returns the pivot's styles keyed `<line key>|<pivot column key>`,
  summary lines included: the styles of the lines the exports (`toMaps`,
  `toCsv`) write. With `exportCollapsedGroups`, that includes the lines
  collapsed groups hide, evaluated with the same rules, fields and
  `_cell_total_` as if shown; without it, only the lines shown. Pair them
  for an export that keeps the conditional formats.
- Like the table's, `setRules` returns whether the rules changed, and always
  re-applies them.
- The table's own rules (`gridManager.formatting`) are separate and don't
  apply to the pivot.

### Columns

Pivot columns follow the **configured columns**:

| Pivot column | Default width | Resizable when |
| --- | --- | --- |
| A value column (bucket, subtotal, total, average) | Its value's source column's `width` | Its source column is `resizable` |
| The row labels | The widest row field's column | Any row field's column is `resizable` |

The user can drag a resizable column's edge, and widths can be set through
the API. Both are kept by pivot column key, so they last across recomputes,
view switches and snapshots, and they apply to a column that appears later.

| Member | Description |
| --- | --- |
| `Map<ValueKey<String>, double> columnWidths` | Widths set by the user or `setColumnWidths`. Columns not listed have their configured width. |
| `void setColumnWidths(Map<ValueKey<String>, double> widths)` | Sets widths, like `columns.setWidths`. A column that isn't resizable is skipped. |
| `void resetColumnWidths(List<ValueKey<String>> keys)` | Back to the configured widths. |
| `List<ValueKey<String>> hiddenColumns` | The hidden pivot columns. |
| `void hideColumns(List<ValueKey<String>> keys)` / `showColumns(...)` | Hides or shows pivot columns, kept by key. The row labels can't be hidden. Hidden columns are left out of `toMaps`, `toCsv`, `selectedText` and `copy`. |

Pivot columns can't be reordered. Their order comes from the data: buckets
in their fields' sort order, a band's Total last, then Average and Grand
Total.

### Export

| Member | Description |
| --- | --- |
| `List<Map<String, Object?>> toMaps({bool selectedOnly = false})` | One map per line shown: the row labels column's header (as on screen, e.g. `Region / Product`) → label, then each shown column's header → value. A header is the column's bands and title joined with ` / `, e.g. `2024 / Total`. Values are as computed. An outer line without subtotals has `null` values. With `selectedOnly`, only the lines and columns with a selected cell. |
| `String toCsv({bool selectedOnly = false})` | The same as CSV with a header row. Text is guarded against spreadsheet formula injection, as in `data.toCsv`. |

`gridManager.data.toCsv()` still exports the **source rows**.

### Type reference

#### GridSheetPivotColumn

| Member | Description |
| --- | --- |
| `static const rowLabelsKey` | Key of the row-labels column (`ValueKey('pivot:label')`). |
| `ValueKey<String> key` | Unique among the pivot's columns. It stays the same while its bucket and value exist, so sorting by it survives a refresh. |
| `GridSheetPivotColumnKind kind` | `bucket`, `subtotal`, `grandTotal`, `average`. |
| `List<String> path` | Header labels, outermost first (`['2025', 'Q3']`), or the summary's label. |
| `GridSheetAggregateSpec value` | The value shown. |
| `String bucketId` | The column bucket's group id (`''` for totals and averages). |

#### GridSheetPivotLine

| Member | Description |
| --- | --- |
| `ValueKey<String> key` | A row group's path key (e.g. `ValueKey('/region=EU')`), or `GridSheetPivotLine.grandTotalKey` / `averageKey`. Use it with `value`, `rowsAt`, `groupKeysAt` and expansion. |
| `GridSheetPivotLineKind kind` | `group`, `grandTotal`, `average`. |
| `String label` | The group's label, or the summary's. |
| `int level` | Nesting depth; 0 for outermost groups and summary lines. |
| `bool hasChildren` | Whether the group has inner groups. |
| `bool isExpanded` | Whether those are shown. |

#### Line keys

A row group's line key is its path:
`/<column key>=<bucket id>/<column key>=<bucket id>…`, URL-encoded. An
example is `ValueKey('/region=EU/product=A')`. Keys are the same for client
and server pivots, and they stay the same across edits, filters, sorting and
reloads. The summary lines use `GridSheetPivotLine.grandTotalKey` and
`averageKey`.

#### Public types at a glance

| Type | Kind |
| --- | --- |
| `GridSheetPivotConfiguration` | Configuration |
| `GridSheetGroupDescriptor`, `GridSheetGroupSort`, `GridSheetGroupSortEntry` | Fields (shared with row grouping) |
| `GridSheetGroupBucket`, `GridSheetGroupBucketer`, `GridSheetGroupValueBucketer`, `GridSheetGroupRangeBucketer`, `GridSheetGroupDateBucketer`, `GridSheetGroupCustomBucketer`, `GridSheetGroupDatePart` | Bucketing (shared) |
| `GridSheetAggregateSpec`, `GridSheetAggregators`, `GridSheetAggregator` | Values (shared) |
| `GridSheetPivot` | The widget (a `GridSheet`) |
| `GridSheetPivotAPI` | `gridManager.pivotConfig` |
| `GridSheetPivotColumn`, `GridSheetPivotColumnKind`, `GridSheetPivotLine`, `GridSheetPivotLineKind` | Layout read from the API |
| `GridSheetPivotCellContext`, `GridSheetPivotCellBuilder`, `GridSheetPivotCellKind` | Custom cells (`pivotCellBuilder`) |
| `GridSheetPivotRequest`, `GridSheetPivotData`, `GridSheetPivotCellData`, `GridSheetPivotGroupingSet` | Server pivot |
| `GridSheetPivotGroupKeys` | Group keys of a value (`groupKeysAt`) |
| `GridSheetPivotFieldValues` | A cell's fields and their values (`fieldValuesAt`) |
| `GridSheetPivotSnapshot` | Pivot state in a `GridSheetSnapshot` |
| `GridSheetErrorSource.pivot` | Error source |

---

## Events

A `GridSheetPivot` has the grid's own events, with the same event types; each
event's `gridManager` is the pivot's manager. They report what the user sees:
a row key is a line's key, a column key a pivot column's key.

| Event | On a pivot |
| --- | --- |
| `onLoaded` (`GridSheetOnLoadEvent`) | The pivot is set up; keep `event.gridManager`. |
| `onCellsSelected` (`GridSheetCellsSelectedEvent`) | Pivot cells selected; see [Drill-down](#drill-down). |
| `onRowsSelected` (`GridSheetRowsSelectedEvent`) | Lines selected from the index column. |
| `onColumnsSelected` (`GridSheetColumnsSelectedEvent`) | Pivot columns selected from their headers. |
| `onColumnResized`, `onRowResized` | The user resized a pivot column or line (`enableLineResize`). |
| `onError` (`GridSheetErrorEvent`) | See below. |
| `onBeforeReload`, `onAfterReload` | Around `gridManager.reload()`. |

```dart
onRowsSelected: (event) {
  final labels = [
    for (final key in event.keys)
      event.gridManager.pivotConfig.allLines.firstWhere((l) => l.key == key).label,
  ];
},
```

### onError

A pivot problem is reported with `source: GridSheetErrorSource.pivot`:

- why the pivot can't show (once, until the configuration changes);
- a column field cut at `maxColumns`;
- a failed `onPivotRequest`.

---

## Customization

### Building a field chooser

The package has no built-in field chooser, so you can design your own and
connect it to the API. A chooser only needs to produce a
`GridSheetPivotConfiguration` and pass it to `gridManager.pivotConfig`:

```dart
PivotFieldChooser(
  fields: columns,
  configuration: gridManager.pivotConfig.configuration ?? initial,
  onChanged: (c) => setState(() => gridManager.pivotConfig.setConfiguration(c)),
)
```

A chooser modeled on Excel's PivotTable Fields pane works well:

- Let fields be dragged into Rows, Columns and Values, and give each field
  and entry a menu too, so dragging is never required.
- Let each value pick its aggregator (Sum, Count, Average, Min, Max), and
  each date field its part (Year, Quarter, Month, Day).
- Keep a field on one axis at a time.
- Decide dragging by pointer kind, not platform, which matters on the web:
  a mouse or stylus drags at once, and a finger long-presses so the panel
  still scrolls.

Pass the configuration to `GridSheetPivot.pivotConfiguration` **once** (e.g.
a `final` field), and make every later change through
`gridManager.pivotConfig`. A new configuration passed by the parent replaces
changes made through the API.

### Custom cells: pivotCellBuilder

`GridSheetPivot.pivotCellBuilder` builds a cell's content from a
`GridSheetPivotCellContext`: its `kind` (`rowLabel` or `value`), `line`,
`column`, `field`, raw `value`, shown `text`, `isTotal` and `textStyle`.
Return `null` to keep the pivot's own. A label's content replaces its text
(the indent and chevron stay); a value's replaces the cell's content.
Selection and the highlight stay the pivot's.

```dart
GridSheetPivot(
  // ...
  pivotCellBuilder: (cell) {
    if (cell.kind == GridSheetPivotCellKind.value && !cell.isTotal) {
      final amount = cell.value as num?;
      if (amount != null && amount >= 5000) {
        return Text(cell.text, style: cell.textStyle?.copyWith(color: Colors.green));
      }
    }
    return null;
  },
)
```

### Text and localization

| Constant (`GridSheetConstants`) | Default | Where |
| --- | --- | --- |
| `pivotGrandTotalText` | `Grand Total` | Grand Total column and line. |
| `pivotTotalText` | `Total` | Subtotal columns inside a band. |
| `pivotAverageText` | `Average` | Average column and line. |
| `pivotRowLabelsText` | `Row Labels` | The name of a sort by row labels. The row-labels header without field titles is `GridSheetLocalizations.pivotRowLabels`, on screen and in `toMaps`/`toCsv`. |
| `GridSheetConfiguration.blanksText` | `(Blanks)` | The blank group and empty cells. |

---

## Limitations

- **Read-only.** Cells can't be edited in the pivot; edit the rows (in a
  table on the same `GridSheetData`, or through `gridManager.cells`), and
  the pivot follows.
- **No built-in field chooser.** Build one on `gridManager.pivotConfig`;
  see [Building a field chooser](#building-a-field-chooser).
- **Pivot columns can't be reordered**; their order comes from the data.
- **At most `maxColumns` bucket columns** are shown (500 by default).
- **Server pivots**: `rowsAt` is empty (use `groupKeysAt`), and
  `GridSheetGroupSort.count` keeps the server's order.
- **The pivot's selection isn't saved** in snapshots.

---

## See also

- [Row grouping](row-grouping.md): the same fields and values, in the table
- [Selection](selection.md#pivot-selection)
- [Conditional formatting](conditional-format.md)
- [Snapshot](snapshot.md) · [Data export](export-stats.md)
