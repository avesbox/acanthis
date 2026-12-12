---
description: Define reusable schemas for Dart and Flutter. Parse input, transform values, and report structured issues.
---

# Introduction {#introduction}

Acanthis validates data at runtime. Define a schema, pass it an input, and get a typed value or issues that describe what failed.

```dart
import 'package:acanthis/acanthis.dart';

void main() {
  final email = string().trim().email();

  final String address = email.parse(' ada@example.com ');
  print(address); // ada@example.com
  print(email.validate('invalid')); // false
}
```

Schemas compose: use the same email schema in an object, a list, or a nullable field. Fluent methods return new schemas, so adding a check leaves the original reusable.

## Installation

Acanthis V2 requires Dart **3.13 or later** (or a Flutter SDK with a compatible Dart version) and supports Dart VM, AOT, Web, and Wasm.

::: code-group

```sh [Dart]
dart pub add acanthis
```

```sh [Flutter]
flutter pub add acanthis
```

:::

All public APIs are available from one import:

```dart
import 'package:acanthis/acanthis.dart';
```

## Choose your next step

<div class="doc-cards">
  <a href="/basic-usage.html">
    <strong>Quick start</strong>
    <span>Define your first object, parse input, and handle validation errors.</span>
  </a>
  <a href="/defining-schemas.html">
    <strong>Schema reference</strong>
    <span>Browse all built-in types, Dart-native schemas, unions, and composition.</span>
  </a>
  <a href="/validation-results.html">
    <strong>Results, issues &amp; warnings</strong>
    <span>Format field errors, localize messages, or serialize wire-ready payloads.</span>
  </a>
  <a href="/live-validation.html">
    <strong>Live validation</strong>
    <span>Revalidate forms incrementally as fields change, with async debouncing.</span>
  </a>
  <a href="/json-schema.html">
    <strong>JSON Schema &amp; OpenAPI</strong>
    <span>Export audited contracts and named component bundles, or import specs.</span>
  </a>
  <a href="/analyzer-plugin.html">
    <strong>Analyzer plugin</strong>
    <span>Add native Dart 3.13 IDE diagnostics, quick fixes, and typed DTO assists.</span>
  </a>
</div>

Upgrading from V1? Follow the [V2 migration guide](/migration-2).

Acanthis needs no `build_runner` or code generation. Objects return maps; reach for `.brand()`, `.mapOutput()`, a [class schema](/schemas/instances#class-schemas), or the optional [Analyzer plugin](/analyzer-plugin) DTO assist when you want nominal Dart types as output.
