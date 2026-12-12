# Changelog

## 2.1.0

- breaking!: rewrite core schema hierarchy around `Schema<Input, Output>` with
  direct execution methods (`parse`, `tryParse`, `parseAsync`, `tryParseAsync`,
  `validate`, `tryValidate`, `validateAsync`, `tryValidateAsync`, `isAsync`).
  `validate`/`validateAsync` return `bool`/`Future<bool>` (use `tryParse` or
  `tryParseAsync` for structured issues and messages).
- breaking!: remove legacy `AcanthisOutcome.errors` map projection and
  `AcanthisMessageResolver`; presentation formatting uses `AcanthisMessageCatalog`.
- breaking!: normalize invalid input conversion to structured `ValidationError`
  in throwing parsers; exceptions from transformation callbacks still propagate.
- breaking!: instance fields validate their complete child schema once, retaining
  field/index paths, original codes, parameters, and union branches. Nested
  checks and transformations now run; the original instance is returned unchanged.
- breaking!: make built-in date validator checks `final class` (closing subclass
  bypass in seeded mocking) and hide internal `CheckContext.createContext`.
- feat: add `SchemaRegistry`, `SchemaRegistryBuilder`, and `SchemaKey` for
  typed cross-module schema lookup, plus named JSON Schema 2020-12 (`$defs`)
  and OpenAPI 3.1 (`components.schemas`) bundle exporters (`exportJsonSchema`,
  `exportJsonSchemaBundle`, `exportJsonSchemaModesBundle`,
  `exportOpenApiComponents`, `exportOpenApiComponentsBundle`).
- feat: add representation-preserving nominal branding via `AcanthisBrand` /
  `brand()` / `schema.brand(...)` with explicit identity metadata, opt-in
  `x-acanthis-brand` export, seeded mocking, and compile-time/AOT verification.
- feat: add `Schema.mapOutput<T>` for ergonomic non-nullable output mapping.
- feat: add Dart-native and collection schemas: `enumeration()`, `stringBool()`,
  `uri()`, `duration()`, `bigInt()`, `bytes()`, `set()` / `.set()`, and typed
  Dart Record tuples (`tuple2()`–`tuple5()`), with seeded mocking and strict
  JSON Schema / OpenAPI export support where representable.
- feat: add `discriminatedUnion()` and `discriminatedUnionBy()` with O(1)
  dispatch, `invalidDiscriminator` diagnostics, and OpenAPI `discriminator`
  export/import, plus automatic O(1) indexing for unambiguous plain `union()`
  schemas.
- feat: add `ObjectSchema` field aliases (`.alias()`, `.aliases()`,
  `.namingConvention(AcanthisNamingConvention.*)`) and declarative sibling
  constraints (`.atLeastOneOf()`, `.mutuallyExclusive()`, `.exactlyOneOf()`,
  `.requiredTogether()`, `.requiredWith()`, `.prohibitedWith()`) with audited
  JSON Schema / OpenAPI `allOf` export.
- feat: add issue severity levels (`AcanthisIssueSeverity.error`, `warning`,
  `info`), non-blocking `.warn()` / `addWarning()` / `addInfo()` helpers, and
  scoped validation `groups:` (`GroupedCheck`, `GroupedAsyncCheck`,
  `AcanthisValidationScope(groups: ...)`, and live `session.updateGroups(...)`).
- feat: expand string format validators and top-level aliases with
  `email(pattern:)` (exporting `AcanthisRegexes`), `url(hostname:, protocol:)`,
  `uuid(version:)` / `uuidv4()` / `uuidv7()`, `guid()`, `iban()`, `card()`,
  `isoDateTime(precision:, offset:, local:)`, `isoDate()`, and
  `isoTime(precision:)`.
- feat: publish `AcanthisIssueCodes` string constants (including `containsItem`,
  `duplicateKey`, `invalidDiscriminator`, `isoDateTime`, `isoDate`, `isoTime`,
  `uriScheme`, `uriHost`, `uriAbsolute`, `uriRelative`, `duration`,
  `atLeastOneOf`, `mutuallyExclusive`, `exactlyOneOf`, `requiredTogether`,
  `requiredWith`, `prohibitedWith`, `jsonSchema.false`, `jsonSchema.not`,
  `refineWithRefs`, `refineWithCause`) and a versioned, locale-independent
  `issues.toTransport()` protocol without messages.
- feat: export `src/validators/date.dart` from `package:acanthis/acanthis.dart`.
- feat: support `string().enumerated(...)` (`EnumeratedStringCheck`) in strict
  JSON Schema 2020-12 and OpenAPI 3.1 exports.
- fix: use conditional `dart:io` import for `UncompromisedStringCheck` default
  HIBP lookup so `acanthis` compiles cleanly on Dart Web, Flutter Web, and Wasm.
- fix: rebase `$ref` entries inside `prefixItems` when exporting nested imported
  JSON contracts.
- fix: guard all parameterized English and Italian i18n catalog builders against
  missing or malformed parameters, fix Italian catalog entries returning English
  phrases, support `enumValues` fallback in `enumerated`, and align imported
  `pattern` issue parameters (`regExp`) with native `PatternStringCheck`.
- fix: preserve structured `ValidationError` metadata through base catches,
  fix `_JsonKey` numeric hashing for `int`/`double` equality in imported schemas,
  and fix seeded mock tuple length bounds and combined `multipleOf` LCM sampling.
- fix: remove unused `nanoid2` runtime dependency, widen `meta` constraint to
  `^1.15.0`, and exclude `docs/`, `packages/`, and `assets/` from published archives.
- fix: break `schema.dart`/`schema_graph.dart` and `template.dart`/`schema_export.dart`
  import cycles, and add `ValidationSchema` support to bound lazy schemas and
  `MetadataSchemaView`.

## 2.0.0

- breaking: remove `AcanthisParseResult` and `toOutcome()`. `parse`/`parseAsync` return raw values; `tryParse`/`tryParseAsync` return sealed `AcanthisValid`/`AcanthisInvalid` outcomes. Both outcome branches expose `value`; invalid values are best-effort output, not validated data.
- feat: `validate`/`validateAsync` return boolean validity, stopping at the first failure; `tryValidate`/`tryValidateAsync` run collecting validation. Async checks require the asynchronous entry points.
- feat: Add typed per-call context, selected-field rules with declared paths and
  conditional presence, and independent field/object collection policies.
- feat: Add atomic batches, nested edits, removal, revision snapshots, issue additions
  and removals, and dependency-aware reuse to live sessions.
- feat: Add async field pending state, debounce, cooperative cancellation, and disposal.
- refactor: Reject exact schema export for selected-field predicates.
- perf: resolve typed string-list executors once per batch and reduce first-use object-plan setup, retaining dynamic-list and subclass fallbacks.
- perf: reduce diagnostic metadata and path copying, avoid exception-based string type rejection, simplify single-check executors, and reduce flat-schema setup and primitive-list parsing overhead while preserving ordered issues and recovery behavior.
- feat: extend audited input/output JSON Schema 2020-12 and OpenAPI 3.1 exports with numeric bounds, scalar equality/enumeration, boolean checks, nonempty strings, list lengths, and stable recursive object references. Keep repeated constraints conjunctive and diagnose unaudited semantics explicitly.
- test: verify 1,620 runtime/input pairs and successful outputs with independent JSON Schema and OpenAPI validators; add a repeatable export audit runner.
- breaking: separate required nullable fields from optional presence; validate defaults for absent/null input consistently across execution modes. Preserve nullable nulls and keep invalid-input recovery unsuccessful.
- breaking: `partial()` now preserves omission, nullability and unknown-key policy; add `patch()` alias and suppress defaults only for omitted PATCH fields.
- feat: add explicit strip/preserve/reject unknown-key policies and structural input/output exports for JSON Schema 2020-12 and OpenAPI 3.1, with diagnostics for unsupported behavior.
- fix: preserve defaulted field values in live recovery without repeating transformations; validate pipeline defaults on their output side.

- fix: export ordinary OpenAPI unions using `anyOf` so inputs matching multiple branches remain valid.
- docs: record native issue compatibility, an executable presence/default/export audit, and selected-field rule design before changing live scheduling.

- test: add reproducible differential validation and lifecycle benchmarks for JIT/AOT, invalid inputs, large unions, transformed outputs, live updates, controlled async callbacks, and separate allocation/CPU profiling.
- feat: add `mockSeeded` with a documented supported subset, validation guarantees, resource limits and explained failures; bound the legacy list mock loop.
- fix: align sync/async recovery output, nested stripping, absent optional fields, and container sharing. Type-failure fallback mocking now uses a fixed seed for reproducible recovery.

- feat: emit ordered structured issues directly, retaining duplicate failures, typed data paths, constraint parameters, and nested union branch diagnostics. Add field/tree/JSON formatters and presentation-time message catalogs.
- fix: finalize the unreleased 2.0 path contract (`/account/email`, without a trailing check name), preserve diagnostics across async composition and live updates, and omit input values from built-in coercion messages. Missing dependencies use a stable `dependency` code.

- perf: reuse input maps and typed lists when validation leaves them unchanged. Parsed values can now share identity with their input; transformations, coercion, defaults, and unknown-key stripping retain their output handling.

- feat: add `watch` and `watchAsync` extensions on object schemas for synchronous and asynchronous live validation sessions. Synchronous sessions expose `explain(field)`; update deltas report executed fields and whether full validation ran.
- feat: add `validate`/`validateAsync`, typed validation outcomes, and structured issues with paths and JSON pointers.
- perf: specialize eligible object schemas with inline primitive checks and flattened nested validation.
- fix: execute object and list transformations once through async entry points, propagate nested stripped output without mutating input, and report invalid map/list inputs through non-throwing APIs.
- breaking: require Dart 3.13 or later. Parsed maps/lists may share input identity; copy the returned container explicitly when independent mutable output is required. Unknown properties are stripped at every object level unless that level uses passthrough.
- chore: update dependencies to ensure compatibility with the latest versions of Dart and Flutter, improving overall stability and performance of the library.
- fix: resolve issues with asynchronous validation in sessions, ensuring that all asynchronous checks are properly handled and that validation results are accurate and reliable.

## 1.6.0

- feat: add coercion support for all types, allowing for automatic type conversion when parsing values. This feature enables more flexible and user-friendly validation by accepting different input formats and converting them to the expected type.

## 1.5.4

- fix: Prevent nullable to be treated always like a pure type and use type purity to determine if the schema is pure or not, allowing for more complex schemas to be nullable without losing their purity.

## 1.5.3

- perf: improve general performances

## 1.5.2

- feat: add `AcanthisType#mock` to generate mocks values from the schema.

## 1.5.1

- feat: add dot-shorthand support for all types.
- feat: add `AcanthisInteger` and `AcanthisDouble` to represent integer and double types separately.
- feat: add `template` type to create template literal schemas with placeholders.

## 1.5.0

- feat: add Open API schema generation for all types.

## 1.4.6

- feat: add `AcanthisType#defaultValue` to get the default value of the schema.
- chore: `meta` dependency is now less strict.

## 1.4.5

- feat: add `CustomCauseCheck` to allow for custom checks that return a cause message on failure based on the input value.

## 1.4.4

- feat: pipes are now acanthis type and can be used to validate more complex structures.
- feat: date type accept now string, int and DateTime values.

## 1.4.3

- perf: improve performances again.

## 1.4.2

- chore: update dependencies
- perf: improved overall performances

## 1.4.1

- feat: add support for `literal` values in objects, unions, tuples, list

## 1.4.0

- feat: add support for class schemas with `classSchema<I, T>()`
- feat: add support for instances validation with `instance<T>()`
- feat: add support for discriminated union with `union<T>()` and `variant<T>()`

## 1.3.2

- fix(#14): change list parse values to dynamic values [#15](https://github.com/avesbox/acanthis/pull/15) by [francescovallone](https://github.com/francescovallone)

## 1.3.1

- fix: wrong error messages for missing keys when parsing maps [#13](https://github.com/avesbox/acanthis/pull/13) by [jesus-gueyp](https://github.com/jesus-gueyp)

>

## 1.3.0

- feat: add `AcanthisString#contained` to check if the string is one of the contained values.
- fix: `AcanthisString#enumerated` now accepts a optional parameter `nameTransformer` to transform the name property of the enum values if needed. [#12](https://github.com/avesbox/acanthis/pull/12) by [Hanibachi](https://github.com/Hanibachi)

## 1.2.3

- refactor: improve overall code quality and performance.
- feat: allow custom error message for all validators.

## 1.2.2

- refactor: add possiblity to use both String and RegExp for `AcanthisString#pattern` validator.
- feat: add `AcanthisType#elementType` to get the type of the schema.

## 1.2.1

- refactor: improve overall code quality and performance.
- remove 'fast_immutable_collections' dependency.

## 1.2.0

- feat: add `toJsonSchema` method to generate JSON Schema from Acanthis Types. [#10](https://github.com/avesbox/acanthis/pull/10) by [francescovallone](https://github.com/francescovallone)
- feat: add `tuple` validator to create a tuple schema. [#10](https://github.com/avesbox/acanthis/pull/10) by [francescovallone](https://github.com/francescovallone)
- feat: add several checks to multiple validators. [#10](https://github.com/avesbox/acanthis/pull/10) by [francescovallone](https://github.com/francescovallone)
- feat: add Metadata System to allow for adding metadata to schemas. [#10](https://github.com/avesbox/acanthis/pull/10) by [francescovallone](https://github.com/francescovallone)

## 1.1.0

- fix: `AcanthisMap.extend` method now does not override existing key-value pairs. [#7](https://github.com/avesbox/acanthis/pull/7) by [francescovallone](https://github.com/francescovallone)
- refactor: codebase is now immutable. [#6](https://github.com/avesbox/acanthis/pull/6) by [dickermoshe](https://github.com/dickermoshe)

## 1.0.2

- Add `differsFromNow` to the `AcanthisDate` validator.
- Add `double` and `between` to the `AcanthisNumber` validator.
- Add `time`, `url`, `card` and `hexColor` to the `AcanthisString` validator.

## 1.0.1

- Add `lazy` validator to allow for recursive schemas.

## 1.0.0

- Upgrade dependencies.
- Add async checks for all validators to allow for a more flexible validation process.
- Add `partial` validator to object validator.
- Add more String validators.
- Rename `customCheck` to `refine` in all validators.
- Add `refineAsync` to all validators.
- Add `pipe` and  `AcanthisPipeline` to allow for more complex validation and transformation processes.

## 0.1.3

### Features

- Add the `optionals` function to the `object` validator.

### Docs

- Add information about `optionals` in the `object` validator.

## 0.1.2

- Add the `addFieldDependency` function to the `object` validator.
- Add information about `addFieldDependency` in the `object` validator.
- Remove the `Operations` section from the documentation.

## 0.1.1

### Refactor

- The function `jsonObject` has been renamed as `object`.
- Add explicit information about the parse result object `AcanthisParseResult`.

## 0.1.0

- Add the `nullable` validator.
- Add the `union` validator.
- Add the `boolean` validator.
- Add transformation functions for all the validators except `nullable`, `boolean` and `union`.
- Add tests for all the validators (100% coverage 🎉).
- Add documentation for all the validators.
- [#1] Fix the `string().email()` validator that will now use the `email_validator` package.

## 0.0.1

- Initial version.
