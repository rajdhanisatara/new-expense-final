//New Optimised code-1
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
// Add this to pubspec.yaml: image: ^4.1.3
import 'package:image/image.dart' as img;

import 'marathi_ocr_service.dart';
import 'english_ocr_service.dart';
import 'gemini_service.dart';

class OcrService {
  static final MarathiOCRService _marathiService = MarathiOCRService();

  // ✅ OPTIMIZATION: Reusable recognizer instances (avoid reloading ML models)
  static TextRecognizer? _devRecognizer;
  static TextRecognizer? _latinRecognizer;

  static TextRecognizer _getDevRecognizer() {
    _devRecognizer ??= TextRecognizer(script: TextRecognitionScript.devanagiri);
    return _devRecognizer!;
  }

  static TextRecognizer _getLatinRecognizer() {
    _latinRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    return _latinRecognizer!;
  }

  /// ✅ Call this when app is closing to release ML Kit resources
  static void dispose() {
    _devRecognizer?.close();
    _latinRecognizer?.close();
    _devRecognizer = null;
    _latinRecognizer = null;
  }

  // =========================================================
  // MAIN OCR ENTRY — OPTIMIZED
  // =========================================================
  static Future<Map<String, dynamic>> extractDataWithInsights(
    String? imagePath,
    Uint8List? imageBytes,
  ) async {
    try {
      if (imagePath == null) throw Exception('Image path required');

      final imageFile = File(imagePath);
      if (kDebugMode) print('🚀 OCR STARTED');

      // ✅ STEP 1: Single OCR pass — detect language AND extract text together
      final ocrResult = await _performSingleOcrPass(imageFile);
      final detectedLanguage = ocrResult['language'] as String;
      final devText = ocrResult['devanagari_text'] as String;
      final latinText = ocrResult['latin_text'] as String;

      if (kDebugMode) print('🔤 Detected language: $detectedLanguage');

      // =====================================================
      // MARATHI / MIXED DOCUMENTS
      // =====================================================
      if (detectedLanguage == 'marathi' || detectedLanguage == 'mixed') {
        if (kDebugMode) print('🎫 Marathi OCR pipeline');

        // ✅ Pass pre-extracted text — NO redundant OCR!
        final marathiResult = await _marathiService.extractTicketDetails(
          imageFile,
          preExtractedText: devText,
        );

        final rawText = marathiResult['raw_text']?.toString() ?? devText;

        try {
          final enhanced = await GeminiService.enhanceMarathiTicketData(
            marathiResult,
            rawText,
          );
          return _formatMarathiResult(enhanced, marathiResult);
        } catch (e) {
          if (kDebugMode) print('⚠️ Gemini Marathi enhancement failed: $e');
          return _formatMarathiResult(marathiResult, marathiResult);
        }
      }
      // =====================================================
      // ENGLISH DOCUMENTS
      // =====================================================
      else {
        if (kDebugMode) print('💼 English OCR pipeline');

        // ✅ Pass pre-extracted text — NO redundant OCR!
        return await EnglishOCRService.extractDataWithInsights(
          imagePath,
          imageBytes,
          preExtractedText: latinText,
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        print('❌ OCR FAILED: $e');
        print(st);
      }
      return _getDefaultResponse();
    }
  }

  // =========================================================
  // ✅ NEW: Single OCR Pass — replaces _detectLanguageByScript
  // Runs OCR ONCE for both scripts, returns language + texts
  // =========================================================
  static Future<Map<String, dynamic>> _performSingleOcrPass(
    File imageFile,
  ) async {
    try {
      // ✅ OPTIMIZATION: Resize large images first (huge speedup)
      final processedPath = await _resizeImageIfNeeded(imageFile);
      final inputImage = InputImage.fromFilePath(processedPath);

      final devRecognizer = _getDevRecognizer();
      final latinRecognizer = _getLatinRecognizer();

      // Run both OCR in parallel — only ONCE
      String devText = '';
      String latinText = '';

      try {
        final results = await Future.wait([
          devRecognizer.processImage(inputImage),
          latinRecognizer.processImage(inputImage),
        ]);
        devText = results[0].text;
        latinText = results[1].text;
      } catch (e) {
        // Fallback: if parallel fails, try sequentially
        if (kDebugMode) print('⚠️ Parallel OCR failed, trying sequential: $e');
        try {
          devText = (await devRecognizer.processImage(inputImage)).text;
        } catch (_) {}
        try {
          latinText = (await latinRecognizer.processImage(inputImage)).text;
        } catch (_) {}
      }

      // Clean extracted text
      devText = _cleanDevanagariText(devText);
      latinText = _cleanLatinOcrErrors(latinText);

      // Detect language
      final devChars = RegExp(r'[\u0900-\u097F]').allMatches(devText).length;
      final latinChars = RegExp(r'[A-Za-z]').allMatches(latinText).length;

      if (kDebugMode) {
        print('📊 Script Count -> Dev: $devChars | Latin: $latinChars');
      }

      String language;
      if (devChars > 20 && latinChars > 20) {
        language = 'mixed';
      } else if (devChars > latinChars && devChars > 5) {
        language = 'marathi';
      } else {
        language = 'english';
      }

      // Clean up temp resized file
      if (processedPath != imageFile.path) {
        try {
          await File(processedPath).delete();
        } catch (_) {}
      }

      return {
        'language': language,
        'devanagari_text': devText,
        'latin_text': latinText,
      };
    } catch (e) {
      if (kDebugMode) print('❌ OCR pass error: $e');
      return {'language': 'english', 'devanagari_text': '', 'latin_text': ''};
    }
  }

  // =========================================================
  // ✅ NEW: Image Resizing — critical for large phone images
  // =========================================================
  static Future<String> _resizeImageIfNeeded(File imageFile) async {
    try {
      final fileLength = await imageFile.length();

      // Only resize if file is larger than 1.5MB (likely high-res)
      if (fileLength < 1.5 * 1024 * 1024) return imageFile.path;

      final bytes = await imageFile.readAsBytes();
      final original = img.decodeImage(bytes);
      if (original == null) return imageFile.path;

      const maxDim = 1500; // OCR doesn't need more than this

      if (original.width > maxDim || original.height > maxDim) {
        final resized = img.copyResize(
          original,
          interpolation: img.Interpolation.linear,
          width: original.width > original.height ? maxDim : null,
          height: original.width <= original.height ? maxDim : null,
        );

        final resizedFile = File('${imageFile.path}_ocr_opt.jpg');
        await resizedFile.writeAsBytes(img.encodeJpg(resized, quality: 85));
        if (kDebugMode) {
          print(
            '📐 Image resized: ${original.width}x${original.height} → '
            '${resized.width}x${resized.height}',
          );
        }
        return resizedFile.path;
      }

      return imageFile.path;
    } catch (e) {
      if (kDebugMode) print('⚠️ Image resize error: $e');
      return imageFile.path;
    }
  }

  // =========================================================
  // DOCUMENT VALIDATION — Also optimized
  // =========================================================
  // static Future<bool> validateDocumentImage(File imageFile) async {
  //   try {
  //     final ocrResult = await _performSingleOcrPass(imageFile);
  //     final devText = ocrResult['devanagari_text'] as String;
  //     final latinText = ocrResult['latin_text'] as String;
  //     final language = ocrResult['language'] as String;

  //     if (language == 'marathi' || language == 'mixed') {
  //       return devText.trim().isNotEmpty;
  //     }
  //     return latinText.trim().isNotEmpty;
  //   } catch (e) {
  //     if (kDebugMode) print('❌ validateDocumentImage error: $e');
  //     return false;
  //   }
  // }
  static Future<bool> validateDocumentImage(File imageFile) async {
    try {
      final ocrResult = await _performSingleOcrPass(imageFile);
      final devText = ocrResult['devanagari_text'] as String;
      final latinText = ocrResult['latin_text'] as String;
      final combinedText = '$devText $latinText'.toLowerCase();

      if (combinedText.trim().length < 10) return false;

      final englishKeywords = [
        'total',
        'amount',
        'bill',
        'receipt',
        'invoice',
        'tax',
        'gst',
        'price',
        'rupees',
        '₹',
        'rs',
        'cash',
        'card',
        'upi',
        'payment',
        'grand total',
        'net amount',
        'qty',
        'quantity',
        'rate',
      ];

      final marathiKeywords = [
        'एकूण',
        'रक्कम',
        'बिल',
        'पावती',
        'कर',
        'किंमत',
        'रोख',
        'मूल्य',
        'जमा',
        'खर्च',
        'व्यापार',
      ];

      int matchCount = 0;
      for (var keyword in englishKeywords) {
        if (combinedText.contains(keyword.toLowerCase())) matchCount++;
      }
      for (var keyword in marathiKeywords) {
        if (combinedText.contains(keyword)) matchCount++;
      }

      return matchCount >= 2;
    } catch (e) {
      if (kDebugMode) print('❌ validateDocumentImage error: $e');
      return false;
    }
  }

  // =========================================================
  // LEGACY + HELPERS (kept for compatibility)
  // =========================================================
  static Future<Map<String, String>> extractData(String imagePath) async {
    final result = await extractDataWithInsights(imagePath, null);
    return {
      'category': result['category']?.toString() ?? 'Other',
      'amount': result['amount']?.toString() ?? '0',
      'date':
          result['date']?.toString() ?? DateTime.now().toString().split(' ')[0],
    };
  }

  static String _cleanDevanagariText(String text) {
    // Basic cleanup for Devanagari text
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _cleanLatinOcrErrors(String text) {
    final corrections = {
      r'[|]': 'I',
      r'0(?=[A-Za-z])': 'O',
      r'(?<=[A-Za-z])0': 'O',
      r'1(?=\d\d\.\d\d)': 'I',
      r'[₹$]\s*[oO]': r'₹0',
      r'[₹$]\s*[il]': r'₹1',
    };
    String cleaned = text;
    corrections.forEach((pattern, replacement) {
      cleaned = cleaned.replaceAll(RegExp(pattern), replacement);
    });
    return cleaned.trim();
  }

  static Map<String, dynamic> _formatMarathiResult(
    Map<String, dynamic> enhanced,
    Map<String, dynamic> original,
  ) {
    String? location;
    final fromVal = enhanced['from'] ?? original['from'];
    final toVal = enhanced['to'] ?? original['to'];
    if (fromVal != null && toVal != null) location = '$fromVal to $toVal';

    return {
      'category': enhanced['category'] ?? original['category'] ?? 'Transport',
      'amount':
          enhanced['amount']?.toString() ??
          original['amount']?.toString() ??
          '0',
      'date':
          enhanced['date']?.toString() ??
          original['date']?.toString() ??
          DateTime.now().toString().split(' ')[0],
      'business_name':
          enhanced['business_name'] ??
          original['business_name'] ??
          'Bus Transport',
      'business_type': enhanced['business_type'] ?? 'transport',
      'location': location,
      'phone_number': enhanced['phone_number'],
      'additional_services': enhanced['additional_services'],
      'payment_method': enhanced['payment_method'] ?? 'Cash',
      'tax_amount': enhanced['tax_amount'],
      'items': enhanced['items'],
      'confidence_score': enhanced['confidence_score']?.toString() ?? '0.8',
      'hotel_insights': null,
      'from': fromVal?.toString() ?? 'N/A',
      'to': toVal?.toString() ?? 'N/A',
      'raw_text': original['raw_text']?.toString() ?? '',
      'document_type': enhanced['document_type'] ?? 'marathi_ticket',
    };
  }

  static Map<String, dynamic> _getDefaultResponse() {
    return {
      'category': 'Other',
      'amount': '0',
      'date': DateTime.now().toString().split(' ')[0],
      'business_name': null,
      'business_type': null,
      'location': null,
      'phone_number': null,
      'additional_services': null,
      'payment_method': null,
      'tax_amount': null,
      'items': null,
      'confidence_score': '0.0',
      'hotel_insights': null,
      'raw_text': '',
      'document_type': 'unknown',
    };
  }
}
