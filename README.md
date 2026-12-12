# Acanthis

Runtime validation for Dart and Flutter (VM, AOT, Web, Wasm). Define reusable schemas, parse untrusted input into typed values, and report structured issues.

```dart
import 'package:acanthis/acanthis.dart';

void main() {
  final account = object({
    'name': string().trim().min(2),
    'email': string().email(),
    'age': integer().gte(18),
  });

  final result = account.tryParse({
    'name': ' Ada ',
    'email': 'ada@example.com',
    'age': 28,
  });

  if (result.isValid) {
    print(result.value['name']); // Ada
  } else {
    print(result.issues.formatFields());
  }
}
```

## Install

Requires Dart **3.13+**.

```sh
dart pub add acanthis
# or for Flutter:
flutter pub add acanthis
```

## Core API

| Method | Behavior |
| --- | --- |
| `parse(input)` | Returns parsed output or throws `ValidationError` at first failure |
| `tryParse(input)` | Returns `AcanthisValid<T>` or `AcanthisInvalid<T>` with ordered issues |
| `validate(input)` | Returns `bool` (stops at first failure) |
| `tryValidate(input)` | Returns `bool` (collects all checks) |

All methods have async counterparts (`parseAsync`, `tryParseAsync`, `validateAsync`, `tryValidateAsync`).

## Composition

```dart
enum Role { admin, editor, viewer }
extension type const Email._(String value) {}

// Primitives, Dart types & collections
final name = string().min(2);
final tags = name.set();
final pair = tuple2(name, integer().gte(0));
final role = enumeration(Role.values);
final timeout = duration().positive();
final flag = stringBool();
final scores = record(string(), integer().gte(0));

// Pipes, branding, discriminated unions, aliases & warnings
final age = string().pipe(integer().gte(18), transform: int.parse);
final email = string().trim().email().brand(Email._, name: 'Email');
final event = discriminatedUnion<Map<String, Object?>>('type', {
  'created': object({'type': literal('created'), 'id': string().notEmpty()}),
  'deleted': object({'type': literal('deleted'), 'id': string().notEmpty()}),
});
final profile = object({'firstName': name, 'email': email, 'phone': string()})
    .namingConvention(AcanthisNamingConvention.snakeCase)
    .optionals(['email', 'phone'])
    .atLeastOneOf(['email', 'phone']);
final password = string().min(6).warn(
  onCheck: (v) => v.length >= 12,
  name: 'app.weak_password',
);
```

## Documentation & Examples

- **Docs**: [acanthis.dev](https://acanthis.dev/introduction.html) — [schemas](https://acanthis.dev/defining-schemas.html), [Dart types](https://acanthis.dev/schemas/dart-types.html), [discriminated unions](https://acanthis.dev/schemas/unions.html#discriminated-union), [aliases & sibling rules](https://acanthis.dev/schemas/objects.html#field-aliases), [branding](https://acanthis.dev/branding.html), [severities & groups](https://acanthis.dev/contextual-rules.html#validation-groups), [live validation](https://acanthis.dev/live-validation.html), [i18n](https://acanthis.dev/error-customization.html), [registries](https://acanthis.dev/schema-registry.html), [JSON Schema](https://acanthis.dev/json-schema.html), [OpenAPI](https://acanthis.dev/open-api-schema.html), [mocking](https://acanthis.dev/seeded-mocking.html), [analyzer plugin](https://acanthis.dev/analyzer-plugin.html), and [V2 migration](https://acanthis.dev/migration-2.html).
- **LLM docs**: [acanthis.dev/llms.txt](https://acanthis.dev/llms.txt) and [acanthis.dev/llms-full.txt](https://acanthis.dev/llms-full.txt)
- **Examples**: [example/](https://github.com/avesbox/acanthis/tree/main/example)
- **Changelog**: [CHANGELOG.md](https://github.com/avesbox/acanthis/blob/main/CHANGELOG.md)

Licensed under [MIT](https://github.com/avesbox/acanthis/blob/main/LICENSE).
