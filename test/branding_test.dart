import 'dart:convert';

import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

extension type const _Email._(String value) {}

extension type const _UserId._(String value) {}

final class _WrappedId {
  const _WrappedId(this.raw);
  final String raw;
  @override
  bool operator ==(Object other) => other is _WrappedId && other.raw == raw;
  @override
  int get hashCode => raw.hashCode;
}

void main() {
  test('brand requires non-empty name and preserves explicit identity', () {
    expect(() => string().brand(_Email._, name: ''), throwsArgumentError);
    expect(() => string().brand(_Email._, name: '   '), throwsArgumentError);
    final email = string().email().brand(_Email._, name: 'Email');
    final userId = Acanthis.brand(
      string().notEmpty(),
      _UserId._,
      name: 'UserId',
    );
    expect(email.brandName, 'Email');
    expect(userId.brandName, 'UserId');
    expect(email.includeBrandExtension, isFalse);
  });

  test('branded extension types compose statically and retain underlying diagnostics', () {
    var wraps = 0;
    final emailSchema = string().trim().email().brand((v) {
      wraps++;
      return _Email._(v);
    }, name: 'Email');

    final _Email parsed = emailSchema.parse(' ada@example.com ');
    expect(parsed.value, 'ada@example.com');
    expect(wraps, 1);

    final List<_Email> emails = emailSchema.list().parse([
      'a@example.com',
      'b@example.com',
    ]);
    expect(emails.map((e) => e.value), ['a@example.com', 'b@example.com']);
    expect(wraps, 3);

    final _Email? maybe = emailSchema.nullable().parse(null);
    expect(maybe, isNull);
    expect(wraps, 3);

    // Invalid input retains inner code, path, and never calls wrap.
    final rawFail = string().email().tryParse('not-an-email');
    final brandedFail = emailSchema.tryParse('not-an-email');
    expect(brandedFail.isValid, isFalse);
    expect(brandedFail.issues.single.code, rawFail.issues.single.code);
    expect(brandedFail.issues.single.code, AcanthisIssueCodes.email);
    expect(wraps, 3);

    // Direct JSON encoding preserves representation for extension types.
    expect(jsonEncode({'email': parsed}), '{"email":"ada@example.com"}');
  });

  test(
    'brand supports wrapper classes, domain refinements, defaults, and errors',
    () async {
      final wrapped = string()
          .notEmpty()
          .brand((value) {
            if (value == 'bad-format') throw const FormatException('bad');
            if (value == 'boom') throw StateError('bug');
            return _WrappedId(value);
          }, name: 'WrappedId')
          .refine(
            onCheck: (id) => id.raw.startsWith('id_'),
            name: 'app.idPrefix',
            error: 'Must start with id_',
          )
          .withDefault(const _WrappedId('id_default'));

      expect(wrapped.parse(null), const _WrappedId('id_default'));
      expect(wrapped.parse('id_1'), const _WrappedId('id_1'));
      expect(wrapped.tryParse('other').issues.single.code, 'app.idPrefix');
      expect(wrapped.tryParse('bad-format').issues.single.code, 'transform');
      expect(() => wrapped.tryParse('boom'), throwsStateError);

      final asyncBrand = string()
          .notEmpty()
          .brand(_Email._, name: 'AsyncEmail')
          .refineAsync(
            CallbackAsyncCheck((email, ctx) async {
              await Future<void>.delayed(Duration.zero);
              if (!email.value.endsWith('@example.com')) {
                ctx.addIssue('app.domain');
              }
            }),
          );
      expect(asyncBrand.isAsync, isTrue);
      expect(() => asyncBrand.parse('a@example.com'), throwsStateError);
      expect(
        (await asyncBrand.parseAsync('a@example.com')).value,
        'a@example.com',
      );
      expect(
        (await asyncBrand.tryParseAsync('a@other.com')).issues.single.code,
        'app.domain',
      );
    },
  );

  test('brand works in live sessions and objects with optional fields', () {
    final userId = string().notEmpty().brand(_UserId._, name: 'UserId');
    final form = object({'id': userId, 'secondaryId': userId})
        .optionals(['secondaryId']);

    final session = form.watch({'id': ''});
    expect(session.issues.single.path, ['id']);
    expect(session.issues.single.code, AcanthisIssueCodes.notEmpty);

    session.set('id', 'usr_1');
    expect(session.issues, isEmpty);
    expect(session.validated!['id'], 'usr_1');
    expect(session.validated!.containsKey('secondaryId'), isFalse);
  });

  test('brand exports audited JSON Schema and OpenAPI 3.1 representation-preservingly', () {
    final base = string().notEmpty();
    final plain = base.brand(_UserId._, name: 'UserId');
    final annotated = base.brand(
      _UserId._,
      name: 'UserId',
      includeBrandExtension: true,
    );

    expect(
      plain.toOpenApiSchema(mode: AcanthisSchemaMode.input),
      base.toOpenApiSchema(mode: AcanthisSchemaMode.input),
    );
    expect(annotated.toOpenApiSchema(mode: AcanthisSchemaMode.input), {
      ...base.toOpenApiSchema(mode: AcanthisSchemaMode.input),
      'x-acanthis-brand': 'UserId',
    });

    final contract = fromJsonSchema(
      annotated.toJsonSchema(mode: AcanthisSchemaMode.input),
    );
    expect(contract.validate('usr_1'), isTrue);
    expect(contract.validate(''), isFalse);

    // Works inside SchemaRegistry R4/R5 named bundles.
    const idKey = SchemaKey<_UserId, AcanthisBrand<String, _UserId>>('user.id');
    const accountKey = SchemaKey<Map<String, Object?>, ObjectSchema>('account');
    final account = object({'id': annotated});
    final registry =
        (SchemaRegistryBuilder()
              ..add(idKey, annotated)
              ..add(accountKey, account))
            .build();
    final bundle = registry.exportOpenApiComponents(
      mode: AcanthisSchemaMode.input,
      roots: [accountKey],
    );
    final schemas =
        (bundle['components'] as Map)['schemas'] as Map<String, Object?>;
    expect((schemas['user.id'] as Map)['x-acanthis-brand'], 'UserId');

    // Rejects unaudited brand-level checks or conflicting x-acanthis-brand metadata.
    expect(
      () => plain
          .refine(onCheck: (_) => true)
          .toJsonSchema(mode: AcanthisSchemaMode.input),
      throwsA(isA<AcanthisSchemaExportException>()),
    );
    expect(
      () => annotated
          .meta(
            const MetadataEntry<_UserId>(
              otherProperties: {'x-acanthis-brand': 'Other'},
            ),
          )
          .toJsonSchema(mode: AcanthisSchemaMode.input),
      throwsA(isA<AcanthisSchemaExportException>()),
    );
  });

  test('mockSeeded supports branded extension types and wrapper classes', () {
    final emailSchema = string().email().brand(_Email._, name: 'Email');
    final wrappedSchema = string().notEmpty().brand(
      _WrappedId.new,
      name: 'WrappedId',
    );

    final _Email email = emailSchema.mockSeeded(seed: 7);
    expect(emailSchema.validate(email.value), isTrue);
    expect(emailSchema.mockSeeded(seed: 7), email);

    final _WrappedId wrapped = wrappedSchema.mockSeeded(seed: 7);
    expect(wrapped.raw, isNotEmpty);

    final obj = object({'email': emailSchema, 'wrapped': wrappedSchema});
    final mocked = obj.mockSeeded(seed: 11);
    expect(mocked['email'], isA<_Email>());
    expect(mocked['wrapped'], isA<_WrappedId>());
  });
}
