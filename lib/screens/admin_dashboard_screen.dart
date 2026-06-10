import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../theme/app_theme.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final DatabaseReference _usersRef = FirebaseDatabase.instance.ref('users');
  bool _isLoading = true;

  int _totalUsers = 0;
  int _activeUsers = 0; // users with at least 1 expense
  double _totalExpenses = 0;
  int _totalTransactions = 0;
  List<_RecentActivity> _recentActivities = [];
  Map<String, double> _dailyTotals = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _usersRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) {
        setState(() {
          _isLoading = false;
          _totalUsers = 0;
          _activeUsers = 0;
          _totalExpenses = 0;
          _totalTransactions = 0;
          _recentActivities = [];
          _dailyTotals = {};
        });
        return;
      }

      int users = 0;
      int active = 0;
      double total = 0;
      int transactions = 0;
      final List<_RecentActivity> activities = [];
      final Map<String, double> daily = {};

      data.forEach((uid, userData) {
        if (userData is! Map) return;
        users++;

        final profile = userData['profile'] as Map?;
        final displayName = profile?['displayName']?.toString() ?? '';
        final email = profile?['email']?.toString() ?? '';
        final userLabel = displayName.isNotEmpty
            ? displayName
            : email.isNotEmpty
                ? email
                : 'User (${uid.toString().substring(0, 8)}...)';

        final expenses = userData['expenses'];
        if (expenses == null || expenses is! Map) return;
        active++;

        expenses.forEach((key, value) {
          if (value is! Map) return;
          transactions++;
          final amount = double.tryParse(value['amount']?.toString() ?? '0') ?? 0;
          total += amount;

          final timestamp = value['timestamp']?.toString() ?? '';
          final date = value['date']?.toString() ?? '';
          final category = value['category']?.toString() ?? 'Other';

          // Daily totals
          String day = '';
          if (timestamp.isNotEmpty) {
            try {
              day = DateTime.parse(timestamp).toIso8601String().split('T')[0];
            } catch (_) {}
          }
          if (day.isEmpty && date.isNotEmpty) day = date;
          if (day.isNotEmpty) {
            daily[day] = (daily[day] ?? 0) + amount;
          }

          activities.add(_RecentActivity(
            userName: userLabel,
            uid: uid.toString(),
            category: category,
            amount: amount,
            date: date,
            timestamp: timestamp,
          ));
        });
      });

      // Sort activities newest first
      activities.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      setState(() {
        _totalUsers = users;
        _activeUsers = active;
        _totalExpenses = total;
        _totalTransactions = transactions;
        _recentActivities = activities;
        _dailyTotals = daily;
        _isLoading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1A2E),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.admin_panel_settings, color: AppTheme.accentColor, size: 26),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Admin Panel',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                        Text('Manage your platform',
                            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Stats grid
              Row(
                children: [
                  Expanded(child: _buildStatCard('Total Users', _totalUsers.toString(), Icons.people, Colors.blue)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildStatCard('Active Users', _activeUsers.toString(), Icons.person_pin, AppTheme.successColor)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildStatCard(
                      'Total Expenses', '₹${_formatAmount(_totalExpenses)}', Icons.account_balance_wallet, AppTheme.primaryColor)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildStatCard(
                      'Transactions', _totalTransactions.toString(), Icons.receipt_long, Colors.orange)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildStatCard(
                      'Avg / User',
                      '₹${_totalUsers > 0 ? _formatAmount(_totalExpenses / _totalUsers) : '0'}',
                      Icons.trending_up,
                      Colors.purple)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildStatCard(
                      'Avg / Txn',
                      '₹${_totalTransactions > 0 ? _formatAmount(_totalExpenses / _totalTransactions) : '0'}',
                      Icons.stacked_line_chart,
                      Colors.teal)),
                ],
              ),

              const SizedBox(height: 28),

              // Spending trend (last 7 days)
              const Text('Spending Trend (Last 7 Days)',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
              const SizedBox(height: 16),
              _buildSpendingTrend(),

              const SizedBox(height: 28),

              // Recent activity
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Recent Activity',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                  Text('${_recentActivities.length} total',
                      style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                ],
              ),
              const SizedBox(height: 16),
              _buildRecentActivity(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 12),
          Text(value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildSpendingTrend() {
    final now = DateTime.now();
    final days = List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      return d.toIso8601String().split('T')[0];
    });

    final amounts = days.map((d) => _dailyTotals[d] ?? 0.0).toList();
    final maxAmount = amounts.fold(0.0, (a, b) => a > b ? a : b);

    if (maxAmount == 0) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: AppTheme.cardDecoration,
        child: const Center(
          child: Text('No spending data in last 7 days', style: TextStyle(color: AppTheme.textSecondary)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final ratio = maxAmount > 0 ? amounts[i] / maxAmount : 0.0;
              final dayLabel = days[i].substring(8); // DD
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      if (amounts[i] > 0)
                        Text('₹${_formatAmount(amounts[i])}',
                            style: const TextStyle(fontSize: 9, color: AppTheme.textSecondary),
                            overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Container(
                        height: 100 * ratio + 8,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(dayLabel, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    if (_recentActivities.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: AppTheme.cardDecoration,
        child: const Center(
          child: Column(
            children: [
              Icon(Icons.history, size: 48, color: AppTheme.textSecondary),
              SizedBox(height: 12),
              Text('No activity yet', style: TextStyle(fontSize: 16, color: AppTheme.textSecondary)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: _recentActivities.take(15).map((activity) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getCategoryColor(activity.category).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(_getCategoryIcon(activity.category),
                    color: _getCategoryColor(activity.category), size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(activity.category,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(activity.userName,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('₹${_formatAmount(activity.amount)}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                  if (activity.date.isNotEmpty)
                    Text(activity.date,
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _formatAmount(double amount) =>
      amount % 1 == 0 ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food': return Icons.restaurant;
      case 'travel': return Icons.directions_bus;
      case 'stay': return Icons.hotel;
      case 'shopping': return Icons.shopping_bag;
      case 'fuel': return Icons.local_gas_station;
      case 'medical': return Icons.medical_services;
      default: return Icons.receipt_long;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food': return Colors.orange;
      case 'travel': return Colors.blue;
      case 'stay': return Colors.purple;
      case 'shopping': return Colors.green;
      case 'fuel': return Colors.red;
      case 'medical': return Colors.teal;
      default: return AppTheme.primaryColor;
    }
  }
}

class _RecentActivity {
  final String userName;
  final String uid;
  final String category;
  final double amount;
  final String date;
  final String timestamp;

  _RecentActivity({
    required this.userName,
    required this.uid,
    required this.category,
    required this.amount,
    required this.date,
    required this.timestamp,
  });
}
