import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  static const _apiKey = "AIzaSyBv_nA0frLPsxt0KFAKVyz5Y6yx-fJ3HgE";

  static final _model = GenerativeModel(
    model: 'gemini-2.0-flash',
    apiKey: _apiKey,
    generationConfig: GenerationConfig(maxOutputTokens: 600, temperature: 0.2),
  );

  static Future<Map<String, String>> analyzeReceipt(String ocrText) async {
    final prompt = """
Extract expense info from this receipt text.

Required fields:
- category (Food, Travel, Shopping, Stay, Other)
- amount (numeric only, no currency symbols)
- date (YYYY-MM-DD format; if not found, use today's date)

Return ONLY valid JSON, no explanation, no extra text.

Receipt text:
$ocrText
""";

    final response = await _model.generateContent([Content.text(prompt)]);
    String text = response.text ?? "{}";

    // 🔥 Extract JSON safely even if Gemini adds extra text
    final match = RegExp(r'\{.*\}', dotAll: true).firstMatch(text);
    if (match != null) {
      text = match.group(0)!;
    }

    try {
      final parsed = jsonDecode(text) as Map<String, dynamic>;
      return {
        "category": parsed["category"]?.toString() ?? "Other",
        "amount": parsed["amount"]?.toString() ?? "0",
        "date":
            parsed["date"]?.toString() ??
            DateTime.now().toString().split(" ")[0],
      };
    } catch (e) {
      return {
        "category": "Other",
        "amount": "0",
        "date": DateTime.now().toString().split(" ")[0],
      };
    }
  }
}
