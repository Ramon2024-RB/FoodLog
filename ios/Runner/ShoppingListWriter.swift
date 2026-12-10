import Foundation
import SQLite3

/// Schreibt Artikel des Siri-Kurzbefehls direkt in `foodlog.db`, ohne die
/// App zu öffnen.
///
/// Tabellen und Regeln wie in lib/data/schema.dart (Schemaversion 3) und
/// ShoppingStorage.addOrMerge (lib/data/shopping_storage.dart): Steht derselbe
/// Artikel offen auf der Liste, werden die Mengen in der Grundeinheit
/// summiert; sonst wird er mit gemerkter Abteilung, der Abteilung eines
/// gleichnamigen Vorratsartikels oder per Stichwort angelegt.
///
/// Die App liest die Datenbank über dieselbe System-SQLite (siehe
/// `hooks` in pubspec.yaml), damit sich die Dateisperren beider
/// Verbindungen im selben Prozess nicht stören.
enum ShoppingListWriter {
  /// Schemaversion, die dieser Code kennt (`DatabaseSchema.currentVersion`).
  static let schemaVersion: Int64 = 3

  /// Wartezeit bei gesperrter Datei wie `AppDatabase.busyTimeoutMilliseconds`.
  static let busyTimeoutMilliseconds: Int32 = 3000

  static let fileName = "foodlog.db"

  enum Outcome: Equatable, Sendable {
    /// Artikel gespeichert; Namen für die Bestätigung.
    case added([String])
    case nothingRecognized
    /// Datenbank fehlt oder hat eine andere Schemaversion.
    case appNotReady
  }

  /// Datenbank im Dokumente-Ordner der App.
  static var databaseURL: URL {
    URL.documentsDirectory.appending(path: fileName)
  }

  /// Zerlegt `text` in Artikel und speichert sie in einer Transaktion.
  static func add(_ text: String, to url: URL, now: Date = Date()) throws -> Outcome {
    let entries = ShoppingText.parseSpoken(text)
    guard !entries.isEmpty else { return .nothingRecognized }
    // Ohne Datei nichts anlegen: Das Schema erstellt nur die App.
    guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
      return .appNotReady
    }
    let database = try SQLiteDatabase(url: url, busyTimeout: busyTimeoutMilliseconds)
    let version = try database.query("PRAGMA user_version").first?.first?.integer
    guard version == schemaVersion else { return .appNotReady }

    let timestamp = Self.timestamp(now)
    try database.execute("BEGIN IMMEDIATE")
    do {
      for entry in entries {
        try addOrMerge(entry, in: database, timestamp: timestamp)
      }
      try database.execute("COMMIT")
    } catch {
      try? database.execute("ROLLBACK")
      throw error
    }
    return .added(entries.map(\.name))
  }

  /// Antwort für Siri.
  static func reply(for outcome: Outcome) -> String {
    switch outcome {
    case .added(let names):
      return ShoppingText.confirmation(for: names)
    case .nothingRecognized:
      return "Ich habe keinen Artikel verstanden. Bitte versuche es noch einmal."
    case .appNotReady:
      return "Öffne FoodLog einmal, dann klappt es."
    }
  }

  static let failureReply =
    "Das hat leider nicht geklappt. Bitte versuche es gleich noch einmal."

  private static func addOrMerge(
    _ entry: ShoppingEntry, in database: SQLiteDatabase, timestamp: String
  ) throws {
    let name = ShoppingText.trim(entry.name)
    guard !name.isEmpty, entry.quantity.isFinite, entry.quantity >= 0 else { return }
    let key = ShoppingText.nameKey(name)
    let added = ShoppingText.normalized(entry.quantity, unit: entry.unit, key: key)

    if !key.isEmpty, let match = try openMatch(in: database, key: key, unit: added.unit) {
      guard added.quantity > 0 else { return }
      let total: (quantity: Double, unit: String)
      if match.quantity <= 0 {
        total = added
      } else {
        guard
          let converted = ShoppingText.convert(
            added.quantity, from: added.unit, to: match.unit, key: key)
        else { return }
        total = ShoppingText.normalized(match.quantity + converted, unit: match.unit, key: key)
      }
      try database.run(
        "UPDATE shopping_items SET quantity = ?, unit = ?, updated_at = ? WHERE id = ?",
        [.real(roundQuantity(total.quantity)), .text(total.unit), .text(timestamp), .text(match.id)]
      )
      return
    }

    let departmentKey = try department(for: name, key: key, in: database)
    try database.run(
      """
      INSERT INTO shopping_items
        (id, name, quantity, unit, department, completed, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, 0, ?, ?)
      """,
      [
        .text(UUID().uuidString.lowercased()),
        .text(name),
        .real(roundQuantity(added.quantity)),
        .text(added.unit),
        .text(departmentKey),
        .text(timestamp),
        .text(timestamp),
      ]
    )
  }

  private struct OpenItem {
    let id: String
    let quantity: Double
    let unit: String
  }

  /// Offener Artikel mit gleichem Schlüssel und umrechenbarer Einheit, in der
  /// Reihenfolge der Liste (zuletzt geändert zuerst).
  private static func openMatch(in database: SQLiteDatabase, key: String, unit: String) throws
    -> OpenItem?
  {
    let rows = try database.query(
      """
      SELECT id, name, quantity, unit FROM shopping_items
      WHERE completed = 0
      ORDER BY updated_at DESC, name COLLATE NOCASE ASC
      """
    )
    for row in rows {
      guard let id = row[0].text, let name = row[1].text, let itemUnit = row[3].text,
        ShoppingText.nameKey(name) == key
      else { continue }
      let quantity = row[2].real ?? 0
      if quantity <= 0 || ShoppingText.convert(1, from: unit, to: itemUnit, key: key) != nil {
        return OpenItem(id: id, quantity: quantity, unit: itemUnit)
      }
    }
    return nil
  }

  /// Gemerkte Abteilung, dann gleichnamiger Vorratsartikel, dann Stichwort,
  /// sonst „Sonstiges“ (wie ShoppingStorage.departmentFor).
  private static func department(for name: String, key: String, in database: SQLiteDatabase)
    throws -> String
  {
    if !key.isEmpty {
      let remembered = try database.query(
        "SELECT department FROM item_departments WHERE name_key = ?", [.text(key)])
      if let department = remembered.first?.first?.text {
        return department
      }
      for row in try database.query("SELECT name, department FROM pantry_items") {
        if let pantryName = row[0].text, let department = row[1].text,
          ShoppingText.nameKey(pantryName) == key
        {
          return department
        }
      }
    }
    return ShoppingText.suggestDepartment(name) ?? "other"
  }

  private static func roundQuantity(_ value: Double) -> Double {
    (value * 1000).rounded() / 1000
  }

  /// Zeitstempel wie `DateTime.toIso8601String()` in der App (Ortszeit).
  static func timestamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
    return formatter.string(from: date)
  }
}

/// Wert einer Spalte oder eines Parameters.
enum SQLiteValue: Equatable, Sendable {
  case text(String)
  case real(Double)
  case integer(Int64)
  case null

  var text: String? {
    if case .text(let value) = self { return value }
    return nil
  }

  var integer: Int64? {
    if case .integer(let value) = self { return value }
    return nil
  }

  var real: Double? {
    switch self {
    case .real(let value): return value
    case .integer(let value): return Double(value)
    default: return nil
    }
  }
}

struct SQLiteError: Error, CustomStringConvertible {
  let code: Int32
  let message: String

  var description: String { "SQLite \(code): \(message)" }
}

/// Schlanke Verbindung zur System-SQLite; wird beim Freigeben geschlossen.
final class SQLiteDatabase {
  private let handle: OpaquePointer

  /// Öffnet eine bestehende Datei nur zum Lesen und Schreiben, ohne sie
  /// anzulegen.
  init(url: URL, busyTimeout: Int32) throws {
    var pointer: OpaquePointer?
    let status = sqlite3_open_v2(url.path(percentEncoded: false), &pointer, SQLITE_OPEN_READWRITE, nil)
    guard status == SQLITE_OK, let pointer else {
      let message = pointer.map { String(cString: sqlite3_errmsg($0)) } ?? "Öffnen fehlgeschlagen"
      sqlite3_close(pointer)
      throw SQLiteError(code: status, message: message)
    }
    handle = pointer
    sqlite3_busy_timeout(handle, busyTimeout)
  }

  deinit {
    sqlite3_close(handle)
  }

  func execute(_ sql: String) throws {
    let status = sqlite3_exec(handle, sql, nil, nil, nil)
    guard status == SQLITE_OK else { throw error(status) }
  }

  func run(_ sql: String, _ arguments: [SQLiteValue] = []) throws {
    _ = try query(sql, arguments)
  }

  func query(_ sql: String, _ arguments: [SQLiteValue] = []) throws -> [[SQLiteValue]] {
    var statement: OpaquePointer?
    let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
    guard prepared == SQLITE_OK, let statement else {
      sqlite3_finalize(statement)
      throw error(prepared)
    }
    defer { sqlite3_finalize(statement) }

    // SQLITE_TRANSIENT: SQLite kopiert den Text sofort.
    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (offset, argument) in arguments.enumerated() {
      let index = Int32(offset + 1)
      let status: Int32
      switch argument {
      case .text(let value): status = sqlite3_bind_text(statement, index, value, -1, transient)
      case .real(let value): status = sqlite3_bind_double(statement, index, value)
      case .integer(let value): status = sqlite3_bind_int64(statement, index, value)
      case .null: status = sqlite3_bind_null(statement, index)
      }
      guard status == SQLITE_OK else { throw error(status) }
    }

    var rows: [[SQLiteValue]] = []
    while true {
      let step = sqlite3_step(statement)
      if step == SQLITE_DONE { break }
      guard step == SQLITE_ROW else { throw error(step) }
      let count = sqlite3_column_count(statement)
      rows.append((0..<count).map { column(statement, $0) })
    }
    return rows
  }

  private func column(_ statement: OpaquePointer, _ index: Int32) -> SQLiteValue {
    switch sqlite3_column_type(statement, index) {
    case SQLITE_INTEGER:
      return .integer(sqlite3_column_int64(statement, index))
    case SQLITE_FLOAT:
      return .real(sqlite3_column_double(statement, index))
    case SQLITE_TEXT:
      guard let text = sqlite3_column_text(statement, index) else { return .null }
      return .text(String(cString: text))
    default:
      return .null
    }
  }

  private func error(_ code: Int32) -> SQLiteError {
    SQLiteError(code: code, message: String(cString: sqlite3_errmsg(handle)))
  }
}
