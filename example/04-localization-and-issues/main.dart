import 'package:acanthis/acanthis.dart';

void main() {
  final schema = object({
    'name': string().min(3),
    'startsAt': date().min(DateTime.utc(2030)),
    'contacts': object({'email': string().email()}).list(),
  });

  final result = schema.tryParse({
    'name': 'A',
    'startsAt': DateTime.utc(2029),
    'contacts': [
      {'email': 'invalid'},
    ],
  });

  print('English fields: ${result.issues.formatFields()}');
  print('Transport protocol: ${result.issues.toTransport()}');

  final swissItalian = AcanthisLocaleConfig.forLocale(
    'it-CH',
    overrides: {
      'it': AcanthisMessageCatalog({
        'minLength': (p) => 'Almeno ${p['value']} caratteri',
      }),
      'it-CH': AcanthisMessageCatalog({
        'required': (_) => 'Campo obbligatorio',
      }),
    },
  );

  AcanthisI18n.runWith(swissItalian, () {
    final tree = result.issues.formatTree();
    print('Scoped it-CH fields: ${result.issues.formatFields()}');
    print(
      'Nested contact message: '
      '${tree.children['contacts']!.children[0]!.children['email']!.messages}',
    );
  });
}
