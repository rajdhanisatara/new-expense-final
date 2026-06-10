//New optimised method-1
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  static const _apiKey = "";
  static const _baseUrl =
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent";

  static Future<String> _generateContent(String prompt) async {
    final url = Uri.parse("$_baseUrl?key=$_apiKey");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "contents": [
          {
            "parts": [
              {"text": prompt},
            ],
          },
        ],
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data["candidates"][0]["content"]["parts"][0]["text"];
    } else {
      throw Exception("Gemini API error: ${response.body}");
    }
  }

  // =========================================================
  // ✅ NEW: Combined Analysis + Validation in ONE Gemini call
  // Replaces: analyzeReceiptWithInsights + validateAndCorrectData
  // =========================================================
  static Future<Map<String, dynamic>> analyzeReceiptCombined(
    String ocrText,
  ) async {
    final prompt = """
You are an expert receipt/invoice analyzer. Analyze the following receipt text carefully.

TASK:
1. Extract all expense information
2. Classify into the MOST ACCURATE category
3. SELF-VALIDATE: After extraction, cross-check each field against the original text. If anything seems wrong, correct it before returning.

CATEGORY RULES (follow strictly):
- Lodge/Guest house with room no/check-in/check-out → "Lodge"
- Hotel/Resort bills → "Hotel"
- Restaurant/Cafe/Dining/Food court → "Restaurant"
- Bus/Train/Cab/Auto/Fuel/Petrol → "Transport"
- Medical store/Hospital/Clinic/Pharmacy → "Medical"
- Shopping/Mall/Retail/Electronics/Clothing → "Shopping"
- Grocery/Supermarket/Snacks → "Food"
- Everything else → "Other"

IMPORTANT:
- amount must be a NUMBER ONLY (no ₹ or commas)
- date must be YYYY-MM-DD format
- If date is in DD/MM/YYYY or DD-MM-YYYY, convert it
- business_name should be the exact name from receipt
- confidence_score: 0.9+ if text is clear, 0.7-0.8 if somewhat unclear, below 0.6 if very unclear

Return ONLY valid JSON (no markdown, no explanation):
{
  "category": "Hotel/Lodge/Restaurant/Transport/Medical/Shopping/Food/Other",
  "amount": "number",
  "date": "YYYY-MM-DD",
  "business_name": "name from receipt",
  "business_type": "hotel/restaurant/cafe/shop/transport/medical/bus/etc",
  "location": "address/city if available",
  "phone_number": "phone if available",
  "payment_method": "cash/card/upi/online",
  "tax_amount": "tax amount or null",
  "confidence_score": "0.0-1.0"
}

RECEIPT TEXT:
$ocrText
""";

    try {
      String text = await _generateContent(prompt);

      // Extract JSON from response
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(text);
      if (match != null) text = match.group(0)!;

      final parsed = jsonDecode(text);

      // ✅ Safety correction layer (kept from original)
      String category = (parsed["category"] ?? "Other").toString();
      String businessType =
          (parsed["business_type"] ?? "").toString().toLowerCase();
      String businessName =
          (parsed["business_name"] ?? "").toString().toLowerCase();
      final fullText = ocrText.toLowerCase();

      if (businessType.contains('lodge') ||
          businessName.contains('lodge') ||
          fullText.contains('room no') ||
          fullText.contains('room charge') ||
          fullText.contains('room tariff') ||
          fullText.contains('stay') ||
          fullText.contains('check in') ||
          fullText.contains('check out') ||
          fullText.contains('arrival date') ||
          fullText.contains('departure date') ||
          fullText.contains('accommodation') ||
          fullText.contains('guest house')) {
        category = 'Lodge';
      } else if (businessType.contains('hotel') ||
          businessType.contains('resort') ||
          businessName.contains('hotel') ||
          businessName.contains('resort')) {
        category = 'Hotel';
      } else if (businessType.contains('restaurant') ||
          businessType.contains('cafe') ||
          businessType.contains('dining') ||
          businessName.contains('restaurant') ||
          businessName.contains('cafe')) {
        category = 'Restaurant';
      }

      return {
        "category": category,
        "amount": parsed["amount"]?.toString() ?? "0",
        "date": parsed["date"] ?? DateTime.now().toString().split(" ")[0],
        "business_name": parsed["business_name"],
        "business_type": normalizeBusinessType(
          parsed["business_type"]?.toString() ?? '',
        ),
        "location": parsed["location"],
        "phone_number": parsed["phone_number"],
        "additional_services": parsed["additional_services"],
        "payment_method": parsed["payment_method"],
        "tax_amount": parsed["tax_amount"],
        "items": parsed["items"],
        "confidence_score": parsed["confidence_score"]?.toString() ?? "0.5",
      };
    } catch (e) {
      if (kDebugMode) print("Analysis failed: $e");
      return _getDefaultResponse();
    }
  }

  // =========================================================
  // KEPT: Old methods for backward compatibility
  // =========================================================
  static Future<Map<String, dynamic>> analyzeReceiptWithInsights(
    String ocrText,
  ) async {
    // Now delegates to the combined method
    return analyzeReceiptCombined(ocrText);
  }

  static Future<Map<String, dynamic>> validateAndCorrectData(
    Map<String, dynamic> extractedData,
    String ocrText,
  ) async {
    // ✅ Now a no-op since validation is done in analyzeReceiptCombined
    // Kept for backward compatibility
    return extractedData;
  }

  static Future<bool> validateDocumentType(String ocrText) async {
    final prompt = """
Is this text from a valid financial document (bill/receipt/ticket/invoice)?
Return ONLY JSON: {"is_valid_document": true/false, "confidence": 0.0-1.0}

Text: $ocrText
""";
    try {
      String text = await _generateContent(prompt);
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(text);
      if (match != null) text = match.group(0)!;
      final parsed = jsonDecode(text);
      return parsed["is_valid_document"] == true &&
          (double.tryParse(parsed["confidence"]?.toString() ?? '0') ?? 0) > 0.6;
    } catch (e) {
      if (kDebugMode) print("Validation failed: $e");
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getHotelInsights(
    String businessName,
    String? location,
  ) async {
    if (businessName.isEmpty) return null;
    final prompt = """
Provide hotel insights in JSON for: $businessName, ${location ?? "Unknown"}
Return: {"rating": "x/5", "price_range": "₹-₹₹₹", "amenities": [...], "review_summary": "..."}
""";
    try {
      String text = await _generateContent(prompt);
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(text);
      if (match != null) text = match.group(0)!;
      return jsonDecode(text);
    } catch (e) {
      if (kDebugMode) print("Hotel insight failed: $e");
      return null;
    }
  }

  static Future<Map<String, dynamic>> enhanceMarathiTicketData(
    Map<String, dynamic> extractedData,
    String ocrText,
  ) async {
    final prompt = """
Enhance this Marathi bus/ticket data. Cross-validate with OCR text.

Extracted: ${jsonEncode(extractedData)}
OCR: $ocrText

Return enhanced JSON with: category, amount, date, from, to, business_name, business_type, confidence_score, document_type
""";
    try {
      String text = await _generateContent(prompt);
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(text);
      if (match != null) text = match.group(0)!;
      final enhanced = jsonDecode(text);

      return {
        "category": enhanced["category"] ?? "Transport",
        "amount": enhanced["amount"] ?? extractedData["amount"],
        "date": enhanced["date"] ?? extractedData["date"],
        "from": enhanced["from"] ?? extractedData["from"],
        "to": enhanced["to"] ?? extractedData["to"],
        "business_name": enhanced["business_name"],
        "business_type": enhanced["business_type"] ?? "transport",
        "confidence_score": enhanced["confidence_score"] ?? "0.5",
        "document_type": "marathi_ticket",
      };
    } catch (e) {
      if (kDebugMode) print("Marathi enhancement failed: $e");
      return extractedData;
    }
  }

  static String normalizeBusinessType(String value) {
    final text = value.toLowerCase();
    if (text.contains('hotel') ||
        text.contains('resort') ||
        text.contains('lodge'))
      return 'hotel';
    if (text.contains('restaurant') ||
        text.contains('cafe') ||
        text.contains('dining'))
      return 'restaurant';
    if (text.contains('hospital') ||
        text.contains('medical') ||
        text.contains('pharmacy'))
      return 'medical';
    if (text.contains('bus') ||
        text.contains('train') ||
        text.contains('transport'))
      return 'transport';
    return value.isEmpty ? 'other' : value;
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
      "additional_services": null,
      "payment_method": null,
      "tax_amount": null,
      "items": null,
      "confidence_score": "0.0",
    };
  }
}
