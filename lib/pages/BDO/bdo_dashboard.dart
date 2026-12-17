import 'package:beposoft/pages/ACCOUNTS/my_monthly_salary_page.dart';
import 'package:beposoft/pages/BDM/self_sales_point_ranking_page.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:beposoft/pages/ACCOUNTS/add_district.dart';
import 'package:beposoft/pages/ACCOUNTS/add_self_attendance.dart';
import 'package:beposoft/pages/ACCOUNTS/add_services.dart';
// import 'package:beposoft/pages/ACCOUNTS/call_log.dart';
import 'package:beposoft/pages/ACCOUNTS/customer.dart';
import 'package:beposoft/pages/ACCOUNTS/mailboxpage..dart';
import 'package:beposoft/pages/ACCOUNTS/my_grv_page.dart';
import 'package:beposoft/pages/ACCOUNTS/order_list.dart';
import 'package:beposoft/pages/ADMIN/localpurchaseorderscreen.dart';
import 'package:beposoft/pages/BDO/EmployeeLeaveFormPage%20.dart';
import 'package:beposoft/pages/BDO/add_district.dart';
import 'package:beposoft/pages/BDO/bdo_customer_list.dart';
import 'package:beposoft/pages/BDO/bdo_order_list.dart';
import 'package:beposoft/pages/BDO/categorywise_sales_report.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_order_view.dart';
import 'package:beposoft/pages/logout_hekper.dart';
import 'package:intl/intl.dart';
import 'package:beposoft/pages/auth_status_checker.dart';

import 'package:beposoft/loginpage.dart';
import 'package:beposoft/pages/ACCOUNTS/add_attribute.dart';
import 'package:beposoft/pages/ACCOUNTS/add_bank.dart';
import 'package:beposoft/pages/ACCOUNTS/add_company.dart';
import 'package:beposoft/pages/ACCOUNTS/add_department.dart';
import 'package:beposoft/pages/ACCOUNTS/add_family.dart';
import 'package:beposoft/pages/ACCOUNTS/add_state.dart';
import 'package:beposoft/pages/ACCOUNTS/add_supervisor.dart';
import 'package:beposoft/pages/ACCOUNTS/dorwer.dart';
import 'package:beposoft/pages/ACCOUNTS/methods.dart';
import 'package:beposoft/pages/ACCOUNTS/profilepage.dart';
import 'package:beposoft/pages/api.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class bdo_dashbord extends StatefulWidget {
  @override
  State<bdo_dashbord> createState() => _bdo_dashbordState();
}

class _bdo_dashbordState extends State<bdo_dashbord>
    with WidgetsBindingObserver {
  List<String> statusOptions = [
    "pending",
    "approved",
    "rejected",
  ];

  List<Map<String, dynamic>> grvlist = [];
  List<Map<String, dynamic>> proforma = [];
  List<Map<String, dynamic>> salesReportList = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> filteredOrders = [];
  List<Map<String, dynamic>> shippedOrders = [];

  Map<String, String> myAttendanceByDate = {};
  bool isMyAttendanceLoading = true;
  bool myAttendanceFailed = false;
  bool _attendanceRequestBusy = false;

  int customers = 0;

  bool isFetchingInboxMailCount = false;

  List<Map<String, dynamic>> customer = [];
  List<Map<String, dynamic>> filteredProducts = [];

  int inboxMailCount = 0;

  Timer? mailCountTimer;

  String? username = '';

  String profileImage = '';

  bool isManager = false;

  // ============================================================
  // MY ORDER SUMMARY
  // ============================================================

  int myGrvBills = 0;
  double myGrvOrderAmount = 0.0;
  double myGrvAmount = 0.0;
  bool isMyGrvSummaryLoading = false;
  bool hasMyGrvSummaryError = false;

  int myTotalBills = 0;
  double myTotalAmount = 0.0;

  int myInvoiceCreatedBills = 0;

  int myTodaysBills = 0;
  double myTodaysTotalAmount = 0.0;

  bool isMyOrderSummaryLoading = false;

  // ============================================================
  // CALL DURATION SUMMARY
  //
  // API:
  // GET /api/sales/team/member/daily/report/add/
  //
  // TODAY:
  // start_date = today
  // end_date   = today
  //
  // CURRENT MONTH:
  // start_date = first day of current month
  // end_date   = today
  // ============================================================

  int? _dashboardStaffId;
  int? _mySalesRank;
  double? _mySalesPoints;
  bool _isMySalesPointsLoading = true;
  int _dashboardRankingRequest = 0;
  int? _todayDashboardCallSeconds;
  int? _monthDashboardCallSeconds;

  int todayActiveCallCount = 0;
  int todayProductiveCallCount = 0;
  int todayNewLeads = 0;
  double todayAverageCallDurationPercent = 0.0;

  int monthActiveCallCount = 0;
  int monthProductiveCallCount = 0;
  int monthNewLeads = 0;
  double monthAverageCallDurationPercent = 0.0;

  bool isCallDurationSummaryLoading = false;

  // ============================================================
  // BOTTOM NAVIGATION + DASHBOARD SEARCH
  // ============================================================

  bool isBottomSearchOpen = false;

  String dashboardSearchQuery = '';

  final TextEditingController dashboardSearchController =
      TextEditingController();

  final FocusNode dashboardSearchFocusNode = FocusNode();

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _getUsername();
    getGrvList();
    fetchproformaData();
    getSalesReport();
    fetchOrderData();
    getcustomer();
    fetchInboxMailCount();
    getProfile();
    fetchMyOrderSummary();
    fetchMyGrvSummary();
    fetchCallDurationSummary();
    fetchMyAttendanceDetails();

    mailCountTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        if (mounted) {
          fetchInboxMailCount();
        }
      },
    );

    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!mounted) return;

        AuthStatusChecker.start(context);
      },
    );

    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!mounted) return;

        checkAppUpdate(context);
      },
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    mailCountTimer?.cancel();
    _dashboardRankingRequest++;

    dashboardSearchController.dispose();

    dashboardSearchFocusNode.dispose();

    super.dispose();
  }

  // ============================================================
  // APP LIFECYCLE
  // ============================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      fetchInboxMailCount();
      fetchMyOrderSummary();
    fetchMyGrvSummary();
      fetchCallDurationSummary();
      _fetchMyDashboardSalesPoints();
      fetchMyAttendanceDetails();
    }
  }

  // ============================================================
  // MY ORDER SUMMARY
  // ============================================================

  Future<void> fetchMyAttendanceDetails() async {
    if (!mounted || _attendanceRequestBusy) return;
    _attendanceRequestBusy = true;
    setState(() { isMyAttendanceLoading = true; myAttendanceFailed = false; });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) throw Exception('Login required');
      final response = await http.get(
        Uri.parse('$api/api/staff/attendance/my/details/'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw Exception('Attendance request failed');
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['status'] != 'success' || decoded['data'] is! List) {
        throw Exception('Invalid attendance response');
      }
      final statuses = <String, String>{};
      final newestIds = <String, int>{};
      for (final row in decoded['data'] as List) {
        if (row is! Map) throw Exception('Invalid attendance record');
        final date = DateTime.tryParse(row['attendance_date']?.toString() ?? '');
        if (date == null) continue;
        final key = DateFormat('yyyy-MM-dd').format(date);
        final id = int.tryParse(row['id']?.toString() ?? '') ?? 0;
        if (newestIds.containsKey(key) && newestIds[key]! >= id) continue;
        newestIds[key] = id;
        statuses[key] = row['status']?.toString().trim().toLowerCase() ?? '';
      }
      if (!mounted) return;
      setState(() => myAttendanceByDate = statuses);
    } catch (error) {
      debugPrint('MY ATTENDANCE ERROR: $error');
      if (mounted) setState(() => myAttendanceFailed = true);
    } finally {
      _attendanceRequestBusy = false;
      if (mounted) setState(() => isMyAttendanceLoading = false);
    }
  }

  Widget _buildMyAttendanceCalendarCard() {
    final now = DateTime.now();
    final month = DateFormat('MMM').format(now);
    final first = DateTime(now.year, now.month, 1);
    final days = DateTime(now.year, now.month + 1, 0).day;
    final offset = first.weekday - 1;
    final rows = ((offset + days) / 7).ceil();
    const sundayBlue = Color(0xFF134D99);
    const saturdayBlue = Color(0xFF91C9F2);
    const pink = Color(0xFFEB4899);
    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(color: Colors.black87, fontSize: 7)),
      ],
    );
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: InkWell(
        onTap: () async {
          await Navigator.push<void>(context, MaterialPageRoute<void>(
            builder: (context) => StaffSelfAttendanceScreen(),
          ));
          if (!mounted) return;
          await fetchMyAttendanceDetails();
        },
        child: LayoutBuilder(builder: (context, constraints) {
          // A minimum design canvas keeps every label and all six calendar
          // rows inside the card, including on narrow screens.
          final designWidth = constraints.maxWidth < 220 ? 220.0 : constraints.maxWidth;
          final designHeight = constraints.maxHeight < 280 ? 280.0 : constraints.maxHeight;
          return FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(width: designWidth, height: designHeight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                      child: Text('$month Attendance', style: const TextStyle(
                        color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)))),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFBFDDFB), borderRadius: BorderRadius.circular(8)),
                      child: Text(month, style: const TextStyle(color: Color(0xFF154776), fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  const SizedBox(height: 7),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(
                    'Attendance tracking • ${DateFormat('MMMM yyyy').format(now)}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500))),
                  const SizedBox(height: 10),
                  Expanded(child: Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 8, offset: const Offset(0, 3))]),
                    padding: const EdgeInsets.all(8),
                    child: Column(children: [
                      const SizedBox(height: 5),
                      Row(children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((day) =>
                        Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown,
                          child: Text(day, style: const TextStyle(color: Color(0xFF355A7A), fontSize: 10, fontWeight: FontWeight.w700)))))).toList()),
                      const SizedBox(height: 10),
                      Expanded(child: isMyAttendanceLoading
                        ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                        : myAttendanceFailed
                          ? Center(child: TextButton(onPressed: fetchMyAttendanceDetails, child: const Text('Retry attendance')))
                          : Column(children: List.generate(rows, (week) => Expanded(
                            child: Row(children: List.generate(7, (column) {
                              final day = week * 7 + column - offset + 1;
                              final valid = day >= 1 && day <= days;
                              final date = DateTime(now.year, now.month, day);
                              final status = valid ? myAttendanceByDate[DateFormat('yyyy-MM-dd').format(date)] : null;
                              final today = valid && day == now.day;
                              final absent = status == 'absent';
                              final sunday = valid && date.weekday == DateTime.sunday;
                              final saturday = valid && date.weekday == DateTime.saturday;
                              final background = !valid ? const Color(0xFFF8F8F8)
                                : today ? pink : absent ? Colors.black
                                : sunday ? sundayBlue : saturday ? saturdayBlue : Colors.white;
                              final foreground = today || absent || sunday ? Colors.white
                                : saturday ? sundayBlue : Colors.black;
                              return Expanded(child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Tooltip(message: valid ? '${DateFormat('dd MMM yyyy').format(date)}: ${status ?? 'No attendance record'}' : '',
                                  child: Container(
                                    width: double.infinity, height: double.infinity,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(7),
                                      border: Border.all(color: const Color(0xFFF0F0F0), width: 0.5),
                                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(valid ? 0.14 : 0.04), blurRadius: 3, offset: const Offset(0, 2))]),
                                    child: valid ? FittedBox(fit: BoxFit.scaleDown, child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Text('$day', style: TextStyle(color: foreground, fontSize: 17, fontWeight: FontWeight.w800)))) : null,
                                  ),
                                ),
                              ));
                            })),
                          )))),
                      const SizedBox(height: 12),
                      FittedBox(fit: BoxFit.scaleDown, child: Row(children: [
                        legend(Colors.black, 'Absent'), const SizedBox(width: 9),
                        legend(pink, 'Today'), const SizedBox(width: 9),
                        legend(saturdayBlue, 'Saturday'), const SizedBox(width: 9),
                        legend(sundayBlue, 'Sunday'),
                      ])),
                      const SizedBox(height: 4),
                    ]),
                  )),
                ]),
              ),
            ),
          );
        }),
        ),
      ),
    );
  }

  Future<void> fetchMyGrvSummary() async {
    if (!mounted || isMyGrvSummaryLoading) return;
    setState(() {
      isMyGrvSummaryLoading = true;
      hasMyGrvSummaryError = false;
    });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) {
        throw StateError('Authentication token is missing');
      }
      final now = DateTime.now();
      final dateFormat = DateFormat('yyyy-MM-dd');
      final uri = Uri.parse('$api/api/my/grv/data/').replace(
        queryParameters: {
          'start_date': dateFormat.format(DateTime(now.year, now.month, 1)),
          'end_date': dateFormat.format(DateTime(now.year, now.month + 1, 0)),
        },
      );
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      }).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw HttpException('My GRV request failed: ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('Invalid My GRV response');
      final result = decoded['results'] ?? decoded;
      if (result is! Map || result['status'] != 'success' ||
          result['order_summary'] is! Map || result['summary'] is! Map) {
        throw const FormatException('My GRV summary is missing');
      }
      final orderSummary = result['order_summary'] as Map;
      final summary = result['summary'] as Map;
      final bills = int.tryParse(summary['total_grv_count'].toString());
      final orderAmount = double.tryParse(orderSummary['total_order_amount'].toString());
      final grvAmount = double.tryParse(summary['total_grv_amount'].toString());
      if (bills == null || orderAmount == null || grvAmount == null ||
          !orderAmount.isFinite || !grvAmount.isFinite) {
        throw const FormatException('Invalid My GRV summary totals');
      }
      if (!mounted) return;
      setState(() {
        myGrvBills = bills;
        myGrvOrderAmount = orderAmount;
        myGrvAmount = grvAmount;
      });
    } catch (error, stackTrace) {
      debugPrint('MY GRV SUMMARY ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => hasMyGrvSummaryError = true);
    } finally {
      if (mounted) setState(() => isMyGrvSummaryLoading = false);
    }
  }

  Future<void> fetchMyOrderSummary() async {
    if (!mounted) return;

    setState(() {
      isMyOrderSummaryLoading = true;
    });

    try {
      final String? token = await getTokenFromPrefs();

      if (token == null || token.trim().isEmpty) {
        if (!mounted) return;

        setState(() {
          myTotalBills = 0;
          myTotalAmount = 0.0;
          myInvoiceCreatedBills = 0;
          myTodaysBills = 0;
          myTodaysTotalAmount = 0.0;
        });

        return;
      }

      final http.Response response = await http.get(
        Uri.parse(
          '$api/api/my/order/summary/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint(
        'MY ORDER SUMMARY RESPONSE: ${response.statusCode}',
      );

      debugPrint(
        'MY ORDER SUMMARY BODY: ${response.body}',
      );

      if (response.statusCode == 200) {
        final dynamic parsed = jsonDecode(
          response.body,
        );

        if (parsed is Map<String, dynamic> &&
            parsed['status'] == 'success') {
          final Map<String, dynamic> currentMonthOrders =
              parsed['current_month_orders'] is Map
                  ? Map<String, dynamic>.from(
                      parsed['current_month_orders'],
                    )
                  : <String, dynamic>{};

          final Map<String, dynamic> todayOrders =
              parsed['today_orders'] is Map
                  ? Map<String, dynamic>.from(
                      parsed['today_orders'],
                    )
                  : <String, dynamic>{};

          final Map<String, dynamic> invoiceCreated =
              parsed['invoice_created'] is Map
                  ? Map<String, dynamic>.from(
                      parsed['invoice_created'],
                    )
                  : <String, dynamic>{};

          if (!mounted) return;

          setState(() {
            myTotalBills = int.tryParse(
                  currentMonthOrders['count']?.toString() ?? '0',
                ) ??
                0;

            myTotalAmount = double.tryParse(
                  currentMonthOrders['total_amount']?.toString() ?? '0',
                ) ??
                0.0;

            myInvoiceCreatedBills = int.tryParse(
                  invoiceCreated['count']?.toString() ?? '0',
                ) ??
                0;

            myTodaysBills = int.tryParse(
                  todayOrders['count']?.toString() ?? '0',
                ) ??
                0;

            myTodaysTotalAmount = double.tryParse(
                  todayOrders['total_amount']?.toString() ?? '0',
                ) ??
                0.0;
          });
        } else {
          if (!mounted) return;

          setState(() {
            myTotalBills = 0;
            myTotalAmount = 0.0;
            myInvoiceCreatedBills = 0;
            myTodaysBills = 0;
            myTodaysTotalAmount = 0.0;
          });
        }
      } else {
        debugPrint(
          'Failed to fetch my order summary: ${response.statusCode}',
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        'MY ORDER SUMMARY ERROR: $error',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );
    } finally {
      if (mounted) {
        setState(() {
          isMyOrderSummaryLoading = false;
        });
      }
    }
  }

  // ============================================================
  // CALL DURATION SUMMARY
  // ============================================================

  Future<void> fetchCallDurationSummary() async {
    if (!mounted) return;

    setState(() {
      isCallDurationSummaryLoading = true;
    });

    try {
      final String? token = await getTokenFromPrefs();

      if (token == null || token.trim().isEmpty) {
        if (!mounted) return;

        setState(() {
          _todayDashboardCallSeconds = null;
          _monthDashboardCallSeconds = null;
          todayActiveCallCount = 0;
          todayProductiveCallCount = 0;
          todayNewLeads = 0;
          todayAverageCallDurationPercent = 0.0;

          monthActiveCallCount = 0;
          monthProductiveCallCount = 0;
          monthNewLeads = 0;
          monthAverageCallDurationPercent = 0.0;
        });

        return;
      }

      final DateTime now = DateTime.now();

      final String today = DateFormat(
        'yyyy-MM-dd',
      ).format(now);

      final String firstDayOfMonth = DateFormat(
        'yyyy-MM-dd',
      ).format(
        DateTime(
          now.year,
          now.month,
          1,
        ),
      );

      Future<Map<String, dynamic>> fetchSummary({
        required String startDate,
        required String endDate,
        required String requestType,
      }) async {
        final Uri uri = Uri.parse(
          '$api/api/sales/team/member/daily/report/add/',
        ).replace(
          queryParameters: {
            'start_date': startDate,
            'end_date': endDate,
            'page': '1',
            'page_size': '100',
          },
        );

        debugPrint(
          '=============================================',
        );

        debugPrint(
          'CALL DURATION REQUEST TYPE: $requestType',
        );

        debugPrint(
          'CALL DURATION URL: $uri',
        );

        final http.Response response = await http.get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Cache-Control': 'no-cache',
          },
        );

        debugPrint(
          'CALL DURATION RESPONSE [$requestType]: ${response.statusCode}',
        );

        debugPrint(
          'CALL DURATION BODY [$requestType]: ${response.body}',
        );

        debugPrint(
          '=============================================',
        );

        if (response.statusCode != 200) {
          throw Exception(
            'Failed to fetch $requestType '
            'call duration summary '
            '(${response.statusCode})',
          );
        }

        final dynamic decoded = jsonDecode(
          response.body,
        );

        if (decoded is! Map<String, dynamic>) {
          throw Exception(
            'Invalid response format',
          );
        }

        final dynamic results = decoded['results'];

        if (results is! Map) {
          throw Exception(
            'Invalid results data',
          );
        }

        final dynamic rawSummary = results['summary'];

        if (rawSummary is! Map) {
          throw Exception(
            'Invalid summary data',
          );
        }

        final summary = Map<String, dynamic>.from(rawSummary);
        summary['_dashboard_duration_seconds'] = _dashboardSummaryDuration(summary) ??
            await _sumDashboardReportDurations(decoded, uri, token)
                .catchError((Object _) => null);
        return summary;
      }

      final List<Map<String, dynamic>> summaries =
          await Future.wait<Map<String, dynamic>>(
        [
          fetchSummary(
            startDate: today,
            endDate: today,
            requestType: 'TODAY',
          ),
          fetchSummary(
            startDate: firstDayOfMonth,
            endDate: today,
            requestType: 'CURRENT MONTH',
          ),
        ],
      );

      final Map<String, dynamic> todaySummary = summaries[0];

      final Map<String, dynamic> monthSummary = summaries[1];

      final int parsedTodayActive = int.tryParse(
            todaySummary['active_count']?.toString() ?? '0',
          ) ??
          0;

      final int parsedTodayProductive = int.tryParse(
            todaySummary['productive_count']?.toString() ?? '0',
          ) ??
          0;

      final int parsedTodayNewLeads = int.tryParse(
            todaySummary['new_leads']?.toString() ?? '0',
          ) ??
          0;

      final double parsedTodayAverage = double.tryParse(
            todaySummary['call_duration_average_8hrs']?.toString() ?? '0',
          ) ??
          0.0;

      final int parsedMonthActive = int.tryParse(
            monthSummary['active_count']?.toString() ?? '0',
          ) ??
          0;

      final int parsedMonthProductive = int.tryParse(
            monthSummary['productive_count']?.toString() ?? '0',
          ) ??
          0;

      final int parsedMonthNewLeads = int.tryParse(
            monthSummary['new_leads']?.toString() ?? '0',
          ) ??
          0;

      final double parsedMonthAverage = double.tryParse(
            monthSummary['call_duration_average_8hrs']?.toString() ?? '0',
          ) ??
          0.0;

      debugPrint(
        '=============================================',
      );

      debugPrint(
        'TODAY ACTIVE CALL: $parsedTodayActive',
      );

      debugPrint(
        'TODAY PRODUCTIVE CALL: $parsedTodayProductive',
      );

      debugPrint(
        'TODAY NEW LEADS: $parsedTodayNewLeads',
      );

      debugPrint(
        'TODAY AVG CALL DURATION: $parsedTodayAverage',
      );

      debugPrint(
        'MONTH ACTIVE CALL: $parsedMonthActive',
      );

      debugPrint(
        'MONTH PRODUCTIVE CALL: $parsedMonthProductive',
      );

      debugPrint(
        'MONTH NEW LEADS: $parsedMonthNewLeads',
      );

      debugPrint(
        'MONTH AVG CALL DURATION: $parsedMonthAverage',
      );

      debugPrint(
        '=============================================',
      );

      if (!mounted) return;

      setState(() {
        _todayDashboardCallSeconds = todaySummary['_dashboard_duration_seconds'] as int?;
        _monthDashboardCallSeconds = monthSummary['_dashboard_duration_seconds'] as int?;
        todayActiveCallCount = parsedTodayActive;
        todayProductiveCallCount = parsedTodayProductive;
        todayNewLeads = parsedTodayNewLeads;
        todayAverageCallDurationPercent = parsedTodayAverage;

        monthActiveCallCount = parsedMonthActive;
        monthProductiveCallCount = parsedMonthProductive;
        monthNewLeads = parsedMonthNewLeads;
        monthAverageCallDurationPercent = parsedMonthAverage;
      });
    } catch (error, stackTrace) {
      debugPrint(
        'CALL DURATION SUMMARY ERROR: $error',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );

      if (!mounted) return;

      setState(() {
        _todayDashboardCallSeconds = null;
        _monthDashboardCallSeconds = null;
        todayActiveCallCount = 0;
        todayProductiveCallCount = 0;
        todayNewLeads = 0;
        todayAverageCallDurationPercent = 0.0;

        monthActiveCallCount = 0;
        monthProductiveCallCount = 0;
        monthNewLeads = 0;
        monthAverageCallDurationPercent = 0.0;
      });
    } finally {
      if (mounted) {
        setState(() {
          isCallDurationSummaryLoading = false;
        });
      }
    }
  }

  // ============================================================
  // FORMAT COMPACT AMOUNT
  // ============================================================

  String formatCompactAmount(dynamic value) {
    double amount = 0.0;

    if (value is int) {
      amount = value.toDouble();
    } else if (value is double) {
      amount = value;
    } else {
      amount = double.tryParse(
            value.toString(),
          ) ??
          0.0;
    }

    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(2)} Cr';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(2)} L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(2)} K';
    } else {
      return amount.toStringAsFixed(2);
    }
  }

  String formatCallDurationPercentage(double value) {
    if (value % 1 == 0) {
      return '${value.toStringAsFixed(0)}%';
    }

    return '${value.toStringAsFixed(1)}%';
  }

  Widget _buildInfoCard(
    String value,
    String label,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(
            height: 4,  
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white70,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildMyOrderSummaryCard() {
    String sales(String value) => isMyOrderSummaryLoading ? '...' : value;
    String calls(String value) => isCallDurationSummaryLoading ? '...' : value;

    Widget tile(String label, String value, {bool emphasis = false}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(emphasis ? 1 : .96),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, style: TextStyle(
              fontSize: emphasis ? 18 : 16, height: 1.15,
              color: emphasis ? const Color(0xFF0F172A) : const Color(0xFF0F172A),
              fontWeight: FontWeight.w900))),
        ]),
      );
    }

    Widget pair(Widget left, Widget right) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: left), const SizedBox(width: 10), Expanded(child: right)],
    );

    Widget durationRow(String label, int? seconds) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withOpacity(.96), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        const Icon(Icons.phone_in_talk_rounded, color: Color(0xFF0F172A), size: 16),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.w800))),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight,
          child: Text(calls(seconds == null ? '--' : _formatDashboardCallDuration(seconds)),
            style: const TextStyle(fontSize: 15, color: Color(0xFF0F172A), fontWeight: FontWeight.w900)))),
      ]),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF2196F3), Color(0xFF337DFF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        pair(tile('Month Bills', sales('MB - $myTotalBills')),
          tile('Month Volume', sales('MV - ${formatCompactAmount(myTotalAmount)}'))),
        const SizedBox(height: 5),
        pair(tile('Today Bills', sales('TB - $myTodaysBills')),
          tile('Today Volume', sales('TV - ${formatCompactAmount(myTodaysTotalAmount)}'))),
        const SizedBox(height: 5),
        durationRow('Today CD', _todayDashboardCallSeconds),
        const SizedBox(height: 5),
        durationRow('Month CD', _monthDashboardCallSeconds),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.96), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Expanded(child: Text('New leads', style: TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.w800))),
            Text(calls('$monthNewLeads'), style: const TextStyle(fontSize: 18, color: Color(0xFF0F172A), fontWeight: FontWeight.w900)),
          ]),
        ),
        const SizedBox(height: 5),
        pair(
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MySalesPointRankingPage(),
              ),
            ),
            child: tile('Rank', _isMySalesPointsLoading ? '...' : (_mySalesRank == null ? '--' : '#$_mySalesRank'), emphasis: true),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MySalesPointRankingPage(),
              ),
            ),
            child: tile('Points', _isMySalesPointsLoading ? '...' : (_mySalesPoints == null ? '--' : _mySalesPoints!.toStringAsFixed(2)), emphasis: true),
          ),
        ),
      ]),
    );
  }

  Future<void> _fetchMyDashboardSalesPoints() async {
    final staffId = _dashboardStaffId;
    if (!mounted || staffId == null) return;
    final requestId = ++_dashboardRankingRequest;
    setState(() => _isMySalesPointsLoading = true);
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) throw StateError('Missing session');
      final now = DateTime.now();
      final base = api.toString().replaceFirst(RegExp(r'/+$'), '');
      final uri = Uri.parse('$base/api/sales/point/ranking/').replace(queryParameters: {
        'start_date': DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1)),
        'end_date': DateFormat('yyyy-MM-dd').format(now),
        'staff_id': '$staffId',
      });
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $token', 'Accept': 'application/json',
      }).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw StateError('Ranking request failed');
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map || decoded['status'] != 'success' || decoded['data'] is! List) {
        throw const FormatException('Unexpected ranking response');
      }
      int? rank;
      double points = 0;
      for (final record in decoded['data'] as List) {
        if (record is! Map || int.tryParse('${record['staff_id']}') != staffId) continue;
        rank ??= int.tryParse('${record['rank']}');
        points += double.tryParse('${record['total_points']}') ?? 0;
      }
      if (!mounted || requestId != _dashboardRankingRequest) return;
      setState(() { _mySalesRank = rank; _mySalesPoints = points; });
    } catch (error) {
      if (!mounted || requestId != _dashboardRankingRequest) return;
      setState(() { _mySalesRank = null; _mySalesPoints = null; });
      debugPrint('Dashboard sales ranking unavailable: $error');
    } finally {
      if (mounted && requestId == _dashboardRankingRequest) {
        setState(() => _isMySalesPointsLoading = false);
      }
    }
  }

  String _formatDashboardCallDuration(int seconds) {
    final minutes = seconds ~/ 60;
    return '${minutes ~/ 60}H ${minutes % 60} min';
  }

  int? _dashboardDurationSeconds(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.isFinite && value >= 0 ? value.round() : null;
    final text = value.toString().trim();
    final numeric = double.tryParse(text);
    if (numeric != null && numeric.isFinite && numeric >= 0) return numeric.round();
    final clock = RegExp(r'^(?:(\d+)\s+days?,?\s*)?(\d+):(\d{1,2})(?::(\d{1,2}(?:\.\d+)?))?$').firstMatch(text);
    if (clock != null) {
      final days = int.tryParse(clock.group(1) ?? '') ?? 0;
      return days * 86400 + int.parse(clock.group(2)!) * 3600 +
          int.parse(clock.group(3)!) * 60 + (double.tryParse(clock.group(4) ?? '') ?? 0).round();
    }
    final parts = RegExp(r'(\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)', caseSensitive: false).allMatches(text);
    double total = 0;
    bool found = false;
    for (final part in parts) {
      found = true;
      final unit = part.group(2)!.toLowerCase();
      total += double.parse(part.group(1)!) * (unit.startsWith('h') ? 3600 : unit.startsWith('m') ? 60 : 1);
    }
    return found ? total.round() : null;
  }

  Future<int?> _sumDashboardReportDurations(
    Map decoded,
    Uri firstUri,
    String token,
  ) async {
    dynamic current = decoded;
    Uri currentUri = firstUri;
    final visited = <String>{firstUri.toString()};
    int total = 0;
    while (true) {
      final results = current is Map ? current['results'] : null;
      final rows = results is Map ? results['data'] : null;
      if (rows is! List) return null;
      for (final row in rows) {
        if (row is! Map) return null;
        final seconds = _dashboardDurationSeconds(row['call_duration'] ?? row['duration']);
        if (seconds == null) return null;
        total += seconds;
      }
      final next = current is Map ? current['next']?.toString() : null;
      if (next == null || next.isEmpty) return total;
      if (rows.isEmpty) return null;
      final resolved = currentUri.resolve(next);
      if (resolved.origin != firstUri.origin || !visited.add(resolved.toString())) return null;
      if (!mounted) return null;
      currentUri = resolved;
      final response = await http.get(currentUri, headers: {
        'Authorization': 'Bearer $token', 'Accept': 'application/json',
      }).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;
      current = jsonDecode(utf8.decode(response.bodyBytes));
    }
  }

  int? _dashboardSummaryDuration(Map<String, dynamic> summary) {
    for (final key in ['total_call_duration_seconds', 'total_duration_seconds', 'call_duration_seconds', 'total_call_duration', 'total_duration', 'call_duration']) {
      final seconds = _dashboardDurationSeconds(summary[key]);
      if (seconds != null) return seconds;
    }
    // Never infer elapsed time from an average percentage.
    return null;
  }

  // ============================================================
  // PROFILE
  // ============================================================

  Future<void> getProfile() async {
    try {
      final token = await getTokenFromPrefs();

      final response = await http.get(
        Uri.parse(
          '$api/api/profile/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        final data = parsed['data'];
        if (!mounted) return;
        if (data is! Map) {
          setState(() => _isMySalesPointsLoading = false);
          return;
        }
        _dashboardStaffId = int.tryParse('${data['id']}');
        if (_dashboardStaffId == null) {
          setState(() => _isMySalesPointsLoading = false);
        }

        setState(() {
          isManager = data['is_manager'] ?? false;

          profileImage = data['image']?.toString() ?? '';
        });

        _fetchMyDashboardSalesPoints();

        debugPrint(
          "IS MANAGER : $isManager",
        );

        debugPrint(
          "PROFILE IMAGE : $profileImage",
        );
      }
      if (response.statusCode != 200 && mounted) {
        setState(() => _isMySalesPointsLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isMySalesPointsLoading = false);
      debugPrint(
        "PROFILE ERROR : $e",
      );
    }
  }

  String getProfileImageUrl() {
    if (profileImage.trim().isEmpty) {
      return '';
    }

    if (profileImage.startsWith('http')) {
      return profileImage;
    }

    return '$api$profileImage';
  }

  // ============================================================
  // MAIL COUNT
  // ============================================================

  Future<void> fetchInboxMailCount() async {
    if (isFetchingInboxMailCount) {
      return;
    }

    isFetchingInboxMailCount = true;

    try {
      final String? token = await getTokenFromPrefs();

      if (token == null || token.trim().isEmpty) {
        return;
      }

      final Uri uri = Uri.parse(
        '$api/api/internal/mails/',
      ).replace(
        queryParameters: {
          'type': 'inbox',
          'read_status': 'unread',
          'page': '1',
        },
      );

      final http.Response response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        debugPrint(
          'MAIL COUNT REQUEST FAILED: '
          '${response.statusCode} ${response.body}',
        );

        return;
      }

      final dynamic decoded = jsonDecode(
        response.body,
      );

      int newUnreadCount = 0;

      if (decoded is Map<String, dynamic>) {
        final dynamic results = decoded['results'];

        final dynamic data = decoded['data'];

        final dynamic rawUnreadCount =
            decoded['unread_count'] ??
                (results is Map
                    ? results['unread_count']
                    : null) ??
                (data is Map
                    ? data['unread_count']
                    : null);

        final dynamic rawFilteredCount =
            decoded['count'] ??
                (results is Map ? results['count'] : null) ??
                (data is Map ? data['count'] : null);

        if (rawUnreadCount != null) {
          newUnreadCount =
              rawUnreadCount is int
                  ? rawUnreadCount
                  : int.tryParse(
                        rawUnreadCount.toString(),
                      ) ??
                      0;
        } else if (rawFilteredCount != null) {
          newUnreadCount =
              rawFilteredCount is int
                  ? rawFilteredCount
                  : int.tryParse(
                        rawFilteredCount.toString(),
                      ) ??
                      0;
        } else {
          dynamic mailList;

          if (results is Map && results['data'] is List) {
            mailList = results['data'];
          } else if (data is Map && data['data'] is List) {
            mailList = data['data'];
          } else if (results is List) {
            mailList = results;
          } else if (data is List) {
            mailList = data;
          }

          if (mailList is List) {
            newUnreadCount = mailList.where(
              (dynamic mail) {
                if (mail is! Map) {
                  return false;
                }

                if (mail.containsKey(
                  'is_read',
                )) {
                  return mail['is_read'] != true;
                }

                if (mail.containsKey(
                  'read',
                )) {
                  return mail['read'] != true;
                }

                final dynamic readAt = mail['read_at'];

                return readAt == null ||
                    readAt.toString().trim().isEmpty;
              },
            ).length;
          }
        }
      }

      if (!mounted) return;

      if (inboxMailCount != newUnreadCount) {
        setState(() {
          inboxMailCount = newUnreadCount;
        });
      }
    } catch (error, stackTrace) {
      debugPrint(
        'MAIL COUNT ERROR: $error',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );
    } finally {
      isFetchingInboxMailCount = false;
    }
  }

  int toprint = 0;

  int packed = 0;

  Future<String?> getdepFromPrefs() async {
    SharedPreferences prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'department',
    );
  }

  // ============================================================
  // APP UPDATE
  // ============================================================

  bool _isUpdateAvailable(
    String currentVersion,
    String storeVersion,
  ) {
    List<int> currentParts =
        currentVersion
            .split('.')
            .map(
              (e) => int.tryParse(e) ?? 0,
            )
            .toList();

    List<int> storeParts =
        storeVersion
            .split('.')
            .map(
              (e) => int.tryParse(e) ?? 0,
            )
            .toList();

    int maxLength =
        currentParts.length > storeParts.length
            ? currentParts.length
            : storeParts.length;

    while (currentParts.length < maxLength) {
      currentParts.add(0);
    }

    while (storeParts.length < maxLength) {
      storeParts.add(0);
    }

    for (int i = 0; i < maxLength; i++) {
      if (storeParts[i] > currentParts[i]) {
        return true;
      } else if (storeParts[i] < currentParts[i]) {
        return false;
      }
    }

    return false;
  }

  Future<bool> checkAppUpdate(
    BuildContext context,
  ) async {
    final packageInfo = await PackageInfo.fromPlatform();

    final currentVersion = packageInfo.version;

    try {
      String? storeVersion;

      Uri? storeUrl;

      if (Platform.isAndroid) {
        final response = await http.get(
          Uri.parse(
            'https://play.google.com/store/apps/details?id=com.bepositive.beposoft&hl=en',
          ),
        );

        if (response.statusCode == 200) {
          final content = response.body;

          final versionRegex = RegExp(
            r'\[\[\["([0-9.]+)"\]\]',
          );

          final match = versionRegex.firstMatch(
            content,
          );

          if (match != null) {
            storeVersion = match.group(
              1,
            );

            storeUrl = Uri.parse(
              'https://play.google.com/store/apps/details?id=com.bepositive.beposoft',
            );
          }
        }
      } else if (Platform.isIOS) {
        final response = await http.get(
          Uri.parse(
            'https://itunes.apple.com/lookup?id=6748010646&country=in',
          ),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(
            response.body,
          );

          if (data['resultCount'] != null &&
              data['resultCount'] > 0 &&
              data['results'] != null &&
              data['results'] is List &&
              data['results'].isNotEmpty) {
            final appData = data['results'][0];

            storeVersion = appData['version']?.toString();

            storeUrl = Uri.parse(
              'https://apps.apple.com/in/app/beposoft/id6748010646',
            );
          }
        }
      }

      if (storeVersion != null &&
          _isUpdateAvailable(
            currentVersion,
            storeVersion,
          )) {
        final result = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                16,
              ),
            ),
            titlePadding: const EdgeInsets.only(
              top: 20,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 10,
            ),
            title: Column(
              children: [
                Icon(
                  Icons.system_update,
                  size: 48,
                  color: Colors.green,
                ),
                const SizedBox(
                  height: 10,
                ),
                const Text(
                  'Update Available',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: Text(
              'A new version ($storeVersion) is available.\n\n'
              'You are using $currentVersion.\n\n'
              'Please update the app to continue enjoying '
              'the latest features and improvements.',
              style: const TextStyle(
                fontSize: 16,
              ),
            ),
            actionsAlignment:
                MainAxisAlignment.spaceEvenly,
            actions: [
              ElevatedButton.icon(
                icon: const Icon(
                  Icons.open_in_new,
                  size: 18,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      8,
                    ),
                  ),
                ),
                label: const Text(
                  "Update Now",
                ),
                onPressed: () async {
                  if (storeUrl != null &&
                      await canLaunchUrl(
                        storeUrl,
                      )) {
                    await launchUrl(
                      storeUrl,
                      mode:
                          LaunchMode.externalApplication,
                    );
                  }

                  Navigator.of(
                    context,
                  ).pop(false);
                },
              ),
              TextButton(
                child: const Text(
                  "Maybe Later",
                ),
                onPressed: () =>
                    Navigator.of(context).pop(
                  true,
                ),
              ),
            ],
          ),
        );

        return result == true;
      }
    } catch (e) {}

    return true;
  }

  // ============================================================
  // CUSTOMERS
  // ============================================================

  Future<void> getcustomer() async {
    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse(
          '$api/api/staff/customers/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        var productsData = parsed['data'];

        List<Map<String, dynamic>> managerlist = [];

        for (var productData in productsData) {
          managerlist.add({
            'id': productData['id'],
            'name': productData['name'],
            'created_at': productData['created_at'],
          });
        }

        setState(() {
          customer = managerlist;

          filteredProducts = List.from(
            customer,
          );
        });
      }
    } catch (error) {}
  }

  // ============================================================
  // ORDERS
  // ============================================================

  Future<void> fetchOrderData() async {
    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse(
          '$api/api/orders/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        var productsData = parsed;

        List<Map<String, dynamic>> orderList = [];

        for (var productData in productsData) {
          String rawOrderDate =
              productData['order_date'];

          String formattedOrderDate =
              rawOrderDate;

          try {
            DateTime parsedOrderDate =
                DateFormat(
              'yyyy-MM-dd',
            ).parse(
              rawOrderDate,
            );

            formattedOrderDate =
                DateFormat(
              'yyyy-MM-dd',
            ).format(
              parsedOrderDate,
            );
          } catch (e) {}

          orderList.add({
            'id': productData['id'],
            'invoice': productData['invoice'],
            'manage_staff': productData['manage_staff'],
            'customer': {
              'name': productData['customer']['name'],
              'phone': productData['customer']['phone'],
              'email': productData['customer']['email'],
              'address': productData['customer']['address'],
            },
            'billing_address': {
              'name':
                  productData['billing_address']['name'],
              'email':
                  productData['billing_address']['email'],
              'zipcode':
                  productData['billing_address']['zipcode'],
              'address':
                  productData['billing_address']['address'],
              'phone':
                  productData['billing_address']['phone'],
              'city':
                  productData['billing_address']['city'],
              'state':
                  productData['billing_address']['state'],
            },
            'bank': {
              'name': productData['bank']['name'],
              'account_number':
                  productData['bank']['account_number'],
              'ifsc_code':
                  productData['bank']['ifsc_code'],
              'branch':
                  productData['bank']['branch'],
            },
            'items': productData['items'] != null
                ? productData['items'].map(
                    (item) {
                      return {
                        'id': item['id'],
                        'name': item['name'],
                        'quantity': item['quantity'],
                        'price': item['price'],
                        'tax': item['tax'],
                        'discount': item['discount'],
                        'images': item['images'],
                      };
                    },
                  ).toList()
                : [],
            'status': productData['status'],
            'total_amount': productData['total_amount'],
            'order_date': formattedOrderDate,
          });

          if (productData['status'] == 'To Print') {
            toprint++;
          } else if (productData['status'] == 'Packed') {
            packed++;
          }
        }

        setState(() {
          orders = orderList;

          filteredOrders = orderList;
        });
      }
    } catch (error) {}
  }

  // ============================================================
  // SALES REPORT
  // ============================================================

  Future<void> getSalesReport() async {
    setState(() {});

    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse(
          '$api/api/salesreport',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        var salesData = parsed['Sales report'];

        List<Map<String, dynamic>>
            salesReportDataList = [];

        for (var reportData in salesData) {
          salesReportDataList.add({
            'date': reportData['date'],
            'total_bills_in_date':
                reportData['total_bills_in_date'],
            'amount': reportData['amount'],
            'approved': {
              'bills':
                  reportData['approved']['bills'],
              'amount':
                  reportData['approved']['amount'],
            },
            'rejected': {
              'bills':
                  reportData['rejected']['bills'],
              'amount':
                  reportData['rejected']['amount'],
            },
          });
        }

        setState(() {
          salesReportList =
              salesReportDataList;
        });
      }
    } catch (error) {
    } finally {
      setState(() {});
    }
  }

  String getTodaysBills() {
    String currentDate = DateFormat(
      'yyyy-MM-dd',
    ).format(
      DateTime.now(),
    );

    var todaysReport =
        salesReportList.firstWhere(
      (report) =>
          report['date'] == currentDate,
      orElse: () => {},
    );

    if (todaysReport['total_bills_in_date'] !=
        null) {
      return todaysReport[
              'total_bills_in_date']
          .toString();
    } else {
      return '0';
    }
  }

  // ============================================================
  // PROFORMA
  // ============================================================

  Future<void> fetchproformaData() async {
    try {
      final token = await getTokenFromPrefs();

      final response = await http.get(
        Uri.parse(
          '$api/api/perfoma/invoices/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        final data = parsed['data'] as List;

        List<Map<String, dynamic>>
            performaInvoiceList = [];

        for (var productData in data) {
          performaInvoiceList.add({
            'id': productData['id'],
            'invoice': productData['invoice'],
            'manage_staff':
                productData['manage_staff'],
            'customer_name':
                productData['customer']['name'],
            'status': productData['status'],
            'total_amount':
                productData['total_amount'],
            'order_date':
                productData['order_date'],
            'created_at':
                productData['customer']['created_at'],
          });
        }

        setState(() {
          proforma = performaInvoiceList;
        });

        int proformalistcount =
            proforma.length;
      }
    } catch (error) {}
  }

  // ============================================================
  // TOKEN
  // ============================================================

  Future<String?> getTokenFromPrefs() async {
    SharedPreferences prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'token',
    );
  }

  // ============================================================
  // GRV
  // ============================================================

  Future<void> getGrvList() async {
    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse(
          '$api/api/grvget/',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(
          response.body,
        );

        var productsData = parsed['data'];

        List<Map<String, dynamic>> grvDataList =
            [];

        for (var productData in productsData) {
          grvDataList.add({
            'id': productData['id'],
            'product': productData['product'],
            'returnreason':
                productData['returnreason'],
            'invoice': productData['invoice'],
            'customer': productData['customer'],
            'staff': productData['staff'],
            'remark': productData['remark'],
            'status':
                productData['status'] ??
                    statusOptions[0],
            'order_date':
                productData['order_date'],
          });
        }

        setState(() {
          grvlist = grvDataList;
        });

        int grvListCount = grvlist.length;
      }
    } catch (error) {}
  }

  // ============================================================
  // USERNAME
  // ============================================================

  Future<String?> getusernameFromPrefs() async {
    SharedPreferences prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'username',
    );
  }

  Future<void> _getUsername() async {
    final name =
        await getusernameFromPrefs();

    setState(() {
      username = name ?? 'Guest';
    });
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  void logout(
    BuildContext context,
  ) async {
    SharedPreferences prefs =
        await SharedPreferences.getInstance();

    await Future.delayed(
      const Duration(
        milliseconds: 100,
      ),
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => login(),
      ),
    );
  }

  drower d = drower();

  // ============================================================
  // DROPDOWN TILE
  // ============================================================

  Widget _buildDropdownTile(
    BuildContext context,
    String title,
    List<String> options,
  ) {
    return ExpansionTile(
      backgroundColor: Colors.white,
      collapsedBackgroundColor: Colors.white,
      iconColor: Colors.black,
      collapsedIconColor: Colors.black,
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.black,
        ),
      ),
      children: options.map(
        (option) {
          return ListTile(
            tileColor: Colors.white,
            title: Text(
              option,
              style: const TextStyle(
                color: Colors.black,
              ),
            ),
            onTap: () {
              Navigator.pop(context);

              d.navigateToSelectedPage2(
                context,
                option,
              );
            },
          );
        },
      ).toList(),
    );
  }

  // ============================================================
  // BDO DASHBOARD GRID MENU
  // ============================================================

  List<Map<String, dynamic>>
      _getBdoFrontMenuItems() {
    return [
      {
        'title': 'Attendance',
        'icon': Icons.person_outline_rounded,
        'groupType': 'myAttendanceCalendar',
        'keywords': 'my attendance calendar present absent current month',
      },
      {
        'title': 'My Salary',
        'icon': Icons.account_balance_wallet_outlined,
        'groupType': 'myMonthlySalary',
        'keywords': 'salary monthly payroll final deductions leave full day half day paid leave',
      },
      {
        // 'title': 'DSR (Daily Sales Report)',
        // 'icon': Icons.bar_chart_rounded,
        // 'groupType': 'dsrSummary',
        // 'keywords':
        //     'dsr daily sales report today bills total bills today volume total volume',
        'title': 'ADD DSR',
        'icon': Icons.analytics_outlined,
        'groupType': 'dsr',
        'keywords':
            'add dsr bdo add dsr view dsr list '
                'call duration add district',
      },
      {
        'title': 'CD Call Duration',
        'icon': Icons.call_outlined,
        'groupType': 'callDurationSummary',
        'keywords':
            'cd call duration active call productive call '
                'average call duration today month monthly '
                'new leads',
      },
      {
        'title': 'Customers',
        'icon':
            Icons.people_alt_outlined,
        'groupType': 'customers',
        'keywords':
            'customers add new customers view customers',
      },
      {
        'title': 'Proforma Invoice',
        'icon':
            Icons.description_outlined,
        'groupType': 'proforma',
        'keywords':
            'proforma invoice create proforma invoice view proforma invoice view order list orders',
      },
      {
  'title': 'My GRV',
  'icon': Icons.assignment_return_outlined,
  'keywords':
      'my grv goods return voucher return products exchange',
},
      // {
      //   'title': 'Orders',
      //   'icon':
      //       Icons.receipt_long_outlined,
      //   'groupType': 'orders',
      //   'keywords':
      //       'orders view order list',
      // },
      // {
      //   'title': 'Local Purchase Order',
      //   'icon':
      //       Icons.shopping_cart_checkout_rounded,
      //   'keywords':
      //       'local purchase order lpo',
      // },
      // {
      //   'title': 'Create DSR',
      //   'icon':
      //       Icons.analytics_outlined,
      //   'groupType': 'dsr',
      //   'keywords':
      //       'create dsr bdo add dsr view dsr list '
      //           'call duration add district',
      // },
    ];

    
  }

  List<Map<String, dynamic>> _getBdoGroupItems(
    String groupType,
  ) {
    switch (groupType) {
      case 'customers':
        return [
          {
            'title': 'Add New Customers',
            'icon':
                Icons.person_add_alt_1_outlined,
          },
          {
            'title': 'View Customers',
            'icon':
                Icons.people_outline_rounded,
          },
        ];

      case 'proforma':
        return [
          {
            'title':
                'Create Proforma Invoice',
            'icon':
                Icons.note_add_outlined,
          },
          {
            'title':
                'View Proforma Invoice',
            'icon':
                Icons.description_outlined,
          },
          {
            'title': 'View Order List',
            'icon':
                Icons.list_alt_rounded,
          },
        ];

      case 'orders':
        return [
          {
            'title': 'View Order List',
            'icon':
                Icons.list_alt_rounded,
          },
        ];

      case 'dsr':
        return [
          {
            'title': 'BDO ADD DSR',
            'icon':
                Icons.add_chart_rounded,
          },
          {
            'title': 'VIEW DSR LIST',
            'icon':
                Icons.view_list_rounded,
          },
          {
            'title':
                'BDO ADD CALL DURATION',
            'icon':
                Icons.add_ic_call_outlined,
          },
          {
            'title':
                'VIEW CALL DURATION LIST',
            'icon':
                Icons.call_outlined,
          },
          {
            'title': 'Add District',
            'icon':
                Icons.location_city_outlined,
          },
        ];

      default:
        return [];
    }
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _navigateFromFrontCard(
    String item,
  ) async {
    switch (item) {
      case 'Dashboard':
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                bdo_dashbord(),
          ),
        );

        return;
        case 'My GRV':

  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => const MyGrvPage(),
    ),
  );

  return;

      case 'Add Attendance':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                StaffSelfAttendanceScreen(),
          ),
        );

        return;

      case 'Send Mail':
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const StaffMailPage(),
          ),
        );

        if (!mounted) return;

        await fetchInboxMailCount();

        return;

      case 'Local Purchase Order':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                LocalPurchaseOrderScreen(),
          ),
        );

        return;

      case 'Add District':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                AddDistricts(),
          ),
        );

        return;

      case 'Employee Leave Form':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                EmployeeLeaveFormPage(),
          ),
        );

        return;

      case 'Logout':
        await logoutUser(
          context,
        );

        return;

      default:
        d.navigateToSelectedPage2(
          context,
          item,
        );

        return;
    }
  }

  // ============================================================
  // CD CALL DURATION CARD
  // ============================================================

 // ============================================================
// CD CALL DURATION CARD
//
// FULL WIDTH ROWS
// INTERNAL SCROLL TO AVOID OVERFLOW
// NO API / DASHBOARD GRID CHANGES
// ============================================================

Widget _buildCallDurationSummaryCard({
  required bool isVerySmallPhone,
}) {
  final String todayAverage =
      isCallDurationSummaryLoading
          ? '...'
          : formatCallDurationPercentage(
              todayAverageCallDurationPercent,
            );

  final String monthAverage =
      isCallDurationSummaryLoading
          ? '...'
          : formatCallDurationPercentage(
              monthAverageCallDurationPercent,
            );

  // ==========================================================
  // FULL WIDTH METRIC BAR
  // ==========================================================

  Widget buildMetricRow({
    required String label,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isVerySmallPhone ? 7 : 9,
        vertical: isVerySmallPhone ? 6 : 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          9,
        ),
        border: Border.all(
          color: Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize:
                    isVerySmallPhone ? 8.5 : 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(
            width: 8,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize:
                    isVerySmallPhone ? 12 : 13,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // CARD
  // ==========================================================

  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(
        20,
      ),
      gradient: const LinearGradient(
        colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0F172A).withOpacity(0.08),
          blurRadius: 12,
          spreadRadius: 1,
          offset: const Offset(
            0,
            6,
          ),
        ),
      ],
    ),
    child: Padding(
      padding: EdgeInsets.all(
        isVerySmallPhone ? 8 : 9,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          // ==================================================
          // TITLE
          // ==================================================

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'CD Call Duration',
                  maxLines: 2,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize:
                        isVerySmallPhone
                            ? 10.5
                            : 12,
                    height: 1.15,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                width: 6,
              ),
              Container(
                width:
                    isVerySmallPhone ? 30 : 32,
                height:
                    isVerySmallPhone ? 30 : 32,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                  border: Border.all(
                    color:
                        Colors.white.withOpacity(0.22),
                  ),
                ),
                child: Icon(
                  Icons.call_outlined,
                  color: Colors.white,
                  size:
                      isVerySmallPhone ? 17 : 18,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 6,
          ),

          // ==================================================
          // SCROLLABLE METRIC AREA
          // ==================================================

        Expanded(
  child: ClipRRect(
    borderRadius: BorderRadius.circular(
      10,
    ),
    child: SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          buildMetricRow(
            label: 'D.Active Calls',
            value: isCallDurationSummaryLoading
                ? '...'
                : todayActiveCallCount.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'M.Active Calls',
            value: isCallDurationSummaryLoading
                ? '...'
                : monthActiveCallCount.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'D.Productive Calls',
            value: isCallDurationSummaryLoading
                ? '...'
                : todayProductiveCallCount.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'M.Productive Calls',
            value: isCallDurationSummaryLoading
                ? '...'
                : monthProductiveCallCount.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'T.New Leads',
            value: isCallDurationSummaryLoading
                ? '...'
                : todayNewLeads.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'M.New Leads',
            value: isCallDurationSummaryLoading
                ? '...'
                : monthNewLeads.toString(),
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'T.Avg CD',
            value: todayAverage,
          ),

          const SizedBox(height: 5),

          buildMetricRow(
            label: 'M.Avg CD',
            value: monthAverage,
          ),
        ],
      ),
    ),
  ),
),
        ],
      ),
    ),
  );
}
  // ============================================================
  // DSR SUMMARY CARD
  // ============================================================

  Widget _buildDsrSummaryCard({
    required bool isVerySmallPhone,
  }) {
    Widget buildMetricRow({
      required String label,
      required String value,
    }) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal:
              isVerySmallPhone ? 8 : 10,
          vertical:
              isVerySmallPhone ? 6 : 7,
        ),
        decoration: BoxDecoration(
          color:
              Colors.white,
          borderRadius:
              BorderRadius.circular(
            10,
          ),
          border: Border.all(
            color:
                const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      const Color(0xFF0F172A),
                  fontSize:
                      isVerySmallPhone
                          ? 9
                          : 10,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment:
                    Alignment.centerRight,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize:
                        isVerySmallPhone
                            ? 13
                            : 15,
                    fontWeight:
                        FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        gradient: const LinearGradient(
        colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
        boxShadow: [
          BoxShadow(
            color:
                const Color(0xFF0F172A).withOpacity(0.08),
            blurRadius: 12,
            spreadRadius: 1,
            offset:
                const Offset(
              0,
              6,
            ),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(
          isVerySmallPhone ? 9 : 10,
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'DSR (Daily Sales Report)',
                    maxLines: 2,
                    overflow:
                        TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          isVerySmallPhone
                              ? 10.5
                              : 12,
                      height: 1.15,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 6,
                ),
                Container(
                  width:
                      isVerySmallPhone
                          ? 30
                          : 32,
                  height:
                      isVerySmallPhone
                          ? 30
                          : 32,
                  decoration:
                      BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius:
                        BorderRadius.circular(
                      10,
                    ),
                    border: Border.all(
                      color:
                          Colors.white.withOpacity(0.22),
                    ),
                  ),
                  child: Icon(
                    Icons.bar_chart_rounded,
                    color: Colors.white,
                    size:
                        isVerySmallPhone
                            ? 17
                            : 18,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 6,
            ),

            Expanded(
              child: Column(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  buildMetricRow(
                    label: 'Today Bills',
                    value:
                        isMyOrderSummaryLoading
                            ? '...'
                            : myTodaysBills
                                .toString(),
                  ),
                  buildMetricRow(
                    label: 'Total Bills',
                    value:
                        isMyOrderSummaryLoading
                            ? '...'
                            : myTotalBills
                                .toString(),
                  ),
                  buildMetricRow(
                    label: 'Today Volume',
                    value:
                        isMyOrderSummaryLoading
                            ? '...'
                            : formatCompactAmount(
                                myTodaysTotalAmount,
                              ),
                  ),
                  buildMetricRow(
                    label: 'Total Volume',
                    value:
                        isMyOrderSummaryLoading
                            ? '...'
                            : formatCompactAmount(
                                myTotalAmount,
                              ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyGrvSummaryCard({
    required bool isVerySmallPhone,
  }) {
    Widget buildMetricRow({
      required String label,
      required String value,
    }) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal:
              isVerySmallPhone ? 8 : 10,
          vertical:
              isVerySmallPhone ? 6 : 7,
        ),
        decoration: BoxDecoration(
          color:
              Colors.white,
          borderRadius:
              BorderRadius.circular(
            10,
          ),
          border: Border.all(
            color:
                const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      const Color(0xFF0F172A),
                  fontSize:
                      isVerySmallPhone
                          ? 9
                          : 10,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment:
                    Alignment.centerRight,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize:
                        isVerySmallPhone
                            ? 13
                            : 15,
                    fontWeight:
                        FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        gradient: const LinearGradient(
        colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
        boxShadow: [
          BoxShadow(
            color:
                const Color(0xFF0F172A).withOpacity(0.08),
            blurRadius: 12,
            spreadRadius: 1,
            offset:
                const Offset(
              0,
              6,
            ),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(
          isVerySmallPhone ? 9 : 10,
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'My GRV',
                    maxLines: 2,
                    overflow:
                        TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          isVerySmallPhone
                              ? 10.5
                              : 12,
                      height: 1.15,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 6,
                ),
                Container(
                  width:
                      isVerySmallPhone
                          ? 30
                          : 32,
                  height:
                      isVerySmallPhone
                          ? 30
                          : 32,
                  decoration:
                      BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius:
                        BorderRadius.circular(
                      10,
                    ),
                    border: Border.all(
                      color:
                          Colors.white.withOpacity(0.22),
                    ),
                  ),
                  child: Icon(
                    Icons.assignment_return_outlined,
                    color: Colors.white,
                    size:
                        isVerySmallPhone
                            ? 17
                            : 18,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 6,
            ),

            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  buildMetricRow(
                    label: 'Bill',
                    value: isMyGrvSummaryLoading ? '...' : hasMyGrvSummaryError
                        ? '--' : myGrvBills.toString(),
                  ),
                  const SizedBox(height: 5),
                  buildMetricRow(
                    label: 'Value',
                    value: isMyGrvSummaryLoading ? '...' : hasMyGrvSummaryError
                        ? '--' : formatCompactAmount(myGrvAmount),
                  ),
                  const SizedBox(height: 5),
                  buildMetricRow(
                    label: 'Act.Sales',
                    value: isMyGrvSummaryLoading ? '...' : hasMyGrvSummaryError
                        ? '--' : formatCompactAmount(myGrvOrderAmount - myGrvAmount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SIMPLE FRONT MENU CARD
  // ============================================================

  Widget _buildFrontMenuCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular(
              20,
            ),
            gradient: const LinearGradient(
        colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
            boxShadow: [
              BoxShadow(
                color:
                    const Color(0xFF0F172A).withOpacity(0.08),
                blurRadius: 12,
                spreadRadius: 1,
                offset:
                    const Offset(
                  0,
                  6,
                ),
              ),
            ],
          ),
          child: Padding(
            padding:
                const EdgeInsets.all(
              12,
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 3,
                        overflow:
                            TextOverflow.ellipsis,
                        style:
                            const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration:
                          BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius:
                            BorderRadius.circular(
                          11,
                        ),
                        border: Border.all(
                          color:
                              Colors.white.withOpacity(0.22),
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    Text(
                      'Open',
                      style: TextStyle(
                        color:
                            const Color(0xFF0F172A),
                        fontSize: 11.5,
                        fontWeight:
                            FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color:
                          const Color(0xFF0F172A),
                      size: 18,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // GROUPED MENU CARD
  // ============================================================

  Widget _buildGroupedMenuCard({
    required String title,
    required IconData icon,
    required List<Map<String, dynamic>> items,
    required bool isVerySmallPhone,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        gradient: const LinearGradient(
        colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
        boxShadow: [
          BoxShadow(
            color:
                const Color(0xFF0F172A).withOpacity(0.08),
            blurRadius: 12,
            spreadRadius: 1,
            offset:
                const Offset(
              0,
              6,
            ),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(
          isVerySmallPhone ? 10 : 12,
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow:
                        TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          isVerySmallPhone
                              ? 11.5
                              : 13,
                      height: 1.25,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 8,
                ),
                Container(
                  width:
                      isVerySmallPhone
                          ? 32
                          : 34,
                  height:
                      isVerySmallPhone
                          ? 32
                          : 34,
                  decoration:
                      BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius:
                        BorderRadius.circular(
                      11,
                    ),
                    border: Border.all(
                      color:
                          Colors.white.withOpacity(0.22),
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size:
                        isVerySmallPhone
                            ? 18
                            : 19,
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 7,
            ),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                physics:
                    const BouncingScrollPhysics(),
                itemCount: items.length,
                separatorBuilder:
                    (
                  BuildContext context,
                  int index,
                ) {
                  return const SizedBox(
                    height: 4,
                  );
                },
                itemBuilder:
                    (
                  BuildContext context,
                  int index,
                ) {
                  final Map<String, dynamic>
                      menuItem =
                      items[index];

                  final String itemTitle =
                      menuItem['title']
                              ?.toString() ??
                          '';

                  final IconData itemIcon =
                      menuItem['icon']
                          as IconData;

                  return Material(
                    color:
                        Colors.transparent,
                    child: InkWell(
                      borderRadius:
                          BorderRadius.circular(
                        9,
                      ),
                      onTap: () {
                        _navigateFromFrontCard(
                          itemTitle,
                        );
                      },
                      child: Container(
                        width:
                            double.infinity,
                        padding:
                            EdgeInsets.symmetric(
                          horizontal:
                              isVerySmallPhone
                                  ? 6
                                  : 7,
                          vertical:
                              isVerySmallPhone
                                  ? 5
                                  : 6,
                        ),
                        decoration:
                            BoxDecoration(
                          color:
                              Colors.white,
                          borderRadius:
                              BorderRadius.circular(
                            9,
                          ),
                          border:
                              Border.all(
                            color:
                                const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              itemIcon,
                              color:
                                  const Color(0xFF0F172A),
                              size:
                                  isVerySmallPhone
                                      ? 13
                                      : 14,
                            ),
                            const SizedBox(
                              width: 6,
                            ),
                            Expanded(
                              child: Text(
                                itemTitle,
                                maxLines: 1,
                                overflow:
                                    TextOverflow
                                        .ellipsis,
                                style:
                                    TextStyle(
                                  color:
                                      const Color(0xFF0F172A),
                                  fontSize:
                                      isVerySmallPhone
                                          ? 8.5
                                          : 9.5,
                                  fontWeight:
                                      FontWeight
                                          .w600,
                                ),
                              ),
                            ),
                            const SizedBox(
                              width: 3,
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color:
                                  const Color(0xFF0F172A),
                              size: 15,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // FRONT MENU SECTION
  // ============================================================

  Widget _buildFrontMenuSection() {
    final List<Map<String, dynamic>> items =
        _getBdoFrontMenuItems();

    return LayoutBuilder(
      builder: (
        BuildContext context,
        BoxConstraints constraints,
      ) {
        final bool isVerySmallPhone =
            constraints.maxWidth < 340;

        final double horizontalSpacing =
            isVerySmallPhone ? 8 : 12;

        final double verticalSpacing =
            isVerySmallPhone ? 8 : 12;

        final double cardHeight =
            isVerySmallPhone ? 195 : 210;

        return GridView.builder(
          shrinkWrap: true,
          physics:
              const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate:
              SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing:
                horizontalSpacing,
            mainAxisSpacing:
                verticalSpacing,
            mainAxisExtent:
                cardHeight,
          ),
          itemBuilder: (
            BuildContext context,
            int index,
          ) {
            final Map<String, dynamic> item =
                items[index];

            final String itemTitle =
                item['title']
                        ?.toString() ??
                    '';

            final IconData itemIcon =
                item['icon'] as IconData;

            final String? groupType =
                item['groupType']
                    ?.toString();

            if (itemTitle == 'My GRV') {
              return GestureDetector(
                onTap: () async {
                  await _navigateFromFrontCard(itemTitle);
                  if (mounted) await fetchMyGrvSummary();
                },
                child: _buildMyGrvSummaryCard(
                  isVerySmallPhone: isVerySmallPhone,
                ),
              );
            }

            if (groupType == 'myAttendanceCalendar') {
              return _buildMyAttendanceCalendarCard();
            }

            if (groupType == 'myMonthlySalary') {
              return const _DashboardSalaryCard();
            }

            if (groupType != null &&
                groupType.isNotEmpty) {
              if (groupType ==
                  'dsrSummary') {
                return _buildDsrSummaryCard(
                  isVerySmallPhone:
                      isVerySmallPhone,
                );
              }

              if (groupType ==
                  'callDurationSummary') {
                return _buildCallDurationSummaryCard(
                  isVerySmallPhone:
                      isVerySmallPhone,
                );
              }

              return _buildGroupedMenuCard(
                title: itemTitle,
                icon: itemIcon,
                items:
                    _getBdoGroupItems(
                  groupType,
                ),
                isVerySmallPhone:
                    isVerySmallPhone,
              );
            }

            return _buildFrontMenuCard(
              title: itemTitle,
              icon: itemIcon,
              onTap: () {
                _navigateFromFrontCard(
                  itemTitle,
                );
              },
            );
          },
        );
      },
    );
  }

  // ============================================================
  // DASHBOARD SEARCH RESULTS
  // ============================================================

  Widget _buildDashboardSearchResults() {
    final String query =
        dashboardSearchQuery
            .trim()
            .toLowerCase();

    final List<Map<String, dynamic>>
        matchedItems =
        _getBdoFrontMenuItems().where(
      (Map<String, dynamic> item) {
        final String title =
            item['title']
                    ?.toString()
                    .toLowerCase() ??
                '';

        final String keywords =
            item['keywords']
                    ?.toString()
                    .toLowerCase() ??
                '';

        return title.contains(
              query,
            ) ||
            keywords.contains(
              query,
            );
      },
    ).toList();

    if (matchedItems.isEmpty) {
      return Container(
        width: double.infinity,
        padding:
            const EdgeInsets.symmetric(
          vertical: 52,
          horizontal: 24,
        ),
        alignment: Alignment.center,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(
                  0xFFF2F2F7,
                ),
                borderRadius:
                    BorderRadius.circular(
                  20,
                ),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: Color(
                  0xFF8E8E93,
                ),
                size: 28,
              ),
            ),
            const SizedBox(
              height: 14,
            ),
            const Text(
              'No cards found',
              style: TextStyle(
                color: Color(
                  0xFF1C1C1E,
                ),
                fontSize: 16,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
            const SizedBox(
              height: 6,
            ),
            Text(
              'Try a different search',
              style: TextStyle(
                color:
                    Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (
        BuildContext context,
        BoxConstraints constraints,
      ) {
        final bool isVerySmallPhone =
            constraints.maxWidth < 340;

        final double horizontalSpacing =
            isVerySmallPhone ? 8 : 12;

        final double verticalSpacing =
            isVerySmallPhone ? 8 : 12;

        final double cardHeight =
            isVerySmallPhone ? 195 : 210;

        return GridView.builder(
          shrinkWrap: true,
          physics:
              const NeverScrollableScrollPhysics(),
          itemCount: matchedItems.length,
          gridDelegate:
              SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing:
                horizontalSpacing,
            mainAxisSpacing:
                verticalSpacing,
            mainAxisExtent:
                cardHeight,
          ),
          itemBuilder: (
            BuildContext context,
            int index,
          ) {
            final Map<String, dynamic> item =
                matchedItems[index];

            final String itemTitle =
                item['title']
                        ?.toString() ??
                    '';

            final IconData itemIcon =
                item['icon'] as IconData;

            final String? groupType =
                item['groupType']
                    ?.toString();

            if (itemTitle == 'My GRV') {
              return GestureDetector(
                onTap: () async {
                  await _navigateFromFrontCard(itemTitle);
                  if (mounted) await fetchMyGrvSummary();
                },
                child: _buildMyGrvSummaryCard(
                  isVerySmallPhone: isVerySmallPhone,
                ),
              );
            }

            if (groupType == 'myAttendanceCalendar') {
              return _buildMyAttendanceCalendarCard();
            }

            if (groupType == 'myMonthlySalary') {
              return const _DashboardSalaryCard();
            }

            if (groupType != null &&
                groupType.isNotEmpty) {
              if (groupType ==
                  'dsrSummary') {
                return _buildDsrSummaryCard(
                  isVerySmallPhone:
                      isVerySmallPhone,
                );
              }

              if (groupType ==
                  'callDurationSummary') {
                return _buildCallDurationSummaryCard(
                  isVerySmallPhone:
                      isVerySmallPhone,
                );
              }

              return _buildGroupedMenuCard(
                title: itemTitle,
                icon: itemIcon,
                items:
                    _getBdoGroupItems(
                  groupType,
                ),
                isVerySmallPhone:
                    isVerySmallPhone,
              );
            }

            return _buildFrontMenuCard(
              title: itemTitle,
              icon: itemIcon,
              onTap: () {
                _navigateFromFrontCard(
                  itemTitle,
                );
              },
            );
          },
        );
      },
    );
  }

  // ============================================================
  // BOTTOM SEARCH
  // ============================================================

  void _toggleBottomSearch() {
    final bool shouldOpen =
        !isBottomSearchOpen;

    setState(() {
      isBottomSearchOpen = shouldOpen;

      if (!shouldOpen) {
        dashboardSearchQuery = '';

        dashboardSearchController.clear();
      }
    });

    if (shouldOpen) {
      WidgetsBinding.instance
          .addPostFrameCallback(
        (_) {
          if (!mounted) return;

          dashboardSearchFocusNode
              .requestFocus();
        },
      );
    } else {
      dashboardSearchFocusNode
          .unfocus();
    }
  }

  void _closeBottomSearch() {
    if (!isBottomSearchOpen &&
        dashboardSearchController
            .text
            .isEmpty &&
        dashboardSearchQuery.isEmpty) {
      return;
    }

    dashboardSearchFocusNode.unfocus();

    setState(() {
      isBottomSearchOpen = false;

      dashboardSearchQuery = '';

      dashboardSearchController.clear();
    });
  }

  // ============================================================
  // BOTTOM MAIL
  // ============================================================

  Future<void> _openBottomMail() async {
    _closeBottomSearch();

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const StaffMailPage(),
      ),
    );

    if (!mounted) return;

    await fetchInboxMailCount();
  }

  // ============================================================
  // BOTTOM PROFILE
  // ============================================================

  void _openBottomProfile() {
    _closeBottomSearch();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EditProfileScreen(),
      ),
    );
  }

  // ============================================================
  // BOTTOM APPROVAL
  // ============================================================

  void _openBottomApproval() {
    _closeBottomSearch();

    d.navigateToSelectedPage2(
      context,
      'View Proforma Invoice',
    );
  }

  // ============================================================
  // MODERN BOTTOM NAVIGATION
  // ============================================================

  Widget _buildModernBottomNavigationBar() {
    return MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: Material(
        color: Colors.white,
        elevation: 14,
        shadowColor:
            Colors.black.withOpacity(
          0.10,
        ),
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              height: 68,
              padding:
                  const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 7,
              ),
              decoration:
                  const BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.only(
                  topLeft:
                      Radius.circular(
                    26,
                  ),
                  topRight:
                      Radius.circular(
                    26,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child:
                        _buildBottomNavigationItem(
                      icon:
                          Icons.person_outline_rounded,
                      label: 'Profile',
                      isSelected: false,
                      onTap:
                          _openBottomProfile,
                    ),
                  ),
                  Expanded(
                    child:
                        _buildBottomNavigationItem(
                      icon:
                          Icons.mail_outline_rounded,
                      label: 'Mail',
                      isSelected: false,
                      badgeCount:
                          inboxMailCount,
                      onTap: () {
                        _openBottomMail();
                      },
                    ),
                  ),
                  Expanded(
                    child:
                        _buildBottomNavigationItem(
                      icon:
                          Icons.search_rounded,
                      label: 'Search',
                      isSelected:
                          isBottomSearchOpen,
                      onTap:
                          _toggleBottomSearch,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration:
                  const Duration(
                milliseconds: 220,
              ),
              switchInCurve:
                  Curves.easeOutCubic,
              switchOutCurve:
                  Curves.easeInCubic,
              child:
                  isBottomSearchOpen
                      ? Padding(
                          key:
                              const ValueKey<String>(
                            'dashboard-search-open',
                          ),
                          padding:
                              const EdgeInsets.fromLTRB(
                            12,
                            9,
                            12,
                            4,
                          ),
                          child:
                              Container(
                            height: 48,
                            decoration:
                                BoxDecoration(
                              color:
                                  const Color(
                                0xFFF2F2F7,
                              ),
                              borderRadius:
                                  BorderRadius.circular(
                                16,
                              ),
                              border:
                                  Border.all(
                                color:
                                    const Color(
                                  0xFFE5E5EA,
                                ),
                              ),
                            ),
                            child:
                                TextField(
                              controller:
                                  dashboardSearchController,
                              focusNode:
                                  dashboardSearchFocusNode,
                              textInputAction:
                                  TextInputAction.search,
                              autocorrect:
                                  false,
                              enableSuggestions:
                                  false,
                              onChanged:
                                  (String value) {
                                setState(
                                  () {
                                    dashboardSearchQuery =
                                        value;
                                  },
                                );
                              },
                              decoration:
                                  InputDecoration(
                                hintText:
                                    'Search cards',
                                hintStyle:
                                    const TextStyle(
                                  color:
                                      Color(
                                    0xFF8E8E93,
                                  ),
                                  fontSize:
                                      15,
                                  fontWeight:
                                      FontWeight
                                          .w400,
                                ),
                                prefixIcon:
                                    const Icon(
                                  Icons.search_rounded,
                                  color:
                                      Color(
                                    0xFF8E8E93,
                                  ),
                                  size:
                                      22,
                                ),
                                suffixIcon:
                                    dashboardSearchQuery
                                            .isNotEmpty
                                        ? IconButton(
                                            tooltip:
                                                'Clear search',
                                            onPressed:
                                                () {
                                              dashboardSearchController.clear();

                                              setState(
                                                () {
                                                  dashboardSearchQuery =
                                                      '';
                                                },
                                              );

                                              dashboardSearchFocusNode.requestFocus();
                                            },
                                            icon:
                                                const Icon(
                                              Icons.cancel_rounded,
                                              color: Color(
                                                0xFF8E8E93,
                                              ),
                                              size:
                                                  20,
                                            ),
                                          )
                                        : null,
                                border:
                                    InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                  horizontal:
                                      14,
                                  vertical:
                                      13,
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(
                          key:
                              ValueKey<String>(
                            'dashboard-search-closed',
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationItem({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final Color foregroundColor =
        isSelected
            ? const Color(
                0xFF2C74FF,
              )
            : const Color(
                0xFF6B7280,
              );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration:
                        const Duration(
                      milliseconds:
                          180,
                    ),
                    width: 36,
                    height: 32,
                    decoration:
                        BoxDecoration(
                      color:
                          isSelected
                              ? const Color(
                                  0xFFEAF2FF,
                                )
                              : Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(
                        12,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color:
                          foregroundColor,
                      size: 23,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      right: -7,
                      top: -5,
                      child: Container(
                        constraints:
                            const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal:
                              5,
                          vertical:
                              2,
                        ),
                        decoration:
                            BoxDecoration(
                          color:
                              const Color(
                            0xFFFF3B30,
                          ),
                          borderRadius:
                              BorderRadius.circular(
                            20,
                          ),
                          border:
                              Border.all(
                            color:
                                Colors.white,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          badgeCount > 99
                              ? '99+'
                              : badgeCount
                                  .toString(),
                          textAlign:
                              TextAlign.center,
                          style:
                              const TextStyle(
                            color:
                                Colors.white,
                            fontSize: 9,
                            fontWeight:
                                FontWeight
                                    .w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(
                height: 2,
              ),
              Text(
                label,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      foregroundColor,
                  fontSize: 10.5,
                  fontWeight:
                      isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return MaterialApp(
      debugShowCheckedModeBanner:
          false,
      home: Scaffold(
        backgroundColor:
            Colors.grey[200],
        appBar: AppBar(
          elevation: 0,
          backgroundColor:
              Colors.white,
          actions: [
            Padding(
              padding:
                  const EdgeInsets.only(
                right: 12,
              ),
              child: IconButton(
                tooltip: 'Logout',
                icon: const Icon(
                  Icons.logout_rounded,
                  color: Colors.black,
                  size: 27,
                ),
                onPressed: () async {
                  await logoutUser(
                    context,
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            _buildModernBottomNavigationBar(),
        body: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.all(
              16.0,
            ),
            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (context) =>
                                    EditProfileScreen(),
                          ),
                        );
                      },
                      child:
                          CircleAvatar(
                        radius: 25,
                        backgroundColor:
                            const Color(
                          0xFFE5E7EB,
                        ),
                        backgroundImage:
                            getProfileImageUrl()
                                    .isNotEmpty
                                ? NetworkImage(
                                    getProfileImageUrl(),
                                  )
                                : const AssetImage(
                                    'lib/assets/female.jpeg',
                                  ) as ImageProvider,
                      ),
                    ),
                    const SizedBox(
                      width: 16,
                    ),
                    Expanded(
                      child: Text(
                        '$username',
                        maxLines: 1,
                        overflow:
                            TextOverflow
                                .ellipsis,
                        style:
                            const TextStyle(
                          fontSize: 15,
                          fontWeight:
                              FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 10,
                ),

                buildMyOrderSummaryCard(),

                const SizedBox(
                  height: 14,
                ),

                if (isBottomSearchOpen &&
                    dashboardSearchQuery
                        .trim()
                        .isNotEmpty)
                  _buildDashboardSearchResults()
                else
                  _buildFrontMenuSection(),

                const SizedBox(
                  height: 10,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // OLD GENERIC CARD
  // ============================================================

  Widget _buildCard(
    IconData icon,
    String title, [
    int count = 0,
  ]) {
    return Container(
      height: 120.0,
      margin:
          const EdgeInsets.symmetric(
        vertical: 8.0,
      ),
      child: Card(
        elevation: 4.0,
        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            12.0,
          ),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(
                  height: 20,
                ),
                ListTile(
                  leading: Icon(
                    icon,
                    size: 40,
                    color: Colors.blue,
                  ),
                  title: Text(
                    title,
                    style:
                        const TextStyle(
                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),
                  onTap: () {},
                ),
              ],
            ),
            if (count > 0)
              Positioned(
                top: 8.0,
                right: 8.0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 4.0,
                  ),
                  decoration:
                      BoxDecoration(
                    color: Colors.grey,
                    borderRadius:
                        BorderRadius.circular(
                      12.0,
                    ),
                  ),
                  child: Text(
                    '$count',
                    style:
                        const TextStyle(
                      color: Colors.white,
                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DashboardSalaryCard extends StatefulWidget {
  const _DashboardSalaryCard();

  @override
  State<_DashboardSalaryCard> createState() => _DashboardSalaryCardState();
}

class _DashboardSalaryCardState extends State<_DashboardSalaryCard>
    with WidgetsBindingObserver {
  final http.Client _client = http.Client();
  final NumberFormat _money = NumberFormat.currency(
    locale: 'en_IN', symbol: '₹', decimalDigits: 2,
  );
  final NumberFormat _days = NumberFormat('0.##', 'en_IN');
  Map<String, dynamic>? _salary;
  bool _loading = true;
  String? _error;
  int _request = 0;
  DateTime _period = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    _request++;
    WidgetsBinding.instance.removeObserver(this);
    _client.close();
    super.dispose();
  }

  String _value(String field, {bool money = false}) {
    final number = num.tryParse('${_salary?[field] ?? ''}');
    if (number == null || !number.isFinite) return '—';
    return money ? _money.format(number) : _days.format(number);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final request = ++_request;
    final now = DateTime.now();
    setState(() {
      _period = DateTime(now.year, now.month);
      _loading = true;
      _error = null;
      _salary = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || request != _request) return;
      final token = prefs.getString('token')?.trim() ?? '';
      if (token.isEmpty) throw Exception('Please log in again.');
      final base = api.toString().replaceFirst(RegExp(r'/+$'), '');
      final root = base.endsWith('/api') ? base : '$base/api';
      final response = await _client.get(
        Uri.parse('$root/staff/my/monthly/salary/').replace(queryParameters: {
          'month': '${now.month}', 'year': '${now.year}',
        }),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 30));
      if (!mounted || request != _request) return;
      if (response.statusCode == 401) throw Exception('Please log in again.');
      if (response.statusCode == 403) throw Exception('Salary access restricted.');
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || body is! Map ||
          body['status'] != 'success' || body['data'] is! List) {
        throw Exception('Unable to load salary.');
      }
      final rows = (body['data'] as List).whereType<Map>().where((row) =>
        int.tryParse('${row['month']}') == now.month &&
        int.tryParse('${row['year']}') == now.year).toList();
      if (rows.length > 1) throw Exception('Multiple records. Open salary details.');
      setState(() => _salary = rows.isEmpty ? null : Map<String, dynamic>.from(rows.first));
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _error = 'Unable to load salary. Tap Retry.');
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _openDetails() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => const MyMonthlySalaryPage(),
    ));
    if (mounted) await _load();
  }

  final Map<String, bool> dashboardCardExpanded = {};

  Widget _buildDashboardLineItem({
    required String title,
    required String value,
    IconData? icon,
    bool isGreen = false,
  }) {
    return Container(
      width: double.infinity,
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: isGreen ? Colors.green : Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isGreen
              ? Colors.white.withOpacity(0.35)
              : Colors.white.withOpacity(0.22),
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              color: Colors.white,
              size: 14,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.white.withOpacity(0.88),
                fontSize: 11,
                fontWeight: isGreen ? FontWeight.w800 : FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (value.isNotEmpty)
            Text(
              value,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: isGreen ? FontWeight.w900 : FontWeight.w800,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  Widget _buildSalaryDashboardCard({
    required String title,
    required String value,
    required List<dynamic> lines,
    required VoidCallback onTap,
    String valueLabel = "",
    Widget? bottom,
    bool enableSeeMore = false,
    double bottomTopSpacing = 8,
    double titleBottomSpacing = 8,
    bool greenValueTab = false,
  }) {
    final bool isExpanded = dashboardCardExpanded[title] ?? false;

    final bool canExpand = enableSeeMore && lines.length > 1;

    final List<dynamic> displayLines = canExpand
        ? isExpanded
            ? lines
            : lines.take(1).toList()
        : lines;

    Widget buildLine(dynamic line) {
      if (line is Widget) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(
              minHeight: 32,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: Colors.white.withOpacity(0.22),
              ),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: line,
            ),
          ),
        );
      }

      final String text = line?.toString() ?? '';
      final List<String> parts = text.split(':');

      final String titleText =
          parts.length > 1 ? parts.first.trim() : text.trim();

      final String valueText =
          parts.length > 1 ? parts.sublist(1).join(':').trim() : '';

      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: _buildDashboardLineItem(
          title: titleText,
          value: valueText,
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [
                Color(0xFF56AFFF),
                Color(0xFF2C74FF),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2C74FF).withOpacity(0.28),
                blurRadius: 12,
                spreadRadius: 1,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: titleBottomSpacing),
                const SizedBox(height: 5),
                if (value.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    height: 32,
                    padding: EdgeInsets.symmetric(
                      horizontal: greenValueTab ? 9 : 0,
                    ),
                    decoration: greenValueTab
                        ? BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.35),
                            ),
                          )
                        : null,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          valueLabel.isNotEmpty
                              ? "$valueLabel - $value"
                              : value,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
                Expanded(
                  child: SingleChildScrollView(
                    primary: false,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.only(
                      bottom: 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...displayLines.map(buildLine),
                        if (bottom != null) ...[
                          if (bottomTopSpacing > 0)
                            SizedBox(height: bottomTopSpacing),
                          bottom,
                        ],
                        if (canExpand)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  dashboardCardExpanded[title] = !isExpanded;
                                });
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                child: Text(
                                  isExpanded ? "See less" : "See more",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _salaryCard(String title, String value, List<String> lines, VoidCallback onTap) =>
      _buildSalaryDashboardCard(
        title: title, value: value, valueLabel: 'Final',
        greenValueTab: true, lines: lines, onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final title = 'My Salary • ${DateFormat('MMM yyyy').format(_period)}';
    if (_loading) {
      return _salaryCard(title, 'Loading…',
        ['Fetching current month salary'], () { _openDetails(); });
    }
   if (_error != null) {
  return _salaryCard(
    title,
    'Unavailable',
    ['Could not load salary', 'Tap to view salary details'],
    () {
      _openDetails();
    },
  );
}
    if (_salary == null) {
      return _salaryCard(title, 'Not available',
        ['No salary record this month', 'Tap to view previous months'],
        () { _openDetails(); });
    }
    return _salaryCard(
      title,
      _value('final_salary', money: true),
      [
        'Deducted: ${_value('total_deductions', money: true)}',
        'Full / Half days: ${_value('absent')} / ${_value('half_day')}',
        'Paid leave used: ${_value('paid_leave_used')}',
      ],
      () { _openDetails(); },
    );
  }
}
