import 'support/parse_result.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:acanthis/acanthis.dart';
import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import 'support/string_corpus.dart';
import 'support/string_schemas.dart';
import 'support/password_http.dart';

enum _Color { red, green }

class _NotCoercible {
  @override
  String toString() =>
      throw StateError('Should not stringify arbitrary objects');
}

void main() {
  test(
    'default password provider uses HTTPS, padding and closes its client',
    () async {
      final client = PasswordHttpClient(
        statusCode: HttpStatus.ok,
        body: '${'0' * 35}:1\r\n',
      );
      const password = 'test password';
      final result = await HttpOverrides.runZoned(
        () => string().uncompromised().tryParseAsync(password),
        createHttpClient: (_) => client,
      );
      final prefix = sha1
          .convert(utf8.encode(password))
          .toString()
          .substring(0, 5)
          .toUpperCase();
      expect(result.isValid, isTrue);
      expect(
        client.requests.single,
        Uri.https('api.pwnedpasswords.com', '/range/$prefix'),
      );
      expect(client.headers['Add-Padding'], 'true');
      expect(client.closed, isTrue);
      expect(client.forced, isTrue);
      expect(client.connectionTimeout, const Duration(seconds: 10));
    },
  );

  test(
    'default password provider closes on HTTP and response-format errors',
    () async {
      for (final status in [HttpStatus.serviceUnavailable, HttpStatus.ok]) {
        final client = PasswordHttpClient(
          statusCode: status,
          body: 'not a range response',
        );
        await expectLater(
          HttpOverrides.runZoned(
            () => string().uncompromised().tryParseAsync('test password'),
            createHttpClient: (_) => client,
          ),
          status == HttpStatus.ok
              ? throwsFormatException
              : throwsA(isA<HttpException>()),
        );
        expect(client.closed, isTrue);
      }
    },
  );

  for (final entry in stringCases()) {
    final name = entry['name'] as String;
    test('V1 string predicate: $name', () async {
      final schema = buildStringCase(name);
      for (final input in entry['valid'] as List) {
        expect(
          schema.parseResult(input),
          isA<AcanthisValid<String>>(),
          reason: '$name: $input',
        );
        expect(schema.tryParse(input).value, input);
        expect((await schema.parseResultAsync(input)).isValid, isTrue);
        expect((await schema.tryParseAsync(input)).value, input);
      }
      for (final input in entry['invalid'] as List) {
        final result = schema.tryParse(input);
        expect(result, isA<AcanthisInvalid<String>>(), reason: '$name: $input');
        expect(result.value, input);
        expect(result.issues.single.code, entry['code']);
        expect(result.issues.single.path, isEmpty);
        expect(result.issues.single.message, isNot(result.issues.single.code));
        expect(schema.parseResult(input).isValid, isFalse);
        expect((await schema.parseResultAsync(input)).isValid, isFalse);
        expect((await schema.tryParseAsync(input)).isValid, isFalse);
      }
    });
  }

  for (final baseline in ['v1', 'v2']) {
    test('all string predicates match the $baseline randomized reference', () {
      final reference = jsonDecode(
        File('test/fixtures/string_${baseline}_reference.json')
            .readAsStringSync(),
      ) as Map<String, dynamic>;
      final inputs = stringCorpus(
        seed: reference['seed'] as int,
        samples: reference['samples'] as int,
      );
      expect(inputs.length, reference['corpus_size']);
      expect(
        sha256.convert(utf8.encode(jsonEncode(inputs))).toString(),
        reference['corpus_sha256'],
      );
      final cases = reference['cases'] as Map<String, dynamic>;
      expect(
        cases.keys,
        unorderedEquals(stringCases().map((entry) => entry['name'])),
      );
      if (baseline == 'v2') expect(reference['implementation'], 'v2');
      for (final entry in cases.entries) {
        final schema = buildStringCase(entry.key);
        final expected = entry.value as String;
        expect(expected.length, inputs.length);
        for (var index = 0; index < inputs.length; index++) {
          expect(
            schema.tryParse(inputs[index]).isValid,
            expected[index] == '1',
            reason: '${entry.key}, sample $index: ${jsonEncode(inputs[index])}',
          );
        }
      }
    });
  }

  test(
    'strict type boundary skips checks and has no invented recovery value',
    () async {
      var calls = 0;
      final Schema<String, String> schema = string().withCheck(
        CallbackCheck((value, context) {
          calls++;
        }),
      );
      for (final input in <Object?>[null, 1, false, [], {}, _NotCoercible()]) {
        for (final result in [
          schema.parseResult(input),
          schema.tryParse(input),
        ]) {
          expect(result, isA<AcanthisInvalid<String>>());
          expect((result as AcanthisInvalid<String>).hasValue, isFalse);
          expect(() => result.value, throwsStateError);
          expect(result.issues.single.code, 'type');
        }
      }
      expect(calls, 0);
      final String output = schema.parseResult('accepted').value;
      expect(output, 'accepted');
      final asyncSchema = string().refineAsync(
        CallbackAsyncCheck((value, context) async {
          calls++;
        }),
      );
      expect((await asyncSchema.tryParseAsync(null)).isValid, isFalse);
      expect(calls, 1);
    },
  );

  test(
    'coercion and defaults survive every fluent copy and validate the default',
    () {
      final date = DateTime.utc(2026, 10, 14);
      final schema = string()
          .coerce()
          .withDefault('fallback')
          .min(1)
          .toUpperCase();
      for (final input in <Object>[42, 1.25, true, date]) {
        expect(schema.tryParse(input).value, input.toString().toUpperCase());
      }
      expect(schema.tryParse(null).value, 'FALLBACK');
      expect(schema.tryParse(_NotCoercible()).isValid, isFalse);
      expect(string().tryParse(42).isValid, isFalse);
      final badDefault = string().withDefault('').notEmpty().tryParse(null);
      expect(badDefault.isValid, isFalse);
      expect(badDefault.value, '');
      expect(string().min(-1).parseResult('').isValid, isTrue);
      expect(string().max(-1).parseResult('').isValid, isFalse);
    },
  );

  test(
    'parse is fail-fast and tryParse collects ordered independent checks',
    () {
      final schema = string().min(5).max(1).pattern(r'^x');
      expect(schema.parseResult('abc').issues.map((i) => i.code), [
        'minLength',
      ]);
      expect(schema.tryParse('abc').issues.map((i) => i.code), [
        'minLength',
        'maxLength',
        'pattern',
      ]);
      expect(schema.validate('abc'), isFalse);
      expect(schema.tryValidate('abc'), isFalse);
      expect(string().validate('abc'), isTrue);
      expect(string().tryValidate('abc'), isTrue);
    },
  );

  test('transformations and checks execute exactly once in fluent order', () {
    final seen = <String>[];
    final schema = string()
        .toLowerCase()
        .withCheck(
          CallbackCheck((value, context) {
            seen.add(value);
          }),
        )
        .toUpperCase()
        .contains('A');
    expect(schema.parseResult('AbC').value, 'ABC');
    expect(schema.tryParse('AbC').value, 'ABC');
    expect(seen, ['abc', 'abc']);
    expect(schema.checks, hasLength(2));
    expect(schema.transformations, hasLength(2));
    expect(schema.checks, same(schema.checks));
    expect(() => schema.checks.clear(), throwsUnsupportedError);
    expect(() => schema.transformations.clear(), throwsUnsupportedError);
  });

  test(
    'failed checks prevent transformations and their dependent checks',
    () async {
      var transformations = 0;
      var dependentChecks = 0;
      final schema = string()
          .min(5)
          .max(1)
          .withTransform(
            CallbackTransform((value) {
              transformations++;
              return value;
            }),
          )
          .withCheck(
            CallbackCheck((value, context) {
              dependentChecks++;
            }),
          );
      expect(schema.tryParse('abc').issues, hasLength(2));
      expect((await schema.tryParseAsync('abc')).issues, hasLength(2));
      expect(transformations, 0);
      expect(dependentChecks, 0);
    },
  );

  test('base64 transforms round-trip ASCII and Unicode with UTF-8', () async {
    for (final input in ['', 'hello', 'é', 'ciao 😀', '日本語']) {
      final encoded = string().encode().parseResult(input).value;
      expect(encoded, base64.encode(utf8.encode(input)));
      expect(string().decode().parseResult(encoded).value, input);
      expect(
        (await string().encode().decode().parseResultAsync(input)).value,
        input,
      );
    }
    expect(string().trim().toUpperCase().parseResult(' a ').value, 'A');
  });

  test('malformed base64 and UTF-8 are native transform failures', () {
    for (final input in ['???', '/w==']) {
      for (final result in [
        string().decode().parseResult(input),
        string().decode().tryParse(input),
      ]) {
        expect(result.isValid, isFalse);
        expect(result.value, input);
        expect(result.issues.single.code, 'transform');
        expect(result.issues.single.parameters, {'operation': 'decode'});
      }
    }
    expect(
      string().base64().decode().tryParse('???').issues.single.code,
      'base64',
    );
  });

  test(
    'callback exceptions propagate without becoming input or decode errors',
    () async {
      final failure = StateError('callback bug');
      final check = string().withCheck(
        PredicateCheck((value) => throw failure),
      );
      final transform = string().withTransform(
        CallbackTransform((value) => throw failure),
      );
      for (final schema in [check, transform]) {
        expect(() => schema.parseResult('x'), throwsA(same(failure)));
        expect(() => schema.tryParse('x'), throwsA(same(failure)));
        await expectLater(schema.parseResultAsync('x'), throwsA(same(failure)));
      }
      final customFormatError = string().withTransform(
        CallbackTransform(
          (value) => throw const FormatException('user callback'),
        ),
      );
      expect(() => customFormatError.tryParse('x'), throwsFormatException);
      final asyncCheck = string().refineAsync(
        CallbackAsyncCheck((value, context) async {
          throw failure;
        }),
      );
      await expectLater(asyncCheck.tryParseAsync('x'), throwsA(same(failure)));
    },
  );

  test('definition copies and source collections are immutable', () {
    final original = string().min(1);
    final stricter = original.max(2);
    expect(original.parseResult('long').isValid, isTrue);
    expect(stricter.parseResult('long').isValid, isFalse);
    final values = ['red', 'green'];
    final membership = string().contained(values);
    values
      ..clear()
      ..add('blue');
    expect(membership.parseResult('red').isValid, isTrue);
    expect(membership.parseResult('blue').isValid, isFalse);
    var mapped = 0;
    final enums = [_Color.red, _Color.green];
    final enumerated = string().enumerated(
      enums,
      nameTransformer: (name) {
        mapped++;
        return name.toUpperCase();
      },
    );
    enums.clear();
    expect(enumerated.parseResult('RED').isValid, isTrue);
    expect(enumerated.parseResult('GREEN').isValid, isTrue);
    expect(mapped, 2);
    expect(() => string().contained([]), throwsArgumentError);
    expect(() => string().enumerated(<_Color>[]), throwsArgumentError);
    expect(() => string().pattern('['), throwsFormatException);
  });

  test(
    'custom checks publish multiple relative paths and localize by code',
    () {
      final sourceParameters = <String, Object?>{'limit': 3};
      final predicate = PredicateCheck<String>(
        (value) => false,
        code: 'app.custom',
        parameters: sourceParameters,
      );
      sourceParameters['limit'] = 99;
      final schema = string()
          .withCheck(predicate)
          .withCheck(
            CallbackCheck((value, context) {
              context.addIssue(
                'app.custom',
                path: ['confirmation'],
                parameters: {'limit': 5},
              );
            }),
          );
      final result = schema.tryParse('x');
      expect(result.issues, hasLength(2));
      expect(result.issues.first.parameters, {'limit': 3});
      expect(result.issues.last.path, ['confirmation']);
      final messages = AcanthisMessageCatalog({
        'app.custom': (p) => 'Limite ${p['limit']}',
      });
      expect(result.issues.first.formatMessage(catalog: messages), 'Limite 3');
      expect(result.issues.last.formatMessage(catalog: messages), 'Limite 5');
    },
  );

  test(
    'repeated and reentrant invocations have independent check contexts',
    () {
      late AcanthisString schema;
      final contexts = <CheckContext>[];
      schema = string().withCheck(
        CallbackCheck((value, context) {
          contexts.add(context);
          if (value == 'outer') {
            expect(schema.tryParse('inner').issues.single.code, 'inner');
          }
          context.addIssue(value);
        }),
      );
      final first = schema.tryParse('outer');
      final second = schema.tryParse('second');
      expect(first.issues.map((i) => i.code), ['outer']);
      expect(second.issues.map((i) => i.code), ['second']);
      expect(contexts.toSet(), hasLength(3));
      expect(string().min(2).tryParse('bad').isValid, isTrue);
    },
  );

  test('async checks and transformations execute sequentially', () async {
    final calls = <String>[];
    final schema = string()
        .toLowerCase()
        .refineAsync(
          CallbackAsyncCheck((value, context) async {
            calls.add('check:$value');
            await Future<void>.value();
            calls.add('checked');
          }),
        )
        .transformAsync(
          CallbackAsyncTransform((value) async {
            calls.add('transform:$value');
            return value.toUpperCase();
          }),
        )
        .withCheck(
          CallbackCheck((value, context) {
            calls.add('last:$value');
          }),
        );
    expect(schema.isAsync, isTrue);
    expect(() => schema.parseResult('X'), throwsStateError);
    expect(() => schema.tryParse('X'), throwsStateError);
    expect(() => schema.validate('X'), throwsStateError);
    expect(calls, isEmpty);
    expect((await schema.parseResultAsync('X')).value, 'X');
    expect(calls, ['check:x', 'checked', 'transform:x', 'last:X']);
    expect(await string().notEmpty().validateAsync('x'), isTrue);
    expect(await string().notEmpty().tryValidateAsync(''), isFalse);
  });

  test(
    'async failure policy agrees with sync and skips dependent transforms',
    () async {
      var transforms = 0;
      final schema = string()
          .refineAsync(
            CallbackAsyncCheck((value, context) async {
              context.addIssue('first');
            }),
          )
          .withCheck(
            CallbackCheck((value, context) {
              context.addIssue('second');
            }),
          )
          .transformAsync(
            CallbackAsyncTransform((value) async {
              transforms++;
              return value;
            }),
          );
      expect((await schema.parseResultAsync('x')).issues.map((i) => i.code), [
        'first',
      ]);
      expect((await schema.tryParseAsync('x')).issues.map((i) => i.code), [
        'first',
        'second',
      ]);
      expect(transforms, 0);
    },
  );

  test('concurrent async parses do not share diagnostics', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    var count = 0;
    final schema = string().refineAsync(
      CallbackAsyncCheck((value, context) async {
        if (++count == 2) entered.complete();
        await release.future;
        context.addIssue(value, parameters: {'limit': value.length});
      }),
    );
    final first = schema.tryParseAsync('first');
    final second = schema.tryParseAsync('second');
    await entered.future;
    release.complete();
    expect((await first).issues.single.code, 'first');
    expect((await second).issues.single.code, 'second');
  });

  test(
    'deep immutable operation chains compile and execute without recursion',
    () {
      var schema = string();
      final check = PredicateCheck<String>((value) => value.isNotEmpty);
      for (var i = 0; i < 5000; i++) {
        schema = schema.withCheck(check);
      }
      expect(schema.parseResult('x').value, 'x');
      expect(schema.tryParse('').issues, hasLength(5000));
      expect(schema.checks, hasLength(5000));
    },
  );

  test(
    'password range check sends only a prefix and ignores zero-count padding',
    () async {
      const password = 'test password é';
      final hash = sha1.convert(utf8.encode(password)).toString().toUpperCase();
      final prefixes = <String>[];
      final compromised = string().uncompromised(
        lookup: (prefix) async {
          prefixes.add(prefix);
          return '${hash.substring(5).toLowerCase()}:10\r\n';
        },
      );
      expect(() => compromised.parseResult(password), throwsStateError);
      expect(prefixes, isEmpty);
      final invalid = await compromised.tryParseAsync(password);
      expect(invalid.issues.single.code, 'uncompromised');
      expect(invalid.issues.single.parameters, isEmpty);
      expect(prefixes, [hash.substring(0, 5)]);
      final padding = string().uncompromised(
        lookup: (_) async => '${hash.substring(5)}:0\r\n',
      );
      expect((await padding.parseResultAsync(password)).isValid, isTrue);
      final unmatched = string().uncompromised(
        lookup: (_) async => '${'0' * 35}:1\r\n',
      );
      expect((await unmatched.parseResultAsync(password)).isValid, isTrue);
    },
  );

  test('password transport and malformed responses cannot become successful validation', () async {
    for (final body in [
      '',
      'error page',
      '${'0' * 35}:invalid',
      '${'0' * 35}:1\ninvalid',
    ]) {
      final schema = string().uncompromised(lookup: (_) async => body);
      await expectLater(
        schema.tryParseAsync('password'),
        throwsFormatException,
      );
    }
    final failure = HttpException('Service unavailable');
    final schema = string().uncompromised(lookup: (_) async => throw failure);
    await expectLater(schema.tryParseAsync('password'), throwsA(same(failure)));
  });

  test('iban validates ISO 13616 / ISO 7064 Mod 97-10 rules', () {
    final schema = string().iban();
    const validIbans = [
      'GB82WEST12345698765432',
      'gb82west12345698765432', // lowercase case-insensitive
      'DE89370400440532013000',
      'IT60X0542811101000000123456',
      'FR1420041010050500013M02606',
      'NL91ABNA0417164300',
      'NO9386011117947', // 15 chars (shortest official IBAN)
      'ES9121000418450200051332',
    ];
    for (final iban in validIbans) {
      expect(schema.validate(iban), isTrue, reason: iban);
    }

    // Build an IBAN with check digits 98 and its algebraically equivalent 01 twin.
    // Both satisfy mod 97 == 1, but ISO 7064 Mod 97-10 forbids check digits 00, 01, 99.
    final baseRemainder = (BigInt.parse('161100') % BigInt.from(97))
        .toInt(); // 00000000000 + GB00
    // Shift BBAN so remainder becomes 0 -> check digits = 98 - 0 = 98.
    late String bbanFor98;
    for (var n = 0; n < 97; n++) {
      final candidate = n.toString().padLeft(11, '0');
      final numValue = BigInt.parse('${candidate}161100');
      if (numValue % BigInt.from(97) == BigInt.zero) {
        bbanFor98 = candidate;
        break;
      }
    }
    expect(baseRemainder, isNonZero);
    final valid98 = 'GB98$bbanFor98';
    final invalid01 = 'GB01$bbanFor98';
    expect(IbanStringCheck().isIso7064Mod97(invalid01), isTrue);
    expect(schema.validate(valid98), isTrue);
    expect(schema.validate(invalid01), isFalse);

    const invalidIbans = [
      '',
      'GB82WEST12345698765433', // wrong check digit
      'GB82WEST12345698765423', // transposed digits
      'GB00WEST12345698765432', // forbidden check digits 00
      'GB99WEST12345698765432', // forbidden check digits 99
      'GB82WEST123456', // 14 chars (too short)
      'GB82WEST123456987654320000000000000', // 35 chars (too long)
      '1282WEST12345698765432', // non-letter country code
      'GB82 WEST 1234 5698 7654 32', // spaces not allowed in electronic format
    ];
    for (final iban in invalidIbans) {
      final outcome = schema.tryParse(iban);
      expect(outcome.isValid, isFalse, reason: iban);
      expect(outcome.issues.single.code, AcanthisIssueCodes.iban);
      expect(outcome.issues.single.message, 'Value must be a valid IBAN');
      expect(
        outcome.issues.single.formatMessage(
          catalog: AcanthisMessageCatalogs.italian,
        ),
        'Il valore deve essere un IBAN valido',
      );
    }
  });

  test('uuid validates RFC 9562 versions, nil/max UUIDs, and frozen parameters', () {
    final anyUuid = string().uuid();
    const nilUuid = '00000000-0000-0000-0000-000000000000';
    const maxUuidLower = 'ffffffff-ffff-ffff-ffff-ffffffffffff';
    const maxUuidUpper = 'FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF';

    String sampleFor(UuidVersion version, {bool upper = false}) {
      final nibble = version.name.substring(1);
      final value = '550e8400-e29b-${nibble}1d4-a716-446655440000';
      return upper ? value.toUpperCase() : value;
    }

    expect(anyUuid.validate(nilUuid), isTrue);
    expect(anyUuid.validate(maxUuidLower), isTrue);
    expect(anyUuid.validate(maxUuidUpper), isTrue);
    for (final version in UuidVersion.values) {
      expect(anyUuid.validate(sampleFor(version)), isTrue, reason: version.name);
      expect(
        anyUuid.validate(sampleFor(version, upper: true)),
        isTrue,
        reason: '${version.name} upper',
      );
    }

    for (final invalid in [
      '550e8400-e29b-01d4-a716-446655440000', // version 0
      '550e8400-e29b-91d4-a716-446655440000', // version 9
      '550e8400-e29b-41d4-7716-446655440000', // invalid variant 7
      '550e8400-e29b-41d4-c716-446655440000', // invalid variant c
      'not-a-uuid',
    ]) {
      final outcome = anyUuid.tryParse(invalid);
      expect(outcome.isValid, isFalse, reason: invalid);
      expect(outcome.issues.single.code, AcanthisIssueCodes.uuid);
      expect(outcome.issues.single.parameters, isEmpty);
      expect(outcome.issues.single.message, 'Value must be a valid UUID');
      expect(
        outcome.issues.single.formatMessage(
          catalog: AcanthisMessageCatalogs.italian,
        ),
        'Il valore deve essere un UUID valido',
      );
    }

    final checks = {
      for (final version in UuidVersion.values)
        version: PatternUuidStringChecks(version: version),
    };
    for (final version in UuidVersion.values) {
      final check = checks[version]!;
      expect(check.version, version);
      expect(check.parameters, {'version': version.name});
      expect(
        () => check.parameters['version'] = 'mutated',
        throwsUnsupportedError,
      );

      final schema = string().uuid(version: version);
      expect(schema.validate(sampleFor(version)), isTrue);
      expect(schema.validate(sampleFor(version, upper: true)), isTrue);
      expect(schema.validate(nilUuid), isFalse);
      expect(schema.validate(maxUuidLower), isFalse);
      expect(schema.validate(maxUuidUpper), isFalse);

      for (final other in UuidVersion.values) {
        if (other == version) continue;
        final outcome = schema.tryParse(sampleFor(other));
        expect(
          outcome.isValid,
          isFalse,
          reason: '${version.name} should reject ${other.name}',
        );
        expect(outcome.issues.single.code, AcanthisIssueCodes.uuid);
        expect(outcome.issues.single.parameters, {'version': version.name});
        expect(
          outcome.issues.single.message,
          'Value must be a valid UUID ${version.name}',
        );
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere un UUID ${version.name} valido',
        );
      }
    }
  });

  test('guid accepts any 8-4-4-4-12 hex identifier and reports localized issues', () {
    final schema = string().guid();
    const validGuids = [
      '00000000-0000-0000-0000-000000000000',
      'ffffffff-ffff-ffff-ffff-ffffffffffff',
      'FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF',
      '550e8400-e29b-41d4-a716-446655440000',
      '550e8400-e29b-01d4-0716-446655440000', // non-RFC-9562 version 0 & variant 0
      '550e8400-e29b-91d4-f716-446655440000', // non-RFC-9562 version 9 & variant f
      '12345678-9abc-DEF0-1234-56789ABCDEF0', // mixed case
    ];
    for (final guid in validGuids) {
      expect(schema.validate(guid), isTrue, reason: guid);
    }

    const invalidGuids = [
      '',
      '550e8400',
      '550e8400e29b41d4a716446655440000', // missing hyphens
      '550e8400-e29b-41d4-a716-44665544000g', // non-hex char
      '550e8400-e29b-41d4-a716-44665544000', // too short
      '550e8400-e29b-41d4-a716-4466554400000', // too long
      '{550e8400-e29b-41d4-a716-446655440000}', // braces not allowed
    ];
    for (final guid in invalidGuids) {
      final outcome = schema.tryParse(guid);
      expect(outcome.isValid, isFalse, reason: guid);
      expect(outcome.issues.single.code, AcanthisIssueCodes.guid);
      expect(outcome.issues.single.parameters, isEmpty);
      expect(outcome.issues.single.message, 'Value must be a valid GUID');
      expect(
        outcome.issues.single.formatMessage(
          catalog: AcanthisMessageCatalogs.italian,
        ),
        'Il valore deve essere un GUID valido',
      );
    }

    final check = PatternGuidStringChecks();
    expect(check.parameters, isEmpty);
    expect(() => check.parameters['k'] = 'v', throwsUnsupportedError);
  });

  test('email, iban, and card shorthands match string() builders and chain fluently', () async {
    final emailSchema = email();
    expect(emailSchema.checks.single, isA<EmailStringCheck>());
    expect((emailSchema.checks.single as EmailStringCheck).pattern, isNull);
    expect(emailSchema.parseResult('user@example.com').value, 'user@example.com');
    expect(emailSchema.validate('first.last+tag@sub.example.co'), isTrue);
    expect((await emailSchema.tryParseAsync('user@example.com')).isValid, isTrue);
    expect(emailSchema.tryParse(123).issues.single.code, AcanthisIssueCodes.type);
    final invalidEmail = emailSchema.tryParse('not-an-email');
    expect(invalidEmail.isValid, isFalse);
    expect(invalidEmail.issues.single.code, AcanthisIssueCodes.email);
    expect(
      invalidEmail.issues.single.message,
      'Value must be a valid email address',
    );
    expect(
      invalidEmail.issues.single.formatMessage(
        catalog: AcanthisMessageCatalogs.italian,
      ),
      'Il valore deve essere un indirizzo email valido',
    );
    expect(
      email().toLowerCase().parseResult('USER@EXAMPLE.COM').value,
      'user@example.com',
    );

    final ibanSchema = iban();
    expect(ibanSchema.checks.single, isA<IbanStringCheck>());
    expect(
      ibanSchema.parseResult('GB82WEST12345698765432').value,
      'GB82WEST12345698765432',
    );
    expect(ibanSchema.validate('DE89370400440532013000'), isTrue);
    expect(
      (await ibanSchema.tryParseAsync('GB82WEST12345698765432')).isValid,
      isTrue,
    );
    expect(ibanSchema.tryParse(null).issues.single.code, AcanthisIssueCodes.type);
    final invalidIban = ibanSchema.tryParse('GB82WEST12345698765433');
    expect(invalidIban.isValid, isFalse);
    expect(invalidIban.issues.single.code, AcanthisIssueCodes.iban);
    expect(invalidIban.issues.single.message, 'Value must be a valid IBAN');
    expect(
      invalidIban.issues.single.formatMessage(
        catalog: AcanthisMessageCatalogs.italian,
      ),
      'Il valore deve essere un IBAN valido',
    );
    expect(iban().startsWith('DE').validate('DE89370400440532013000'), isTrue);
    expect(iban().startsWith('DE').validate('GB82WEST12345698765432'), isFalse);

    final cardSchema = card();
    expect(cardSchema.checks.single, isA<CardStringCheck>());
    expect(
      cardSchema.parseResult('4532015112830366').value,
      '4532015112830366',
    );
    expect(cardSchema.validate('4532-0151-1283-0366'), isTrue);
    expect(cardSchema.validate('4532 0151 1283 0366'), isTrue);
    expect(
      (await cardSchema.tryParseAsync('4532015112830366')).isValid,
      isTrue,
    );
    expect(cardSchema.tryParse(42).issues.single.code, AcanthisIssueCodes.type);
    for (final invalid in [
      '',
      '4532015112830367', // bad Luhn check digit
      '123456789012', // 12 digits (too short)
      '12345678901234567890', // 20 digits (too long)
    ]) {
      final invalidCard = cardSchema.tryParse(invalid);
      expect(invalidCard.isValid, isFalse, reason: invalid);
      expect(invalidCard.issues.single.code, AcanthisIssueCodes.card);
      expect(
        invalidCard.issues.single.message,
        'Value must be a valid card number',
      );
      expect(
        invalidCard.issues.single.formatMessage(
          catalog: AcanthisMessageCatalogs.italian,
        ),
        'Il valore deve essere un numero di carta valido',
      );
    }
    expect(card().min(19).validate('4532-0151-1283-0366'), isTrue);
    expect(card().min(19).validate('4532015112830366'), isFalse);
  });

  test('email supports custom RegExp patterns on both string().email() and email()', () async {
    final corporatePattern = RegExp(
      r'^[a-z0-9._%+-]+@acme\.com$',
      caseSensitive: false,
    );
    final localhostPattern = RegExp(r'^[^@\s]+@localhost$');

    for (final schema in [
      string().email(pattern: corporatePattern),
      email(pattern: corporatePattern),
    ]) {
      final check = schema.checks.single as EmailStringCheck;
      expect(check.pattern, same(corporatePattern));
      expect(schema.validate('alice@acme.com'), isTrue);
      expect(schema.validate('ALICE.DOE@ACME.COM'), isTrue);
      expect((await schema.tryParseAsync('alice@acme.com')).isValid, isTrue);

      for (final rejected in [
        'alice@example.com', // valid standard email, excluded by pattern
        'not-an-email',
        '',
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.email);
        expect(outcome.issues.single.parameters, isEmpty);
        expect(
          outcome.issues.single.message,
          'Value must be a valid email address',
        );
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere un indirizzo email valido',
        );
      }
    }

    // Custom pattern replaces EmailValidator rather than intersecting with it.
    expect(email().validate('admin@localhost'), isFalse);
    for (final schema in [
      string().email(pattern: localhostPattern),
      email(pattern: localhostPattern),
    ]) {
      expect(schema.validate('admin@localhost'), isTrue);
      expect(schema.validate('admin@example.com'), isFalse);
      expect(
        schema.tryParse('admin@example.com').issues.single.code,
        AcanthisIssueCodes.email,
      );
    }
  });

  test('url supports hostname and protocol RegExp parameters on string().url() and url()', () async {
    final defaultUrl = url();
    final defaultCheck = defaultUrl.checks.single as UrlStringCheck;
    expect(defaultCheck.hostname, isNull);
    expect(defaultCheck.protocol, isNull);
    expect(defaultUrl.validate('https://example.com/path?a=1#top'), isTrue);
    expect(defaultUrl.validate('ftp://files.example.com'), isTrue);
    expect(defaultUrl.tryParse(123).issues.single.code, AcanthisIssueCodes.type);

    final acmeHost = RegExp(r'^(?:[a-z0-9-]+\.)?acme\.com$');
    for (final schema in [
      string().url(hostname: acmeHost),
      url(hostname: acmeHost),
    ]) {
      final check = schema.checks.single as UrlStringCheck;
      expect(check.hostname, same(acmeHost));
      expect(check.protocol, isNull);

      for (final valid in [
        'https://acme.com',
        'http://api.acme.com:8443/v1?ok=true#section',
        'wss://SUB.ACME.COM/socket',
      ]) {
        expect(schema.validate(valid), isTrue, reason: valid);
        expect((await schema.tryParseAsync(valid)).isValid, isTrue, reason: valid);
      }

      for (final rejected in [
        'https://example.com',
        'https://notacme.com',
        'https://acme.com.evil.org',
        'mailto:user@acme.com', // no host
        'not-a-url',
        '',
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.url);
        expect(outcome.issues.single.parameters, isEmpty);
        expect(outcome.issues.single.message, 'Value must be a valid URL');
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere un URL valido',
        );
      }
    }

    final httpsOnly = RegExp(r'^https$');
    final webProtocols = RegExp(r'^https?$');
    for (final schema in [
      string().url(protocol: httpsOnly),
      url(protocol: httpsOnly),
    ]) {
      final check = schema.checks.single as UrlStringCheck;
      expect(check.hostname, isNull);
      expect(check.protocol, same(httpsOnly));

      expect(schema.validate('https://example.com'), isTrue);
      expect(schema.validate('HTTPS://EXAMPLE.COM/docs'), isTrue);
      expect((await schema.tryParseAsync('https://example.com')).isValid, isTrue);

      for (final rejected in [
        'http://example.com',
        'ftp://example.com',
        'ws://example.com',
        'https://', // missing host
        '',
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.url);
        expect(outcome.issues.single.parameters, isEmpty);
      }
    }

    expect(url(protocol: webProtocols).validate('http://example.com'), isTrue);
    expect(url(protocol: webProtocols).validate('https://example.com'), isTrue);
    expect(url(protocol: webProtocols).validate('ftp://example.com'), isFalse);
    // Dart's Uri.scheme does not include the trailing ':' from WHATWG URL.protocol.
    expect(
      url(protocol: RegExp(r'^https:$')).validate('https://example.com'),
      isFalse,
    );

    final apiHost = RegExp(r'^api\.acme\.com$');
    for (final schema in [
      string().url(hostname: apiHost, protocol: httpsOnly),
      url(hostname: apiHost, protocol: httpsOnly),
    ]) {
      final check = schema.checks.single as UrlStringCheck;
      expect(check.hostname, same(apiHost));
      expect(check.protocol, same(httpsOnly));

      expect(schema.validate('https://api.acme.com/v1/users'), isTrue);
      expect(
        (await schema.tryParseAsync('https://api.acme.com/v1/users')).isValid,
        isTrue,
      );
      expect(schema.validate('http://api.acme.com/v1/users'), isFalse);
      expect(schema.validate('https://web.acme.com/v1/users'), isFalse);
      expect(schema.validate('ftp://other.example.com'), isFalse);
      expect(
        schema.tryParse('http://api.acme.com').issues.single.code,
        AcanthisIssueCodes.url,
      );
    }

    final chained = url(hostname: apiHost, protocol: httpsOnly).endsWith('/v1');
    expect(chained.validate('https://api.acme.com/v1'), isTrue);
    expect(chained.validate('https://api.acme.com/v2'), isFalse);
  });

  test('isoDate validates calendar-accurate ISO 8601 dates on string().isoDate() and isoDate()', () async {
    for (final schema in [string().isoDate(), isoDate()]) {
      final check = schema.checks.single as IsoDateStringCheck;
      expect(check.parameters, isEmpty);
      expect(() => check.parameters['k'] = 'v', throwsUnsupportedError);
      expect(schema.tryParse(20260115).issues.single.code, AcanthisIssueCodes.type);

      for (final valid in [
        '2026-01-15',
        '2024-02-29', // leap year
        '2000-02-29', // divisible by 400
        '0000-02-29', // ISO 8601 leap year 0000
        '2026-04-30',
        '2026-12-31',
      ]) {
        expect(schema.validate(valid), isTrue, reason: valid);
        expect((await schema.tryParseAsync(valid)).isValid, isTrue, reason: valid);
      }

      for (final rejected in [
        '',
        '2024-02-30', // calendar overflow
        '2023-02-29', // non-leap year
        '1900-02-29', // century non-leap year
        '2026-04-31', // April has 30 days
        '2026-13-01', // invalid month
        '2026-00-10', // invalid month
        '2026-01-00', // invalid day
        '2026-1-5', // not zero-padded
        '20260115', // compact form
        '2026-01-15T10:30:00Z', // datetime, not date
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.isoDate);
        expect(outcome.issues.single.parameters, isEmpty);
        expect(outcome.issues.single.message, 'Value must be a valid ISO 8601 date');
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere una data ISO 8601 valida',
        );
      }
    }

    expect(isoDate().startsWith('2026-').validate('2026-01-15'), isTrue);
    expect(isoDate().startsWith('2026-').validate('2025-01-15'), isFalse);
  });

  test('isoTime validates ISO 8601 times and precision on string().isoTime() and isoTime()', () async {
    expect(() => string().isoTime(precision: -2), throwsArgumentError);
    expect(() => isoTime(precision: -2), throwsArgumentError);

    for (final schema in [string().isoTime(), isoTime()]) {
      final check = schema.checks.single as IsoTimeStringCheck;
      expect(check.precision, isNull);
      expect(check.parameters, isEmpty);
      expect(() => check.parameters['k'] = 'v', throwsUnsupportedError);
      expect(schema.tryParse(1230).issues.single.code, AcanthisIssueCodes.type);

      for (final valid in [
        '00:00',
        '23:59',
        '14:30:00',
        '14:30:59.5',
        '14:30:59.123456',
      ]) {
        expect(schema.validate(valid), isTrue, reason: valid);
        expect((await schema.tryParseAsync(valid)).isValid, isTrue, reason: valid);
      }

      for (final rejected in [
        '',
        '0:00', // single-digit hour
        '24:00',
        '12:60',
        '12:30:60',
        '12:30:00.', // trailing dot
        '12:30:00Z', // timezone not allowed in time-only
        '2026-01-15T12:30:00Z',
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.isoTime);
        expect(outcome.issues.single.parameters, isEmpty);
        expect(outcome.issues.single.message, 'Value must be a valid ISO 8601 time');
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere un orario ISO 8601 valido',
        );
      }
    }

    // Minute-only precision (-1)
    final minuteOnly = isoTime(precision: -1);
    expect(minuteOnly.validate('09:15'), isTrue);
    expect(minuteOnly.validate('09:15:00'), isFalse);
    expect(minuteOnly.tryParse('09:15:00').issues.single.parameters, {'precision': -1});

    // Whole-second precision (0)
    final secondOnly = string().isoTime(precision: 0);
    expect(secondOnly.validate('09:15:30'), isTrue);
    expect(secondOnly.validate('09:15'), isFalse);
    expect(secondOnly.validate('09:15:30.1'), isFalse);

    // Exact fractional digit precision (3, 6, custom 2)
    final millis = isoTime(precision: 3);
    expect(millis.validate('09:15:30.123'), isTrue);
    expect(millis.validate('09:15:30'), isFalse);
    expect(millis.validate('09:15:30.12'), isFalse);
    expect(millis.validate('09:15:30.1234'), isFalse);
    expect(millis.tryParse('09:15:30').issues.single.parameters, {'precision': 3});

    expect(isoTime(precision: 6).validate('09:15:30.123456'), isTrue);
    expect(isoTime(precision: 2).validate('09:15:30.12'), isTrue);
    expect(isoTime(precision: 2).validate('09:15:30.123'), isFalse);
  });

  test('isoDateTime validates ISO 8601 datetimes, offsets, local, and precision', () async {
    expect(() => string().isoDateTime(precision: -2), throwsArgumentError);
    expect(() => isoDateTime(precision: -2), throwsArgumentError);

    for (final schema in [string().isoDateTime(), isoDateTime()]) {
      final check = schema.checks.single as IsoDateTimeStringCheck;
      expect(check.precision, isNull);
      expect(check.offset, isFalse);
      expect(check.local, isFalse);
      expect(check.parameters, isEmpty);
      expect(() => check.parameters['k'] = 'v', throwsUnsupportedError);
      expect(schema.tryParse(42).issues.single.code, AcanthisIssueCodes.type);

      for (final valid in [
        '2026-01-15T10:30Z',
        '2026-01-15T10:30:00Z',
        '2026-01-15T10:30:00.123Z',
        '2024-02-29T23:59:59.999999Z',
      ]) {
        expect(schema.validate(valid), isTrue, reason: valid);
        expect((await schema.tryParseAsync(valid)).isValid, isTrue, reason: valid);
      }

      for (final rejected in [
        '',
        '2026-01-15', // date only
        '2026-01-15 10:30:00Z', // space instead of T
        '2026-01-15t10:30:00z', // lowercase t/z
        '2026-01-15T10:30:00', // missing timezone
        '2026-01-15T10:30:00+02:00', // offset disabled by default
        '2024-02-30T10:30:00Z', // invalid calendar date
        '2023-02-29T10:30:00Z', // non-leap year
        '2026-01-15T24:00:00Z', // invalid hour
        '2026-01-15T10:30:00.Z', // trailing dot
      ]) {
        final outcome = schema.tryParse(rejected);
        expect(outcome.isValid, isFalse, reason: rejected);
        expect(outcome.issues.single.code, AcanthisIssueCodes.isoDateTime);
        expect(outcome.issues.single.parameters, isEmpty);
        expect(
          outcome.issues.single.message,
          'Value must be a valid ISO 8601 datetime',
        );
        expect(
          outcome.issues.single.formatMessage(
            catalog: AcanthisMessageCatalogs.italian,
          ),
          'Il valore deve essere una data e ora ISO 8601 valida',
        );
      }
    }

    // Offset enabled
    final withOffset = isoDateTime(offset: true);
    for (final valid in [
      '2026-01-15T10:30:00Z',
      '2026-01-15T10:30:00+02:00',
      '2026-01-15T10:30:00-05:30',
      '2026-01-15T10:30:00+0200',
      '2026-01-15T10:30:00+02',
    ]) {
      expect(withOffset.validate(valid), isTrue, reason: valid);
    }
    for (final rejected in [
      '2026-01-15T10:30:00', // still requires timezone
      '2026-01-15T10:30:00+24:00', // invalid offset hour
      '2026-01-15T10:30:00+02:60', // invalid offset minute
      '2026-01-15T10:30:00+2', // single-digit offset hour
    ]) {
      expect(withOffset.validate(rejected), isFalse, reason: rejected);
    }
    expect(withOffset.tryParse('2026-01-15T10:30:00').issues.single.parameters, {
      'offset': true,
    });

    // Local enabled (no offset)
    final withLocal = string().isoDateTime(local: true);
    expect(withLocal.validate('2026-01-15T10:30:00'), isTrue);
    expect(withLocal.validate('2026-01-15T10:30:00Z'), isTrue);
    expect(withLocal.validate('2026-01-15T10:30:00+02:00'), isFalse);

    // Both offset and local enabled
    final offsetAndLocal = isoDateTime(offset: true, local: true);
    expect(offsetAndLocal.validate('2026-01-15T10:30:00'), isTrue);
    expect(offsetAndLocal.validate('2026-01-15T10:30:00Z'), isTrue);
    expect(offsetAndLocal.validate('2026-01-15T10:30:00+02:00'), isTrue);

    // Precision options combined with offset/local
    final millisOffset = isoDateTime(precision: 3, offset: true);
    expect(millisOffset.validate('2026-01-15T10:30:00.123+02:00'), isTrue);
    expect(millisOffset.validate('2026-01-15T10:30:00+02:00'), isFalse);
    expect(millisOffset.validate('2026-01-15T10:30:00.12+02:00'), isFalse);
    expect(
      millisOffset.tryParse('2026-01-15T10:30:00Z').issues.single.parameters,
      {'precision': 3, 'offset': true},
    );

    expect(isoDateTime(precision: -1).validate('2026-01-15T10:30Z'), isTrue);
    expect(isoDateTime(precision: -1).validate('2026-01-15T10:30:00Z'), isFalse);
    expect(isoDateTime(precision: 0).validate('2026-01-15T10:30:00Z'), isTrue);
    expect(isoDateTime(precision: 0).validate('2026-01-15T10:30:00.1Z'), isFalse);

    // Pipes cleanly into Dart DateTime
    final parsedDate = isoDateTime().pipe(date(), transform: DateTime.parse);
    expect(
      parsedDate.parse('2026-01-15T10:30:00Z'),
      DateTime.utc(2026, 1, 15, 10, 30),
    );
  });
}
