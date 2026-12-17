import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:beposoft/pages/api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:beposoft/pages/ACCOUNTS/csodashboard.dart';
import 'package:beposoft/pages/ACCOUNTS/dashboard.dart';
import 'package:beposoft/pages/ADMIN/Operation_executive_dashboard.dart';
import 'package:beposoft/pages/ADMIN/admin_dashboard.dart';
import 'package:beposoft/pages/ADMIN/ceo_dashboard.dart';
import 'package:beposoft/pages/BDM/bdm_dshboard.dart';
import 'package:beposoft/pages/BDO/bdo_dashboard.dart';
import 'package:beposoft/pages/HR/hr_dashboard.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_admin.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_dashboard.dart';

class RackWiseProductReportPage extends StatefulWidget {
  const RackWiseProductReportPage({super.key});

  @override
  State<RackWiseProductReportPage> createState() => _RackWiseProductReportPageState();
}

class _RackWiseProductReportPageState extends State<RackWiseProductReportPage> {
  static const _blue = Color(0xFF2563EB);
  static const _ink = Color(0xFF172554);
  static const _green = Color(0xFF15803D);
  static const _amber = Color(0xFFB45309);
  static const _summaryLabels = <String, String>{
    'total_warehouses': 'Warehouses', 'total_racks': 'Racks',
    'total_products': 'Products', 'total_records': 'Records',
    'total_rack_stock': 'Rack Stock', 'total_rack_lock': 'Quantities in Invoices',
    'total_available_stock': 'Available Stock', 'total_usable_stock': 'Usable Stock',
    'total_damaged_stock': 'Damaged Stock',
    'total_partially_damaged_stock': 'Partially Damaged Stock',
    'total_liquidation_stock': 'Liquidation Stock', 'total_orders': 'Orders',
    'total_order_items': 'Order Items', 'total_order_quantity': 'Order Quantity',
    'total_lock_order_difference': 'Lock / Order Difference',
  };
  final _client = http.Client();
  final _scroll = ScrollController();
  final _rackText = TextEditingController();
  List<Map<String, dynamic>> _warehouses = [], _racks = [];
  _RackReport? _report;
  _RackFilters _applied = const _RackFilters();
  String _token = '', _warehouseId = '';
  DateTime? _start, _end;
  int _pageSize = 50, _generation = 0, _exportPages = 0;
  bool _loading = true, _lookupsLoading = true, _exporting = false;
  bool _loadingMore = false;
  String? _moreError;
  final _loadedPageFingerprints = <String>{};
  String? _error, _lookupError;
  bool _navigatingBack = false;

  String get _root {
    final root = api.toString().replaceFirst(RegExp(r'/+$'), '');
    return root.endsWith('/api') ? root : '$root/api';
  }
  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token', 'Accept': 'application/json',
  };
  bool get _disabled => _loading || _loadingMore || _exporting || _token.isEmpty;
  bool get _invalidDates => _start != null && _end != null && _start!.isAfter(_end!);
  _RackFilters get _draft => _RackFilters(
    warehouseId: _warehouseId, rackName: _rackText.text.trim(),
    start: _start == null ? '' : _apiDate(_start!),
    end: _end == null ? '' : _apiDate(_end!), pageSize: _pageSize,
  );
  bool get _hasUnapplied => !_draft.sameAs(_applied);
  String _apiDate(DateTime value) => DateFormat('yyyy-MM-dd', 'en_US').format(value);
  String _text(dynamic value, [String fallback = '—']) =>
      value == null || '$value'.trim().isEmpty ? fallback : '$value';
  String _count(dynamic value) {
    if (value == null) return '—';
    final number = num.tryParse('$value');
    if (number == null || !number.isFinite) return _text(value);
    return NumberFormat('#,##0.##', 'en_US').format(number);
  }
  String _displayDate(dynamic value) {
    final date = DateTime.tryParse('$value');
    return date == null ? _text(value) : DateFormat('dd MMM yyyy', 'en_US').format(date);
  }
  String _message(Object error) => error is TimeoutException
      ? 'Request timed out. Please check your connection and try again.'
      : error.toString().replaceFirst('Exception: ', '');

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _initialize();
  }

  @override
  void dispose() {
    _generation++;
    _scroll.removeListener(_onScroll);
    _client.close(); _scroll.dispose(); _rackText.dispose();
    super.dispose();
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _token = prefs.getString('token')?.trim() ?? '';
      if (_token.isEmpty) throw Exception('Authentication required. Please log in again.');
      await Future.wait([_loadLookups(), _fetch(1, _applied)]);
    } catch (error) {
      if (mounted) setState(() {
        _error = _message(error); _loading = false; _lookupsLoading = false;
      });
    }
  }

  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    if (_token.isEmpty) throw Exception('Authentication required. Please log in again.');
    final uri = Uri.parse('$_root/$path').replace(queryParameters: query);
    final response = await _client.get(uri, headers: _headers)
        .timeout(const Duration(seconds: 45));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Session expired or access restricted. Please log in again.');
    }
    dynamic body;
    try { body = jsonDecode(utf8.decode(response.bodyBytes)); }
    catch (_) { throw Exception('Invalid server response (${response.statusCode}).'); }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        (body is Map && body['status'] != null && body['status'] != 'success')) {
      throw Exception(body is Map ? body['message'] ?? body['detail'] ??
          'Request failed (${response.statusCode}).' : 'Request failed (${response.statusCode}).');
    }
    return body;
  }

  Future<void> _loadLookups() async {
    if (!mounted) return;
    setState(() { _lookupsLoading = true; _lookupError = null; });
    final errors = <String>[];
    Future<void> load(String path, bool warehouse) async {
      try {
        final body = await _get(path);
        final values = body is Map ? body['data'] ?? body['results'] : body;
        final rows = _rackMaps(values);
        if (!mounted) return;
        final unique = <String, Map<String, dynamic>>{};
        for (final row in rows) {
          unique[warehouse ? '${row['id']}' : '${row['warehouse_name']}:${row['rack_name']}:${row['id']}'] = row;
        }
        setState(() {
          if (warehouse) { _warehouses = unique.values.toList(); }
          else { _racks = unique.values.toList(); }
        });
      } catch (error) { errors.add('${warehouse ? 'Warehouses' : 'Racks'}: ${_message(error)}'); }
    }
    await Future.wait([load('warehouse/add/', true), load('rack/add/', false)]);
    if (mounted) setState(() { _lookupsLoading = false; _lookupError = errors.isEmpty ? null : errors.join('\n'); });
  }

  Future<_RackReport> _requestPage(int page, _RackFilters filters) async {
    final body = await _get('reports/rack/wise/products/', {
      ...filters.query, 'page': '$page', 'page_size': '${filters.pageSize}',
    });
    final result = _RackReport.fromJson(body);
    if (result.page != page) throw Exception('The server returned a different report page. Please retry.');
    return result;
  }

  Future<void> _fetch(int page, _RackFilters filters) async {
    if (_exporting || !mounted) return;
    final generation = ++_generation;
    setState(() {
      _loading = true; _error = null; _report = null; _applied = filters;
      _loadingMore = false; _moreError = null; _loadedPageFingerprints.clear();
    });
    try {
      final report = await _requestPage(page, filters);
      if (!report.hasNext && report.records.length != report.totalRecords) {
        throw Exception('The API returned an inconsistent record count.');
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _report = report;
        if (report.records.isNotEmpty) _loadedPageFingerprints.add(jsonEncode(report.records));
      });
    } catch (error) {
      if (mounted && generation == _generation) setState(() => _error = _message(error));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
        _checkForMore();
      }
    }
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 350) {
      unawaited(_loadMore());
    }
  }

  void _checkForMore() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _onScroll();
  });

  Future<void> _loadMore({bool retry = false}) async {
    final current = _report;
    if (!mounted || _disabled || current == null || !current.hasNext ||
        (_moreError != null && !retry)) return;
    final generation = _generation;
    final filters = _applied;
    setState(() { _loadingMore = true; _moreError = null; });
    try {
      final next = await _requestPage(current.page + 1, filters);
      if (!mounted || generation != _generation) return;
      if (next.totalRecords != current.totalRecords || next.totalPages != current.totalPages ||
          next.pageSize != current.pageSize) {
        throw Exception('The report changed while loading. Refresh to load the latest records.');
      }
      final fingerprint = jsonEncode(next.records);
      if (next.records.isEmpty || _loadedPageFingerprints.contains(fingerprint)) {
        throw Exception('Pagination did not advance. Refresh and try again.');
      }
      final combined = [...current.records, ...next.records];
      if (combined.length > next.totalRecords || (!next.hasNext && combined.length != next.totalRecords)) {
        throw Exception('The API returned an inconsistent record count. Refresh and try again.');
      }
      setState(() {
        _loadedPageFingerprints.add(fingerprint);
        _report = _RackReport(
          summary: current.summary, racks: current.racks, records: combined,
          page: next.page, pageSize: next.pageSize, totalRecords: next.totalRecords,
          totalPages: next.totalPages, hasNext: next.hasNext, hasPrevious: false,
        );
      });
    } catch (error) {
      if (mounted && generation == _generation) setState(() => _moreError = _message(error));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loadingMore = false);
        _checkForMore();
      }
    }
  }

  Future<void> _applyFilters() async {
    if (_disabled) return;
    if (_invalidDates) { _notice('From Date cannot be later than To Date.'); return; }
    FocusScope.of(context).unfocus();
    await _fetch(1, _draft);
  }

  void _clearFilters() {
    if (_disabled) return;
    setState(() { _warehouseId = ''; _rackText.clear(); _start = null; _end = null; _pageSize = 50; });
    _fetch(1, const _RackFilters());
  }

  List<Map<String, dynamic>> get _rackOptions {
    String name = '';
    for (final row in _warehouses) { if ('${row['id']}' == _warehouseId) name = _text(row['name'], ''); }
    return _racks.where((row) {
      if (_warehouseId.isEmpty) return true;
      final id = row['warehouse_id'] ?? row['warehouse'];
      if (id != null && id is! Map) return '$id' == _warehouseId;
      if (id is Map && id['id'] != null) return '${id['id']}' == _warehouseId;
      return name.isNotEmpty && _text(row['warehouse_name'], '').trim().toLowerCase() == name.trim().toLowerCase();
    }).toList();
  }

  Future<void> _chooseWarehouse() async {
    if (_disabled || _lookupsLoading) return;
    final result = await showDialog<String>(context: context, builder: (_) => _RackChoiceDialog(
      title: 'Select Warehouse', selected: _warehouseId,
      options: {for (final row in _warehouses) '${row['id']}':
        '${_text(row['name'])}${_text(row['location'], '').isEmpty ? '' : ' · ${row['location']}'}'},
      clearLabel: 'All warehouses',
    ));
    if (result == null || !mounted) return;
    setState(() { if (_warehouseId != result) _rackText.clear(); _warehouseId = result; });
  }

  Future<void> _chooseRack() async {
    if (_disabled || _lookupsLoading) return;
    final options = <String, String>{};
    for (final row in _rackOptions) {
      final name = _text(row['rack_name'], '').trim();
      if (name.isEmpty) continue;
      final columns = row['column_names'];
      final detail = columns is List ? columns.join(', ') : _text(columns, '');
      options[name] = '$name${detail.isEmpty ? '' : ' · $detail'}';
    }
    final result = await showDialog<String>(context: context, builder: (_) => _RackChoiceDialog(
      title: 'Select Rack', selected: _rackText.text.trim(), options: options, clearLabel: 'All racks',
    ));
    if (result != null && mounted) setState(() => _rackText.text = result);
  }

  Future<void> _pickDate(bool start) async {
    if (_disabled) return;
    var initial = (start ? _start : _end) ?? DateTime.now();
    final first = DateTime(1900), last = DateTime(2200, 12, 31);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final date = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last,
      helpText: start ? 'From Date' : 'To Date');
    if (date != null && mounted) setState(() { if (start) { _start = date; } else { _end = date; } });
  }

  Future<void> _export() async {
    if (_disabled || _report == null) return;
    final filters = _applied;
    setState(() { _exporting = true; _exportPages = 0; });
    try {
      final all = <Map<String, dynamic>>[];
      _RackReport? first;
      var page = 1;
      final fingerprints = <String>{};
      while (mounted) {
        final result = await _requestPage(page, filters);
        first ??= result;
        if (result.totalRecords != first.totalRecords || result.totalPages != first.totalPages || result.pageSize != first.pageSize) {
          throw Exception('The report changed during export. Please refresh and retry.');
        }
        if (result.records.isNotEmpty && !fingerprints.add(jsonEncode(result.records))) {
          throw Exception('The API repeated a page. Export stopped to avoid duplicate data.');
        }
        all.addAll(result.records);
        if (all.length > first.totalRecords) throw Exception('Invalid export record count.');
        if (!mounted) return;
        setState(() => _exportPages = page);
        if (!result.hasNext) break;
        if (result.records.isEmpty || page >= result.totalPages) {
          throw Exception('Invalid pagination received. Export stopped to avoid an incomplete report.');
        }
        page++;
      }
      if (!mounted || first == null) return;
      if (all.length != first.totalRecords) {
        throw Exception('Fetched ${all.length} of ${first.totalRecords} records. Please refresh and retry.');
      }
      if (all.isEmpty) { _notice('No products to export for the applied filters.'); return; }
      final now = DateTime.now();
      final bytes = await compute(_rackWorkbook, <String, dynamic>{
        'summary': first.summary, 'rack_summary': first.racks, 'records': all,
        'filters': filters.query, 'generated_at': DateFormat('dd/MM/yyyy, HH:mm:ss', 'en_US').format(now),
      });
      if (!mounted) return;
      if (bytes.isEmpty) throw Exception('The Excel file could not be generated.');
      final directory = await getApplicationDocumentsDirectory();
      final filename = 'Rack_Wise_Products_${DateFormat('yyyyMMdd_HHmmss', 'en_US').format(now)}.xlsx';
      final file = File('${directory.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      _notice('Excel exported successfully.');
      final result = await OpenFilex.open(file.path);
      if (mounted && result.type != ResultType.done) {
        _notice('Excel saved, but could not be opened. ${result.message}');
      }
    } catch (error) { _notice('Excel export failed. ${_message(error)}'); }
    finally {
      if (mounted) {
        setState(() => _exporting = false);
        _checkForMore();
      }
    }
  }

  Future<void> _navigateBack() async {
    if (!mounted || _navigatingBack) return;
    _navigatingBack = true;
    try {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final department = prefs.getString('department');
    final Widget destination;
    switch (department) {
      case 'BDO':
        destination = bdo_dashbord();
        break;
      case 'BDM':
        destination = bdm_dashbord();
        break;
      case 'HR':
        destination = HrDashboard();
        break;
      case 'warehouse':
        destination = WarehouseDashboard();
        break;
      case 'COO':
      case 'CEO':
        destination = ceo_dashboard();
        break;
      case 'CSO':
        destination = cso_dashboard();
        break;
      case 'ADMIN':
        destination = admin_dashboard();
        break;
      case 'OPERATIONS':
        destination = OperationsExecutiveDashboard();
        break;
      case 'Warehouse Admin':
        destination = WarehouseAdmin();
        break;
      default:
        destination = dashboard();
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => destination),
    );
    } catch (_) {
      _navigatingBack = false;
      _notice('Unable to return to the dashboard. Please try again.');
    }
  }

  InputDecoration _decoration(String label, {Widget? suffix}) => InputDecoration(
    labelText: label, filled: true, fillColor: Colors.white, suffixIcon: suffix,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: Color(0xFFCED4DA))),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  );

  Widget _panel(String title, Widget child, {Widget? trailing}) => Container(
    width: double.infinity, padding: const EdgeInsets.all(16), margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6),
      border: Border.all(color: const Color(0xFFE2E8F0))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(title, style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w700))),
        if (trailing != null) trailing]), const SizedBox(height: 18), child,
    ]),
  );

  Widget _grid(List<Widget> children, {bool filters = false, bool metrics = false}) => LayoutBuilder(
    builder: (context, box) {
      final columns = filters ? (box.maxWidth < 768 ? 1 : 4)
          : metrics ? (box.maxWidth < 992 ? 2 : 4)
          : box.maxWidth < 768 ? 2 : box.maxWidth < 1200 ? 3 : 4;
      final width = (box.maxWidth - 16 * (columns - 1)) / columns;
      return Wrap(spacing: 16, runSpacing: 16,
        children: [for (final child in children) SizedBox(width: width, child: child)]);
    },
  );

  Widget _alert(String message, {Color color = _amber}) => Container(
    width: double.infinity, padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
    child: Text(message, style: TextStyle(color: color, height: 1.5)),
  );

  Widget _badge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(30)),
    child: Text(label, style: TextStyle(color: color == _amber ? const Color.fromARGB(255, 255, 255, 255) : Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
  );

  Widget _dateControl(bool start) {
    final date = start ? _start : _end;
    return InkWell(onTap: _disabled ? null : () => _pickDate(start),
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(decoration: _decoration(start ? 'From Date' : 'To Date',
        suffix: date == null ? const Icon(Icons.calendar_today_outlined, size: 20)
          : IconButton(tooltip: 'Clear date', onPressed: _disabled ? null : () => setState(() {
              if (start) { _start = null; } else { _end = null; }
            }), icon: const Icon(Icons.close, size: 18))),
        child: Text(date == null ? 'All dates' : _displayDate(date), style: const TextStyle(fontSize: 14))),
    );
  }

  Widget _filters() {
    final warehouse = _warehouses.where((row) => '${row['id']}' == _warehouseId);
    return _panel('Report Filters', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_lookupsLoading) const Padding(padding: EdgeInsets.only(bottom: 14), child: Row(children: [
        SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 8),
        Expanded(child: Text('Loading warehouse and rack options…', style: TextStyle(color: Colors.blueGrey, fontSize: 12))),
      ])),
      if (_lookupError != null) ...[
        _alert(_lookupError!), TextButton.icon(onPressed: _lookupsLoading || _token.isEmpty ? null : _loadLookups,
          icon: const Icon(Icons.refresh), label: const Text('Reload warehouse and rack options')),
      ],
      _grid([
        InkWell(onTap: _disabled || _lookupsLoading ? null : _chooseWarehouse,
          child: InputDecorator(decoration: _decoration('Warehouse', suffix: const Icon(Icons.expand_more)),
            child: Text(warehouse.isEmpty ? 'All warehouses'
              : '${_text(warehouse.first['name'])}${_text(warehouse.first['location'], '').isEmpty ? '' : ' · ${warehouse.first['location']}'}'))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(controller: _rackText, enabled: !_disabled,
            decoration: _decoration('Rack Name').copyWith(hintText: 'All racks'),
            onChanged: (_) => setState(() {}), onSubmitted: (_) => _applyFilters())),
          const SizedBox(width: 6),
          SizedBox(height: 54, child: OutlinedButton(
            onPressed: _disabled || _lookupsLoading ? null : _chooseRack,
            child: const Text('Choose'))),
        ]),
        _dateControl(true), _dateControl(false),
      ], filters: true), const SizedBox(height: 16),
      if (_invalidDates) _alert('From Date cannot be later than To Date.', color: Colors.red),
      if (_hasUnapplied && !_loading) _alert('Filters have changed. Apply them to update the report. Excel exports the applied report.', color: _blue),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton(onPressed: _disabled || _invalidDates ? null : _applyFilters,
          child: const Text('Apply Filters'),
          style: FilledButton.styleFrom(backgroundColor: _blue)),
        OutlinedButton(onPressed: _disabled ? null : _clearFilters, child: const Text('Clear Filters')),
        TextButton(onPressed: _disabled ? null : () => _fetch(1, _applied), child: const Text('Refresh')),
      ]),
    ]), trailing: _badge('${_applied.query.length} applied', _blue));
  }

  Widget _metric(String label, dynamic value, Color color) => Container(
    width: double.infinity, padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white,
      border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(6)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
      const SizedBox(height: 6),
      Text(_count(value), style: TextStyle(color: color, fontSize: 25, fontWeight: FontWeight.w800)),
    ]),
  );

  Widget _summary(_RackReport report) {
    final s = report.summary;
    return Column(children: [
      _grid([
        _metric('Rack Stock', s['total_rack_stock'], _blue),
        _metric('Quantities in Invoices', s['total_rack_lock'], _amber),
        _metric('Available Stock', s['total_available_stock'], _green),
        _metric('Order Quantity', s['total_order_quantity'], const Color(0xFF7C3AED)),
      ], metrics: true), const SizedBox(height: 16),
      _panel('Report Overview', _grid([
        for (final entry in _summaryLabels.entries)
          _value(entry.value, _count(s[entry.key]), warning: entry.key == 'total_lock_order_difference' && _nonZero(s[entry.key])),
      ]), trailing: _badge('API summary', _blue)),
    ]);
  }

  bool _nonZero(dynamic value) {
    final number = num.tryParse('$value');
    return number != null && number.isFinite && number != 0;
  }
  Widget _value(String label, String value, {bool warning = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.blueGrey, fontSize: 12)), const SizedBox(height: 6),
      Text(value, style: TextStyle(color: warning ? Colors.red : _ink, fontWeight: FontWeight.w700, fontSize: 14)),
    ],
  );

  Widget _table(List<String> headers, List<List<String>> rows) => SingleChildScrollView(
    key: PageStorageKey<String>('rack-report-table:${headers.join("|")}'),
    scrollDirection: Axis.horizontal,
    child: DataTable(
      border: TableBorder.all(color: const Color(0xFFDEE2E6), width: 1),
      headingRowColor: const WidgetStatePropertyAll(Color(0xFFF1F5F9)),
      headingTextStyle: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 13),
      dataRowMinHeight: 48, dataRowMaxHeight: 150, columnSpacing: 20,
      columns: [for (final label in headers) DataColumn(label: Text(label))],
      rows: [for (var i = 0; i < rows.length; i++) DataRow(
        color: WidgetStateProperty.resolveWith<Color?>((states) => states.contains(WidgetState.hovered)
            ? const Color(0xFFE9ECEF) : i.isOdd ? Colors.white : const Color(0xFFF8F9FA)),
        cells: [for (final value in rows[i]) DataCell(ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 90, maxWidth: 250),
          child: SelectableText(value, style: const TextStyle(fontSize: 13))))])]),
  );

  Widget _rackSummary(_RackReport report) => _panel('Rack Summary', report.racks.isEmpty
      ? const Text('No rack summary returned for this report.')
      : _table(['Warehouse', 'Rack', 'Products', 'Columns', 'Column Names', 'Stock', 'Quantities in Invoices', 'Available', 'Orders', 'Order Qty'], [
          for (final row in report.racks) [
            _text(row['warehouse_name']), _text(row['rack_name']), _count(row['total_products']),
            _count(row['total_columns']), row['column_names'] is List ? (row['column_names'] as List).join(', ') : _text(row['column_names']),
            _count(row['total_rack_stock']), _count(row['total_rack_lock']), _count(row['total_available_stock']),
            _count(row['total_orders']), _count(row['total_order_quantity']),
          ],
        ]));

  Widget _product(Map<String, dynamic> row, int index) {
    final stock = _rackMaps(row['stock_details'] ?? []);
    final orders = _rackMaps(row['orders'] ?? []);
    final difference = row['lock_order_difference'];
    return Container(margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(6)),
      child: ExpansionTile(key: PageStorageKey('$_generation:$index:${row['product_id']}:${row['column_name']}'),
        shape: const Border(), collapsedShape: const Border(), tilePadding: const EdgeInsets.all(14),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        title: Text(_text(row['product_name']), style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 14)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_text(row['warehouse_name'])} · Rack ${_text(row['rack_name'])} · ${_text(row['column_name'])}',
            style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
          const SizedBox(height: 8), Wrap(spacing: 8, runSpacing: 8, children: [
            _badge('Stock ${_count(row['rack_stock'])}', _blue),
            _badge('Quantities in Invoices ${_count(row['rack_lock'])}', _amber),
            _badge('Available ${_count(row['available_stock'])}', _green),
            if (_nonZero(difference)) _badge('Difference ${_count(difference)}', Colors.red),
          ]),
        ])),
        children: [
          const Divider(), const SizedBox(height: 12),
          _grid([
            for (final entry in <String, String>{
              'warehouse_id': 'Warehouse ID',
              'size': 'Size', 'color': 'Color', 'unit': 'Unit', 'hsn_code': 'HSN Code',
              'order_quantity': 'Order Quantity', 'total_orders': 'Orders', 'total_order_items': 'Order Items',
              'lock_order_difference': 'Lock / Order Difference',
            }.entries) _value(entry.value, _text(row[entry.key]), warning: entry.key == 'lock_order_difference' && _nonZero(difference)),
            _value('Inventory Record', row['has_inventory_record'] == true ? 'Present' : row['has_inventory_record'] == false ? 'Missing' : '—'),
          ]),
          const SizedBox(height: 22),
          Align(alignment: Alignment.centerLeft, child: Text('Stock Details (${stock.length})',
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w800))), const SizedBox(height: 10),
          if (stock.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('No stock details available.'))
          else _table(['Rack', 'Column', 'Usability', 'Stock', 'Quantities in Invoices', 'Available'], [
            for (final item in stock) [for (final key in ['rack_name', 'column_name', 'usability', 'rack_stock', 'rack_lock', 'available_stock']) _text(item[key])],
          ]),
          const SizedBox(height: 22),
          Align(alignment: Alignment.centerLeft, child: Text('Related Orders (${orders.length})',
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w800))), const SizedBox(height: 10),
          if (orders.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('No related orders in the selected date range.'))
          else _table(['Invoice', 'Date', 'Status', 'Customer', 'Order ID', 'Order Item ID', 'Product', 'Size', 'Color', 'Item Qty', 'Quantity', 'Rack', 'Column'], [
            for (final order in orders) [
              _text(order['invoice']), _displayDate(order['order_date']), _text(order['status']), _text(order['customer_name']),
              _text(order['order_id']), _text(order['order_item_id']), _text(order['product_name'], _text(row['product_name'])),
              _text(order['size'], _text(row['size'])), _text(order['color'], _text(row['color'])),
              _count(order['order_item_quantity']), _count(order['quantity']), _text(order['rack_name'], _text(row['rack_name'])),
              _text(order['column_name'], _text(row['column_name'])),
            ],
          ]),
        ],
      ));
  }

  Widget _products(_RackReport report) => _panel('Products & Related Orders', Column(children: [
    if (report.records.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(children: [Text('No products found', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
        SizedBox(height: 6), Text('Adjust the filters and apply again.', style: TextStyle(color: Colors.blueGrey))]))
    else ...[
      const Align(alignment: Alignment.centerLeft, child: Text('Expand a product to view stock conditions and related orders.',
        style: TextStyle(color: Colors.blueGrey, fontSize: 12))), const SizedBox(height: 16),
      for (var i = 0; i < report.records.length; i++) _product(report.records[i], i),
    ],
    const SizedBox(height: 12),
    Text('Showing ${report.records.length} of ${report.totalRecords} records',
      style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
    const SizedBox(height: 12),
    if (_loadingMore) const Padding(padding: EdgeInsets.symmetric(vertical: 14),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        SizedBox(width: 10), Text('Loading more products…'),
      ]))
    else if (_moreError != null) ...[
      _alert(_moreError!, color: Colors.red),
      OutlinedButton.icon(onPressed: _disabled ? null : () => _loadMore(retry: true),
        icon: const Icon(Icons.refresh), label: const Text('Retry loading more')),
    ]
    else if (report.hasNext) TextButton.icon(
      onPressed: _disabled ? null : () => _loadMore(),
      icon: const Icon(Icons.expand_more), label: const Text('Scroll down to load more'))
    else if (report.records.isNotEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 10),
      child: Text('All matching products loaded.', style: TextStyle(color: Colors.blueGrey))),
  ]), trailing: _badge('${report.records.length} shown', _blue));

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) unawaited(_navigateBack());
    },
    child: Scaffold(
    backgroundColor: const Color(0xFFF4F7FC),
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
      leading: IconButton(
        tooltip: 'Back',
        onPressed: _navigateBack,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Rack Wise Product Report',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'rack-report-excel-export',
      tooltip: 'Export all matching records to Excel',
      backgroundColor: _disabled || _report == null || _report!.totalRecords == 0
          ? Colors.grey : _green,
      foregroundColor: Colors.white,
      onPressed: _disabled || _report == null || _report!.totalRecords == 0 ? null : _export,
      icon: _exporting
          ? const SizedBox(width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(Icons.download_outlined),
      label: Text(_exporting ? 'Exporting…' : 'Excel'),
    ),
    body: SafeArea(child: SingleChildScrollView(
      key: const PageStorageKey<String>('rack-report-main-scroll'),
      controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: double.infinity),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: double.infinity, padding: const EdgeInsets.all(24), margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF172554), Color(0xFF2563EB)]),
              borderRadius: BorderRadius.circular(6)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('WAREHOUSE INTELLIGENCE',
                  style: TextStyle(color: Colors.white, fontSize: 11,
                    letterSpacing: 1.4, fontWeight: FontWeight.w700))),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: _exporting ? 'Exporting Excel…' : 'Export Excel',
                  onPressed: _disabled || _report == null || _report!.totalRecords == 0 ? null : _export,
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  icon: _exporting
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.download_outlined),
                ),
              ]),
              const SizedBox(height: 10), const Text('Rack-wise Product Report', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8), const Text('Review rack availability and compare Quantities in Invoices with order quantities.', style: TextStyle(color: Colors.white70, height: 1.5)),
            ])),
          _filters(),
          if (_exporting) _alert('Exporting Excel — $_exportPages page(s) fetched.', color: _blue),
          if (_loading) _panel('Loading report', const Padding(padding: EdgeInsets.all(30), child: Center(
            child: Column(children: [CircularProgressIndicator(), SizedBox(height: 14), Text('Fetching rack stock and related orders…')]))))
          else if (_error != null) _panel('Unable to load report', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _alert(_error!, color: Colors.red), FilledButton.icon(onPressed: _exporting ? null : () => _token.isEmpty ? _initialize() : _fetch(1, _applied),
              icon: const Icon(Icons.refresh), label: const Text('Retry')),
          ]))
          else if (_report != null) ...[_summary(_report!), _rackSummary(_report!), _products(_report!)],
        ]),
      )))),
    ),
  );
}

class _RackFilters {
  const _RackFilters({this.warehouseId = '', this.rackName = '', this.start = '', this.end = '', this.pageSize = 50});
  final String warehouseId, rackName, start, end;
  final int pageSize;
  Map<String, String> get query => {
    if (warehouseId.isNotEmpty) 'warehouse_id': warehouseId,
    if (rackName.isNotEmpty) 'rack_name': rackName,
    if (start.isNotEmpty) 'start_date': start,
    if (end.isNotEmpty) 'end_date': end,
  };
  bool sameAs(_RackFilters other) => warehouseId == other.warehouseId && rackName == other.rackName &&
      start == other.start && end == other.end && pageSize == other.pageSize;
}

List<Map<String, dynamic>> _rackMaps(dynamic value) {
  if (value is! List) throw const FormatException('Invalid record list in API response.');
  return [for (final row in value)
    if (row is Map) Map<String, dynamic>.from(row)
    else throw const FormatException('Invalid record in API response.')];
}

class _RackReport {
  const _RackReport({required this.summary, required this.racks, required this.records,
    required this.page, required this.pageSize, required this.totalRecords, required this.totalPages,
    required this.hasNext, required this.hasPrevious});
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> racks, records;
  final int page, pageSize, totalRecords, totalPages;
  final bool hasNext, hasPrevious;
  factory _RackReport.fromJson(dynamic body) {
    if (body is! Map || body['status'] != 'success' || body['pagination'] is! Map || body['summary'] is! Map) {
      throw const FormatException('Invalid rack report response.');
    }
    final pagination = body['pagination'] as Map;
    int read(String key) {
      final value = int.tryParse('${pagination[key]}');
      if (value == null) throw FormatException('Invalid pagination field: $key.');
      return value;
    }
    final page = read('current_page'), size = read('page_size'), total = read('total_records'), pages = read('total_pages');
    final next = pagination['has_next'], previous = pagination['has_previous'];
    if (page < 1 || size < 1 || total < 0 || pages < 0 || (pages > 0 && page > pages) ||
        next is! bool || previous is! bool) throw const FormatException('Invalid report pagination.');
    final records = _rackMaps(body['data']);
    if (records.length > total || (next && (records.isEmpty || page >= pages))) {
      throw const FormatException('Invalid report record count.');
    }
    for (final row in records) {
      if (row['stock_details'] != null) _rackMaps(row['stock_details']);
      if (row['orders'] != null) _rackMaps(row['orders']);
    }
    return _RackReport(summary: Map<String, dynamic>.from(body['summary'] as Map),
      racks: _rackMaps(body['rack_summary'] ?? []), records: records, page: page, pageSize: size,
      totalRecords: total, totalPages: pages, hasNext: next, hasPrevious: previous);
  }
}

class _RackChoiceDialog extends StatefulWidget {
  const _RackChoiceDialog({required this.title, required this.selected, required this.options, required this.clearLabel});
  final String title, selected, clearLabel;
  final Map<String, String> options;
  @override
  State<_RackChoiceDialog> createState() => _RackChoiceDialogState();
}

class _RackChoiceDialogState extends State<_RackChoiceDialog> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final rows = widget.options.entries.where((entry) => entry.value.toLowerCase().contains(_query.trim().toLowerCase())).toList();
    return AlertDialog(title: Text(widget.title), content: SizedBox(width: 480,
      height: MediaQuery.sizeOf(context).height * .55,
      child: Column(children: [
        TextField(autofocus: true, decoration: const InputDecoration(hintText: 'Search…', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          onChanged: (value) => setState(() => _query = value)),
        ListTile(leading: const Icon(Icons.clear_all), title: Text(widget.clearLabel), onTap: () => Navigator.pop(context, '')),
        const Divider(height: 1), Expanded(child: rows.isEmpty ? const Center(child: Text('No matching options.'))
          : ListView.builder(itemCount: rows.length, itemBuilder: (context, index) {
              final row = rows[index];
              return ListTile(title: Text(row.value), selected: row.key == widget.selected,
                trailing: row.key == widget.selected ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
                onTap: () => Navigator.pop(context, row.key));
            })),
      ])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))]);
  }
}

// Builds a native XLSX in a background isolate, with no spreadsheet SDK license.
// All API scalar fields are retained. Nested stock and order lists get their own sheets.
Uint8List _rackWorkbook(Map<String, dynamic> input) {
  final records = _rackMaps(input['records']);
  final stock = <Map<String, dynamic>>[], orders = <Map<String, dynamic>>[];
  final products = <Map<String, dynamic>>[];
  for (var i = 0; i < records.length; i++) {
    final row = records[i];
    final context = <String, dynamic>{
      'report_row': i + 1, 'report_warehouse_id': row['warehouse_id'],
      'report_warehouse_name': row['warehouse_name'], 'report_rack_id': row['rack_id'],
      'report_rack_name': row['rack_name'], 'report_column_name': row['column_name'],
      'report_product_id': row['product_id'], 'report_product_name': row['product_name'],
      'report_size': row['size'], 'report_color': row['color'],
    };
    products.add({...row, 'report_row': i + 1}..remove('stock_details')..remove('orders'));
    for (final item in _rackMaps(row['stock_details'] ?? [])) { stock.add({...context, ...item}); }
    for (final order in _rackMaps(row['orders'] ?? [])) { orders.add({...context, ...order}); }
  }
  final summary = Map<String, dynamic>.from(input['summary'] as Map);
  final filters = Map<String, dynamic>.from(input['filters'] as Map);
  bool excludeExcelField(String key) => RegExp(r'^(?:report_)?(?:warehouse|rack|product)_id$', caseSensitive: false).hasMatch(key);
  final sheets = <String, List<List<dynamic>>>{
    'Summary': [
      ['BEPOSOFT · RACK WISE PRODUCT AND ORDER REPORT', ''],
      ['Generated At', input['generated_at']],
      ['Rack Name Filter', filters['rack_name'] ?? 'All racks'],
      ['From Date', filters['start_date'] ?? 'All dates'],
      ['To Date', filters['end_date'] ?? 'All dates'],
      ['Exported Product Records', products.length],
      ['Exported Stock Detail Rows', stock.length],
      ['Exported Related Order Rows', orders.length],
      ['API SUMMARY FIELD', 'VALUE'],
      for (final entry in summary.entries) if (!excludeExcelField(entry.key)) [entry.key, entry.value],
    ],
  };
  void addTable(String name, List<Map<String, dynamic>> rows, List<String> defaults) {
    final headers = <String>{...defaults, for (final row in rows) ...row.keys}
        .where((key) => !excludeExcelField(key)).toList();
    dynamic scalar(dynamic value) => value is List ? value.map((item) => item is Map || item is List ? jsonEncode(item) : '$item').join(', ')
        : value is Map ? jsonEncode(value) : value;
    sheets[name] = [headers, for (final row in rows) [for (final key in headers) scalar(row[key])]];
  }
  addTable('Rack Summary', _rackMaps(input['rack_summary']), ['warehouse_id', 'warehouse_name', 'rack_id', 'rack_name',
    'total_products', 'total_columns', 'column_names', 'total_rack_stock', 'total_rack_lock', 'total_available_stock', 'total_orders', 'total_order_quantity']);
  addTable('Products', products, ['report_row', 'warehouse_id', 'warehouse_name', 'rack_id', 'rack_name', 'column_name',
    'product_id', 'product_name', 'size', 'color', 'unit', 'hsn_code', 'rack_stock', 'rack_lock', 'available_stock',
    'order_quantity', 'total_orders', 'total_order_items', 'lock_order_difference', 'has_inventory_record']);
  addTable('Stock Details', stock, ['report_row', 'report_warehouse_name', 'report_product_id', 'report_product_name',
    'rack_id', 'rack_name', 'column_name', 'usability', 'rack_stock', 'rack_lock', 'available_stock']);
  addTable('Related Orders', orders, ['report_row', 'report_warehouse_name', 'report_product_id', 'report_product_name',
    'invoice', 'order_date', 'status', 'customer_name', 'order_id', 'order_item_id', 'product_name', 'product_id',
    'size', 'color', 'order_item_quantity', 'quantity', 'rack_name', 'column_name']);
  String escape(dynamic value) => '${value ?? ''}'
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;').replaceAll("'", '&apos;');
  String column(int number) {
    var result = '';
    while (number > 0) { number--; result = String.fromCharCode(65 + number % 26) + result; number ~/= 26; }
    return result;
  }
  const declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const spreadsheet = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const relationships = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  final archive = Archive();
  void add(String path, String xml) {
    final bytes = utf8.encode(xml); archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }
  add('[Content_Types].xml', '$declaration<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '${List.generate(sheets.length, (i) => '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>').join()}'
    '</Types>');
  add('_rels/.rels', '$declaration<Relationships xmlns="$relationships">'
    '<Relationship Id="rId1" Type="$office/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  add('xl/workbook.xml', '$declaration<workbook xmlns="$spreadsheet" xmlns:r="$office"><sheets>'
    '${sheets.keys.toList().asMap().entries.map((entry) => '<sheet name="${escape(entry.value)}" sheetId="${entry.key + 1}" r:id="rId${entry.key + 1}"/>').join()}'
    '</sheets></workbook>');
  add('xl/_rels/workbook.xml.rels', '$declaration<Relationships xmlns="$relationships">'
    '${List.generate(sheets.length, (i) => '<Relationship Id="rId${i + 1}" Type="$office/worksheet" Target="worksheets/sheet${i + 1}.xml"/>').join()}'
    '<Relationship Id="rId${sheets.length + 1}" Type="$office/styles" Target="styles.xml"/></Relationships>');
  // Retain raw keys until styling is complete, then rename display labels.
  String displayLabel(String key) => switch (key) {
    'rack_lock' => 'Invoice Products in Rack',
    'total_rack_lock' => 'Total Invoice Products in Rack',
    _ => key,
  };
  const headerColors = <String, String>{
    'Summary': '172554', 'Rack Summary': '1D4ED8', 'Products': '0F766E',
    'Stock Details': '15803D', 'Related Orders': '6D28D9',
  };
  final fontIds = <String, int>{};
  final fontXml = <String>[];
  final fillIds = <String, int>{};
  final fillXml = <String>[
    '<fill><patternFill patternType="none"/></fill>',
    '<fill><patternFill patternType="gray125"/></fill>',
  ];
  final cellStyleIds = <String, int>{};
  final cellStyleXml = <String>[];
  int styleFor({required String background, required String foreground,
      required bool bold, required bool header, required bool numeric}) {
    final fontKey = '$foreground:$bold:$header';
    final font = fontIds.putIfAbsent(fontKey, () {
      final id = fontXml.length;
      fontXml.add('<font>${bold ? '<b/>' : ''}<color rgb="FF$foreground"/>'
        '<sz val="${header ? 12 : 11}"/><name val="Calibri"/></font>');
      return id;
    });
    final fill = fillIds.putIfAbsent(background, () {
      final id = fillXml.length;
      fillXml.add('<fill><patternFill patternType="solid"><fgColor rgb="FF$background"/>'
        '<bgColor indexed="64"/></patternFill></fill>');
      return id;
    });
    final align = header ? 'center' : numeric ? 'right' : 'left';
    final styleKey = '$font:$fill:$align:$header';
    return cellStyleIds.putIfAbsent(styleKey, () {
      final id = cellStyleXml.length;
      cellStyleXml.add('<xf numFmtId="0" fontId="$font" fillId="$fill" borderId="1" xfId="0" '
        'applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
        '<alignment vertical="center" horizontal="$align" wrapText="${header ? 1 : 0}"/></xf>');
      return id;
    });
  }
  var sheetIndex = 0;
  for (final entry in sheets.entries) {
    sheetIndex++;
    final rows = entry.value;
    final isSummary = entry.key == 'Summary';
    final width = rows.fold<int>(1, (max, row) => row.length > max ? row.length : max);
    if (rows.length > 1048576 || width > 16384) {
      throw Exception('${entry.key} exceeds Excel limits. Narrow the filters.');
    }
    final output = StringBuffer('$declaration<worksheet xmlns="$spreadsheet">');
    output.write('<cols>');
    for (var c = 0; c < width; c++) {
      final field = rows.first.length > c ? '${rows.first[c]}' : '';
      final size = isSummary ? 52 : displayLabel(field) != field ? 34
          : field.contains('name') || field.contains('invoice') ? 32 : 22;
      output.write('<col min="${c + 1}" max="${c + 1}" width="$size" customWidth="1"/>');
    }
    output.write('</cols><sheetData>');
    for (var r = 0; r < rows.length; r++) {
      final header = r == 0 || (isSummary && rows[r].isNotEmpty && rows[r][0] == 'API SUMMARY FIELD');
      output.write('<row r="${r + 1}"${header ? ' ht="32" customHeight="1"' : ''}>');
      for (var c = 0; c < rows[r].length; c++) {
        final raw = rows[r][c];
        final key = isSummary ? '${rows[r].isEmpty ? '' : rows[r][0]}'
            : '${rows.first.length > c ? rows.first[c] : ''}';
        final identifier = key == 'id' || key.endsWith('_id') || key == 'hsn_code';
        final numeric = raw is num && raw.isFinite && !identifier;
        var background = r.isEven ? 'F1F5F9' : 'FFFFFF';
        var foreground = '1E293B';
        var bold = isSummary && c == 0;
        if (!header && (!isSummary || c == 1)) {
          if (key == 'rack_stock' || key == 'total_rack_stock') {
            background = 'DBEAFE'; foreground = '1D4ED8'; bold = true;
          } else if (key == 'rack_lock' || key == 'total_rack_lock') {
            background = 'FEF3C7'; foreground = '92400E'; bold = true;
          } else if (key == 'available_stock' || key == 'total_available_stock') {
            background = 'DCFCE7'; foreground = '166534'; bold = true;
          } else if (['order_quantity', 'total_order_quantity', 'order_item_quantity', 'quantity'].contains(key)) {
            background = 'EDE9FE'; foreground = '6D28D9'; bold = true;
          } else if ((key == 'lock_order_difference' || key == 'total_lock_order_difference') &&
              (num.tryParse('$raw') ?? 0) != 0) {
            background = 'FEE2E2'; foreground = 'B91C1C'; bold = true;
          }
        }
        final style = styleFor(background: header ? headerColors[entry.key]! : background,
          foreground: header ? 'FFFFFF' : foreground, bold: header || bold,
          header: header, numeric: numeric);
        final address = '${column(c + 1)}${r + 1}';
        final value = (isSummary && c == 0) || (!isSummary && r == 0)
            ? displayLabel('${raw ?? ''}') : raw;
        if (numeric) {
          output.write('<c r="$address" s="$style"><v>$value</v></c>');
        } else if (value is bool) {
          output.write('<c r="$address" s="$style" t="b"><v>${value ? 1 : 0}</v></c>');
        } else {
          output.write('<c r="$address" s="$style" t="inlineStr"><is>'
            '<t xml:space="preserve">${escape(value)}</t></is></c>');
        }
      }
      output.write('</row>');
    }
    output.write('</sheetData>');
    if (!isSummary && rows.length > 1) output.write('<autoFilter ref="A1:${column(width)}${rows.length}"/>');
    output.write('</worksheet>');
    add('xl/worksheets/sheet$sheetIndex.xml', output.toString());
  }
  const side = '<left style="thin"><color rgb="FFDCE3EB"/></left>'
    '<right style="thin"><color rgb="FFDCE3EB"/></right>'
    '<top style="thin"><color rgb="FFDCE3EB"/></top>'
    '<bottom style="thin"><color rgb="FFDCE3EB"/></bottom><diagonal/>';
  add('xl/styles.xml', '$declaration<styleSheet xmlns="$spreadsheet">'
    '<fonts count="${fontXml.length}">${fontXml.join()}</fonts>'
    '<fills count="${fillXml.length}">${fillXml.join()}</fills>'
    '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border>$side</border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="${cellStyleXml.length}">${cellStyleXml.join()}</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>');
  return Uint8List.fromList(ZipEncoder().encode(archive) ?? <int>[]);
}
