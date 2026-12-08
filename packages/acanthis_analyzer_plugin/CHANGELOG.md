# Changelog

## 0.1.0

- feat: add native `analysis_server_plugin` entrypoint (`lib/main.dart`) for Dart 3.13+.
- feat: add five static schema diagnostics under `acanthis_schemas`:
  - `invalid_literal_schema_input` with **Fill missing schema keys** quick fix.
  - `out_of_sync_schema_dto` with **Regenerate schema DTO** quick fix.
  - `acanthis_unknown_key` across `pick`, `omit`, `optionals`, `checkFields`, `checkFieldsAsync`, `rule`, and `addFieldDependency`.
  - `acanthis_sync_parse_async_schema` with **Use asynchronous validation** quick fix.
  - `acanthis_contradictory_constraints` for incompatible literal bounds.
- feat: add **Generate or sync typed schema DTO** assist generating extension-type DTOs with nested object DTOs, `create`, `copyWith`, `toJson`, and `<field>Key` constants.
- feat: add **Generate Acanthis schema from class** and **Choose an upstream schema key** assists.
- perf: keep plugin visitors stateless with no retained AST/Element/DartType caches and O(imports) library gating.
