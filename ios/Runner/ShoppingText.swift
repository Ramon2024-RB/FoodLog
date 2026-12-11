import Foundation

// Textlogik des Siri-Kurzbefehls „Zur Einkaufsliste hinzufügen“.
//
// Nachbau der Dart-Fachlogik, damit Siri dieselben Artikel anlegt wie die
// App: Aufteilen und Zahlwörter (lib/domain/shopping_input.dart), Menge und
// Einheit (lib/domain/quantity.dart, lib/domain/units.dart),
// Vergleichsschlüssel (lib/domain/ingredient_names.dart), Umrechnung
// (lib/domain/conversions.dart, IngredientMatcher.shoppingQuantity) und
// Abteilungen (lib/domain/departments.dart). Änderungen dort hier
// nachziehen.
//
// Referenzfälle – identisch in test/domain/shopping_input_test.dart und
// ios/RunnerTests/RunnerTests.swift:
//   "Milch, 2 Eier und Tomaten"     → Milch | 2 Eier | Tomaten
//   "Milch; Butter\nKäse & Brot sowie Salz" → Milch | Butter | Käse | Brot | Salz
//   "1,5 kg Mehl, Zucker"           → 1,5 kg Mehl | Zucker
//   "Bitte noch Brot, etwas Petersilie und Eier." → Brot | Petersilie | Eier
//   "ein paar Äpfel!"               → Äpfel
//   "Mundwasser und Hundefutter"    → Mundwasser | Hundefutter
//   "" und " , und ; . "            → keine Artikel
//   "Milch, 2 Eier und 1,5 kg Mehl" → Milch (ohne Menge), Eier 2 Stück, Mehl 1,5 kg
//   "zwei Liter Milch und eine Gurke" → Milch 2 l, Gurke 1 Stück
//   "eineinhalb Kilo Kartoffeln"    → Kartoffeln 1,5 kg
//   "Fünf Packungen Nudeln"         → Nudeln 5 Packung
//   "Eins"                          → Eins (ohne Menge)
//   "milch und 3 äpfel"             → Milch (ohne Menge), Äpfel 3 Stück
//   "2-3 Zwiebeln"                  → Zwiebeln 3 Stück
//   "ein halbes Kilo Mehl"          → Mehl 0,5 kg
//   "einen halben Liter Milch"      → Milch 0,5 l
//   "ein Pfund Hackfleisch"         → Hackfleisch 500 g
//   "ein Dutzend Eier"              → Eier 12 Stück
//   "zwei bis drei Zwiebeln"        → Zwiebeln 3 Stück
//   "0-2 Eier"                      → Eier 2 Stück
//   "1.000 g Mehl" / "1.5 kg Mehl"  → Mehl 1000 g / Mehl 1,5 kg
//   "200000 g Mehl"                 → 200000 g Mehl (über der Obergrenze)
//   "Milch\r\nButter\rKäse"         → Milch | Butter | Käse
//   "fünf Äpfel" mit zerlegten Umlauten → Äpfel 5 Stück

/// Ein Artikel für die Einkaufsliste; `quantity` 0 bedeutet „ohne
/// Mengenangabe“.
struct ShoppingEntry: Equatable, Sendable {
  let name: String
  let quantity: Double
  let unit: String
}

enum ShoppingText {
  static let piece = "Stück"
  static let gram = "g"

  // MARK: - Aufteilen gesprochener Sätze

  /// Teilt einen gesprochenen Satz in einzelne Artikeltexte: Komma (nicht in
  /// „1,5“), Semikolon, Zeilenumbruch, „&“ sowie die Wörter „und“ und
  /// „sowie“ mit Leerraum davor und danach. Die Prüfung läuft wie der
  /// reguläre Ausdruck der Dart-Seite von links nach rechts.
  static func split(_ text: String) -> [String] {
    // Normalform C wie Units.composeAccents auf der Dart-Seite.
    let characters = Array(text.precomposedStringWithCanonicalMapping)
    var parts: [String] = []
    var current = ""
    var index = 0
    while index < characters.count {
      let character = characters[index]
      var next: Int?
      if character == "," {
        let digitBefore = index > 0 && isDigit(characters[index - 1])
        let digitAfter = index + 1 < characters.count && isDigit(characters[index + 1])
        next = digitBefore && digitAfter ? nil : index + 1
      } else if character == ";" || character == "\n" || character == "\r\n"
        || character == "\r" || character == "&"
      {
        next = index + 1
      } else if character.isWhitespace {
        next = wordSeparatorEnd(characters, from: index)
      }
      if let next {
        parts.append(current)
        current = ""
        index = next
      } else {
        current.append(character)
        index += 1
      }
    }
    parts.append(current)
    return parts.map(clean).filter { !$0.isEmpty }
  }

  // Leerraum, „und“ oder „sowie“ (Groß-/Kleinschreibung egal), Leerraum;
  // liefert die Position danach oder `nil`.
  private static func wordSeparatorEnd(_ characters: [Character], from start: Int) -> Int? {
    let wordStart = skipSpaces(characters, from: start)
    for word in ["und", "sowie"] {
      let wordEnd = wordStart + word.count
      guard wordEnd <= characters.count,
        String(characters[wordStart..<wordEnd]).lowercased() == word
      else { continue }
      let end = skipSpaces(characters, from: wordEnd)
      return end > wordEnd ? end : nil
    }
    return nil
  }

  /// Zerlegt einen gesprochenen Satz in Artikel mit Menge und Einheit.
  /// Gesprochene Mengen werden umgerechnet: „ein halbes Kilo Mehl“ →
  /// 0,5 kg, „ein Pfund Hackfleisch“ → 500 g, „ein Dutzend Eier“ → 12,
  /// „zwei bis drei Zwiebeln“ → 3 (Spanne zählt mit der größeren Menge).
  static func parseSpoken(_ text: String) -> [ShoppingEntry] {
    split(text).map { capitalized(parse(spokenAmount($0))) }
  }

  /// Zerlegt eine Zeile wie „2 l Milch“ in Menge, Einheit und Name. Ohne
  /// Zahl wird der Artikel ohne Mengenangabe übernommen.
  static func parse(_ text: String) -> ShoppingEntry {
    let trimmed = trim(text)
    guard let line = parseLine(trimmed), !trim(line.name).isEmpty else {
      return ShoppingEntry(name: trimmed, quantity: 0, unit: piece)
    }
    return ShoppingEntry(name: trim(line.name), quantity: line.amount, unit: line.unit ?? piece)
  }

  private static let leadingFillers = ["ein paar", "etwas", "noch", "bitte", "auch"]

  private static func clean(_ part: String) -> String {
    var text = trim(part)
    while let last = text.last, ".!?".contains(last) {
      text.removeLast()
    }
    text = trim(text)
    var removed = true
    while removed {
      removed = false
      for filler in leadingFillers {
        let lower = text.lowercased()
        guard lower.hasPrefix(filler) else { continue }
        let rest = text.dropFirst(filler.count)
        guard let next = rest.first, next.isWhitespace else { continue }
        text = String(rest.drop(while: \.isWhitespace))
        removed = true
      }
    }
    return trim(text)
  }

  private static let numberWords: [String: String] = [
    "ein": "1", "eine": "1", "einen": "1", "eins": "1", "zwei": "2", "drei": "3",
    "vier": "4", "fünf": "5", "sechs": "6", "sieben": "7", "acht": "8", "neun": "9",
    "zehn": "10", "elf": "11", "zwölf": "12", "eineinhalb": "1,5", "anderthalb": "1,5",
    "zweieinhalb": "2,5",
  ]

  // Mengenwörter nach der Zahl: Faktor und Einheit, die sie ersetzen.
  private static let amountWords: [String: (factor: Double, unit: String?)] = [
    "pfund": (500, gram), "dutzend": (12, nil),
  ]

  private static let halfWords: Set<String> = ["halbe", "halben", "halber", "halbes"]

  // Wandelt gesprochene Mengen am Anfang eines Artikels in Ziffern um (wie
  // ShoppingInput._spokenAmount).
  private static func spokenAmount(_ item: String) -> String {
    var words = item.split(whereSeparator: \.isWhitespace).map(String.init)
    guard words.count >= 2 else { return item }
    // „ein halbes Kilo“, „einen halben Liter“, „halbe Gurke“
    let halfAt = numberWords[words[0].lowercased()] == "1" ? 1 : 0
    if words.count > halfAt + 1, halfWords.contains(words[halfAt].lowercased()) {
      words = ["0,5"] + words.dropFirst(halfAt + 1)
    } else if let number = numberWords[words[0].lowercased()] {
      words = [number] + words.dropFirst()
    }
    // „zwei bis drei Zwiebeln“ → „2-3 Zwiebeln“
    if words.count > 3, words[1].lowercased() == "bis" {
      let upper = numberWords[words[2].lowercased()] ?? words[2]
      if singleNumber(words[0]) != nil, singleNumber(upper) != nil {
        words = ["\(words[0])-\(upper)"] + words.dropFirst(3)
      }
    }
    // „1 Pfund Hackfleisch“ → „500 g Hackfleisch“, „1 Dutzend Eier“ → „12 Eier“
    if words.count > 2, let word = amountWords[words[1].lowercased()],
      let value = singleNumber(words[0])
    {
      words = [formatNumber(value * word.factor)] + (word.unit.map { [$0] } ?? [])
        + words.dropFirst(2)
    }
    return words.joined(separator: " ")
  }

  // Ein Wort, das genau eine Zahl ist (wie Quantities.parseNumber).
  private static func singleNumber(_ word: String) -> Double? {
    let characters = Array(word)
    guard let result = number(in: characters, from: 0), result.end == characters.count,
      let value = result.value, value.isFinite
    else { return nil }
    return value
  }

  // Zahl mit höchstens zwei Nachkommastellen und deutschem Komma (wie
  // Quantities.formatNumber).
  private static func formatNumber(_ value: Double) -> String {
    let rounded = (value * 100).rounded() / 100
    if rounded == rounded.rounded() { return String(format: "%.0f", rounded) }
    var text = String(format: "%.2f", rounded)
    while text.hasSuffix("0") { text.removeLast() }
    return text.replacingOccurrences(of: ".", with: ",")
  }

  private static func capitalized(_ entry: ShoppingEntry) -> ShoppingEntry {
    guard let first = entry.name.first else { return entry }
    return ShoppingEntry(
      name: first.uppercased() + entry.name.dropFirst(),
      quantity: entry.quantity,
      unit: entry.unit
    )
  }

  static func trim(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func isDigit(_ character: Character) -> Bool {
    character >= "0" && character <= "9"
  }

  // MARK: - Menge und Einheit (wie Quantities.parseLine)

  private static let fractions: [Character: Double] = [
    "½": 1.0 / 2, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "¼": 1.0 / 4, "¾": 3.0 / 4, "⅕": 1.0 / 5,
    "⅖": 2.0 / 5, "⅗": 3.0 / 5, "⅘": 4.0 / 5, "⅙": 1.0 / 6, "⅚": 5.0 / 6, "⅐": 1.0 / 7,
    "⅛": 1.0 / 8, "⅜": 3.0 / 8, "⅝": 5.0 / 8, "⅞": 7.0 / 8, "⅑": 1.0 / 9, "⅒": 1.0 / 10,
  ]

  static let maxQuantity = 100_000.0

  private static let dashes: Set<Character> = ["-", "–", "—"]
  private static let slashes: Set<Character> = ["/", "⁄"]

  /// Menge (bei Spannen die größere), kanonische Einheit oder `nil` und Name.
  /// `nil`, wenn die Zeile nicht mit einer gültigen Menge über 0 beginnt.
  private static func parseLine(_ text: String) -> (amount: Double, unit: String?, name: String)? {
    let characters = Array(text)
    guard let first = number(in: characters, from: 0) else { return nil }
    var amount = first.value
    var end = first.end
    var cursor = skipSpaces(characters, from: end)
    if cursor < characters.count, dashes.contains(characters[cursor]) {
      cursor = skipSpaces(characters, from: cursor + 1)
      if let second = number(in: characters, from: cursor) {
        // Spanne: zählt mit der oberen Grenze; „3-2“ ist keine Menge.
        if let lower = first.value, let upper = second.value, upper >= lower {
          amount = upper
        } else {
          amount = nil
        }
        end = second.end
      }
    }
    // Mengen über der Obergrenze (wie Quantities.maxQuantity) sind keine
    // Mengenangabe.
    guard let amount, amount > 0, amount <= maxQuantity else { return nil }
    let rest = trim(String(characters[end...]))
    let words = rest.split(maxSplits: 1, whereSeparator: \.isWhitespace).map(String.init)
    if let word = words.first, let unit = normalizeUnit(word), words.count == 2 {
      let name = trim(words[1])
      if !name.isEmpty { return (amount, unit, name) }
    }
    return (amount, nil, rest)
  }

  /// Eine Zahl ab `start`: gemischter Bruch („1 1/2“), Zahl mit Unicode-Bruch
  /// („1½“), Bruch („1/2“), Unicode-Bruch („½“) oder Dezimalzahl („1,5“), in
  /// dieser Reihenfolge wie im regulären Ausdruck der Dart-Seite. `value` ist
  /// `nil` bei einem Bruch mit Nenner 0.
  private static func number(in characters: [Character], from start: Int)
    -> (value: Double?, end: Int)?
  {
    guard start < characters.count else { return nil }
    if let fraction = fractions[characters[start]] {
      return (fraction, start + 1)
    }
    guard let whole = digits(characters, from: start) else { return nil }
    let wholeValue = Double(whole.text) ?? 0

    // Gemischter Bruch: Ziffern, Leerraum, Ziffern, Bruchstrich, Ziffern.
    let afterSpace = skipSpaces(characters, from: whole.end)
    if afterSpace > whole.end, let numerator = digits(characters, from: afterSpace),
      let slashEnd = slash(characters, from: numerator.end),
      let denominator = digits(characters, from: slashEnd)
    {
      let fraction = ratio(numerator.text, denominator.text)
      return (fraction.map { wholeValue + $0 }, denominator.end)
    }
    // Zahl mit Unicode-Bruch, auch mit Leerraum dazwischen.
    if afterSpace < characters.count, let fraction = fractions[characters[afterSpace]] {
      return (wholeValue + fraction, afterSpace + 1)
    }
    // Einfacher Bruch.
    if let slashEnd = slash(characters, from: whole.end),
      let denominator = digits(characters, from: slashEnd)
    {
      return (ratio(whole.text, denominator.text), denominator.end)
    }
    // Zahl mit Tausenderpunkt („1.000“, „1.000,5“): höchstens drei Ziffern
    // vorn, dann Gruppen aus Punkt und genau drei Ziffern, danach weder
    // Ziffer noch Punkt.
    if whole.text.count <= 3, let grouped = thousands(characters, whole: whole) {
      return grouped
    }
    // Dezimalzahl mit Komma oder Punkt.
    if whole.end < characters.count, characters[whole.end] == "," || characters[whole.end] == ".",
      let decimals = digits(characters, from: whole.end + 1)
    {
      return (Double("\(whole.text).\(decimals.text)"), decimals.end)
    }
    return (wholeValue, whole.end)
  }

  private static func thousands(_ characters: [Character], whole: (text: String, end: Int))
    -> (value: Double?, end: Int)?
  {
    var text = whole.text
    var end = whole.end
    while end < characters.count, characters[end] == ".",
      let group = digits(characters, from: end + 1), group.text.count >= 3
    {
      guard group.text.count == 3 else { return nil }
      text += group.text
      end = group.end
    }
    guard end > whole.end else { return nil }
    if end < characters.count, isDigit(characters[end]) || characters[end] == "." {
      return nil
    }
    if end < characters.count, characters[end] == ",", let decimals = digits(characters, from: end + 1) {
      return (Double("\(text).\(decimals.text)"), decimals.end)
    }
    return (Double(text), end)
  }

  private static func digits(_ characters: [Character], from start: Int) -> (text: String, end: Int)? {
    var end = start
    while end < characters.count, isDigit(characters[end]) {
      end += 1
    }
    guard end > start else { return nil }
    return (String(characters[start..<end]), end)
  }

  // Bruchstrich mit optionalem Leerraum davor und danach; liefert die
  // Position danach.
  private static func slash(_ characters: [Character], from start: Int) -> Int? {
    let position = skipSpaces(characters, from: start)
    guard position < characters.count, slashes.contains(characters[position]) else { return nil }
    return skipSpaces(characters, from: position + 1)
  }

  private static func skipSpaces(_ characters: [Character], from start: Int) -> Int {
    var position = start
    while position < characters.count, characters[position].isWhitespace {
      position += 1
    }
    return position
  }

  private static func ratio(_ numerator: String, _ denominator: String) -> Double? {
    guard let top = Double(numerator), let bottom = Double(denominator), bottom != 0 else {
      return nil
    }
    return top / bottom
  }

  // MARK: - Einheiten (wie Units)

  /// Vereinfacht Text für Vergleiche: Kleinschreibung, Umlaute
  /// ausgeschrieben, Akzente und Satzzeichen entfernt.
  static func simplify(_ text: String) -> String {
    var result = ""
    for character in trim(text.precomposedStringWithCanonicalMapping).lowercased() {
      switch character {
      case "ä": result += "ae"
      case "ö": result += "oe"
      case "ü": result += "ue"
      case "ß": result += "ss"
      case "é", "è", "ê", "ë": result += "e"
      case "á", "à", "â": result += "a"
      case "í", "ì", "î", "ï": result += "i"
      case "ó", "ò", "ô": result += "o"
      case "ú", "ù", "û": result += "u"
      case "ç": result += "c"
      default:
        if character.isASCII && (character.isLetter || character.isNumber) {
          result.append(character)
        } else {
          result += " "
        }
      }
    }
    return result.split(separator: " ").joined(separator: " ")
  }

  static func normalizeUnit(_ raw: String) -> String? {
    let key = simplify(raw)
    guard !key.isEmpty else { return nil }
    return ShoppingTerms.unitAliases[key]
  }

  private enum UnitKind { case mass, volume, spoon, count, pinch }

  private static func kind(of unit: String) -> UnitKind {
    switch unit {
    case "g", "kg", "mg": return .mass
    case "ml", "l": return .volume
    case "EL", "TL": return .spoon
    case "Prise", "Msp.": return .pinch
    default: return .count
    }
  }

  private static func toBase(_ value: Double, _ unit: String) -> (value: Double, unit: String)? {
    guard value.isFinite, value >= 0 else { return nil }
    let canonical = normalizeUnit(unit) ?? unit
    switch canonical {
    case "kg": return (value * 1000, "g")
    case "mg": return (value / 1000, "g")
    case "l": return (value * 1000, "ml")
    case "EL": return (value * 15, "ml")
    case "TL": return (value * 5, "ml")
    case "Prise", "Msp.": return nil
    default: return (value, canonical)
    }
  }

  // MARK: - Vergleichsschlüssel (wie IngredientNames.key)

  /// Vergleichsschlüssel eines Artikelnamens: ohne Eigenschafts- und
  /// Füllwörter, Singular, Synonyme zusammengefasst.
  static func nameKey(_ input: String) -> String {
    let base = baseKey(input)
    guard !base.isEmpty else { return base }
    return synonyms[base] ?? base
  }

  private static let synonyms: [String: String] = {
    var table: [String: String] = [:]
    for group in ShoppingTerms.synonymGroups {
      let target = baseKey(group.name)
      table[target] = target
      for word in group.words {
        table[baseKey(word)] = target
      }
    }
    return table
  }()

  private static let phrases = [
    "nach geschmack", "nach belieben", "nach bedarf", "zum bestreuen", "zum braten",
    "zum anbraten", "zum einfetten", "zum garnieren", "zum bestaeuben", "zum frittieren",
    "zum servieren", "fuer die form", "aus der muehle", "frisch gemahlen", "n b",
  ]

  private static func baseKey(_ input: String) -> String {
    var text = withoutParentheses(input)
    if let comma = text.firstIndex(of: ",") {
      text = String(text[..<comma])
    }
    var padded = " \(simplify(text)) "
    var changed = true
    while changed {
      changed = false
      for phrase in phrases where padded.contains(" \(phrase) ") {
        padded = padded.replacingOccurrences(of: " \(phrase) ", with: " ")
        changed = true
      }
    }
    return padded.split(separator: " ").map(String.init)
      .filter { $0.count > 1 }
      .filter { !$0.allSatisfy(isDigit) }
      .filter { !ShoppingTerms.fillers.contains($0) }
      .filter { !isAdjective($0) }
      .map(singular)
      .joined(separator: " ")
  }

  // Entfernt „(…)“; eine Klammer ohne Gegenstück bleibt stehen.
  private static func withoutParentheses(_ text: String) -> String {
    var result = text
    while let open = result.firstIndex(of: "("),
      let close = result[open...].firstIndex(of: ")")
    {
      result.replaceSubrange(open...close, with: " ")
    }
    return result
  }

  private static func isAdjective(_ token: String) -> Bool {
    if ShoppingTerms.adjectiveStems.contains(token) { return true }
    for ending in ["e", "er", "es", "en", "em"]
    where token.count > ending.count && token.hasSuffix(ending) {
      if ShoppingTerms.adjectiveStems.contains(String(token.dropLast(ending.count))) {
        return true
      }
    }
    return false
  }

  private static func singular(_ token: String) -> String {
    var word = ShoppingTerms.irregularPlurals[token] ?? token
    if word.count <= 4 { return word }
    if word.hasSuffix("s") && !word.hasSuffix("ss") {
      word.removeLast()
    }
    if word.count > 4 && (word.hasSuffix("en") || word.hasSuffix("ln") || word.hasSuffix("rn")) {
      word.removeLast()
    }
    if word.count > 4 && word.hasSuffix("e") {
      word.removeLast()
    }
    return word
  }

  // MARK: - Umrechnung (wie IngredientConversions)

  private static func keyed(_ table: [String: Double]) -> [String: Double] {
    var result: [String: Double] = [:]
    for (name, value) in table {
      result[nameKey(name)] = value
    }
    return result
  }

  private static let pieceTable = keyed(ShoppingTerms.gramsPerPiece)
  private static let spoonTable = keyed(ShoppingTerms.gramsPerTablespoon)
  private static let liquidKeys = Set(ShoppingTerms.liquids.map(nameKey))

  /// Rechnet `value` von `fromUnit` in `toUnit` um; `nil`, wenn das für
  /// diesen Artikel nicht sinnvoll geht.
  static func convert(_ value: Double, from fromUnit: String, to toUnit: String, key: String)
    -> Double?
  {
    let from = normalizeUnit(fromUnit) ?? fromUnit
    let to = normalizeUnit(toUnit) ?? toUnit
    if from == to { return value }
    guard let source = toBase(value, from), let target = toBase(1, to) else { return nil }
    // Löffel sind für trockene Zutaten ein Gewicht, keine Volumenangabe.
    let spoonToVolume = (kind(of: from) == .spoon) != (kind(of: to) == .spoon)
    if source.unit == target.unit && !(spoonToVolume && !liquidKeys.contains(key)) {
      return source.value / target.value
    }
    guard let sourceGrams = grams(value, from, key), let targetGrams = grams(1, to, key),
      targetGrams > 0
    else { return nil }
    return sourceGrams / targetGrams
  }

  private static func grams(_ value: Double, _ unit: String, _ key: String) -> Double? {
    let canonical = normalizeUnit(unit) ?? unit
    switch kind(of: canonical) {
    case .mass:
      return toBase(value, canonical)?.value
    case .volume:
      return liquidKeys.contains(key) ? toBase(value, canonical)?.value : nil
    case .spoon:
      let tablespoons = canonical == "TL" ? value * (1.0 / 3.0) : value
      if let perSpoon = spoonTable[key] { return tablespoons * perSpoon }
      return liquidKeys.contains(key) ? toBase(value, canonical)?.value : nil
    case .count:
      guard canonical == piece, let perPiece = pieceTable[key] else { return nil }
      return value * perPiece
    case .pinch:
      return nil
    }
  }

  /// Menge in einheitlicher Grundeinheit (g, ml oder Zähleinheit) wie
  /// ShoppingStorage._normalized.
  static func normalized(_ quantity: Double, unit: String, key: String)
    -> (quantity: Double, unit: String)
  {
    let canonical = normalizeUnit(unit) ?? trim(unit)
    if quantity <= 0 {
      return (0, canonical.isEmpty ? piece : canonical)
    }
    if kind(of: canonical) == .spoon,
      let weight = convert(quantity, from: canonical, to: gram, key: key)
    {
      return (weight, gram)
    }
    guard let base = toBase(quantity, canonical) else { return (quantity, canonical) }
    return (base.value, base.unit)
  }

  // MARK: - Abteilungen (wie Departments.suggest)

  /// Abteilung per Stichwort oder `nil`. Es gewinnt das längste passende
  /// Stichwort; kurze (bis 3 Zeichen) nur am Wortende.
  static func suggestDepartment(_ name: String) -> String? {
    let simplified = simplify(name)
    guard !simplified.isEmpty else { return nil }
    let text = " \(simplified) "
    var best: String?
    var bestLength = 0
    for entry in ShoppingTerms.departmentKeywords {
      for keyword in entry.keywords where keyword.count > bestLength {
        let matches = keyword.count <= 3 ? text.contains("\(keyword) ") : text.contains(keyword)
        if matches {
          best = entry.department
          bestLength = keyword.count
        }
      }
    }
    return best
  }

  // MARK: - Antwort

  /// Bestätigung für Siri, z. B. „Milch und Eier stehen auf deiner
  /// Einkaufsliste.“
  static func confirmation(for names: [String]) -> String {
    var unique: [String] = []
    for name in names where !unique.contains(where: { $0.lowercased() == name.lowercased() }) {
      unique.append(name)
    }
    guard let last = unique.last else { return "" }
    if unique.count == 1 {
      return "\(last) steht auf deiner Einkaufsliste."
    }
    let list = unique.dropLast().joined(separator: ", ")
    return "\(list) und \(last) stehen auf deiner Einkaufsliste."
  }
}

/// Wortlisten der Dart-Fachlogik (Schlüssel in vereinfachter Schreibweise wie
/// dort).
enum ShoppingTerms {
  // Stichwörter je Abteilung (lib/domain/departments.dart, gleiche Reihenfolge).
  static let departmentKeywords: [(department: String, keywords: [String])] = [
    ("produce", [
      "apfel", "aepfel", "banane", "birne", "zitrone", "limette", "orange", "mandarine", "traube",
      "beere", "kirsche", "pfirsich", "mango", "ananas", "melone", "kiwi", "avocado", "tomate",
      "gurke", "paprika", "zucchini", "aubergine", "karotte", "moehre", "kartoffel", "zwiebel",
      "schalotte", "knoblauch", "lauch", "porree", "sellerie", "brokkoli", "blumenkohl", "kohl",
      "spinat", "salat", "rucola", "champignon", "pilz", "ingwer", "petersilie", "schnittlauch",
      "basilikum", "koriander", "dill", "minze", "radieschen", "rote bete", "kuerbis", "spargel",
      "fenchel", "maiskolben", "suesskartoffel", "chili", "pastinake", "kohlrabi", "gruene bohnen",
      "zuckererbsen", "clementine",
    ]),
    ("bakery", [
      "brot", "broetchen", "baguette", "toast", "brezel", "croissant", "knaeckebrot", "semmel",
      "ciabatta", "fladenbrot", "wrap", "tortilla",
    ]),
    ("chilled", [
      "milch", "butter", "sahne", "schmand", "quark", "joghurt", "kaese", "mozzarella", "parmesan",
      "feta", "frischkaese", "ricotta", "mascarpone", "creme fraiche", "ei", "eier", "eigelb",
      "eiweiss", "buttermilch", "kefir", "margarine", "hefe", "frischhefe", "tofu", "pudding",
      "blaetterteig", "pizzateig", "gnocchi", "saure sahne", "schmelzkaese", "gouda", "emmentaler",
      "skyr", "sauerrahm",
    ]),
    ("meatFish", [
      "fleisch", "hack", "hackfleisch", "faschiert", "rind", "schwein", "haehnchen", "huehnchen",
      "huhn", "pute", "truthahn", "lamm", "wurst", "schinken", "speck", "salami", "bacon", "lachs",
      "entenbrust", "fisch", "forelle", "kabeljau", "garnele", "shrimps", "filet", "schnitzel",
      "gulasch", "bratwurst", "kassler",
    ]),
    ("frozen", [
      "tk", "tiefkuehl", "tiefgekuehlt", "gefroren", "eiscreme", "speiseeis", "pommes",
      "fischstaebchen",
    ]),
    ("pantry", [
      "nudel", "nudeln", "pasta", "spaghetti", "penne", "fusilli", "reis", "linse", "kichererbse",
      "dose", "konserve", "passierte tomaten", "stueckige tomaten", "tomatenmark", "kokosmilch",
      "bruehe", "fond", "oel", "olivenoel", "rapsoel", "essig", "senf", "ketchup", "mayonnaise",
      "honig", "marmelade", "konfituere", "nutella", "erdnussbutter", "haferflocken", "muesli",
      "cornflakes", "couscous", "bulgur", "quinoa", "polenta", "gries", "griess", "nuss", "nuesse",
      "mandel", "walnuss", "haselnuss", "rosine", "thunfisch", "mais", "oliven", "sojasauce",
      "kaffee", "tee", "kakao", "schokolade", "kekse", "chips", "zwieback", "sauce", "pesto",
      "pfefferminztee", "kraeutertee",
    ]),
    ("spicesBaking", [
      "salz", "pfeffer", "paprikapulver", "paprika edelsuess", "curry", "kurkuma", "kreuzkuemmel",
      "kuemmel", "zimt", "muskat", "oregano", "thymian", "rosmarin", "lorbeer", "chiliflocken",
      "gewuerz", "mehl", "weizenmehl", "dinkelmehl", "zucker", "puderzucker", "vanillezucker",
      "vanille", "backpulver", "natron", "trockenhefe", "speisestaerke", "staerke", "gelatine",
      "kuvertuere", "streusel", "backkakao", "oblaten", "marzipan", "muskatnuss", "nelken",
      "sesam",
    ]),
    ("drinks", [
      "wasser", "mineralwasser", "sprudel", "saft", "limonade", "cola", "bier", "wein", "sekt",
      "schorle", "eistee", "sirup", "hafermilch", "sojamilch", "mandelmilch",
    ]),
    ("household", [
      "spuelmittel", "waschmittel", "toilettenpapier", "klopapier", "kuechenrolle",
      "kuechenpapier", "muellbeutel", "zahnpasta", "shampoo", "duschgel", "seife", "deo",
      "schwamm", "alufolie", "frischhaltefolie", "backpapier", "taschentuecher", "tabs",
      "reiniger", "windeln", "gefrierbeutel",
    ]),
  ]
  // Synonymgruppen (lib/domain/ingredient_names.dart).
  static let synonymGroups: [(name: String, words: [String])] = [
    ("Hackfleisch", [
      "Hack", "Faschiertes", "Faschierte", "Rinderhack", "Rinderhackfleisch", "Schweinehack",
      "Schweinehackfleisch", "Gemischtes Hack", "Gemischtes Hackfleisch", "Hackfleisch gemischt",
      "Hack gemischt", "Hackepeter",
    ]),
    ("Sahne", [
      "Schlagsahne", "Süße Sahne", "Schlagrahm", "Rahm", "Kochsahne", "Obers", "Schlagobers",
    ]),
    ("Saure Sahne", [
      "Sauerrahm",
    ]),
    ("Lauch", [
      "Porree", "Porreestange", "Lauchstange", "Lauchstangen",
    ]),
    ("Paprika", [
      "Paprikaschote", "Gemüsepaprika", "Spitzpaprika",
    ]),
    ("Paprikapulver", [
      "Paprika edelsüß", "Paprika rosenscharf",
    ]),
    ("Frühlingszwiebel", [
      "Lauchzwiebel", "Frühlingslauch", "Jungzwiebel",
    ]),
    ("Champignon", [
      "Pilz", "Egerling", "Speisepilz",
    ]),
    ("Mehl", [
      "Weizenmehl", "Auszugsmehl",
    ]),
    ("Ei", [
      "Eigelb", "Eiweiß", "Eidotter", "Eiklar", "Hühnerei", "Dotter",
    ]),
    ("Hefe", [
      "Frischhefe", "Trockenhefe", "Backhefe", "Germ",
    ]),
    ("Puderzucker", [
      "Staubzucker",
    ]),
    ("Zucker", [
      "Kristallzucker", "Haushaltszucker", "Feinzucker",
    ]),
    ("Öl", [
      "Olivenöl", "Rapsöl", "Sonnenblumenöl", "Pflanzenöl", "Speiseöl", "Bratöl", "Neutrales Öl",
    ]),
    ("Butter", [
      "Süßrahmbutter", "Markenbutter", "Sauerrahmbutter",
    ]),
    ("Milch", [
      "Vollmilch", "Frischmilch", "H-Milch", "Fettarme Milch",
    ]),
    ("Karotte", [
      "Möhre", "Mohrrübe", "Rüebli",
    ]),
    ("Kartoffel", [
      "Erdapfel", "Erdäpfel",
    ]),
    ("Tomate", [
      "Paradeiser", "Strauchtomate", "Rispentomate",
    ]),
    ("Knoblauch", [
      "Knoblauchzehe", "Knoblauchknolle",
    ]),
    ("Zwiebel", [
      "Gemüsezwiebel", "Speisezwiebel", "Haushaltszwiebel",
    ]),
    ("Quark", [
      "Magerquark", "Speisequark", "Topfen",
    ]),
    ("Wasser", [
      "Leitungswasser",
    ]),
    ("Salz", [
      "Speisesalz", "Meersalz", "Jodsalz", "Tafelsalz",
    ]),
    ("Speck", [
      "Bacon", "Speckwürfel", "Frühstücksspeck",
    ]),
    ("Hähnchenbrust", [
      "Hühnerbrust", "Hähnchenbrustfilet", "Hühnchenbrust", "Hühnerbrustfilet",
    ]),
    ("Speisestärke", [
      "Stärke", "Maisstärke",
    ]),
    ("Nudel", [
      "Pasta",
    ]),
    ("Brühe", [
      "Gemüsebrühe", "Gemüsefond",
    ]),
    ("Reis", [
      "Langkornreis",
    ]),
  ]
  // Eigenschaftswörter als Stamm (lib/domain/ingredient_names.dart).
  static let adjectiveStems: Set<String> = [
    "rot", "gruen", "gelb", "schwarz", "braun", "gross", "klein", "mittel", "mittelgross",
    "mittler", "weich", "kalt", "warm", "lauwarm", "heiss", "zimmerwarm", "zerlassen",
    "geschmolzen", "frisch", "gehackt", "gewuerfelt", "gerieben", "geschnitten", "gemahlen",
    "fein", "grob", "reif", "gekocht", "hartgekocht", "geschaelt", "entkernt", "halbiert",
    "geviertelt", "gepresst", "gestrichen", "gehaeuft", "ganz", "bio", "festkochend",
    "mehligkochend", "vorwiegend", "zart", "jung", "abgetropft", "aufgetaut", "tiefgekuehlt",
    "ungesalzen", "gesalzen", "blanchiert", "geputzt", "gewaschen", "gestiftelt", "gehobelt",
    "geraspelt", "zerdrueckt", "zerkleinert", "tk", "neutral",
  ]
  // Füllwörter (lib/domain/ingredient_names.dart).
  static let fillers: Set<String> = [
    "etwas", "ca", "circa", "evtl", "eventuell", "optional", "gr", "groesse", "type", "typ", "xl",
    "und", "oder", "stueck", "stk",
  ]
  // Unregelmäßige Plurale (lib/domain/ingredient_names.dart).
  static let irregularPlurals: [String: String] = [
    "eier": "ei",
    "aepfel": "apfel",
    "nuesse": "nuss",
    "walnuesse": "walnuss",
    "haselnuesse": "haselnuss",
    "erdnuesse": "erdnuss",
    "blaetter": "blatt",
    "lorbeerblaetter": "lorbeerblatt",
    "kraeuter": "kraut",
    "huehner": "huhn",
    "erdaepfel": "erdapfel",
  ]
  // Einheiten (lib/domain/units.dart): Schreibweise → kanonische Einheit.
  static let unitAliases: [String: String] = [
    "g": "g",
    "gr": "g",
    "gramm": "g",
    "kg": "kg",
    "kilo": "kg",
    "kilogramm": "kg",
    "mg": "mg",
    "milligramm": "mg",
    "ml": "ml",
    "milliliter": "ml",
    "l": "l",
    "ltr": "l",
    "liter": "l",
    "el": "EL",
    "essloeffel": "EL",
    "tl": "TL",
    "teeloeffel": "TL",
    "prise": "Prise",
    "prisen": "Prise",
    "msp": "Msp.",
    "messerspitze": "Msp.",
    "messerspitzen": "Msp.",
    "stueck": "Stück",
    "stk": "Stück",
    "st": "Stück",
    "knolle": "Stück",
    "knollen": "Stück",
    "zehe": "Zehe",
    "zehen": "Zehe",
    "bund": "Bund",
    "bunde": "Bund",
    "becher": "Becher",
    "dose": "Dose",
    "dosen": "Dose",
    "glas": "Glas",
    "glaeser": "Glas",
    "packung": "Packung",
    "packungen": "Packung",
    "pck": "Packung",
    "pkg": "Packung",
    "pack": "Packung",
    "paeckchen": "Packung",
    "flasche": "Flasche",
    "flaschen": "Flasche",
    "beutel": "Beutel",
    "scheibe": "Scheibe",
    "scheiben": "Scheibe",
  ]
  // Gewicht eines Stücks in Gramm (lib/domain/conversions.dart).
  static let gramsPerPiece: [String: Double] = [
    "Ei": 60,
    "Zwiebel": 80,
    "Schalotte": 30,
    "Kartoffel": 150,
    "Karotte": 80,
    "Tomate": 100,
    "Paprika": 150,
    "Apfel": 150,
    "Banane": 120,
    "Zitrone": 100,
    "Zucchini": 250,
    "Gurke": 400,
    "Butter": 250,
    "Hefe": 42,
  ]
  // Gewicht eines Esslöffels in Gramm (lib/domain/conversions.dart).
  static let gramsPerTablespoon: [String: Double] = [
    "Mehl": 10,
    "Zucker": 15,
    "Butter": 15,
    "Puderzucker": 10,
    "Speisestärke": 10,
    "Salz": 15,
    "Kakao": 8,
    "Haferflocken": 6,
    "Honig": 20,
    "Senf": 15,
    "Tomatenmark": 15,
    "Quark": 20,
    "Joghurt": 15,
    "Schmand": 15,
  ]
  // Flüssigkeiten: 1 ml ≈ 1 g (lib/domain/conversions.dart).
  static let liquids: [String] = [
    "Wasser", "Milch", "Sahne", "Saure Sahne", "Öl", "Brühe", "Wein", "Weißwein", "Rotwein",
    "Essig", "Saft", "Orangensaft", "Zitronensaft", "Buttermilch", "Kokosmilch", "Sojasauce",
    "Bier", "Hafermilch",
  ]
}
