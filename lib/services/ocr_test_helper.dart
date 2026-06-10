// // Test file to verify the enhanced OCR system
// // This can be used for debugging and testing purposes

// import 'package:flutter/foundation.dart';
// import '../services/gemini_service.dart';

// class OcrTestHelper {
//   /// Test OCR with sample receipt text
//   static Future<void> testOcrAccuracy() async {
//     const sampleReceiptText = '''
//     HOTEL TAJ PALACE
//     NEW DELHI
    
//     Room Charges: Rs 4,500.00
//     Tax: Rs 810.00
//     Total: Rs 5,310.00
    
//     Date: 2024-01-15
//     Check-in: 2024-01-15
//     Check-out: 2024-01-16
    
//     Thank you for staying with us!
//     ''';

//     if (kDebugMode) {
//       print('Testing OCR with sample receipt...');
//     }

//     try {
//       final result = await GeminiService.analyzeReceiptWithInsights(
//         sampleReceiptText,
//       );

//       if (kDebugMode) {
//         print('OCR Test Results:');
//         print('Business: ${result['business_name']}');
//         print('Category: ${result['category']}');
//         print('Amount: ${result['amount']}');
//         print('Location: ${result['location']}');
//         print('Confidence: ${result['confidence_score']}');

//         if (result['hotel_insights'] != null) {
//           print('Hotel Insights Available: Yes');
//           final insights = result['hotel_insights'] as Map<String, dynamic>;
//           print('Star Rating: ${insights['star_rating']}');
//           print('Price Range: ${insights['price_range']}');
//         }
//       }

//       // Validate results
//       assert(
//         result['business_name']?.toString().contains('Taj') == true,
//         'Business name not detected correctly',
//       );
//       assert(result['category'] == 'Stay', 'Category not detected correctly');
//       assert(
//         result['amount'] == '5310' || result['amount'] == '4500',
//         'Amount not detected correctly',
//       );

//       if (kDebugMode) {
//         print('✅ OCR Test Passed!');
//       }
//     } catch (e) {
//       if (kDebugMode) {
//         print('❌ OCR Test Failed: $e');
//       }
//     }
//   }

//   /// Test confidence scoring
//   static Future<void> testConfidenceScoring() async {
//     // Test with clear text
//     const clearText = 'McDonald\'s Receipt Total: Rs 250.00 Date: 2024-01-15';
//     final clearResult = await GeminiService.analyzeReceiptWithInsights(
//       clearText,
//     );
//     final clearConfidence =
//         double.tryParse(clearResult['confidence_score']?.toString() ?? '0') ??
//         0;

//     // Test with unclear text
//     const unclearText = 'McD0na1ds R3c31pt T0ta1: Rs 2S0.00 Dat3: 2024-01-1S';
//     final unclearResult = await GeminiService.analyzeReceiptWithInsights(
//       unclearText,
//     );
//     final unclearConfidence =
//         double.tryParse(unclearResult['confidence_score']?.toString() ?? '0') ??
//         0;

//     if (kDebugMode) {
//       print('Confidence Test Results:');
//       print('Clear Text Confidence: ${(clearConfidence * 100).toInt()}%');
//       print('Unclear Text Confidence: ${(unclearConfidence * 100).toInt()}%');
//     }

//     // Clear text should have higher confidence
//     assert(
//       clearConfidence >= unclearConfidence,
//       'Confidence scoring not working correctly',
//     );

//     if (kDebugMode) {
//       print('✅ Confidence Test Passed!');
//     }
//   }

//   /// Generate test data for UI testing
//   static Map<String, dynamic> generateTestExpense({
//     bool includeHotelInsights = false,
//     bool lowConfidence = false,
//   }) {
//     final Map<String, dynamic> baseExpense = {
//       'id': 'test_${DateTime.now().millisecondsSinceEpoch}',
//       'category': includeHotelInsights ? 'Stay' : 'Food',
//       'amount': includeHotelInsights ? '4500' : '250',
//       'date': DateTime.now().toString().split(' ')[0],
//       'timestamp': DateTime.now().toIso8601String(),
//       'business_name':
//           includeHotelInsights ? 'Hotel Test Palace' : 'Test Restaurant',
//       'location': 'Test City',
//       'confidence_score': lowConfidence ? '0.45' : '0.85',
//     };

//     if (includeHotelInsights) {
//       baseExpense['hotel_insights'] = {
//         'star_rating': 4,
//         'price_range': 'mid-range',
//         'amenities': ['WiFi', 'Parking', 'Restaurant', 'Gym'],
//         'description': 'A comfortable business hotel in the city center',
//         'tips': 'Close to metro station and shopping areas',
//       };
//       baseExpense['additional_services'] = ['WiFi', 'Breakfast', 'Parking'];
//     }

//     return baseExpense;
//   }

//   /// Simulate web OCR processing
//   static Future<Map<String, dynamic>?> simulateWebOcr() async {
//     if (!kIsWeb) {
//       if (kDebugMode) {
//         print('⚠️ Web OCR simulation only works on web platform');
//       }
//       return null;
//     }

//     try {
//       // This would normally use actual image bytes
//       // For testing, we'll simulate the process
//       if (kDebugMode) {
//         print('🌐 Simulating Web OCR...');
//         print('📸 Image preprocessing...');
//         print('🔍 Tesseract.js text extraction...');
//         print('🤖 Gemini analysis...');
//       }

//       // Simulate processing delay
//       await Future.delayed(const Duration(seconds: 2));

//       final result = generateTestExpense(includeHotelInsights: true);

//       if (kDebugMode) {
//         print('✅ Web OCR Simulation Complete!');
//       }

//       return result;
//     } catch (e) {
//       if (kDebugMode) {
//         print('❌ Web OCR Simulation Failed: $e');
//       }
//       return null;
//     }
//   }
// }
