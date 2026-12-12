/// Rechnet englische Mengen, Temperaturen und Formgrößen in metrische
/// Angaben um („1 cup flour“ → „120 g flour“, „350°F“ → „175 °C“).
///
/// Umgerechnet werden nur englischsprachige Rezepte; deutsche Rezepte
/// bleiben unverändert. Die Zutatennamen bleiben in der Originalsprache.
library;

import '../data/models/recipe.dart';
import 'english_quantities.dart';
import 'quantity.dart';
import 'recipe_language.dart';
import 'recipe_text_parser.dart';
import 'units.dart';

/// Gewicht einer US-Tasse (240 ml) für eine Gruppe von Zutaten; `null`
/// bei Flüssigkeiten, die in Milliliter umgerechnet werden.
class _CupWeight {
  const _CupWeight(this.pattern, this.grams);

  final String pattern;
  final double? grams;
}

abstract final class MetricConversion {
  /// Milliliter einer US-Tasse (amtliche Festlegung für Nährwertangaben,
  /// 21 CFR 101.9(b)(5)(viii)).
  static const double cupMl = 240;

  /// Gramm eines US-Butterstücks („stick“, 1/2 cup, 4 oz).
  static const double stickButterGrams = 113;

  static const double _ounceGrams = 28.3495;
  static const double _fluidOunceMl = 29.5735;
  static const double _poundGrams = 453.592;
  static const double _pintMl = 473.176;
  static const double _quartMl = 946.353;
  static const double _gallonMl = 3785.41;

  // Gramm je US-Tasse. Quelle: King Arthur Baking, „Ingredient Weight
  // Chart“ (Mehl, Zucker, Butter, Kakao, Haferflocken, gemahlene Mandeln,
  // Honig, Nüsse, Schokolade, Rosinen, Speisestärke, Käse); Reis: USDA
  // FoodData Central, „Rice, white, long-grain, regular, raw“ (185 g).
  // Speziellere Einträge stehen vor allgemeineren („brown sugar“ vor
  // „sugar“, „peanut butter“ und „buttermilk“ vor „butter“).
  static const List<_CupWeight> _cupWeights = [
    _CupWeight(r'buttermilk', null),
    _CupWeight(r'peanut butter', 270),
    _CupWeight(r'almond (?:flour|meal)|ground almonds?', 96),
    _CupWeight(r'whole[- ]wheat flour|wholemeal flour', 113),
    _CupWeight(r'flour', 120),
    _CupWeight(r'brown sugar', 213),
    _CupWeight(
      r'powdered sugar|confectioners.? sugar|icing sugar|'
      r'powdered|icing',
      113,
    ),
    _CupWeight(r'sugar', 198),
    _CupWeight(r'cream cheese', 227),
    _CupWeight(r'butter', 227),
    _CupWeight(r'rice', 185),
    _CupWeight(r'oats|oatmeal|rolled oats', 89),
    _CupWeight(r'cocoa', 84),
    _CupWeight(r'chocolate chips|chocolate chunks|chopped chocolate', 170),
    _CupWeight(r'walnuts|pecans|chopped nuts|hazelnuts', 113),
    _CupWeight(r'raisins|sultanas', 149),
    _CupWeight(r'cornstarch|cornflour|corn starch', 112),
    _CupWeight(r'shredded coconut|desiccated coconut', 85),
    _CupWeight(r'cheddar|shredded cheese|grated cheese', 113),
    _CupWeight(r'honey', 336),
  ];

  // Flüssigkeiten: Unzen sind hier Flüssigunzen, Tassen werden Milliliter.
  static final RegExp _liquid = RegExp(
    r'\b(?:milk|buttermilk|water|cream(?! cheese)|half-and-half|oil|broth|stock|juice|'
    r'wine|vinegar|syrup|coffee|tea|beer|liquor|rum|brandy|yogurt|yoghurt)\b',
    caseSensitive: false,
  );

  /// Umgerechnete Zutatenzeile oder `null`, wenn nichts umzurechnen ist.
  static String? ingredient(String text) {
    final parsed = EnglishQuantities.parse(text);
    final converted = parsed == null ? null : _ingredient(parsed);
    if (converted == null) return inText(text);
    return inText(converted) ?? converted;
  }

  static String? _ingredient(EnglishIngredient parsed) {
    final unit = parsed.unit;
    final name = parsed.name;
    if (parsed.metric case final metric?) {
      if (unit == null || unit == ImperialUnit.can) return null;
      return _join(_format(metric.value, metric.unit, null), name);
    }
    if (unit == null) return null;
    final amount = parsed.amount;
    final liquid = _liquid.hasMatch(name);
    switch (unit) {
      case ImperialUnit.cup:
        final grams = liquid ? null : _cupGrams(name);
        return grams == null
            ? _join(_measure(amount, cupMl, Units.milliliter), name)
            : _join(_measure(amount, grams, Units.gram), name);
      case ImperialUnit.ounce:
        return liquid
            ? _join(_measure(amount, _fluidOunceMl, Units.milliliter), name)
            : _join(_measure(amount, _ounceGrams, Units.gram), name);
      case ImperialUnit.fluidOunce:
        return _join(_measure(amount, _fluidOunceMl, Units.milliliter), name);
      case ImperialUnit.pound:
        return _join(_measure(amount, _poundGrams, Units.gram), name);
      case ImperialUnit.pint:
        return _join(_measure(amount, _pintMl, Units.milliliter), name);
      case ImperialUnit.quart:
        return _join(_measure(amount, _quartMl, Units.milliliter), name);
      case ImperialUnit.gallon:
        return _join(_measure(amount, _gallonMl, Units.milliliter), name);
      case ImperialUnit.stick:
        if (!RegExp(
          r'\b(?:butter|margarine)\b',
          caseSensitive: false,
        ).hasMatch(name)) {
          return null;
        }
        return _join(_measure(amount, stickButterGrams, Units.gram), name);
      case ImperialUnit.tablespoon:
        return _join('${parsed.amountText} ${Units.tablespoon}', name);
      case ImperialUnit.teaspoon:
        return _join('${parsed.amountText} ${Units.teaspoon}', name);
      case ImperialUnit.pinch:
        return _counted(parsed, Units.pinch, 'Prisen');
      case ImperialUnit.dash:
        return _counted(parsed, 'Spritzer', 'Spritzer');
      case ImperialUnit.handful:
        return _counted(parsed, 'Handvoll', 'Handvoll');
      case ImperialUnit.clove:
        return _counted(parsed, Units.clove, 'Zehen');
      case ImperialUnit.bunch:
        return _counted(parsed, 'Bund', 'Bund');
      case ImperialUnit.can:
        return _counted(parsed, 'Dose', 'Dosen');
      case ImperialUnit.package:
        return _counted(parsed, 'Packung', 'Packungen');
    }
  }

  /// Zähleinheit mit deutscher Bezeichnung; die Größe einer Packung
  /// („14-ounce“) wird metrisch angehängt.
  static String _counted(
    EnglishIngredient parsed,
    String singular,
    String plural,
  ) {
    final many = parsed.amount.maximum > 1;
    final size = parsed.metric != null
        ? _format(parsed.metric!.value, parsed.metric!.unit, null)
        : _size(parsed.size);
    final sizeText = size == null ? '' : ' (${many ? 'je ' : ''}$size)';
    return _join(
      '${parsed.amountText} ${many ? plural : singular}$sizeText',
      parsed.name,
    );
  }

  /// Packungsgröße „14-ounce“, „15 oz“, „1 lb“ oder „400 g“ metrisch.
  static String? _size(String? size) {
    if (size == null) return null;
    final match = RegExp(
      r'^(\d+(?:[.,]\d+)?)\s*-?\s*(ounces?|oz\.?|fl\.?\s?oz\.?|pounds?|lbs?\.?|'
      r'g|ml)$',
      caseSensitive: false,
    ).firstMatch(size.trim());
    if (match == null) return null;
    final value = Quantities.parseNumber(match[1]!);
    if (value == null || value <= 0) return null;
    final unit = match[2]!.toLowerCase();
    if (unit.startsWith('fl')) {
      return _format(value * _fluidOunceMl, Units.milliliter, null);
    }
    if (unit.startsWith('o')) {
      return _format(value * _ounceGrams, Units.gram, null);
    }
    if (unit.startsWith('p') || unit.startsWith('l')) {
      return _format(value * _poundGrams, Units.gram, null);
    }
    return _format(value, unit == 'g' ? Units.gram : Units.milliliter, null);
  }

  static double? _cupGrams(String name) {
    final lower = name.toLowerCase();
    for (final entry in _cupWeights) {
      if (RegExp('\\b(?:${entry.pattern})\\b').hasMatch(lower)) {
        return entry.grams;
      }
    }
    return null;
  }

  static String _measure(Amount amount, double factor, String unit) => _format(
    amount.value * factor,
    unit,
    amount.upper == null ? null : amount.upper! * factor,
  );

  static String _join(String amount, String name) =>
      name.isEmpty ? amount : '$amount $name';

  /// Metrische Menge küchentauglich gerundet: Gramm unter 10 auf 1 g,
  /// sonst auf 5 g; Milliliter unter 100 auf 5 ml, sonst auf 10 ml; ab
  /// 1000 in kg bzw. l auf 0,05.
  static String _format(double value, String unit, double? upper) {
    final lower = _round(value, unit);
    if (upper == null) {
      return '${Quantities.formatNumber(lower.value)} ${lower.unit}';
    }
    final top = _round(upper, unit);
    if (top.unit != lower.unit) {
      return '${Quantities.formatNumber(lower.value)} ${lower.unit}–'
          '${Quantities.formatNumber(top.value)} ${top.unit}';
    }
    if (top.value == lower.value) {
      return '${Quantities.formatNumber(lower.value)} ${lower.unit}';
    }
    return '${Quantities.formatNumber(lower.value)}–'
        '${Quantities.formatNumber(top.value)} ${lower.unit}';
  }

  static ({double value, String unit}) _round(double value, String unit) {
    final isMass = unit == Units.gram;
    final base = unit == Units.kilogram || unit == Units.liter
        ? value * 1000
        : value;
    if (base >= 1000) {
      final step = 0.05;
      return (
        value: (base / 1000 / step).roundToDouble() * step,
        unit: isMass || unit == Units.kilogram ? Units.kilogram : Units.liter,
      );
    }
    final double step;
    if (isMass || unit == Units.kilogram) {
      step = base < 10 ? 1 : 5;
    } else {
      step = base < 100 ? 5 : 10;
    }
    final rounded = (base / step).roundToDouble() * step;
    return (
      value: rounded > 0 ? rounded : step,
      unit: isMass || unit == Units.kilogram ? Units.gram : Units.milliliter,
    );
  }

  // ----- Temperaturen und Formgrößen im Text ------------------------------

  static final RegExp _celsius = RegExp(
    r'\d\s*°\s*C\b|\bdegrees? C\b|celsius',
    caseSensitive: false,
  );

  // „350°F“, „350 °F“, „350 F“, „350 degrees F“, „325–350°F“,
  // „400 degrees“.
  static final RegExp _fahrenheit = RegExp(
    r'\b(\d{3})(?:\s*(?:[-–]|to)\s*(\d{3}))?\s*'
    r'(?:(?:°|º|˚)\s*F\b|F\b|degrees?\s*(?:F\b|Fahrenheit\b)?|'
    r'deg\.?\s*F\b|Fahrenheit\b)',
  );

  static final RegExp _gasMark = RegExp(
    r'\bgas(?:\s+mark)?\s*(\d|½|1/2|¼|1/4)\b',
    caseSensitive: false,
  );

  // Gasstufen britischer Herde in °C (übliche Umrechnungstabelle).
  static const Map<String, int> _gasCelsius = {
    '¼': 110,
    '1/4': 110,
    '½': 120,
    '1/2': 120,
    '1': 140,
    '2': 150,
    '3': 170,
    '4': 180,
    '5': 190,
    '6': 200,
    '7': 220,
    '8': 230,
    '9': 240,
  };

  // „9-inch pan“, „9 x 13-inch“, „1/2-inch pieces“, „8" square“.
  static final RegExp _inch = RegExp(
    r'(\d+(?:[.,]\d+)?|\d+/\d+|[½¼¾])(?:\s*[x×]\s*(\d+(?:[.,]\d+)?))?'
    r'(?:\s*-\s*|\s+)?(?:inch(?:es)?\b|in\.(?=\s)|″|"(?=[\s-]))',
    caseSensitive: false,
  );

  /// Text mit °F, Gasstufe und Zoll in metrischen Angaben oder `null`, wenn
  /// nichts umzurechnen ist. Steht schon °C im Text (britische Rezepte),
  /// bleiben die Temperaturen unverändert.
  static String? inText(String text) {
    var result = text;
    if (!_celsius.hasMatch(text)) {
      result = result.replaceAllMapped(_fahrenheit, (match) {
        final lower = int.parse(match[1]!);
        final upper = match[2] == null ? null : int.parse(match[2]!);
        final plainDegrees = !RegExp(r'F\b|Fahrenheit').hasMatch(match[0]!);
        // „400 degrees“ ohne F: nur Werte, die keine Celsius-Angabe sein
        // können.
        if (plainDegrees && lower < 275) return match[0]!;
        final celsius = upper == null
            ? '${_celsiusOf(lower)}'
            : '${_celsiusOf(lower)}–${_celsiusOf(upper)}';
        return '$celsius °C';
      });
      result = result.replaceAllMapped(
        _gasMark,
        (match) => '${_gasCelsius[match[1]!]} °C',
      );
    }
    result = result.replaceAllMapped(_inch, (match) {
      final first = _inchValue(match[1]!);
      if (first == null) return match[0]!;
      final second = match[2] == null
          ? null
          : Quantities.parseNumber(match[2]!);
      final centimeters = second == null
          ? _centimeters(first)
          : '${_centimeters(first)} x ${_centimeters(second)}';
      return '${match[0]!} ($centimeters cm)';
    });
    return result == text ? null : result;
  }

  static double? _inchValue(String text) => switch (text) {
    '½' => 0.5,
    '¼' => 0.25,
    '¾' => 0.75,
    _ => Quantities.parseNumber(text),
  };

  static int _celsiusOf(int fahrenheit) =>
      (((fahrenheit - 32) * 5 / 9) / 5).round() * 5;

  static String _centimeters(double inches) {
    final cm = inches * 2.54;
    final rounded = cm < 5 ? (cm * 2).roundToDouble() / 2 : cm.roundToDouble();
    return Quantities.formatNumber(rounded > 0 ? rounded : 0.5);
  }

  /// Rechnet einen englischen Entwurf um: Zutaten, Schritte und Notizen.
  /// Deutsche Entwürfe bleiben unverändert.
  static RecipeDraft apply(RecipeDraft draft) {
    if (draft.language != RecipeLanguage.english) return draft;
    return draft.copyWith(
      ingredients: [
        for (final entry in draft.ingredients)
          entry.isHeading
              ? entry
              : IngredientEntry.item(ingredient(entry.text) ?? entry.text),
      ],
      steps: [for (final step in draft.steps) inText(step) ?? step],
      notes: inText(draft.notes) ?? draft.notes,
    );
  }

  /// `true`, wenn [apply] am Entwurf etwas ändert.
  static bool changes(RecipeDraft draft) =>
      draft.language == RecipeLanguage.english &&
      (draft.ingredients.any(
            (entry) => !entry.isHeading && ingredient(entry.text) != null,
          ) ||
          draft.steps.any((step) => inText(step) != null) ||
          inText(draft.notes) != null);
}
