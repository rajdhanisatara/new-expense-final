import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class MarathiOCRService {
  final gemini = GenerativeModel(
    model: 'gemini-2.5-flash', // ✅ Updated model (working one)
    apiKey: '',
  );

  /// ✅ Validate if image looks like a bill, ticket, or invoice (English + Marathi)
  Future<bool> validateDocumentImage(File imageFile) async {
    try {
      final response = await gemini.generateContent([
        Content.multi([
          DataPart('image/jpeg', await imageFile.readAsBytes()),
          TextPart('''
Describe what this image contains.

If it looks like:
- a bill
- an invoice
- a ticket
- a bus ticket
- a railway ticket
- a transport receipt
- OR Marathi equivalents like पावती, तिकीट, बिल

Respond ONLY with the single word:
document

If it is a person, object, scenery, selfie, or anything else,
respond ONLY with:
other
'''),
        ]),
      ]);

      final description = response.text?.toLowerCase().trim() ?? '';
      print("🔍 Gemini validation result: $description");

      if (description.contains('document')) {
        print("✅ Valid document image detected.");
        return true;
      }

      print("❌ Invalid image: likely not a document.");
      return false;
    } catch (e) {
      print("⚠️ Error validating image: $e");
      return false;
    }
  }

  Future<Map<String, dynamic>> extractTicketDetails(
    File imageFile, {
    String? preExtractedText, // ✅ NEW: Accept pre-extracted text
  }) async {
    try {
      String combinedText;

      // ✅ OPTIMIZATION: Skip OCR if text already extracted by OcrService
      if (preExtractedText != null && preExtractedText.trim().isNotEmpty) {
        combinedText = preExtractedText;
        print("✅ Using pre-extracted text (OCR skipped)");
      } else {
        // Fallback: Run OCR only if called directly (backward compatibility)
        print("⚠️ No pre-extracted text, running OCR...");
        final inputImage = InputImage.fromFile(imageFile);

        final devanagariRecognizer = TextRecognizer(
          script: TextRecognitionScript.devanagiri,
        );

        final latinRecognizer = TextRecognizer(
          script: TextRecognitionScript.latin,
        );

        // ✅ Run both OCR in parallel (faster than sequential)
        final results = await Future.wait([
          devanagariRecognizer.processImage(inputImage),
          latinRecognizer.processImage(inputImage),
        ]);

        await devanagariRecognizer.close();
        await latinRecognizer.close();

        combinedText = "${results[0].text}\n${results[1].text}";
      }

      print("📄 Combined Raw Extracted Text:\n$combinedText");

      // ✅ Keep all your existing parsing logic EXACTLY as is
      final date = _extractDate(combinedText);
      final route = _extractRoute(combinedText);
      final amount = _extractAmount(combinedText);
      final category = 'Transport';

      final resultMap = {
        'date': date ?? 'N/A',
        'from': route['from'] ?? 'N/A',
        'to': route['to'] ?? 'N/A',
        'amount': amount ?? 'N/A',
        'category': category,
        'raw_text': combinedText,
      };

      print("✅ Parsed Result: $resultMap");
      return resultMap;
    } catch (e, st) {
      print("❌ OCR Error: $e\n$st");
      return {
        'date': 'N/A',
        'from': 'N/A',
        'to': 'N/A',
        'amount': 'N/A',
        'category': 'Transport',
        'raw_text': '',
        'error': e.toString(),
      };
    }
  }

  String? _extractDate(String text) {
    String dateText = _convertMarathiToEnglishDigits(text);

    final datePatterns = [
      RegExp(r'(\d{1,2}\/\d{1,2}\/\d{2})'),
      RegExp(r'(\d{1,2}\/\d{1,2}\/\d{4})'),
    ];

    for (var pattern in datePatterns) {
      final match = pattern.firstMatch(dateText);
      if (match != null) {
        final dateStr = match.group(1);
        if (dateStr != null && _isValidDate(dateStr)) {
          return dateStr;
        }
      }
    }
    return null;
  }

  bool _isValidDate(String dateStr) {
    try {
      final parts = dateStr.split('/');
      if (parts.length != 3) return false;

      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      return day >= 1 && day <= 31 && month >= 1 && month <= 12;
    } catch (e) {
      return false;
    }
  }

  Map<String, String> _extractRoute(String text) {
    Map<String, String> route = {'from': 'N/A', 'to': 'N/A'};

    final routePattern = RegExp(
      r'([\u0900-\u097F\s]{2,30})\s*ते\s*([\u0900-\u097F\s]{2,30})',
      unicode: true,
    );

    final match = routePattern.firstMatch(text);
    if (match != null) {
      String from = match.group(1)!.trim();
      String to = match.group(2)!.trim();

      from = from.replaceAll(RegExp(r'[^\u0900-\u097F\s]'), '').trim();
      to = to.replaceAll(RegExp(r'[^\u0900-\u097F\s]'), '').trim();

      if (_isValidLocation(from) && _isValidLocation(to)) {
        route['from'] = from;
        route['to'] = to;
        print("📍 Route found: $from → $to");
      }
    }

    return route;
  }

  String? _extractAmount(String text) {
    print("🔍 Searching for amount in text...");
    text = _convertMarathiToEnglishDigits(text);
    List<double> candidateAmounts = [];

    final patterns = [
      RegExp(r'ए\.रू[\s:,]*([०-९]{2,}\.?[०-९]*)'),
      RegExp(r'ए\.रू[^\n]{0,50}?([०-९]{2,}(?:\.[०-९]{2})?)'),
      RegExp(r'([०-९]{3}\.[०-९]{2})'),
      RegExp(r'Rs\.[\s:]*([०-९]{2,}(?:\.[०-९]{2})?)'),
      RegExp(r'\b([०-९]{3,4}(?:\.[०-९]{2})?)\b'),
      RegExp(r'(?:रोख|रोक|रोखा)\s*[:=]?\s*₹?\s*([0-9०-९]+(?:\.[0-9०-९]{2})?)'),
    ];

    for (var pattern in patterns) {
      final matches = pattern.allMatches(text);
      for (var match in matches) {
        String amountStr = match.group(1)!;
        double? amount = _parseAmount(amountStr);

        if (amount != null && _isValidAmount(amount)) {
          candidateAmounts.add(amount);
        }
      }
    }

    if (candidateAmounts.isNotEmpty) {
      candidateAmounts.sort((a, b) => b.compareTo(a));
      double bestAmount = candidateAmounts.first;
      return bestAmount.toStringAsFixed(
        bestAmount.truncateToDouble() == bestAmount ? 0 : 2,
      );
    }

    return null;
  }

  double? _parseAmount(String amountStr) {
    try {
      String englishAmount = _convertMarathiToEnglishDigits(amountStr);
      return double.tryParse(englishAmount);
    } catch (e) {
      return null;
    }
  }

  String _convertMarathiToEnglishDigits(String marathiText) {
    const marathiDigits = {
      '०': '0',
      '१': '1',
      '२': '2',
      '३': '3',
      '४': '4',
      '५': '5',
      '६': '6',
      '७': '7',
      '८': '8',
      '९': '9',
      '.': '.',
      ',': ',',
    };

    String result = '';
    for (int i = 0; i < marathiText.length; i++) {
      String char = marathiText[i];
      result += marathiDigits[char] ?? char;
    }
    return result;
  }

  bool _isValidAmount(double? amount) {
    if (amount == null) return false;
    return amount >= 1 && amount <= 5000;
  }

  bool _isValidLocation(String text) {
    if (text.isEmpty || text == 'N/A') return false;
    final marathiChars = RegExp(r'[\u0900-\u097F]');
    return text.length >= 2 && marathiChars.hasMatch(text);
  }
}
