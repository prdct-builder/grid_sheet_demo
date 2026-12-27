import 'dart:async';

import 'package:flutter/material.dart';
import 'package:grid_sheet/grid_sheet.dart';

import '../demo/demo_helpers.dart';
import '../demo/constants.dart';
import '../design_system/design_system.dart';

/// Demonstrates [GridSheet.onBeforeLoad]: the grid is set up with
/// [GridSheetManager] calls (filters, conditions, sort, hidden columns, a
/// saved view) before its first build, so the first frame already shows the
/// result.
///
/// Switch "Before load" off to set the grid up the old way, in
/// [GridSheet.onLoaded]: the first frame shows every order, then the filters
/// rebuild it, with the loading indicator and the row animation, which is
/// the flicker onBeforeLoad removes. "Reload grid" opens the grid again so
/// you can compare.
class BeforeLoadDemo extends StatefulWidget {
  const BeforeLoadDemo({super.key});

  @override
  State<BeforeLoadDemo> createState() => _BeforeLoadDemoState();
}

const _order = ValueKey<String>('col_order');
const _region = ValueKey<String>('col_region');
const _product = ValueKey<String>('col_product');
const _status = ValueKey<String>('col_status');
const _amount = ValueKey<String>('col_amount');

class _BeforeLoadDemoState extends State<BeforeLoadDemo> {
  late GridSheetManager gridManager;

  // A new key opens a new grid: "Reload grid" and every setup change.
  GlobalKey<GridSheetState> _gridKey = GlobalKey<GridSheetState>();

  // Where the setup runs: onBeforeLoad (true) or onLoaded (the old way).
  bool _beforeLoad = true;

  // What the grid opens with.
  bool _europeOnly = true;
  bool _over500 = true;
  bool _sortByAmount = true;
  bool _hideProduct = false;

  // A view saved with snapshots.create, and whether the grid opens with it.
  GridSheetSnapshot? _savedView;
  bool _openSavedView = false;

  late final List<GridSheetRow> _data = _buildRows();

  final ValueNotifier<String> status = ValueNotifier(
    'The grid opens filtered (Europe, amounts over 500) and sorted by amount, '
    'set up in onBeforeLoad: the first frame already shows it. Switch '
    '"Before load" off and press "Reload grid" to see the old way.',
  );

  @override
  void dispose() {
    status.dispose();
    super.dispose();
  }

  // The grid's setup, as manager calls. Before load they're not awaited:
  // their changes apply at once, before the first build. The futures are
  // returned for the old way, which waits for them to report the result.
  List<Future<void>> _setUp(GridSheetManager manager) {
    final saved = _savedView;
    if (_openSavedView && saved != null) {
      return [manager.snapshots.restore(saved)];
    }
    return [
      if (_europeOnly)
        manager.filters.add({
          _region: ['Europe'],
        }),
      if (_over500)
        manager.filters.addConditions(_amount, const [
          GridSheetFilterCondition(GridSheetFilterComparison.greaterThan, 500),
        ]),
      if (_sortByAmount)
        manager.sorting.sortBy(_amount, direction: GridSheetSortDirection.desc),
      if (_hideProduct) manager.columns.hide([_product]),
    ];
  }

  int _shownCount(GridSheetManager manager) =>
      manager.rows.inScope(scope: GridSheetRowScope.filtered).length;

  // onBeforeLoad: the setup, before the first build.
  void _onBeforeLoad(GridSheetManager manager) {
    for (final operation in _setUp(manager)) {
      unawaited(operation);
    }
  }

  // onLoaded fires after the first frame: report what it showed, and (the
  // old way) only now set the grid up.
  Future<void> _onLoaded(GridSheetOnLoadEvent event) async {
    gridManager = event.gridManager;
    final total = _data.length;
    final firstFrame = _shownCount(gridManager);
    if (_beforeLoad) {
      status.value = 'onBeforeLoad: the first frame showed $firstFrame of '
          '$total orders, already set up. One build: no loading indicator, '
          'no row animation, no flicker.';
      return;
    }
    await Future.wait(_setUp(gridManager));
    if (!mounted) return;
    status.value = 'onLoaded (the old way): the first frame showed '
        '$firstFrame of $total orders, then the setup rebuilt it to '
        '${_shownCount(gridManager)}: the loading indicator and the row '
        'animation you saw. Switch "Before load" on to remove it.';
  }

  // Opens a new grid with the current setup.
  void _reload() => setState(() => _gridKey = GlobalKey<GridSheetState>());

  void _change(VoidCallback change) {
    change();
    _reload();
  }

  void _saveView() {
    setState(() => _savedView = gridManager.snapshots.create());
    status.value = 'snapshots.create(): the view is saved (filters, '
        'conditions, sort, formats, page). Change it, then switch "Open saved '
        'view" on: the grid reopens restored in onBeforeLoad.';
  }

  @override
  Widget build(BuildContext context) {
    return FeaturePageTemplate(
      title: 'Setup Before Load',
      icon: Icons.bolt_outlined,
      status: status,
      toolbar: DemoToolbar(
        sections: [
          DemoToggleButton(
            label: 'Before load',
            icon: Icons.bolt_outlined,
            color: context.accents.deepPurple,
            value: _beforeLoad,
            onChanged: (v) => _change(() => _beforeLoad = v),
            tooltip: 'On: set up in onBeforeLoad (no flicker). Off: in '
                'onLoaded, after the first frame (the old way)',
          ),
          DemoActionButton(
            label: 'Reload grid',
            icon: Icons.refresh,
            color: context.accents.deepPurple,
            onPressed: _reload,
            tooltip: 'Open the grid again with this setup, to compare',
          ),
          DemoToggleButton(
            label: 'Europe only',
            icon: Icons.filter_alt_outlined,
            color: context.accents.blue,
            value: _europeOnly,
            onChanged: (v) => _change(() => _europeOnly = v),
            tooltip: 'filters.add({region: [Europe]})',
          ),
          DemoToggleButton(
            label: 'Amount > 500',
            icon: Icons.rule,
            color: context.accents.blue,
            value: _over500,
            onChanged: (v) => _change(() => _over500 = v),
            tooltip: 'filters.addConditions(amount, [greaterThan 500])',
          ),
          DemoToggleButton(
            label: 'Sort by amount',
            icon: Icons.sort,
            color: context.accents.teal,
            value: _sortByAmount,
            onChanged: (v) => _change(() => _sortByAmount = v),
            tooltip: 'sorting.sortBy(amount, direction: desc)',
          ),
          DemoToggleButton(
            label: 'Hide product',
            icon: Icons.visibility_off_outlined,
            color: context.accents.teal,
            value: _hideProduct,
            onChanged: (v) => _change(() => _hideProduct = v),
            tooltip: 'columns.hide([product])',
          ),
          DemoActionButton(
            label: 'Save view',
            icon: Icons.bookmark_add_outlined,
            color: context.accents.green,
            onPressed: _saveView,
            tooltip: 'snapshots.create(): filter, sort or hide columns first',
          ),
          if (_savedView != null)
            DemoToggleButton(
              label: 'Open saved view',
              icon: Icons.bookmark_outlined,
              color: context.accents.green,
              value: _openSavedView,
              onChanged: (v) => _change(() => _openSavedView = v),
              tooltip: 'snapshots.restore(saved) in onBeforeLoad',
            ),
        ],
      ),
      grid: GridSheet(
        key: _gridKey,
        columns: _columns(),
        rows: _data,
        configuration: const GridSheetConfiguration(
          showColumnFilters: true,
          enableCellSelection: true,
        ),
        styleConfiguration: styleConfig(context),
        scrollConfiguration: scrollConfig(context),
        // Make the old way's second build visible.
        loadingIndicator: const Center(child: CircularProgressIndicator()),
        animationConfiguration: const GridSheetAnimationConfiguration(
            animateRowsOnSortOrFilter: true),
        onBeforeLoad: _beforeLoad ? _onBeforeLoad : null,
        onLoaded: _onLoaded,
      ),
    );
  }

  List<GridSheetColumn> _columns() {
    const specs = [
      (_order, 'ORDER', 'Order', GridSheetColumnType.text(), 120.0),
      (_region, 'REGION', 'Region', GridSheetColumnType.text(), 150.0),
      (_product, 'PRODUCT', 'Product', GridSheetColumnType.text(), 190.0),
      (_status, 'STATUS', 'Status', GridSheetColumnType.text(), 130.0),
      (_amount, 'AMOUNT', 'Amount', GridSheetColumnType.double(), 130.0),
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
          sortable: true,
          textAlign: key == _amount ? TextAlign.end : TextAlign.start,
        ),
    ];
  }

  // 60 orders across four regions, the same on every run.
  List<GridSheetRow> _buildRows() {
    const regions = ['Europe', 'North America', 'Asia Pacific', 'Africa'];
    const products = [
      'Mechanical Keyboard',
      'Monitor Arm',
      'USB-C Hub',
      'Docking Station',
      '4K Monitor',
      'Premium Support',
    ];
    const statuses = ['Open', 'Shipped', 'Delivered'];
    return [
      for (var i = 0; i < 60; i++)
        GridSheetRow(
          key: ValueKey('order_$i'),
          index: i,
          height: Constants.rowHeight,
          data: [
            'ORD-${1001 + i}',
            regions[(i * 7) % regions.length],
            products[(i * 5) % products.length],
            statuses[(i * 3 + i ~/ 4) % statuses.length],
            ((i * 137) % 1200 + 40).toDouble(),
          ],
        ),
    ];
  }
}
