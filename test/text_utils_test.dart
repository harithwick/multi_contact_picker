import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/src/text_utils.dart';

void main() {
  test('normalize lower-cases and strips accents', () {
    expect(normalize('Zoë Müller-Søren'), 'zoe muller-soren');
    expect(normalize('ÉMILE'), 'emile');
  });

  test('sectionOf groups by first Latin letter, else #', () {
    expect(sectionOf('Émile'), 'E');
    expect(sectionOf('  bob'), 'B');
    expect(sectionOf('+61 400'), '#');
    expect(sectionOf('李雷'), '#');
    expect(sectionOf(''), '#');
  });

  test('initialsOf handles extra spaces and empty input', () {
    expect(initialsOf('Ada  Lovelace'), 'AL');
    expect(initialsOf('  cher '), 'C');
    expect(initialsOf('Mary Jane Watson'), 'MW');
    expect(initialsOf('😀 Emoji'), '😀E');
    expect(initialsOf('Anna-Karin Elisabeth Bergström-Lindqvist'), 'AB');
    expect(initialsOf('Dr. Kate Bell'), 'KB');
    expect(initialsOf('山田太郎'), '山');
    expect(initialsOf('김 민준'), '김');
    expect(initialsOf(''), '');
    expect(withoutHonorifics('Dr. Kate Bell'), 'Kate Bell');
    expect(withoutHonorifics('Dr'), 'Dr');
    expect(initialsOf('   '), '');
  });

  test('digitsOf keeps digits only', () {
    expect(digitsOf('+61 (400) 123-456'), '61400123456');
  });
}
