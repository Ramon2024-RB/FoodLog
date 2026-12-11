/// Mengenangaben in Zutatenzeilen: Erkennen, Skalieren, Runden, Anzeigen.
///
/// Wird von der Rezeptansicht (Portionen umrechnen), vom Rezept-Editor
/// (Zeile in Menge, Einheit und Zutat zerlegen) und vom Vorratsabgleich
/// gemeinsam genutzt.
library;

import 'units.dart';

/// Eine Menge, optional als Spanne („1–2").
class Amount {
  const Amount(this.value, [this.upper]);

  final double value;

  /// Obere Grenze einer Spanne, sonst `null`.
  final double? upper;

  bool get isRange => upper != null;

  /// Für den Vorratsabgleich zählt bei Spannen die größere Menge.
  double get maximum => upper ?? value;

  Amount scaled(double factor) =>
      Amount(value * factor, upper == null ? null : upper! * factor);
}

/// Eine zerlegte Zutatenzeile wie „1 1/2 EL Olivenöl".
class IngredientLine {
  const IngredientLine({
    required this.original,
    required this.amount,
    required this.amountText,
    required this.unit,
    required this.name,
  });

  /// Unveränderter Text der Zeile.
  final String original;

  /// Erkannte Menge oder `null`, wenn die Zeile keine Zahl enthält.
  final Amount? amount;

  /// Mengenangabe so, wie sie eingegeben wurde (z. B. „1 1/2" oder „½").
  final String amountText;

  /// Kanonische Einheit oder `null`.
  final String? unit;

  /// Zutat ohne Menge und Einheit.
  final String name;

  /// Prise, Messerspitze und „nach Geschmack" werden nicht skaliert.
  bool get isScalable {
    if (amount == null) return false;
    if (unit != null && Units.kindOf(unit!) == UnitKind.pinch) return false;
    return !Quantities.isToTaste(name);
  }

  /// Prise, Messerspitze oder „nach Geschmack“: so kleine oder freie Mengen,
  /// dass sie nie als fehlend gelten und nicht vom Vorrat abgezogen werden.
  bool get isNegligible =>
      Quantities.isToTaste(original) ||
      (unit != null && Units.kindOf(unit!) == UnitKind.pinch);
}

abstract final class Quantities {
  /// Größte erlaubte Menge je Einheit. Größere Zahlen gelten nicht als
  /// Mengenangabe; Formulare melden sie als Fehler.
  static const double maxQuantity = 100000;

  /// `true`, wenn [value] als Menge gespeichert werden kann.
  static bool isValidQuantity(double value) =>
      value.isFinite && value >= 0 && value <= maxQuantity;

  /// Fehlertext für Formulare bei zu großen Mengen.
  static const String tooLargeMessage = 'Bitte höchstens 100.000 eingeben';
  static final RegExp _toTaste = RegExp(
    r'nach\s+geschmack|nach\s+belieben',
    caseSensitive: false,
  );

  /// `true` für Angaben wie „nach Geschmack“ oder „nach Belieben“.
  static bool isToTaste(String text) => _toTaste.hasMatch(text);

  static const Map<String, double> _unicodeFractions = {
    '½': 1 / 2,
    '⅓': 1 / 3,
    '⅔': 2 / 3,
    '¼': 1 / 4,
    '¾': 3 / 4,
    '⅕': 1 / 5,
    '⅖': 2 / 5,
    '⅗': 3 / 5,
    '⅘': 4 / 5,
    '⅙': 1 / 6,
    '⅚': 5 / 6,
    '⅐': 1 / 7,
    '⅛': 1 / 8,
    '⅜': 3 / 8,
    '⅝': 5 / 8,
    '⅞': 7 / 8,
    '⅑': 1 / 9,
    '⅒': 1 / 10,
  };

  // Eine einzelne Zahl: gemischter Bruch („1 1/2", „1½"), Bruch („1/2",
  // auch mit Bruchstrich ⁄), Unicode-Bruch („½"), Zahl mit Tausenderpunkt
  // („1.000", „1.000,5") oder Dezimalzahl („1,5", „1.5"). Ein Punkt gilt
  // nur als Tausendertrenner, wenn genau drei Ziffern folgen.
  static const String _fractionChars = '½⅓⅔¼¾⅕⅖⅗⅘⅙⅚⅐⅛⅜⅝⅞⅑⅒';
  static const String _number =
      '(?:\\d+\\s+\\d+\\s*[/⁄]\\s*\\d+'
      '|\\d+\\s*[$_fractionChars]'
      '|\\d+\\s*[/⁄]\\s*\\d+'
      '|[$_fractionChars]'
      '|\\d{1,3}(?:\\.\\d{3})+(?![\\d.])(?:,\\d+)?'
      '|\\d+(?:[.,]\\d+)?)';

  static final RegExp _leadingAmount = RegExp(
    '^($_number(?:\\s*[-–—]\\s*$_number)?)',
  );

  /// Wandelt eine einzelne Mengenangabe in eine Zahl um. Unendliche oder
  /// nicht darstellbare Werte ergeben `null`.
  static double? parseNumber(String input) {
    final value = _parseNumber(input.trim());
    return value != null && value.isFinite ? value : null;
  }

  static double? _parseNumber(String text) {
    if (text.isEmpty) return null;

    if (RegExp(r'^\d{1,3}(?:\.\d{3})+(?:,\d+)?$').hasMatch(text)) {
      return double.tryParse(text.replaceAll('.', '').replaceAll(',', '.'));
    }

    final mixed = RegExp(r'^(\d+)\s+(\d+)\s*[/⁄]\s*(\d+)$').firstMatch(text);
    if (mixed != null) {
      final fraction = _fraction(mixed.group(2)!, mixed.group(3)!);
      if (fraction == null) return null;
      return double.parse(mixed.group(1)!) + fraction;
    }

    final simple = RegExp(r'^(\d+)\s*[/⁄]\s*(\d+)$').firstMatch(text);
    if (simple != null) return _fraction(simple.group(1)!, simple.group(2)!);

    final unicode = RegExp('^(\\d*)\\s*([$_fractionChars])\$').firstMatch(text);
    if (unicode != null) {
      final whole = unicode.group(1)!.isEmpty
          ? 0.0
          : double.parse(unicode.group(1)!);
      return whole + _unicodeFractions[unicode.group(2)!]!;
    }

    if (!RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(text)) return null;
    return double.tryParse(text.replaceAll(',', '.'));
  }

  static double? _fraction(String numerator, String denominator) {
    final bottom = double.parse(denominator);
    if (bottom == 0) return null;
    return double.parse(numerator) / bottom;
  }

  /// Wandelt eine Mengenangabe inklusive Spanne („1-2", „1–2") um.
  static Amount? parseAmount(String input) {
    final parts = input.trim().split(RegExp(r'\s*[-–—]\s*'));
    if (parts.length > 2) return null;
    final first = parseNumber(parts.first);
    if (first == null) return null;
    if (parts.length == 1) return Amount(first);
    final second = parseNumber(parts.last);
    if (second == null || second < first) return null;
    return Amount(first, second);
  }

  /// Zerlegt eine Zutatenzeile in Menge, Einheit und Zutat.
  static IngredientLine parseLine(String text) {
    final clean = text.trim();
    final match = _leadingAmount.firstMatch(clean);
    final amount = match == null ? null : parseAmount(match.group(1)!);
    // „0-2“ zählt wie jede Spanne mit der größeren Menge; Mengen über der
    // Obergrenze sind keine Mengenangabe.
    if (match == null ||
        amount == null ||
        amount.maximum <= 0 ||
        amount.maximum > maxQuantity) {
      return IngredientLine(
        original: clean,
        amount: null,
        amountText: '',
        unit: null,
        name: clean,
      );
    }
    final amountText = match.group(1)!.trim();
    final rest = clean.substring(match.end).trim();

    // Einheit direkt an der Zahl („250g") oder als eigenes Wort („250 g").
    final unitMatch = RegExp(r'^(\S+)\s*(.*)$').firstMatch(rest);
    if (unitMatch != null) {
      final unit = Units.normalize(unitMatch.group(1)!);
      final name = unitMatch.group(2)!.trim();
      if (unit != null && name.isNotEmpty) {
        return IngredientLine(
          original: clean,
          amount: amount,
          amountText: amountText,
          unit: unit,
          name: name,
        );
      }
    }
    return IngredientLine(
      original: clean,
      amount: amount,
      amountText: amountText,
      unit: null,
      name: rest,
    );
  }

  /// Zahl für die Anzeige: höchstens zwei Nachkommastellen, deutsches Komma.
  static String formatNumber(double value) {
    if (!value.isFinite) return '–';
    final rounded = (value * 100).roundToDouble() / 100;
    if (rounded == rounded.roundToDouble()) {
      return rounded.toStringAsFixed(0);
    }
    return rounded
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceAll('.', ',');
  }

  /// Rundet auf ein Vielfaches von [step]; positive Mengen werden nie zu 0.
  /// Mit [keepSmall] bleibt die genaue Menge stehen, wenn der kleinste
  /// Schritt mehr als das Doppelte wäre (0,1 TL statt ¼ TL). Bei Stück
  /// bleibt es beim halben Stück als kleinster Menge.
  static double _roundTo(double value, double step, {bool keepSmall = true}) {
    if (!value.isFinite) return value;
    final rounded = (value / step).roundToDouble() * step;
    if (rounded > 0 || value <= 0) return rounded;
    return !keepSmall || step <= value * 2 ? step : value;
  }

  /// Rundet eine skalierte Menge küchentauglich und wählt die passende
  /// Einheit (z. B. 1500 g → 1,5 kg). [unit] ist kanonisch oder `null`.
  static ({double value, String? unit}) roundForKitchen(
    double value,
    String? unit,
  ) {
    if (unit == null) {
      return (value: _roundTo(value, 0.5, keepSmall: false), unit: null);
    }
    switch (Units.kindOf(unit)) {
      case UnitKind.mass:
      case UnitKind.volume:
        final base = Units.toBase(value, unit)!;
        final isMass = base.unit == Units.gram;
        // Sehr kleine Gewichte bleiben in Milligramm (3 mg × 2 = 6 mg).
        if (isMass && base.value < 0.5) {
          return (value: _roundTo(base.value * 1000, 1), unit: 'mg');
        }
        if (base.value >= 1000) {
          return (
            value: _roundTo(base.value / 1000, 0.01),
            unit: isMass ? Units.kilogram : Units.liter,
          );
        }
        return (
          value: base.value < 10
              ? _roundTo(base.value, 0.5)
              : _roundTo(base.value, 1),
          unit: base.unit,
        );
      case UnitKind.spoon:
        return (value: _roundTo(value, value < 1 ? 0.25 : 0.5), unit: unit);
      case UnitKind.count:
        return (value: _roundTo(value, 0.5, keepSmall: false), unit: unit);
      case UnitKind.pinch:
        return (value: value, unit: unit);
    }
  }

  /// Text einer gerundeten Menge mit Einheit, z. B. „1,5 kg" oder „1–2".
  static String formatAmount(Amount amount, String? unit) {
    final lower = roundForKitchen(amount.value, unit);
    var text = formatNumber(lower.value);
    var displayUnit = lower.unit;
    if (amount.upper != null) {
      final upper = roundForKitchen(amount.upper!, unit);
      if (upper.unit == lower.unit) {
        text = upper.value == lower.value
            ? text
            : '$text–${formatNumber(upper.value)}';
      } else {
        // Untere und obere Grenze landen in verschiedenen Einheiten
        // (z. B. 800 g–1,2 kg): beide Grenzen vollständig anzeigen.
        text = '$text ${lower.unit}–${formatNumber(upper.value)}';
        displayUnit = upper.unit;
      }
    }
    return displayUnit == null ? text : '$text $displayUnit';
  }

  /// Gespeicherte Menge für Listen („1,5 kg“, „3 Stück“); 0 bedeutet „ohne
  /// Mengenangabe“ und ergibt einen leeren Text.
  static String formatStored(double quantity, String unit) =>
      quantity > 0 && quantity.isFinite
      ? formatAmount(Amount(quantity), unit)
      : '';

  /// Gespeicherte Menge für VoiceOver mit ausgeschriebener Einheit
  /// („2 Liter“, „500 Gramm“); 0 ergibt einen leeren Text.
  static String spokenStored(double quantity, String unit) {
    if (quantity <= 0 || !quantity.isFinite) return '';
    final rounded = roundForKitchen(quantity, unit);
    final text = formatNumber(rounded.value);
    final spokenUnit = rounded.unit;
    return spokenUnit == null
        ? text
        : '$text ${Units.spoken(spokenUnit, rounded.value)}';
  }

  /// Rechnet eine Zutatenzeile von [original] auf [target] Portionen um.
  /// Zeilen ohne Menge, mit Prise/Msp. oder „nach Geschmack" bleiben
  /// unverändert.
  static String scaleIngredient(String text, int original, int target) {
    if (original <= 0 || original == target) return text;
    final line = parseLine(text);
    if (!line.isScalable) return text;
    final scaled = line.amount!.scaled(target / original);
    return '${formatAmount(scaled, line.unit)} ${line.name}'.trim();
  }
}
