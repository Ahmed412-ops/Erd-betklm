import 'normalize.dart';

class Country {
  const Country(this.display, this.play);

  /// اسم العرض زي ما الناس تعرفه (السعودية).
  final String display;

  /// صيغة اللعب من غير «ال» التعريف (سعودية)، والمسافات محذوفة.
  final String play;

  String get normalizedPlay => normalizeArabic(play);
  String get normalizedDisplay => normalizeArabic(display);

  @override
  String toString() => display;
}

/// بنك الدول: تحقق وبحث بالبادئة على صيغة اللعب الموحّدة.
class CountryBank {
  CountryBank(List<Country> countries)
    : countries = List.unmodifiable(countries) {
    for (final c in countries) {
      _byPlay[c.normalizedPlay] = c;
    }
  }

  final List<Country> countries;
  final Map<String, Country> _byPlay = {};

  /// الدولة اللي صيغة لعبها بتساوي الحروف بالظبط، لو موجودة.
  Country? exact(String letters) => _byPlay[normalizeArabic(letters)];

  /// دول لسه ما اتلعبتش وبتبدأ بالحروف دي.
  List<Country> startingWith(String letters, Set<String> usedNormalized) {
    final prefix = normalizeArabic(letters);
    return countries
        .where(
          (c) =>
              c.normalizedPlay.startsWith(prefix) &&
              !usedNormalized.contains(c.normalizedPlay),
        )
        .toList();
  }

  /// هل في دولة أطول (لسه ما اتلعبتش) بتكمل الحروف دي؟
  bool hasLongerExtension(String letters, Set<String> usedNormalized) {
    final prefix = normalizeArabic(letters);
    return countries.any(
      (c) =>
          c.normalizedPlay.length > prefix.length &&
          c.normalizedPlay.startsWith(prefix) &&
          !usedNormalized.contains(c.normalizedPlay),
    );
  }

  /// التحقق من إجابة تحدي «أشك»: اللاعب ممكن يكتب اسم العرض
  /// (السعودية) أو صيغة اللعب (سعودية)، بالتوحيد في الحالتين.
  /// لازم الدولة تبدأ بالحروف اللي اتلعبت وما تكونش اتكررت.
  Country? validateAnswer(
    String answer,
    String letters,
    Set<String> usedNormalized,
  ) {
    final normalized = normalizeArabic(answer);
    if (normalized.isEmpty) return null;
    final candidates = <String>{normalized};
    // شيل «ال» التعريف لو كتبها، بس خلي الأصلية كمان عشان ألمانيا.
    if (normalized.startsWith('ال') && normalized.length > 2) {
      candidates.add(normalized.substring(2));
    }
    final prefix = normalizeArabic(letters);
    for (final candidate in candidates) {
      final country = _byPlay[candidate];
      if (country != null &&
          country.normalizedPlay.startsWith(prefix) &&
          !usedNormalized.contains(country.normalizedPlay)) {
        return country;
      }
    }
    return null;
  }
}
