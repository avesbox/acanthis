import 'dart:convert';
import 'dart:typed_data';

import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

enum _Role { admin, editor, viewer }

void main() {
  group('typed Record tuples', () {
    test('tuple2..tuple5 parse Lists and Dart Records with static typing', () {
      final t2 = Acanthis.tuple2(string(), integer());
      final (name, age) = t2.parse(['Ada', 36]);
      expect(name, 'Ada');
      expect(age, 36);
      expect(t2.parse(('Grace', 85)), ('Grace', 85));

      final t3 = tuple3(string(), integer(), boolean());
      final (a, b, c) = t3.parse(['x', 1, true]);
      expect((a, b, c), ('x', 1, true));

      final t4 = tuple4(string(), integer(), boolean(), doubleType());
      expect(t4.parse(['x', 1, false, 2.5]), ('x', 1, false, 2.5));

      final t5 = tuple5(string(), integer(), boolean(), doubleType(), string());
      expect(t5.parse(['a', 1, true, 1.5, 'z']), ('a', 1, true, 1.5, 'z'));

      final bad = t2.tryParse(['Ada', 'nope']);
      expect(bad.isValid, isFalse);
      expect(bad.issues.single.path, [1]);

      final wrongLen = t2.tryParse(['onlyOne']);
      expect(wrongLen.isValid, isFalse);
      expect(wrongLen.issues.single.code, AcanthisIssueCodes.tuple);
    });

    test('typed Record tuples support async, JSON Schema export, and mocking', () async {
      final asyncTuple = tuple2(
        string().refineAsync(
          CallbackAsyncCheck((v, c) async {
            if (v != 'ok') c.addIssue('bad');
          }),
        ),
        integer(),
      );
      expect(asyncTuple.isAsync, isTrue);
      expect(await asyncTuple.parseAsync(['ok', 7]), ('ok', 7));

      final exportable = tuple2(string(), boolean());
      final exported = exportable.toJsonSchema();
      expect(exported['minItems'], 2);
      expect(exported['maxItems'], 2);
      expect(exported['items'], isFalse);
      final contract = fromJsonSchema(exported);
      expect(contract.validate(['hi', true]), isTrue);
      expect(contract.validate(['hi', 1]), isFalse);

      final mocked = exportable.mockSeeded(seed: 11);
      expect(exportable.validate(mocked), isTrue);
    });
  });

  group('enumeration', () {
    test('parses Dart enums, wire strings, indices, exclude/extract, export, and mock', () {
      final roleSchema = Acanthis.enumeration(_Role.values);
      expect(roleSchema.parse('admin'), _Role.admin);
      expect(roleSchema.parse(_Role.editor), _Role.editor);
      expect(roleSchema.tryParse(0).isValid, isFalse);
      expect(roleSchema.coerce().parse(0), _Role.admin);

      final upper = enumeration(
        _Role.values,
        nameTransformer: (r) => r.name.toUpperCase(),
      );
      expect(upper.parse('VIEWER'), _Role.viewer);

      final nonAdmin = roleSchema.exclude([_Role.admin]);
      expect(nonAdmin.tryParse('admin').isValid, isFalse);
      expect(nonAdmin.parse('editor'), _Role.editor);

      final onlyAdmin = roleSchema.extract([_Role.admin]);
      expect(onlyAdmin.parse('admin'), _Role.admin);
      expect(onlyAdmin.tryParse('viewer').isValid, isFalse);

      final exported = roleSchema.toJsonSchema(mode: AcanthisSchemaMode.input);
      expect(exported['enum'], ['admin', 'editor', 'viewer']);
      expect(
        () => roleSchema.toJsonSchema(mode: AcanthisSchemaMode.output),
        throwsA(isA<AcanthisSchemaExportException>()),
      );

      final mocked = roleSchema.mockSeeded(seed: 3);
      expect(_Role.values.contains(mocked), isTrue);
    });
  });

  group('set', () {
    test('validates uniqueness strictly by default and deduplicates with coerce', () {
      final tags = Acanthis.set(string().min(2)).min(1).max(3);
      expect(tags.parse(['dart', 'flutter']), {'dart', 'flutter'});
      expect(tags.parse({'dart'}), {'dart'});

      final dup = tags.tryParse(['dart', 'dart']);
      expect(dup.isValid, isFalse);
      expect(dup.issues.single.code, AcanthisIssueCodes.uniqueItems);
      expect(dup.issues.single.path, [1]);

      expect(tags.coerce().parse(['dart', 'dart']), {'dart'});

      final exported = set(string()).min(1).toJsonSchema();
      expect(exported['uniqueItems'], isTrue);
      expect(fromJsonSchema(exported).validate(['a', 'a']), isFalse);
      expect(fromJsonSchema(exported).validate(['a', 'b']), isTrue);

      final mocked = tags.mockSeeded(seed: 5);
      expect(tags.validate(mocked), isTrue);
    });
  });

  group('Dart-native value types', () {
    test('uri validates Uri and String inputs and checks', () {
      final schema = Acanthis.uri().https().host('acanthis.dev');
      final parsed = schema.parse('https://acanthis.dev/docs');
      expect(parsed, isA<Uri>());
      expect(parsed.path, '/docs');
      expect(schema.tryParse('http://acanthis.dev').issues.single.code, AcanthisIssueCodes.uriScheme);
      expect(schema.tryParse('https://other.dev').issues.single.code, AcanthisIssueCodes.uriHost);
      expect(uri().relative().validate('/local/path'), isTrue);
      expect(uri().relative().tryParse('https://a.com').issues.single.code, AcanthisIssueCodes.uriRelative);
      expect(uri().absolute().tryParse('/local').issues.single.code, AcanthisIssueCodes.uriAbsolute);

      final mocked = schema.mockSeeded(seed: 1);
      expect(schema.validate(mocked), isTrue);
    });

    test('duration parses Duration, ISO-8601 strings, and coerced ms', () {
      final schema = Acanthis.duration().positive().max(const Duration(hours: 2));
      expect(schema.parse(const Duration(minutes: 30)), const Duration(minutes: 30));
      expect(schema.parse('PT1H30M'), const Duration(hours: 1, minutes: 30));
      expect(duration().parse('P2D'), const Duration(days: 2));
      expect(duration().parse('-PT5.5S'), const Duration(seconds: -5, milliseconds: -500));
      expect(schema.tryParse('not-a-duration').issues.single.code, AcanthisIssueCodes.duration);
      expect(schema.tryParse(Duration.zero).issues.single.code, AcanthisIssueCodes.positive);
      expect(schema.coerce().parse(5000), const Duration(seconds: 5));

      final mocked = schema.mockSeeded(seed: 2);
      expect(schema.validate(mocked), isTrue);
    });

    test('bigInt parses BigInt and coerced int/String values', () {
      final schema = Acanthis.bigInt()
          .coerce()
          .positive()
          .multipleOf(BigInt.from(5));
      expect(schema.parse(BigInt.from(25)), BigInt.from(25));
      expect(schema.parse(15), BigInt.from(15));
      expect(schema.parse('1000000000000000000000000'), BigInt.parse('1000000000000000000000000'));
      expect(schema.tryParse(7).issues.single.code, AcanthisIssueCodes.multipleOf);
      expect(bigInt().tryParse(10).isValid, isFalse);

      final mocked = schema.mockSeeded(seed: 9);
      expect(schema.validate(mocked), isTrue);
    });

    test('bytes parses Uint8List and coerced List<int> / Base64', () {
      final schema = Acanthis.bytes().min(2).max(4);
      final raw = Uint8List.fromList([1, 2, 3]);
      expect(schema.parse(raw), raw);
      expect(schema.tryParse([1, 2, 3]).isValid, isFalse);
      expect(schema.coerce().parse([1, 2, 3]), raw);
      expect(schema.coerce().tryParse([256]).isValid, isFalse);
      expect(schema.coerce().parse(base64Encode([10, 20])), Uint8List.fromList([10, 20]));
      expect(schema.coerce().tryParse('%%%invalid%%%').issues.single.code, AcanthisIssueCodes.base64);

      final mocked = schema.mockSeeded(seed: 4);
      expect(schema.validate(mocked), isTrue);
    });

    test('stringBool parses flexible truthy/falsy strings and booleans', () {
      final sb = Acanthis.stringBool();
      expect(sb.parse(true), isTrue);
      expect(sb.parse('YES'), isTrue);
      expect(sb.parse(' on '), isTrue);
      expect(sb.parse('0'), isFalse);
      expect(sb.parse('No'), isFalse);
      expect(sb.tryParse('maybe').isValid, isFalse);

      final custom = stringBool(truthy: {'Y'}, falsy: {'N'}, caseSensitive: true);
      expect(custom.parse('Y'), isTrue);
      expect(custom.tryParse('y').isValid, isFalse);

      final mocked = sb.isTrue().mockSeeded(seed: 6);
      expect(mocked, isTrue);
    });
  });
}
