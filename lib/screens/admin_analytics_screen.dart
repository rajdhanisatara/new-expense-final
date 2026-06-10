import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../theme/app_theme.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen>
    with SingleTickerProviderStateMixin {
  final DatabaseReference _usersRef = FirebaseDatabase.instance.ref('users');
  bool _isLoading = true;

  // All-users aggregated data
  int _totalUsers = 0;
  double _totalExpensesAll = 0;
  int _totalTransactionsAll = 0;
  Map<String, double> _categoryTotalsAll = {};

  // Per-user breakdown
  List<_UserSummary> _userSummaries = [];

  // Selected user for detail view (null = overview)
  _UserSummary? _selectedUser;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAllUsersData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadAllUsersData() {
    _usersRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) {
        setState(() {
          _isLoading = false;
          _totalUsers = 0;
          _totalExpensesAll = 0;
          _totalTransactionsAll = 0;
          _categoryTotalsAll = {};
          _userSummaries = [];
        });
        return;
      }

      int userCount = 0;
      double totalAll = 0;
      int transactionsAll = 0;
      final Map<String, double> catTotals = {};
      final List<_UserSummary> summaries = [];

      data.forEach((uid, userData) {
        if (userData is! Map) return;
        final expenses = userData['expenses'];
        if (expenses == null || expenses is! Map) {
          // User with no expenses
          summaries.add(_UserSummary(
            uid: uid.toString(),
            displayName: _extractDisplayName(userData),
            email: _extractEmail(userData),
            totalExpenses: 0,
            transactionCount: 0,
            categoryTotals: {},
            expenses: [],
          ));
          userCount++;
          return;
        }

        userCount++;
        double userTotal = 0;
        int userTransactions = 0;
        final Map<String, double> userCatTotals = {};
        final List<Map<String, dynamic>> userExpenseList = [];

        expenses.forEach((key, value) {
          if (value is! Map) return;
          userTransactions++;
          transactionsAll++;

          final category = (value['category'] ?? 'Other').toString();
          final amount =
              double.tryParse(value['amount']?.toString() ?? '0') ?? 0.0;

          userTotal += amount;
          totalAll += amount;

          userCatTotals[category] = (userCatTotals[category] ?? 0) + amount;
          catTotals[category] = (catTotals[category] ?? 0) + amount;

          userExpenseList.add({
            'id': key,
            'category': category,
            'amount': value['amount'],
            'date': value['date'],
            'timestamp': value['timestamp'],
          });
        });

        summaries.add(_UserSummary(
          uid: uid.toString(),
          displayName: _extractDisplayName(userData),
          email: _extractEmail(userData),
          totalExpenses: userTotal,
          transactionCount: userTransactions,
          categoryTotals: userCatTotals,
          expenses: userExpenseList,
        ));
      });

      // Sort by total expenses descending
      summaries.sort((a, b) => b.totalExpenses.compareTo(a.totalExpenses));

      setState(() {
        _totalUsers = userCount;
        _totalExpensesAll = totalAll;
        _totalTransactionsAll = transactionsAll;
        _categoryTotalsAll = catTotals;
        _userSummaries = summaries;
        _isLoading = false;
      });
    });
  }

  String _extractDisplayName(dynamic userData) {
    if (userData is Map && userData['profile'] is Map) {
      return userData['profile']['displayName']?.toString() ?? '';
    }
    return '';
  }

  String _extractEmail(dynamic userData) {
    if (userData is Map && userData['profile'] is Map) {
      return userData['profile']['email']?.toString() ?? '';
    }
    return '';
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
      appBar: AppBar(
        title: const Text('Admin Analytics'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
          tabs: const [
            Tab(text: 'Overview', icon: Icon(Icons.analytics, size: 20)),
            Tab(text: 'Users', icon: Icon(Icons.people, size: 20)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildOverviewTab(), _buildUsersTab()],
      ),
    );
  }

  // ============ OVERVIEW TAB ============
  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards row
          _buildSummaryCards(),
          const SizedBox(height: 24),

          // Category breakdown for ALL users
          const Text(
            'Overall Category Breakdown',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildCategoryBreakdown(_categoryTotalsAll, _totalExpensesAll),

          const SizedBox(height: 24),

          // Top spenders
          const Text(
            'Top Spenders',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildTopSpenders(),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Column(
      children: [
        // Main total card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: AppTheme.gradientCardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Admin Overview',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                '₹${_formatAmount(_totalExpensesAll)}',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Total expenses across all users',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withOpacity(0.85),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Stats row
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.people,
                iconColor: Colors.blue,
                label: 'Users',
                value: _totalUsers.toString(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.receipt_long,
                iconColor: Colors.orange,
                label: 'Transactions',
                value: _totalTransactionsAll.toString(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.trending_up,
                iconColor: Colors.green,
                label: 'Avg/User',
                value:
                    '₹${_totalUsers > 0 ? _formatAmount(_totalExpensesAll / _totalUsers) : '0'}',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown(
    Map<String, double> categories,
    double total,
  ) {
    if (categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: AppTheme.cardDecoration,
        child: const Column(
          children: [
            Icon(Icons.pie_chart_outline, size: 64, color: AppTheme.textSecondary),
            SizedBox(height: 16),
            Text(
              'No expense data yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final sorted = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      children: sorted.map((entry) {
        final category = entry.key;
        final amount = entry.value;
        final pct = total > 0 ? (amount / total) * 100 : 0.0;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _getCategoryColor(category).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _getCategoryIcon(category),
                      color: _getCategoryColor(category),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹${_formatAmount(amount)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      Text(
                        '${pct.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct / 100,
                  backgroundColor: Colors.grey[200],
                  valueColor:
                      AlwaysStoppedAnimation<Color>(_getCategoryColor(category)),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTopSpenders() {
    final spenders =
        _userSummaries.where((u) => u.totalExpenses > 0).take(5).toList();
    if (spenders.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: AppTheme.cardDecoration,
        child: const Center(
          child: Text(
            'No expense data from any user yet',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    return Column(
      children: spenders.asMap().entries.map((entry) {
        final index = entry.key;
        final user = entry.value;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration,
          child: Row(
            children: [
              // Rank circle
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: index == 0
                      ? const Color(0xFFFFD700)
                      : index == 1
                          ? const Color(0xFFC0C0C0)
                          : index == 2
                              ? const Color(0xFFCD7F32)
                              : AppTheme.primaryColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '#${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: index < 3 ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${user.transactionCount} transactions',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${_formatAmount(user.totalExpenses)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ============ USERS TAB ============
  Widget _buildUsersTab() {
    if (_selectedUser != null) {
      return _buildUserDetail(_selectedUser!);
    }
    return _buildUsersList();
  }

  Widget _buildUsersList() {
    if (_userSummaries.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline,
                size: 80, color: AppTheme.textSecondary.withOpacity(0.5)),
            const SizedBox(height: 16),
            const Text(
              'No users found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _userSummaries.length,
      itemBuilder: (context, index) {
        final user = _userSummaries[index];
        return GestureDetector(
          onTap: () => setState(() => _selectedUser = user),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration,
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      user.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${user.transactionCount} expenses',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${_formatAmount(user.totalExpenses)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppTheme.textSecondary,
                      size: 20,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserDetail(_UserSummary user) {
    return Column(
      children: [
        // Back bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppTheme.backgroundColor,
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios, size: 18),
                onPressed: () => setState(() => _selectedUser = null),
              ),
              Expanded(
                child: Text(
                  user.label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User info card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: AppTheme.gradientCardDecoration,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.25),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                user.initials,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.label,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                if (user.email.isNotEmpty)
                                  Text(
                                    user.email,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white.withOpacity(0.8),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildUserStat(
                            '₹${_formatAmount(user.totalExpenses)}',
                            'Total Spent',
                          ),
                          Container(
                            width: 1,
                            height: 40,
                            color: Colors.white.withOpacity(0.3),
                          ),
                          _buildUserStat(
                            user.transactionCount.toString(),
                            'Transactions',
                          ),
                          Container(
                            width: 1,
                            height: 40,
                            color: Colors.white.withOpacity(0.3),
                          ),
                          _buildUserStat(
                            user.transactionCount > 0
                                ? '₹${_formatAmount(user.totalExpenses / user.transactionCount)}'
                                : '₹0',
                            'Average',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // UID
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'UID: ${user.uid}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Category breakdown
                const Text(
                  'Category Breakdown',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _buildCategoryBreakdown(
                  user.categoryTotals,
                  user.totalExpenses,
                ),

                const SizedBox(height: 24),

                // Recent transactions
                const Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _buildUserTransactions(user),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUserStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildUserTransactions(_UserSummary user) {
    if (user.expenses.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: AppTheme.cardDecoration,
        child: const Center(
          child: Text(
            'No transactions yet',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    // Sort by timestamp desc
    final sorted = [...user.expenses]
      ..sort((a, b) =>
          (b['timestamp'] ?? '').toString().compareTo(
              (a['timestamp'] ?? '').toString()));

    return Column(
      children: sorted.take(20).map((expense) {
        final category = expense['category'] ?? 'Other';
        final amount = expense['amount']?.toString() ?? '0';
        final date = expense['date'] ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getCategoryColor(category).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getCategoryIcon(category),
                  color: _getCategoryColor(category),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '₹$amount',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ============ HELPERS ============
  String _formatAmount(double amount) {
    return amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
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

// Internal model for per-user summary
class _UserSummary {
  final String uid;
  final String displayName;
  final String email;
  final double totalExpenses;
  final int transactionCount;
  final Map<String, double> categoryTotals;
  final List<Map<String, dynamic>> expenses;

  _UserSummary({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.totalExpenses,
    required this.transactionCount,
    required this.categoryTotals,
    required this.expenses,
  });

  String get label {
    if (displayName.isNotEmpty) return displayName;
    if (email.isNotEmpty) return email;
    return 'User (${uid.substring(0, 8)}...)';
  }

  String get initials {
    if (displayName.isNotEmpty) {
      final parts = displayName.trim().split(' ').where((e) => e.isNotEmpty);
      return parts.map((e) => e[0]).take(2).join().toUpperCase();
    }
    if (email.isNotEmpty) return email[0].toUpperCase();
    return 'U';
  }
}
