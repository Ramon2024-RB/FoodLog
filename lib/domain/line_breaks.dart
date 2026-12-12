/// Zusammenführen umbrochener Zeilen aus Bildern und eingefügtem Text.
///
/// Ein Bindestrich am Zeilenende ist entweder eine Silbentrennung
/// („pre-“ + „heated“ → „preheated“, „Zwie-“ + „beln“ → „Zwiebeln“) oder
/// ein echter Bindestrich („sun-“ + „dried“ → „sun-dried“, „Vanille-“ +
/// „Zucker“ → „Vanille-Zucker“). Ohne Wörterbuch wird das geschätzt: am
/// übrigen Text, an der Großschreibung und an typischen englischen
/// Wortverbindungen.
library;

abstract final class LineBreaks {
  static final RegExp _breakHyphen = RegExp(r'(\p{L}+)-$', unicode: true);
  static final RegExp _firstWord = RegExp(r'^(\p{L}+)', unicode: true);

  /// Wörter nach einem Bindestrich am Zeilenende, die ein neues Satzglied
  /// beginnen („Obst- und Gemüse…“, „pre- or post-…“).
  static const Set<String> _conjunctions = {
    'und',
    'oder',
    'bzw',
    'sowie',
    'and',
    'or',
  };

  // Häufige erste Teile englischer Wortverbindungen mit Bindestrich
  // („just-ripe“, „hard-boiled“, „low-fat“).
  static const Set<String> _englishCompoundHeads = {
    'all',
    'bite',
    'cold',
    'dairy',
    'deep',
    'double',
    'egg',
    'extra',
    'fat',
    'finger',
    'free',
    'full',
    'gluten',
    'half',
    'hard',
    'high',
    'home',
    'hot',
    'ice',
    'just',
    'long',
    'low',
    'medium',
    'non',
    'old',
    'one',
    'oven',
    'pan',
    'plant',
    'quick',
    'ready',
    'room',
    'self',
    'semi',
    'shop',
    'short',
    'slow',
    'soft',
    'stir',
    'store',
    'sugar',
    'sun',
    'thick',
    'thin',
    'two',
    'well',
  };

  // Häufige zweite Teile englischer Wortverbindungen („shop-bought“,
  // „plant-based“, „bite-sized“).
  static const Set<String> _englishCompoundTails = {
    'based',
    'boiled',
    'bought',
    'cooked',
    'dried',
    'fashioned',
    'free',
    'fried',
    'inch',
    'made',
    'proof',
    'ripe',
    'roasted',
    'safe',
    'size',
    'sized',
    'skimmed',
    'style',
  };

  /// Verbindet [previous] mit der Folgezeile [next], wenn [previous] mit
  /// einem Bindestrich endet; sonst `null`. Der Bindestrich bleibt bei
  /// echten Wortverbindungen erhalten und entfällt bei Silbentrennung.
  /// [context] ist der übrige Text, in dem nach der Schreibweise gesucht
  /// wird.
  static String? joinHyphenated(
    String previous,
    String next, {
    required bool english,
    String context = '',
  }) {
    final head = _breakHyphen.firstMatch(previous.trimRight());
    final tail = _firstWord.firstMatch(next.trimLeft());
    if (head == null || tail == null) return null;
    final first = head[1]!;
    final second = tail[1]!;
    final before = previous.trimRight();
    final after = next.trimLeft();
    if (_conjunctions.contains(second.toLowerCase())) return null;
    if (_keepsHyphen(first, second, english: english, context: context)) {
      return '$before$after';
    }
    return '${before.substring(0, before.length - 1)}$after';
  }

  /// Verbindet zwei Zeilen desselben Absatzes bzw. derselben Zutat:
  /// Silbentrennung wird aufgelöst, sonst steht ein Leerzeichen dazwischen.
  static String join(
    String previous,
    String next, {
    required bool english,
    String context = '',
  }) =>
      joinHyphenated(previous, next, english: english, context: context) ??
      '${previous.trimRight()} ${next.trimLeft()}';

  static bool _keepsHyphen(
    String first,
    String second, {
    required bool english,
    required String context,
  }) {
    // „Vanille-“ + „Zucker“: Ein großes Wort nach dem Bindestrich ist ein
    // eigenes Wort.
    if (RegExp(r'^\p{Lu}', unicode: true).hasMatch(second)) return true;
    final lowerContext = context.toLowerCase();
    final head = first.toLowerCase();
    final tail = second.toLowerCase();
    if (lowerContext.isNotEmpty) {
      bool occurs(String word) => RegExp(
        '(?<![\\p{L}-])${RegExp.escape(word)}(?![\\p{L}-])',
        unicode: true,
      ).hasMatch(lowerContext);
      if (occurs('$head$tail')) return false;
      if (occurs('$head-$tail')) return true;
    }
    if (!english) return false;
    return _englishCompoundHeads.contains(head) ||
        _englishCompoundTails.contains(tail);
  }
}
