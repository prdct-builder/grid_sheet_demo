import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:grid_sheet/grid_sheet.dart';
import 'package:grid_sheet_demo/design_system/app_theme.dart';

class LargeDataSetGridSheet extends StatefulWidget {
  const LargeDataSetGridSheet({super.key});

  @override
  State<LargeDataSetGridSheet> createState() => _LargeDataSetGridSheetState();
}

class _LargeDataSetGridSheetState extends State<LargeDataSetGridSheet> {
  late final GridSheetManager gridManager;

  late List<String> _columns;
  late List<List<dynamic>> _rows;

  late Map<String, double> _columnWidths;
  late Map<String, String> _columnActualNames;
  late Map<String, GridSheetColumnType> _columnTypes;

  final int _rowsCount = 300000;
  final int _columnsCount = 30;

  @override
  void initState() {
    super.initState();

    _mockData();
  }

  @override
  void dispose() {
    super.dispose();
  }

  List<GridSheetColumn> get columns => _getColumns();
  List<GridSheetRow> get rows => _getRows();

  @override
  Widget build(BuildContext context) {
    // Build style configuration based on current theme
    final styleConfiguration = _buildStyleConfiguration(context);

    return GridSheet(
      columns: columns,
      rows: rows,
      configuration: GridSheetConfiguration(
        showColumnFilters: true,
      ),
      styleConfiguration: styleConfiguration,
      onLoaded: (event) {
        gridManager = event.gridManager;
        log('Table initialized!', name: 'GridSheetTableDemo');
        recordGridLoadTime();
      },
    );
  }

  GridSheetStyleConfiguration _buildStyleConfiguration(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GridSheetStyleConfiguration(
      gridBackgroundColor: colorScheme.surface,
      headerColor: colorScheme.surface,
      filterColor: colorScheme.surface,
      rowColor: colorScheme.surface,
      evenRowColor: isDark
          ? colorScheme.surfaceContainerLow
          : colorScheme.surfaceContainerLowest,
      oddRowColor: colorScheme.surface,
      selectionColor: colorScheme.primary,
      gridBorderColor: colorScheme.outlineVariant,
      rowBorderColor: colorScheme.outlineVariant,
      columnBorderColor: colorScheme.outlineVariant,
      filterRowBorderColor: colorScheme.outlineVariant,
      headerRowBorderColor: colorScheme.outlineVariant,
    );
  }

  List<GridSheetColumn> _getColumns() {
    return _columns.asMap().entries.map((e) {
      final column = e.value;
      final index = e.key;
      final key = '${GridSheetConstants.columnCopyKeyStartsWith}$index';

      final actualName = _columnActualNames[column] ?? column;
      final maxWidth = _columnWidths[column] ?? 120.0;
      final type = _columnTypes[column] ?? GridSheetColumnType.text();

      TextAlign alignment = TextAlign.left;
      if (type.kind == GridSheetColumnKind.integer ||
          type.kind == GridSheetColumnKind.double) {
        alignment = TextAlign.right;
      }

      return GridSheetColumn(
        key: ValueKey<String>(key),
        index: index,
        title: column,
        name: actualName,
        type: type,
        width: maxWidth,
        visible: actualName != 'ID',
        textAlign: alignment,
        editable: index % 4 == 0,
        resizable: true,
        hasTextController: index % 4 == 0,
      );
    }).toList();
  }

  List<GridSheetRow> _getRows() {
    return _rows.asMap().entries.map((e) {
      final index = e.key;
      final rowData = e.value;
      final key = '${GridSheetConstants.rowKeyStartsWith}$index';

      final row = GridSheetRow(
        key: ValueKey<String>(key),
        index: index,
        data: rowData,
      );

      return row;
    }).toList();
  }

  void _mockData() {
    _columns = [
      'Id',
      'Name',
      'Department',
      'Designation',
      'Country',
      'State',
      'Active',
      'Experience',
      'Salary',
      'Bonus',
      'Remarks',
      ...List.generate(_columnsCount - 12, (i) => 'Field${i + 12}'),
    ];

    _columnActualNames = {
      for (final col in _columns) col: col.replaceAll(' ', '').toUpperCase(),
    };

    _columnWidths = {
      for (final col in _columns) col: 140.0,
      'Id': 70.0,
      'Name': 170.0,
      'Department': 160.0,
      'Remarks': 180.0,
    };

    _columnTypes = {
      for (final col in _columns) col: GridSheetColumnType.text(),
      'Id': GridSheetColumnType.integer(),
      'Active': GridSheetColumnType.boolean(),
      'Experience': GridSheetColumnType.double(),
      'Salary': GridSheetColumnType.double(),
      'Bonus': GridSheetColumnType.double(),
    };

    const departments = [
      'Engineering',
      'HR',
      'Finance',
      'Marketing',
      'Sales',
      'Support',
    ];

    const designations = [
      'Developer',
      'Manager',
      'Analyst',
      'Consultant',
      'Executive',
      'Lead',
    ];

    const countries = [
      'India',
      'US',
      'Canada',
      'Germany',
      'Australia',
    ];

    const states = ['AP', 'TS', 'KA', 'MH', 'DL'];

    const remarks = [
      'Good',
      'Excellent',
      'Average',
      'Normal',
      'Top Performer',
    ];

    _rows = List.generate(_rowsCount, (i) {
      final id = i + 1;

      return [
        id,
        'Employee $id',
        departments[i % departments.length],
        designations[i % designations.length],
        countries[i % countries.length],
        states[i % states.length],
        i % 3 != 0,
        (i % 10 + 1).toDouble(),
        35000.0 + (i % 85000),
        2000.0 + (i % 18000),
        remarks[i % remarks.length],

        // Generate the remaining columns.
        ...List.generate(
          _columnsCount - 12,
          (j) => 'Value_${j + 12}_$id',
        ),
      ];
    });
  }
}
