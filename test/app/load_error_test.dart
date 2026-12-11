import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/schema.dart';
import 'package:foodlog/widgets/feedback.dart';

void main() {
  test('Ladefehler aus neuerer Version wird verständlich erklärt', () {
    expect(
      describeLoadError(const SchemaTooNewException(9)),
      'Diese Daten stammen aus einer neueren FoodLog-Version. Bitte '
      'aktualisiere die App.',
    );
  });

  test('Migrationsfehler verweist auf die Backup-Wiederherstellung', () {
    expect(
      describeLoadError(SchemaMigrationException(2, StateError('x'))),
      contains('Backup wiederherstellen'),
    );
  });

  test('Andere Fehler behalten den allgemeinen Text', () {
    expect(describeLoadError(StateError('x')), isNull);
    expect(describeLoadError(null), isNull);
  });
}
