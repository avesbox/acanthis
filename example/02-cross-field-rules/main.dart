import 'package:acanthis/acanthis.dart';

Future<void> main() async {
  final signupSchema =
      object({'country': string().min(2), 'confirmCountry': string().min(2)})
          .checkFields(
            ['country', 'confirmCountry'],
            at: 'confirmCountry',
            name: 'app.countryMismatch',
            check: (fields) => fields['country'] == fields['confirmCountry'],
          )
          .rule(
            AcanthisRule<Set<String>>.async(
              id: 'app.countryUnavailable',
              inputs: ['country'],
              outputs: ['country'],
              check: (fields, supportedCountries) async {
                return supportedCountries.contains(fields['country'])
                    ? const []
                    : [
                        AcanthisIssue(
                          path: ['country'],
                          code: 'app.countryUnavailable',
                        ),
                      ];
              },
            ),
          );

  final scope = AcanthisValidationScope(context: const {'IT', 'FR'});
  final result = await scope.run(
    () => signupSchema.tryParseAsync({'country': 'ES', 'confirmCountry': 'FR'}),
  );

  final catalog = AcanthisMessageCatalogs.english.extend({
    'app.countryMismatch': (_) => 'Country confirmation must match',
    'app.countryUnavailable': (_) => 'Country is not currently supported',
  });
  print(result.issues.formatFields(catalog: catalog));
}
