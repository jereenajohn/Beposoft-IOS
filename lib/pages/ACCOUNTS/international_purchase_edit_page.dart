import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:beposoft/pages/api.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Connect this to the application's audit service when available.
typedef PurchaseAuditWriter = Future<bool> Function(Map<String, dynamic> entry);

class InternationalPurchaseEditPage extends StatefulWidget {
  const InternationalPurchaseEditPage({
    super.key,
    required this.id,
    this.returnTo = '/approved-international-purchase',
    this.imageBaseUrl,
    this.createAuditLog,
  });

  final int id;
  final String returnTo;
  final String? imageBaseUrl;
  final PurchaseAuditWriter? createAuditLog;

  @override
  State<InternationalPurchaseEditPage> createState() =>
      _InternationalPurchaseEditPageState();
}

class _InternationalPurchaseEditPageState
    extends State<InternationalPurchaseEditPage> {
  static const _blue = Color(0xFF556EE6);
  static const _ink = Color(0xFF253858);
  static final _moneyPattern = RegExp(r'^\d+(?:\.\d{1,2})?$');
  static final _maxCents = BigInt.parse('999999999999');
  final _form = GlobalKey<FormState>();
  final _client = http.Client();
  final _fields = <String, TextEditingController>{
    for (final key in [
      'date', 'supplierCompany', 'supplierName', 'supplierEmail',
      'supplierPhone', 'supplierAddress', 'description',
    ]) key: TextEditingController(),
  };
  final _items = <_EditPurchaseItem>[];
  List<Map<String, dynamic>> _companies = [], _countries = [];
  Map<String, dynamic>? _purchase;
  String _buyer = '', _country = '', _token = '', _selectedStatus = '';
  String? _error, _validationErrors;
  bool _loading = true, _saving = false, _statusUpdating = false;
  bool _dirty = false, _leaving = false, _confirming = false;
  int _nextKey = 0;

  String get _root {
    final value = api.toString().replaceFirst(RegExp(r'/+$'), '');
    return value.endsWith('/api') ? value : '$value/api';
  }
  String get _status => '${_purchase?['status'] ?? ''}'.trim().toLowerCase();
  bool get _readOnly => _status == 'approved' || _status == 'rejected';
  bool get _busy => _saving || _statusUpdating || _confirming;
  bool get _editable => !_loading && !_busy && !_readOnly;
  int get _approvalCount => int.tryParse('${_purchase?['approval_count']}') ?? 0;
  bool get _ordered => _truthy(_purchase?['ordered_by']);
  bool get _canApprove => _status == 'confirmed' && _ordered &&
      _purchase?['can_approve'] == true &&
      !_truthy(_purchase?['is_approved_by_me']) && _approvalCount < 3;
  bool get _canReject => _status == 'confirmed' && _ordered &&
      _purchase?['can_reject'] == true;
  BigInt get _totalQuantity => _items.fold(BigInt.zero, (sum, item) => sum + item.quantity);
  BigInt get _grandTotal => _items.fold(BigInt.zero, (sum, item) => sum + item.totalCents);
  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token', 'Accept': 'application/json',
  };
  bool _truthy(dynamic value) => value != null && value != false && value != 0 && value != '';
  String _text(dynamic value, [String fallback = '-']) =>
      value == null || '$value'.trim().isEmpty ? fallback : '$value';
  String _decimal(BigInt cents) =>
      '${cents ~/ BigInt.from(100)}.${(cents % BigInt.from(100)).toString().padLeft(2, '0')}';
  String _amount(BigInt cents) {
    final parts = _decimal(cents).split('.');
    return '${NumberFormat('#,##0', 'en_IN').format(BigInt.parse(parts[0]).toInt())}.${parts[1]}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _client.close();
    for (final field in _fields.values) { field.dispose(); }
    for (final item in _items) { item.dispose(); }
    super.dispose();
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _message(Object error) => error is TimeoutException
      ? 'Request timed out. Reload the purchase to check its latest state before retrying.'
      : error.toString().replaceFirst('Exception: ', '');

  dynamic _decode(http.Response response) {
    dynamic body;
    try { body = jsonDecode(utf8.decode(response.bodyBytes)); }
    catch (_) { throw Exception('Invalid server response (${response.statusCode}).'); }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Session expired or access restricted. Please log in again.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        (body is Map && body['status'] != null && body['status'] != 'success')) {
      if (mounted && body is Map && body['errors'] != null) {
        setState(() => _validationErrors = const JsonEncoder.withIndent('  ').convert(body['errors']));
      }
      throw Exception(body is Map
          ? body['message'] ?? body['detail'] ?? 'Request failed (${response.statusCode}).'
          : 'Request failed (${response.statusCode}).');
    }
    return body;
  }

  Future<dynamic> _get(String path) async => _decode(await _client
      .get(Uri.parse('$_root/$path'), headers: _headers)
      .timeout(const Duration(seconds: 45)));

  List<Map<String, dynamic>> _records(dynamic body) {
    final data = body is Map ? body['data'] ?? body['results'] : body;
    if (data is! List) throw Exception('Invalid lookup response.');
    final rows = <String, Map<String, dynamic>>{};
    for (final value in data) {
      if (value is! Map) throw Exception('Invalid lookup record.');
      if (value['id'] != null) rows['${value['id']}'] = Map<String, dynamic>.from(value);
    }
    return rows.values.toList();
  }

  Map<String, dynamic> _purchaseData(dynamic body) {
    if (body is! Map || body['data'] is! Map) {
      throw Exception('Purchase data is missing from the server response.');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  void _apply(Map<String, dynamic> data) {
    final values = data['items'];
    if (values != null && values is! List) throw Exception('Invalid purchase items.');
    final next = <_EditPurchaseItem>[];
    try {
      for (final value in values as List? ?? []) {
        if (value is! Map) throw Exception('Invalid purchase item.');
        next.add(_EditPurchaseItem(_nextKey++, Map<String, dynamic>.from(value)));
      }
    } catch (_) {
      for (final item in next) { item.dispose(); }
      rethrow;
    }
    final previous = List<_EditPurchaseItem>.from(_items);
    setState(() {
      _purchase = data;
      _buyer = _text(data['buyer'], '');
      _country = _text(data['supplierCountry'], '');
      for (final field in _fields.entries) { field.value.text = _text(data[field.key], ''); }
      _items..clear()..addAll(next);
      _dirty = false;
      _selectedStatus = '';
      _validationErrors = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final item in previous) { item.dispose(); }
    });
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() { _loading = true; _error = null; _validationErrors = null; });
    try {
      if (widget.id <= 0) throw Exception('Invalid purchase ID.');
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('token')?.trim() ?? '';
      if (_token.isEmpty) throw Exception('Authentication required. Please log in again.');
      final responses = await Future.wait([
        _get('international/purchase/${widget.id}/item/'),
        _get('company/data/'), _get('country/codes/'),
      ]);
      if (!mounted) return;
      final companies = _records(responses[1]);
      final countries = _records(responses[2]);
      final data = _purchaseData(responses[0]);
      _companies = companies;
      _countries = countries;
      _apply(data);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm(String message) async => await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Confirm action'), content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
      ],
    ),
  ) ?? false;

  Future<void> _back() async {
    if (_busy || _leaving) return;
    _confirming = true;
    final leave = !_dirty || await _confirm('You have unsaved changes. Do you want to leave this page?');
    _confirming = false;
    if (!mounted || !leave) return;
    final navigator = Navigator.of(context);
    setState(() => _leaving = true);
    // Allow PopScope to rebuild before popping the route.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (navigator.canPop()) {
        navigator.pop(_purchase);
      } else {
        final path = widget.returnTo;
        final safe = path.startsWith('/') && !path.startsWith('//') &&
            !path.contains('\\') && !path.startsWith('/international-purchase/edit/');
        try {
          navigator.pushReplacementNamed(safe ? path : '/approved-international-purchase');
        } catch (error) {
          setState(() => _leaving = false);
          _notice('Unable to return to purchases. ${_message(error)}');
        }
      }
    });
  }

  Future<void> _remove(_EditPurchaseItem item) async {
    if (!_editable) return;
    if (_items.length <= 1) { _notice('At least one purchase item is required.'); return; }
    if (item.id != null) {
      _confirming = true;
      final accepted = await _confirm('Remove this existing product? It will be permanently deleted when you save the purchase.');
      _confirming = false;
      if (!mounted || !accepted) return;
    }
    if (!_items.contains(item)) return;
    setState(() { _items.remove(item); _dirty = true; });
    WidgetsBinding.instance.addPostFrameCallback((_) => item.dispose());
  }

  Future<void> _pickImage(_EditPurchaseItem item) async {
    if (!_editable) return;
    final revision = ++item.imageRevision;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
      if (!mounted || !_editable || !_items.contains(item) ||
          revision != item.imageRevision || result == null) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) throw Exception('Unable to read image.');
      final mime = lookupMimeType(file.name, headerBytes: bytes);
      if (mime == null || !mime.startsWith('image/')) throw Exception('Please select a valid image file.');
      setState(() {
        item.bytes = bytes; item.filename = file.name; item.mime = mime; _dirty = true;
      });
    } catch (error) { _notice(_message(error)); }
  }

  bool _validate() {
    if (!(_form.currentState?.validate() ?? false)) return false;
    if (_items.isEmpty) { _notice('At least one purchase item is required.'); return false; }
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      String? error;
      if (item.fields['product_name']!.text.trim().isEmpty) error = 'Enter product name.';
      else if (!RegExp(r'^\d+$').hasMatch(item.fields['total_pcs']!.text) ||
          item.quantity <= BigInt.zero || item.quantity > BigInt.from(2147483647)) {
        error = 'Enter a valid quantity between 1 and 2147483647.';
      } else if (!_moneyPattern.hasMatch(item.fields['unit_price']!.text)) {
        error = 'Enter a valid unit price with up to two decimal places.';
      } else if (item.totalCents > _maxCents) { error = 'Total price exceeds the allowed limit.'; }
      if (error != null) { _notice('Item ${i + 1}: $error'); return false; }
    }
    return true;
  }

  Map<String, dynamic> _auditSnapshot(Map<String, dynamic> data) {
    String lookup(List<Map<String, dynamic>> rows, dynamic id, List<String> keys) {
      for (final row in rows) {
        if ('${row['id']}' == '$id') {
          for (final key in keys) {
            final value = _text(row[key], '');
            if (value.isNotEmpty) return value;
          }
        }
      }
      return _text(id, '');
    }
    final items = <Map<String, dynamic>>[];
    var quantity = BigInt.zero, total = BigInt.zero;
    for (final row in (data['items'] as List? ?? []).whereType<Map>()) {
      final qty = BigInt.tryParse('${row['total_pcs']}') ?? BigInt.zero;
      final cents = _EditPurchaseItem.parseCents('${row['unit_price'] ?? ''}');
      quantity += qty;
      total += qty * cents;
      items.add({
        'id': row['id'], 'product_name': row['product_name'] ?? '',
        'color': row['color'] ?? '', 'size': row['size'] ?? '',
        'total_pcs': qty.toInt(), 'unit_price': _decimal(cents),
        'total_price': _decimal(qty * cents), 'image': row['image'] ?? '',
        'note': row['note'] ?? '',
      });
    }
    return {
      'purchase_id': data['id'] ?? widget.id, 'invoice': data['invoice'] ?? '',
      'buyer_id': data['buyer'], 'buyer': lookup(_companies, data['buyer'], ['name']),
      for (final key in _fields.keys) key: data[key] ?? '',
      'supplierCountry_id': data['supplierCountry'],
      'supplierCountry': lookup(_countries, data['supplierCountry'], ['country_name', 'country_code']),
      'status': data['status'] ?? '', 'total_products': items.length,
      'total_pieces': quantity.toInt(), 'grand_total': _decimal(total), 'items': items,
    };
  }

  Future<void> _save() async {
    if (!_editable || _purchase == null || !_dirty || !_validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _confirming = true);
    final accepted = await _confirm('Are you sure you want to update this international purchase?');
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!accepted) return;
    setState(() { _saving = true; _validationErrors = null; });
    try {
      final original = _purchase!;
      final uploads = [for (final item in _items) if (item.bytes != null) {
        'item_id': item.id, 'product_name': item.fields['product_name']!.text.trim(),
        'previous_image': item.image, 'uploaded_filename': item.filename,
      }];
      final request = http.MultipartRequest('PUT', Uri.parse('$_root/international/purchase/${widget.id}/item/'));
      request.headers.addAll(_headers);
      request.fields.addAll({
        'buyer': _buyer, 'supplierCountry': _country,
        for (final entry in _fields.entries) entry.key: entry.value.text,
        'items': jsonEncode([for (final item in _items) {
          if (item.id != null) 'id': item.id,
          for (final key in ['product_name', 'color', 'size', 'note'])
            key: key == 'product_name' ? item.fields[key]!.text.trim() : item.fields[key]!.text,
          'total_pcs': item.quantity.toInt(), 'unit_price': _decimal(item.unitCents),
        }]),
      });
      for (var i = 0; i < _items.length; i++) {
        final item = _items[i];
        if (item.bytes != null) request.files.add(http.MultipartFile.fromBytes(
          'item_image_$i', item.bytes!, filename: item.filename,
          contentType: MediaType.parse(item.mime!),
        ));
      }
      final response = await http.Response.fromStream(await _client.send(request)
          .timeout(const Duration(seconds: 90))).timeout(const Duration(seconds: 90));
      final body = _decode(response);
      final updated = _purchaseData(body);
      if (!mounted) return;
      _apply(updated);
      _notice(_text(body['message'], 'International purchase updated successfully.'));
      final audit = widget.createAuditLog;
      if (audit != null) {
        try {
          final before = _auditSnapshot(original), after = _auditSnapshot(updated);
          final beforeItems = (before['items'] as List).cast<Map<String, dynamic>>();
          final afterItems = (after['items'] as List).cast<Map<String, dynamic>>();
          after['updated_user'] = (await SharedPreferences.getInstance()).getString('name') ?? '';
          after['added_items'] = afterItems.where((item) => item['id'] != null &&
              !beforeItems.any((old) => '${old['id']}' == '${item['id']}')).toList();
          after['deleted_items'] = beforeItems.where((item) => item['id'] != null &&
              !afterItems.any((row) => '${row['id']}' == '${item['id']}')).toList();
          after['image_uploads'] = uploads;
          if (!await audit({'action': 'international_purchase_updated_flutter',
              'beforeData': before, 'afterData': after}).timeout(const Duration(seconds: 30))) {
            _notice('Purchase updated, but audit log could not be saved.');
          }
        } catch (_) { _notice('Purchase updated, but audit log could not be saved.'); }
      }
    } catch (error) { _notice('Failed to update purchase. ${_message(error)}'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _updateStatus(String action, {required bool approval}) async {
    if (_busy || _loading || _purchase == null) return;
    if (_dirty) { _notice('Save your purchase changes before updating the status.'); return; }
    if (approval) {
      if (_status != 'confirmed' || !_ordered) return;
      if ((action == 'approved' && !_canApprove) || (action == 'rejected' && !_canReject)) {
        _notice('You do not have permission to perform this action.'); return;
      }
      if (action != 'approved' && action != 'rejected') return;
    } else {
      if (_status != 'pending' || !['confirmed', 'rejected'].contains(action)) return;
      if ((action == 'confirmed' && _purchase!['can_confirm'] == false) ||
          (action == 'rejected' && _purchase!['can_reject'] == false)) {
        _notice('You do not have permission to perform this action.'); return;
      }
    }
    setState(() => _confirming = true);
    final accepted = await _confirm(approval && action == 'approved'
        ? 'Approve this purchase? Approval ${_approvalCount + 1} of 3.'
        : 'Are you sure you want to mark this purchase as $action?');
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!accepted) return;
    setState(() { _statusUpdating = true; _validationErrors = null; });
    try {
      final response = await _client.put(
        Uri.parse('$_root/international/purchase/${widget.id}/${approval ? 'approve' : 'confirm'}/'),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode({'status': action}),
      ).timeout(const Duration(seconds: 45));
      final body = _decode(response);
      final data = _purchaseData(body);
      if (!mounted) return;
      _apply(data);
      _notice(_text(body['message'], 'Purchase status updated successfully.'));
    } catch (error) { _notice('Failed to update purchase status. ${_message(error)}'); }
    finally { if (mounted) setState(() => _statusUpdating = false); }
  }

  Future<void> _downloadInvoice() async {
    if (_busy) return;
    if (_dirty) { _notice('Please save your purchase changes before downloading the invoice.'); return; }
    final invoice = _text(_purchase?['invoice'], '');
    if (invoice.isEmpty) { _notice('Invoice number not available.'); return; }
    try {
      final uri = Uri.parse('$_root/international/purchase/${Uri.encodeComponent(invoice)}/');
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('Unable to open invoice.');
      }
    } catch (error) { _notice(_message(error)); }
  }

  String _imageUrl(String path) {
    if (path.isEmpty) return '';
    final uri = Uri.tryParse(path);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) return path;
    final base = (widget.imageBaseUrl ?? Uri.parse(_root).origin).replaceFirst(RegExp(r'/+$'), '');
    return '$base/${path.replaceFirst(RegExp(r'^/+'), '')}';
  }

  Widget _image(String path, {Uint8List? bytes}) {
    final placeholder = Container(width: 85, height: 85, alignment: Alignment.center,
      color: const Color(0xFFF1F5F9), child: const Icon(Icons.image_outlined, color: Colors.blueGrey));
    return ClipRRect(borderRadius: BorderRadius.circular(10), child: bytes != null
        ? Image.memory(bytes, width: 85, height: 85, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => placeholder)
        : path.isEmpty ? placeholder : Image.network(_imageUrl(path), width: 85, height: 85,
            fit: BoxFit.contain, errorBuilder: (_, __, ___) => placeholder));
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label, filled: true, fillColor: const Color(0xFFF8FAFC),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFDCE1EB))),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  );

  Widget _panel(String title, Widget child, {IconData icon = Icons.receipt_long_outlined}) =>
      Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE3E8F1))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: _blue, size: 21), const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w800)))]),
          const SizedBox(height: 20), child,
        ]));

  Widget _grid(List<Widget> children, {int maximum = 3}) => LayoutBuilder(builder: (context, constraints) {
    final count = (constraints.maxWidth / 290).floor().clamp(1, maximum);
    final width = (constraints.maxWidth - 16 * (count - 1)) / count;
    return Wrap(spacing: 16, runSpacing: 18,
      children: [for (final child in children) SizedBox(width: width, child: child)]);
  });

  Widget _alert(String message, {Color color = _blue}) => Container(
    width: double.infinity, margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
    child: Text(message, style: TextStyle(color: color, height: 1.5)),
  );

  Widget _field(String key, String label, {bool required = false, int lines = 1,
      TextInputType? keyboard}) => TextFormField(
    controller: _fields[key], enabled: _editable, maxLines: lines, keyboardType: keyboard,
    decoration: _decoration(label), onChanged: (_) => setState(() => _dirty = true),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) return '$label is required.';
      if (key == 'supplierEmail' && text.isNotEmpty &&
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) return 'Enter a valid email address.';
      return null;
    },
  );

  String _lookupLabel(Map<String, dynamic> row, bool country) {
    if (!country) return _text(row['name'], 'Company ${row['id']}');
    final name = _text(row['country_name'], ''), code = _text(row['country_code'], '');
    return name.isNotEmpty ? '$name${code.isEmpty ? '' : ' ($code)'}'
        : code.isNotEmpty ? code : 'Country ${row['id']}';
  }

  Widget _lookup(bool country) {
    final rows = country ? _countries : _companies;
    final value = country ? _country : _buyer;
    final matches = rows.where((row) => '${row['id']}' == value);
    final label = country ? 'Supplier Country *' : 'Buyer *';
    return FormField<String>(
      key: ValueKey('$label:$value'), initialValue: value,
      validator: (_) => value.isEmpty ? 'Please select ${country ? 'supplier country' : 'a buyer'}.' : null,
      builder: (state) => InkWell(
        onTap: !_editable ? null : () async {
          final selected = await showDialog<String>(context: context,
            builder: (_) => _PurchaseLookupDialog(title: label, selected: value,
              options: {for (final row in rows) '${row['id']}': _lookupLabel(row, country)}));
          if (!mounted || selected == null || !_editable) return;
          setState(() {
            if (country) { _country = selected; } else { _buyer = selected; }
            _dirty = true;
          });
        },
        child: InputDecorator(decoration: _decoration(label).copyWith(
          enabled: _editable, errorText: state.errorText,
          suffixIcon: const Icon(Icons.expand_more)),
          child: Text(matches.isNotEmpty ? _lookupLabel(matches.first, country)
              : value.isNotEmpty ? 'Selected ID: $value' : 'Search and select…')),
      ),
    );
  }

  Widget _dateField() => TextFormField(
    controller: _fields['date'], enabled: _editable, readOnly: true,
    decoration: _decoration('Purchase Date *').copyWith(suffixIcon: const Icon(Icons.calendar_month_outlined)),
    validator: (value) => DateTime.tryParse(value ?? '') == null ? 'Please select purchase date.' : null,
    onTap: () async {
      var initial = DateTime.tryParse(_fields['date']!.text) ?? DateTime.now();
      final first = DateTime(1900), last = DateTime(2200, 12, 31);
      if (initial.isBefore(first)) initial = first;
      if (initial.isAfter(last)) initial = last;
      final picked = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
      if (picked != null && mounted && _editable) setState(() {
        _fields['date']!.text = DateFormat('yyyy-MM-dd', 'en_US').format(picked); _dirty = true;
      });
    },
  );

  Widget _itemField(_EditPurchaseItem item, String key, String label,
      {bool integer = false, bool decimal = false, int lines = 1}) => TextFormField(
    controller: item.fields[key], enabled: _editable, maxLines: lines,
    keyboardType: integer ? TextInputType.number : decimal
        ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
    inputFormatters: integer ? [FilteringTextInputFormatter.digitsOnly] : null,
    decoration: _decoration(label), onChanged: (_) => setState(() => _dirty = true),
  );

  Widget _product(_EditPurchaseItem item, int index) => Container(
    key: ValueKey(item.key), margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE3E8F1))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text('Product ${index + 1}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800))),
        IconButton(tooltip: 'Remove product', onPressed: _editable && _items.length > 1 ? () => _remove(item) : null,
          icon: const Icon(Icons.delete_outline, color: Colors.red))]),
      const SizedBox(height: 12),
      _grid([
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _image(item.image, bytes: item.bytes), const SizedBox(height: 8),
          if (item.filename != null) Text(item.filename!, maxLines: 1, overflow: TextOverflow.ellipsis),
          OutlinedButton.icon(onPressed: _editable ? () => _pickImage(item) : null,
            icon: const Icon(Icons.upload_outlined, size: 18),
            label: Text(item.image.isEmpty && item.bytes == null ? 'Choose image' : 'Replace image')),
        ]),
        _itemField(item, 'product_name', 'Product Name *'),
        _itemField(item, 'color', 'Color'), _itemField(item, 'size', 'Size'),
        _itemField(item, 'total_pcs', 'Total Pcs *', integer: true),
        _itemField(item, 'unit_price', 'Unit Price *', decimal: true),
        InputDecorator(decoration: _decoration('Total Price'), child: Text(_amount(item.totalCents),
          style: const TextStyle(color: Color(0xFF198754), fontWeight: FontWeight.w800))),
        _itemField(item, 'note', 'Note', lines: 2),
      ]),
    ]),
  );

  String _timestamp(dynamic value) {
    final date = DateTime.tryParse('$value');
    return date == null ? '-' : DateFormat('dd/MM/yyyy, HH:mm:ss', 'en_US').format(date.toLocal());
  }

  Widget _approvalRecord(String label, dynamic name, dynamic date, dynamic signature,
      {bool? approved}) => Container(
    padding: const EdgeInsets.all(16), decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE3E8F1)), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.blueGrey)), const SizedBox(height: 8),
      if (approved != null) ...[_badge(approved ? 'Approved' : 'Pending'), const SizedBox(height: 8)],
      Text(_text(name, approved == false ? 'Awaiting Approval' : 'Not Assigned'),
        style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6), Text(_timestamp(date), style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
      if (_text(signature, '').isNotEmpty) ...[const SizedBox(height: 12), _image('$signature')],
    ]),
  );

  Widget _badge(String status) {
    final color = switch (status.toLowerCase()) {
      'approved' => const Color(0xFF198754), 'confirmed' => _blue,
      'rejected' => Colors.red, _ => const Color(0xFF9A6700),
    };
    return Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(30)),
      child: Text(status.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)));
  }

  Widget _summary(String label, String value, IconData icon, Color color) => Container(
    padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white,
      border: Border.all(color: const Color(0xFFE3E8F1)), borderRadius: BorderRadius.circular(16)),
    child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.blueGrey)), const SizedBox(height: 8),
      Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
    ])), Icon(icon, color: color, size: 30)]),
  );

  Widget _content() {
    final p = _purchase!;
    return Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('International Purchase / EDIT PURCHASE', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
      const SizedBox(height: 18),
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Invoice: ${_text(p['invoice'])}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 18)),
        _badge(_status), if (_dirty) _badge('Unsaved Changes'),
        OutlinedButton.icon(onPressed: _busy ? null : _downloadInvoice,
          icon: const Icon(Icons.download_outlined), label: const Text('Download Invoice')),
        TextButton.icon(onPressed: _busy ? null : _back,
          icon: const Icon(Icons.arrow_back), label: const Text('Back to Purchases')),
      ]),
      const SizedBox(height: 18),
      _grid([
        _summary('Product Items', '${_items.length}', Icons.inventory_2_outlined, _blue),
        _summary('Total Quantity', '$_totalQuantity', Icons.layers_outlined, const Color(0xFF9A6700)),
        _summary('Grand Total', _amount(_grandTotal), Icons.payments_outlined, const Color(0xFF198754)),
      ]), const SizedBox(height: 18),
      if (_readOnly) _alert('This purchase is $_status and is read-only.'),
      if (_validationErrors != null) _alert('Validation failed\n$_validationErrors', color: Colors.red),
      _panel('Purchase Details', _grid([
        InputDecorator(decoration: _decoration('Invoice Number'), child: Text(_text(p['invoice']))),
        _dateField(), _lookup(false),
      ])),
      _panel('Supplier Details', Column(children: [
        _grid([
          _field('supplierCompany', 'Supplier Company *', required: true),
          _field('supplierName', 'Supplier Name'),
          _field('supplierEmail', 'Supplier Email', keyboard: TextInputType.emailAddress),
          _field('supplierPhone', 'Supplier Phone', keyboard: TextInputType.phone), _lookup(true),
        ]), const SizedBox(height: 18), _field('supplierAddress', 'Supplier Address', lines: 3),
        const SizedBox(height: 18), _field('description', 'Description', lines: 4),
      ]), icon: Icons.business_outlined),
      _panel('Purchase Products', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_items.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No purchase products. Add a product to continue.')),
        for (var i = 0; i < _items.length; i++) _product(_items[i], i),
        const Divider(),
        Wrap(spacing: 24, runSpacing: 12, children: [
          Text('TOTAL PCS: $_totalQuantity', style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('TOTAL: ${_amount(_grandTotal)}', style: const TextStyle(color: Color(0xFF198754), fontWeight: FontWeight.w800)),
        ]), const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: !_editable ? null : () => setState(() {
          _items.add(_EditPurchaseItem(_nextKey++, {})); _dirty = true;
        }), icon: const Icon(Icons.add), label: const Text('Add Another Product')),
      ]), icon: Icons.inventory_2_outlined),
      _panel('Approval Details', Column(children: [
        _alert('Approval information is read-only. Updating this purchase does not change its existing status or approval records.'),
        _grid([
          _approvalRecord('Prepared By', p['prepared_by_name'], p['prepared_at'], p['prepared_signature']),
          _approvalRecord('Ordered By', p['ordered_by_name'], p['ordered_at'], p['ordered_signature']),
          for (var i = 1; i <= 3; i++) _approvalRecord('Approved By $i',
            p['approved_by_${i}_name'], p['approved_at_$i'], p['approved_signature_$i']),
        ]),
      ]), icon: Icons.verified_user_outlined),
      if (_status == 'confirmed') _panel('International Purchase Approval', Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Approval Progress: $_approvalCount of 3', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12), LinearProgressIndicator(value: (_approvalCount / 3).clamp(0.0, 1.0),
            color: const Color(0xFF198754), minHeight: 8, borderRadius: BorderRadius.circular(8)),
          const SizedBox(height: 18),
          _grid([for (var i = 1; i <= 3; i++) _approvalRecord('Approval $i',
            p['approved_by_${i}_name'], p['approved_at_$i'], p['approved_signature_$i'],
            approved: _truthy(p['approved_by_$i']))]),
          const SizedBox(height: 18),
          if (_dirty) _alert('Save your purchase changes before proceeding with approval or rejection.', color: const Color(0xFF9A6700)),
          if (_truthy(p['is_approved_by_me'])) _alert('You have already approved this purchase.', color: const Color(0xFF198754)),
          if (!_ordered) _alert('Purchase confirmation is required before approval.', color: const Color(0xFF9A6700)),
          if (_canApprove) _alert('Approval requires your staff signature. Three different staff members must approve this purchase.'),
          Wrap(spacing: 12, runSpacing: 12, children: [
            if (_canReject) OutlinedButton.icon(onPressed: _busy || _dirty ? null : () => _updateStatus('rejected', approval: true),
              icon: const Icon(Icons.cancel_outlined), label: const Text('Reject Purchase'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red)),
            if (_canApprove) FilledButton.icon(onPressed: _busy || _dirty ? null : () => _updateStatus('approved', approval: true),
              icon: const Icon(Icons.check_circle_outline), label: Text('Approve Purchase (${_approvalCount + 1}/3)'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF198754))),
          ]),
        ]), icon: Icons.verified_outlined),
      _panel('Save Purchase', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Grand Total: ${_amount(_grandTotal)}', style: const TextStyle(color: Color(0xFF198754), fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16), Wrap(spacing: 12, runSpacing: 12, children: [
          OutlinedButton(onPressed: _busy ? null : _back, child: const Text('Cancel')),
          FilledButton.icon(onPressed: !_editable || !_dirty || _items.isEmpty ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Updating…' : 'Update Purchase'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF198754))),
        ]),
      ])),
      if (_status == 'pending') _panel('Update Purchase Status', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_dirty) _alert('Save your purchase changes before updating the status.', color: const Color(0xFF9A6700)),
        DropdownButtonFormField<String>(
          key: ValueKey('status:$_selectedStatus:${p['id']}'), initialValue: _selectedStatus,
          decoration: _decoration('Select Status'),
          items: [const DropdownMenuItem(value: '', child: Text('Select status')),
            if (p['can_confirm'] != false) const DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
            if (p['can_reject'] != false) const DropdownMenuItem(value: 'rejected', child: Text('Rejected'))],
          onChanged: _busy || _dirty ? null : (value) => setState(() => _selectedStatus = value ?? ''),
        ), const SizedBox(height: 16),
        FilledButton(onPressed: _busy || _dirty || _selectedStatus.isEmpty ? null
            : () => _updateStatus(_selectedStatus, approval: false),
          style: FilledButton.styleFrom(backgroundColor: _selectedStatus == 'rejected' ? Colors.red : const Color(0xFF198754)),
          child: Text(_statusUpdating ? 'Updating…' : 'Update Status')),
        const SizedBox(height: 14),
        if (_selectedStatus == 'confirmed') _alert('Confirmation requires your staff signature.'),
        if (_selectedStatus == 'rejected') _alert('This purchase will be marked as rejected.', color: const Color(0xFF9A6700)),
      ]), icon: Icons.sync_outlined),
      if (_status == 'approved') _panel('International Purchase Fully Approved', Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          _alert('All three staff approvals have been successfully completed.', color: const Color(0xFF198754)),
          _badge('$_approvalCount/3 Approved'),
        ]), icon: Icons.done_all),
    ]));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving,
    onPopInvokedWithResult: (didPop, result) { if (!didPop) unawaited(_back()); },
    child: Scaffold(backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(backgroundColor: Colors.white, foregroundColor: _ink,
        leading: IconButton(onPressed: _busy ? null : _back, icon: const Icon(Icons.arrow_back)),
        title: const Text('Edit International Purchase', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
      body: SafeArea(child: _loading
        ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(), SizedBox(height: 16), Text('Loading international purchase…')]))
        : SingleChildScrollView(padding: const EdgeInsets.all(16),
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1300),
              child: _error != null || _purchase == null
                ? Column(children: [
                    _alert(_error ?? 'Purchase not found.', color: Colors.red),
                    Wrap(spacing: 12, children: [OutlinedButton(onPressed: _back, child: const Text('Back')),
                      FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Retry'))]),
                  ])
                : _content())))),
    ),
  );
}

class _EditPurchaseItem {
  _EditPurchaseItem(this.key, Map<String, dynamic> data)
      : id = data['id'], image = '${data['image'] ?? ''}',
        fields = {for (final name in ['product_name', 'color', 'size', 'total_pcs', 'unit_price', 'note'])
          name: TextEditingController(text: '${data[name] ?? ''}')};
  final int key;
  final dynamic id;
  final String image;
  final Map<String, TextEditingController> fields;
  Uint8List? bytes;
  String? filename, mime;
  int imageRevision = 0;
  BigInt get quantity => BigInt.tryParse(fields['total_pcs']!.text) ?? BigInt.zero;
  static BigInt parseCents(String value) {
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) return BigInt.zero;
    final parts = value.split('.');
    return BigInt.parse(parts[0]) * BigInt.from(100) +
        BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
  }
  BigInt get unitCents => parseCents(fields['unit_price']!.text);
  BigInt get totalCents => quantity * unitCents;
  void dispose() { for (final field in fields.values) { field.dispose(); } }
}

class _PurchaseLookupDialog extends StatefulWidget {
  const _PurchaseLookupDialog({required this.title, required this.selected, required this.options});
  final String title, selected;
  final Map<String, String> options;
  @override
  State<_PurchaseLookupDialog> createState() => _PurchaseLookupDialogState();
}

class _PurchaseLookupDialogState extends State<_PurchaseLookupDialog> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final options = widget.options.entries.where((entry) =>
        entry.value.toLowerCase().contains(_query.trim().toLowerCase())).toList();
    return AlertDialog(title: Text(widget.title), content: SizedBox(width: 460,
      height: MediaQuery.sizeOf(context).height * .55,
      child: Column(children: [
        TextField(autofocus: true, decoration: const InputDecoration(
          hintText: 'Search…', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          onChanged: (value) => setState(() => _query = value)),
        ListTile(leading: const Icon(Icons.clear_all), title: const Text('Clear selection'),
          onTap: () => Navigator.pop(context, '')),
        const Divider(height: 1),
        Expanded(child: options.isEmpty ? const Center(child: Text('No results found'))
          : ListView.builder(itemCount: options.length, itemBuilder: (context, index) {
              final entry = options[index];
              return ListTile(title: Text(entry.value), selected: entry.key == widget.selected,
                trailing: entry.key == widget.selected ? const Icon(Icons.check, color: Color(0xFF556EE6)) : null,
                onTap: () => Navigator.pop(context, entry.key));
            })),
      ])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))]);
  }
}
