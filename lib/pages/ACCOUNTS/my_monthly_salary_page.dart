import 'dart:async';
import 'dart:convert';

import 'package:beposoft/pages/api.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shows the authenticated staff member's salary. All financial calculations
/// are supplied by the API; this page does not recalculate payroll.
class MyMonthlySalaryPage extends StatefulWidget {
  const MyMonthlySalaryPage({super.key});

  @override
  State<MyMonthlySalaryPage> createState() => _MyMonthlySalaryPageState();
}

class _MyMonthlySalaryPageState extends State<MyMonthlySalaryPage> {
  static const _blue = Color(0xFF2563EB);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _green = Color(0xFF047857);
  static const _red = Color(0xFFB91C1C);
  final _client = http.Client();
  final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  final _number = NumberFormat('0.##', 'en_IN');
  late DateTime _selected;
  Map<String, dynamic> _staff = {};
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selected = DateTime(now.year, now.month);
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    _client.close();
    super.dispose();
  }

  String _text(dynamic value, [String fallback = '—']) =>
      value == null || value.toString().trim().isEmpty ? fallback : value.toString();

  String _numeric(dynamic value, {bool money = false}) {
    final parsed = num.tryParse(value?.toString() ?? '');
    if (parsed == null || !parsed.isFinite) return '—';
    return money ? _money.format(parsed) : _number.format(parsed);
  }

  String get _period => DateFormat('MMMM yyyy', 'en_US').format(_selected);

  Future<void> _load() async {
    final generation = ++_generation;
    final period = _selected;
    setState(() {
      _loading = true;
      _error = null;
      _records = [];
      _staff = {};
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || generation != _generation) return;
      final token = prefs.getString('token')?.trim() ?? '';
      if (token.isEmpty) {
        throw Exception('Please log in again to view your salary.');
      }
      final base = api.toString().replaceFirst(RegExp(r'/+$'), '');
      final root = base.endsWith('/api') ? base : '$base/api';
      final uri = Uri.parse('$root/staff/my/monthly/salary/').replace(
        queryParameters: {'month': '${period.month}', 'year': '${period.year}'},
      );
      final response = await _client.get(uri, headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 35));
      if (!mounted || generation != _generation) return;
      if (response.statusCode == 401) {
        throw Exception('Your session has expired. Please log in again.');
      }
      if (response.statusCode == 403) {
        throw Exception('You do not have permission to view these salary details.');
      }
      dynamic body;
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw Exception('The server returned an invalid response. Please try again.');
      }
      if (response.statusCode != 200 || body is! Map || body['status'] != 'success') {
        throw Exception(body is Map
            ? _text(body['message'] ?? body['detail'], 'Unable to load salary details.')
            : 'Unable to load salary details (${response.statusCode}).');
      }
      if (body['data'] is! List || body['staff'] is! Map) {
        throw const FormatException('Salary details are incomplete. Please try again.');
      }
      final records = <Map<String, dynamic>>[];
      for (final raw in body['data'] as List) {
        if (raw is! Map) throw const FormatException('Invalid salary record received.');
        final row = Map<String, dynamic>.from(raw);
        // Retain only the requested period if the server returns history too.
        if (int.tryParse('${row['month']}') == period.month &&
            int.tryParse('${row['year']}') == period.year) records.add(row);
      }
      setState(() {
        _staff = Map<String, dynamic>.from(body['staff'] as Map);
        _records = records;
      });
    } on TimeoutException {
      if (mounted && generation == _generation) {
        setState(() => _error = 'The request timed out. Check your connection and try again.');
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        final message = error is FormatException ? error.message.toString()
            : error is Exception ? error.toString().replaceFirst('Exception: ', '')
            : 'Unable to load salary details. Please try again.';
        setState(() => _error = message);
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _choosePeriod() async {
    var month = _selected.month;
    var year = _selected.year;
    final now = DateTime.now();
    final chosen = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) {
        return AlertDialog(
          title: const Text('Salary period'),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int>(
                initialValue: year,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Year', border: OutlineInputBorder()),
                items: [for (var y = now.year; y >= 1900; y--)
                  DropdownMenuItem(value: y, child: Text('$y'))],
                onChanged: (value) {
                  if (value == null) return;
                  update(() {
                    year = value;
                    if (year == now.year && month > now.month) month = now.month;
                  });
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                key: ValueKey('$year-$month'),
                initialValue: month,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Month', border: OutlineInputBorder()),
                items: [for (var m = 1; m <= (year == now.year ? now.month : 12); m++)
                  DropdownMenuItem(value: m,
                    child: Text(DateFormat('MMMM', 'en_US').format(DateTime(year, m))))],
                onChanged: (value) { if (value != null) update(() => month = value); },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, DateTime(year, month)),
              child: const Text('View salary')),
          ],
        );
      }),
    );
    if (!mounted || chosen == null || chosen == _selected) return;
    setState(() => _selected = chosen);
    await _load();
  }

  void _moveMonth(int delta) {
    final next = DateTime(_selected.year, _selected.month + delta);
    final now = DateTime.now();
    if (next.year < 1900 || next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _selected = next);
    unawaited(_load());
  }

  Widget _card(Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE2E8F0))),
    child: child,
  );

  Widget _section(String title, IconData icon, List<Widget> children) => _card(
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: _blue, size: 21), const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)))]),
      const SizedBox(height: 14), ...children,
    ]),
  );

  Widget _row(String label, String value, {Color? color, bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 3, child: Text(label, style: TextStyle(color: strong ? _ink : _muted,
        fontSize: 13, fontWeight: strong ? FontWeight.w700 : FontWeight.w400))),
      const SizedBox(width: 12),
      Flexible(flex: 2, child: Align(alignment: Alignment.centerRight,
        child: SelectableText(value, textAlign: TextAlign.right,
          style: TextStyle(color: color ?? _ink, fontSize: 13, fontWeight: FontWeight.w700)))),
    ]),
  );

  Widget _staffCard() => _card(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    CircleAvatar(radius: 25, backgroundColor: const Color(0xFFEFF6FF),
      child: const Icon(Icons.person_outline_rounded, color: _blue, size: 27)),
    const SizedBox(width: 14),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_text(_staff['name']), style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text('${_text(_staff['staff_id'])} • ${_text(_staff['designation'])}',
        style: const TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 5),
      Text('Department: ${_text(_staff['department'])}', style: const TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 5),
      Text('Current salary: ${_numeric(_staff['current_salary'], money: true)}',
        style: const TextStyle(color: _muted, fontSize: 12)),
    ])),
  ]));

  Widget _salary(Map<String, dynamic> salary) {
    String n(String key) => _numeric(salary[key]);
    String m(String key) => _numeric(salary[key], money: true);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_period.toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 1.1)),
          const SizedBox(height: 16),
          const Text('Final salary', style: TextStyle(color: Colors.white, fontSize: 14)),
          const SizedBox(height: 6),
          SelectableText(m('final_salary'), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          Wrap(spacing: 24, runSpacing: 12, children: [
            _heroMetric('Gross salary', m('gross_salary')),
            _heroMetric('Additions', m('total_additions')),
            _heroMetric('Deductions', m('total_deductions')),
          ]),
        ]),
      ),
      _section('Salary breakdown', Icons.account_balance_wallet_outlined, [
        _row('Monthly salary', m('monthly_salary')),
        _row('Bonus', m('bonus'), color: _green),
        _row('Incentives', m('incentives'), color: _green),
        _row('Total additions', m('total_additions'), color: _green, strong: true),
        const Divider(),
        _row('Gross salary', m('gross_salary'), strong: true),
        _row('Attendance deductions', m('attendance_deduction'), color: _red),
        _row('Late arrival deduction', m('late_come_deduction'), color: _red),
        _row('Fines', m('fines'), color: _red),
        _row('Total deductions', m('total_deductions'), color: _red, strong: true),
        const Divider(),
        _row('Final salary', m('final_salary'), color: _blue, strong: true),
      ]),
      _section('Attendance & leave', Icons.event_available_outlined, [
        _row('Present days', n('present')),
        _row('Absent days', n('absent')),
        _row('Half days', n('half_day')),
        _row('Paid leaves', n('paid_leaves')),
        _row('Paid leave used', n('paid_leave_used')),
        _row('Remaining paid leaves', n('remaining_paid_leaves')),
        _row('Deductible absent days', n('deductible_absent_days')),
        _row('Late arrivals', n('late_comes')),
        _row('Leave days for late arrivals', n('late_leave_days')),
      ]),
      _section('Calculation details', Icons.calculate_outlined, [
        _row('Calendar days', n('actual_calendar_days')),
        _row('Salary calculation days', n('salary_calculation_days')),
        _row('Per-day salary', m('per_day_salary')),
        _row('Absent deduction', m('absent_deduction')),
        _row('Half-day deduction', m('half_day_deduction')),
        _row('Attendance deduction', m('attendance_deduction')),
        _row('Salary after attendance deductions', m('attendance_payable_salary')),
        const SizedBox(height: 8),
        const Text('Amounts and attendance calculations are provided by payroll.',
          style: TextStyle(color: _muted, fontSize: 12, height: 1.5)),
      ]),
      _section('Note', Icons.notes_rounded, [
        SelectableText(_text(salary['note'], 'No note added for this month.'),
          style: const TextStyle(color: _muted, height: 1.5)),
      ]),
    ]);
  }

  Widget _heroMetric(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
    ],
  );

  Widget _stateCard({required IconData icon, required String title, required String message, bool retry = false}) => _card(
    Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Column(children: [
      Icon(icon, color: retry ? _red : _blue, size: 42), const SizedBox(height: 14),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8), Text(message, textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, height: 1.5)),
      if (retry) ...[const SizedBox(height: 16),
        FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again'))],
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isCurrent = _selected.year == now.year && _selected.month == now.month;
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('My Salary', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        backgroundColor: Colors.white, foregroundColor: _ink, surfaceTintColor: Colors.transparent,
        actions: [IconButton(tooltip: 'Refresh salary', onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(padding: EdgeInsets.all(constraints.maxWidth < 400 ? 12 : 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Salary overview', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  const Text('Choose a month to view your salary details.', style: TextStyle(color: _muted, fontSize: 12)),
                  const SizedBox(height: 16),
                  Row(children: [
                    IconButton(tooltip: 'Previous month', onPressed: _selected.year == 1900 && _selected.month == 1
                      ? null : () => _moveMonth(-1), icon: const Icon(Icons.chevron_left)),
                    Expanded(child: OutlinedButton.icon(onPressed: _choosePeriod,
                      icon: const Icon(Icons.calendar_month_outlined, size: 18),
                      label: Text(_period, textAlign: TextAlign.center),
                      style: OutlinedButton.styleFrom(foregroundColor: _blue,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                    IconButton(tooltip: 'Next month', onPressed: isCurrent ? null : () => _moveMonth(1),
                      icon: const Icon(Icons.chevron_right)),
                  ]),
                  if (!isCurrent) Align(alignment: Alignment.centerRight, child: TextButton(
                    onPressed: () {
                      setState(() => _selected = DateTime(now.year, now.month));
                      unawaited(_load());
                    }, child: const Text('Current month'))),
                ])),
                if (_loading) _card(const Padding(padding: EdgeInsets.all(36), child: Column(children: [
                  CircularProgressIndicator(), SizedBox(height: 18),
                  Text('Loading salary details…', style: TextStyle(color: _muted)),
                ])))
                else if (_error != null) _stateCard(icon: Icons.cloud_off_outlined,
                  title: 'Unable to load salary', message: _error!, retry: true)
                else ...[
                  if (_staff.isNotEmpty) _staffCard(),
                  if (_records.isEmpty) _stateCard(icon: Icons.receipt_long_outlined,
                    title: 'No salary record for $_period',
                    message: 'Choose another month or check again after payroll is updated.')
                  else ...[
                    if (_records.length > 1) Padding(padding: const EdgeInsets.only(bottom: 12),
                      child: Text('${_records.length} salary records for $_period', style: const TextStyle(color: _muted))),
                    for (final record in _records) _salary(record),
                  ],
                ],
                const SizedBox(height: 12),
              ]),
            ),
          )),
        )),
      ),
    );
  }
}
