---
description: Wrap validated values in nominal Dart extension types or wrapper classes while preserving diagnostics, mocking, and strict JSON/OpenAPI export.
---

# Branding {#branding}

Nominal branding prevents accidentally mixing values that share the same underlying Dart type (such as `UserId` and `Email`, which are both `String` at runtime).

Use `.brand<B>(wrap, name: ...)` with a Dart `extension type` (zero wrapper allocation) or a wrapper class:

```dart
import 'package:acanthis/acanthis.dart';

extension type const Email._(String value) {}
extension type const UserId._(String value) {}

final emailSchema = string().trim().email().brand(Email._, name: 'Email');
final userIdSchema = string().notEmpty().brand(UserId._, name: 'UserId');

void sendWelcome(UserId id, Email email) {
  print('Welcome ${id.value} (${email.value})');
}

void main() {
  final UserId id = userIdSchema.parse('usr_42');
  final Email email = emailSchema.parse(' ada@example.com ');

  sendWelcome(id, email);
  // sendWelcome(email, id);         // Compile-time error
  // sendWelcome('usr_42', email);   // Compile-time error
}
```

You can also use the top-level `brand(schema, wrap, name: ...)` or `Acanthis.brand(...)` factory.

## Why `name` is required

Dart extension types erase to their representation type at runtime (`Email` erases to `String`). The explicit, non-empty `name` gives the schema a stable identity (`schema.brandName`) for tooling, registries, and optional export metadata without relying on `B.toString()`.

## Composition

`AcanthisBrand<U, B>` supports the full fluent schema surface:

```dart
final List<Email> emails = emailSchema.list().parse([
  'ada@example.com',
  'grace@example.com',
]);
final Email? optionalEmail = emailSchema.nullable().parse(null);

final account = object({
  'id': userIdSchema,
  'email': emailSchema,
});
```

You can also attach `.withDefault(...)`, `.meta(...)`, `.refine(...)`, `.warn(...)`, `.refineAsync(...)`, `.transform(...)`, `.transformAsync(...)`, register branded schemas in a `SchemaRegistry`, and use them as fields inside watched `ObjectSchema` live sessions (`watch` / `watchAsync`).

## Diagnostics and conversion

- **Original errors stay intact**: when the inner schema fails, `wrap` is never called and the resulting issues keep their exact original `code`, `path`, `parameters`, and union `branches` (for example, `email` instead of a generic brand error).
- **Converter exceptions**: if `wrap` throws `FormatException`, it becomes a `transform` issue; other exceptions propagate unchanged.
- **Additional domain predicates**: add `.refine(..., name: 'app.rule')` after `.brand(...)` for brand-specific checks.

## JSON Schema and OpenAPI export

Unlike `.pipe()` (which rejects export because arbitrary converters can change wire representation), `.brand()` declares a representation-preserving wrapper:

```dart
final userId = string().notEmpty().brand(
  UserId._,
  name: 'UserId',
  includeBrandExtension: true,
);

print(userId.toOpenApiSchema(mode: AcanthisSchemaMode.input));
// {type: string, allOf: [{minLength: 1}], x-acanthis-brand: UserId}
```

- By default (`includeBrandExtension: false`), export emits the exact inner JSON Schema / OpenAPI contract.
- Set `includeBrandExtension: true` to opt into emitting `x-acanthis-brand` as explicit vendor metadata.
- Adding unaudited brand-level checks or transforms causes export to throw `AcanthisSchemaExportException` rather than silently dropping rules.
- Works seamlessly inside [SchemaRegistry named bundles](/schema-registry#named-json-schema-openapi-bundles).

## Seeded mocking

Branded schemas (both extension types and wrapper classes) work with `mock()` and `mockSeeded()`:

```dart
final Email sample = emailSchema.mockSeeded(seed: 42);
print(sample.value);
```

See [Branding and Instances](https://github.com/avesbox/acanthis/blob/main/example/05-branding-and-instances/main.dart) for a complete runnable example combining `.brand()`, `ClassSchemaBuilder`, and `instance()`.
