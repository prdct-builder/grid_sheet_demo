import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:grid_sheet/grid_sheet.dart';

import '../demo/demo_helpers.dart';
import '../demo/constants.dart';
import '../design_system/design_system.dart';
import '../helper/pivot_fake_server.dart';
import '../helper/pivot_field_chooser.dart';

/// Demonstrates [GridSheetPivot]: sales summarized by row fields down the
/// side and column fields across the top, with totals, subtotals and
/// averages. The "Pivot" toggle swaps it for a [GridSheet] table of the same
/// [GridSheetData], whose filters the pivot then summarizes.
///
/// Everything after the first build goes through
/// [GridSheetManager.pivotConfig]: the [PivotFieldChooser] panel (an
/// app-side widget built on the public API) and the toolbar toggles both
/// call `pivotConfig.setConfiguration`.
class PivotDemo extends StatefulWidget {
  const PivotDemo({super.key});

  @override
  State<PivotDemo> createState() => _PivotDemoState();
}

const _region = ValueKey<String>('col_region');
const _category = ValueKey<String>('col_category');
const _product = ValueKey<String>('col_product');
const _date = ValueKey<String>('col_date');
const _qty = ValueKey<String>('col_qty');
const _amount = ValueKey<String>('col_amount');

/// Sales by region › category and quarter, summing the amount: 40 lines and
/// 24 quarters, so the pivot scrolls both ways.
final _initial = GridSheetPivotConfiguration(
  rowFields: [
    GridSheetGroupDescriptor(
        columnKey: _region,
        title: 'Region',
        sort: const GridSheetGroupSort.value()),
    GridSheetGroupDescriptor(
        columnKey: _category,
        title: 'Category',
        sort: const GridSheetGroupSort.value()),
  ],
  columnFields: [
    GridSheetGroupDescriptor.date(_date, GridSheetGroupDatePart.quarter,
        title: 'Order Date'),
  ],
  values: const [GridSheetAggregateSpec.sum(_amount)],
);

/// Below this width the field chooser opens as a bottom sheet.
const _sidePanelMinWidth = 1000.0;

class _PivotDemoState extends State<PivotDemo> {
  // One grid per data source: switching makes a new grid.
  final _clientGridKey = GlobalKey<GridSheetState>();
  final _serverGridKey = GlobalKey<GridSheetState>();
  GlobalKey<GridSheetState> get _gridKey =>
      _serverRows ? _serverGridKey : _clientGridKey;

  // Whether the rows come from the (fake) server: onPageChange pages them
  // and onPivotRequest summarizes them.
  bool _serverRows = false;
  late final _backend = PivotFakeServer(_columns, _data);
  Map<String, List<dynamic>> _serverFilters = const {};
  // What a new grid starts with: the fields as they were when switching.
  GridSheetPivotConfiguration _start = _initial;
  final ValueNotifier<String> status = ValueNotifier(
    '1,500 orders by region › category and quarter — scroll both ways. Drag '
    'fields in the Pivot fields panel (Group by Month for 72 columns). Select '
    'a value to see the orders behind it, a row number to select its line, a '
    'header to select its column (double-tap to sort by it); a chevron '
    'expands a group. "Hardware only" filters the source rows through '
    'gridManager.filters, as on a table.',
  );

  bool _pivot = true;
  int _seed = 2024;

  // Options (the Options panel) set on the GridSheetPivot widget itself;
  // the rest go to pivotConfig.setConfiguration.
  bool _dataBars = false;
  bool _styledTotals = false;
  bool _wrapHeaders = false;
  bool _listening = false;
  int _changeCount = 0;
  GridSheetPivotSnapshot? _snapshot;

  late final List<GridSheetColumn> _columns = _gridColumns();
  late final List<GridSheetRow> _data = _buildRows();

  // Client rows: shared by the table and the pivot, so the table's filters,
  // search and sort are what the pivot summarizes.
  late final GridSheetData _clientData =
      GridSheetData(columns: _columns, rows: _data);

  @override
  void dispose() {
    _clientData.dispose();
    status.dispose();
    super.dispose();
  }

  // Null while the table shows.
  GridSheetPivotAPI? get _api =>
      _pivot ? _gridKey.currentState?.pivotConfig : null;

  /// The grid's configuration: [_initial] until the first change.
  GridSheetPivotConfiguration get _current => _api?.configuration ?? _initial;

  // Every change goes to the grid; setState repaints the panel and toggles.
  void _apply(GridSheetPivotConfiguration configuration) {
    _api?.setConfiguration(configuration);
    setState(() {});
  }

  void _onFieldsChanged(GridSheetPivotConfiguration configuration) {
    _apply(configuration);
    String titles(List<GridSheetGroupDescriptor> fields) => fields.isEmpty
        ? '—'
        : fields
            .map((f) =>
                f.title ??
                _columns.firstWhere((c) => c.key == f.columnKey).title)
            .join(' › ');
    status.value = 'Rows: ${titles(configuration.rowFields)} · Columns: '
        '${titles(configuration.columnFields)} · Values: '
        '${configuration.values.isEmpty ? '— (add one to see the pivot)' : configuration.values.map((v) => '${v.displayLabel} of ${_columns.firstWhere((c) => c.key == v.columnKey).title}').join(', ')}';
  }

  PivotFieldChooser _chooser(
          void Function(GridSheetPivotConfiguration) onChanged) =>
      PivotFieldChooser(
        fields: _columns,
        configuration: _current,
        onChanged: onChanged,
      );

  void _openChooserSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _chooser((c) {
              _onFieldsChanged(c);
              setSheetState(() {});
            }),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final sidePanel =
        _pivot && MediaQuery.sizeOf(context).width >= _sidePanelMinWidth;
    // One configuration for the table and the pivot. In the pivot, cells,
    // lines (from the index column) and columns (from their headers) select
    // as they do in the table.
    final configuration = GridSheetConfiguration(
      showColumnFilters: true,
      enableCellSelection: true,
      enableMultiSelectWithCtrl: true,
      enableRowSelectionOnFirstColumnTap: true,
      enableColumnSelection: true,
      serverSidePagination: _serverRows,
      rowsPerPage:
          _serverRows ? 10 : const GridSheetConfiguration().rowsPerPage,
      // Long titles (a pivot's headers and bands too) wrap onto up to 3
      // lines; the header rows grow to fit.
      headerTitleMaxLines: _wrapHeaders ? 3 : 1,
    );
    final loadingIndicator =
        _serverRows ? const Center(child: CircularProgressIndicator()) : null;
    void onError(GridSheetErrorEvent event) =>
        status.value = event.message ?? '${event.error}';
    // The same parameters as a GridSheet, plus the pivot's own: switching
    // between the two is just the widget's name.
    final Widget grid = _pivot
        ? GridSheetPivot(
            key: _gridKey,
            columns: _serverRows ? _columns : const [],
            data: _serverRows ? null : _clientData,
            styleConfiguration: _pivotStyle(context),
            scrollConfiguration: scrollConfig(context),
            configuration: configuration,
            // Passed when the pivot is made: later changes go through
            // gridManager.pivotConfig.
            pivotConfiguration: _start,
            onPageChange: _serverRows ? _backend.page : null,
            onPivotRequest: _serverRows ? _onPivotRequest : null,
            loadingIndicator: loadingIndicator,
            onError: onError,
            // The grid's own events, reporting pivot cells, lines and
            // columns.
            onCellsSelected: _showDrillDown,
            onRowsSelected: _onLinesSelected,
            onColumnsSelected: _onPivotColumnsSelected,
            // Typed pivot cells: a data bar behind each value.
            pivotCellBuilder: _dataBars ? _dataBar : null,
          )
        : GridSheet(
            key: _gridKey,
            columns: _serverRows ? _columns : const [],
            data: _serverRows ? null : _clientData,
            styleConfiguration: styleConfig(context),
            scrollConfiguration: scrollConfig(context),
            configuration: configuration,
            onPageChange: _serverRows ? _backend.page : null,
            loadingIndicator: loadingIndicator,
            onError: onError,
          );
    return FeaturePageTemplate(
      title: 'Pivot Table',
      icon: Icons.pivot_table_chart_outlined,
      status: status,
      toolbar: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DemoToolbar(
            sections: [
              DemoToggleButton(
                label: 'Pivot',
                icon: Icons.pivot_table_chart_outlined,
                color: context.accents.deepPurple,
                value: _pivot,
                onChanged: _togglePivot,
                tooltip: 'Switch between GridSheetPivot and a GridSheet table '
                    'of the same data',
              ),
              DemoToggleButton(
                label: 'Hardware only',
                icon: Icons.filter_alt_outlined,
                color: context.accents.deepPurple,
                value: _hardwareOnly,
                onChanged: _toggleHardwareOnly,
                tooltip: 'gridManager.filters.add({category: [Hardware]}) — '
                    'filters the source rows, as on a table; the pivot is '
                    'computed again from the rows that pass',
              ),
              DemoActionButton(
                label: 'Expand all',
                icon: Icons.unfold_more,
                color: context.accents.teal,
                onPressed: () => _api?.expandAll(),
                tooltip: 'gridManager.pivotConfig.expandAll()',
              ),
              DemoActionButton(
                label: 'Collapse all',
                icon: Icons.unfold_less,
                color: context.accents.teal,
                onPressed: () => _api?.collapseAll(),
                tooltip: 'gridManager.pivotConfig.collapseAll()',
              ),
              if (_pivot && !sidePanel)
                DemoActionButton(
                  label: 'Fields',
                  icon: Icons.tune,
                  color: context.accents.indigo,
                  onPressed: _openChooserSheet,
                  tooltip: 'Choose the row, column and value fields',
                ),
              DemoActionButton(
                label: 'Reset fields',
                icon: Icons.restart_alt,
                color: context.accents.indigo,
                onPressed: () {
                  _apply(_initial);
                  status.value =
                      'Back to sales by region › category and quarter.';
                },
                tooltip: 'gridManager.pivotConfig.setConfiguration(initial)',
              ),
              DemoActionButton(
                label: 'Clear sort',
                icon: Icons.sort,
                color: context.accents.teal,
                onPressed: () {
                  _api?.sorting.clear();
                  status.value = 'Row groups back in the row fields\' order.';
                },
                tooltip:
                    'gridManager.pivotConfig.sorting.clear() — tap a header to sort',
              ),
              DemoActionButton(
                label: 'Export CSV',
                icon: Icons.download_outlined,
                color: context.accents.green,
                onPressed: _exportCsv,
                tooltip: 'gridManager.pivotConfig.toCsv()',
              ),
              DemoActionButton(
                label: 'Copy selection',
                icon: Icons.copy_outlined,
                color: context.accents.green,
                onPressed: _copySelection,
                tooltip: 'gridManager.pivotConfig.copy() — select pivot cells '
                    'first',
              ),
              DemoToggleButton(
                label: 'Highlight',
                icon: Icons.format_color_fill,
                color: context.accents.orange,
                value: current.conditionalFormatRules.isNotEmpty,
                onChanged: _toggleHighlight,
                tooltip:
                    'gridManager.pivotConfig.formatting.setRules: bold totals, '
                    'large amounts in green',
              ),
              if (_pivot)
                DemoActionButton(
                  label: 'Options',
                  icon: Icons.settings_outlined,
                  color: context.accents.indigo,
                  onPressed: _openOptions,
                  tooltip: 'Every GridSheetPivotConfiguration option: layout, '
                      'fields, totals, rules, cells',
                ),
              if (_pivot)
                DemoToggleButton(
                  label: 'Highlight cell',
                  icon: Icons.ads_click,
                  color: context.accents.orange,
                  value: _api?.highlightedCell != null,
                  onChanged: _toggleCellHighlight,
                  tooltip: 'pivotConfig.highlightCell / clearHighlight: the '
                      'first group\'s first bucket',
                ),
              if (_pivot)
                DemoActionButton(
                  label:
                      _snapshot == null ? 'Save snapshot' : 'Restore snapshot',
                  icon: _snapshot == null
                      ? Icons.bookmark_add_outlined
                      : Icons.restore,
                  color: context.accents.teal,
                  onPressed: _snapshotAction,
                  tooltip: 'pivotConfig.createSnapshot() / restoreSnapshot(): '
                      'fields, sorts, filters, expansion, widths and page',
                ),
              if (_pivot)
                DemoActionButton(
                  label: 'Inspect cell',
                  icon: Icons.manage_search,
                  color: context.accents.green,
                  onPressed: _inspectCell,
                  tooltip: 'pivotConfig.headerOf, textAt, totalKindAt, '
                      'rowLabelKeys and collapsedColumns, as an export reads '
                      'them',
                ),
              _toggle(
                context,
                'Row grand total',
                Icons.view_week_outlined,
                current.showRowGrandTotal,
                (v) => current.copyWith(showRowGrandTotal: v),
                'A Grand Total column at the right (showRowGrandTotal)',
              ),
              _toggle(
                context,
                'Column grand total',
                Icons.summarize_outlined,
                current.showColumnGrandTotal,
                (v) => current.copyWith(showColumnGrandTotal: v),
                'A Grand Total line at the bottom (showColumnGrandTotal)',
              ),
              _toggle(
                context,
                'Row subtotals',
                Icons.account_tree_outlined,
                current.showRowSubtotals,
                (v) => current.copyWith(showRowSubtotals: v),
                'Values on outer row groups (showRowSubtotals)',
              ),
              _toggle(
                context,
                'Column subtotals',
                Icons.calendar_view_week,
                current.showColumnSubtotals,
                (v) => current.copyWith(showColumnSubtotals: v),
                'A Total column in each outer column group '
                    '(showColumnSubtotals)',
              ),
              _toggle(
                context,
                'Row average',
                Icons.trending_flat,
                current.showRowAverage,
                (v) => current.copyWith(showRowAverage: v),
                'An Average column at the right (showRowAverage)',
              ),
              _toggle(
                context,
                'Column average',
                Icons.align_vertical_bottom,
                current.showColumnAverage,
                (v) => current.copyWith(showColumnAverage: v),
                'An Average line at the bottom (showColumnAverage)',
              ),
              if (!_serverRows)
                DemoActionButton(
                  label: 'Show query',
                  icon: Icons.manage_search,
                  color: context.accents.deepPurple,
                  onPressed: _showQuery,
                  tooltip: 'GridSheetData.query: the filters, search and sort, '
                      'with labels for showing them',
                ),
              if (!_serverRows)
                DemoActionButton(
                  label: 'New orders',
                  icon: Icons.refresh,
                  color: context.accents.deepPurple,
                  onPressed: _replaceOrders,
                  tooltip:
                      'GridSheetData.replaceRows: a reload; the filters and '
                      'sort stay',
                ),
              DemoToggleButton(
                label: 'Server rows',
                icon: Icons.cloud_outlined,
                color: context.accents.deepPurple,
                value: _serverRows,
                onChanged: _toggleServerRows,
                tooltip: 'Page the rows with onPageChange and summarize them '
                    'with onPivotRequest, from an in-memory fake server',
              ),
            ],
          ),
        ],
      ),
      grid: sidePanel
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: grid),
                const SizedBox(width: 12),
                SizedBox(width: 300, child: _chooser(_onFieldsChanged)),
              ],
            )
          : grid,
    );
  }

  // GridSheetData.query: what narrows and orders the shared rows, with
  // labels ready to show (filter chips, a sort summary).
  void _showQuery() {
    final query = _clientData.query;
    String orDash(Iterable<String> labels) =>
        labels.isEmpty ? '—' : labels.join(', ');
    status.value = query.isEmpty
        ? 'GridSheetData.query: nothing narrows or orders the rows. Try '
            '"Hardware only", or filter and sort the table.'
        : 'GridSheetData.query — filters: '
            '${orDash(query.filters.map((f) => f.label))} · '
            'search: ${query.searchLabel ?? '—'} · sort: '
            '${orDash(query.sort.map((s) => s.label))}';
  }

  // GridSheetData.replaceRows: new rows (a reload) for the table and the
  // pivot at once; the query stays.
  Future<void> _replaceOrders() async {
    _seed++;
    await _clientData.replaceRows(_buildRows(seed: _seed));
    if (!mounted) return;
    status.value = 'GridSheetData.replaceRows: 1,500 new orders (seed $_seed); '
        'the filters and sort still apply.';
  }

  // Whether the source rows are filtered to Hardware: read from the grid,
  // since the table's filter row can change it too.
  bool get _hardwareOnly =>
      _gridKey.currentState?.filters.active.containsKey(_category) ?? false;

  // A source filter on the pivot, through the same API as on a table.
  Future<void> _toggleHardwareOnly(bool value) async {
    final grid = _gridKey.currentState;
    if (grid == null) return;
    if (value) {
      await grid.filters.add({
        _category: ['Hardware'],
      });
    } else {
      await grid.filters.clear(_category);
    }
    if (!mounted) return;
    setState(() {});
    status.value = value
        ? 'gridManager.filters.add({category: [Hardware]}): only Hardware '
            'orders are summarized.'
        : 'gridManager.filters.clear(category): every order is summarized.';
  }

  // A line selected from its row number (the index column).
  void _onLinesSelected(GridSheetRowsSelectedEvent event) {
    final pivot = event.gridManager.pivotConfig;
    final labels = [
      for (final key in event.keys)
        pivot.allLines.where((l) => l.key == key).firstOrNull?.label ?? '?',
    ];
    status.value = labels.isEmpty
        ? 'No line selected.'
        : 'onRowsSelected: ${labels.join(', ')} — '
            'gridManager.selection.rowKeys holds the line keys.';
  }

  // A value column selected from its header.
  void _onPivotColumnsSelected(GridSheetColumnsSelectedEvent event) {
    final pivot = event.gridManager.pivotConfig;
    final headers = [
      for (final key in event.keys) pivot.headerOf(key).join(' › '),
    ];
    status.value = headers.isEmpty
        ? 'No column selected.'
        : 'onColumnsSelected: ${headers.join(', ')} — '
            'gridManager.selection.columnKeys holds the pivot column keys.';
  }

  // The summary from the "server"; the filters are kept for drill-down.
  Future<GridSheetPivotData> _onPivotRequest(
      GridSheetPivotRequest request) async {
    _serverFilters = request.filters;
    final data = await _backend.pivot(request);
    if (mounted) {
      status.value = 'onPivotRequest: the server summarized '
          '${request.groupingSets.length} grouping sets into '
          '${data.cells.length} cells.';
    }
    return data;
  }

  // Drill-down: the orders behind the selected cell — given on the client
  // (pivotConfig.rowsAt), fetched by the cell's keys from the server
  // (pivotConfig.groupKeysAt).
  Future<void> _showDrillDown(GridSheetCellsSelectedEvent event) async {
    if (event.cells.length != 1) return;
    final cell = event.cells.single;
    final pivot = event.gridManager.pivotConfig;
    // The cell's row and column fields with its values, by column name
    // (also in event.data): e.g. Region: Europe · Category: Hardware ·
    // Order Date: Q1 2024.
    final fields = pivot.fieldValuesAt(cell.rowKey, cell.columnKey);
    String titleOf(String name) =>
        _columns.where((c) => c.name == name).firstOrNull?.title ?? name;
    final where = [
      for (final entry in {...fields.rowFields, ...fields.columnFields}.entries)
        '${titleOf(entry.key)}: ${entry.value}',
    ].join(' · ');
    if (where.isEmpty) {
      status.value = 'A total: every order in its line or column.';
      return;
    }
    var rows = pivot.rowsAt(cell.rowKey, cell.columnKey);
    if (_serverRows) {
      status.value = '$where: asking the server for its orders…';
      final keys = pivot.groupKeysAt(cell.rowKey, cell.columnKey);
      rows = await _backend.rowsAt(
          _current, keys.rowGroupKeys, keys.columnGroupKeys,
          filters: _serverFilters);
      if (!mounted) return;
    }
    final products = {for (final row in rows) row.data[2]};
    final count = rows.length;
    status.value = count == 0
        ? '$where: no orders.'
        : '$where: $count order${count == 1 ? '' : 's'} — '
            '${products.take(4).join(', ')}${products.length > 4 ? ', …' : ''}';
  }

  Widget _toggle(BuildContext context, String label, IconData icon, bool value,
      GridSheetPivotConfiguration Function(bool) change, String tooltip) {
    return DemoToggleButton(
      label: label,
      icon: icon,
      color: context.accents.blue,
      value: value,
      onChanged: (v) {
        _apply(change(v));
        status.value = '$label ${v ? 'on' : 'off'}.';
      },
      tooltip: tooltip,
    );
  }

  void _toggleServerRows(bool value) {
    setState(() {
      _start = _current;
      _serverRows = value;
    });
    status.value = value
        ? 'Rows from the server: the table shows a page at a time '
            '(onPageChange), and the server summarizes all of them for the '
            'pivot (onPivotRequest). Select a value to fetch its orders by the '
            'cell\'s keys.'
        : 'Rows on the client: the grid summarizes them itself.';
  }

  // Copies the selected pivot cells to the system clipboard, as a
  // spreadsheet pastes them.
  Future<void> _copySelection() async {
    final text = await _api?.copy(includeHeaders: true) ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      status.value = 'Select pivot cells first.';
      return;
    }
    final lines = text.split('\n');
    status.value = 'Copied ${lines.length - 1} line(s): '
        '${lines.take(2).join(' ⏎ ')}${lines.length > 2 ? ' …' : ''}';
  }

  // Pivot formatting rules: a cell rule targets a value by its id
  // ('sum:amount'); expressions read the pivot's variables.
  static const _highlightRules = [
    GridSheetConditionalFormatRule(
      name: 'totals',
      expression: '_line_kind == "grandTotal" || _column_kind == "grandTotal"',
      textStyle: TextStyle(fontWeight: FontWeight.bold),
    ),
    GridSheetConditionalFormatRule(
      name: 'sum:col_amount',
      scope: GridSheetFormatScope.cell,
      expression: '_column_kind == "bucket" && _cell_value >= 5000 '
          '? "#C8E6C9" : null',
    ),
  ];

  Future<void> _toggleHighlight(bool value) async {
    await _api?.formatting.setRules(value ? _highlightRules : const []);
    setState(() {});
    status.value = value
        ? 'Totals in bold; quarters with 5,000 or more in green '
            '(gridManager.pivotConfig.formatting).'
        : 'Highlight off.';
  }

  void _togglePivot(bool value) {
    setState(() {
      // The table is a new grid: the pivot comes back with the fields it had.
      if (!value) _start = _current;
      _pivot = value;
    });
    status.value = value
        ? 'GridSheetPivot — the rows below are summarized. Filters set in '
            'the table still apply (they live in the shared GridSheetData).'
        : 'GridSheet — the rows as they are. Filter them, then switch '
            'back: the pivot summarizes only what is shown.';
  }

  void _exportCsv() {
    final csv = _api?.toCsv() ?? '';
    final lines = csv.split('\n');
    status.value = csv.isEmpty
        ? 'Switch to the pivot to export it.'
        : 'CSV (${lines.length} lines): ${lines.take(2).join(' ⏎ ')} …';
  }

  // The demo's style, with the totals' text styles when "Styled totals" is
  // on: subtotals in italics, the Average line and column in blue, the
  // Grand Total in bold.
  GridSheetStyleConfiguration _pivotStyle(BuildContext context) {
    final style = styleConfig(context);
    if (!_styledTotals) return style;
    return style.copyWith(
      subTotalTextStyle: const TextStyle(fontStyle: FontStyle.italic),
      averageTextStyle: TextStyle(color: context.accents.blue),
      grandTotalTextStyle: const TextStyle(fontWeight: FontWeight.w700),
    );
  }

  // GridSheet.pivotCellBuilder: a bar behind each value cell, as long as
  // its share of 20,000. Totals and labels keep the built-in cell (null).
  Widget? _dataBar(GridSheetPivotCellContext cell) {
    final value = cell.value;
    if (cell.kind != GridSheetPivotCellKind.value ||
        cell.isTotal ||
        value is! num) {
      return null;
    }
    return Stack(
      children: [
        FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: (value / 20000).clamp(0.0, 1.0).toDouble(),
          child:
              ColoredBox(color: context.accents.teal.withValues(alpha: 0.25)),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(cell.text, style: cell.textStyle),
          ),
        ),
      ],
    );
  }

  void _toggleCellHighlight(bool value) {
    final api = _api;
    if (api == null) return;
    if (!value) {
      api.clearHighlight();
      setState(() {});
      status.value = 'pivotConfig.clearHighlight().';
      return;
    }
    final line =
        api.lines.where((l) => l.kind == GridSheetPivotLineKind.group).first;
    final column = api.columns
        .where((c) => c.kind == GridSheetPivotColumnKind.bucket)
        .firstOrNull;
    if (column == null) {
      status.value = 'Add a column field first.';
      return;
    }
    api.highlightCell(line.key, column.key);
    setState(() {});
    status.value = 'pivotConfig.highlightCell: ${line.label} × '
        '${api.headerOf(column.key).join(' › ')} '
        '(pivotConfig.highlightedCell holds it).';
  }

  void _snapshotAction() {
    final api = _api;
    if (api == null) return;
    final snapshot = _snapshot;
    if (snapshot == null) {
      setState(() => _snapshot = api.createSnapshot());
      status.value = 'pivotConfig.createSnapshot(): saved. Change the fields, '
          'sort, collapse or resize, then restore it.';
    } else {
      api.restoreSnapshot(snapshot);
      setState(() => _snapshot = null);
      status.value = 'pivotConfig.restoreSnapshot(): the pivot as it was.';
    }
  }

  // What an export reads: a column's header, a cell's text as shown,
  // whether it's a total, the row label columns and the collapsed columns.
  void _inspectCell() {
    final api = _api;
    if (api == null) return;
    final cell = api.highlightedCell ??
        api.selection.cellKeys.firstOrNull ??
        (api.lines.isEmpty || api.columns.isEmpty
            ? null
            : GridSheetCell(api.lines.first.key, api.columns.last.key));
    if (cell == null) {
      status.value = 'Nothing to inspect: the pivot is empty.';
      return;
    }
    final total = api.totalKindAt(cell.rowKey, cell.columnKey);
    status.value = 'headerOf: ${api.headerOf(cell.columnKey).join(' › ')} · '
        'textAt: "${api.textAt(cell.rowKey, cell.columnKey) ?? ''}" · '
        'totalKindAt: ${total?.name ?? 'not a total'} · rowLabelKeys: '
        '${api.rowLabelKeys.length} · collapsedColumns: '
        '${api.collapsedColumns.length} (select a cell, or highlight one, to '
        'inspect it)';
  }

  // pivotConfig.addListener: called after each change to the pivot.
  void _onPivotChanged() {
    _changeCount++;
    status.value = 'pivotConfig listener: change #$_changeCount '
        '(${_api?.lines.length ?? 0} lines shown).';
  }

  void _setListening(bool value) {
    final api = _api;
    if (api == null) return;
    if (value) {
      api.addListener(_onPivotChanged);
    } else {
      api.removeListener(_onPivotChanged);
    }
    setState(() => _listening = value);
  }

  // A pivot option as a switch: reads it from the configuration and writes
  // a copy with it changed.
  static final List<
      (
        String label,
        String api,
        bool Function(GridSheetPivotConfiguration) read,
        GridSheetPivotConfiguration Function(
            GridSheetPivotConfiguration, bool) write,
      )> _layoutOptions = [
    (
      'Separate row label columns',
      'rowHeadersInSeparateColumns',
      (c) => c.rowHeadersInSeparateColumns,
      (c, v) => c.copyWith(rowHeadersInSeparateColumns: v),
    ),
    (
      'Column field titles',
      'showColumnHeaderTitles: a band naming each column field',
      (c) => c.showColumnHeaderTitles,
      (c, v) => c.copyWith(showColumnHeaderTitles: v),
    ),
    (
      'Values on rows',
      'valuesOnRows: one line per value instead of one column',
      (c) => c.valuesOnRows,
      (c, v) => c.copyWith(valuesOnRows: v),
    ),
    (
      'Repeat row labels',
      'repeatRowLabels: outer labels on every line',
      (c) => c.repeatRowLabels,
      (c, v) => c.copyWith(repeatRowLabels: v),
    ),
    (
      'Subtotals below groups',
      'rowSubtotalPosition: bottom',
      (c) => c.rowSubtotalPosition == GridSheetPivotSubtotalPosition.bottom,
      (c, v) => c.copyWith(
          rowSubtotalPosition: v
              ? GridSheetPivotSubtotalPosition.bottom
              : GridSheetPivotSubtotalPosition.top),
    ),
    (
      'No Region subtotals',
      'rowLevelsWithoutSubtotals: {0}',
      (c) => c.rowLevelsWithoutSubtotals.contains(0),
      (c, v) => c.copyWith(rowLevelsWithoutSubtotals: v ? {0} : const {}),
    ),
    (
      'No outer column subtotals',
      'columnLevelsWithoutSubtotals: {0} (with two column fields)',
      (c) => c.columnLevelsWithoutSubtotals.contains(0),
      (c, v) => c.copyWith(columnLevelsWithoutSubtotals: v ? {0} : const {}),
    ),
    (
      'Bold row labels',
      'boldRowLabels',
      (c) => c.boldRowLabels,
      (c, v) => c.copyWith(boldRowLabels: v),
    ),
    (
      'Band titles at the start',
      'bandTitleAlign: TextAlign.start',
      (c) => c.bandTitleAlign == TextAlign.start,
      (c, v) =>
          c.copyWith(bandTitleAlign: v ? TextAlign.start : TextAlign.center),
    ),
    (
      'Wrap text',
      'wrapText: long values and labels wrap',
      (c) => c.wrapText,
      (c, v) => c.copyWith(wrapText: v),
    ),
    (
      'Wrap row labels',
      'wrapRowLabels',
      (c) => c.wrapRowLabels,
      (c, v) => c.copyWith(wrapRowLabels: v),
    ),
    (
      'Fixed widths',
      'valueColumnWidth: 110, rowHeaderWidths: {region: 240}',
      (c) => c.valueColumnWidth != null,
      (c, v) => _withNullables(c,
          valueColumnWidth: v ? 110 : null,
          rowsPerPage: c.rowsPerPage,
          rowHeaderWidths: v ? {_region: 240.0} : const {}),
    ),
    (
      'Blanks as empty',
      'showBlanksAsEmpty: "(Blanks)" labels show empty',
      (c) => c.showBlanksAsEmpty,
      (c, v) => c.copyWith(showBlanksAsEmpty: v),
    ),
  ];

  static final List<
      (
        String label,
        String api,
        bool Function(GridSheetPivotConfiguration) read,
        GridSheetPivotConfiguration Function(
            GridSheetPivotConfiguration, bool) write,
      )> _fieldOptions = [
    (
      'Hide the Category field',
      'hiddenFields: {category} — it still groups, without lines',
      (c) => c.hiddenFields.contains(_category) && !_allRowFieldsHidden(c),
      (c, v) => c.copyWith(hiddenFields: v ? {_category} : const {}),
    ),
    (
      'Hide every row field',
      'hiddenFields: all row fields — lines stay, no row labels column',
      _allRowFieldsHidden,
      (c, v) => c.copyWith(
          hiddenFields: v
              ? {for (final f in c.rowFields) f.columnKey}
              : const <ValueKey<String>>{}),
    ),
    (
      'Top 3 regions',
      'topN: {region: GridSheetPivotTopN(3, by: sum(amount))}',
      (c) => c.topN.containsKey(_region),
      (c, v) => c.copyWith(
          topN: v
              ? {
                  _region: const GridSheetPivotTopN(3,
                      by: GridSheetAggregateSpec.sum(_amount)),
                }
              : const {}),
    ),
    (
      'Items with no data',
      'showRowItemsWithNoData, showColumnItemsWithNoData and fieldItems: '
          'an "Antarctica" region with no orders',
      (c) => c.showRowItemsWithNoData,
      (c, v) => c.copyWith(
            showRowItemsWithNoData: v,
            showColumnItemsWithNoData: v,
            fieldItems: v
                ? {
                    _region: const ['Antarctica'],
                  }
                : const {},
          ),
    ),
    (
      'Average price (calculated)',
      'GridSheetAggregateSpec.calculated: sum(amount) ÷ sum(qty)',
      (c) => c.values.any((v) => v.id == 'calc:avgPrice'),
      (c, v) => c.copyWith(values: [
            for (final value in c.values)
              if (value.id != 'calc:avgPrice') value,
            if (v)
              GridSheetAggregateSpec.calculated(
                name: 'avgPrice',
                label: 'Avg price',
                inputs: const [
                  GridSheetAggregateSpec.sum(_amount),
                  GridSheetAggregateSpec.sum(_qty),
                ],
                calculate: (v) => v[0] is num && v[1] is num && v[1] != 0
                    ? (v[0] as num) / (v[1] as num)
                    : null,
              ),
          ]),
    ),
    (
      'Amounts as currency',
      'GridSheetAggregateSpec.formatter: \$12,345.67',
      (c) => c.values.any((v) => v.formatter != null),
      (c, v) => c.copyWith(values: [
            for (final value in c.values)
              value.id.startsWith('calc:')
                  ? value
                  : GridSheetAggregateSpec(
                      columnKey: value.columnKey,
                      aggregator: value.aggregator,
                      label: value.label,
                      showAs: value.showAs,
                      formatter: v &&
                              value.columnKey == _amount &&
                              value.showAs == GridSheetPivotShowAs.value
                          ? _currency
                          : null,
                    ),
          ]),
    ),
    (
      'Paged: 10 lines',
      'rowsPerPage: 10',
      (c) => c.rowsPerPage != null,
      (c, v) => _withNullables(c,
          valueColumnWidth: c.valueColumnWidth, rowsPerPage: v ? 10 : null),
    ),
  ];

  static final List<
      (
        String label,
        String api,
        bool Function(GridSheetPivotConfiguration) read,
        GridSheetPivotConfiguration Function(
            GridSheetPivotConfiguration, bool) write,
      )> _behaviorOptions = [
    (
      'Expand / collapse lines',
      'enableRowExpansion',
      (c) => c.enableRowExpansion,
      (c, v) => c.copyWith(enableRowExpansion: v),
    ),
    (
      'Collapse column groups',
      'enableColumnCollapse',
      (c) => c.enableColumnCollapse,
      (c, v) => c.copyWith(enableColumnCollapse: v),
    ),
    (
      'Resize lines',
      'enableLineResize: drag a line\'s bottom edge',
      (c) => c.enableLineResize,
      (c, v) => c.copyWith(enableLineResize: v),
    ),
    (
      'Totals can\'t be selected',
      'excludeTotalsFromSelection',
      (c) => c.excludeTotalsFromSelection,
      (c, v) => c.copyWith(excludeTotalsFromSelection: v),
    ),
    (
      'Export collapsed groups',
      'exportCollapsedGroups: toCsv includes the lines a collapse hides',
      (c) => c.exportCollapsedGroups,
      (c, v) => c.copyWith(exportCollapsedGroups: v),
    ),
  ];

  // [c] with valueColumnWidth and rowsPerPage as given, null included
  // (copyWith keeps a field it gets null for).
  static GridSheetPivotConfiguration _withNullables(
    GridSheetPivotConfiguration c, {
    required double? valueColumnWidth,
    required int? rowsPerPage,
    Map<ValueKey<String>, double>? rowHeaderWidths,
  }) =>
      GridSheetPivotConfiguration(
        rowFields: c.rowFields,
        columnFields: c.columnFields,
        values: c.values,
        showRowGrandTotal: c.showRowGrandTotal,
        showColumnGrandTotal: c.showColumnGrandTotal,
        showRowSubtotals: c.showRowSubtotals,
        showColumnSubtotals: c.showColumnSubtotals,
        showRowAverage: c.showRowAverage,
        showColumnAverage: c.showColumnAverage,
        maxColumns: c.maxColumns,
        expandedByDefault: c.expandedByDefault,
        conditionalFormatRules: c.conditionalFormatRules,
        rowsPerPage: rowsPerPage,
        showBlanksAsEmpty: c.showBlanksAsEmpty,
        showRowItemsWithNoData: c.showRowItemsWithNoData,
        showColumnItemsWithNoData: c.showColumnItemsWithNoData,
        fieldItems: c.fieldItems,
        topN: c.topN,
        rowSubtotalPosition: c.rowSubtotalPosition,
        repeatRowLabels: c.repeatRowLabels,
        valuesOnRows: c.valuesOnRows,
        rowHeaderWidths: rowHeaderWidths ?? c.rowHeaderWidths,
        valueColumnWidth: valueColumnWidth,
        excludeTotalsFromSelection: c.excludeTotalsFromSelection,
        rowLevelsWithoutSubtotals: c.rowLevelsWithoutSubtotals,
        columnLevelsWithoutSubtotals: c.columnLevelsWithoutSubtotals,
        enableRowExpansion: c.enableRowExpansion,
        enableColumnCollapse: c.enableColumnCollapse,
        exportCollapsedGroups: c.exportCollapsedGroups,
        hiddenFields: c.hiddenFields,
        enableLineResize: c.enableLineResize,
        wrapText: c.wrapText,
        wrapRowLabels: c.wrapRowLabels,
        rowHeadersInSeparateColumns: c.rowHeadersInSeparateColumns,
        showColumnHeaderTitles: c.showColumnHeaderTitles,
        boldRowLabels: c.boldRowLabels,
        bandTitleAlign: c.bandTitleAlign,
      );

  static bool _allRowFieldsHidden(GridSheetPivotConfiguration c) =>
      c.rowFields.isNotEmpty &&
      c.rowFields.every((f) => c.hiddenFields.contains(f.columnKey));

  static String _currency(Object value) {
    final fixed = (value as num).toStringAsFixed(2);
    final whole = fixed.split('.').first;
    final grouped =
        whole.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return '\$$grouped.${fixed.split('.').last}';
  }

  // lineFormatRule / columnFormatRule: a whole line or column takes the
  // rule when any of its value cells holds.
  static const _lineColumnRules = [
    GridSheetConditionalFormatRule(
      name: GridSheetPivotConfiguration.lineFormatRule,
      scope: GridSheetFormatScope.cell,
      expression: '_cell_value >= 15000',
      textStyle: TextStyle(fontWeight: FontWeight.w700),
    ),
    GridSheetConditionalFormatRule(
      name: GridSheetPivotConfiguration.columnFormatRule,
      scope: GridSheetFormatScope.cell,
      expression: '_cell_value >= 18000',
      textStyle: TextStyle(color: Color(0xFF2E7D32)),
    ),
  ];

  void _openOptions() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final current = _current;
          void change(GridSheetPivotConfiguration next, String message) {
            _apply(next);
            status.value = message;
            setSheetState(() {});
          }

          void widgetOption(VoidCallback update, String message) {
            setState(update);
            status.value = message;
            setSheetState(() {});
          }

          Widget section(String title) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(title,
                    style: Theme.of(sheetContext).textTheme.titleSmall),
              );
          List<Widget> switches(
                  List<
                          (
                            String,
                            String,
                            bool Function(GridSheetPivotConfiguration),
                            GridSheetPivotConfiguration Function(
                                GridSheetPivotConfiguration, bool),
                          )>
                      options) =>
              [
                for (final (label, api, read, write) in options)
                  SwitchListTile(
                    dense: true,
                    title: Text(label),
                    subtitle: Text(api),
                    value: read(current),
                    onChanged: (v) => change(write(current, v),
                        '$label ${v ? 'on' : 'off'} ($api).'),
                  ),
              ];
          return SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.8,
            child: ListView(
              children: [
                section('Layout'),
                ...switches(_layoutOptions),
                section('Fields and values'),
                ...switches(_fieldOptions),
                section('Behavior'),
                ...switches(_behaviorOptions),
                section('Formatting'),
                SwitchListTile(
                  dense: true,
                  title: const Text('Line and column rules'),
                  subtitle: const Text('lineFormatRule: a line with a value '
                      '≥ 15,000 in bold; columnFormatRule: a column with one '
                      '≥ 18,000 in green'),
                  value: current.conditionalFormatRules.any((r) =>
                      r.name == GridSheetPivotConfiguration.lineFormatRule),
                  onChanged: (v) async {
                    await _api?.formatting
                        .setRules(v ? _lineColumnRules : const []);
                    status.value = 'Line and column rules ${v ? 'on' : 'off'}.';
                    setState(() {});
                    setSheetState(() {});
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Styled totals'),
                  subtitle: const Text('GridSheetStyleConfiguration '
                      'subTotalTextStyle, averageTextStyle, '
                      'grandTotalTextStyle'),
                  value: _styledTotals,
                  onChanged: (v) => widgetOption(() => _styledTotals = v,
                      'Totals styles ${v ? 'on' : 'off'}.'),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Data bars'),
                  subtitle: const Text('GridSheetPivot.pivotCellBuilder: a '
                      'bar behind each value'),
                  value: _dataBars,
                  onChanged: (v) => widgetOption(() => _dataBars = v,
                      'pivotCellBuilder ${v ? 'on' : 'off'}.'),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Wrap header titles'),
                  subtitle: const Text('GridSheetConfiguration.'
                      'headerTitleMaxLines: 3 — narrow a column to see it'),
                  value: _wrapHeaders,
                  onChanged: (v) => widgetOption(() => _wrapHeaders = v,
                      'headerTitleMaxLines: ${v ? 3 : 1}.'),
                ),
                section('Events'),
                SwitchListTile(
                  dense: true,
                  title: const Text('Report changes'),
                  subtitle: const Text('pivotConfig.addListener / '
                      'removeListener'),
                  value: _listening,
                  onChanged: (v) {
                    _setListening(v);
                    setSheetState(() {});
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  List<GridSheetColumn> _gridColumns() {
    const specs = [
      (_region, 'REGION', 'Region', GridSheetColumnType.text(), 140.0),
      (_category, 'CATEGORY', 'Category', GridSheetColumnType.text(), 150.0),
      (_product, 'PRODUCT', 'Product', GridSheetColumnType.text(), 200.0),
      (
        _date,
        'ORDER_DATE',
        'Order Date',
        GridSheetColumnType.datetime(),
        140.0
      ),
      (_qty, 'QTY', 'Qty', GridSheetColumnType.integer(), 100.0),
      (_amount, 'AMOUNT', 'Amount', GridSheetColumnType.double(), 140.0),
    ];
    return [
      for (final (i, (key, name, title, type, width)) in specs.indexed)
        GridSheetColumn(
          key: key,
          index: i,
          name: name,
          title: title,
          type: type,
          width: width,
          textAlign: switch (type.kind) {
            GridSheetColumnKind.integer ||
            GridSheetColumnKind.double =>
              TextAlign.right,
            _ => TextAlign.left,
          },
          sortable: true,
          // Resizable here, so the pivot's columns are too.
          resizable: true,
        ),
    ];
  }

  // 1,500 orders over 2020–2025, generated from a fixed seed so the demo
  // shows the same numbers every time.
  List<GridSheetRow> _buildRows({int seed = 2024}) {
    const regions = [
      'Africa',
      'Asia Pacific',
      'Europe',
      'Latin America',
      'Middle East',
      'Nordics',
      'North America',
      'Oceania',
    ];
    // Category → (product, unit price).
    const catalog = {
      'Hardware': [
        ('Mechanical Keyboard', 89.0),
        ('Monitor Arm', 54.0),
        ('USB-C Hub', 39.5),
        ('Wireless Mouse', 24.99),
        ('Docking Station', 179.0),
        ('Cable Organizer', 6.99),
        ('Wrist Rest', 14.25),
        ('4K Monitor', 349.0),
      ],
      'Software': [
        ('Design Suite License', 299.0),
        ('Analytics Add-on', 299.0),
        ('Security Suite', 149.0),
        ('Backup Service', 79.0),
        ('Project Tracker', 59.0),
      ],
      'Services': [
        ('Onboarding Workshop', 1500.0),
        ('Premium Support', 2100.0),
        ('Data Migration', 3800.0),
        ('Training Day', 950.0),
        ('Consulting Hours', 180.0),
      ],
      'Cloud': [
        ('Storage Plan', 12.0),
        ('Compute Credits', 0.5),
        ('CDN Bandwidth', 0.08),
        ('Managed Database', 220.0),
        ('Edge Functions', 0.02),
      ],
    };
    final categories = catalog.keys.toList();
    final random = math.Random(seed);
    final first = DateTime(2020);
    final days = DateTime(2025, 12, 31).difference(first).inDays;
    String two(int n) => n.toString().padLeft(2, '0');

    return [
      for (var i = 0; i < 1500; i++)
        () {
          final category = categories[random.nextInt(categories.length)];
          final (product, price) =
              catalog[category]![random.nextInt(catalog[category]!.length)];
          final date = first.add(Duration(days: random.nextInt(days + 1)));
          final qty = switch (category) {
            'Services' => 1 + random.nextInt(3),
            'Cloud' => 100 * (1 + random.nextInt(50)),
            _ => 1 + random.nextInt(60),
          };
          return GridSheetRow(
            key: ValueKey('row_$i'),
            index: i,
            data: [
              regions[random.nextInt(regions.length)],
              category,
              product,
              '${date.year}-${two(date.month)}-${two(date.day)}',
              qty,
              ((qty * price) * 100).roundToDouble() / 100,
            ],
            height: Constants.rowHeight,
          );
        }(),
    ];
  }
}
