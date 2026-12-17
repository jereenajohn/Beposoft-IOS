import 'package:beposoft/pages/ACCOUNTS/company_gst_report_page.dart';
import 'package:beposoft/pages/ACCOUNTS/international_purchase_page.dart';
import 'package:beposoft/pages/ACCOUNTS/my_monthly_salary_page.dart';
import 'package:beposoft/pages/ACCOUNTS/sales_point_ranking_page.dart';
import 'package:beposoft/pages/ADMIN/dgm_page.dart';
import 'package:beposoft/pages/ADMIN/family_date_summary_page.dart';
import 'package:beposoft/pages/ACCOUNTS/daily_goods_movement.dart';
import 'dart:convert';
import 'dart:io';
import 'package:beposoft/pages/ACCOUNTS/Vehiclemanagementpage.dart';
import 'package:beposoft/pages/ACCOUNTS/add_main_category.dart';
import 'package:beposoft/pages/ACCOUNTS/add_self_attendance.dart';
import 'package:beposoft/pages/ACCOUNTS/mailboxpage..dart';
import 'package:beposoft/pages/ACCOUNTS/product_list.dart';
import 'package:beposoft/pages/ADMIN/add_attendance.dart';
import 'package:beposoft/pages/ADMIN/add_staffwise_department.dart';
import 'package:beposoft/pages/ADMIN/add_team_staff.dart';
import 'package:beposoft/pages/ADMIN/all_local_purchases_screen.dart';
import 'package:beposoft/pages/ADMIN/localpurchaseorderscreen.dart';
import 'package:beposoft/pages/ADMIN/manager_leave_requestpage.dart';
import 'package:beposoft/pages/ADMIN/sales_person_point_system_page.dart';
import 'package:beposoft/pages/auth_status_checker.dart';

import 'package:beposoft/pages/ACCOUNTS/Bulk_Bepocart_Orders.dart';
import 'package:beposoft/pages/ACCOUNTS/Create_Purchase_Product_List.dart';
import 'package:beposoft/pages/ACCOUNTS/Today_shipped_orders.dart';
import 'package:beposoft/pages/ACCOUNTS/activity_log.dart';
import 'package:beposoft/pages/ACCOUNTS/add_EMI.dart';
import 'package:beposoft/pages/ACCOUNTS/add_bank_type.dart';
import 'package:beposoft/pages/ACCOUNTS/add_category.dart';
import 'package:beposoft/pages/ACCOUNTS/add_country_code.dart' show add_country;
import 'package:beposoft/pages/ACCOUNTS/add_currency.dart';
import 'package:beposoft/pages/ACCOUNTS/add_daily_sales_report.dart';
import 'package:beposoft/pages/ACCOUNTS/add_purpose_of_payment.dart';
import 'package:beposoft/pages/ACCOUNTS/add_services.dart';
import 'package:beposoft/pages/ACCOUNTS/add_supplier.dart';
import 'package:beposoft/pages/ACCOUNTS/add_warehouse.dart';
import 'package:beposoft/pages/ACCOUNTS/addrack.dart';
import 'package:beposoft/pages/ACCOUNTS/all_users_categorywise_sales_report.dart';
import 'package:beposoft/pages/ACCOUNTS/all_users_sales_report.dart';
import 'package:beposoft/pages/ACCOUNTS/assetmanagement.dart';
import 'package:beposoft/pages/ACCOUNTS/assetmanegment2.dart';
import 'package:beposoft/pages/ACCOUNTS/bulk_customer_upload.dart';
import 'package:beposoft/pages/ACCOUNTS/call_log.dart';
import 'package:beposoft/pages/ACCOUNTS/categorywise_sales_report.dart';
import 'package:beposoft/pages/ACCOUNTS/daily_bdo_sales_report.dart';
import 'package:beposoft/pages/ACCOUNTS/dailyproductcategorywisecyclingskating.dart';
// import 'package:beposoft/pages/ACCOUNTS/call_log.dart';
import 'package:beposoft/pages/ACCOUNTS/graph.dart';
import 'package:beposoft/pages/ACCOUNTS/finance_report.dart';
import 'package:beposoft/pages/ACCOUNTS/grv_list.dart';
import 'package:beposoft/pages/ACCOUNTS/order_list.dart';
import 'package:beposoft/pages/ACCOUNTS/seller_purchase_invoice_list.dart';
import 'package:beposoft/pages/ACCOUNTS/status_wise_orders_list.dart';
import 'package:beposoft/pages/ACCOUNTS/performa_invoice_list.dart';
import 'package:beposoft/pages/ACCOUNTS/todays_orders_list.dart';
import 'package:beposoft/pages/ACCOUNTS/uploadbulkorders.dart';
import 'package:beposoft/pages/BDO/EmployeeLeaveFormPage%20.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_product_approval.dart';
import 'package:beposoft/pages/logout_hekper.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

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
import 'dart:async';

class dashboard extends StatefulWidget {
  @override
  State<dashboard> createState() => _admin_dashboardState();
}

class _admin_dashboardState extends State<dashboard>
    with WidgetsBindingObserver {
  bool _gstLoading = false;
  String? _gstError;
  bool _gstShowMonth = false;
  int _gstRequestVersion = 0;
  Map<String, Map<String, dynamic>> _gstTodayByCompany = {};
  Map<String, Map<String, dynamic>> _gstMonthByCompany = {};

  Map<String, String> myAttendanceByDate = {};
  bool isMyAttendanceLoading = true;
  bool myAttendanceFailed = false;
  bool _attendanceRequestBusy = false;

  final _currency =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  Map<String, dynamic>? productsData;
  Map<String, bool> dashboardCardExpanded = {};
  Map<String, dynamic> dgmTodaySummary = {};
  Map<String, dynamic> dgmCurrentMonthSummary = {};
  List<Map<String, dynamic>> dgmTodayRows = [];
  bool dgmLoading = false;
  double monthTotalOrderAmount = 0.0;
  int monthTotalOrders = 0;
  double todayTotalOrderAmount = 0.0;
  int todayTotalOrders = 0;
  double monthTotalParcelAmount = 0.0;
  double monthTotalWeight = 0.0;
  double monthAverage = 0.0;

  List<String> statusOptions = ["pending", "approved", "rejected"];
  List<Map<String, dynamic>> company = [];
  bool isCompanyLoading = false;
  String? companyError;
  Map<String, dynamic> beposoftSummary = {};
  bool isFinanceLoading = false;
  String? financeError;
  List<Map<String, dynamic>> grvlist = [];
  List<Map<String, dynamic>> proforma = [];
  List<Map<String, dynamic>> salesReportList = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> filteredOrders = [];
  List<Map<String, dynamic>> shippedOrders = [];
  bool isManager = false;
  int inboxMailCount = 0;
  Timer? mailCountTimer;
  bool isFetchingInboxMailCount = false;
  String? username = '';
  String profileImage = '';

  // ============================================================
  // BOTTOM NAVIGATION + DASHBOARD SEARCH
  // Same structure/design as BDO dashboard.
  // ============================================================

  bool isBottomSearchOpen = false;

  String dashboardSearchQuery = '';

  final TextEditingController dashboardSearchController =
      TextEditingController();

  final FocusNode dashboardSearchFocusNode = FocusNode();

  int myTotalBills = 0;
  double myTotalAmount = 0.0;
  int myInvoiceCreatedBills = 0;
  int myTodaysBills = 0;
  double myTodaysTotalAmount = 0.0;
  bool isMyOrderSummaryLoading = false;
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      checkAppUpdate(context);
    });

    _getUsername();
    getGrvList();
    getcompany();
    fetchBeposoftSummary();
    fetchproformaData();
    getSalesReport();
    getProfile();
    fetchOrderData();
    fetchshippedorders();

    fetchInboxMailCount();
    fetchMyOrderSummary();
    fetchMyAttendanceDetails();
    fetchOrdersSummaryFamilyData();
    getdgm();
    _fetchGstCardData();

    mailCountTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        if (mounted) {
          fetchInboxMailCount();
        }
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AuthStatusChecker.start(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      fetchMyAttendanceDetails();
      fetchInboxMailCount();
      fetchMyOrderSummary();
      fetchBeposoftSummary();
      fetchOrdersSummaryFamilyData();
      getdgm();
      _fetchGstCardData();
    }
  }

  @override
  void dispose() {
    mailCountTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);

    dashboardSearchController.dispose();
    dashboardSearchFocusNode.dispose();

    super.dispose();
  }

  Future<void> getcompany() async {
    if (!mounted) return;
    setState(() {
      isCompanyLoading = true;
      companyError = null;
    });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please log in again to view companies.');
      }
      final response = await http.get(
        Uri.parse('$api/api/company/data/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw Exception('Unable to load companies (${response.statusCode}).');
      }
      final parsed = jsonDecode(response.body);
      if (parsed is! Map || parsed['data'] is! List) {
        throw const FormatException('Invalid company response.');
      }
      final companies = <Map<String, dynamic>>[];
      for (final item in parsed['data'] as List) {
        if (item is Map &&
            item['id'] != null &&
            item['name']?.toString().trim().toLowerCase() != 'test company') {
          companies.add({
            'id': item['id'],
            'name': item['name']?.toString() ?? 'Unnamed company',
          });
        }
      }
      if (!mounted) return;
      setState(() => company = companies);
    } catch (error) {
      debugPrint('COMPANY FETCH ERROR: $error');
      if (mounted) setState(() => companyError = error.toString());
    } finally {
      if (mounted) setState(() => isCompanyLoading = false);
    }
  }

  // Uses the same finance summary endpoint and fields as the CEO dashboard.
  Future<void> fetchBeposoftSummary() async {
    if (!mounted) return;
    setState(() {
      isFinanceLoading = true;
      financeError = null;
    });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please log in again to view finance.');
      }
      final response = await http.get(
        Uri.parse('$api/api/beposoft/summary/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('Unable to load finance (${response.statusCode}).');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Invalid finance summary response.');
      }
      if (!mounted) return;
      setState(() => beposoftSummary = Map<String, dynamic>.from(decoded));
    } catch (error) {
      debugPrint('ADMIN FINANCE SUMMARY ERROR: $error');
      if (mounted) setState(() => financeError = error.toString());
    } finally {
      if (mounted) setState(() => isFinanceLoading = false);
    }
  }

  Future<void> fetchInboxMailCount() async {
    if (isFetchingInboxMailCount) return;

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

      final dynamic decoded = jsonDecode(response.body);

      int newUnreadCount = 0;

      if (decoded is Map<String, dynamic>) {
        final dynamic results = decoded['results'];
        final dynamic data = decoded['data'];

        final dynamic rawUnreadCount = decoded['unread_count'] ??
            (results is Map ? results['unread_count'] : null) ??
            (data is Map ? data['unread_count'] : null);

        final dynamic rawFilteredCount = decoded['count'] ??
            (results is Map ? results['count'] : null) ??
            (data is Map ? data['count'] : null);

        if (rawUnreadCount != null) {
          newUnreadCount = rawUnreadCount is int
              ? rawUnreadCount
              : int.tryParse(rawUnreadCount.toString()) ?? 0;
        } else if (rawFilteredCount != null) {
          /*
         * Since the API request contains read_status=unread,
         * this count represents unread mails.
         */
          newUnreadCount = rawFilteredCount is int
              ? rawFilteredCount
              : int.tryParse(rawFilteredCount.toString()) ?? 0;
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
            newUnreadCount = mailList.where((dynamic mail) {
              if (mail is! Map) return false;

              if (mail.containsKey('is_read')) {
                return mail['is_read'] != true;
              }

              if (mail.containsKey('read')) {
                return mail['read'] != true;
              }

              final dynamic readAt = mail['read_at'];

              return readAt == null || readAt.toString().trim().isEmpty;
            }).length;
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
      debugPrint('MAIL COUNT ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      isFetchingInboxMailCount = false;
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

        if (parsed is Map<String, dynamic> && parsed['status'] == 'success') {
          final Map<String, dynamic> allOrders = parsed['all_orders'] is Map
              ? Map<String, dynamic>.from(
                  parsed['all_orders'],
                )
              : <String, dynamic>{};

          final Map<String, dynamic> todayOrders = parsed['today_orders'] is Map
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
                  allOrders['count']?.toString() ?? '0',
                ) ??
                0;

            myTotalAmount = double.tryParse(
                  allOrders['total_amount']?.toString() ?? '0',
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

  String formatCompactAmount(dynamic value) {
    double amount = 0.0;

    if (value is int) {
      amount = value.toDouble();
    } else if (value is double) {
      amount = value;
    } else {
      amount = double.tryParse(value.toString()) ?? 0.0;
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

  Widget buildMyOrderSummaryCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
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
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 12,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  isMyOrderSummaryLoading ? '...' : myTotalBills.toString(),
                  'Total Bills',
                  0,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : formatCompactAmount(
                          myTotalAmount,
                        ),
                  'Total Volume',
                  0,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : myInvoiceCreatedBills.toString(),
                  'Waiting For Approval',
                  0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  isMyOrderSummaryLoading ? '...' : myTodaysBills.toString(),
                  'Today Bills',
                  0,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : formatCompactAmount(
                          myTodaysTotalAmount,
                        ),
                  'Today Volume',
                  0,
                ),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: SizedBox(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> getProfile() async {
    try {
      final token = await getTokenFromPrefs();

      final response = await http.get(
        Uri.parse('$api/api/profile/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        final data = parsed['data'];

        setState(() {
          isManager = data['is_manager'] ?? false;
          profileImage = data['image']?.toString() ?? '';
        });

        debugPrint("IS MANAGER : $isManager");
        debugPrint("PROFILE IMAGE : $profileImage");
      }
    } catch (e) {
      debugPrint("PROFILE ERROR : $e");
    }
  }

  String getProfileImageUrl() {
    if (profileImage.trim().isEmpty) return '';
    if (profileImage.startsWith('http')) return profileImage;
    return '$api$profileImage';
  }

  int approval = 0;
  int confirm = 0;
  int approvalcount = 0;
  int confirmcount = 0;
  Future<void> fetchOrderData() async {
    try {
      final token = await getTokenFromPrefs();
      var response = await http.get(
        Uri.parse('$api/api/orders/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        var productsData =
            parsed['results']; // Corrected: Extracting orders from 'results'

        if (productsData != null && productsData is Iterable) {
          List<Map<String, dynamic>> orderList = [];

          for (var productData in productsData) {
            String rawOrderDate = productData['updated_at'];
            String formattedOrderDate = rawOrderDate;

            try {
              DateTime parsedOrderDate =
                  DateFormat('yyyy-MM-dd').parse(rawOrderDate);
              formattedOrderDate =
                  DateFormat('yyyy-MM-dd').format(parsedOrderDate);
            } catch (e) {
              ;
            }

            orderList.add({
              'id': productData['id'],
              'invoice': productData['invoice'],
              'manage_staff': productData['manage_staff'],
              'customer': {
                'id': productData['customer']['id'],
                'name': productData['customer']['name'],
              },
              'status': productData['status'],
              'order_date': formattedOrderDate,
              'total_amount': productData['total_amount'],
            });

            if (productData['status'] == 'Invoice Created') {
              approval++;
            } else if (productData['status'] == 'Invoice Approved') {
              confirm++;
            }
          }

          DateTime today = DateTime.now();
          String formattedToday = DateFormat('yyyy-MM-dd').format(today);

          var shippedOrdersToday = orderList.where((order) {
            return order['status'] == 'Shipped' &&
                order['updated_at'] == formattedToday;
          }).toList();

          setState(() {
            orders = orderList;
            filteredOrders = orderList;
            shippedOrders = shippedOrdersToday;
            ;
            approvalcount = parsed['invoice_created_count'];
            confirmcount = parsed['invoice_approved_count'];
            ;
            ;
          });
        } else {
          ;
        }
      }
    } catch (error) {
      // print("Error fetching order data: $error");
      // ;
      // WidgetsBinding.instance.addPostFrameCallback((_) {
      //   ScaffoldMessenger.of(context).showSnackBar(
      //     SnackBar(content: Text('Error fetching order data: $error')),
      //   );
      // });
    }
  }

  int todayShippedCount = 0;
  Future<void> fetchshippedorders() async {
    try {
      final token = await getTokenFromPrefs();

      String url = '$api/api/orders/';

      var response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        final List ordersData = responseData['results'];

        DateTime currentDate = DateTime.now();
        String today = DateFormat('yyyy-MM-dd').format(currentDate);

        int shippedTodayCount = 0;

        for (var orderData in ordersData) {
          String rawOrderDate = orderData['order_date'] ?? "";
          try {
            DateTime parsedOrderDate =
                DateFormat('yyyy-MM-dd').parse(rawOrderDate);
            String formattedOrderDate =
                DateFormat('yyyy-MM-dd').format(parsedOrderDate);

            if (formattedOrderDate == today &&
                orderData['status'] == "Shipped") {
              shippedTodayCount++;
            }
          } catch (e) {
            continue;
          }
        }

        // Now you can use `shippedTodayCount` as needed

        setState(() {
          todayShippedCount =
              shippedTodayCount; // ← Make sure to define this in your state
        });
      } else {
        throw Exception("Failed to load order data");
      }
    } catch (error) {}
  }

  Future<void> getSalesReport() async {
    setState(() {}); // Keep the loading state if needed
    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse('$api/api/salesreport/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      ;

      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);

        // Corrected the key
        var salesData = parsed['sales_report'];

        if (salesData != null && salesData is Iterable) {
          List<Map<String, dynamic>> salesReportDataList = [];
          for (var reportData in salesData) {
            salesReportDataList.add({
              'date': reportData['date'],
              'total_bills_in_date': reportData['total_bills_in_date'],
              'amount': reportData['amount'],
              'approved': {
                'bills': reportData['approved']['bills'],
                'amount': reportData['approved']['amount']
              },
              'rejected': {
                'bills': reportData['rejected']['bills'],
                'amount': reportData['rejected']['amount']
              }
            });
          }

          setState(() {
            salesReportList = salesReportDataList;
            ;
          });
          getTodaysBills(); // Get today's bills count
        }
      }
    } catch (error) {
      ;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(content: Text('An error occurred while fetching data')),
        //);
      });
    } finally {
      setState(() {}); // End loading state
    }
  }

  var totalbills = "0";
  void getTodaysBills() {
    // Get today's date in the same format as in the response (yyyy-MM-dd)
    String currentDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // Find today's report entry
    var todaysReport = salesReportList.firstWhere(
      (report) => report['date'] == currentDate,
      orElse: () => {}, // Return null if no report for today
    );
    setState(() {
      if (todaysReport['total_bills_in_date'] != null) {
        totalbills = todaysReport['total_bills_in_date'].toString();
        ;
      } else {
        totalbills = '0'; // Return '0' if no report is found for today
      }
    });
  }

  Future<void> fetchproformaData() async {
    try {
      final token = await getTokenFromPrefs();
      final response = await http.get(
        Uri.parse('$api/api/perfoma/invoices/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        final data = parsed['data'] as List;

        List<Map<String, dynamic>> performaInvoiceList = [];

        for (var productData in data) {
          performaInvoiceList.add({
            'id': productData['id'],
            'invoice': productData['invoice'],
            'manage_staff': productData['manage_staff'],
            'customer_name': productData['customer']['name'],
            'status': productData['status'],
            'total_amount': productData['total_amount'],
            'order_date': productData['order_date'],
            'created_at': productData['customer']['created_at'],
          });
        }

        setState(() {
          proforma = performaInvoiceList;
        });
        int proformalistcount = proforma.length;
      } else {}
    } catch (error) {}
  }

// Get token from SharedPreferences
  Future<String?> getTokenFromPrefs() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  int grv = 0;
  int grvcount = 0;
// Function to fetch GRV data
  Future<void> getGrvList() async {
    try {
      final token = await getTokenFromPrefs();

      var response = await http.get(
        Uri.parse('$api/api/grv/data/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      ;
      ;
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        var productsData = parsed['data'];

        List<Map<String, dynamic>> grvDataList = [];
        for (var productData in productsData) {
          grvDataList.add({
            'id': productData['id'],
            'product': productData['product'],
            'returnreason': productData['returnreason'],
            'invoice': productData['invoice'],
            'customer': productData['customer'],
            'staff': productData['staff'],
            'remark': productData['remark'],
            'status': productData['status'] ?? statusOptions[0],
            'order_date': productData['order_date'],
          });
          if (productData['status'] == "pending") {
            grv = grv + 1;
          }
        }
        setState(() {
          grvlist = grvDataList;
          grvcount = grv;
        });

        // Get the count of grvlist
        int grvListCount = grvlist.length;
      } else {}
    } catch (error) {}
  }

  // Retrieve the username from SharedPreferences
  Future<void> _getUsername() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      username = prefs.getString('username') ??
          'Guest'; // Default to 'Guest' if no username
    });
  }

  void logout() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    // await prefs.remove('userId');
    // await prefs.remove('token');
    // await prefs.remove('username');
    //   await prefs.remove('department');

    // Use a post-frame callback to show the SnackBar after the current frame
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   if (ScaffoldMessenger.of(context).mounted) {
    //     ScaffoldMessenger.of(context).showSnackBar(
    //       SnackBar(
    //         content: Text('Logged out successfully'),
    //         duration: Duration(seconds: 2),
    //       ),
    //     );
    //   }
    // });

    // // Wait for the SnackBar to disappear before navigating
    // await Future.delayed(Duration(seconds: 2));

    // Navigate to the HomePage after the snackbar is shown
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => login()),
    );
  }

  drower d = drower();

  Widget _buildDropdownTile(
      BuildContext context, String title, List<String> options) {
    return ExpansionTile(
      backgroundColor: Colors.white,
      collapsedBackgroundColor: Colors.white,
      iconColor: Colors.black,
      collapsedIconColor: Colors.black,
      title: Text(
        title,
        style: const TextStyle(color: Colors.black),
      ),
      children: options.map((option) {
        return ListTile(
          tileColor: Colors.white,
          title: Text(
            option,
            style: const TextStyle(color: Colors.black),
          ),
          onTap: () {
            Navigator.pop(context);
            d.navigateToSelectedPage(context, option);
          },
        );
      }).toList(),
    );
  }

  Future<bool> checkAppUpdate(BuildContext context) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final currentVersion = packageInfo.version;

    try {
      String? storeVersion;
      Uri? storeUrl;

      if (Platform.isAndroid) {
        final response = await http.get(Uri.parse(
          'https://play.google.com/store/apps/details?id=com.bepositive.beposoft&hl=en',
        ));

        if (response.statusCode == 200) {
          final content = response.body;
          final versionRegex = RegExp(r'\[\[\["([0-9.]+)"\]\]');
          final match = versionRegex.firstMatch(content);

          if (match != null) {
            storeVersion = match.group(1);
            storeUrl = Uri.parse(
              'https://play.google.com/store/apps/details?id=com.bepositive.beposoft',
            );
          }
        }
      } else if (Platform.isIOS) {
        final response = await http.get(
          Uri.parse('https://itunes.apple.com/lookup?id=6748010646&country=in'),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);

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
          _isUpdateAvailable(currentVersion, storeVersion)) {
        final result = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            titlePadding: const EdgeInsets.only(top: 20),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            title: Column(
              children: [
                Icon(
                  Icons.system_update,
                  size: 48,
                  color: Colors.green,
                ),
                const SizedBox(height: 10),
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
              'A new version ($storeVersion) is available.\n\nYou are using $currentVersion.\n\nPlease update the app to continue enjoying the latest features and improvements.',
              style: const TextStyle(fontSize: 16),
            ),
            actionsAlignment: MainAxisAlignment.spaceEvenly,
            actions: [
              ElevatedButton.icon(
                icon: const Icon(Icons.open_in_new, size: 18),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                label: const Text("Update Now"),
                onPressed: () async {
                  if (storeUrl != null && await canLaunchUrl(storeUrl)) {
                    await launchUrl(
                      storeUrl,
                      mode: LaunchMode.externalApplication,
                    );
                  }
                  Navigator.of(context).pop(false);
                },
              ),
              TextButton(
                child: const Text("Maybe Later"),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        );

        return result == true;
      }
    } catch (e) {
      // Optional: print(e);
    }

    return true;
  }

  bool _isUpdateAvailable(String currentVersion, String storeVersion) {
    List<int> currentParts =
        currentVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    List<int> storeParts =
        storeVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    int maxLength = currentParts.length > storeParts.length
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

  // ============================================================
  // BOTTOM SEARCH
  // ============================================================

  void _toggleBottomSearch() {
    final bool shouldOpen = !isBottomSearchOpen;

    setState(() {
      isBottomSearchOpen = shouldOpen;

      if (!shouldOpen) {
        dashboardSearchQuery = '';

        dashboardSearchController.clear();
      }
    });

    if (shouldOpen) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) {
          if (!mounted) return;

          dashboardSearchFocusNode.requestFocus();
        },
      );
    } else {
      dashboardSearchFocusNode.unfocus();
    }
  }

  void _closeBottomSearch() {
    if (!isBottomSearchOpen &&
        dashboardSearchController.text.isEmpty &&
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
        builder: (_) => const StaffMailPage(),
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
        builder: (_) => EditProfileScreen(),
      ),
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
        shadowColor: Colors.black.withOpacity(
          0.10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              height: 68,
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 7,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(
                    26,
                  ),
                  topRight: Radius.circular(
                    26,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildBottomNavigationItem(
                      icon: Icons.person_outline_rounded,
                      label: 'Profile',
                      isSelected: false,
                      onTap: _openBottomProfile,
                    ),
                  ),
                  Expanded(
                    child: _buildBottomNavigationItem(
                      icon: Icons.mail_outline_rounded,
                      label: 'Mail',
                      isSelected: false,
                      badgeCount: inboxMailCount,
                      onTap: () {
                        _openBottomMail();
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildBottomNavigationItem(
                      icon: Icons.search_rounded,
                      label: 'Search',
                      isSelected: isBottomSearchOpen,
                      onTap: _toggleBottomSearch,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(
                milliseconds: 220,
              ),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: isBottomSearchOpen
                  ? Padding(
                      key: const ValueKey<String>(
                        'dashboard-search-open',
                      ),
                      padding: const EdgeInsets.fromLTRB(
                        12,
                        9,
                        12,
                        4,
                      ),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFF2F2F7,
                          ),
                          borderRadius: BorderRadius.circular(
                            16,
                          ),
                          border: Border.all(
                            color: const Color(
                              0xFFE5E5EA,
                            ),
                          ),
                        ),
                        child: TextField(
                          controller: dashboardSearchController,
                          focusNode: dashboardSearchFocusNode,
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (String value) {
                            setState(
                              () {
                                dashboardSearchQuery = value;
                              },
                            );
                          },
                          decoration: InputDecoration(
                            hintText: 'Search cards',
                            hintStyle: const TextStyle(
                              color: Color(
                                0xFF8E8E93,
                              ),
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Color(
                                0xFF8E8E93,
                              ),
                              size: 22,
                            ),
                            suffixIcon: dashboardSearchQuery.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      dashboardSearchController.clear();

                                      setState(
                                        () {
                                          dashboardSearchQuery = '';
                                        },
                                      );

                                      dashboardSearchFocusNode.requestFocus();
                                    },
                                    icon: const Icon(
                                      Icons.cancel_rounded,
                                      color: Color(
                                        0xFF8E8E93,
                                      ),
                                      size: 20,
                                    ),
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(
                      key: ValueKey<String>(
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
    final Color foregroundColor = isSelected
        ? const Color(
            0xFF2C74FF,
          )
        : const Color(
            0xFF6B7280,
          );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(
          20,
        ),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(
                      milliseconds: 180,
                    ),
                    width: 36,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(
                              0xFFEAF2FF,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        12,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color: foregroundColor,
                      size: 23,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      right: -7,
                      top: -5,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFFF3B30,
                          ),
                          borderRadius: BorderRadius.circular(
                            20,
                          ),
                          border: Border.all(
                            color: Colors.white,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : badgeCount.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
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
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.grey[200],
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          // leading: Icon(Icons.arrow_back, color: Colors.black),
          actions: [
            Padding(
              padding: const EdgeInsets.only(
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
        bottomNavigationBar: _buildModernBottomNavigationBar(),
        drawer: Drawer(
          backgroundColor: Colors.white,
          child: Container(
            color: Colors.white,
            child: ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                DrawerHeader(
                  decoration: BoxDecoration(
                    color: Colors.white,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          "lib/assets/appstore.png",
                          width: 90,
                          height: 90,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ),
                ),
                // ListTile(
                //   leading: Icon(Icons.dashboard),
                //   title: Text('Dashboard'),
                //   onTap: () {
                //     Navigator.push(context,
                //         MaterialPageRoute(builder: (context) => Graph()));
                //   },
                // ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Bulk'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => OrderBulkUpload()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Vehicle Management'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => VehicleKmManagementPage()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add Attendance'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => StaffSelfAttendanceScreen()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                if (isManager)
                  ListTile(
                    leading: Icon(Icons.person),
                    title: Text('Add Attendance Dept'),
                    onTap: () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => AttendanceDepartmentPage(
                                    baseUrl: api,
                                  )));
                      // Navigate to the Settings page or perform any other action
                    },
                  ),

                if (isManager)
                  ListTile(
                    leading: const Icon(Icons.group_add),
                    title: const Text('Add Team Staff'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              StaffAttendanceTeamMemberScreen(),
                        ),
                      );
                    },
                  ),
                if (isManager)
                  ListTile(
                    leading: const Icon(Icons.person),
                    title: const Text('Add & Approve Attendance'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const StaffMarkAttendanceScreen(),
                        ),
                      );
                    },
                  ),
                if (isManager)
                  ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: const Text('Approve Leave Request'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const ManagerLeaveRequestsPage(),
                        ),
                      );
                    },
                  ),

                ListTile(
                  title: Text('Employee Leave Form'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => EmployeeLeaveFormPage()));
                  },
                ),

                  ListTile(
                  title: Text('Monthly Salary Report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => MyMonthlySalaryPage()));
                  },
                ),
                //  ListTile(
                //             leading: Icon(Icons.person),
                //             title: Text('Point System'),
                //             onTap: () {
                //               Navigator.push(
                //                   context,
                //                   MaterialPageRoute(
                //                       builder: (context) => ProductPointSystemPage()));
                //               // Navigate to the Settings page or perform any other action
                //             },
                //           ),
                //                 ListTile(
                //               leading: Icon(Icons.person),
                //               title: Text('Point System List'),
                //               onTap: () {
                //                 Navigator.push(
                //                     context,
                //                     MaterialPageRoute(
                //                         builder: (context) => SalesPointRankingPage()));
                //                 // Navigate to the Settings page or perform any other action
                //               },
                //             ),
                ListTile(
                  title: const Text('Send Mail'),
                  onTap: () async {
                    Navigator.pop(context);

                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StaffMailPage(),
                      ),
                    );

                    if (!mounted) return;

                    await fetchInboxMailCount();
                  },
                ),

                _buildDropdownTile(context, 'Customers', [
                  'Add Customer',
                  'Customers',
                  'customer Transfer',
                  'customer Transfer list',
                  'Customer Type'
                ]),
                _buildDropdownTile(context, 'Recipt', [
                  'Add Recipt',
                  'Recipt List',
                  'Bank Recipt',
                  'Advance Recipt',
                  'Order Recipt',
                  'COD Transfer',
                  'COD Transfer List',
                  'Add Commission Recipt',
                  'Other Receipts List'
                ]),
                _buildDropdownTile(context, 'Refund', [
                  'Add Refund',
                  'Refund List',
                ]),

                _buildDropdownTile(context, 'Proforma Invoice', [
                  'New Proforma Invoice',
                  'Proforma Invoice List',
                  'Proforma Invoice List (Payment-Slips)',
                  'Rejected Proforma Invoice List',
                ]),
                _buildDropdownTile(
                  context,
                  'Delivery Note',
                  [
                    'Delivery Order (DO)',
                    'Delivery Order(Printed)',
                    'Delivery Order(Pending For Packing)',
                    'Packed For Delivery(PFD)',
                    'Out For Delivery(OFD)',
                    'Return From Delivery (RFD)',
                    'Delivery Order(Shipped)',
                    'Daily Goods Movement',
                  ],
                ),
                _buildDropdownTile(context, 'Orders', [
                  // 'New Orders',
                  'Orders List',
                  'Waiting For Approval',
                  'Invoice Approved',
                  'Pre Booked',
                  'Waiting For Confirmation',
                  'DO(Delivery Order)',
                  'Printed',
                  'Pending For Packing',
                  // 'Packing Under Progress',
                  'PFD (Packed For Delivery)',
                  'OFD (Out For Delivery)',
                  'Return From Delivery',
                  'Shipped',
                  'Invoice Rejected'
                ]),

                _buildDropdownTile(context, 'Point System', [
                  'Add Point System',
                  'Point System List',
                  'Point System Excel',
                ]),
                Divider(),
                Text("Others"),
                Divider(),
                _buildDropdownTile(context, 'Purchase', [
                  'Product List',
                  'Purchase request',
                  'Purchase request List',
                  'Product Add',
                ]),
                       _buildDropdownTile(context, 'International Purchase', [
                  'Create Purchase',
                  'Pending Purchases',
                  'Confirmed Purchases',
                  'Approved Purchases',
                  'Rejected Purchases',
                  
                ]),
                _buildDropdownTile(context, 'Expence', [
                  'Add Expence',
                  'Expence List',
                ]),
                _buildDropdownTile(
                    context, 'GRV', ['Create New GRV', 'GRVs List']),

                _buildDropdownTile(context, 'Internal Transfer',
                    ['Add Transfer', 'Transfer List']),
                _buildDropdownTile(context, 'Daily Sales Reports',
                    ['Add Team Members', 'Add Team', 'Team wise Report']),
                ListTile(
                  leading: Icon(Icons.dashboard),
                  title: Text('International Purchase Order'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const InternationalPurchasePage(),
                      ),
                    );
                  },
                ),
                ListTile( 
                  leading: Icon(Icons.dashboard),
                  title: Text('Local Purchase Order'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => LocalPurchaseOrderScreen()));
                  },
                ),
                ListTile(
                  leading: Icon(Icons.dashboard),
                  title: Text('All Local Purchase Orders'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                AllLocalPurchaseOrderScreen()));
                  },
                ),
                // if (isManager)
                //   ListTile(
                //     title: Text('Add Attendance Department'),
                //     onTap: () {
                //       Navigator.push(
                //           context,
                //           MaterialPageRoute(
                //               builder: (context) => AttendanceDepartmentPage(
                //                     baseUrl: api,
                //                   )));
                //       // Navigate to the Settings page or perform any other action
                //     },
                //   ),

                // if (isManager)
                //   ListTile(
                //     leading: const Icon(Icons.group_add),
                //     title: const Text('Add Team Staff'),
                //     onTap: () {
                //       Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //           builder: (context) =>
                //               StaffAttendanceTeamMemberScreen(),
                //         ),
                //       );
                //     },
                //   ),
                // if (isManager)
                //   ListTile(
                //     leading: const Icon(Icons.fact_check_outlined),
                //     title: const Text('Add Attendance'),
                //     onTap: () {
                //       Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //           builder: (context) =>
                //               const StaffMarkAttendanceScreen(),
                //         ),
                //       );
                //     },
                //   ),
                // if (isManager)
                //   ListTile(
                //     leading: const Icon(Icons.fact_check_outlined),
                //     title: const Text('Approve Leave Request'),
                //     onTap: () {
                //       Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //           builder: (context) =>
                //               const ManagerLeaveRequestsPage(),
                //         ),
                //       );
                //     },
                //   ),

                ListTile(
                  leading: Icon(Icons.category),
                  title: Text('Add Main Category'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                MainCategoryManagementPage()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Purchase Invoice'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => CreatePurchaseProductList()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Purchase Invoice List'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => SellerInvoiceListPage()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add Supplier'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_supplier()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Company'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_company()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Country'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_country()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Currency'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_currency()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Activit Log'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => Activity_log()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Bank Type'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_bank_type()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                //  ListTile(
                //   leading: Icon(Icons.dashboard),
                //   title: Text('Call Report'),
                //   onTap: () {
                //     Navigator.push(context,
                //         MaterialPageRoute(builder: (context) => CallLog()));
                //   },
                // ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Approve Products'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => Approve_products()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add EMI'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_Emi()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Asset Management'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => AssetManegment()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Category'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_categories()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Bulk Upload Orders'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => UploadBulkProducts()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Bulk Upload Customers'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => UploadBulkcustomer()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add Purpose of payment'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_purpose_of_payment()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                //   ListTile(
                //   leading: Icon(Icons.person),
                //   title: Text('Bulk Upload'),
                //   onTap: () {
                //     Navigator.push(context,
                //         MaterialPageRoute(builder: (context) => OrderBulkUpload()));
                //     // Navigate to the Settings page or perform any other action
                //   },
                // ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Departments'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_department()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add Rack'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_rack()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Supervisors'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_supervisor()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Division'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_family()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Bank'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_bank()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('States'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_state()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Warehouse'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_warehouse()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Attributes'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_attribute()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Attributes'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => add_attribute()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Country code'),
                  onTap: () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (context) => add_country()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Add Daily sales report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => AddDailySalesReport()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Daily BDO sales report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => DailySalesReportViewPage()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('All Users sales report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                AllUsersDailySalesReportPage()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('Categorywise sales report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => CategorywiseSalesReport()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                ListTile(
                  leading: Icon(Icons.person),
                  title: Text('All users Categorywise sales report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                UserwiseCategorywiseSalesReport()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),
                //  ListTile(
                //   leading: Icon(Icons.person),
                //   title: Text('Delivery Notes'),
                //   onTap: () {
                //     Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //             builder: (context) => WarehouseOrderView(status: null,)));
                //     // Navigate to the Settings page or perform any other action
                //   },
                // ),
                Divider(),
                ListTile(
                  // leading: Icon(Icons.skateboarding),
                  title: Text('Family Wise Excel Report'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                CyclingskatingCategoryDailyProductwiseReport()));
                    // Navigate to the Settings page or perform any other action
                  },
                ),

                _buildDropdownTile(
                    context, 'BDO Daily Sales Report', ['BDO Call List']),

                _buildDropdownTile(context, 'Reports', [
                  'Sales Report',
                  'Sales Report Excel',
                  'GST Report',
                  'Rack Wise Product Report',
                  'Point System Excel',
                  'Statewise Sales Report Excel',
                  'Customer Complete Report',
                  'Staff Complete Report',
                  // 'All Division Product Sale Report',
                  // 'Cycling & Skating Monthly Excel',
                  // 'Cycling & Skating Daily Excel',
                  'Tracking Report',
                  'Credit Sales Report',
                  'COD Sales Report',
                  'Statewise Sales Report',
                  'Expence Report',
                  'Delivery Report',
                  'Product Sale Report',
                  'Stock Report',
                  'Damaged Stock',
                  'Finance Report',
                  'Order Comparison Report',
                  'Actual Delivery Report',
                  'Product Usability Report',
                  'Dispatched & Pending Orders Report',
                ]),

                _buildDropdownTile(context, 'Staff', [
                  'Add Staff',
                  'Staff',
                ]),

                ListTile(
                  title: Text('Employee Leave Form'),
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => EmployeeLeaveFormPage()));
                  },
                ),
                // _buildDropdownTile(context, 'Credit Note', [
                //   'Add Credit Note',
                //   'Credit Note List',
                // ]),

                Divider(),

                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Logout'),
                  onTap: () async {
                    await logoutUser(context);
                  },
                ),
                SizedBox(height: 50),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Section
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => EditProfileScreen()),
                        );
                      },
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFE5E7EB),
                        backgroundImage: getProfileImageUrl().isNotEmpty
                            ? NetworkImage(getProfileImageUrl())
                            : const AssetImage('lib/assets/female.jpeg')
                                as ImageProvider,
                      ),
                    ),
                    SizedBox(width: 16),
                    Text(
                      '$username',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                SizedBox(height: 10),

                buildMyOrderSummaryCard(),

                SizedBox(height: 10),

                // Discount/Bonus Section
                // Container(
                //   decoration: BoxDecoration(
                //     color: Colors.blue,
                //     borderRadius: BorderRadius.circular(20),
                //   ),
                //   padding: EdgeInsets.all(12),
                //   child: Row(
                //     mainAxisAlignment: MainAxisAlignment.spaceBetween,
                //     children: [
                //       GestureDetector(
                //           onTap: () {
                //             Navigator.push(
                //               context,
                //               MaterialPageRoute(
                //                   builder: (context) => today_OrderList(
                //                         status: null,
                //                       )),
                //             );
                //           },
                //           child: _buildInfoCard(totalbills, 'Todays Bills', 0)),
                //       GestureDetector(
                //           onTap: () {
                //             Navigator.push(
                //               context,
                //               MaterialPageRoute(
                //                   builder: (context) => OrderList2(
                //                         status: "Invoice Created",
                //                       )),
                //             );
                //           },
                //           child: _buildInfoCard(
                //               approvalcount.toString(), 'Approve Bills', 0)),
                //       GestureDetector(
                //           onTap: () {
                //             Navigator.push(
                //               context,
                //               MaterialPageRoute(
                //                   builder: (context) => OrderList2(
                //                         status: "Waiting For Confirmation",
                //                       )),
                //             );
                //           },
                //           child: _buildInfoCard(
                //               confirmcount.toString(), 'Confirm Bills', 0)),
                //     ],
                //   ),
                // ),

                SizedBox(height: 10),

                Expanded(
                  child: GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 185,
                    children: [
                      _buildMyAttendanceCalendarCard(),
                      _DashboardSalaryCard(
                        cardBuilder: (title, value, lines, onTap) => _buildDashboardCard(
                          title: title,
                          value: value,
                          valueLabel: 'Final',
                          greenValueTab: true,
                          lines: lines,
                          onTap: onTap,
                        ),
                      ),
                      _buildSalesGridCard(),
                      _buildLogisticsGridCard(),
                      _buildCompanyGridCard(),
                      _buildFinanceGridCard(),
                      _buildPurchaseGridCard(),
                      _buildGstGridCard(),
                      // Display the count of today's shipped orders
                      // GestureDetector(
                      //   onTap: () {
                      //     Navigator.push(
                      //       context,
                      //       MaterialPageRoute(
                      //           builder: (context) => today_shipped_OrderList(
                      //                 status: "Shipped",
                      //               )),
                      //     );
                      //   },
                      //   child: _buildGridItem(
                      //       Icons.local_shipping,
                      //       'Todays Shipped Orders',
                      //       todayShippedCount // Pass the length of today's shipped orders
                      //       ),
                      // ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) => ProformaInvoiceList()),
                          );
                        },
                        child: _buildGridItem(Icons.request_quote,
                            'Proforma Invoice', proforma.length),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) => GrvList(
                                      status: null,
                                    )),
                          );
                        },
                        child: _buildGridItem(
                            Icons.receipt_long, 'GRV Created', grvlist.length),
                      ),
                      // GestureDetector(
                      //   onTap: () {
                      //     Navigator.push(
                      //       context,
                      //       MaterialPageRoute(
                      //           builder: (context) => GrvList(
                      //                 status: "pending",
                      //               )),
                      //     );
                      //   },
                      //   child: _buildGridItem(Icons.pending_actions,
                      //       'GRV Waiting For Approval', grv),
                      // ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(String value, String label, int notificationCount) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (notificationCount > 0)
              Positioned(
                top: -8,
                right: -8,
                child: CircleAvatar(
                  radius: 8,
                  backgroundColor: Colors.red,
                  child: Text(
                    notificationCount.toString(),
                    style: TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  // CEO Finance card: TCB, TCT, TDT, DAC, MCT, MDT and MAC.
  Widget _buildFinanceGridCard() {
    Map<String, dynamic> asMap(dynamic value) =>
        value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

    double asDouble(dynamic value) =>
        double.tryParse(value?.toString().replaceAll(',', '') ?? '') ?? 0.0;

    final bankSummary = asMap(beposoftSummary['bank_summary']);
    final todayData = asMap(bankSummary['today_data']);
    final monthData = asMap(bankSummary['current_month_data']);
    final todayBank = asMap(todayData['with_internal_transfer']);
    final monthBank = asMap(monthData['with_internal_transfer']);

    final todayCredit = asDouble(todayBank['credit']);
    final todayDebit = asDouble(todayBank['debit']);
    final monthCredit = asDouble(monthBank['credit']);
    final monthDebit = asDouble(monthBank['debit']);

    String formatAmount(double value) {
      final absolute = value.abs();
      final sign = value < 0 ? '-' : '';
      if (absolute >= 10000000) {
        return '$sign₹${(absolute / 10000000).toStringAsFixed(2)} Cr';
      }
      if (absolute >= 100000) {
        return '$sign₹${(absolute / 100000).toStringAsFixed(2)} L';
      }
      if (absolute >= 1000) {
        return '$sign₹${(absolute / 1000).toStringAsFixed(2)}K';
      }
      return '$sign₹${absolute.toStringAsFixed(2)}';
    }

    // Identical to the CEO dashboard's _buildDashboardLineItem.
    Widget financeLine(String title, double value) => Container(
          width: double.infinity,
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.22)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.88),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                formatAmount(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => FinancialReport()),
          );
        },
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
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
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Finance',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const SizedBox(height: 5),
                if (isFinanceLoading && beposoftSummary.isEmpty)
                  const Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                else if (financeError != null && beposoftSummary.isEmpty)
                  Expanded(
                    child: Center(
                      child: TextButton(
                        onPressed: fetchBeposoftSummary,
                        child: const Text(
                          'Retry finance',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  )
                else ...[
                  Container(
                    width: double.infinity,
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.35),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'TCB - ${formatAmount(asDouble(todayBank['closing_balance']))}',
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
                  Expanded(
                    child: SingleChildScrollView(
                      primary: false,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          financeLine('TCT', todayCredit),
                          const SizedBox(height: 6),
                          financeLine('TDT', todayDebit),
                          const SizedBox(height: 6),
                          financeLine('DAC', todayCredit - todayDebit),
                          const SizedBox(height: 6),
                          financeLine('MCT', monthCredit),
                          const SizedBox(height: 6),
                          financeLine('MDT', monthDebit),
                          const SizedBox(height: 6),
                          financeLine('MAC', monthCredit - monthDebit),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Purchase and GST dashboard shortcuts.
  Widget _buildPurchaseGridCard() {
    return _buildShortcutGridCard(
      title: 'Purchase',
      icon: Icons.shopping_cart_outlined,
      children: [
        _buildShortcutOption(
          label: 'PO - Local',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AllLocalPurchaseOrderScreen(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildShortcutOption(
          label: 'PO - Internal',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Product_List(),
            ),
          ),
        ),
      ],
    );
  }

  // GST card: aggregate the API's order rows by company for each period.
  Future<Map<String, Map<String, dynamic>>> _loadGstCompanyTotals(
    String token,
    DateTime start,
    DateTime end,
  ) async {
    final uri = Uri.parse('$api/api/orders/tax/report/').replace(
      queryParameters: {
        'start_date': DateFormat('yyyy-MM-dd').format(start),
        'end_date': DateFormat('yyyy-MM-dd').format(end),
      },
    );
    final response = await http.get(uri, headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Unable to load GST (${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map ||
        decoded['status'] != 'success' ||
        decoded['data'] is! List) {
      throw const FormatException('Invalid GST report response.');
    }
    // Do not silently display partial totals if pagination is introduced.
    if (decoded['next'] != null && decoded['next'].toString().isNotEmpty) {
      throw const FormatException('GST report requires all order rows.');
    }
    final totals = <String, Map<String, dynamic>>{};
    for (final raw in decoded['data'] as List) {
      if (raw is! Map) {
        throw const FormatException('Invalid GST order row.');
      }
      final name = raw['company_name']?.toString().trim() ?? '';
      final key = raw['company_id']?.toString() ?? 'name:$name';
      final entry = totals.putIfAbsent(
          key,
          () => {
                'name': name.isEmpty ? 'Unnamed company' : name,
                'net': 0.0,
                'gst': 0.0,
                'without_tax': 0.0,
              });
      entry['net'] = (entry['net'] as double) + _asDouble(raw['net_amount']);
      entry['gst'] = (entry['gst'] as double) + _asDouble(raw['tax_amount']);
      entry['without_tax'] = (entry['without_tax'] as double) +
          _asDouble(raw['amount_before_tax']);
    }
    return totals;
  }

  Future<void> _fetchGstCardData() async {
    if (!mounted) return;
    final version = ++_gstRequestVersion;
    setState(() {
      _gstLoading = true;
      _gstError = null;
    });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please log in again to view GST.');
      }
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final monthStart = DateTime(now.year, now.month, 1);
      final results = await Future.wait([
        _loadGstCompanyTotals(token, today, today),
        _loadGstCompanyTotals(token, monthStart, today),
      ]);
      if (!mounted || version != _gstRequestVersion) return;
      setState(() {
        _gstTodayByCompany = results[0];
        _gstMonthByCompany = results[1];
      });
    } catch (error) {
      if (mounted && version == _gstRequestVersion) {
        setState(() => _gstError = error.toString());
      }
    } finally {
      if (mounted && version == _gstRequestVersion) {
        setState(() => _gstLoading = false);
      }
    }
  }

  Widget _buildGstGridCard() {
    final selected = _gstShowMonth ? _gstMonthByCompany : _gstTodayByCompany;
    // Include companies with no orders in the selected period as zero totals.
    final names = <String, String>{};
    for (final item in company) {
      names[item['id'].toString()] =
          item['name']?.toString() ?? 'Unnamed company';
    }
    for (final entry in _gstMonthByCompany.entries) {
      names[entry.key] = entry.value['name'].toString();
    }
    for (final entry in _gstTodayByCompany.entries) {
      names[entry.key] = entry.value['name'].toString();
    }
    names.removeWhere((_, name) => name.trim().toLowerCase() == 'test company');
    final keys = names.keys.toList()
      ..sort((a, b) => names[a]!.compareTo(names[b]!));

    Widget periodButton(String label, bool month) {
      final active = _gstShowMonth == month;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _gstShowMonth = month),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.white.withOpacity(.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active ? const Color(0xFF2C74FF) : Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    Widget amountLine(String label, dynamic value) {
      return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                )),
            Text(
              _currency.format(_asDouble(value)),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: null,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2C74FF).withOpacity(.28),
                blurRadius: 12,
                spreadRadius: 1,
                offset: const Offset(0, 6),
              )
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(
                      child: Text('GST',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ))),
                  InkWell(
                    onTap: _gstLoading ? null : _fetchGstCardData,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.refresh_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ]),
                const SizedBox(height: 5),
                Row(children: [
                  periodButton('Today', false),
                  const SizedBox(width: 5),
                  periodButton('This month', true),
                ]),
                const SizedBox(height: 6),
                Expanded(
                  child: _gstLoading
                      ? const Center(
                          child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        ))
                      : _gstError != null
                          ? SingleChildScrollView(
                              child: Column(children: [
                              Text(_gstError!,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 11)),
                              TextButton(
                                onPressed: _fetchGstCardData,
                                child: const Text('Retry',
                                    style: TextStyle(color: Colors.white)),
                              ),
                            ]))
                          : keys.isEmpty
                              ? const Center(
                                  child: Text('No company data',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 11)))
                              : ListView.separated(
                                  primary: false,
                                  padding: EdgeInsets.zero,
                                  itemCount: keys.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final key = keys[index];
                                    final totals = selected[key];
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        if (key.startsWith('name:')) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'Company ID is missing. Please refresh the report.')),
                                          );
                                          return;
                                        }
                                        final now = DateTime.now();
                                        final today = DateTime(
                                            now.year, now.month, now.day);
                                        Navigator.of(context)
                                            .push(MaterialPageRoute(
                                          builder: (_) => CompanyGstReportPage(
                                            companyId: key,
                                            companyName: names[key]!,
                                            initialStartDate: _gstShowMonth
                                                ? DateTime(
                                                    today.year, today.month, 1)
                                                : today,
                                            initialEndDate: today,
                                          ),
                                        ));
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(.14),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: Colors.white
                                                  .withOpacity(.22)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(names[key]!,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                )),
                                            amountLine('Total Order amount',
                                                totals?['net']),
                                            amountLine(
                                                'Total GST', totals?['gst']),
                                            amountLine(
                                                'Total amount without tax',
                                                totals?['without_tax']),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShortcutGridCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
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
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white.withOpacity(0.22)),
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildShortcutOption({
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withOpacity(0.14),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.22)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Colors.white, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGridItem(IconData icon, String title, [int? count]) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isVerySmallPhone = constraints.maxWidth < 160;

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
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
            padding: EdgeInsets.all(isVerySmallPhone ? 10 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isVerySmallPhone ? 11.5 : 13,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: isVerySmallPhone ? 32 : 34,
                      height: isVerySmallPhone ? 32 : 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.22),
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: isVerySmallPhone ? 18 : 19,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: isVerySmallPhone ? 10 : 12,
                        vertical: isVerySmallPhone ? 8 : 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.11),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.24),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                (count ?? 0).toString(),
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isVerySmallPhone ? 17 : 20,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                ),
                              ),
                            ),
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
      },
    );
  }

  // Companies are displayed directly in the dashboard card. Selecting a
  // company opens its finance report without an intermediate list screen.
  int _asInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  double _asDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is int) return v.toDouble();
    if (v is double) return v;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }

  Map<String, dynamic> _asMap(dynamic v) {
    if (v == null) return {};
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return {};
  }

  String _formatDashboardAmount(dynamic value) {
    final double amount = _asDouble(value);
    final double absAmount = amount.abs();
    final String sign = amount < 0 ? "-" : "";

    if (absAmount >= 10000000) {
      return "$sign₹${(absAmount / 10000000).toStringAsFixed(2)} Cr";
    }

    if (absAmount >= 100000) {
      return "$sign₹${(absAmount / 100000).toStringAsFixed(2)} L";
    }

    if (absAmount >= 1000) {
      return "$sign₹${(absAmount / 1000).toStringAsFixed(2)}K";
    }

    return "$sign${_currency.format(absAmount)}";
  }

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

  Widget _buildDashboardCard({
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

  Future<void> fetchOrdersSummaryFamilyData() async {
    try {
      final token = await getTokenFromPrefs();
      if (token == null) return;

      final response = await http.get(
        Uri.parse('$api/api/orders/summary/family/data/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);

        if (!mounted) return;
        setState(() {
          productsData = parsed['overall'] ?? {};
        });
      }
    } catch (e) {
      // optional print
      // print("fetchOrdersSummaryFamilyData error: $e");
    }
  }

  Future<void> getdgm() async {
    final token = await getTokenFromPrefs();

    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() {
        dgmLoading = false;

        todayTotalOrders = 0;
        todayTotalOrderAmount = 0.0;

        monthTotalOrders = 0;
        monthTotalOrderAmount = 0.0;

        monthTotalParcelAmount = 0.0;
        monthTotalWeight = 0.0;
        monthAverage = 0.0;

        dgmTodayRows = [];
        dgmTodaySummary = {};
        dgmCurrentMonthSummary = {};
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      dgmLoading = true;
    });

    try {
      final response = await http.get(
        Uri.parse('$api/api/warehouse/get/summary/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        final Map<String, dynamic> todaySummary =
            decoded['today_summary'] is Map
                ? Map<String, dynamic>.from(decoded['today_summary'])
                : {};

        final Map<String, dynamic> currentMonthSummary =
            decoded['current_month_summary'] is Map
                ? Map<String, dynamic>.from(decoded['current_month_summary'])
                : {};

        final Map<String, dynamic> data = decoded['data'] is Map
            ? Map<String, dynamic>.from(decoded['data'])
            : {};

        final List<Map<String, dynamic>> todayRows = [];

        data.forEach((serviceName, serviceValue) {
          final Map<String, dynamic> serviceMap = serviceValue is Map
              ? Map<String, dynamic>.from(serviceValue)
              : {};

          final Map<String, dynamic> today = serviceMap['today'] is Map
              ? Map<String, dynamic>.from(serviceMap['today'])
              : {};

          final int boxes = _asInt(today['total_boxes']);

          if (boxes > 0) {
            todayRows.add({
              'service': serviceName.toString(),
              'boxes': boxes,
              'orders': _asInt(today['total_orders']),
              'actual_weight': _asDouble(today['total_actual_weight_kg']),
              'post_office_weight': _asDouble(
                today['total_weight_field_kg'] ?? today['total_weight_field'],
              ),
              'volume': _asDouble(today['total_volume']),
              'parcel_amount': _asDouble(today['total_parcel_amount']),
              'average': _asDouble(today['average']),
            });
          }
        });

        todayRows.sort(
          (a, b) => a['service'].toString().compareTo(
                b['service'].toString(),
              ),
        );

        if (!mounted) return;
        setState(() {
          dgmTodaySummary = todaySummary;
          dgmCurrentMonthSummary = currentMonthSummary;
          dgmTodayRows = todayRows;

          todayTotalOrders = _asInt(todaySummary['total_orders']);
          todayTotalOrderAmount = _asDouble(todaySummary['total_order_amount']);

          monthTotalOrders = _asInt(currentMonthSummary['total_orders']);
          monthTotalOrderAmount =
              _asDouble(currentMonthSummary['total_order_amount']);

          monthTotalParcelAmount =
              _asDouble(currentMonthSummary['total_parcel_amount']);

          monthTotalWeight = _asDouble(
            currentMonthSummary['total_weight_field_kg'] ??
                currentMonthSummary['total_weight_field'],
          );

          monthAverage = _asDouble(currentMonthSummary['average']);

          dgmLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          dgmLoading = false;

          todayTotalOrders = 0;
          todayTotalOrderAmount = 0.0;

          monthTotalOrders = 0;
          monthTotalOrderAmount = 0.0;

          monthTotalParcelAmount = 0.0;
          monthTotalWeight = 0.0;
          monthAverage = 0.0;

          dgmTodayRows = [];
          dgmTodaySummary = {};
          dgmCurrentMonthSummary = {};
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        dgmLoading = false;

        todayTotalOrders = 0;
        todayTotalOrderAmount = 0.0;

        monthTotalOrders = 0;
        monthTotalOrderAmount = 0.0;

        monthTotalParcelAmount = 0.0;
        monthTotalWeight = 0.0;
        monthAverage = 0.0;

        dgmTodayRows = [];
        dgmTodaySummary = {};
        dgmCurrentMonthSummary = {};
      });

      print("DGM SUMMARY ERROR: $e");
    }
  }

  Widget _buildSalesGridCard() {
    final paymentSummary = _asMap(productsData?['payment_status_summary']);
    final todayPayment = _asMap(paymentSummary['today']);
    final monthPayment = _asMap(paymentSummary['month']);
    final todayPaid = _asMap(todayPayment['paid']);
    final todayCod = _asMap(todayPayment['COD']);
    final monthPaid = _asMap(monthPayment['paid']);
    final monthCod = _asMap(monthPayment['COD']);
    return _buildDashboardCard(
      title: "Sales",
      value:
          "M.Total- ${_formatDashboardAmount(productsData?['month_total_amount'])}",
      greenValueTab: true,
      lines: [
        "MT. Invoices: ${_asInt(productsData?['month_count'])}",
        "T Paid: ${_asInt(todayPaid['count'])} | ${_formatDashboardAmount(todayPaid['total'])}",
        "T. COD: ${_asInt(todayCod['count'])} | ${_formatDashboardAmount(todayCod['total'])}",
        "M. Paid: ${_asInt(monthPaid['count'])} | ${_formatDashboardAmount(monthPaid['total'])}",
        "M. COD: ${_asInt(monthCod['count'])} | ${_formatDashboardAmount(monthCod['total'])}",
      ],
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => FamilyDateSummaryPage()),
        );
      },
    );
  }

  Widget _buildLogisticsGridCard() {
    final dgmWeightFieldKg =
        _asDouble(dgmCurrentMonthSummary['total_weight_field_kg']);
    return _buildDashboardCard(
      title: "Logistics (DGM)",
      value: dgmLoading
          ? "Loading..."
          : _formatDashboardAmount(monthTotalOrderAmount),
      greenValueTab: true,
      lines: [
        dgmLoading
            ? "Today Invoices: Loading..."
            : "Today INV: $todayTotalOrders",
        dgmLoading
            ? "Today Amount: Loading..."
            : "T.Amount: ${_formatDashboardAmount(
                todayTotalOrderAmount,
              )}",
        dgmLoading
            ? "Today Weight: Loading..."
            : "T.Weight: ${_asDouble(
                dgmTodaySummary['total_weight_field_kg'],
              ).toStringAsFixed(3)} kg",
        dgmLoading
            ? "Month Invoices: Loading..."
            : "Month INV: $monthTotalOrders",
        dgmLoading
            ? "Month Amount: Loading..."
            : "M.Amount: ${_formatDashboardAmount(
                monthTotalOrderAmount,
              )}",
        dgmLoading
            ? "Weight: Loading..."
            : "M.Weight: ${dgmWeightFieldKg.toStringAsFixed(3)} kg",
        dgmLoading
            ? "PO Amount: Loading..."
            : "PO Amount: ${_formatDashboardAmount(
                monthTotalParcelAmount,
              )}",
        dgmLoading
            ? "Avg: Loading..."
            : "Avg: ₹${monthAverage.toStringAsFixed(2)}/kg",
      ],
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => daily_goods_movementt(),
          ),
        );
      },
    );
  }

  Future<void> fetchMyAttendanceDetails() async {
    if (!mounted || _attendanceRequestBusy) return;
    _attendanceRequestBusy = true;
    setState(() {
      isMyAttendanceLoading = true;
      myAttendanceFailed = false;
    });
    try {
      final token = await getTokenFromPrefs();
      if (token == null || token.trim().isEmpty)
        throw Exception('Login required');
      final response = await http.get(
        Uri.parse('$api/api/staff/attendance/my/details/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json'
        },
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200)
        throw Exception('Attendance request failed');
      final decoded = jsonDecode(response.body);
      if (decoded is! Map ||
          decoded['status'] != 'success' ||
          decoded['data'] is! List) {
        throw Exception('Invalid attendance response');
      }
      final statuses = <String, String>{};
      final newestIds = <String, int>{};
      for (final row in decoded['data'] as List) {
        if (row is! Map) throw Exception('Invalid attendance record');
        final date =
            DateTime.tryParse(row['attendance_date']?.toString() ?? '');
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
            Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 3),
            Text(label,
                style: const TextStyle(color: Colors.black87, fontSize: 7)),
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
            await Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => StaffSelfAttendanceScreen(),
                ));
            if (!mounted) return;
            await fetchMyAttendanceDetails();
          },
          child: LayoutBuilder(builder: (context, constraints) {
            // A minimum design canvas keeps every label and all six calendar
            // rows inside the card, including on narrow screens.
            final designWidth =
                constraints.maxWidth < 220 ? 220.0 : constraints.maxWidth;
            final designHeight =
                constraints.maxHeight < 280 ? 280.0 : constraints.maxHeight;
            return FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: designWidth,
                height: designHeight,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('$month Attendance',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800)))),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                            color: const Color(0xFFBFDDFB),
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(month,
                            style: const TextStyle(
                                color: Color(0xFF154776),
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                      ),
                    ]),
                    const SizedBox(height: 7),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                            'Attendance tracking • ${DateFormat('MMMM yyyy').format(now)}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w500))),
                    const SizedBox(height: 10),
                    Expanded(
                        child: Container(
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.12),
                                blurRadius: 8,
                                offset: const Offset(0, 3))
                          ]),
                      padding: const EdgeInsets.all(8),
                      child: Column(children: [
                        const SizedBox(height: 5),
                        Row(
                            children: [
                          'Mon',
                          'Tue',
                          'Wed',
                          'Thu',
                          'Fri',
                          'Sat',
                          'Sun'
                        ]
                                .map((day) => Expanded(
                                    child: Center(
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(day,
                                                style: const TextStyle(
                                                    color: Color(0xFF355A7A),
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.w700))))))
                                .toList()),
                        const SizedBox(height: 10),
                        Expanded(
                            child: isMyAttendanceLoading
                                ? const Center(
                                    child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2)))
                                : myAttendanceFailed
                                    ? Center(
                                        child: TextButton(
                                            onPressed: fetchMyAttendanceDetails,
                                            child:
                                                const Text('Retry attendance')))
                                    : Column(
                                        children: List.generate(
                                            rows,
                                            (week) => Expanded(
                                                  child: Row(
                                                      children: List.generate(7,
                                                          (column) {
                                                    final day = week * 7 +
                                                        column -
                                                        offset +
                                                        1;
                                                    final valid =
                                                        day >= 1 && day <= days;
                                                    final date = DateTime(
                                                        now.year,
                                                        now.month,
                                                        day);
                                                    final status = valid
                                                        ? myAttendanceByDate[
                                                            DateFormat(
                                                                    'yyyy-MM-dd')
                                                                .format(date)]
                                                        : null;
                                                    final today =
                                                        valid && day == now.day;
                                                    final absent =
                                                        status == 'absent';
                                                    final sunday = valid &&
                                                        date.weekday ==
                                                            DateTime.sunday;
                                                    final saturday = valid &&
                                                        date.weekday ==
                                                            DateTime.saturday;
                                                    final background = !valid
                                                        ? const Color(
                                                            0xFFF8F8F8)
                                                        : today
                                                            ? pink
                                                            : absent
                                                                ? Colors.black
                                                                : sunday
                                                                    ? sundayBlue
                                                                    : saturday
                                                                        ? saturdayBlue
                                                                        : Colors
                                                                            .white;
                                                    final foreground = today ||
                                                            absent ||
                                                            sunday
                                                        ? Colors.white
                                                        : saturday
                                                            ? sundayBlue
                                                            : Colors.black;
                                                    return Expanded(
                                                        child: Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              2),
                                                      child: Tooltip(
                                                        message: valid
                                                            ? '${DateFormat('dd MMM yyyy').format(date)}: ${status ?? 'No attendance record'}'
                                                            : '',
                                                        child: Container(
                                                          width:
                                                              double.infinity,
                                                          height:
                                                              double.infinity,
                                                          alignment:
                                                              Alignment.center,
                                                          decoration: BoxDecoration(
                                                              color: background,
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          7),
                                                              border: Border.all(
                                                                  color: const Color(
                                                                      0xFFF0F0F0),
                                                                  width: 0.5),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                    color: Colors
                                                                        .black
                                                                        .withOpacity(valid
                                                                            ? 0.14
                                                                            : 0.04),
                                                                    blurRadius:
                                                                        3,
                                                                    offset:
                                                                        const Offset(
                                                                            0,
                                                                            2))
                                                              ]),
                                                          child: valid
                                                              ? FittedBox(
                                                                  fit: BoxFit
                                                                      .scaleDown,
                                                                  child: Padding(
                                                                      padding:
                                                                          const EdgeInsets
                                                                              .all(
                                                                              2),
                                                                      child: Text(
                                                                          '$day',
                                                                          style: TextStyle(
                                                                              color: foreground,
                                                                              fontSize: 17,
                                                                              fontWeight: FontWeight.w800))))
                                                              : null,
                                                        ),
                                                      ),
                                                    ));
                                                  })),
                                                )))),
                        const SizedBox(height: 12),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(children: [
                              legend(Colors.black, 'Absent'),
                              const SizedBox(width: 9),
                              legend(pink, 'Today'),
                              const SizedBox(width: 9),
                              legend(saturdayBlue, 'Saturday'),
                              const SizedBox(width: 9),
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

  Widget _buildCompanyGridCard() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 160;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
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
            padding: EdgeInsets.all(compact ? 10 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Company',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      width: compact ? 32 : 34,
                      height: compact ? 32 : 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.22),
                        ),
                      ),
                      child: const Icon(
                        Icons.business_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: isCompanyLoading && company.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : companyError != null && company.isEmpty
                          ? Center(
                              child: TextButton(
                                onPressed: getcompany,
                                child: const Text(
                                  'Retry loading companies',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            )
                          : company.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No companies found',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                )
                              : ListView.separated(
                                  padding: EdgeInsets.zero,
                                  physics: const ClampingScrollPhysics(),
                                  itemCount: company.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 5),
                                  itemBuilder: (context, index) {
                                    final item = company[index];
                                    final id = int.tryParse(
                                      item['id']?.toString() ?? '',
                                    );
                                    final name = item['name']?.toString() ??
                                        'Unnamed company';
                                    return Material(
                                      color: Colors.white.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: id == null
                                            ? null
                                            : () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        CompanyFinanceReportPage(
                                                      companyId: id,
                                                      companyName: name,
                                                    ),
                                                  ),
                                                ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize:
                                                        compact ? 10 : 10.5,
                                                    height: 1.2,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 3),
                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                color: Colors.white,
                                                size: 17,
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
      },
    );
  }
}

// ============================================================
// COMPANY FINANCE - COMPANY SELECTION
// ============================================================
class CompanyFinanceListPage extends StatefulWidget {
  final List<Map<String, dynamic>> initialCompanies;

  const CompanyFinanceListPage({
    Key? key,
    required this.initialCompanies,
  }) : super(key: key);

  @override
  State<CompanyFinanceListPage> createState() => _CompanyFinanceListPageState();
}

class _CompanyFinanceListPageState extends State<CompanyFinanceListPage> {
  late List<Map<String, dynamic>> companies;
  bool loading = false;
  String? error;
  String search = '';
  final searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    companies = List<Map<String, dynamic>>.from(widget.initialCompanies);
    _fetchCompanies();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchCompanies() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please log in again.');
      }
      final response = await http.get(
        Uri.parse('$api/api/company/data/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw Exception('Unable to load companies (${response.statusCode}).');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['data'] is! List) {
        throw const FormatException('Invalid company response.');
      }
      final items = <Map<String, dynamic>>[];
      for (final raw in decoded['data'] as List) {
        if (raw is Map &&
            raw['id'] != null &&
            raw['name']?.toString().trim().toLowerCase() != 'test company') {
          items.add({
            'id': raw['id'],
            'name': raw['name']?.toString() ?? 'Unnamed company',
          });
        }
      }
      if (!mounted) return;
      setState(() => companies = items);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = companies
        .where(
          (c) => (c['name']?.toString() ?? '')
              .toLowerCase()
              .contains(search.toLowerCase()),
        )
        .toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      appBar: AppBar(
        title: const Text('Company',
            style: TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17345C),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh companies',
            onPressed: loading ? null : _fetchCompanies,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchCompanies,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF56AFFF), Color(0xFF2C74FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2C74FF).withOpacity(.20),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  )
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_rounded,
                      color: Colors.white, size: 36),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Company Finance',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 5),
                      Text(
                          '${companies.length} companies • Select to view bank balances',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12.5)),
                    ],
                  )),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: searchController,
              onChanged: (value) => setState(() => search = value),
              decoration: InputDecoration(
                hintText: 'Search company',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: search.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          searchController.clear();
                          setState(() => search = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(color: Color(0xFF2C74FF)),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: _FinanceMessage(
                  message: error!,
                  onRetry: _fetchCompanies,
                ),
              ),
            if (!loading && error == null && filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: Text('No companies found.')),
              ),
            const SizedBox(height: 12),
            ...filtered.map((c) {
              final id = int.tryParse(c['id'].toString());
              final name = c['name']?.toString() ?? 'Unnamed company';
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(17),
                    onTap: id == null
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => CompanyFinanceReportPage(
                                        companyId: id,
                                        companyName: name,
                                      )),
                            ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 17),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.business_rounded,
                              color: Color(0xFF2C74FF)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF17345C),
                                ))),
                        const Icon(Icons.chevron_right_rounded,
                            color: Color(0xFF2C74FF)),
                      ]),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// COMPANY FINANCE - DATE-RANGE BANK REPORT
// ============================================================
class CompanyFinanceReportPage extends StatefulWidget {
  final int companyId;
  final String companyName;

  const CompanyFinanceReportPage({
    Key? key,
    required this.companyId,
    required this.companyName,
  }) : super(key: key);

  @override
  State<CompanyFinanceReportPage> createState() =>
      _CompanyFinanceReportPageState();
}

class _CompanyFinanceReportPageState extends State<CompanyFinanceReportPage> {
  static const Color blue = Color(0xFF2C74FF);
  static const Color navy = Color(0xFF17345C);
  late DateTime startDate;
  late DateTime endDate;
  Map<String, dynamic>? report;
  String? error;
  bool loading = true;
  int requestVersion = 0;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    startDate = DateTime(today.year, today.month, today.day);
    endDate = startDate;
    _fetchReport();
  }

  @override
  void dispose() {
    requestVersion++;
    super.dispose();
  }

  String _apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  String _displayDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

  String _money(dynamic raw) {
    final text = raw?.toString() ?? '0';
    final negative = text.trim().startsWith('-');
    final cleaned = text.replaceAll(',', '').replaceAll('₹', '').trim();
    final unsigned = cleaned.startsWith('-') ? cleaned.substring(1) : cleaned;
    final pieces = unsigned.split('.');
    final digits = pieces.first.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '₹0.00';
    final fraction = pieces.length > 1
        ? (pieces[1].replaceAll(RegExp(r'[^0-9]'), '') + '00').substring(0, 2)
        : '00';
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 &&
          (remaining == 3 || (remaining > 3 && (remaining - 3) % 2 == 0))) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}₹${buffer.toString()}.$fraction';
  }

  Future<void> _fetchReport() async {
    final version = ++requestVersion;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please log in again to view this report.');
      }
      final uri = Uri.parse(
        '$api/api/finance/report/company/wise/${widget.companyId}/',
      ).replace(queryParameters: {
        'start_date': _apiDate(startDate),
        'end_date': _apiDate(endDate),
      });
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      }).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception(
            'Unable to load finance report (${response.statusCode}).');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map ||
          decoded['status'] != 'success' ||
          decoded['data'] is! Map) {
        throw const FormatException('Invalid finance report response.');
      }
      final data = Map<String, dynamic>.from(decoded['data'] as Map);
      if (data['banks'] is! List) {
        throw const FormatException(
            'Bank details are missing from the report.');
      }
      if (!mounted || version != requestVersion) return;
      setState(() => report = Map<String, dynamic>.from(decoded));
    } catch (e) {
      if (mounted && version == requestVersion) {
        setState(() => error = e.toString());
      }
    } finally {
      if (mounted && version == requestVersion) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> _selectDateRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: startDate, end: endDate),
      helpText: 'Select finance report period',
      saveText: 'APPLY',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: blue),
        ),
        child: child!,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      startDate = selected.start;
      endDate = selected.end;
    });
    await _fetchReport();
  }

  Widget _metric(
    String label,
    dynamic value,
    IconData icon, {
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7EDF7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: color ?? blue, size: 19),
          const SizedBox(width: 6),
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ))),
        ]),
        const SizedBox(height: 13),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_money(value),
              style: TextStyle(
                fontSize: 19,
                color: color ?? navy,
                fontWeight: FontWeight.w800,
              )),
        ),
      ]),
    );
  }

  Widget _bankCard(Map<String, dynamic> bank) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7EDF7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.account_balance_rounded, color: blue),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Text(bank['name']?.toString() ?? 'Unnamed bank',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: navy))),
        ]),
        const SizedBox(height: 15),
        const Divider(height: 1),
        const SizedBox(height: 13),
        _bankLine('Opening Balance', bank['opening_balance']),
        _bankLine('Credit', bank['credit'],
            valueColor: const Color(0xFF15803D)),
        _bankLine('Debit', bank['debit'], valueColor: const Color(0xFFDC2626)),
        const Divider(height: 17),
        _bankLine('Closing Balance', bank['closing_balance'], bold: true),
      ]),
    );
  }

  Widget _bankLine(String label, dynamic amount,
      {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style: TextStyle(
                  color: bold ? navy : const Color(0xFF64748B),
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 13,
                ))),
        Flexible(
            child: Text(_money(amount),
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    color: valueColor ?? navy,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w700))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = report?['data'] is Map
        ? Map<String, dynamic>.from(report!['data'] as Map)
        : <String, dynamic>{};
    final banks = data['banks'] is List
        ? (data['banks'] as List)
            .whereType<Map>()
            .map(
              (item) => Map<String, dynamic>.from(item),
            )
            .toList()
        : <Map<String, dynamic>>[];

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: const Text('Company Finance',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Select date range',
            onPressed: _selectDateRange,
            icon: const Icon(Icons.date_range_rounded, color: blue),
          ),
          IconButton(
            tooltip: 'Refresh report',
            onPressed: loading ? null : _fetchReport,
            icon: const Icon(Icons.refresh_rounded, color: blue),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchReport,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF56AFFF), blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: blue.withOpacity(.22),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  )
                ],
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('COMPANY FINANCIAL OVERVIEW',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        )),
                    const SizedBox(height: 10),
                    Text(data['company_name']?.toString() ?? widget.companyName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.13),
                        borderRadius: BorderRadius.circular(13),
                        border:
                            Border.all(color: Colors.white.withOpacity(.23)),
                      ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Closing Balance',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                )),
                            const SizedBox(height: 5),
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                    loading && report == null
                                        ? 'Loading...'
                                        : _money(data['closing_balance']),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 29,
                                        fontWeight: FontWeight.w900))),
                          ]),
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      const Icon(Icons.account_balance_rounded,
                          color: Colors.white, size: 17),
                      const SizedBox(width: 7),
                      Text('${data['total_banks'] ?? banks.length} Banks',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ]),
                  ]),
            ),
            const SizedBox(height: 15),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              child: InkWell(
                onTap: _selectDateRange,
                borderRadius: BorderRadius.circular(15),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Icon(Icons.calendar_month_rounded, color: blue),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Report Period',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11,
                            )),
                        const SizedBox(height: 3),
                        Text(
                            '${_displayDate(startDate)}  –  ${_displayDate(endDate)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: navy,
                                fontSize: 13)),
                      ],
                    )),
                    const Icon(Icons.tune_rounded, color: blue),
                  ]),
                ),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: LinearProgressIndicator(color: blue),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _FinanceMessage(message: error!, onRetry: _fetchReport),
              ),
            if (report != null) ...[
              const SizedBox(height: 21),
              const Text('Balance Summary',
                  style: TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, constraints) {
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  SizedBox(
                      width: width,
                      child: _metric('Opening Balance', data['opening_balance'],
                          Icons.account_balance_wallet_outlined)),
                  SizedBox(
                      width: width,
                      child: _metric(
                          'Credit', data['credit'], Icons.south_west_rounded,
                          color: const Color(0xFF15803D))),
                  SizedBox(
                      width: width,
                      child: _metric(
                          'Debit', data['debit'], Icons.north_east_rounded,
                          color: const Color(0xFFDC2626))),
                  SizedBox(
                      width: width,
                      child: _metric('Closing Balance', data['closing_balance'],
                          Icons.payments_outlined)),
                ]);
              }),
              const SizedBox(height: 25),
              Row(children: [
                const Expanded(
                    child: Text('Bank-wise Breakdown',
                        style: TextStyle(
                          color: navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ))),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${data['total_banks'] ?? banks.length} banks',
                      style: const TextStyle(
                          color: blue, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 13),
              if (banks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child:
                      Center(child: Text('No banks found for this company.')),
                ),
              ...banks.map(_bankCard),
            ],
          ],
        ),
      ),
    );
  }
}

class _FinanceMessage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _FinanceMessage({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(children: [
          const Icon(Icons.error_outline_rounded,
              color: Color(0xFFDC2626), size: 30),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ]),
      );
}

/// Current-month payroll summary for the authenticated dashboard user.
class _DashboardSalaryCard extends StatefulWidget {
  const _DashboardSalaryCard({required this.cardBuilder});

  final Widget Function(
    String title, String value, List<String> lines, VoidCallback onTap,
  ) cardBuilder;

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

  @override
  Widget build(BuildContext context) {
    final title = 'My Salary • ${DateFormat('MMM yyyy').format(_period)}';
    if (_loading) {
      return widget.cardBuilder(title, 'Loading…',
        ['Fetching current month salary'], () { _openDetails(); });
    }
    if (_error != null) {
      return widget.cardBuilder(title, 'Unavailable',
        ['Could not load salary', 'Tap card to retry'], () { _load(); });
    }
    if (_salary == null) {
      return widget.cardBuilder(title, 'Not available',
        ['No salary record this month', 'Tap to view previous months'],
        () { _openDetails(); });
    }
    return widget.cardBuilder(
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
