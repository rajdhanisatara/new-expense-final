import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'gemini_service.dart';

class EnglishOCRService {
  static TextRecognizer? _latinRecognizer;

  static Future<Map<String, dynamic>> extractDataWithInsights(
    String? imagePath,
    Uint8List? imageBytes, {
    String? preExtractedText,
  }) async {
    String ocrText = '';

    try {
      if (preExtractedText != null && preExtractedText.trim().isNotEmpty) {
        ocrText = preExtractedText;
      } else if (imagePath != null) {
        ocrText = await _extractTextMobile(imagePath);
      } else {
        throw Exception('Image path or pre-extracted text required');
      }

      if (ocrText.trim().isEmpty) {
        throw Exception('No text detected in image');
      }

      // Single Gemini call
      var result = await GeminiService.analyzeReceiptCombined(ocrText);
      return result;
    } catch (e) {
      if (kDebugMode) print('OCR extraction failed: $e');
      return _getDefaultResponse();
    }
  }

  static Future<String> _extractTextMobile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    _latinRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognizedText = await _latinRecognizer!.processImage(inputImage);
      return _preprocessMobileText(recognizedText);
    } catch (e) {
      _latinRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognizedText = await _latinRecognizer!.processImage(inputImage);
      return _preprocessMobileText(recognizedText);
    }
  }

  static String _preprocessMobileText(RecognizedText recognizedText) {
    StringBuffer buffer = StringBuffer();
    for (TextBlock block in recognizedText.blocks) {
      for (TextLine line in block.lines) {
        buffer.writeln(_cleanOcrErrors(line.text));
      }
      buffer.writeln();
    }
    return buffer.toString().trim();
  }

  static String _cleanOcrErrors(String text) {
    var corrections = {
      r'[|]': 'I',
      r'0(?=[A-Za-z])': 'O',
      r'(?<=[A-Za-z])0': 'O',
      r'[₹$]\s*[oO]': r'₹0',
      r'[₹$]\s*[il]': r'₹1',
    };
    String cleaned = text;
    corrections.forEach((pattern, replacement) {
      cleaned = cleaned.replaceAll(RegExp(pattern), replacement);
    });
    return cleaned;
  }

  static Map<String, dynamic> _getDefaultResponse() {
    return {
      "category": "Other",
      "amount": "0",
      "date": DateTime.now().toString().split(" ")[0],
      "business_name": null,
      "business_type": null,
      "location": null,
      "phone_number": null,
      "payment_method": null,
      "tax_amount": null,
      "from": null,
      "to": null,
      "confidence_score": "0.0",
      "is_valid_receipt": false,
    };
  }

  static void dispose() {
    _latinRecognizer?.close();
    _latinRecognizer = null;
  }
}
