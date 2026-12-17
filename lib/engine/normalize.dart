/// توحيد الحروف العربية للمقارنة واللعب:
/// همزات الألف (أ إ آ) = ا، ة = ه، ى = ي، ؤ = و، ئ = ي،
/// والمسافات والتشكيل والتطويل بيتحذفوا (الدول أم كلمتين
/// المسافة مش بتتلعب والحروف بتكمل).
String normalizeArabic(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    var ch = String.fromCharCode(rune);
    // تشكيل وتطويل ومسافات
    if ((rune >= 0x064B && rune <= 0x0652) ||
        rune == 0x0670 ||
        rune == 0x0640 ||
        ch.trim().isEmpty) {
      continue;
    }
    switch (ch) {
      case 'أ':
      case 'إ':
      case 'آ':
      case 'ٱ':
        ch = 'ا';
      case 'ة':
        ch = 'ه';
      case 'ى':
        ch = 'ي';
      case 'ؤ':
        ch = 'و';
      case 'ئ':
        ch = 'ي';
    }
    buffer.write(ch);
  }
  return buffer.toString();
}

/// حروف الكيبورد جوه اللعبة (بعد التوحيد، فمفيش ة/ى/همزات منفصلة).
const List<String> keyboardLetters = [
  'ا',
  'ب',
  'ت',
  'ث',
  'ج',
  'ح',
  'خ',
  'د',
  'ذ',
  'ر',
  'ز',
  'س',
  'ش',
  'ص',
  'ض',
  'ط',
  'ظ',
  'ع',
  'غ',
  'ف',
  'ق',
  'ك',
  'ل',
  'م',
  'ن',
  'ه',
  'و',
  'ي',
];
