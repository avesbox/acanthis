---
description: Static schema diagnostics, quick fixes, and typed extension-type DTO assists for Acanthis in your IDE.
---

# Analyzer plugin

`acanthis_analyzer_plugin` is an optional development package built on Dart's native `analysis_server_plugin` lifecycle (Dart **3.13+**). Analyzer dependencies stay out of your runtime `acanthis` dependency.

## Install

Enable the plugin in `analysis_options.yaml`, then restart the Dart Analysis Server:

```yaml
plugins:
  acanthis_analyzer_plugin: ^0.1.0
```

## Diagnostics and quick fixes

| Diagnostic | What it catches | Quick fix |
| --- | --- | --- |
| `invalid_literal_schema_input` | Missing required keys in direct map literals passed to `parse`, `tryParse`, `validate`, `watch`, and their async variants (objects with field aliases are skipped to avoid false positives) | **Fill missing schema keys** |
| `out_of_sync_schema_dto` | Generated DTO blocks whose fields or nullability drifted from their schema | **Regenerate schema DTO** |
| `acanthis_unknown_key` | Unknown keys in `pick`, `omit`, `optionals`, `alias`, `aliases`, `atLeastOneOf`, `mutuallyExclusive`, `exactlyOneOf`, `requiredTogether`, `requiredWith`, `prohibitedWith`, `checkFields`, `checkFieldsAsync`, `rule`, and `addFieldDependency` | — |
| `acanthis_sync_parse_async_schema` | Synchronous `parse`/`tryParse`/`validate`/`watch` calls on schemas with async operations (propagating through collections, `set`, `tuple2`–`tuple5`, `discriminatedUnion*`, Dart-native types, `.nullable()`, and `.warn()`) | **Use asynchronous validation** |
| `acanthis_contradictory_constraints` | Incompatible literal bounds (`min`/`max`, `gte`/`lte`, `positive`/`negative`, `isTrue`/`isFalse`, etc.) | — |

## Code assists

- **Generate or sync typed schema DTO**: Place the cursor on a top-level object schema (for example `userSchema`) to generate a `UserDto` extension type with typed getters, nested object DTOs, `create`, `copyWith`, `toJson`, and `<field>Key` constants (unwrapping `.warn()`, `.refine()`, `.meta()`, and `.withDefault()`). Pair it with `schema.mapOutput(UserDto.new)` to get statically typed DTO outputs from parsing.
- **Generate Acanthis schema from class**: Place the cursor on a Dart class declaration to generate a matching top-level `object(...)` schema.
- **Choose an upstream schema key**: Place the cursor inside a string argument of `pick`, `omit`, `optionals`, `checkFields`, `checkFieldsAsync`, or `addFieldDependency` to pick from the effective upstream schema keys.

See `packages/acanthis_analyzer_plugin/README.md` in the repository for full scope details and the memory audit.
