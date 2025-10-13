import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'gemini_service.dart';

class OcrService {
  /// Returns { "category": ..., "amount": ..., "date": ... }
  static Future<Map<String, String>> extractData(String imagePath) async {
    if (kIsWeb) {
      return {
        "category": "Other",
        "amount": "0",
        "date": DateTime.now().toString().split(' ')[0],
      };
    }

    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer = TextRecognizer();

    try {
      final RecognizedText recognizedText = await textRecognizer.processImage(
        inputImage,
      );
      final raw = recognizedText.text;

      // Send raw OCR text to Gemini
      final geminiResult = await GeminiService.analyzeReceipt(raw);
      return geminiResult;
    } catch (e) {
      return {
        "category": "Other",
        "amount": "0",
        "date": DateTime.now().toString().split(" ")[0],
      };
    } finally {
      textRecognizer.close();
    }
  }
}
