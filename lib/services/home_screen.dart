import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_database/firebase_database.dart';
import 'ocr_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref("expenses");

  Map<String, String>? expense;
  File? _selectedImage;
  List<Map<String, dynamic>> expenseList = [];

  @override
  void initState() {
    super.initState();
    _listenToExpenses();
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

  // ===================== IMAGE PICK FUNCTION =====================
  Future<void> _pickImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(source: source);
    if (pickedFile == null) return;

    final File selectedFile = File(pickedFile.path);

    // ✅ Use the UPDATED validation method that supports both Marathi & English
    final isValid = await OcrService.validateDocumentImage(selectedFile);

    if (!isValid) {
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

      setState(() {
        _selectedImage = null;
        expense = null;
      });
      return;
    }

    setState(() => _selectedImage = selectedFile);

    // ✅ Use unified OCR method that auto-detects language
    final result = await OcrService.extractDataWithInsights(
      pickedFile.path,
      null,
    );

    setState(() {
      expense = {
        "category": result["category"] ?? "Other",
        "amount": result["amount"] ?? "0",
        "date": result["date"] ?? DateTime.now().toString().split(" ")[0],
      };
    });
  }

  Future<void> _saveToFirebase() async {
    if (expense == null) return;

    await dbRef.push().set({
      "category": expense!['category'],
      "amount": expense!['amount'],
      "date": expense!['date'],
      "timestamp": DateTime.now().toIso8601String(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Expense saved to Firebase ✅")),
    );

    setState(() {
      _selectedImage = null;
      expense = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Expense Tracker")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            children: [
              if (_selectedImage != null)
                Image.file(_selectedImage!, height: 200),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera),
                label: const Text("Capture Receipt"),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.image),
                label: const Text("Pick from Gallery"),
              ),
              const SizedBox(height: 24),
              if (expense != null)
                Card(
                  elevation: 4,
                  child: ListTile(
                    title: Text("Category: ${expense!['category']}"),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Amount: ₹${expense!['amount']}"),
                        Text("Date: ${expense!['date']}"),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _saveToFirebase,
                          icon: const Icon(Icons.cloud_upload),
                          label: const Text("Save to Firebase"),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              const Divider(),
              const Text(
                "Saved Expenses",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (expenseList.isEmpty) const Text("No expenses saved yet."),
              for (var exp in expenseList)
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long),
                    title: Text("${exp['category']}"),
                    subtitle: Text("Date: ${exp['date']}"),
                    trailing: Text("₹${exp['amount']}"),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
