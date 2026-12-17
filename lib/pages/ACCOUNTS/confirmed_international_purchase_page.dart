import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:beposoft/pages/api.dart';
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
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:beposoft/pages/ACCOUNTS/international_purchase_edit_page.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;

/// Uses the existing purchase editor directly unless onEditPurchase is supplied.
/// Excel files are saved to the app documents folder and opened with OpenFilex.
class ConfirmedInternationalPurchasePage extends StatefulWidget {
  const ConfirmedInternationalPurchasePage({
    super.key,
    this.onEditPurchase,
    this.imageBaseUrl,
  });

  final Future<void> Function(BuildContext context, String purchaseId,
      Map<String, dynamic> navigationState)?
      onEditPurchase;
  /// Equivalent to React's VITE_APP_IMAGE. Defaults to the API host root.
  final String? imageBaseUrl;

  @override
  State<ConfirmedInternationalPurchasePage> createState() =>
      _ConfirmedInternationalPurchasePageState();
}

class _ConfirmedInternationalPurchasePageState
    extends State<ConfirmedInternationalPurchasePage> {
  static const _blue = Color(0xFF2563EB);
  static const _ink = Color(0xFF172554);
  static const _labels = <String, String>{
    'buyer': 'Buyer',
    'supplierCountry': 'Supplier Country',
    'prepared_by': 'Prepared By',
    'ordered_by': 'Ordered By',
    'approved_by_1': 'Approved By 1',
    'approved_by_2': 'Approved By 2',
    'approved_by_3': 'Approved By 3',
    'start_date': 'From Date',
    'end_date': 'To Date',
  };
  final _filters = <String, String>{for (final key in _labels.keys) key: ''};
  final _scroll = ScrollController();
  final _client = http.Client();
  final _money = NumberFormat('#,##0.00', 'en_IN');
  final _rows = <Map<String, dynamic>>[];
  final _companies = <Map<String, dynamic>>[];
  final _countries = <Map<String, dynamic>>[];
  final _staff = <Map<String, dynamic>>[];
  Timer? _debounce;
  String? _token;
  String? _error;
  String? _moreError;
  String? _lookupError;
  bool _loading = true;
  bool _loadingMore = false;
  bool _filterLoading = true;
  bool _exporting = false;
  int _generation = 0;
  int _total = 0;
  int? _nextPage;

  String get _root => api.toString().replaceFirst(RegExp(r'/+$'), '');
  bool get _authenticated => _token?.isNotEmpty == true;
  int get _active => _filters.values.where((value) => value.isNotEmpty).length;
  bool get _invalidDates => _filters['start_date']!.isNotEmpty &&
      _filters['end_date']!.isNotEmpty &&
      _filters['start_date']!.compareTo(_filters['end_date']!) > 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _initialize();
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _scroll.dispose();
    _client.close();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      _token = preferences.getString('token')?.trim();
      if (!_authenticated) {
        setState(() {
          _error = 'Authentication required. Please log in again.';
          _loading = false;
          _filterLoading = false;
        });
        return;
      }
      await Future.wait([_loadLookups(), _refresh()]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _message(error);
        _loading = false;
        _filterLoading = false;
      });
    }
  }

  String _message(Object error) {
    if (error is TimeoutException) return 'Request timed out. Please retry.';
    if (error is FormatException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    if (!_authenticated) throw Exception('Authentication required.');
    final response = await _client.get(uri, headers: {
      'Authorization': 'Bearer $_token',
      'Accept': 'application/json',
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Session expired or access restricted. Please log in again.');
    }
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw FormatException('Invalid server response (${response.statusCode}).');
    }
    if (response.statusCode != 200) {
      throw Exception(body is Map
          ? (body['message'] ?? body['detail'] ?? 'Request failed (${response.statusCode}).')
          : 'Request failed (${response.statusCode}).');
    }
    if (body is! Map) throw const FormatException('Invalid API response.');
    return Map<String, dynamic>.from(body);
  }

  List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is! List || value.any((item) => item is! Map)) {
      throw const FormatException('Expected a list of records.');
    }
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<void> _loadLookups() async {
    if (!mounted || !_authenticated) return;
    setState(() { _filterLoading = true; _lookupError = null; });
    final failures = <String>[];
    Future<void> load(String path, List<Map<String, dynamic>> target,
        String label, {bool requireSuccess = false}) async {
      try {
        final body = await _get(Uri.parse('$_root/api/$path'));
        if (requireSuccess && body['status'] != 'success') {
          throw Exception('Unable to load $label.');
        }
        final records = _maps(body['data']);
        final unique = <String, Map<String, dynamic>>{};
        for (final row in records) {
          if (row['id'] != null) unique[row['id'].toString()] = row;
        }
        if (!mounted) return;
        target..clear()..addAll(unique.values);
      } catch (_) {
        failures.add(label);
      }
    }
    await Future.wait([
      load('staffs/', _staff, 'staff'),
      load('country/codes/', _countries, 'countries', requireSuccess: true),
      load('company/data/', _companies, 'companies'),
    ]);
    if (!mounted) return;
    setState(() {
      _filterLoading = false;
      _lookupError = failures.isEmpty ? null : 'Could not load ${failures.join(', ')}.';
    });
  }

  Uri _purchaseUri(int page, Map<String, String> filters) =>
      Uri.parse('$_root/api/international/purchase/filter/').replace(
        queryParameters: {
          'status': 'confirmed',
          for (final entry in filters.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value,
          'page': '$page',
        },
      );

  List<Map<String, dynamic>> _results(Map<String, dynamic> body) => _maps(body['results']);
  bool _hasNext(Map<String, dynamic> body) =>
      body['next'] != null && body['next'] != false && body['next'].toString().isNotEmpty;
  int _count(dynamic value, int fallback) => int.tryParse('$value') ?? fallback;

  void _change(String key, String value) {
    if (_filters[key] == value) return;
    setState(() => _filters[key] = value);
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    // Immediately invalidate both first-page and pagination responses.
    _generation++;
    setState(() {
      _rows.clear(); _total = 0; _nextPage = null;
      _loading = true; _loadingMore = false; _error = null; _moreError = null;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () => _refresh());
  }

  Future<void> _refresh() async {
    _debounce?.cancel();
    final generation = ++_generation;
    final filters = Map<String, String>.from(_filters);
    if (!mounted) return;
    setState(() {
      _rows.clear(); _total = 0; _nextPage = null;
      _loadingMore = false; _moreError = null; _error = null;
      _loading = _authenticated && !_invalidDates;
      if (!_authenticated) _error = 'Authentication required. Please log in again.';
      if (_invalidDates) _error = 'From Date cannot be greater than To Date.';
    });
    if (!_authenticated || _invalidDates) return;
    try {
      final body = await _get(_purchaseUri(1, filters));
      final rows = _results(body);
      if (!mounted || generation != _generation) return;
      setState(() {
        _appendUnique(rows);
        _total = _count(body['count'], _rows.length);
        _nextPage = _hasNext(body) && rows.isNotEmpty ? 2 : null;
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = _message(error));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
        _checkViewport();
      }
    }
  }

  void _appendUnique(List<Map<String, dynamic>> rows) {
    final ids = _rows.where((row) => row['id'] != null).map((row) => '${row['id']}').toSet();
    for (final row in rows) {
      if (row['id'] == null || ids.add('${row['id']}')) _rows.add(row);
    }
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 300) _loadMore();
  }

  void _checkViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });
  }

  Future<void> _loadMore({bool retry = false}) async {
    if (_loading || _loadingMore || _nextPage == null || !_authenticated ||
        _invalidDates || _error != null || (_moreError != null && !retry)) return;
    final generation = _generation;
    final page = _nextPage!;
    final filters = Map<String, String>.from(_filters);
    setState(() { _loadingMore = true; _moreError = null; });
    try {
      final body = await _get(_purchaseUri(page, filters));
      final rows = _results(body);
      if (!mounted || generation != _generation) return;
      setState(() {
        final before = _rows.length;
        _appendUnique(rows);
        _total = _count(body['count'], _total);
        if (_hasNext(body) && rows.isNotEmpty && _rows.length == before) {
          _moreError = 'The server repeated a page. Retry or refresh the list.';
        } else {
          _nextPage = _hasNext(body) && rows.isNotEmpty ? page + 1 : null;
        }
      });
    } catch (error) {
      if (mounted && generation == _generation) setState(() => _moreError = _message(error));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loadingMore = false);
        _checkViewport();
      }
    }
  }

  String _text(dynamic value) => value == null || '$value'.trim().isEmpty ? '-' : '$value';
  double _number(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return number.isFinite ? number : 0;
  }
  String _date(dynamic value) {
    final date = DateTime.tryParse('$value');
    return date == null ? _text(value) : DateFormat('dd-MM-yyyy').format(date);
  }
  String _imageUrl(dynamic path) {
    final value = path?.toString() ?? '';
    if (value.isEmpty) return '-';
    final uri = Uri.tryParse(value);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) return value;
    final base = widget.imageBaseUrl ?? '$_root/';
    return '${base.replaceFirst(RegExp(r'/+$'), '')}/${value.replaceFirst(RegExp(r'^/+'), '')}';
  }

  List<Map<String, dynamic>> _options(String key) => key == 'buyer'
      ? _companies : key == 'supplierCountry' ? _countries : _staff;
  String _optionLabel(String key, Map<String, dynamic> row) {
    if (key == 'supplierCountry') {
      final name = row['country_name']?.toString().trim();
      final displayName = name == null || name.isEmpty ? 'Unknown Country' : name;
      final code = row['country_code']?.toString() ?? '';
      return code.isEmpty ? displayName : '$displayName ($code)';
    }
    final name = row['name']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
    if (key == 'buyer') return 'Company ${row['id']}';
    final username = row['username']?.toString().trim() ?? '';
    return username.isEmpty ? 'Staff ${row['id']}' : username;
  }

  Future<void> _select(String key) async {
    final options = _options(key);
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => _PurchaseOptionDialog(
        title: _labels[key]!,
        selected: _filters[key]!,
        options: [for (final row in options)
          MapEntry('${row['id']}', _optionLabel(key, row))],
      ),
    );
    if (selected != null && mounted) _change(key, selected);
  }

  Future<void> _pickDate(String key) async {
    final first = key == 'end_date'
        ? DateTime.tryParse(_filters['start_date']!) ?? DateTime(1900) : DateTime(1900);
    final last = key == 'start_date'
        ? DateTime.tryParse(_filters['end_date']!) ?? DateTime(2200, 12, 31)
        : DateTime(2200, 12, 31);
    var initial = DateTime.tryParse(_filters[key]!) ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(context: context,
      initialDate: initial, firstDate: first, lastDate: last,
      helpText: _labels[key]);
    if (picked != null && mounted) _change(key, DateFormat('yyyy-MM-dd').format(picked));
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    if (row['id'] == null) { _notice('Purchase ID is missing.'); return; }
    try {
      final navigationState = <String, dynamic>{
        'from': 'confirmed',
        'returnTo': ModalRoute.of(context)?.settings.name ??
            '/international-purchase/confirmed',
      };
      final callback = widget.onEditPurchase;
      if (callback != null) {
        await callback(context, '${row['id']}', navigationState);
      } else {
        final purchaseId = int.tryParse('${row['id']}');
        if (purchaseId == null || purchaseId <= 0) {
          _notice('Invalid purchase ID.');
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute<Map<String, dynamic>>(
            builder: (_) => InternationalPurchaseEditPage(
              id: purchaseId,
              returnTo: navigationState['returnTo'] as String,
              imageBaseUrl: widget.imageBaseUrl,
            ),
          ),
        );
      }
      if (mounted) await _refresh();
    } catch (error) {
      if (mounted) _notice('Unable to open the editor. ${_message(error)}');
    }
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _navigateBack() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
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
  }

  Future<void> _export() async {
    if (_exporting || !_authenticated) return;
    if (_invalidDates) { _notice('Please select a valid date range.'); return; }
    // Snapshot the filters so changes during export cannot mix result sets.
    final filters = Map<String, String>.from(_filters);
    setState(() => _exporting = true);
    xlsio.Workbook? workbook;
    try {
      final purchases = <Map<String, dynamic>>[];
      final seen = <String>{};
      var page = 1;
      while (mounted) {
        final body = await _get(_purchaseUri(page, filters));
        final rows = _results(body);
        final before = purchases.length;
        for (final row in rows) {
          if (row['id'] == null || seen.add('${row['id']}')) purchases.add(row);
        }
        if (!_hasNext(body)) break;
        if (rows.isEmpty || before == purchases.length) {
          throw const FormatException('Export stopped because pagination did not advance. Refresh and retry.');
        }
        page++;
      }
      if (!mounted) return;
      if (purchases.isEmpty) { _notice('No confirmed purchases to export.'); return; }
      await initializeDateFormatting();
      if (!mounted) return;
      workbook = xlsio.Workbook(3);
      final summary = workbook.worksheets[0]..name = 'Summary';
      final orders = workbook.worksheets[1]..name = 'Confirmed Purchases';
      final products = workbook.worksheets[2]..name = 'Product Details';
      final quantity = purchases.fold<double>(0, (sum, row) => sum + _number(row['total_quantity']));
      final total = purchases.fold<double>(0, (sum, row) => sum + _number(row['grand_total']));
      void writeRow(xlsio.Worksheet sheet, int row, List<Object?> values) {
        for (var column = 0; column < values.length; column++) {
          final cell = sheet.getRangeByIndex(row, column + 1);
          final value = values[column];
          if (value is num) { cell.setNumber(value.toDouble()); }
          else { cell.setText(value?.toString() ?? ''); }
        }
      }
      void band(xlsio.Range range, String background, String foreground) {
        range.cellStyle.backColor = background;
        range.cellStyle.fontColor = foreground;
        range.cellStyle.bold = true;
        range.cellStyle.wrapText = true;
        range.rowHeight = 30;
      }
      final summaryRows = <List<Object?>>[
        ['BEPOSOFT - INTERNATIONAL PURCHASE REPORT', ''],
        ['Status', 'Confirmed'],
        ['Generated At', DateFormat('dd-MM-yyyy HH:mm:ss').format(DateTime.now())],
        [],
        ['From Date', filters['start_date']!.isEmpty ? 'All Dates' : filters['start_date']],
        ['To Date', filters['end_date']!.isEmpty ? 'All Dates' : filters['end_date']],
        [], ['TOTAL PURCHASE ORDERS', purchases.length],
        ['TOTAL QUANTITY', quantity], ['TOTAL AMOUNT (CURRENCY UNSPECIFIED)', total],
      ];
      for (var i = 0; i < summaryRows.length; i++) writeRow(summary, i + 1, summaryRows[i]);
      summary.getRangeByName('A1:B1').merge();
      band(summary.getRangeByName('A1:B1'), '#17365D', '#FFFFFF');
      band(summary.getRangeByName('A8:B10'), '#198754', '#FFFFFF');
      summary.getRangeByName('A1:A10').columnWidth = 52;
      summary.getRangeByName('B1:B10').columnWidth = 35;
      summary.getRangeByName('B10').numberFormat = '#,##0.00';
      const purchaseHeaders = ['SL NO', 'INVOICE', 'DATE', 'BUYER',
        'SUPPLIER COMPANY', 'SUPPLIER NAME', 'SUPPLIER EMAIL', 'SUPPLIER PHONE',
        'SUPPLIER ADDRESS', 'SUPPLIER COUNTRY', 'PREPARED BY', 'ORDERED BY',
        'APPROVED BY 1', 'APPROVED BY 2', 'APPROVED BY 3', 'STATUS',
        'TOTAL QUANTITY', 'GRAND TOTAL', 'DESCRIPTION'];
      const productHeaders = ['INVOICE', 'DATE', 'BUYER', 'SUPPLIER COMPANY',
        'PRODUCT NAME', 'COLOR', 'SIZE', 'TOTAL PCS', 'UNIT PRICE', 'TOTAL PRICE', 'NOTE', 'IMAGE'];
      writeRow(orders, 1, purchaseHeaders);
      writeRow(products, 1, productHeaders);
      var productRow = 2;
      for (var i = 0; i < purchases.length; i++) {
        final p = purchases[i];
        writeRow(orders, i + 2, [i + 1, _text(p['invoice']), _text(p['date']),
          _text(p['buyer_name']), _text(p['supplierCompany']), _text(p['supplierName']),
          _text(p['supplierEmail']), _text(p['supplierPhone']), _text(p['supplierAddress']),
          _text(p['supplier_country_name']), _text(p['prepared_by_name']), _text(p['ordered_by_name']),
          _text(p['approved_by_1_name']), _text(p['approved_by_2_name']), _text(p['approved_by_3_name']),
          'Confirmed', _number(p['total_quantity']), _number(p['grand_total']), _text(p['description'])]);
        final items = p['items'] == null ? <Map<String, dynamic>>[] : _maps(p['items']);
        for (final item in items) {
          writeRow(products, productRow++, [_text(p['invoice']), _text(p['date']),
            _text(p['buyer_name']), _text(p['supplierCompany']), _text(item['product_name']),
            _text(item['color']), _text(item['size']), _number(item['total_pcs']),
            _number(item['unit_price']), _number(item['total_price']), _text(item['note']), _imageUrl(item['image'])]);
        }
      }
      void formatSheet(xlsio.Worksheet sheet, int columns, int rows, List<double> widths) {
        band(sheet.getRangeByIndex(1, 1, 1, columns), '#17365D', '#FFFFFF');
        sheet.autoFilters.filterRange = sheet.getRangeByIndex(1, 1, rows, columns);
        sheet.getRangeByName('A2').freezePanes();
        for (var i = 0; i < widths.length; i++) {
          sheet.getRangeByIndex(1, i + 1).columnWidth = widths[i];
        }
      }
      formatSheet(orders, 19, purchases.length + 1,
        [10,24,15,35,35,24,32,22,45,22,25,25,25,25,25,15,20,22,45]);
      formatSheet(products, 12, productRow - 1, [24,15,35,35,45,18,15,15,18,20,40,60]);
      band(orders.getRangeByIndex(2, 16, purchases.length + 1, 16), '#D1E7DD', '#0F5132');
      orders.getRangeByIndex(2, 18, purchases.length + 1, 18).numberFormat = '#,##0.00';
      if (productRow > 2) products.getRangeByIndex(2, 9, productRow - 1, 10).numberFormat = '#,##0.00';
      final bytes = Uint8List.fromList(workbook.saveAsStream());
      if (!mounted) return;
      if (bytes.isEmpty) throw Exception('The generated Excel file is empty.');
      final directory = await getApplicationDocumentsDirectory();
      final fileName =
          'Confirmed_International_Purchases_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      _notice('Excel exported successfully.');
      final result = await OpenFilex.open(file.path);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        _notice('Excel saved, but could not be opened. ${result.message}');
      }
    } catch (error) {
      if (mounted) _notice('Export failed. ${_message(error)}');
    } finally {
      workbook?.dispose();
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _surface(Widget child) => Container(
    width: double.infinity, padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE2E8F0))), child: child);

  Widget _badge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFFD1E7DD), borderRadius: BorderRadius.circular(20)),
    child: const Text('Confirmed', style: TextStyle(color: Color(0xFF0F5132), fontWeight: FontWeight.w700, fontSize: 12)));

  Widget _field(String key) {
    final value = _filters[key]!;
    final isDate = key.endsWith('_date');
    final selected = _options(key).where((row) => '${row['id']}' == value);
    final label = isDate ? _date(value) : selected.isEmpty ? value : _optionLabel(key, selected.first);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: !_authenticated || (!isDate && _filterLoading) ? null
          : () => isDate ? _pickDate(key) : _select(key),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: _labels[key], filled: true, fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          suffixIcon: value.isEmpty ? Icon(isDate ? Icons.calendar_today_outlined : Icons.expand_more, size: 20)
            : IconButton(tooltip: 'Clear ${_labels[key]}', onPressed: () => _change(key, ''), icon: const Icon(Icons.close, size: 18)),
        ),
        child: Text(value.isEmpty ? 'All ${isDate ? 'dates' : _labels[key]!.toLowerCase()}' : label,
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: value.isEmpty ? Colors.blueGrey : _ink, fontSize: 13)),
      ),
    );
  }

  Widget _filtersPanel() => _surface(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
      const Text('Purchase Filters', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _ink)),
      TextButton.icon(onPressed: _active == 0 ? null : () {
        setState(() { for (final key in _filters.keys) { _filters[key] = ''; } });
        _scheduleRefresh();
      }, icon: const Icon(Icons.restart_alt), label: const Text('Clear All Filters')),
    ]),
    const SizedBox(height: 14),
    if (_filterLoading) const Padding(padding: EdgeInsets.only(bottom: 14), child: LinearProgressIndicator(minHeight: 2)),
    if (_lookupError != null) _errorBox(_lookupError!, _loadLookups),
    LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1000 ? 4 : constraints.maxWidth >= 650 ? 3 : constraints.maxWidth >= 440 ? 2 : 1;
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(spacing: 12, runSpacing: 18, children: [
        for (final key in _labels.keys) SizedBox(width: width, child: _field(key)),
        SizedBox(width: width, child: InputDecorator(
          decoration: InputDecoration(labelText: 'Purchase Status', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          child: Align(alignment: Alignment.centerLeft, child: _badge()))),
        SizedBox(width: width, child: FilledButton.icon(
          onPressed: _loading || _invalidDates || !_authenticated ? null : _refresh,
          icon: const Icon(Icons.refresh), label: const Text('Refresh'),
          style: FilledButton.styleFrom(backgroundColor: _blue, minimumSize: const Size(0, 52)))),
      ]);
    }),
    if (_invalidDates) const Padding(padding: EdgeInsets.only(top: 14),
      child: Text('From Date cannot be greater than To Date.', style: TextStyle(color: Colors.red))),
  ]));

  Widget _errorBox(String message, VoidCallback? retry) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Container(padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [Expanded(child: Text(message, style: const TextStyle(color: Color(0xFFBE123C)))),
        if (retry != null) TextButton(onPressed: retry, child: const Text('Retry'))])));

  Widget _metrics() => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 650 ? 3 : 1;
    final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
    final metrics = <(String, int, IconData, Color)>[
      ('Confirmed Purchase Orders', _total, Icons.verified_outlined, const Color(0xFF15803D)),
      ('Loaded Purchase Orders', _rows.length, Icons.list_alt, _blue),
      ('Active Filters', _active, Icons.filter_alt_outlined, const Color(0xFF15803D)),
    ];
    return Wrap(spacing: 12, runSpacing: 12, children: [for (final metric in metrics)
      SizedBox(width: width, child: _surface(Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(metric.$1, style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
          const SizedBox(height: 6), Text('${metric.$2}', style: TextStyle(color: metric.$4, fontSize: 25, fontWeight: FontWeight.w800)),
        ])), Icon(metric.$3, color: metric.$4, size: 28),
      ]))),
    ]);
  });

  Widget _table() {
    const headers = ['#', 'INVOICE NO', 'DATE', 'BUYER', 'SUPPLIER COMPANY',
      'SUPPLIER COUNTRY', 'PREPARED BY', 'ORDERED BY', 'APPROVED BY 1',
      'APPROVED BY 2', 'APPROVED BY 3', 'STATUS', 'TOTAL PCS', 'GRAND TOTAL'];
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
      headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
      headingTextStyle: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 11),
      dataTextStyle: const TextStyle(color: _ink, fontSize: 13),
      dataRowMinHeight: 64, dataRowMaxHeight: 84, columnSpacing: 24,
      columns: [for (var i = 0; i < headers.length; i++) DataColumn(label: Text(headers[i]), numeric: i >= 12)],
      rows: [for (var i = 0; i < _rows.length; i++) _dataRow(_rows[i], i)],
    ));
  }

  DataRow _dataRow(Map<String, dynamic> row, int index) {
    DataCell cell(dynamic value) => DataCell(Text(_text(value)));
    return DataRow(cells: [
      cell(index + 1),
      DataCell(TextButton.icon(onPressed: () => _edit(row),
        icon: const Icon(Icons.edit_outlined, size: 15), label: Text(_text(row['invoice'])))),
      cell(_date(row['date'])), cell(row['buyer_name']),
      DataCell(Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_text(row['supplierCompany']), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (row['supplierName'] != null) Text('${row['supplierName']}', style: const TextStyle(color: Colors.blueGrey, fontSize: 11)),
      ])),
      cell(row['supplier_country_name']), cell(row['prepared_by_name']), cell(row['ordered_by_name']),
      cell(row['approved_by_1_name']), cell(row['approved_by_2_name']), cell(row['approved_by_3_name']),
      DataCell(_badge()), cell(NumberFormat('#,##0.########', 'en_IN').format(_number(row['total_quantity']))),
      DataCell(Text(_money.format(_number(row['grand_total'])),
        style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w800))),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F7FC),
    appBar: AppBar(backgroundColor: Colors.white, foregroundColor: _ink,
      leading: IconButton(tooltip: 'Back', onPressed: _navigateBack,
        icon: const Icon(Icons.arrow_back)),
      title: const Text('Confirmed International Purchases', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor: const Color(0xFF15803D),
      foregroundColor: Colors.white,
      onPressed: _exporting || !_authenticated || _invalidDates ? null : _export,
      icon: _exporting
          ? const SizedBox(width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(Icons.download_outlined),
      label: Text(_exporting ? 'Exporting…' : 'Excel'),
    ),
    body: SafeArea(child: RefreshIndicator(onRefresh: _refresh,
      child: SingleChildScrollView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1500),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('International Purchase / Confirmed Purchases', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
            const SizedBox(height: 16), _metrics(),
            const SizedBox(height: 16), _filtersPanel(), const SizedBox(height: 16),
            _surface(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('CONFIRMED INTERNATIONAL PURCHASES', style: TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 5), Text('Showing ${_rows.length} of $_total records', style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
                ]), _badge(),
                OutlinedButton.icon(onPressed: _exporting || !_authenticated || _invalidDates ? null : _export,
                  icon: _exporting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined),
                  label: Text(_exporting ? 'Exporting all pages…' : 'Export Excel')),
              ]),
              const SizedBox(height: 18),
              if (_loading) const Center(child: Padding(padding: EdgeInsets.all(40), child: Column(children: [
                CircularProgressIndicator(), SizedBox(height: 16), Text('Loading confirmed international purchases…'),
              ]))) else ...[
                if (_error != null) _errorBox(_error!, _authenticated && !_invalidDates ? _refresh : null),
                if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(children: [
                  const Icon(Icons.inventory_2_outlined, size: 40, color: Colors.blueGrey),
                  const SizedBox(height: 12), Text(_error == null ? 'No confirmed international purchases found.' : 'Unable to display purchase records.', textAlign: TextAlign.center),
                ]))) else _table(),
                const SizedBox(height: 18),
                if (_moreError != null) _errorBox(_moreError!, () => _loadMore(retry: true)),
                Center(child: _loadingMore ? const Padding(padding: EdgeInsets.all(12), child: Column(children: [
                  CircularProgressIndicator(strokeWidth: 2), SizedBox(height: 10), Text('Loading more purchases…'),
                ])) : _nextPage != null && _error == null && _moreError == null
                  ? OutlinedButton(onPressed: _loadMore, child: const Text('Load More'))
                  : _nextPage == null && _rows.isNotEmpty && _error == null
                    ? const Text('All confirmed purchases loaded.', style: TextStyle(color: Colors.blueGrey))
                    : const SizedBox.shrink()),
              ],
            ])), const SizedBox(height: 96),
          ])),
        )),
      ),
    )),
  );
}

class _PurchaseOptionDialog extends StatefulWidget {
  const _PurchaseOptionDialog({required this.title, required this.selected, required this.options});
  final String title;
  final String selected;
  final List<MapEntry<String, String>> options;
  @override
  State<_PurchaseOptionDialog> createState() => _PurchaseOptionDialogState();
}

class _PurchaseOptionDialogState extends State<_PurchaseOptionDialog> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final options = widget.options.where((option) => option.value.toLowerCase().contains(_query.toLowerCase())).toList();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(width: 440, height: 420, child: Column(children: [
        TextField(autofocus: true, decoration: const InputDecoration(
          hintText: 'Search…', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          onChanged: (value) => setState(() => _query = value)),
        const SizedBox(height: 8),
        ListTile(title: const Text('All / Clear selection'), leading: const Icon(Icons.clear),
          onTap: () => Navigator.pop(context, '')),
        const Divider(height: 1),
        Expanded(child: options.isEmpty ? const Center(child: Text('No results found'))
          : ListView.builder(itemCount: options.length, itemBuilder: (context, index) {
            final option = options[index];
            return ListTile(title: Text(option.value), selected: widget.selected == option.key,
              trailing: widget.selected == option.key ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
              onTap: () => Navigator.pop(context, option.key));
          })),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}
