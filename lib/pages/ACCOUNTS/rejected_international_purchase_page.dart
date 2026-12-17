import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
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
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef OpenRejectedPurchase =
    Future<void> Function(
      BuildContext context,
      Map<String, dynamic> purchase,
      Map<String, String> navigationState,
    );

/// Uses the same API root and Bearer token storage as InternationalPurchasePage.
/// Opens InternationalPurchaseEditPage directly unless onOpenPurchase is supplied.
class RejectedInternationalPurchasePage extends StatefulWidget {
  const RejectedInternationalPurchasePage({
    super.key,
    this.onOpenPurchase,
    this.imageBaseUrl,
    this.returnTo = '/international-purchase/rejected',
  });
  final OpenRejectedPurchase? onOpenPurchase;

  /// Flutter equivalent of VITE_APP_IMAGE; defaults to the API origin.
  final String? imageBaseUrl;
  final String returnTo;

  @override
  State<RejectedInternationalPurchasePage> createState() =>
      _RejectedInternationalPurchasePageState();
}

class _RejectedInternationalPurchasePageState
    extends State<RejectedInternationalPurchasePage> {
  static const _primary = Color(0xFF556EE6);
  static const _ink = Color(0xFF253858);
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
  final _horizontal = ScrollController();
  final _lookupClient = http.Client();
  http.Client? _listClient;
  http.Client? _exportClient;
  Timer? _debounce;
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _staff = [], _companies = [], _countries = [];
  final _lookupErrors = <String>[];
  String? _token, _error;
  bool _loading = true, _loadingMore = false, _filterLoading = true;
  bool _exportLoading = false, _opening = false;
  int _total = 0, _generation = 0;
  int? _nextPage;

  String get _root {
    final root = api.toString().replaceFirst(RegExp(r'/+$'), '');
    return root.endsWith('/api') ? root : '$root/api';
  }

  bool get _authenticated => _token?.isNotEmpty == true;
  int get _active => _filters.values.where((value) => value.isNotEmpty).length;
  bool get _invalidDates =>
      _filters['start_date']!.isNotEmpty &&
      _filters['end_date']!.isNotEmpty &&
      _filters['start_date']!.compareTo(_filters['end_date']!) > 0;
  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token',
    'Accept': 'application/json',
  };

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
    _lookupClient.close();
    _listClient?.close();
    _exportClient?.close();
    _scroll.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _token = prefs.getString('token')?.trim();
      if (!_authenticated) {
        setState(() {
          _loading = false;
          _filterLoading = false;
          _error = 'Authentication required. Please log in again.';
        });
        return;
      }
      _scheduleReload(immediate: true);
      await _loadLookups();
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _filterLoading = false;
          _error = _message(error);
        });
    }
  }

  String _message(Object error) => error is TimeoutException
      ? 'Request timed out. Please try again.'
      : error.toString().replaceFirst('Exception: ', '');

  Future<Map<String, dynamic>> _get(http.Client client, Uri uri) async {
    final response = await client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 45));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception(
        'Session expired or access restricted. Please log in again.',
      );
    }
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw Exception('Invalid server response (${response.statusCode}).');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        body is Map
            ? body['message'] ??
                  body['detail'] ??
                  'Request failed (${response.statusCode}).'
            : 'Request failed (${response.statusCode}).',
      );
    }
    if (body is! Map) throw Exception('Invalid API response.');
    return Map<String, dynamic>.from(body);
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    if (value is! List) throw Exception('Invalid records in API response.');
    return value.map((row) {
      if (row is! Map) throw Exception('Invalid record in API response.');
      return Map<String, dynamic>.from(row);
    }).toList();
  }

  Future<void> _loadLookups() async {
    if (!_authenticated) return;
    setState(() {
      _filterLoading = true;
      _lookupErrors.clear();
    });
    Future<void> load(
      String path,
      String label,
      void Function(List<Map<String, dynamic>>) assign,
    ) async {
      try {
        final body = await _get(_lookupClient, Uri.parse('$_root/$path'));
        if (path == 'country/codes/' && body['status'] != 'success') {
          throw Exception('Failed to fetch country codes.');
        }
        final rows = _rows(body['data'] ?? body['results'] ?? []);
        if (mounted) setState(() => assign(rows));
      } catch (error) {
        if (mounted)
          setState(() => _lookupErrors.add('$label: ${_message(error)}'));
      }
    }

    await Future.wait([
      load('staffs/', 'Staff', (rows) => _staff = rows),
      load('company/data/', 'Companies', (rows) => _companies = rows),
      load('country/codes/', 'Countries', (rows) => _countries = rows),
    ]);
    if (mounted) setState(() => _filterLoading = false);
  }

  Uri _purchaseUri(int page, Map<String, String> filters) =>
      Uri.parse('$_root/international/purchase/filter/').replace(
        queryParameters: {
          'status': 'rejected',
          for (final entry in filters.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value,
          'page': '$page',
        },
      );

  void _changeFilter(String field, String value) {
    if (_filters[field] == value) return;
    _filters[field] = value;
    _scheduleReload();
  }

  void _scheduleReload({bool immediate = false}) {
    _debounce?.cancel();
    _listClient?.close();
    final generation = ++_generation;
    setState(() {
      _purchases = [];
      _total = 0;
      _nextPage = null;
      _loadingMore = false;
      _error = !_authenticated
          ? 'Authentication required.'
          : _invalidDates
          ? 'From Date cannot be greater than To Date.'
          : null;
      _loading = _error == null;
    });
    if (_error != null) return;
    if (immediate) {
      unawaited(_fetchFirst(generation));
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 350),
        () => unawaited(_fetchFirst(generation)),
      );
    }
  }

  Future<void> _fetchFirst(int generation) async {
    final client = http.Client();
    _listClient = client;
    try {
      final body = await _get(client, _purchaseUri(1, Map.of(_filters)));
      final rows = _rows(body['results']);
      if (!mounted || generation != _generation) return;
      setState(() {
        _purchases = _deduplicate(rows);
        _total = int.tryParse('${body['count']}') ?? rows.length;
        _nextPage = body['next'] != null && body['next'] != '' ? 2 : null;
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = _message(error));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
        _checkForMore();
      }
    }
  }

  List<Map<String, dynamic>> _deduplicate(List<Map<String, dynamic>> rows) {
    final seen = <String>{};
    return rows
        .where((row) => row['id'] == null || seen.add('${row['id']}'))
        .toList();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 300) {
      unawaited(_loadMore());
    }
  }

  void _checkForMore() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _onScroll();
  });

  Future<void> _loadMore() async {
    final page = _nextPage;
    final client = _listClient;
    if (page == null ||
        client == null ||
        _loading ||
        _loadingMore ||
        _error != null ||
        _invalidDates ||
        !_authenticated)
      return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final body = await _get(client, _purchaseUri(page, Map.of(_filters)));
      final rows = _rows(body['results']);
      if (!mounted || generation != _generation) return;
      setState(() {
        final merged = _deduplicate([..._purchases, ...rows]);
        final progressed = merged.length > _purchases.length;
        _purchases = merged;
        _total = int.tryParse('${body['count']}') ?? _total;
        _nextPage = body['next'] != null && body['next'] != '' && progressed
            ? page + 1
            : null;
      });
    } catch (error) {
      if (mounted && generation == _generation)
        setState(() => _error = _message(error));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loadingMore = false);
        _checkForMore();
      }
    }
  }

  Future<void> _openPurchase(Map<String, dynamic> purchase) async {
    if (_opening) return;
    if (purchase['id'] == null) {
      _notice('Purchase ID is missing.');
      return;
    }
    final state = {
      'from': 'rejected',
      'returnTo': ModalRoute.of(context)?.settings.name ?? widget.returnTo,
    };
    _opening = true;
    try {
      if (widget.onOpenPurchase != null) {
        await widget.onOpenPurchase!(context, Map.of(purchase), state);
      } else {
        final purchaseId = int.tryParse('${purchase['id']}');
        if (purchaseId == null || purchaseId <= 0) {
          _notice('Invalid purchase ID.');
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute<Map<String, dynamic>>(
            builder: (_) => InternationalPurchaseEditPage(
              id: purchaseId,
              returnTo: state['returnTo']!,
              imageBaseUrl: widget.imageBaseUrl,
            ),
          ),
        );
      }
    } catch (error) {
      _notice('Unable to open the purchase. ${_message(error)}');
    } finally {
      _opening = false;
    }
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
    if (_exportLoading || _loading || !_authenticated) return;
    if (_invalidDates) {
      _notice('Please select a valid date range.');
      return;
    }
    final snapshot = Map<String, String>.of(_filters);
    final client = http.Client();
    _exportClient = client;
    setState(() => _exportLoading = true);
    try {
      final all = <Map<String, dynamic>>[];
      final seen = <String>{};
      var page = 1;
      while (mounted) {
        final body = await _get(client, _purchaseUri(page, snapshot));
        if (!mounted) return;
        final rows = _rows(body['results']);
        var added = 0;
        for (final row in rows) {
          if (row['id'] == null || seen.add('${row['id']}')) {
            all.add(row);
            added++;
          }
        }
        if (body['next'] == null || body['next'] == '' || rows.isEmpty) break;
        if (added == 0)
          throw Exception(
            'Pagination repeated a page. Export cancelled to avoid an incomplete report.',
          );
        page++;
      }
      if (!mounted) return;
      if (all.isEmpty) {
        _notice('No rejected purchases to export.');
        return;
      }
      await initializeDateFormatting('en_IN');
      if (!mounted) return;
      final imageBase = widget.imageBaseUrl ?? Uri.parse(_root).origin;
      final bytes = await compute(_buildRejectedWorkbook, <String, dynamic>{
        'purchases': all,
        'filters': snapshot,
        'imageBase': imageBase,
        'generatedAt': DateFormat(
          'dd/MM/yyyy, HH:mm:ss',
          'en_IN',
        ).format(DateTime.now()),
      });
      if (!mounted) return;
      if (bytes.isEmpty) throw Exception('The generated Excel file is empty.');
      final directory = await getApplicationDocumentsDirectory();
      final fileName =
          'Rejected_International_Purchases_${DateFormat('yyyy-MM-dd').format(DateTime.now().toUtc())}.xlsx';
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
      _notice('Failed to export rejected purchases. ${_message(error)}');
    } finally {
      client.close();
      if (identical(_exportClient, client)) _exportClient = null;
      if (mounted) setState(() => _exportLoading = false);
    }
  }

  String _text(dynamic value, [String fallback = '-']) =>
      value == null || '$value'.isEmpty ? fallback : '$value';
  String _amount(dynamic value) =>
      NumberFormat('#,##0.00', 'en_IN').format(_reportNumber(value));
  String _date(dynamic value) {
    final date = DateTime.tryParse('$value');
    return date == null ? '-' : DateFormat('dd-MM-yyyy').format(date);
  }

  InputDecoration _decoration(String label, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFDCE1EB)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
      );

  List<_FilterOption> _options(String key) {
    final rows = key == 'buyer'
        ? _companies
        : key == 'supplierCountry'
        ? _countries
        : _staff;
    final unique = <String, _FilterOption>{};
    for (final row in rows) {
      if (row['id'] == null) continue;
      final id = '${row['id']}';
      final label = key == 'buyer'
          ? _text(row['name'], 'Company $id')
          : key == 'supplierCountry'
          ? '${_text(row['country_name'], 'Unknown Country')}${_text(row['country_code'], '').isEmpty ? '' : ' (${row['country_code']})'}'
          : _text(row['name'], _text(row['username'], 'Staff $id'));
      unique[id] = _FilterOption(id, label);
    }
    return unique.values.toList();
  }

  Future<void> _choose(String key) async {
    final options = _options(key);
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _SearchFilterDialog(
        title: _labels[key]!,
        options: options,
        selected: _filters[key]!,
      ),
    );
    if (value != null && mounted) _changeFilter(key, value);
  }

  Widget _select(String key) {
    final matches = _options(key).where((option) => option.id == _filters[key]);
    return InkWell(
      onTap: !_authenticated || _filterLoading ? null : () => _choose(key),
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: _decoration(
          _labels[key]!,
          suffix: _filters[key]!.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear ${_labels[key]}',
                  onPressed: () => _changeFilter(key, ''),
                  icon: const Icon(Icons.close, size: 18),
                )
              : const Icon(Icons.expand_more),
        ),
        child: Text(
          matches.isEmpty
              ? (_filterLoading
                    ? 'Loading…'
                    : 'Search ${_labels[key]!.toLowerCase()}…')
              : matches.first.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Future<void> _pickDate(String key) async {
    final start = DateTime.tryParse(_filters['start_date']!);
    final end = DateTime.tryParse(_filters['end_date']!);
    final first = key == 'end_date' ? start ?? DateTime(1900) : DateTime(1900);
    final last = key == 'start_date'
        ? end ?? DateTime(2200, 12, 31)
        : DateTime(2200, 12, 31);
    var initial =
        DateTime.tryParse(_filters[key]!) ?? DateUtils.dateOnly(DateTime.now());
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && mounted)
      _changeFilter(key, DateFormat('yyyy-MM-dd').format(picked));
  }

  Widget _dateFilter(String key) => InkWell(
    onTap: _authenticated ? () => _pickDate(key) : null,
    child: InputDecorator(
      decoration: _decoration(
        _labels[key]!,
        suffix: _filters[key]!.isEmpty
            ? const Icon(Icons.calendar_month_outlined)
            : IconButton(
                tooltip: 'Clear date',
                onPressed: () => _changeFilter(key, ''),
                icon: const Icon(Icons.close, size: 18),
              ),
      ),
      child: Text(
        _filters[key]!.isEmpty ? 'Select date' : _date(_filters[key]),
      ),
    ),
  );

  Widget _panel(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE3E8F1)),
    ),
    child: child,
  );

  Widget _grid(List<Widget> children, {int maximum = 4}) => LayoutBuilder(
    builder: (context, constraints) {
      final count = (constraints.maxWidth / 250).floor().clamp(1, maximum);
      final width = (constraints.maxWidth - 14 * (count - 1)) / count;
      return Wrap(
        spacing: 14,
        runSpacing: 18,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );

  Widget _summary(String label, int count, Color color, IconData icon) =>
      _panel(
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.blueGrey)),
                  const SizedBox(height: 8),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: color,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            CircleAvatar(
              backgroundColor: color.withValues(alpha: .12),
              child: Icon(icon, color: color),
            ),
          ],
        ),
      );

  Widget _badge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFF8D7DA),
      borderRadius: BorderRadius.circular(30),
    ),
    child: const Text(
      'Rejected',
      style: TextStyle(
        color: Color(0xFF842029),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _filtersPanel() => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Purchase Filters',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextButton.icon(
              onPressed: _active == 0
                  ? null
                  : () {
                      for (final key in _filters.keys) {
                        _filters[key] = '';
                      }
                      _scheduleReload();
                    },
              icon: const Icon(Icons.restart_alt),
              label: const Text('Clear All Filters'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_filterLoading)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_lookupErrors.isNotEmpty) ...[
          Text(
            _lookupErrors.join('\n'),
            style: const TextStyle(color: Colors.red),
          ),
          TextButton.icon(
            onPressed: _filterLoading ? null : _loadLookups,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry filter options'),
          ),
          const SizedBox(height: 12),
        ],
        _grid([
          for (final key in _labels.keys.where((key) => !key.endsWith('_date')))
            _select(key),
          InputDecorator(
            decoration: _decoration(
              'Purchase Status',
            ).copyWith(fillColor: const Color(0xFFF8D7DA)),
            child: const Text(
              'Rejected',
              style: TextStyle(
                color: Color(0xFF842029),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _dateFilter('start_date'),
          _dateFilter('end_date'),
          OutlinedButton.icon(
            onPressed: !_authenticated
                ? null
                : () => _scheduleReload(immediate: true),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(17)),
          ),
        ]),
        if (_invalidDates)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(
              'From Date cannot be greater than To Date.',
              style: TextStyle(color: Colors.red),
            ),
          ),
      ],
    ),
  );

  static const _columns = [
    '#',
    'INVOICE NO',
    'DATE',
    'BUYER',
    'SUPPLIER COMPANY',
    'SUPPLIER COUNTRY',
    'PREPARED BY',
    'ORDERED BY',
    'APPROVED BY 1',
    'APPROVED BY 2',
    'APPROVED BY 3',
    'STATUS',
    'TOTAL PCS',
    'GRAND TOTAL',
  ];

  Widget _table() => Scrollbar(
    controller: _horizontal,
    thumbVisibility: true,
    child: SingleChildScrollView(
      controller: _horizontal,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 14),
      child: DataTable(
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFF1F4FA)),
        columnSpacing: 26,
        horizontalMargin: 16,
        dataRowMinHeight: 62,
        dataRowMaxHeight: 76,
        border: TableBorder.all(color: const Color(0xFFE8ECF2)),
        columns: [
          for (var i = 0; i < _columns.length; i++)
            DataColumn(
              numeric: i >= 12,
              label: Text(
                _columns[i],
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
        ],
        rows: [
          for (var i = 0; i < _purchases.length; i++) _row(_purchases[i], i),
        ],
      ),
    ),
  );

  DataRow _row(Map<String, dynamic> p, int index) {
    DataCell cell(dynamic value) => DataCell(Text(_text(value)));
    return DataRow(
      key: ValueKey(p['id'] ?? 'row-$index'),
      cells: [
        cell(index + 1),
        DataCell(
          TextButton.icon(
            onPressed: () => _openPurchase(p),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text(_text(p['invoice'])),
            style: TextButton.styleFrom(foregroundColor: _primary),
          ),
        ),
        cell(_date(p['date'])),
        cell(p['buyer_name']),
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _text(p['supplierCompany']),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                _text(p['supplierName'], ''),
                style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
        for (final key in [
          'supplier_country_name',
          'prepared_by_name',
          'ordered_by_name',
          'approved_by_1_name',
          'approved_by_2_name',
          'approved_by_3_name',
        ])
          cell(p[key]),
        DataCell(_badge()),
        cell(p['total_quantity'] ?? 0),
        DataCell(
          Text(
            _amount(p['grand_total']),
            style: const TextStyle(
              color: Color(0xFFDC3545),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _records() => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REJECTED INTERNATIONAL PURCHASES',
                    style: TextStyle(
                      fontSize: 17,
                      color: _ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Showing ${_purchases.length} of $_total records',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blueGrey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _badge(),
          ],
        ),
        const SizedBox(height: 18),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading rejected international purchases…'),
                ],
              ),
            ),
          )
        else ...[
          if (_error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                  if (!_invalidDates && _authenticated)
                    TextButton(
                      onPressed: () => _scheduleReload(immediate: true),
                      child: const Text('Retry'),
                    ),
                ],
              ),
            ),
          if (_purchases.isNotEmpty)
            _table()
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      size: 42,
                      color: Colors.blueGrey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error != null
                          ? 'Unable to display purchase records.'
                          : 'No rejected international purchases found.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: _loadingMore
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Loading more purchases…'),
                      ],
                    )
                  : _nextPage != null && _error == null
                  ? OutlinedButton(
                      onPressed: _loadMore,
                      child: const Text('Load More'),
                    )
                  : _nextPage == null && _error == null && _purchases.isNotEmpty
                  ? const Text(
                      '✓ All rejected purchases loaded.',
                      style: TextStyle(color: Colors.blueGrey),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6FB),
    appBar: AppBar(
      leading: IconButton(tooltip: 'Back', onPressed: _navigateBack,
        icon: const Icon(Icons.arrow_back)),
      title: const Text(
        'Rejected International Purchases',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      backgroundColor: Colors.white,
      foregroundColor: _ink,
    ),
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor:
          _exportLoading || _loading || _invalidDates || !_authenticated
          ? Colors.grey
          : const Color(0xFF198754),
      foregroundColor: Colors.white,
      onPressed: _exportLoading || _loading || _invalidDates || !_authenticated
          ? null
          : _export,
      icon: _exportLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.download),
      label: Text(_exportLoading ? 'Exporting…' : 'Excel'),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'International Purchase / REJECTED PURCHASES',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 12),
                ),
                const SizedBox(height: 18),
                _grid([
                  _summary(
                    'Rejected Purchase Orders',
                    _total,
                    const Color(0xFFDC3545),
                    Icons.cancel_outlined,
                  ),
                  _summary(
                    'Loaded Purchase Orders',
                    _purchases.length,
                    _primary,
                    Icons.list_alt,
                  ),
                  _summary(
                    'Active Filters',
                    _active,
                    const Color(0xFF198754),
                    Icons.filter_alt_outlined,
                  ),
                ], maximum: 3),
                const SizedBox(height: 18),
                _filtersPanel(),
                const SizedBox(height: 18),
                _records(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _FilterOption {
  const _FilterOption(this.id, this.label);
  final String id, label;
}

class _SearchFilterDialog extends StatefulWidget {
  const _SearchFilterDialog({
    required this.title,
    required this.options,
    required this.selected,
  });
  final String title, selected;
  final List<_FilterOption> options;
  @override
  State<_SearchFilterDialog> createState() => _SearchFilterDialogState();
}

class _SearchFilterDialogState extends State<_SearchFilterDialog> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final rows = widget.options
        .where((row) => row.label.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        height: MediaQuery.sizeOf(context).height * .55,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.clear_all),
              title: const Text('Clear selection'),
              onTap: () => Navigator.pop(context, ''),
            ),
            const Divider(height: 1),
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('No results found'))
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return ListTile(
                          title: Text(row.label),
                          selected: row.id == widget.selected,
                          trailing: row.id == widget.selected
                              ? const Icon(
                                  Icons.check,
                                  color: Color(0xFF556EE6),
                                )
                              : null,
                          onTap: () => Navigator.pop(context, row.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

// XLSX generation runs in compute(). It writes native OOXML with typed numeric
// cells, inline strings (never formulas), styles, widths, merges and filters.
// Workbook generation is independent of platform-specific file APIs.
double _reportNumber(dynamic value) {
  final number = double.tryParse('$value') ?? 0;
  return number.isFinite ? number : 0;
}

Uint8List _buildRejectedWorkbook(Map<String, dynamic> input) {
  final purchases = (input['purchases'] as List).cast<Map<String, dynamic>>();
  final filters = input['filters'] as Map<String, String>;
  String text(dynamic value) =>
      value == null || '$value'.isEmpty ? '-' : '$value';
  String image(dynamic value) {
    if (value == null || '$value'.isEmpty) return '-';
    final path = '$value';
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(path)) return path;
    return '${'${input['imageBase']}'.replaceFirst(RegExp(r'/+$'), '')}/${path.replaceFirst(RegExp(r'^/+'), '')}';
  }

  final quantity = purchases.fold<double>(
    0,
    (sum, p) => sum + _reportNumber(p['total_quantity']),
  );
  final amount = purchases.fold<double>(
    0,
    (sum, p) => sum + _reportNumber(p['grand_total']),
  );
  final summary = <List<Object?>>[
    ['BEPOSOFT - INTERNATIONAL PURCHASE REPORT', ''],
    ['Status', 'Rejected'],
    ['Generated At', input['generatedAt']],
    [],
    [
      'From Date',
      filters['start_date']!.isEmpty ? 'All Dates' : filters['start_date'],
    ],
    [
      'To Date',
      filters['end_date']!.isEmpty ? 'All Dates' : filters['end_date'],
    ],
    [],
    ['TOTAL REJECTED PURCHASE ORDERS', purchases.length],
    ['TOTAL QUANTITY', quantity],
    ['TOTAL AMOUNT (CURRENCY UNSPECIFIED)', amount],
  ];
  final orders = <List<Object?>>[
    [
      'SL NO',
      'INVOICE',
      'DATE',
      'BUYER',
      'SUPPLIER COMPANY',
      'SUPPLIER NAME',
      'SUPPLIER EMAIL',
      'SUPPLIER PHONE',
      'SUPPLIER ADDRESS',
      'SUPPLIER COUNTRY',
      'PREPARED BY',
      'ORDERED BY',
      'APPROVED BY 1',
      'APPROVED BY 2',
      'APPROVED BY 3',
      'STATUS',
      'TOTAL QUANTITY',
      'GRAND TOTAL',
      'DESCRIPTION',
    ],
    for (var i = 0; i < purchases.length; i++)
      [
        i + 1,
        for (final key in [
          'invoice',
          'date',
          'buyer_name',
          'supplierCompany',
          'supplierName',
          'supplierEmail',
          'supplierPhone',
          'supplierAddress',
          'supplier_country_name',
          'prepared_by_name',
          'ordered_by_name',
          'approved_by_1_name',
          'approved_by_2_name',
          'approved_by_3_name',
        ])
          text(purchases[i][key]),
        'Rejected',
        _reportNumber(purchases[i]['total_quantity']),
        _reportNumber(purchases[i]['grand_total']),
        text(purchases[i]['description']),
      ],
  ];
  final products = <List<Object?>>[
    [
      'INVOICE',
      'DATE',
      'BUYER',
      'SUPPLIER COMPANY',
      'PRODUCT NAME',
      'COLOR',
      'SIZE',
      'TOTAL PCS',
      'UNIT PRICE',
      'TOTAL PRICE',
      'NOTE',
      'IMAGE',
    ],
    for (final p in purchases)
      for (final item in (p['items'] as List? ?? []).whereType<Map>())
        [
          text(p['invoice']),
          text(p['date']),
          text(p['buyer_name']),
          text(p['supplierCompany']),
          text(item['product_name']),
          text(item['color']),
          text(item['size']),
          _reportNumber(item['total_pcs']),
          _reportNumber(item['unit_price']),
          _reportNumber(item['total_price']),
          text(item['note']),
          image(item['image']),
        ],
  ];
  final sheets = [summary, orders, products];
  final widths = <List<int>>[
    [52, 35],
    [
      10,
      24,
      15,
      35,
      35,
      24,
      32,
      22,
      45,
      22,
      25,
      25,
      25,
      25,
      25,
      15,
      20,
      22,
      45,
    ],
    [24, 15, 35, 35, 45, 18, 15, 15, 18, 20, 40, 60],
  ];
  String xml(dynamic value) => '$value'
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
  String column(int index) {
    var result = '';
    while (index > 0) {
      index--;
      result = String.fromCharCode(65 + index % 26) + result;
      index ~/= 26;
    }
    return result;
  }

  const declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add(
    '[Content_Types].xml',
    '$declaration<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '${List.generate(3, (i) => '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>').join()}'
        '</Types>',
  );
  add(
    '_rels/.rels',
    '$declaration<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
  );
  add(
    'xl/workbook.xml',
    '$declaration<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Summary" sheetId="1" r:id="rId1"/>'
        '<sheet name="Rejected Purchases" sheetId="2" r:id="rId2"/>'
        '<sheet name="Product Details" sheetId="3" r:id="rId3"/></sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '$declaration<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${List.generate(3, (i) => '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>').join()}'
        '<Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>',
  );
  add(
    'xl/styles.xml',
    '''$declaration
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0.00"/></numFmts>
<fonts count="3"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FF842029"/><name val="Calibri"/></font></fonts>
<fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF17365D"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFDC3545"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFF8D7DA"/><bgColor indexed="64"/></patternFill></fill></fills>
<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="6">
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>
<xf numFmtId="0" fontId="1" fillId="3" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment vertical="center"/></xf>
<xf numFmtId="164" fontId="1" fillId="3" borderId="0" xfId="0" applyFont="1" applyFill="1" applyNumberFormat="1"/>
<xf numFmtId="0" fontId="2" fillId="4" borderId="0" xfId="0" applyFont="1" applyFill="1"/>
<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>''',
  );
  for (var s = 0; s < sheets.length; s++) {
    final data = sheets[s];
    final out = StringBuffer(
      '$declaration<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><cols>',
    );
    for (var c = 0; c < widths[s].length; c++) {
      out.write(
        '<col min="${c + 1}" max="${c + 1}" width="${widths[s][c]}" customWidth="1"/>',
      );
    }
    out.write('</cols><sheetData>');
    for (var r = 0; r < data.length; r++) {
      out.write(
        '<row r="${r + 1}"${r == 0 ? ' ht="32" customHeight="1"' : ''}>',
      );
      for (var c = 0; c < data[r].length; c++) {
        final value = data[r][c] ?? '';
        var style = r == 0 ? 1 : 0;
        if (s == 0 && r >= 7) style = r == 9 && c == 1 ? 3 : 2;
        if (s == 1 && r > 0 && c == 15) style = 4;
        if (r > 0 && ((s == 1 && c == 17) || (s == 2 && (c == 8 || c == 9))))
          style = 5;
        final address = '${column(c + 1)}${r + 1}';
        out.write(
          value is num
              ? '<c r="$address" s="$style"><v>$value</v></c>'
              : '<c r="$address" s="$style" t="inlineStr"><is><t xml:space="preserve">${xml(value)}</t></is></c>',
        );
      }
      out.write('</row>');
    }
    out.write('</sheetData>');
    if (s > 0)
      out.write(
        '<autoFilter ref="A1:${column(widths[s].length)}${data.length}"/>',
      );
    if (s == 0)
      out.write('<mergeCells count="1"><mergeCell ref="A1:B1"/></mergeCells>');
    out.write('</worksheet>');
    add('xl/worksheets/sheet${s + 1}.xml', out.toString());
  }
  return Uint8List.fromList(ZipEncoder().encode(archive) ?? <int>[]);
}
