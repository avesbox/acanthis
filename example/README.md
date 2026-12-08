# Acanthis Examples

Runnable examples organized by feature area. Run any command from the repository
root after `dart pub get` (requires Dart 3.13+).

| Example | What it demonstrates | Command |
| --- | --- | --- |
| [Quickstart](main.dart) | Defining an object schema, defaults, `tryParse`, and field formatting | `dart run example/main.dart` |
| [01 — Request Validation](01-request-validation/main.dart) | JSON decoding, 400/422/201/200 responses, `toTransport()`, and PATCH omission vs null | `dart run example/01-request-validation/main.dart` |
| [02 — Cross-Field Rules](02-cross-field-rules/main.dart) | Selected-field rules, typed `AcanthisValidationScope` context, and async rules | `dart run example/02-cross-field-rules/main.dart` |
| [03 — Live Validation](03-live-validation/main.dart) | Incremental `watchAsync` sessions, debounce, atomic batches, and issue deltas | `dart run example/03-live-validation/main.dart` |
| [04 — Localization & Issues](04-localization-and-issues/main.dart) | `formatFields`, `formatTree`, `toTransport()`, and zone-scoped locale overrides | `dart run example/04-localization-and-issues/main.dart` |
| [05 — Branding & Instances](05-branding-and-instances/main.dart) | Nominal extension-type `.brand()`, `x-acanthis-brand`, `ClassSchemaBuilder`, and `instance()` | `dart run example/05-branding-and-instances/main.dart` |
| [06 — Schema Registry](06-schema-registry/main.dart) | Cross-module `SchemaRegistry` reuse and named OpenAPI 3.1 `components.schemas` export | `dart run example/06-schema-registry/main.dart` |
| [07 — JSON & OpenAPI Contracts](07-json-and-openapi-contracts/main.dart) | Audited JSON Schema 2020-12 export, OpenAPI 3.1 import, and JSON pointers | `dart run example/07-json-and-openapi-contracts/main.dart` |
| [08 — Seeded Mocking](08-seeded-mocking/main.dart) | Reproducible `mockSeeded` generation with custom domain generators | `dart run example/08-seeded-mocking/main.dart` |

For framework walkthroughs, see the documentation at
[acanthis.dev](https://acanthis.dev/introduction.html) (including the
[Flutter live-form recipe](https://acanthis.dev/flutter-live-form.html) and
[request-validation guide](https://acanthis.dev/request-validation.html)).
