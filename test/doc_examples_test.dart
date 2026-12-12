import 'dart:io';

import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

enum _DocRole { admin, editor, viewer }

extension type const _DocEmail._(String value) {}

void main() {
  test('AcanthisRegexes is exported and works with email(pattern:)', () {
    final html5 = email(pattern: AcanthisRegexes.html5Email);
    final rfc5322 = email(pattern: AcanthisRegexes.rfc5322Email);

    expect(html5.validate('ada@example.com'), isTrue);
    expect(html5.validate('not-an-email'), isFalse);
    expect(rfc5322.validate('ada@example.com'), isTrue);
    expect(rfc5322.validate('not-an-email'), isFalse);
  });

  test('strings.md URL, card, IBAN, and ISO examples match documented results', () {
    final hostSchema = url(hostname: RegExp(r'^(?:[a-z0-9-]+\.)?example\.com$'));
    expect(hostSchema.validate('https://example.com'), isTrue);
    expect(hostSchema.validate('https://sub.example.com'), isTrue);
    expect(hostSchema.validate('https://evil-example.com'), isFalse);
    expect(hostSchema.validate('https://example.org'), isFalse);

    final protocolSchema = url(protocol: RegExp(r'^https?$'));
    expect(protocolSchema.validate('https://example.com'), isTrue);
    expect(protocolSchema.validate('http://example.com'), isTrue);
    expect(protocolSchema.validate('ftp://example.com'), isFalse);
    expect(protocolSchema.validate('myhttp://example.com'), isFalse);

    final cardSchema = card();
    expect(cardSchema.validate('4242 4242 4242 4242'), isTrue);
    expect(cardSchema.validate('424242424242424242'), isTrue);
    expect(cardSchema.validate('4242-4242-4242-4242'), isTrue);
    expect(cardSchema.validate('4242 4242 4242 4243'), isFalse);

    final ibanSchema = iban();
    expect(ibanSchema.validate('DE89370400440532013000'), isTrue);
    expect(ibanSchema.validate('DE89 3704 0044 0532 0130 00'), isFalse);
    expect(ibanSchema.validate('DE89370400440532013001'), isFalse);

    expect(isoDateTime().validate('2026-01-15T10:30:00Z'), isTrue);
    expect(isoDateTime().validate('2024-02-30T10:30:00Z'), isFalse);
    expect(isoDate().validate('2024-02-29'), isTrue);
    expect(isoDate().validate('2023-02-29'), isFalse);
    expect(isoTime(precision: 3).validate('09:30:45.123'), isTrue);
    expect(isoTime().validate('9:30'), isFalse);
  });

  test('homepage and README composition examples succeed', () {
    final account = object({
      'name': string().trim().min(2),
      'email': string().email(),
    });
    final result = account.tryParse({
      'name': ' Ada ',
      'email': 'ada@example.com',
    });
    expect(result.isValid, isTrue);
    expect(result.value['name'], 'Ada');

    final name = string().min(2);
    expect(name.set().parse(['Ada', 'Grace']), {'Ada', 'Grace'});
    expect(tuple2(name, integer().gte(0)).parse(['Ada', 10]), ('Ada', 10));
    expect(enumeration(_DocRole.values).parse('admin'), _DocRole.admin);
    expect(duration().positive().parse('PT1M'), const Duration(minutes: 1));
    expect(stringBool().parse('yes'), isTrue);

    final branded = string().trim().email().brand(_DocEmail._, name: 'Email');
    expect(branded.parse(' ada@example.com ').value, 'ada@example.com');

    final profile = object({
      'firstName': name,
      'email': branded,
      'phone': string(),
    })
        .namingConvention(AcanthisNamingConvention.snakeCase)
        .optionals(['email', 'phone'])
        .atLeastOneOf(['email', 'phone']);
    final parsedProfile = profile.parse({
      'first_name': 'Ada',
      'email': 'ada@example.com',
    });
    expect(parsedProfile['firstName'], 'Ada');
  });

  test('env-config.md recipe validates and coerces environment variables', () {
    final configSchema = object({
      'appEnv': enumeration(_DocRole.values).withDefault(_DocRole.viewer),
      'port': integer().coerce().between(1, 65535).withDefault(8080),
      'debug': stringBool().withDefault(false),
      'apiBaseUrl': uri().https(),
      'requestTimeout': duration()
          .positive()
          .withDefault(const Duration(seconds: 30)),
      'tlsCertPath': string().notEmpty(),
      'tlsKeyPath': string().notEmpty(),
    })
        .namingConvention(AcanthisNamingConvention.snakeCase)
        .optionals(['tlsCertPath', 'tlsKeyPath'])
        .requiredTogether(['tlsCertPath', 'tlsKeyPath']);

    final rawEnv = {
      'APP_ENV': 'admin',
      'PORT': '443',
      'DEBUG': 'off',
      'API_BASE_URL': 'https://api.acanthis.dev',
      'REQUEST_TIMEOUT': 'PT15S',
    };
    final normalized = {
      for (final entry in rawEnv.entries) entry.key.toLowerCase(): entry.value,
    };
    final parsed = configSchema.parse(normalized);
    expect(parsed['appEnv'], _DocRole.admin);
    expect(parsed['port'], 443);
    expect(parsed['debug'], isFalse);
    expect(parsed['apiBaseUrl'], Uri.parse('https://api.acanthis.dev'));
    expect(parsed['requestTimeout'], const Duration(seconds: 15));

    // Providing only one TLS path fails requiredTogether.
    final partialTls = configSchema.tryParse({
      ...normalized,
      'tls_cert_path': '/etc/ssl/cert.pem',
    });
    expect(partialTls.isValid, isFalse);
    expect(partialTls.issues.single.code, AcanthisIssueCodes.requiredTogether);
  });

  test('every built-in AcanthisIssueCodes value is documented in error-customization.md', () {
    final doc = File('.website/error-customization.md');
    if (!doc.existsSync()) return;
    final content = doc.readAsStringSync();
    final missing = <String>[
      for (final code in AcanthisIssueCodes.values)
        if (!content.contains('`$code`')) code,
    ];
    expect(missing, isEmpty, reason: 'Undocumented issue codes: $missing');
  });
}
