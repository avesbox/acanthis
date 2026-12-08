import 'package:acanthis/acanthis.dart';

void main() {
  final accountSchema = object({
    'name': string().trim().min(2),
    'email': string().email(),
    'age': integer().gte(18),
    'tags': string().notEmpty().list().withDefault(const []),
  });

  final valid = accountSchema.tryParse({
    'name': ' Ada ',
    'email': 'ada@example.com',
    'age': 28,
  });

  if (valid.isValid) {
    print('Parsed account: ${valid.value}');
  }

  final invalid = accountSchema.tryParse({
    'name': 'A',
    'email': 'not-an-email',
    'age': 15,
  });

  if (!invalid.isValid) {
    print('Validation errors: ${invalid.issues.formatFields()}');
  }
}
