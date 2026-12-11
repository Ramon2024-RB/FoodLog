import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/legal_info.dart';
import 'package:foodlog/app/privacy_policy.dart';

void main() {
  test('Datenschutzerklärung in der App entspricht der Veröffentlichung', () {
    final buffer = StringBuffer()
      ..writeln('# ${PrivacyPolicy.title}')
      ..writeln()
      ..writeln(PrivacyPolicy.updated);
    for (final section in PrivacyPolicy.sections) {
      buffer
        ..writeln()
        ..writeln('## ${section.title}');
      for (final paragraph in section.paragraphs) {
        buffer
          ..writeln()
          ..writeln(paragraph);
      }
    }
    final published = File('AppStore/Datenschutzerklaerung.md')
        .readAsStringSync();
    expect(buffer.toString().trim(), published.trim());
    expect(PrivacyPolicy.sections.last.paragraphs, [LegalInfo.email]);
  });

  test('Kontakt öffnet eine Mail mit kodiertem Betreff', () {
    expect(
      LegalInfo.mailUri.toString(),
      'mailto:support@ramorift.com?subject=FoodLog',
    );
    expect(LegalInfo.mailUri.queryParameters['subject'], 'FoodLog');
  });
}
