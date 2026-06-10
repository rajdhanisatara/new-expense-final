import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class EnhancedExpenseCard extends StatelessWidget {
  final Map<String, dynamic> expense;
  final VoidCallback onDelete;
  final VoidCallback? onTap;

  const EnhancedExpenseCard({
    super.key,
    required this.expense,
    required this.onDelete,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final amount = double.tryParse(expense['amount'].toString()) ?? 0.0;
    final category = expense['category'] ?? 'Other';
    final businessName = expense['business_name'] as String?;
    final location = expense['location'] as String?;
    final hotelInsights = expense['hotel_insights'] as Map<String, dynamic>?;
    final confidence =
        double.tryParse(expense['confidence_score']?.toString() ?? '1.0') ??
        1.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppTheme.cardDecoration,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap ?? () => _showExpenseDetails(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Main expense row
                Row(
                  children: [
                    // Category Icon with confidence indicator
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _getCategoryColor(category).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _getCategoryIcon(category),
                            color: _getCategoryColor(category),
                            size: 24,
                          ),
                        ),
                        if (confidence < 0.7)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1,
                                ),
                              ),
                              child: const Icon(
                                Icons.warning,
                                size: 8,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(width: 16),

                    // Expense Details
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  businessName ?? category,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (hotelInsights != null)
                                _buildStarRating(hotelInsights['star_rating']),
                            ],
                          ),
                          if (businessName != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              category,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  expense['date'] ?? 'No date',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                              if (location != null)
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on,
                                      size: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      location,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Amount and Actions
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${amount.toStringAsFixed(amount % 1 == 0 ? 0 : 2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _showDeleteConfirmation(context),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppTheme.errorColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.delete_outline,
                              color: AppTheme.errorColor,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Hotel insights preview (if available)
                if (hotelInsights != null) ...[
                  const SizedBox(height: 12),
                  _buildHotelInsightsPreview(hotelInsights),
                ],

                // Additional services (if available)
                if (expense['additional_services'] != null) ...[
                  const SizedBox(height: 8),
                  _buildAdditionalServices(expense['additional_services']),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStarRating(dynamic starRating) {
    final rating = double.tryParse(starRating?.toString() ?? '0') ?? 0;
    if (rating <= 0) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return Icon(
          index < rating ? Icons.star : Icons.star_border,
          size: 14,
          color: Colors.amber,
        );
      }),
    );
  }

  Widget _buildHotelInsightsPreview(Map<String, dynamic> insights) {
    final priceRange = insights['price_range'] as String?;
    final amenities = insights['amenities'] as List<dynamic>?;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.purple.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.purple.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.hotel, size: 16, color: Colors.purple),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (priceRange != null)
                  Text(
                    priceRange.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.purple,
                    ),
                  ),
                if (amenities != null && amenities.isNotEmpty)
                  Text(
                    amenities.take(3).join(' • '),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            size: 16,
            color: AppTheme.textSecondary,
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalServices(dynamic services) {
    if (services is! List || services.isEmpty) return const SizedBox.shrink();

    final serviceList = services.cast<String>().take(3).toList();

    return Wrap(
      spacing: 4,
      children:
          serviceList.map((service) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                service,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(),
    );
  }

  void _showExpenseDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ExpenseDetailsSheet(expense: expense),
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Delete Expense'),
          content: const Text('Are you sure you want to delete this expense?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                onDelete();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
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

class _ExpenseDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> expense;

  const _ExpenseDetailsSheet({required this.expense});

  @override
  Widget build(BuildContext context) {
    final hotelInsights = expense['hotel_insights'] as Map<String, dynamic>?;
    final items = expense['items'] as List<dynamic>?;
    final confidence =
        double.tryParse(expense['confidence_score']?.toString() ?? '1.0') ??
        1.0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              controller: scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  Text(
                    expense['business_name'] ??
                        expense['category'] ??
                        'Expense Details',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Basic info
                  _buildDetailRow('Amount', '₹${expense['amount']}'),
                  _buildDetailRow('Category', expense['category']),
                  _buildDetailRow('Date', expense['date']),
                  if (expense['location'] != null)
                    _buildDetailRow('Location', expense['location']),
                  if (expense['payment_method'] != null)
                    _buildDetailRow(
                      'Payment Method',
                      expense['payment_method'],
                    ),

                  // Confidence indicator
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('OCR Confidence: '),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              confidence >= 0.7 ? Colors.green : Colors.orange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${(confidence * 100).toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Hotel insights
                  if (hotelInsights != null) ...[
                    const SizedBox(height: 24),
                    const Text(
                      '🏨 Hotel Insights',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildHotelInsights(hotelInsights),
                  ],

                  // Items breakdown
                  if (items != null && items.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      '📝 Items',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $item'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHotelInsights(Map<String, dynamic> insights) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (insights['star_rating'] != null)
          _buildDetailRow('Rating', '${insights['star_rating']} ⭐'),
        if (insights['price_range'] != null)
          _buildDetailRow('Price Range', insights['price_range']),
        if (insights['description'] != null)
          _buildDetailRow('Description', insights['description']),
        if (insights['amenities'] != null && insights['amenities'] is List)
          _buildDetailRow(
            'Amenities',
            (insights['amenities'] as List).join(', '),
          ),
        if (insights['nearby_attractions'] != null)
          _buildDetailRow('Nearby Attractions', insights['nearby_attractions']),
        if (insights['tips'] != null) _buildDetailRow('Tips', insights['tips']),
      ],
    );
  }
}
