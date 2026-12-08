import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

// Exercise the checked-in generated DTO across package boundaries.
// ignore: avoid_relative_lib_imports
import '../packages/acanthis_analyzer_plugin/example/lib/example.dart';

void main() {
  test(
    'DTO snapshots fields and rejects mutation through its representation',
    () {
      final source = <String, dynamic>{'name': 'Alice', 'age': 30};
      final dto = UserDto(source);
      source['name'] = 42;
      expect(dto.name, 'Alice');
      expect(() => (dto as dynamic)['name'] = 42, throwsUnsupportedError);
    },
  );

  test('mapping infers async DTO output and preserves validation', () async {
    final UserDto user = await typedUserSchema.parseAsync({
      'name': 'Alice',
      'age': 30,
    });
    expect(user.name, 'Alice');
    expect(typedUserSchema.isAsync, isTrue);
    final AcanthisOutcome<UserDto> invalid = await typedUserSchema
        .tryParseAsync({'name': 42});
    expect(invalid.isValid, isFalse);
  });

  test('mapping composes and skips invalid inputs', () {
    var calls = 0;
    final mapped = integer().mapOutput((value) {
      calls++;
      return '$value';
    });
    expect(mapped.tryParse('bad').isValid, isFalse);
    expect(calls, 0);
    final List<String> values = mapped.list().parse([1, 2]);
    expect(values, ['1', '2']);
    expect(object({'value': mapped}).parse({'value': 3})['value'], '3');
    expect(() => mapped.parse('bad'), throwsA(isA<ValidationError>()));
  });

  test('mapping retains pipeline callback error handling', () {
    expect(
      integer()
          .mapOutput<String>((_) => throw FormatException())
          .tryParse(1)
          .issues
          .single
          .code,
      'transform',
    );
    expect(
      () => integer()
          .mapOutput<String>((_) => throw StateError('bug'))
          .tryParse(1),
      throwsStateError,
    );
  });
}
