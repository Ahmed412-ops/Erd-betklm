import 'normalize.dart';

class Country {
  const Country(this.display, this.play, {this.aliases = const []});

  /// اسم العرض زي ما الناس تعرفه (السعودية).
  final String display;

  /// صيغة اللعب من غير «ال» التعريف (سعودية)، والمسافات محذوفة.
  final String play;

  /// أسماء دارجة بديلة لنفس الدولة (بنغال = بنغلاديش،
  /// إنجلترا = بريطانيا). بتتقبل في اللعب ورد «أشك» زي الرسمي،
  /// وبتتحسب نفس الدولة فما تتكررش بأي اسم في نفس الجيم.
  final List<String> aliases;

  String get normalizedPlay => normalizeArabic(play);
  String get normalizedDisplay => normalizeArabic(display);

  /// كل صيغ اللعب الموحّدة: الرسمية + البدائل (من غير «ال» تعريف).
  List<String> get forms => [
    normalizedPlay,
    for (final alias in aliases) _stripArticle(normalizeArabic(alias)),
  ];

  static String _stripArticle(String s) =>
      s.startsWith('ال') && s.length > 2 ? s.substring(2) : s;

  @override
  String toString() => display;
}

/// بنك الدول: تحقق وبحث بالبادئة على صيغ اللعب الموحّدة،
/// شامل الأسماء الدارجة البديلة.
class CountryBank {
  CountryBank(List<Country> countries)
    : countries = List.unmodifiable(countries) {
    for (final c in countries) {
      for (final form in c.forms) {
        _byForm[form] = c;
      }
    }
  }

  final List<Country> countries;
  final Map<String, Country> _byForm = {};

  /// الدولة اللي أي صيغة من صيغها بتساوي الحروف بالظبط، لو موجودة.
  Country? exact(String letters) {
    final normalized = normalizeArabic(letters);
    return _byForm[normalized] ?? _byForm[Country._stripArticle(normalized)];
  }

  bool _unused(Country c, Set<String> usedNormalized) =>
      !usedNormalized.contains(c.normalizedPlay);

  /// دول لسه ما اتلعبتش وأي صيغة منها بتبدأ بالحروف دي.
  List<Country> startingWith(String letters, Set<String> usedNormalized) {
    final prefix = normalizeArabic(letters);
    return countries
        .where(
          (c) =>
              _unused(c, usedNormalized) &&
              c.forms.any((f) => f.startsWith(prefix)),
        )
        .toList();
  }

  /// أقصر صيغة للدولة بتبدأ بالحروف دي (للبوتات ورد التحدي).
  String? formFor(Country country, String letters) {
    final prefix = normalizeArabic(letters);
    final matching = country.forms.where((f) => f.startsWith(prefix)).toList()
      ..sort((a, b) => a.length.compareTo(b.length));
    return matching.isEmpty ? null : matching.first;
  }

  /// هل في صيغة أطول (لدولة لسه ما اتلعبتش) بتكمل الحروف دي؟
  /// كده مالي ما بتقفلش عشان ماليزيا، وكوريا بتكمل لكوريا الجنوبية.
  bool hasLongerExtension(String letters, Set<String> usedNormalized) {
    final prefix = normalizeArabic(letters);
    return countries.any(
      (c) =>
          _unused(c, usedNormalized) &&
          c.forms.any((f) => f.length > prefix.length && f.startsWith(prefix)),
    );
  }

  /// التحقق من إجابة تحدي «أشك»: اللاعب ممكن يكتب اسم العرض
  /// (السعودية) أو صيغة اللعب (سعودية) أو اسم دارج بديل (بنغال)،
  /// بالتوحيد و«ال» في كل الحالات. لازم الصيغة اللي قالها تبدأ
  /// بالحروف اللي اتلعبت، والدولة ما تكونش اتكررت بأي اسم.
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
      final country = _byForm[candidate];
      if (country != null &&
          candidate.startsWith(prefix) &&
          _unused(country, usedNormalized)) {
        return country;
      }
    }
    return null;
  }
}
