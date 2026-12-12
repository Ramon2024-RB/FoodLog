import CoreGraphics
import XCTest

@testable import Runner

/// Prüft die Textlogik des Siri-Kurzbefehls mit denselben Beispielen wie
/// test/domain/shopping_input_test.dart, damit Siri und App gleich aufteilen.
final class ShoppingTextTests: XCTestCase {
  func testSplitsCommaAndUnd() {
    XCTAssertEqual(ShoppingText.split("Milch, 2 Eier und Tomaten"), ["Milch", "2 Eier", "Tomaten"])
  }

  func testSplitsOtherSeparators() {
    XCTAssertEqual(
      ShoppingText.split("Milch; Butter\nKäse & Brot sowie Salz"),
      ["Milch", "Butter", "Käse", "Brot", "Salz"]
    )
  }

  func testDecimalCommaDoesNotSplit() {
    XCTAssertEqual(ShoppingText.split("1,5 kg Mehl, Zucker"), ["1,5 kg Mehl", "Zucker"])
  }

  func testRemovesPunctuationAndFillers() {
    XCTAssertEqual(
      ShoppingText.split("Bitte noch Brot, etwas Petersilie und Eier."),
      ["Brot", "Petersilie", "Eier"]
    )
    XCTAssertEqual(ShoppingText.split("ein paar Äpfel!"), ["Äpfel"])
  }

  func testUndOnlyAsWord() {
    XCTAssertEqual(
      ShoppingText.split("Mundwasser und Hundefutter"), ["Mundwasser", "Hundefutter"])
  }

  func testEmptyInput() {
    XCTAssertEqual(ShoppingText.split(""), [])
    XCTAssertEqual(ShoppingText.split(" , und ; . "), [])
  }

  func testQuantitiesUnitsAndNames() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("Milch, 2 Eier und 1,5 kg Mehl"),
      [
        ShoppingEntry(name: "Milch", quantity: 0, unit: "Stück"),
        ShoppingEntry(name: "Eier", quantity: 2, unit: "Stück"),
        ShoppingEntry(name: "Mehl", quantity: 1.5, unit: "kg"),
      ]
    )
  }

  func testNumberWords() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("zwei Liter Milch und eine Gurke"),
      [
        ShoppingEntry(name: "Milch", quantity: 2, unit: "l"),
        ShoppingEntry(name: "Gurke", quantity: 1, unit: "Stück"),
      ]
    )
    XCTAssertEqual(
      ShoppingText.parseSpoken("eineinhalb Kilo Kartoffeln"),
      [ShoppingEntry(name: "Kartoffeln", quantity: 1.5, unit: "kg")]
    )
    XCTAssertEqual(
      ShoppingText.parseSpoken("Fünf Packungen Nudeln"),
      [ShoppingEntry(name: "Nudeln", quantity: 5, unit: "Packung")]
    )
  }

  func testSingleNumberWordStaysName() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("Eins"), [ShoppingEntry(name: "Eins", quantity: 0, unit: "Stück")])
  }

  func testCapitalizesNames() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("milch und 3 äpfel"),
      [
        ShoppingEntry(name: "Milch", quantity: 0, unit: "Stück"),
        ShoppingEntry(name: "Äpfel", quantity: 3, unit: "Stück"),
      ]
    )
  }

  func testRangeUsesUpperValue() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("2-3 Zwiebeln"),
      [ShoppingEntry(name: "Zwiebeln", quantity: 3, unit: "Stück")]
    )
  }

  func testSpokenAmounts() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("ein halbes Kilo Mehl"),
      [ShoppingEntry(name: "Mehl", quantity: 0.5, unit: "kg")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("einen halben Liter Milch"),
      [ShoppingEntry(name: "Milch", quantity: 0.5, unit: "l")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("ein Pfund Hackfleisch"),
      [ShoppingEntry(name: "Hackfleisch", quantity: 500, unit: "g")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("ein Dutzend Eier"),
      [ShoppingEntry(name: "Eier", quantity: 12, unit: "Stück")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("zwei bis drei Zwiebeln"),
      [ShoppingEntry(name: "Zwiebeln", quantity: 3, unit: "Stück")])
  }

  func testZeroRangeThousandsAndLimit() {
    XCTAssertEqual(
      ShoppingText.parseSpoken("0-2 Eier"), [ShoppingEntry(name: "Eier", quantity: 2, unit: "Stück")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("1.000 g Mehl"),
      [ShoppingEntry(name: "Mehl", quantity: 1000, unit: "g")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("1.5 kg Mehl"), [ShoppingEntry(name: "Mehl", quantity: 1.5, unit: "kg")])
    XCTAssertEqual(
      ShoppingText.parseSpoken("200000 g Mehl"),
      [ShoppingEntry(name: "200000 g Mehl", quantity: 0, unit: "Stück")])
  }

  func testCarriageReturnsAndDecomposedUmlauts() {
    XCTAssertEqual(ShoppingText.split("Milch\r\nButter\rKäse"), ["Milch", "Butter", "Käse"])
    XCTAssertEqual(
      ShoppingText.parseSpoken("fu\u{0308}nf A\u{0308}pfel"),
      [ShoppingEntry(name: "Äpfel", quantity: 5, unit: "Stück")])
  }

  func testTypedLines() {
    XCTAssertEqual(ShoppingText.parse("2 l Milch"), ShoppingEntry(name: "Milch", quantity: 2, unit: "l"))
    XCTAssertEqual(
      ShoppingText.parse("250g Butter"), ShoppingEntry(name: "Butter", quantity: 250, unit: "g"))
  }

  func testNameKeysAndDepartments() {
    XCTAssertEqual(ShoppingText.nameKey("Eier"), ShoppingText.nameKey("Ei"))
    XCTAssertEqual(ShoppingText.nameKey("2 große rote Zwiebeln"), ShoppingText.nameKey("Zwiebel"))
    XCTAssertEqual(ShoppingText.nameKey("Vollmilch"), ShoppingText.nameKey("Milch"))
    XCTAssertEqual(ShoppingText.suggestDepartment("Kokosmilch"), "pantry")
    XCTAssertEqual(ShoppingText.suggestDepartment("Milch"), "chilled")
    XCTAssertEqual(ShoppingText.suggestDepartment("Reis"), "pantry")
    XCTAssertEqual(ShoppingText.suggestDepartment("Vollkornbrot"), "bakery")
    XCTAssertNil(ShoppingText.suggestDepartment("Geschenkpapier"))
  }

  func testConfirmation() {
    XCTAssertEqual(
      ShoppingText.confirmation(for: ["Milch"]), "Milch steht auf deiner Einkaufsliste.")
    XCTAssertEqual(
      ShoppingText.confirmation(for: ["Milch", "Eier"]),
      "Milch und Eier stehen auf deiner Einkaufsliste.")
    XCTAssertEqual(
      ShoppingText.confirmation(for: ["Milch", "Eier", "Tomaten", "milch"]),
      "Milch, Eier und Tomaten stehen auf deiner Einkaufsliste.")
  }
}

/// Schreibt in eine Datenbank mit den Tabellen der Schemaversion 3.
final class ShoppingListWriterTests: XCTestCase {
  private var directory: URL!
  private var url: URL!

  override func setUpWithError() throws {
    directory = FileManager.default.temporaryDirectory
      .appending(path: UUID().uuidString, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    url = directory.appending(path: ShoppingListWriter.fileName)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: directory)
  }

  private func createDatabase(version: Int = 3) throws -> SQLiteDatabase {
    FileManager.default.createFile(atPath: url.path(percentEncoded: false), contents: nil)
    let database = try SQLiteDatabase(url: url, busyTimeout: 1000)
    try database.execute(
      """
      CREATE TABLE shopping_items (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, quantity REAL NOT NULL,
        unit TEXT NOT NULL, completed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
        department TEXT NOT NULL DEFAULT 'other');
      CREATE TABLE pantry_items (id TEXT PRIMARY KEY, name TEXT NOT NULL,
        department TEXT NOT NULL);
      CREATE TABLE item_departments (name_key TEXT PRIMARY KEY,
        department TEXT NOT NULL);
      PRAGMA user_version = \(version);
      """
    )
    return database
  }

  private func items(_ database: SQLiteDatabase) throws -> [[SQLiteValue]] {
    try database.query(
      "SELECT name, quantity, unit, department FROM shopping_items ORDER BY name")
  }

  func testMissingDatabaseAsksToOpenApp() throws {
    XCTAssertEqual(try ShoppingListWriter.add("Milch", to: url), .appNotReady)
    XCTAssertFalse(FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
  }

  func testOtherSchemaVersionAsksToOpenApp() throws {
    _ = try createDatabase(version: 2)
    XCTAssertEqual(try ShoppingListWriter.add("Milch", to: url), .appNotReady)
  }

  func testAddsItemsWithDepartments() throws {
    let database = try createDatabase()
    try database.run(
      "INSERT INTO item_departments (name_key, department) VALUES (?, ?)",
      [.text(ShoppingText.nameKey("Tomaten")), .text("other")])

    let outcome = try ShoppingListWriter.add("Milch, 2 Eier und Tomaten", to: url)

    XCTAssertEqual(outcome, .added(["Milch", "Eier", "Tomaten"]))
    XCTAssertEqual(
      try items(database),
      [
        [.text("Eier"), .real(2), .text("Stück"), .text("chilled")],
        [.text("Milch"), .real(0), .text("Stück"), .text("chilled")],
        [.text("Tomaten"), .real(0), .text("Stück"), .text("other")],
      ]
    )
  }

  func testMergesOpenItemsInBaseUnit() throws {
    let database = try createDatabase()
    _ = try ShoppingListWriter.add("500 g Mehl und Milch", to: url)
    _ = try ShoppingListWriter.add("1 kg Mehl, 1 l Milch", to: url)

    XCTAssertEqual(
      try items(database),
      [
        [.text("Mehl"), .real(1500), .text("g"), .text("spicesBaking")],
        [.text("Milch"), .real(1000), .text("ml"), .text("chilled")],
      ]
    )
  }

  func testNothingRecognized() throws {
    _ = try createDatabase()
    XCTAssertEqual(try ShoppingListWriter.add(" und ", to: url), .nothingRecognized)
  }
}

/// Prüft die Umrechnung der Vision-Koordinaten (Ursprung unten links) in
/// die Koordinaten für lib/domain/text_layout.dart (Ursprung oben links).
final class TextRecognitionTests: XCTestCase {
  func testConvertsBottomLeftToTopLeft() {
    let box = TextRecognitionChannel.topLeftBox(
      CGRect(x: 0.1, y: 0.7, width: 0.5, height: 0.05))
    XCTAssertEqual(box.minX, 0.1, accuracy: 1e-9)
    XCTAssertEqual(box.minY, 0.25, accuracy: 1e-9)
    XCTAssertEqual(box.width, 0.5, accuracy: 1e-9)
    XCTAssertEqual(box.height, 0.05, accuracy: 1e-9)
  }

  func testLineAtBottomOfImageEndsAtOne() {
    let box = TextRecognitionChannel.topLeftBox(
      CGRect(x: 0, y: 0, width: 1, height: 0.1))
    XCTAssertEqual(box.minY, 0.9, accuracy: 1e-9)
    XCTAssertEqual(box.maxY, 1, accuracy: 1e-9)
  }

  func testClampsBoxesOutsideTheImage() {
    let box = TextRecognitionChannel.topLeftBox(
      CGRect(x: -0.1, y: 0.95, width: 0.5, height: 0.1))
    XCTAssertEqual(box.minX, 0, accuracy: 1e-9)
    XCTAssertEqual(box.minY, 0, accuracy: 1e-9)
    XCTAssertEqual(box.width, 0.4, accuracy: 1e-9)
    XCTAssertEqual(box.height, 0.05, accuracy: 1e-9)
    XCTAssertEqual(
      TextRecognitionChannel.topLeftBox(CGRect(x: 2, y: 2, width: 1, height: 1)), .zero)
  }
}

/// Prüft, dass quer oder kopfüber erkannter Text waagerecht ausgerichtet
/// wird (Ursprung unten links wie bei Vision).
final class TextRotationTests: XCTestCase {
  func testDominantDirection() {
    XCTAssertEqual(
      TextRotation.dominant(directions: [CGVector(dx: 0.5, dy: 0.01), CGVector(dx: 0.2, dy: 0)]),
      .upright)
    XCTAssertEqual(
      TextRotation.dominant(directions: [CGVector(dx: 0, dy: 0.4), CGVector(dx: 0.01, dy: 0.1)]),
      .runsUp)
    XCTAssertEqual(TextRotation.dominant(directions: [CGVector(dx: 0, dy: -0.3)]), .runsDown)
    XCTAssertEqual(TextRotation.dominant(directions: [CGVector(dx: -0.3, dy: 0)]), .upsideDown)
    XCTAssertEqual(TextRotation.dominant(directions: []), .upright)
  }

  func testRotatedReadingDirectionPointsRight() {
    for (rotation, start, end) in [
      (TextRotation.runsUp, CGPoint(x: 0.2, y: 0.1), CGPoint(x: 0.2, y: 0.6)),
      (TextRotation.runsDown, CGPoint(x: 0.8, y: 0.9), CGPoint(x: 0.8, y: 0.4)),
      (TextRotation.upsideDown, CGPoint(x: 0.9, y: 0.7), CGPoint(x: 0.3, y: 0.7)),
    ] {
      let from = rotation.rotated(start)
      let to = rotation.rotated(end)
      XCTAssertGreaterThan(to.x, from.x)
      XCTAssertEqual(to.y, from.y, accuracy: 1e-9)
    }
    XCTAssertEqual(TextRotation.upright.rotated(CGPoint(x: 0.3, y: 0.4)), CGPoint(x: 0.3, y: 0.4))
  }

  func testBoxOfTextRunningUp() {
    // Zeile im Bild senkrecht am linken Rand, von unten nach oben gelesen:
    // auf der gedrehten Seite steht sie oben und waagerecht.
    let box = TextRotation.runsUp.box(corners: [
      CGPoint(x: 0.05, y: 0.2), CGPoint(x: 0.05, y: 0.7),
      CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.1, y: 0.7),
    ])
    XCTAssertEqual(box.minX, 0.2, accuracy: 1e-9)
    XCTAssertEqual(box.width, 0.5, accuracy: 1e-9)
    XCTAssertEqual(box.minY, 0.9, accuracy: 1e-9)
    XCTAssertEqual(box.height, 0.05, accuracy: 1e-9)
    XCTAssertEqual(TextRotation.upright.box(corners: []), .zero)
  }
}

/// Prüft Begrenzung und Dateinamen der gescannten Kochbuchseiten.
final class DocumentScanPagesTests: XCTestCase {
  func testKeepsAtMostSixPages() {
    XCTAssertEqual(DocumentScanPages.maxPages, 6)
    XCTAssertEqual(DocumentScanPages.keptPageCount(of: 0), 0)
    XCTAssertEqual(DocumentScanPages.keptPageCount(of: 2), 2)
    XCTAssertEqual(DocumentScanPages.keptPageCount(of: 6), 6)
    XCTAssertEqual(DocumentScanPages.keptPageCount(of: 9), 6)
    XCTAssertEqual(DocumentScanPages.keptPageCount(of: -1), 0)
  }

  func testFileNamesCountPagesFromOne() {
    XCTAssertEqual(
      DocumentScanPages.fileName(session: "ABC", page: 0), "foodlog-scan-ABC-1.jpg")
    XCTAssertEqual(
      DocumentScanPages.fileName(session: "ABC", page: 5), "foodlog-scan-ABC-6.jpg")
  }

  func testFilesLieInTheGivenDirectory() {
    let directory = URL(fileURLWithPath: "/tmp/scan", isDirectory: true)
    let url = DocumentScanPages.fileURL(session: "ABC", page: 1, in: directory)
    XCTAssertEqual(url.path(percentEncoded: false), "/tmp/scan/foodlog-scan-ABC-2.jpg")
  }
}

/// Prüft, dass übersetzte Texte über ihre Kennung der Anfrage zugeordnet
/// werden, auch wenn sie in anderer Reihenfolge zurückkommen.
final class TranslationOutcomeTests: XCTestCase {
  func testOrdersByClientIdentifier() {
    XCTAssertEqual(
      TranslationOutcome.ordered(
        sources: ["flour", "sugar", "butter"],
        translations: [
          (clientIdentifier: "2", targetText: "Butter"),
          (clientIdentifier: "0", targetText: "Mehl"),
          (clientIdentifier: "1", targetText: "Zucker"),
        ]
      ),
      ["Mehl", "Zucker", "Butter"]
    )
  }

  func testMissingOrUnknownIdentifiersKeepTheSource() {
    XCTAssertEqual(
      TranslationOutcome.ordered(
        sources: ["flour", "sugar"],
        translations: [
          (clientIdentifier: nil, targetText: "Mehl"),
          (clientIdentifier: "7", targetText: "Salz"),
          (clientIdentifier: "1", targetText: "Zucker"),
        ]
      ),
      ["flour", "Zucker"]
    )
  }
}
