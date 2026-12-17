import 'package:beposoft/pages/ACCOUNTS/my_monthly_salary_page.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:beposoft/pages/ACCOUNTS/add_self_attendance.dart';
import 'package:beposoft/pages/ACCOUNTS/mailboxpage..dart';
import 'package:beposoft/pages/ACCOUNTS/order_products.dart';
import 'package:beposoft/pages/ADMIN/localpurchaseorderscreen.dart';
import 'package:beposoft/pages/ADMIN/manager_leave_requestpage.dart';
import 'package:beposoft/pages/BDO/EmployeeLeaveFormPage%20.dart';
import 'package:beposoft/pages/MARKETING/bepocart_new_order_list.dart';
import 'package:beposoft/pages/auth_status_checker.dart';
import 'package:beposoft/pages/ACCOUNTS/Bulk_Bepocart_Orders.dart';
import 'package:beposoft/pages/ACCOUNTS/Today_shipped_orders.dart';
import 'package:beposoft/pages/ACCOUNTS/add_EMI.dart';
import 'package:beposoft/pages/ACCOUNTS/add_category.dart';
import 'package:beposoft/pages/ACCOUNTS/add_purpose_of_payment.dart';
import 'package:beposoft/pages/ACCOUNTS/add_services.dart';
import 'package:beposoft/pages/ACCOUNTS/add_warehouse.dart';
import 'package:beposoft/pages/ACCOUNTS/assetmanagement.dart';
import 'package:beposoft/pages/ACCOUNTS/assetmanegment2.dart';
import 'package:beposoft/pages/ACCOUNTS/bulk_customer_upload.dart';
// import 'package:beposoft/pages/ACCOUNTS/call_log.dart';
import 'package:beposoft/pages/ACCOUNTS/graph.dart';
import 'package:beposoft/pages/ACCOUNTS/grv_list.dart';
import 'package:beposoft/pages/ACCOUNTS/order_list.dart';
import 'package:beposoft/pages/ACCOUNTS/performa_invoice_list.dart';
import 'package:beposoft/pages/ACCOUNTS/todays_orders_list.dart';
import 'package:beposoft/pages/ACCOUNTS/uploadbulkorders.dart';
import 'package:beposoft/pages/ADMIN/add_attendance.dart';
import 'package:beposoft/pages/ADMIN/add_team_staff.dart';
import 'package:beposoft/pages/MARKETING/upload_excel_bepocart_orders.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_order_view.dart';
import 'package:beposoft/pages/WAREHOUSE/warehouse_product_approval.dart';
import 'package:beposoft/pages/logout_hekper.dart';
import 'package:intl/intl.dart';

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

class marketing_dashboard extends StatefulWidget {
  @override
  State<marketing_dashboard> createState() => _marketing_dashboardState();
}

class _marketing_dashboardState extends State<marketing_dashboard>
    with WidgetsBindingObserver {
  Map<String, String> myAttendanceByDate = {};
  bool isMyAttendanceLoading = true;
  bool myAttendanceFailed = false;
  bool _attendanceRequestBusy = false;

  List<String> statusOptions = ["pending", "approved", "rejected"];
  List<Map<String, dynamic>> grvlist = [];
  List<Map<String, dynamic>> proforma = [];
  List<Map<String, dynamic>> salesReportList = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> filteredOrders = [];
  List<Map<String, dynamic>> shippedOrders = [];
  int inboxMailCount = 0;
  Timer? mailCountTimer;
  String profileImage = '';
  bool isFetchingInboxMailCount = false;

  String? username = '';
  bool isManager = false;

  int myTotalBills = 0;
  double myTotalAmount = 0.0;
  int myInvoiceCreatedBills = 0;
  int myTodaysBills = 0;
  double myTodaysTotalAmount = 0.0;
  bool isMyOrderSummaryLoading = false;

  // BDO-style dashboard search and bottom navigation.
  bool isBottomSearchOpen = false;
  String dashboardSearchQuery = '';
  final TextEditingController dashboardSearchController = TextEditingController();
  final FocusNode dashboardSearchFocusNode = FocusNode();
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _getUsername();
    getGrvList();
    getProfile();
    fetchproformaData();
    getSalesReport();
    fetchOrderData();
    fetchshippedorders();
    fetchInboxMailCount();
    fetchMyOrderSummary();
    fetchMyAttendanceDetails();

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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      checkAppUpdate(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    mailCountTimer?.cancel();
    dashboardSearchController.dispose();
    dashboardSearchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      fetchMyAttendanceDetails();
      fetchInboxMailCount();
      fetchMyOrderSummary();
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

        if (parsed is Map<String, dynamic> &&
            parsed['status'] == 'success') {
          final Map<String, dynamic> allOrders =
              parsed['all_orders'] is Map
                  ? Map<String, dynamic>.from(
                      parsed['all_orders'],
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
        color: Colors.blue,
        borderRadius: BorderRadius.circular(20),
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
                child: _buildSummaryInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : myTotalBills.toString(),
                  'Total Bills',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildSummaryInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : formatCompactAmount(myTotalAmount),
                  'Total Volume',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildSummaryInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : myInvoiceCreatedBills.toString(),
                  'Waiting For Approval',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildSummaryInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : myTodaysBills.toString(),
                  'Today Bills',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildSummaryInfoCard(
                  isMyOrderSummaryLoading
                      ? '...'
                      : formatCompactAmount(myTodaysTotalAmount),
                  'Today Volume',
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

  Widget _buildSummaryInfoCard(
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
                fontSize: 15,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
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

  int approval = 0;
  int confirm = 0;
  int approvalcount = 0;
  int confirmcount = 0;
  int billcount = 0;
  double amountsum = 0;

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
        var productsData = parsed['results'];

        if (productsData != null && productsData is Iterable) {
          List<Map<String, dynamic>> orderList = [];

          DateTime today = DateTime.now();
          String formattedToday = DateFormat('yyyy-MM-dd').format(today);

          int bepocartOrderCount = 0;
          double bepocartTotalAmount = 0.0;

          for (var productData in productsData) {
            // Parse order_date directly
            String rawOrderDate = productData['order_date'] ?? '';
            String formattedOrderDate = rawOrderDate;

            try {
              DateTime parsedOrderDate = DateTime.parse(rawOrderDate);
              formattedOrderDate =
                  DateFormat('yyyy-MM-dd').format(parsedOrderDate);
            } catch (_) {
              // skip invalid date
            }

            String familyName = productData['family_name'] ?? '';

            // Add order to list
            Map<String, dynamic> order = {
              'id': productData['id'],
              'invoice': productData['invoice'],
              'manage_staff': productData['manage_staff'],
              'customer': {
                'id': productData['customer']['id'],
                'name': productData['customer']['name'],
                'address': productData['billing_address']['address'],
              },
              'status': productData['status'],
              'order_date': formattedOrderDate,
              'total_amount': productData['total_amount'],
              'family_name': familyName,
            };

            orderList.add(order);

            // Status counters
            if (productData['status'] == 'Invoice Created') approval++;
            if (productData['status'] == 'Invoice Approved') confirm++;

            // Bepocart + today filter
            if (formattedOrderDate == formattedToday &&
                familyName == 'bepocart') {
              bepocartOrderCount++;
              bepocartTotalAmount +=
                  double.tryParse(productData['total_amount'].toString()) ??
                      0.0;
            }
          }

          // Optional: shipped today
          var shippedOrdersToday = orderList.where((order) {
            return order['status'] == 'Shipped' &&
                order['order_date'] == formattedToday;
          }).toList();

          setState(() {
            orders = orderList;
            filteredOrders = orderList;
            shippedOrders = shippedOrdersToday;

            approvalcount = parsed['invoice_created_count'];
            confirmcount = parsed['invoice_approved_count'];
            billcount = bepocartOrderCount;
            amountsum = bepocartTotalAmount;

            // Print or store Bepocart summary
          });
        }
      }
    } catch (error) {}
  }

  int todayShippedCount = 0;
  int todayOrdersTotalAmount = 0; // Add this to your state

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
        double totalAmount = 0.0;

        for (var orderData in ordersData) {
          String rawOrderDate = orderData['order_date'] ?? "";
          try {
            DateTime parsedOrderDate =
                DateFormat('yyyy-MM-dd').parse(rawOrderDate);
            String formattedOrderDate =
                DateFormat('yyyy-MM-dd').format(parsedOrderDate);

            if (formattedOrderDate == today) {
              // Sum total_amount for today's orders
              totalAmount += (orderData['total_amount'] ?? 0).toDouble();
              if (orderData['status'] == "Shipped") {
                shippedTodayCount++;
              }
            }
          } catch (e) {
            continue;
          }
        }

        setState(() {
          todayShippedCount = shippedTodayCount;
          todayOrdersTotalAmount =
              totalAmount.toInt(); // Store as int, or keep as double if needed
        });
      } else {
        throw Exception("Failed to load order data");
      }
    } catch (error) {
      // Handle error if needed
    }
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(content: Text('An error occurred while fetching data')),
        // );
      });
    } finally {
      setState(() {}); // End loading state
    }
  }

  var totalbills = "0";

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

  // All existing Marketing destinations are retained; only their presentation
  // moves from the old drawer into BDO-style dashboard cards.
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

  List<Map<String, dynamic>> _getMarketingFrontMenuItems() {
    return [
      {
        'title': 'My Attendance',
        'icon': Icons.calendar_month_outlined,
        'groupType': 'myAttendanceCalendar',
        'keywords': 'my attendance calendar present absent month self attendance fingerprint check in',
      },
      {
        'title': 'My Salary',
        'icon': Icons.account_balance_wallet_outlined,
        'groupType': 'myMonthlySalary',
        'keywords': 'salary monthly payroll final deductions leave full day half day paid leave',
      },
      {
        'title': 'Customers',
        'icon': Icons.people_alt_outlined,
        'groupType': 'customers',
        'keywords': 'add customer customers view customers',
      },
      {
        'title': 'Proforma Invoice',
        'icon': Icons.description_outlined,
        'groupType': 'proforma',
        'keywords': 'create proforma invoice view proforma invoice',
      },
      {
        'title': 'Orders',
        'icon': Icons.receipt_long_outlined,
        'groupType': 'orders',
        'keywords': 'create orders bepocart order list',
      },
      {
        'title': 'Bulk Order Creation',
        'icon': Icons.add_shopping_cart_outlined,
        'groupType': 'bulk',
        'keywords': 'bulk order creation excel upload',
      },
      // {
      //   'title': 'Employee Leave Form',
      //   'icon': Icons.event_note_outlined,
      //   'keywords': 'leave application employee leave form',
      // },
      {
        'title': 'Local Purchase Order',
        'icon': Icons.shopping_cart_checkout_rounded,
        'keywords': 'local purchase order po local',
      },
      if (isManager)
        {
          'title': 'Team Management',
          'icon': Icons.groups_outlined,
          'groupType': 'team',
          'keywords': 'add team staff mark attendance approve leave requests',
        },
    ];
  }

  List<Map<String, dynamic>> _getMarketingGroupItems(String groupType) {
    switch (groupType) {
      case 'customers':
        return [
          {'title': 'Add Customer', 'icon': Icons.person_add_alt_1_outlined},
          {'title': 'Customers', 'icon': Icons.people_outline_rounded},
        ];
      case 'proforma':
        return [
          {'title': 'Create Proforma Invoice', 'icon': Icons.note_add_outlined},
          {'title': 'View Proforma Invoice', 'icon': Icons.description_outlined},
        ];
      case 'orders':
        return [
          {'title': 'Create Orders', 'icon': Icons.add_shopping_cart_outlined},
          {'title': 'Bepocart Order List', 'icon': Icons.list_alt_rounded},
        ];
      case 'bulk':
        return [
          {'title': 'Bulk Order Creation', 'icon': Icons.file_upload_outlined},
          {
            'title': 'Bulk Order Creation Excel',
            'icon': Icons.upload_file_outlined,
          },
        ];
      case 'team':
        return [
          {'title': 'Add Team Staff', 'icon': Icons.group_add_outlined},
          {'title': 'Mark Team Attendance', 'icon': Icons.fact_check_outlined},
          {'title': 'Approve Leave Requests', 'icon': Icons.approval_outlined},
        ];
      default:
        return [];
    }
  }

  Future<void> _navigateFromFrontCard(String item) async {
    switch (item) {
      case 'Add Attendance':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => StaffSelfAttendanceScreen()),
        );
        return;
      case 'Create Orders':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => order_products()),
        );
        return;
      case 'Bepocart Order List':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MyFamilyOrderList()),
        );
        return;
      case 'Bulk Order Creation':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderBulkUpload()),
        );
        return;
      case 'Bulk Order Creation Excel':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderBulkUploadexcel()),
        );
        return;
      case 'Add Team Staff':
        if (!isManager) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StaffAttendanceTeamMemberScreen(),
          ),
        );
        return;
      case 'Mark Team Attendance':
        if (!isManager) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => StaffMarkAttendanceScreen()),
        );
        return;
      case 'Approve Leave Requests':
        if (!isManager) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ManagerLeaveRequestsPage()),
        );
        return;
      case 'Employee Leave Form':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => EmployeeLeaveFormPage()),
        );
        return;
      case 'Local Purchase Order':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LocalPurchaseOrderScreen()),
        );
        return;
      case 'Send Mail':
        await _openBottomMail();
        return;
      case 'Logout':
        await logoutUser(context);
        return;
      default:
        // Preserve the Marketing drawer's existing customer/proforma routes.
        d.navigateToSelectedPage(context, item);
        return;
    }
  }

  // Exact blue gradient, dimensions, typography and Open affordance
  // from the reference BDO front-menu card.
  Widget _buildFrontMenuCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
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
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.22),
                        ),
                      ),
                      child: Icon(icon, color: Colors.white, size: 19),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    Text(
                      'Open',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.90),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white.withOpacity(0.92),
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

  // Same internal-scroll grouped card used by BDO. The fixed card height
  // will not overflow even when Manager-only options are also present.
  Widget _buildGroupedMenuCard({
    required String title,
    required IconData icon,
    required List<Map<String, dynamic>> items,
    required bool isVerySmallPhone,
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
            const SizedBox(height: 7),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                physics: const BouncingScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final title = item['title'] as String;
                  final itemIcon = item['icon'] as IconData;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => _navigateFromFrontCard(title),
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: isVerySmallPhone ? 6 : 7,
                          vertical: isVerySmallPhone ? 5 : 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.11),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.20),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              itemIcon,
                              color: Colors.white,
                              size: isVerySmallPhone ? 13 : 14,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isVerySmallPhone ? 8.5 : 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white.withOpacity(0.90),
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

  Widget _buildFrontMenuSection({String query = ''}) {
    final normalizedQuery = query.trim().toLowerCase();
    final items = _getMarketingFrontMenuItems().where((item) {
      if (normalizedQuery.isEmpty) return true;
      final groupType = item['groupType']?.toString() ?? '';
      final subItems = _getMarketingGroupItems(groupType)
          .map((entry) => entry['title'].toString().toLowerCase())
          .join(' ');
      final searchText = '${item['title']} ${item['keywords']} $subItems'
          .toLowerCase();
      return searchText.contains(normalizedQuery);
    }).toList();

    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 52, horizontal: 24),
        alignment: Alignment.center,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: Color(0xFF8E8E93),
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No cards found',
              style: TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try a different search',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isVerySmallPhone = constraints.maxWidth < 340;
        final spacing = isVerySmallPhone ? 8.0 : 12.0;
        final cardHeight = isVerySmallPhone ? 195.0 : 210.0;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: cardHeight,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final title = item['title'] as String;
            final icon = item['icon'] as IconData;
            final groupType = item['groupType']?.toString();
            if (groupType == 'myAttendanceCalendar') {
              return _buildMyAttendanceCalendarCard();
            }

            if (groupType == 'myMonthlySalary') {
              return const _DashboardSalaryCard();
            }

            if (groupType != null && groupType.isNotEmpty) {
              return _buildGroupedMenuCard(
                title: title,
                icon: icon,
                items: _getMarketingGroupItems(groupType),
                isVerySmallPhone: isVerySmallPhone,
              );
            }
            return _buildFrontMenuCard(
              title: title,
              icon: icon,
              onTap: () => _navigateFromFrontCard(title),
            );
          },
        );
      },
    );
  }

  void _toggleBottomSearch() {
    final shouldOpen = !isBottomSearchOpen;
    setState(() {
      isBottomSearchOpen = shouldOpen;
      if (!shouldOpen) {
        dashboardSearchQuery = '';
        dashboardSearchController.clear();
      }
    });
    if (shouldOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) dashboardSearchFocusNode.requestFocus();
      });
    } else {
      dashboardSearchFocusNode.unfocus();
    }
  }

  void _closeBottomSearch() {
    dashboardSearchFocusNode.unfocus();
    if (!isBottomSearchOpen && dashboardSearchQuery.isEmpty) return;
    setState(() {
      isBottomSearchOpen = false;
      dashboardSearchQuery = '';
      dashboardSearchController.clear();
    });
  }

  Future<void> _openBottomMail() async {
    _closeBottomSearch();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const StaffMailPage()),
    );
    if (!mounted) return;
    await fetchInboxMailCount();
  }

  void _openBottomProfile() {
    _closeBottomSearch();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen()),
    );
  }

  Widget _buildBottomNavigationItem({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final foregroundColor = isSelected
        ? const Color(0xFF2C74FF)
        : const Color(0xFF6B7280);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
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
                    duration: const Duration(milliseconds: 180),
                    width: 36,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEAF2FF)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: foregroundColor, size: 23),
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
                          color: const Color(0xFFFF3B30),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white, width: 1.5),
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
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 10.5,
                  fontWeight: isSelected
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

  Widget _buildModernBottomNavigationBar() {
    return MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: Material(
        color: Colors.white,
        elevation: 14,
        shadowColor: Colors.black.withOpacity(0.10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(26),
                  topRight: Radius.circular(26),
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
                      onTap: () => _openBottomMail(),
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
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: isBottomSearchOpen
                  ? Padding(
                      key: const ValueKey<String>('dashboard-search-open'),
                      padding: const EdgeInsets.fromLTRB(12, 9, 12, 4),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFE5E5EA),
                          ),
                        ),
                        child: TextField(
                          controller: dashboardSearchController,
                          focusNode: dashboardSearchFocusNode,
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (value) {
                            setState(() => dashboardSearchQuery = value);
                          },
                          decoration: InputDecoration(
                            hintText: 'Search cards',
                            hintStyle: const TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Color(0xFF8E8E93),
                              size: 22,
                            ),
                            suffixIcon: dashboardSearchQuery.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      dashboardSearchController.clear();
                                      setState(() => dashboardSearchQuery = '');
                                      dashboardSearchFocusNode.requestFocus();
                                    },
                                    icon: const Icon(
                                      Icons.cancel_rounded,
                                      color: Color(0xFF8E8E93),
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
                      key: ValueKey<String>('dashboard-search-closed'),
                    ),
            ),
          ],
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
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'Logout',
                icon: const Icon(
                  Icons.logout_rounded,
                  color: Colors.black,
                  size: 27,
                ),
                onPressed: () async => logoutUser(context),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _buildModernBottomNavigationBar(),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _openBottomProfile,
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFE5E7EB),
                        backgroundImage: getProfileImageUrl().isNotEmpty
                            ? NetworkImage(getProfileImageUrl())
                            : const AssetImage('lib/assets/female.jpeg')
                                as ImageProvider,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        '$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                buildMyOrderSummaryCard(),
                const SizedBox(height: 14),
                _buildFrontMenuSection(
                  query: isBottomSearchOpen ? dashboardSearchQuery : '',
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardWithIcon({
    required String label,
    required String value,
    Color color = Colors.white,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color.withOpacity(0.9),
          ),
        ),
      ],
    );
  }

  Widget _buildGridItem(IconData icon, String title, [int? count]) {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Stack(
          clipBehavior: Clip.none, // Prevents the badge from clipping the card
          children: [
            // Main content of the card - Center the text and icon
            Center(
              // Wrap the Column in a Center widget
              child: Column(
                mainAxisAlignment:
                    MainAxisAlignment.center, // Vertically center
                crossAxisAlignment:
                    CrossAxisAlignment.center, // Horizontally center
                children: [
                  Icon(icon, size: 36, color: Colors.blue),
                  SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            // Notification Badge
            if (count != null && count > 0)
              Positioned(
                top: -8,
                right: -8,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.grey[600],
                  child: Text(
                    count.toString(),
                    style: TextStyle(fontSize: 10, color: Colors.white),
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
      return _salaryCard(title, 'Unavailable',
        ['Could not load salary', 'Tap to view salary details'], () { _openDetails(); });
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
