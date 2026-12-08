import 'dart:convert';

import 'package:acanthis/acanthis.dart';

void main() {
  // 1. Export audited JSON Schema 2020-12 and round-trip via import.
  final scoreSchema = number().gte(0).lte(10).withDefault(3);
  final jsonSchema = scoreSchema.toJsonSchema(mode: AcanthisSchemaMode.input);
  final roundTripped = fromJsonSchema(jsonSchema);
  print('Exported JSON Schema: ${jsonEncode(jsonSchema)}');
  print('5 valid: ${roundTripped.validate(5)}');
  print('11 error: ${roundTripped.tryParse(11).issues.single.message}');

  // 2. Import an external OpenAPI 3.1 Schema Object and inspect pointers.
  final openApiContract = fromOpenApiSchema({
    'type': 'object',
    'properties': {
      'name': {'type': 'string', 'minLength': 1},
      'scores': {
        'type': 'array',
        'items': {'type': 'number', 'minimum': 0},
      },
    },
    'required': ['name', 'scores'],
    'additionalProperties': false,
  });

  final invalid = openApiContract.tryParse({
    'name': '',
    'scores': [1, -2],
  });
  for (final issue in invalid.issues) {
    print('${issue.jsonPointer}: ${issue.message}');
  }
}
