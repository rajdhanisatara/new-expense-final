import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final DatabaseReference dbRef;
  List<Map<String, dynamic>> expenseList = [];
  bool isLoading = true;
  DateTimeRange? selectedDateRange;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    dbRef = FirebaseDatabase.instance.ref('users/$uid/expenses');
    _loadExpenses();
  }

  void _loadExpenses() {
    dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;

      if (data != null) {
        final List<Map<String, dynamic>> loaded = [];
        data.forEach((key, value) {
          loaded.add({
            "id": key,
            "category": value["category"],
            "amount": value["amount"],
            "date": value["date"],
            "timestamp": value["timestamp"],
          });
        });

        setState(() {
          expenseList = loaded.reversed.toList();
          isLoading = false;
        });
      } else {
        setState(() {
          expenseList = [];
          isLoading = false;
        });
      }
    });
  }

  List<Map<String, dynamic>> get filteredExpenses {
    if (selectedDateRange == null) return expenseList;

    return expenseList.where((expense) {
      final timestamp = expense['timestamp'] as String?;
      if (timestamp == null) return false;

      try {
        final expenseDate = DateTime.parse(timestamp);

        // Normalize dates to compare only the date part (without time)
        final normalizedExpenseDate = DateTime(
          expenseDate.year,
          expenseDate.month,
          expenseDate.day,
        );
        final normalizedStartDate = DateTime(
          selectedDateRange!.start.year,
          selectedDateRange!.start.month,
          selectedDateRange!.start.day,
        );
        final normalizedEndDate = DateTime(
          selectedDateRange!.end.year,
          selectedDateRange!.end.month,
          selectedDateRange!.end.day,
        );

        // Check if expense date is within the selected range (inclusive)
        return normalizedExpenseDate.isAfter(
              normalizedStartDate.subtract(const Duration(days: 1)),
            ) &&
            normalizedExpenseDate.isBefore(
              normalizedEndDate.add(const Duration(days: 1)),
            );
      } catch (e) {
        return false;
      }
    }).toList();
  }

  double get totalAmount {
    return filteredExpenses.fold(0.0, (sum, expense) {
      final amount = double.tryParse(expense['amount'].toString()) ?? 0.0;
      return sum + amount;
    });
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      initialDateRange: selectedDateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppTheme.primaryColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        selectedDateRange = picked;
      });
    }
  }

  void _clearDateFilter() {
    setState(() {
      selectedDateRange = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _selectDateRange,
            icon: const Icon(Icons.date_range),
          ),
          if (selectedDateRange != null)
            IconButton(
              onPressed: _clearDateFilter,
              icon: const Icon(Icons.clear),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date Filter Card
            if (selectedDateRange != null)
              Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.cardDecoration,
                child: Row(
                  children: [
                    const Icon(Icons.filter_list, color: AppTheme.primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Filtered Period',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          Text(
                            '${DateFormat('MMM dd, yyyy').format(selectedDateRange!.start)} - ${DateFormat('MMM dd, yyyy').format(selectedDateRange!.end)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _clearDateFilter,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),

            // Summary Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.gradientCardDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.summarize,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        selectedDateRange != null
                            ? 'Period Summary'
                            : 'Total Summary',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '₹${totalAmount.toStringAsFixed(totalAmount % 1 == 0 ? 0 : 2)}',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${filteredExpenses.length} expenses',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.receipt_long,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Quick Stats
            Row(
              children: [
                // Expanded(
                //   child: _buildQuickStatCard(
                //     'Average',
                //     filteredExpenses.isNotEmpty
                //         ? '₹${(totalAmount / filteredExpenses.length).toStringAsFixed(0)}'
                //         : '₹0',
                //     Icons.trending_up,
                //     AppTheme.secondaryColor,
                //   ),
                // ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildQuickStatCard(
                    'Highest',
                    _getHighestExpense(),
                    Icons.arrow_upward,
                    Colors.orange,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Expense List
            Row(
              children: [
                const Icon(Icons.list_alt, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Text(
                  selectedDateRange != null
                      ? 'Filtered Expenses'
                      : 'All Expenses',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (filteredExpenses.isEmpty)
              Container(
                padding: const EdgeInsets.all(40),
                decoration: AppTheme.cardDecoration,
                child: Column(
                  children: [
                    const Icon(
                      Icons.search_off,
                      size: 64,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      selectedDateRange != null
                          ? 'No expenses in selected period'
                          : 'No expenses found',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      selectedDateRange != null
                          ? 'Try selecting a different date range'
                          : 'Add some expenses to generate reports',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              )
            else
              ...filteredExpenses
                  .map(
                    (expense) => Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: AppTheme.cardDecoration,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _getCategoryColor(
                                expense['category'],
                              ).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _getCategoryIcon(expense['category']),
                              color: _getCategoryColor(expense['category']),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  expense['category'],
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(expense['timestamp']),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${double.tryParse(expense['amount'].toString())?.toStringAsFixed(0) ?? '0'}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  String _getHighestExpense() {
    if (filteredExpenses.isEmpty) return '₹0';

    double highest = 0.0;
    for (var expense in filteredExpenses) {
      final amount = double.tryParse(expense['amount'].toString()) ?? 0.0;
      if (amount > highest) highest = amount;
    }

    return '₹${highest.toStringAsFixed(0)}';
  }

  String _formatDate(String? timestamp) {
    if (timestamp == null) return 'Unknown date';

    try {
      final date = DateTime.parse(timestamp);
      return DateFormat('MMM dd, yyyy • HH:mm').format(date);
    } catch (e) {
      return 'Unknown date';
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant;
      case 'travel':
        return Icons.directions_bus;
      case 'stay':
        return Icons.hotel;
      case 'shopping':
        return Icons.shopping_bag;
      case 'fuel':
        return Icons.local_gas_station;
      case 'medical':
        return Icons.medical_services;
      default:
        return Icons.receipt_long;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Colors.orange;
      case 'travel':
        return Colors.blue;
      case 'stay':
        return Colors.purple;
      case 'shopping':
        return Colors.green;
      case 'fuel':
        return Colors.red;
      case 'medical':
        return Colors.teal;
      default:
        return AppTheme.primaryColor;
    }
  }
}
