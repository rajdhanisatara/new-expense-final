import 'package:flutter_test/flutter_test.dart';
import 'package:outstation_expense/services/gemini_service.dart';

void main() {
  group('Enhanced OCR System Tests', () {
    test('Gemini service should analyze receipt text correctly', () async {
      const sampleReceiptText = '''
      HOTEL TAJ PALACE
      NEW DELHI
      
      Room Charges: Rs 4,500.00
      Tax: Rs 810.00
      Total: Rs 5,310.00
      
      Date: 2024-01-15
      Check-in: 2024-01-15
      Check-out: 2024-01-16
      
      Thank you for staying with us!
      ''';

      final result = await GeminiService.analyzeReceiptWithInsights(
        sampleReceiptText,
      );

      // Basic validations
      expect(result['category'], isNotNull);
      expect(result['amount'], isNotNull);
      expect(result['date'], isNotNull);
      expect(result['business_name'], isNotNull);

      // Business name should contain 'Taj'
      expect(result['business_name'].toString().toLowerCase(), contains('taj'));

      // Category should be Stay for hotel
      expect(result['category'], equals('Stay'));

      // Amount should be extracted correctly
      expect(['5310', '4500'], contains(result['amount']));
    });

    test('Should handle confidence scoring', () async {
      const clearText = 'McDonald\'s Receipt Total: Rs 250.00 Date: 2024-01-15';
      final result = await GeminiService.analyzeReceiptWithInsights(clearText);

      expect(result['confidence_score'], isNotNull);
      final confidence =
          double.tryParse(result['confidence_score']?.toString() ?? '0') ?? 0;
      expect(confidence, greaterThan(0.0));
      expect(confidence, lessThanOrEqualTo(1.0));
    });

    test('Should provide default response on failure', () async {
      const invalidText = '';
      final result = await GeminiService.analyzeReceiptWithInsights(
        invalidText,
      );

      // Should have default values
      expect(result['category'], equals('Other'));
      expect(result['amount'], equals('0'));
      expect(result['date'], isNotNull);
    });
  });
}
