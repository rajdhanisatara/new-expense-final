import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_database/firebase_database.dart';
import '../services/ocr_service.dart';
import '../theme/app_theme.dart';
import '../widgets/enhanced_expense_card.dart';
import '../widgets/custom_button.dart';
import '../widgets/image_picker_bottom_sheet.dart';
import '../widgets/expense_summary_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  late final DatabaseReference dbRef;

  Map<String, dynamic>? expense;
  File? _selectedImage;
  Uint8List? _selectedImageBytes;
  List<Map<String, dynamic>> expenseList = [];
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late AnimationController _fabAnimationController;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    dbRef = FirebaseDatabase.instance.ref('users/$uid/expenses');
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _fabAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _listenToExpenses();
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _fabAnimationController.dispose();
    super.dispose();
  }

  void _listenToExpenses() {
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
          expenseList = loaded.reversed.toList(); // newest first
        });
      } else {
        setState(() {
          expenseList = [];
        });
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    Navigator.pop(context); // Close bottom sheet
    setState(() => _isLoading = true);

    try {
      final pickedFile = await _picker.pickImage(source: source);
      if (pickedFile == null) return;

      if (kIsWeb) {
        // Web: Read bytes (optional: show preview only)
        final bytes = await pickedFile.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImage = null;
        });

        // Optionally, skip OCR for web or prompt manual entry
        _showWebManualEntryDialog();
      } else {
        // Mobile: Strict validation
        final imageFile = File(pickedFile.path);

        bool isValidDocument = await OcrService.validateDocumentImage(
          imageFile,
        );

        if (!isValidDocument) {
          // INVALID: stop immediately and revert
          if (!mounted) return;
          await showDialog(
            context: context,
            builder:
                (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: const Text(
                    "Invalid Image Detected ❌",
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  content: const Text(
                    "Only bills, tickets, or invoices are allowed. "
                    "The selected image will not be processed.",
                    style: TextStyle(fontSize: 16),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("OK"),
                    ),
                  ],
                ),
          );

          // Revert UI
          setState(() {
            _selectedImage = null;
            _selectedImageBytes = null;
            expense = null;
          });

          return; // STOP further processing
        }

        // ✅ VALID: proceed with OCR
        setState(() {
          _selectedImage = imageFile;
          _selectedImageBytes = null;
        });

        final result = await OcrService.extractDataWithInsights(
          pickedFile.path,
          null,
        );

        setState(() {
          expense = {
            "category": result["category"] ?? result["प्रकार"] ?? "Other",
            "amount": result["amount"] ?? result["रक्कम"] ?? "0",
            "date":
                result["date"] ??
                result["तारीख"] ??
                DateTime.now().toString().split(" ")[0],
          };
        });
      }
    } catch (e) {
      _showErrorSnackBar('Failed to process image: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveToFirebase() async {
    if (expense == null) return;

    setState(() => _isLoading = true);

    try {
      // Prepare enhanced data for Firebase
      final dataToSave = {
        "category": expense!['category'],
        "amount": expense!['amount'],
        "date": expense!['date'],
        "timestamp": DateTime.now().toIso8601String(),
        // Additional enhanced fields
        if (expense!['business_name'] != null)
          "business_name": expense!['business_name'],
        if (expense!['business_type'] != null)
          "business_type": expense!['business_type'],
        if (expense!['location'] != null) "location": expense!['location'],
        if (expense!['phone_number'] != null)
          "phone_number": expense!['phone_number'],
        if (expense!['payment_method'] != null)
          "payment_method": expense!['payment_method'],
        if (expense!['tax_amount'] != null)
          "tax_amount": expense!['tax_amount'],
        if (expense!['confidence_score'] != null)
          "confidence_score": expense!['confidence_score'],
        if (expense!['additional_services'] != null)
          "additional_services": expense!['additional_services'],
        if (expense!['items'] != null) "items": expense!['items'],
        if (expense!['hotel_insights'] != null)
          "hotel_insights": expense!['hotel_insights'],
      };

      await dbRef.push().set(dataToSave);

      _showSuccessSnackBar("Expense saved successfully! ✅");

      setState(() {
        _selectedImage = null;
        _selectedImageBytes = null;
        expense = null;
      });
    } catch (e) {
      _showErrorSnackBar('Failed to save expense: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showImagePickerBottomSheet() {
    _fabAnimationController.forward();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => ImagePickerBottomSheet(
            onCameraPressed: () => _pickImage(ImageSource.camera),
            onGalleryPressed: () => _pickImage(ImageSource.gallery),
          ),
    ).then((_) => _fabAnimationController.reverse());
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: AppTheme.successColor,
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: AppTheme.errorColor,
      ),
    );
  }

  void _showWebManualEntryDialog() {
    final categoryController = TextEditingController();
    final amountController = TextEditingController();
    final dateController = TextEditingController(
      text: DateTime.now().toString().split(' ')[0],
    );

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Enter Expense Details'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'OCR is not available on web. Please enter the details manually:',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'e.g., Food, Travel, Shopping',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    hintText: 'e.g., 250',
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dateController,
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    hintText: 'YYYY-MM-DD',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    expense = {
                      'category':
                          categoryController.text.isNotEmpty
                              ? categoryController.text
                              : 'Other',
                      'amount':
                          amountController.text.isNotEmpty
                              ? amountController.text
                              : '0',
                      'date': dateController.text,
                    };
                  });
                  Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          ),
    );
  }

  void _showManualReviewDialog(Map<String, dynamic> ocrResult) {
    final categoryController = TextEditingController(
      text: ocrResult['category'] ?? '',
    );
    final amountController = TextEditingController(
      text: ocrResult['amount'] ?? '',
    );
    final dateController = TextEditingController(text: ocrResult['date'] ?? '');
    final businessController = TextEditingController(
      text: ocrResult['business_name'] ?? '',
    );

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.warning, color: Colors.orange),
                const SizedBox(width: 8),
                const Expanded(child: Text('Review OCR Results')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'OCR confidence is low (${((double.tryParse(ocrResult['confidence_score']?.toString() ?? '0') ?? 0) * 100).toInt()}%). Please review and correct the details:',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: businessController,
                    decoration: const InputDecoration(
                      labelText: 'Business Name',
                      hintText: 'e.g., Hotel Taj, McDonald\'s',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: categoryController,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      hintText: 'e.g., Food, Travel, Shopping, Stay',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountController,
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      hintText: 'e.g., 250',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: dateController,
                    decoration: const InputDecoration(
                      labelText: 'Date',
                      hintText: 'YYYY-MM-DD',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  // Use original OCR result
                  Navigator.pop(context);
                },
                child: const Text('Use Original'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    expense = {
                      ...ocrResult,
                      'category':
                          categoryController.text.isNotEmpty
                              ? categoryController.text
                              : ocrResult['category'],
                      'amount':
                          amountController.text.isNotEmpty
                              ? amountController.text
                              : ocrResult['amount'],
                      'date':
                          dateController.text.isNotEmpty
                              ? dateController.text
                              : ocrResult['date'],
                      'business_name':
                          businessController.text.isNotEmpty
                              ? businessController.text
                              : ocrResult['business_name'],
                      'confidence_score': '1.0', // Mark as manually reviewed
                    };
                  });
                  Navigator.pop(context);
                },
                child: const Text('Save Corrections'),
              ),
            ],
          ),
    );
  }

  double get totalExpenses {
    return expenseList.fold(0.0, (sum, expense) {
      final amount = double.tryParse(expense['amount'].toString()) ?? 0.0;
      return sum + amount;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: CustomScrollView(
        slivers: [
          // Modern App Bar with gradient
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.transparent,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: const FlexibleSpaceBar(
                title: Text(
                  'Expense Tracker',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                centerTitle: true,
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary Card
                    ExpenseSummaryCard(
                      totalExpenses: totalExpenses,
                      expenseCount: expenseList.length,
                    ),

                    const SizedBox(height: 24),

                    // Processing Section
                    if (_isLoading)
                      const Center(
                        child: Column(
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text(
                              'Processing receipt...',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Selected Image Preview
                    if ((_selectedImage != null ||
                            _selectedImageBytes != null) &&
                        !_isLoading)
                      Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: AppTheme.cardDecoration,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Column(
                            children: [
                              _selectedImageBytes != null
                                  ? Image.memory(
                                    _selectedImageBytes!,
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                  : Image.file(
                                    _selectedImage!,
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                              Container(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.photo,
                                      color: AppTheme.primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Receipt captured',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _selectedImage = null;
                                          _selectedImageBytes = null;
                                          expense = null;
                                        });
                                      },
                                      icon: const Icon(Icons.close),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Extracted Data Display
                    if (expense != null && !_isLoading)
                      Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(20),
                        decoration: AppTheme.cardDecoration,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.secondaryColor.withOpacity(
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome,
                                    color: AppTheme.secondaryColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Extracted Information',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            _buildInfoRow(
                              'Category',
                              expense!['category']!,
                              Icons.category,
                            ),
                            const SizedBox(height: 12),
                            _buildInfoRow(
                              'Amount',
                              '₹${expense!['amount']}',
                              Icons.currency_rupee,
                            ),
                            const SizedBox(height: 12),
                            _buildInfoRow(
                              'Date',
                              expense!['date']!,
                              Icons.calendar_today,
                            ),

                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              child: CustomButton(
                                text: 'Save Expense',
                                icon: Icons.save,
                                onPressed: _saveToFirebase,
                                isLoading: _isLoading,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Recent Expenses Section
                    Row(
                      children: [
                        const Icon(
                          Icons.receipt_long,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Recent Expenses',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const Spacer(),
                        if (expenseList.isNotEmpty)
                          Text(
                            '${expenseList.length} items',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Expense List
                    if (expenseList.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(40),
                        decoration: AppTheme.cardDecoration,
                        child: const Column(
                          children: [
                            Icon(
                              Icons.receipt,
                              size: 64,
                              color: AppTheme.textSecondary,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'No expenses yet',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Start by capturing your first receipt!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      )
                    else
                      ...expenseList
                          .map(
                            (exp) => EnhancedExpenseCard(
                              expense: exp,
                              onDelete: () => dbRef.child(exp["id"]).remove(),
                            ),
                          )
                          .toList(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      floatingActionButton: ScaleTransition(
        scale: Tween<double>(begin: 1.0, end: 0.8).animate(
          CurvedAnimation(
            parent: _fabAnimationController,
            curve: Curves.easeInOut,
          ),
        ),
        child: FloatingActionButton.extended(
          onPressed: _showImagePickerBottomSheet,
          icon: const Icon(Icons.add_a_photo),
          label: const Text('Add Receipt'),
          backgroundColor: AppTheme.secondaryColor,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.primaryColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
