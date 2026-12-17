import 'dart:async';
import 'dart:convert';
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
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InternationalPurchasePage extends StatefulWidget {
  const InternationalPurchasePage({super.key});

  @override
  State<InternationalPurchasePage> createState() => _InternationalPurchasePageState();
}

class _InternationalPurchasePageState extends State<InternationalPurchasePage> {
  static const _blue = Color(0xFF2563EB);
  static const _ink = Color(0xFF172554);
  static final _pricePattern = RegExp(r'^\d+(?:\.\d{1,2})?$');
  static final _maxCents = BigInt.parse('999999999999');
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _client = http.Client();
  final _fields = <String, TextEditingController>{
    for (final key in ['supplierCompany', 'supplierName', 'supplierEmail',
      'supplierPhone', 'supplierAddress', 'description']) key: TextEditingController(),
  };
  final _products = <_PurchaseProduct>[];
  List<Map<String, dynamic>> _companies = [];
  List<Map<String, dynamic>> _countries = [];
  String _buyer = '';
  String _country = '';
  String? _token;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _error;
  String? _companyError;
  String? _countryError;
  String _createdInvoice = '';
  bool _created = false;
  bool _companyLoading = true;
  bool _countryLoading = true;
  bool _submitting = false;
  int _nextLocalId = 1;
  String get _root => api.toString().replaceFirst(RegExp(r'/+$'), '');
  bool get _authenticated => _token?.isNotEmpty == true;
  BigInt get _totalPieces => _products.fold(BigInt.zero, (sum, row) => sum + row.quantity);
  BigInt get _grandTotal => _products.fold(BigInt.zero, (sum, row) => sum + row.totalCents);
  String _decimal(BigInt cents) => '${cents ~/ BigInt.from(100)}.${(cents % BigInt.from(100)).toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _products.add(_newProduct());
    _initialize();
  }

  _PurchaseProduct _newProduct() => _PurchaseProduct(_nextLocalId++);

  @override
  void dispose() {
    _client.close();
    _scroll.dispose();
    for (final controller in _fields.values) { controller.dispose(); }
    for (final product in _products) { product.dispose(); }
    super.dispose();
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message), duration: const Duration(seconds: 8)));
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _token = prefs.getString('token')?.trim();
      if (!_authenticated) throw Exception('Authentication token not found. Please log in again.');
      await Future.wait([_loadCompanies(), _loadCountries()]);
    } catch (error) {
      if (mounted) setState(() {
        _error = _message(error); _companyLoading = false; _countryLoading = false;
      });
    }
  }

  String _message(Object error) => error is TimeoutException
      ? 'Request timed out. Please check the purchase list before submitting again.'
      : error is FormatException ? error.message
      : error.toString().replaceFirst('Exception: ', '');

  List<String> _flatten(dynamic value, [String path = '']) {
    if (value is String) return [path.isEmpty ? value : '$path: $value'];
    if (value is List) return [for (var i = 0; i < value.length; i++)
      ..._flatten(value[i], value[i] is Map || value[i] is List ? '$path[${i + 1}]' : path)];
    if (value is Map) return [for (final entry in value.entries)
      ..._flatten(entry.value, path.isEmpty ? '${entry.key}' : '$path.${entry.key}')];
    return [];
  }

  dynamic _decode(http.Response response) {
    dynamic body;
    try { body = jsonDecode(utf8.decode(response.bodyBytes)); }
    on FormatException { throw FormatException('Invalid server response (${response.statusCode}).'); }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Session expired or access restricted. Please log in again.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errors = _flatten(body is Map ? body['errors'] ?? body : body);
      throw Exception(errors.isNotEmpty ? errors.join('\n') : 'Request failed (${response.statusCode}).');
    }
    return body;
  }

  Map<String, String> get _headers => {'Authorization': 'Bearer $_token', 'Accept': 'application/json'};

  List<Map<String, dynamic>> _records(dynamic value) {
    if (value is! List || value.any((item) => item is! Map)) {
      throw const FormatException('Invalid lookup API response.');
    }
    final unique = <String, Map<String, dynamic>>{};
    for (final item in value) {
      final row = Map<String, dynamic>.from(item as Map);
      if (row['id'] != null) unique['${row['id']}'] = row;
    }
    return unique.values.toList();
  }

  Future<void> _loadCompanies() async {
    if (!_authenticated || !mounted) return;
    setState(() { _companyLoading = true; _companyError = null; });
    try {
      final response = await _client.get(Uri.parse('$_root/api/company/data/'), headers: _headers)
          .timeout(const Duration(seconds: 30));
      final body = _decode(response);
      final rows = _records(body is Map ? body['data'] ?? body['results'] : body);
      if (mounted) setState(() => _companies = rows);
    } catch (error) {
      if (mounted) setState(() => _companyError = 'Failed to load companies. ${_message(error)}');
    } finally {
      if (mounted) setState(() => _companyLoading = false);
    }
  }

  Future<void> _loadCountries() async {
    if (!_authenticated || !mounted) return;
    setState(() { _countryLoading = true; _countryError = null; });
    try {
      final response = await _client.get(Uri.parse('$_root/api/country/codes/'), headers: _headers)
          .timeout(const Duration(seconds: 30));
      final body = _decode(response);
      final rows = _records(body is Map ? body['data'] ?? body['results'] : body);
      if (mounted) setState(() => _countries = rows);
    } catch (error) {
      if (mounted) setState(() => _countryError = 'Failed to load countries. ${_message(error)}');
    } finally {
      if (mounted) setState(() => _countryLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(context: context, initialDate: _date,
      firstDate: DateTime(1900), lastDate: DateTime(2200, 12, 31));
    if (date != null && mounted && !_submitting) setState(() => _date = date);
  }

  Future<void> _pickImage(_PurchaseProduct product) async {
    if (_submitting) return;
    final revision = ++product.imageRevision;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
      if (!mounted || _submitting || !_products.contains(product) || revision != product.imageRevision || result == null) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) throw Exception('Unable to read image.');
      final mime = lookupMimeType(file.name, headerBytes: bytes);
      if (mime == null || !mime.startsWith('image/')) throw Exception('Please select a valid image.');
      setState(() {
        product.imageBytes = bytes; product.imageName = file.name; product.imageMime = mime;
      });
    } catch (error) { _notice(_message(error)); }
  }

  void _removeProduct(_PurchaseProduct product) {
    setState(() => _products.remove(product));
    // Allow mounted text fields to detach before releasing their controllers.
    WidgetsBinding.instance.addPostFrameCallback((_) => product.dispose());
  }

  bool _validateProducts() {
    if (_products.isEmpty) { _notice('Please add at least one product.'); return false; }
    for (var i = 0; i < _products.length; i++) {
      final row = _products[i];
      String? error;
      if (row.name.text.trim().isEmpty) error = 'Enter product name in row ${i + 1}.';
      else if (row.name.text.length > 500 || row.color.text.length > 100 || row.size.text.length > 100) {
        error = 'Product name, color or size is too long in row ${i + 1}.';
      } else if (!RegExp(r'^\d+$').hasMatch(row.pieces.text) || row.quantity <= BigInt.zero ||
          int.tryParse(row.pieces.text) == null) {
        error = 'Enter valid positive whole quantity in row ${i + 1}.';
      } else if (!_pricePattern.hasMatch(row.price.text)) {
        error = 'Enter a valid unit price with at most two decimal places in row ${i + 1}.';
      } else if (row.unitCents > _maxCents || row.totalCents > _maxCents) {
        error = 'Price exceeds the allowed limit in row ${i + 1}.';
      }
      if (error != null) { _notice(error); return false; }
    }
    return true;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false) || !_validateProducts()) return;
    if (!_authenticated) { _notice('Authentication token not found.'); return; }
    // All edits are disabled until purchase creation has completed.
    setState(() { _submitting = true; _error = null; _createdInvoice = ''; _created = false; });
    final values = <String, String>{
      'buyer': _buyer, 'date': DateFormat('yyyy-MM-dd').format(_date),
      for (final entry in _fields.entries) entry.key:
        entry.key == 'description' ? entry.value.text : entry.value.text.trim(),
    };
    final items = <Map<String, dynamic>>[
      for (final product in _products) {
        'product_name': product.name.text.trim(), 'color': product.color.text.trim(),
        'size': product.size.text.trim(), 'total_pcs': int.parse(product.pieces.text),
        'unit_price': _decimal(product.unitCents), 'note': product.note.text.trim(),
      },
    ];
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$_root/api/international/purchase/'));
      request.headers.addAll(_headers);
      request.fields.addAll(values);
      if (_country.isNotEmpty) request.fields['supplierCountry'] = _country;
      request.fields['items'] = jsonEncode(items);
      for (var index = 0; index < _products.length; index++) {
        final product = _products[index];
        if (product.imageBytes != null) request.files.add(http.MultipartFile.fromBytes(
          'item_image_$index', product.imageBytes!, filename: product.imageName,
          contentType: MediaType.parse(product.imageMime!),
        ));
      }
      // Send once; do not automatically retry a creation request.
      final response = await http.Response.fromStream(await _client.send(request)
          .timeout(const Duration(seconds: 90))).timeout(const Duration(seconds: 90));
      final body = _decode(response);
      if (response.statusCode != 201 || body is! Map || body['status'] != 'success') {
        throw Exception(body is Map ? body['message'] ?? 'Unexpected purchase response.' : 'Unexpected purchase response.');
      }
      final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map)
          : <String, dynamic>{'id': body['id']};
      final invoice = '${body['invoice'] ?? data['invoice'] ?? ''}';
      if (!mounted) return;
      setState(() { _created = true; _createdInvoice = invoice; });
      _resetAfterSuccess();
      _notice('International Purchase created successfully!');
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } catch (error) {
      if (mounted) {
        setState(() => _error = _message(error));
        _notice(_error!);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _resetAfterSuccess() {
    final oldProducts = List<_PurchaseProduct>.from(_products);
    _form.currentState?.reset();
    for (final field in _fields.values) { field.clear(); }
    setState(() {
      _buyer = ''; _country = ''; _date = DateUtils.dateOnly(DateTime.now());
      _products..clear()..add(_newProduct());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final product in oldProducts) { product.dispose(); }
    });
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label, hintText: hint, filled: true, fillColor: const Color(0xFFF8FAFC),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  );

  Widget _section(String title, Widget child, {IconData? icon}) => Container(
    width: double.infinity, padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE2E8F0))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [if (icon != null) ...[Icon(icon, color: _blue, size: 21), const SizedBox(width: 10)],
        Expanded(child: Text(title, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 15)))]),
      const SizedBox(height: 20), child,
    ]),
  );

  Widget _grid(List<Widget> children, {int maxColumns = 3}) => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 1000 ? maxColumns : constraints.maxWidth >= 620 ? 2 : 1;
    final width = (constraints.maxWidth - 14 * (columns - 1)) / columns;
    return Wrap(spacing: 14, runSpacing: 16, children: [for (final child in children) SizedBox(width: width, child: child)]);
  });

  Widget _field(String key, String label, {int? maxLength, bool required = false,
      int lines = 1, TextInputType? keyboard, String? hint}) => TextFormField(
    controller: _fields[key], maxLength: maxLength, maxLines: lines, keyboardType: keyboard,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    decoration: _decoration(label, hint: hint).copyWith(counterText: ''),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) return '$label is required.';
      if (maxLength != null && (value?.length ?? 0) > maxLength) return 'Maximum $maxLength characters.';
      if (key == 'supplierEmail' && text.isNotEmpty &&
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) return 'Enter a valid email address.';
      return null;
    },
  );

  String _countryLabel(Map<String, dynamic> row) {
    for (final key in ['country_name', 'country_code']) {
      final label = row[key]?.toString().trim() ?? '';
      if (label.isNotEmpty) return label;
    }
    return 'Country ${row['id']}';
  }

  Widget _lookup(bool buyer) {
    final rows = buyer ? _companies : _countries;
    final selected = buyer ? _buyer : _country;
    final loading = buyer ? _companyLoading : _countryLoading;
    final error = buyer ? _companyError : _countryError;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DropdownButtonFormField<String>(
        key: ValueKey('${buyer ? 'buyer' : 'country'}:$selected'),
        initialValue: rows.any((row) => '${row['id']}' == selected) ? selected : '',
        isExpanded: true, menuMaxHeight: 360,
        decoration: _decoration(buyer ? 'Buyer Company *' : 'Supplier Country'),
        items: [DropdownMenuItem(value: '', child: Text(loading ? 'Loading…' : buyer ? 'Select Buyer Company' : 'Select Supplier Country')),
          for (final row in rows) DropdownMenuItem(value: '${row['id']}',
            child: Text('${buyer ? row['name'] ?? 'Company ${row['id']}' : _countryLabel(row)}', overflow: TextOverflow.ellipsis))],
        onChanged: loading ? null : (value) => setState(() {
          if (buyer) { _buyer = value ?? ''; } else { _country = value ?? ''; }
        }),
        validator: (value) {
          if (buyer && (value == null || value.isEmpty)) return 'Please select a buyer company.';
          if (!buyer && value != null && value.isNotEmpty && !RegExp(r'^[1-9]\d*$').hasMatch(value)) return 'Enter a valid country ID.';
          return null;
        },
      ),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error, style: const TextStyle(color: Colors.red, fontSize: 12))),
      if (!loading && (error != null || rows.isEmpty)) TextButton.icon(
        onPressed: buyer ? _loadCompanies : _loadCountries,
        icon: const Icon(Icons.refresh, size: 16), label: Text(buyer ? 'Reload companies' : 'Reload Countries')),
    ]);
  }

  Widget _productField(TextEditingController controller, String label,
      {int? limit, TextInputType? keyboard, bool recalculate = false, List<TextInputFormatter>? formatters, int lines = 1}) => TextFormField(
    controller: controller, maxLength: limit, keyboardType: keyboard, maxLines: lines,
    inputFormatters: formatters, decoration: _decoration(label).copyWith(counterText: ''),
    onChanged: recalculate ? (_) => setState(() {}) : null,
  );

  Widget _image(_PurchaseProduct product) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if (product.imageBytes != null) ...[
      ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(product.imageBytes!,
        width: 90, height: 90, cacheWidth: 360, fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const SizedBox(width: 90, height: 90, child: Center(child: Text('Preview unavailable', textAlign: TextAlign.center))))),
      const SizedBox(height: 6), Text(product.imageName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
    ],
    Wrap(spacing: 4, children: [
      OutlinedButton.icon(onPressed: () => _pickImage(product), icon: const Icon(Icons.image_outlined, size: 17),
        label: Text(product.imageBytes == null ? 'Choose image' : 'Replace')),
      if (product.imageBytes != null) IconButton(tooltip: 'Remove image', icon: const Icon(Icons.close, size: 18),
        onPressed: () => setState(() { product.imageRevision++; product.imageBytes = null; product.imageName = null; product.imageMime = null; })),
    ]),
  ]);

  Widget _product(_PurchaseProduct product, int index) => Container(
    key: ValueKey(product.localId), margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text('Product ${index + 1}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800))),
        TextButton.icon(onPressed: () => _removeProduct(product), icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Remove'), style: TextButton.styleFrom(foregroundColor: Colors.red))]),
      const SizedBox(height: 12),
      _grid([
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('REFERENCE IMAGE', style: TextStyle(fontSize: 10, color: Colors.blueGrey)), const SizedBox(height: 6), _image(product)]),
        _productField(product.name, 'Product Name *', limit: 500),
        _productField(product.color, 'Color', limit: 100),
        _productField(product.size, 'Size', limit: 100),
        _productField(product.pieces, 'Total Pcs *', keyboard: TextInputType.number,
          recalculate: true, formatters: [FilteringTextInputFormatter.digitsOnly]),
        _productField(product.price, 'Unit Price *', keyboard: const TextInputType.numberWithOptions(decimal: true), recalculate: true),
        InputDecorator(decoration: _decoration('Total Price'), child: Text(_decimal(product.totalCents), style: const TextStyle(fontWeight: FontWeight.w800))),
        _productField(product.note, 'Note', lines: 2),
      ]),
    ]),
  );

  Widget _summary() {
    Widget line(String label, String value) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.blueGrey))),
      Flexible(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.right)),
    ]));
    return _section('PURCHASE SUMMARY', Column(children: [
      line('Total Products', '${_products.length}'), line('Total Pieces', '$_totalPieces'),
      line('Purchase Amount', _decimal(_grandTotal)),
      Container(width: double.infinity, padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('GRAND TOTAL', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10), Text(_decimal(_grandTotal), style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
        ])), const SizedBox(height: 14), line('Status', 'Pending'),
    ]), icon: Icons.summarize_outlined);
  }

  Widget _alert(String message, Color color, {VoidCallback? dismiss}) => Container(
    width: double.infinity, margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: .25))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: SelectableText(message, style: TextStyle(color: color))),
      if (dismiss != null) IconButton(onPressed: dismiss, icon: Icon(Icons.close, color: color, size: 18))]),
  );

  Future<void> _navigateBack() async {
    if (_submitting) return;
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

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: Scaffold(backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _submitting ? null : _navigateBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('International Purchase', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white, foregroundColor: _ink),
      body: SafeArea(child: SingleChildScrollView(controller: _scroll,
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1300),
          child: Padding(padding: const EdgeInsets.all(16), child: Form(key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Purchase / International Purchase', style: TextStyle(color: Colors.blueGrey, fontSize: 12)), const SizedBox(height: 16),
              if (_error != null) _alert(_error!, const Color(0xFFBE123C), dismiss: () => setState(() => _error = null)),
              if (_created) _alert('International Purchase created successfully.${_createdInvoice.isEmpty ? '' : '\nInvoice: $_createdInvoice'}', const Color(0xFF15803D)),
              AbsorbPointer(absorbing: _submitting, child: Column(children: [
                _section('INTERNATIONAL PURCHASE', _grid([
                  _lookup(true),
                  InkWell(onTap: _pickDate, borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(decoration: _decoration('Purchase Date *').copyWith(suffixIcon: const Icon(Icons.calendar_month_outlined)),
                      child: Text(DateFormat('dd-MM-yyyy').format(_date)))),
                  InputDecorator(decoration: _decoration('Invoice Number'), child: Text(_createdInvoice.isEmpty ? 'Auto Generated' : _createdInvoice)),
                  InputDecorator(decoration: _decoration('Status'), child: const Text('Pending', style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700))),
                ], maxColumns: 4), icon: Icons.receipt_long_outlined),
                const SizedBox(height: 16),
                _section('SUPPLIER DETAILS', Column(children: [
                  _grid([
                    _field('supplierCompany', 'Supplier Company *', required: true, maxLength: 200, hint: 'Enter supplier company'),
                    _field('supplierName', 'Supplier Name', maxLength: 200, hint: 'Enter supplier name'),
                    _field('supplierEmail', 'Supplier Email', maxLength: 200, keyboard: TextInputType.emailAddress, hint: 'Enter email address'),
                    _field('supplierPhone', 'Supplier Phone', maxLength: 20, keyboard: TextInputType.phone, hint: 'Enter phone number'),
                    _lookup(false),
                  ]), const SizedBox(height: 16),
                  _field('supplierAddress', 'Supplier Address', maxLength: 500, lines: 3, hint: 'Enter complete supplier address'),
                ]), icon: Icons.business_outlined), const SizedBox(height: 16),
                _section('PURCHASE PRODUCTS', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_products.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No products added. Click Add Product.'))),
                  for (var i = 0; i < _products.length; i++) _product(_products[i], i),
                  const Divider(),
                  Wrap(spacing: 24, runSpacing: 10, children: [
                    Text('TOTAL PCS: $_totalPieces', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('TOTAL PRICE: ${_decimal(_grandTotal)}', style: const TextStyle(color: _blue, fontWeight: FontWeight.w800)),
                  ]), const SizedBox(height: 16),
                  OutlinedButton.icon(onPressed: () => setState(() => _products.add(_newProduct())),
                    icon: const Icon(Icons.add), label: const Text('Add Another Product')),
                ]), icon: Icons.inventory_2_outlined), const SizedBox(height: 16),
                LayoutBuilder(builder: (context, constraints) {
                  final details = _section('ADDITIONAL DETAILS', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _field('description', 'Description', lines: 5, hint: 'Enter additional purchase information'),
                    const SizedBox(height: 20), const Text('Prepared Signature', style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8), const Text("Automatically assigned from the logged-in user's saved signature, if available.", style: TextStyle(color: Colors.blueGrey, height: 1.5)),
                  ]), icon: Icons.notes_outlined);
                  if (constraints.maxWidth < 850) return Column(children: [details, const SizedBox(height: 16), _summary()]);
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 2, child: details), const SizedBox(width: 16), Expanded(child: _summary()),
                  ]);
                }),
              ])),
              const SizedBox(height: 20), SizedBox(width: double.infinity, child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _blue, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: _submitting || _companyLoading || !_authenticated ? null : _submit,
                icon: _submitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                label: Text(_submitting ? 'Creating International Purchase…' : 'CREATE INTERNATIONAL PURCHASE', textAlign: TextAlign.center),
              )), const SizedBox(height: 24),
            ]),
          )),
        )),
      )),
    ),
  );
}

class _PurchaseProduct {
  _PurchaseProduct(this.localId);
  final int localId;
  final name = TextEditingController();
  final color = TextEditingController();
  final size = TextEditingController();
  final pieces = TextEditingController();
  final price = TextEditingController();
  final note = TextEditingController();
  Uint8List? imageBytes;
  String? imageName;
  String? imageMime;
  int imageRevision = 0;
  BigInt get quantity => BigInt.tryParse(pieces.text) ?? BigInt.zero;
  BigInt get unitCents {
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(price.text)) return BigInt.zero;
    final parts = price.text.split('.');
    return BigInt.parse(parts[0]) * BigInt.from(100) +
        BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
  }
  BigInt get totalCents => quantity * unitCents;
  void dispose() {
    imageRevision++;
    name.dispose(); color.dispose(); size.dispose(); pieces.dispose(); price.dispose(); note.dispose();
  }
}
