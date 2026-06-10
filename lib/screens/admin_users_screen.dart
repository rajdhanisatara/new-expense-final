import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../theme/app_theme.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final DatabaseReference _usersRef = FirebaseDatabase.instance.ref('users');
  bool _isLoading = true;
  List<_UserData> _allUsers = [];
  List<_UserData> _filteredUsers = [];
  final TextEditingController _searchController = TextEditingController();
  String _sortBy = 'name'; // name, expenses, transactions
  _UserData? _selectedUser;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadUsers() {
    _usersRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) {
        setState(() {
          _isLoading = false;
          _allUsers = [];
          _filteredUsers = [];
        });
        return;
      }

      final List<_UserData> users = [];
      data.forEach((uid, userData) {
        if (userData is! Map) return;
        final profile = userData['profile'] as Map?;
        final displayName = profile?['displayName']?.toString() ?? '';
        final email = profile?['email']?.toString() ?? '';
        final joinedAt = profile?['lastLogin']?.toString() ?? '';

        final expenses = <_ExpenseItem>[];
        double totalAmount = 0;
        final expensesData = userData['expenses'];
        if (expensesData is Map) {
          expensesData.forEach((key, value) {
            if (value is! Map) return;
            final amount = double.tryParse(value['amount']?.toString() ?? '0') ?? 0;
            totalAmount += amount;
            expenses.add(_ExpenseItem(
              id: key.toString(),
              category: value['category']?.toString() ?? 'Other',
              amount: amount,
              date: value['date']?.toString() ?? '',
              timestamp: value['timestamp']?.toString() ?? '',
              description: value['description']?.toString() ?? '',
              vendor: value['vendor']?.toString() ?? '',
            ));
          });
        }

        // Sort expenses newest first
        expenses.sort((a, b) => b.timestamp.compareTo(a.timestamp));

        users.add(_UserData(
          uid: uid.toString(),
          displayName: displayName,
          email: email,
          joinedAt: joinedAt,
          totalExpenses: totalAmount,
          transactionCount: expenses.length,
          expenses: expenses,
        ));
      });

      setState(() {
        _allUsers = users;
        _applyFilter();
        _isLoading = false;
      });
    });
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase().trim();
    _filteredUsers = _allUsers.where((u) {
      if (query.isEmpty) return true;
      return u.displayName.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.uid.toLowerCase().contains(query);
    }).toList();

    switch (_sortBy) {
      case 'name':
        _filteredUsers.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
        break;
      case 'expenses':
        _filteredUsers.sort((a, b) => b.totalExpenses.compareTo(a.totalExpenses));
        break;
      case 'transactions':
        _filteredUsers.sort((a, b) => b.transactionCount.compareTo(a.transactionCount));
        break;
    }
  }

  void _deleteUser(String uid, String label) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Are you sure you want to delete "$label" and all their data?\n\nThis action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _usersRef.child(uid).remove();
                if (mounted) {
                  setState(() {
                    if (_selectedUser?.uid == uid) _selectedUser = null;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('"$label" has been deleted'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _deleteExpense(String uid, String expenseId, String label) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense'),
        content: Text('Are you sure you want to delete this expense ($label)?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _usersRef.child('$uid/expenses/$expenseId').remove();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Expense deleted'), backgroundColor: Colors.red),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _deleteAllExpenses(String uid, String label) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All Expenses'),
        content: Text('Delete ALL expenses for "$label"?\n\nThis cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _usersRef.child('$uid/expenses').remove();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('All expenses deleted for "$label"'), backgroundColor: Colors.red),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_selectedUser != null) {
      return _buildUserDetail(_selectedUser!);
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.people, color: AppTheme.primaryColor, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Manage Users',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                        Text('${_allUsers.length} registered users',
                            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(_applyFilter),
                decoration: InputDecoration(
                  hintText: 'Search by name, email or UID...',
                  prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(_applyFilter);
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Sort chips
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text('Sort by: ', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                  const SizedBox(width: 8),
                  _buildSortChip('Name', 'name'),
                  const SizedBox(width: 8),
                  _buildSortChip('Expenses', 'expenses'),
                  const SizedBox(width: 8),
                  _buildSortChip('Txns', 'transactions'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Users list
            Expanded(
              child: _filteredUsers.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_off, size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            _searchController.text.isNotEmpty ? 'No matching users' : 'No users found',
                            style: const TextStyle(fontSize: 16, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: _filteredUsers.length,
                      itemBuilder: (ctx, i) => _buildUserCard(_filteredUsers[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortChip(String label, String value) {
    final isSelected = _sortBy == value;
    return GestureDetector(
      onTap: () => setState(() {
        _sortBy = value;
        _applyFilter();
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AppTheme.textSecondary,
            )),
      ),
    );
  }

  Widget _buildUserCard(_UserData user) {
    final initials = user.label
        .split(' ')
        .where((e) => e.isNotEmpty)
        .take(2)
        .map((e) => e[0].toUpperCase())
        .join();
    final safeInitials = initials.isNotEmpty ? initials : '?';

    return GestureDetector(
      onTap: () => setState(() => _selectedUser = user),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.cardDecoration,
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppTheme.primaryColor.withOpacity(0.12),
              child: Text(safeInitials,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor, fontSize: 16)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.label,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      overflow: TextOverflow.ellipsis),
                  if (user.email.isNotEmpty)
                    Text(user.email,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹${_formatAmount(user.totalExpenses)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.primaryColor)),
                Text('${user.transactionCount} txns',
                    style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
              ],
            ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary, size: 20),
              onSelected: (val) {
                if (val == 'view') {
                  setState(() => _selectedUser = user);
                } else if (val == 'delete_expenses') {
                  _deleteAllExpenses(user.uid, user.label);
                } else if (val == 'delete_user') {
                  _deleteUser(user.uid, user.label);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'view', child: ListTile(
                  dense: true, leading: Icon(Icons.visibility), title: Text('View Details'))),
                const PopupMenuItem(value: 'delete_expenses', child: ListTile(
                  dense: true, leading: Icon(Icons.delete_sweep, color: Colors.orange), title: Text('Delete All Expenses'))),
                const PopupMenuItem(value: 'delete_user', child: ListTile(
                  dense: true, leading: Icon(Icons.person_remove, color: Colors.red), title: Text('Delete User'))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserDetail(_UserData user) {
    final initials = user.label
        .split(' ')
        .where((e) => e.isNotEmpty)
        .take(2)
        .map((e) => e[0].toUpperCase())
        .join();
    final safeInitials = initials.isNotEmpty ? initials : '?';

    // Category breakdown for this user
    final Map<String, double> categoryTotals = {};
    for (final e in user.expenses) {
      categoryTotals[e.category] = (categoryTotals[e.category] ?? 0) + e.amount;
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                    onPressed: () => setState(() => _selectedUser = null),
                  ),
                  const Expanded(
                    child: Text('User Details',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (val) {
                      if (val == 'delete_expenses') {
                        _deleteAllExpenses(user.uid, user.label);
                      } else if (val == 'delete_user') {
                        _deleteUser(user.uid, user.label);
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(value: 'delete_expenses', child: ListTile(
                        dense: true, leading: Icon(Icons.delete_sweep, color: Colors.orange),
                        title: Text('Delete All Expenses'))),
                      const PopupMenuItem(value: 'delete_user', child: ListTile(
                        dense: true, leading: Icon(Icons.person_remove, color: Colors.red),
                        title: Text('Delete User & Data'))),
                    ],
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
                    // Profile card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: AppTheme.gradientCardDecoration,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 36,
                            backgroundColor: Colors.white.withOpacity(0.2),
                            child: Text(safeInitials,
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 12),
                          Text(user.label,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                          if (user.email.isNotEmpty)
                            Text(user.email, style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.8))),
                          const SizedBox(height: 4),
                          Text('UID: ${user.uid}',
                              style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.6)),
                              overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Stats row
                    Row(
                      children: [
                        Expanded(child: _buildMiniStat('Total Spent', '₹${_formatAmount(user.totalExpenses)}', Icons.account_balance_wallet)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildMiniStat('Transactions', user.transactionCount.toString(), Icons.receipt_long)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildMiniStat('Avg / Txn',
                            '₹${user.transactionCount > 0 ? _formatAmount(user.totalExpenses / user.transactionCount) : '0'}',
                            Icons.trending_up)),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Category breakdown
                    if (sortedCategories.isNotEmpty) ...[
                      const Text('Category Breakdown',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                      const SizedBox(height: 12),
                      ...sortedCategories.map((entry) {
                        final pct = user.totalExpenses > 0 ? entry.value / user.totalExpenses : 0.0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: AppTheme.cardDecoration,
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: _getCategoryColor(entry.key).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(_getCategoryIcon(entry.key), color: _getCategoryColor(entry.key), size: 18),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: pct,
                                        minHeight: 5,
                                        backgroundColor: Colors.grey.shade200,
                                        valueColor: AlwaysStoppedAnimation(_getCategoryColor(entry.key)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text('₹${_formatAmount(entry.value)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 24),
                    ],

                    // Expenses list
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Expenses',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                        Text('${user.expenses.length} items',
                            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (user.expenses.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: AppTheme.cardDecoration,
                        child: const Center(child: Text('No expenses', style: TextStyle(color: AppTheme.textSecondary))),
                      )
                    else
                      ...user.expenses.map((exp) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: AppTheme.cardDecoration,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: _getCategoryColor(exp.category).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(_getCategoryIcon(exp.category),
                                      color: _getCategoryColor(exp.category), size: 18),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(exp.category,
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      if (exp.vendor.isNotEmpty)
                                        Text(exp.vendor,
                                            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                            overflow: TextOverflow.ellipsis),
                                      if (exp.date.isNotEmpty)
                                        Text(exp.date, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                    ],
                                  ),
                                ),
                                Text('₹${_formatAmount(exp.amount)}',
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                  onPressed: () => _deleteExpense(
                                      user.uid, exp.id, '${exp.category} - ₹${_formatAmount(exp.amount)}'),
                                  tooltip: 'Delete expense',
                                ),
                              ],
                            ),
                          )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 22),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary), textAlign: TextAlign.center),
        ],
      ),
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

class _UserData {
  final String uid;
  final String displayName;
  final String email;
  final String joinedAt;
  final double totalExpenses;
  final int transactionCount;
  final List<_ExpenseItem> expenses;

  _UserData({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.joinedAt,
    required this.totalExpenses,
    required this.transactionCount,
    required this.expenses,
  });

  String get label => displayName.isNotEmpty
      ? displayName
      : email.isNotEmpty
          ? email
          : 'User (${uid.substring(0, 8)}...)';
}

class _ExpenseItem {
  final String id;
  final String category;
  final double amount;
  final String date;
  final String timestamp;
  final String description;
  final String vendor;

  _ExpenseItem({
    required this.id,
    required this.category,
    required this.amount,
    required this.date,
    required this.timestamp,
    required this.description,
    required this.vendor,
  });
}
