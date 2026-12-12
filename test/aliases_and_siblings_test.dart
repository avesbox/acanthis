import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

void main() {
  group('ObjectSchema field aliases', () {
    test('resolves single alias, ordered fallbacks, and canonical precedence', () {
      final schema = object({
        'userId': string(),
        'firstName': string(),
      }).aliases({
        'userId': ['user_id', 'uid'],
        'firstName': ['first_name'],
      }).unknownKeys(AcanthisUnknownKeys.reject);

      expect(
        schema.parse({'user_id': 'u1', 'first_name': 'Ada'}),
        {'userId': 'u1', 'firstName': 'Ada'},
      );
      expect(
        schema.parse({'uid': 'u2', 'first_name': 'Grace'}),
        {'userId': 'u2', 'firstName': 'Grace'},
      );
      // Canonical wins over alias, and alias is not rejected as unknownKey.
      expect(
        schema.parse({'userId': 'canonical', 'user_id': 'alias', 'firstName': 'Ada'}),
        {'userId': 'canonical', 'firstName': 'Ada'},
      );
      // Truly unknown key is still rejected.
      final unknown = schema.tryParse({
        'user_id': 'u1',
        'first_name': 'Ada',
        'extra': 1,
      });
      expect(unknown.isValid, isFalse);
      expect(unknown.issues.single.code, AcanthisIssueCodes.unknownKey);
      expect(unknown.issues.single.path, ['extra']);
    });

    test('namingConvention registers snake_case/kebab-case/PascalCase aliases', () {
      final snake = object({
        'firstName': string(),
        'accountBalance': integer(),
      }).namingConvention(AcanthisNamingConvention.snakeCase);

      expect(
        snake.parse({'first_name': 'Ada', 'account_balance': 100}),
        {'firstName': 'Ada', 'accountBalance': 100},
      );

      final kebab = object({
        'contentType': string(),
      }).namingConvention(AcanthisNamingConvention.kebabCase);
      expect(kebab.parse({'content-type': 'application/json'}), {
        'contentType': 'application/json',
      });
    });

    test('validates alias conflicts, live invalidation, and audited export', () {
      final base = object({'a': string(), 'b': string()});
      expect(() => base.alias('missing', 'x'), throwsArgumentError);
      expect(() => base.alias('a', 'b'), throwsArgumentError);
      expect(
        () => base.alias('a', 'shared').alias('b', 'shared'),
        throwsArgumentError,
      );

      final aliased = object({
        'firstName': string().min(2),
        'lastName': string().min(2),
      }).alias('firstName', 'first_name');

      final session = aliased.watch({'first_name': 'A', 'lastName': 'Lovelace'});
      expect(session.validated, isNull);
      final delta = session.set('first_name', 'Ada');
      expect(delta.validated, {'firstName': 'Ada', 'lastName': 'Lovelace'});

      final exportableAliased = object({
        'firstName': string(),
        'lastName': string(),
      }).alias('firstName', 'first_name');
      expect(
        () => exportableAliased.toJsonSchema(mode: AcanthisSchemaMode.input),
        throwsA(isA<AcanthisSchemaExportException>()),
      );
      final outSchema = exportableAliased.toJsonSchema(
        mode: AcanthisSchemaMode.output,
      );
      expect((outSchema['properties'] as Map).keys, ['firstName', 'lastName']);
    });
  });

  group('declarative sibling constraints', () {
    test('atLeastOneOf, mutuallyExclusive, exactlyOneOf, requiredTogether', () {
      final contact = object({
        'email': string().email(),
        'phone': string().min(5),
      }).optionals(['email', 'phone']).atLeastOneOf(['email', 'phone']);

      expect(contact.validate({'email': 'a@b.com'}), isTrue);
      expect(contact.validate({'phone': '12345'}), isTrue);
      expect(contact.validate({'email': 'a@b.com', 'phone': '12345'}), isTrue);
      final emptyContact = contact.tryParse({});
      expect(emptyContact.isValid, isFalse);
      expect(emptyContact.issues.single.code, AcanthisIssueCodes.atLeastOneOf);

      final auth = object({
        'token': string(),
        'password': string(),
      }).optionals(['token', 'password']).exactlyOneOf(['token', 'password']);

      expect(auth.validate({'token': 'abc'}), isTrue);
      expect(auth.tryParse({}).issues.single.code, AcanthisIssueCodes.exactlyOneOf);
      expect(
        auth.tryParse({'token': 'a', 'password': 'b'}).issues.single.code,
        AcanthisIssueCodes.exactlyOneOf,
      );

      final exclusive = object({
        'a': string(),
        'b': string(),
      }).optionals(['a', 'b']).mutuallyExclusive(['a', 'b']);
      expect(exclusive.validate({}), isTrue);
      expect(exclusive.validate({'a': '1'}), isTrue);
      expect(
        exclusive.tryParse({'a': '1', 'b': '2'}).issues.single.code,
        AcanthisIssueCodes.mutuallyExclusive,
      );

      final range = object({
        'start': integer(),
        'end': integer(),
      }).optionals(['start', 'end']).requiredTogether(['start', 'end']);
      expect(range.validate({}), isTrue);
      expect(range.validate({'start': 1, 'end': 2}), isTrue);
      expect(
        range.tryParse({'start': 1}).issues.single.code,
        AcanthisIssueCodes.requiredTogether,
      );
    });

    test('requiredWith and prohibitedWith attach issues to target fields', () {
      final payment = object({
        'cardNumber': string(),
        'cvv': string(),
        'expiry': string(),
        'bankIban': string(),
      })
          .optionals(['cardNumber', 'cvv', 'expiry', 'bankIban'])
          .requiredWith('cardNumber', ['cvv', 'expiry'])
          .prohibitedWith('cardNumber', ['bankIban']);

      expect(payment.validate({}), isTrue);
      expect(
        payment.validate({'cardNumber': '4111', 'cvv': '123', 'expiry': '12/30'}),
        isTrue,
      );

      final missingCvv = payment.tryParse({'cardNumber': '4111', 'expiry': '12/30'});
      expect(missingCvv.isValid, isFalse);
      expect(missingCvv.issues.single.code, AcanthisIssueCodes.requiredWith);
      expect(missingCvv.issues.single.path, ['cvv']);

      final conflict = payment.tryParse({
        'cardNumber': '4111',
        'cvv': '123',
        'expiry': '12/30',
        'bankIban': 'IT60...',
      });
      expect(conflict.isValid, isFalse);
      expect(conflict.issues.single.code, AcanthisIssueCodes.prohibitedWith);
      expect(conflict.issues.single.path, ['bankIban']);
    });

    test('exports audited JSON Schema matching runtime semantics', () {
      final schema = object({
        'email': string(),
        'phone': string(),
        'card': string(),
        'cvv': string(),
      })
          .optionals(['email', 'phone', 'card', 'cvv'])
          .atLeastOneOf(['email', 'phone'])
          .requiredWith('card', ['cvv']);

      final exported = schema.toJsonSchema(mode: AcanthisSchemaMode.input);
      final contract = fromJsonSchema(exported);

      for (final sample in <Map<String, Object?>>[
        {},
        {'email': 'a'},
        {'email': 'a', 'card': '4111'},
        {'email': 'a', 'card': '4111', 'cvv': '123'},
        {'phone': '1', 'card': '4111', 'cvv': '123'},
      ]) {
        expect(
          contract.validate(sample),
          schema.validate(sample),
          reason: 'Mismatch on $sample',
        );
      }
    });
  });
}
