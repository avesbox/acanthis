# Acanthis analyzer plugin

Static schema diagnostics, quick fixes, and typed DTO assists for [Acanthis](https://pub.dev/packages/acanthis), built on the native Dart `analysis_server_plugin` lifecycle (Dart 3.13+). Analyzer dependencies stay isolated in this development package.

## Install

Enable the plugin in your project's `analysis_options.yaml`, then restart the Dart Analysis Server:

```yaml
plugins:
  acanthis_analyzer_plugin: ^0.1.0
```

For local monorepo development against this repository, use a path plugin entry instead:

```yaml
plugins:
  acanthis_analyzer_plugin:
    path: /absolute/path/to/acanthis/packages/acanthis_analyzer_plugin
```

After editing local plugin Dart sources, restart the IDE's Dart Analysis Server to load the updated plugin code. Existing server instances can keep running the previously loaded plugin even when diagnostics refresh.

`lib/main.dart` exports the required `plugin` instance. It registers one warning
rule with five diagnostics, an async parse quick fix, and schema/DTO assists. Warnings
are enabled by default; use the plugin's `diagnostics` configuration or the
standard ignore comments to disable individual diagnostics.

* `invalid_literal_schema_input`: reports missing required keys in direct map
  literals passed to `parse`, `tryParse`, `parseAsync`, `tryParseAsync`,
  `validate`, `tryValidate`, `validateAsync`, `tryValidateAsync`, `watch`, or
  `watchAsync`. Optional/partial fields and explicit defaults may be omitted.
  Dynamic maps, spreads and unknown shapes are skipped. `mapOutput` and `pipe`
  aliases retain input-key checks. This checks key presence, not literal value
  types or runtime constraints. **Fill missing schema keys** inserts editable
  placeholders for required fields (including nested objects), preserving
  existing entries and comments. Replace placeholders with actual input values;
  they do not guarantee validation succeeds.
* `out_of_sync_schema_dto`: warns when a marked DTO block differs from the
  current generator output, including nested fields, nullability and generated
  members. Formatting and comments are ignored. **Regenerate schema DTO** syncs
  the entire owned block. Unmarked DTOs and unknown schema shapes are skipped.
* `acanthis_unknown_key`: checks `pick`, `omit`, `optionals`, `checkFields`,
  `checkFieldsAsync`, `rule(AcanthisRule(...))`, and both named key arguments
  to `addFieldDependency` (including nested paths) against the shape at that
  chain position. After `passthrough()` (including typed passthrough) or
  `unknownKeys(AcanthisUnknownKeys.preserve)`, unknown-key diagnostics for
  `pick`/`omit`/`optionals`/`addFieldDependency` are suppressed through
  subsequent chains and supported final aliases.
* `acanthis_sync_parse_async_schema`: suggests `parseAsync` / `tryParseAsync` /
  `validateAsync` / `tryValidateAsync` / `watchAsync` when a schema contains
  async refinements, async transforms, `uncompromised()`, `checkFieldsAsync()`,
  `AcanthisRule.async`, or async child/passthrough/pipeline schemas. Its quick
  fix renames the method. The caller must handle the resulting Future (for
  example, await it in an async function).
* `acanthis_contradictory_constraints`: catches incompatible literal bounds in
  inline chains: `min`/`max`/`length`, `minProperties`/`maxProperties`/
  `lengthProperties`, `notEmpty`/`required`, numeric `gte`/`lte`/`gt`/`lt`,
  `between`, `exact`, `positive`/`negative`/`nonNegative`/`nonPositive`, and
  `isTrue`/`isFalse`. Unknown methods (including transforms) reset bounds.
  Aliases, constants, runtime values, and date bounds are not evaluated.

Inside a string in `pick`, `omit`, `optionals`, `checkFields`, `checkFieldsAsync`,
or the `dependent` / `dependendsOn` arguments to `addFieldDependency`, invoke
**Choose an upstream schema key**.
This uses the effective upstream shape and filters by the string already typed.
The assist inserts the first match and supplies linked-edit alternatives to IDEs
that display them. Native completion while typing is unavailable through the
pinned `analysis_server_plugin` API, which exposes no completion registration.

On a class, invoke **Generate Acanthis schema from class** to insert a top-level
`classNameSchema`. It supports own instance fields of core `String`, `int`,
`double`, `num`, `bool`, `DateTime`, nullable types, nested lists, and typed
maps (`record`). Import Acanthis first; prefixed imports are supported. Unsupported field types,
inheritance, mixins, missing factories, and existing schema names suppress the
assist. Static fields are skipped. The result validates a map; it does not
construct class instances or modify the class.

Place the cursor on a top-level schema declaration (including `final`), or select
the declaration, and invoke **Generate or sync typed schema DTO** from the IDE's
code actions/refactor menu. It is an assist, so a menu filtered to diagnostic
quick fixes will not show it. `userSchema` generates `UserDto` with a `Map<String, dynamic>`
representation and typed getters. Each DTO also includes a typed `create`
factory, static `<field>Key` constants, `copyWith`, and `toJson`. Required nullable
fields remain required factory arguments; optional fields may be omitted.
`copyWith` treats null as unchanged, so it cannot clear nullable fields.
`toJson` returns a shallow mutable map copy. Construction provides Dart type
checking; schema constraints such as lengths still require parsing. Existing
blocks need one sync to gain these members. The constructor snapshots the map with
`Map.unmodifiable`; DTOs do not implement Map. This protects top-level fields,
but does not freeze nested collections. Use `schema.mapOutput(UserDto.new)`
to infer DTO outputs from parsing and composition. Output
types come from the second argument of `Schema<Input, Output>`, including inherited
implementations. `optionals` makes generated getters nullable for absent keys. `partial()` and
`patch()` make every field optional, including fields added by later composition.
Literal `deep: true` also handles directly nested object schemas, matching the
runtime behavior; nullable wrappers and collections retain their child shapes.
Dynamic `deep` arguments suppress generation.

Nested `object()` fields generate nested extension types in the same marked
region. For example, `object({'address': object({'city': string()})})` on
`userSchema` generates `UserDto.address` returning `UserDtoAddress`, so
`user.address.city` is typed. Nullable object fields and optional object keys
return nullable DTOs. Child getters snapshot their maps when accessed; nested
collections remain shallow. Unknown nested shapes and objects inside lists keep
their resolved map types.

`extend({...})` and `merge({...})` infer literal additions at each chain position.
`extend` keeps existing definitions; `merge` replaces them. Both retain existing
optional keys. Nested objects, known earlier final schema aliases in the current
unit, subsequent `pick`/`omit`/`optionals`, key suggestions, and async diagnostics
use the resulting shape. Dynamic addition maps and spreads suppress whole-object
DTO generation. No imported schema initializers are followed.

The `// acanthis:begin variable` / `// acanthis:end variable` region is entirely
generator-owned and replaced on sync. Put manual code outside it. Existing
unmarked declarations with the same name are left alone. Invalid Dart field
names and names that conflict with Map members suppress the assist. The
constructor expects a map validated by the schema; unchecked maps can throw in
typed getters. Unqualified output type names must be in scope. Prefixed
`acanthis.object` calls are supported; DTO output types available only via a
prefix suppress the assist rather than generating invalid code.
Nested generated names are checked for collisions as well. Sync replaces all
generated child types together with their parent and removes obsolete children.

## Scope and conservative bailouts

This is static literal inspection, not arbitrary Dart program evaluation.
Schemas must use string-literal map keys and literal key lists. Unknown map
spreads, collection control flow, and unknown schema transformations stop shape
inference. Final/const aliases already visited in the same library analysis
request are supported; mutable, forward, and cross-library schema aliases are
not followed. No initializer is evaluated. Async refinements are detected in
inline fluent chains and nested object/list/nullable fields (and known final
child aliases), without entering callback bodies. This does not attempt to
infer arbitrary callback, lazy schema, union, or runtime-dependent async behavior.

## Checks

From this package directory:

```sh
dart pub get
dart analyze
dart test
```

Run the opt-in stress test with access to the local VM service (PowerShell):

```powershell
$env:RUN_MEMORY_BENCHMARK = '1'
dart --enable-vm-service=0 test test/memory_benchmark_test.dart --reporter expanded
```

The benchmark resolves 1,000 different synthetic compilation units, invokes the
same rule registration / SDK node-dispatch / reporter lifecycle as normal
analysis, and retains one rule instance across all ten batches. Each batch
disposes its analysis context. It requests GC via `getAllocationProfile(gc: true)`
and samples live heap plus external memory and process RSS after every batch.
The final half must remain within 24 MiB of its initial post-GC live memory and
128 MiB RSS; all late heap samples must remain within 32 MiB. The generous RSS
bound accommodates allocator high-water marks and JIT activity. Failures are
regression signals; a finite plateau test cannot mathematically prove zero leaks.

## Memory audit

* The plugin has no analysis state. Rule subclasses add no fields; producer
  subclasses add no fields. The SDK necessarily holds a reporter on its rule
  base and a request context on each newly constructed correction producer.
  Only producer constructors are registered, never producer instances.
* Before registering any node listeners, a library import scan checks for
  `package:acanthis`. This costs O(import count) once per library, not per node;
  the public API has no constant-time import-membership lookup. On a miss no
  plugin AST inspection runs. Other plugins and analyzer work remain unaffected.
* Diagnostics share the SDK's single traversal with only MethodInvocation
  and VariableDeclaration subscriptions. There are no recursive full-tree lint
  visitors. Assists walk only the requested unit, on demand.
* Visitors belong to one analysis request. Their maps contain only string symbol
  keys, integer offsets, booleans, and field descriptors containing strings,
  flags, and nested descriptor lists. No
  AST, Element, DartType, session, result, or context is stored in those maps.
* `extractFields` immediately converts resolved output types to strings and
  flags, recursively inferring child object descriptors. Chain stacks and type
  references live only during a call. Fluent-chain walking and nested async
  inspection are iterative; no persistent semantic caches exist.
* Change-builder callbacks capture primitive text and ranges, and are used
  within the current request. Extension types have no runtime wrapper allocation;
  their constructors snapshot maps, including when nested getters are accessed.

The native framework itself and analyzer context caches are outside this
package's ownership. The benchmark tests disposal across fresh contexts; it does
not assert that a server holding an ever-growing workspace has constant RSS.

Verified on Windows, Dart 3.13.3: 1,000 units passed. Post-GC live memory at 500 /
1,000 units was 112,295,840 / 115,395,376 bytes; RSS was 866,992,128 /
859,385,856 bytes. RSS includes the analyzer, SDK, test compiler, JIT and VM, not
just this plugin. These are observations from this run, not portable memory caps.

`example/` is a standalone consumer with the plugin enabled. Run `dart pub get`
and `dart analyze` there. Expect 16 intentional plugin diagnostics: six unknown keys,
two async-parse guards, four missing literal-input key warnings, four
contradictory constraints. Edit a generated DTO to try the drift warning and fix. Comments identify
each warning and explain where to invoke every assist. `dart run` executes only
the valid parsing examples, including typed nested getters and optional children.
