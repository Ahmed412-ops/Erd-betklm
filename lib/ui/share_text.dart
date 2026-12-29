import 'package:flutter/services.dart';

const _channel = MethodChannel('erd_betklm/audio');

/// يفتح قايمة المشاركة بتاعة الموبايل. false = مش متاحة، فاللي بينادي
/// يتصرف (ينسخ مثلًا). الكود الأصلي بيرجّع null لو حصل خطأ.
Future<bool> shareText(String text) async {
  try {
    return await _channel.invokeMethod<bool>('shareText', {'text': text}) ??
        false;
  } catch (_) {
    return false;
  }
}
