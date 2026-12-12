import 'dart:async';

/// Formats constraint parameters, or returns null to try the fallback catalog.
/// Formatters should be pure; submitted input is not included in parameters.
typedef AcanthisMessageBuilder = String? Function(
  Map<String, Object?> parameters,
);

/// Immutable code-to-message map, supplied at the presentation boundary.
///
/// Use [extend] to override or add messages, or construct a complete replacement.
/// No catalog lookup or formatting is performed while collecting issues.
final class AcanthisMessageCatalog {
  AcanthisMessageCatalog(
    Map<String, AcanthisMessageBuilder> messages, {
    this._fallback,
  }) : _messages = Map.unmodifiable(messages);

  final Map<String, AcanthisMessageBuilder> _messages;
  final AcanthisMessageCatalog? _fallback;

  /// Bundled defaults for the V2 diagnostic codes.
  static final english = AcanthisMessageCatalog({
    'custom': (_) => 'Invalid value',
    'refineWithRefs': (_) => 'Invalid value',
    'refineWithCause': (_) => 'Invalid value',
    'isTrue': (_) => 'Value must be true',
    'isFalse': (_) => 'Value must be false',
    'literal': (p) => p.containsKey('expected')
        ? 'Value must equal ${p['expected']}'
        : 'Value does not match literal',
    'jsonSchema.false': (_) => 'Value is not allowed by this contract',
    'jsonSchema.not': (_) => 'Value matches an excluded contract',
    'minItems': (p) => p['minItems'] is int
        ? 'The list must have at least ${p['minItems']} elements'
        : null,
    'maxItems': (p) => p['maxItems'] is int
        ? 'The list must have at most ${p['maxItems']} elements'
        : null,
    'uniqueItems': (_) => 'The list must have unique items',
    'length': (p) => p['length'] is int
        ? 'The list must have exactly ${p['length']} elements'
        : null,
    'containsItem': (p) =>
        p.containsKey('item') ? 'The list must contain ${p['item']}' : null,
    'anyOf': (p) => p['items'] is List
        ? 'The list must have at least one of the values in ${p['items']}'
        : null,
    'everyOf': (p) => p['items'] is List
        ? 'The list must contain only values from ${p['items']}'
        : null,
    'minProperties': (p) => p['constraintValue'] is int
        ? 'The object must have at least ${p['constraintValue']} properties'
        : null,
    'maxProperties': (p) => p['constraintValue'] is int
        ? 'The object must have at most ${p['constraintValue']} properties'
        : null,
    'lengthProperties': (p) => p['constraintValue'] is int
        ? 'The object must have exactly ${p['constraintValue']} properties'
        : null,
    'type': (_) => 'Invalid value type',
    'required': (_) => 'A value is required',
    'unknownKey': (_) => 'Unknown field',
    'duplicateKey': (_) => 'Multiple entries produce the same key',
    'dependency': (_) => 'Field dependency is not satisfied',
    'union': (_) => 'Value does not match any union entry',
    'invalidDiscriminator': (p) {
      final expected = p['expected'];
      return expected is List
          ? 'Invalid discriminator value; expected one of: ${expected.join(', ')}'
          : 'Invalid discriminator value';
    },
    'variantGuard': (_) => 'Variant guard did not match',
    'uriScheme': (p) {
      final schemes = p['schemes'];
      return schemes is List
          ? 'URI scheme must be one of: ${schemes.join(', ')}'
          : 'Invalid URI scheme';
    },
    'uriHost': (p) => p['host'] is String
        ? 'URI host must be ${p['host']}'
        : 'URI must have a non-empty host',
    'uriAbsolute': (_) => 'URI must be absolute',
    'uriRelative': (_) => 'URI must be relative',
    'duration': (_) => 'Invalid duration',
    'atLeastOneOf': (p) => p['fields'] is List
        ? 'At least one of ${(p['fields'] as List).join(', ')} is required'
        : 'At least one field is required',
    'mutuallyExclusive': (p) => p['fields'] is List
        ? 'Fields ${(p['fields'] as List).join(', ')} are mutually exclusive'
        : 'Fields are mutually exclusive',
    'exactlyOneOf': (p) => p['fields'] is List
        ? 'Exactly one of ${(p['fields'] as List).join(', ')} must be provided'
        : 'Exactly one field must be provided',
    'requiredTogether': (p) => p['fields'] is List
        ? 'Fields ${(p['fields'] as List).join(', ')} must all be provided together or omitted together'
        : 'Fields must be provided together',
    'requiredWith': (p) => p['field'] is String
        ? 'Field is required when ${p['field']} is provided'
        : 'Field is required with sibling field',
    'prohibitedWith': (p) => p['field'] is String
        ? 'Field is not allowed when ${p['field']} is provided'
        : 'Field is prohibited with sibling field',
    'tuple': (p) =>
        p['length'] is int && (p['variadic'] == null || p['variadic'] is bool)
        ? 'Value must have ${p['variadic'] == true ? 'at least ' : ''}${p['length']} elements'
        : null,
    'templateLiteral': (_) => 'Value does not match template literal',
    'transform': (_) => 'Could not transform the value',
    'minLength': (p) => _lengthMessage(p, 'at least'),
    'maxLength': (p) => _lengthMessage(p, 'at most'),
    'exactLength': (p) => _lengthMessage(p, 'exactly'),
    'lte': (p) => _numMessage(p, 'be less than or equal to'),
    'gte': (p) => _numMessage(p, 'be greater than or equal to'),
    'lt': (p) => _numMessage(p, 'be less than'),
    'gt': (p) => _numMessage(p, 'be greater than'),
    'between': (p) => p['min'] is num && p['max'] is num
        ? 'Value must be between ${p['min']} and ${p['max']}'
        : null,
    'positive': (_) => 'Value must be positive',
    'negative': (_) => 'Value must be negative',
    'nonpositive': (_) => 'Value must be nonpositive',
    'nonnegative': (_) => 'Value must be nonnegative',
    'integer': (_) => 'Value must be an integer',
    'double': (_) => 'Value must be a double',
    'multipleOf': (p) => _numMessage(p, 'be a multiple of'),
    'finite': (_) => 'Value must be finite',
    'infinite': (_) => 'Value must be infinite',
    'nan': (_) => 'Value must be NaN',
    'notNaN': (_) => 'Value must not be NaN',
    'email': (_) => 'Value must be a valid email address',
    'uri': (_) => 'Value must be a valid URI',
    'url': (_) => 'Value must be a valid URL',
    'uncompromised': (_) => 'Value must not be compromised',
    'notEmpty': (_) => 'Value must not be empty',
    'upperCase': (_) => 'Value must be uppercase',
    'lowerCase': (_) => 'Value must be lowercase',
    'mixedCase': (_) => 'Value must be mixed case',
    'dateTime': (_) => 'Value must be a valid date time',
    'isoDateTime': (_) => 'Value must be a valid ISO 8601 datetime',
    'isoDate': (_) => 'Value must be a valid ISO 8601 date',
    'isoTime': (_) => 'Value must be a valid ISO 8601 time',
    'date': (_) => 'Invalid date',
    'min': (p) => _dateBoundMessage(p, 'on or after'),
    'max': (p) => _dateBoundMessage(p, 'on or before'),
    'differsFrom': (p) => _dateDifferenceMessage(p, false, false),
    'differsFromNow': (p) => _dateDifferenceMessage(p, true, false),
    'passthrough': (_) => 'Invalid extra field value',
    'time': (_) => 'Value must be a valid time',
    'hexColor': (_) => 'Value must be a valid hex color',
    'cuid': (_) => 'Value must be a valid CUID',
    'cuid2': (_) => 'Value must be a valid CUID2',
    'ulid': (_) => 'Value must be a valid ULID',
    'uuid': (p) => _uuidMessage(p),
    'guid': (_) => 'Value must be a valid GUID',
    'nanoid': (_) => 'Value must be a valid Nano ID',
    'jwt': (_) => 'Value must be a valid JWT',
    'base64': (_) => 'Value must be valid Base64',
    'card': (_) => 'Value must be a valid card number',
    'iban': (_) => 'Value must be a valid IBAN',
    'pattern': (_) => 'Value must match the pattern',
    'letters': (p) => _characterMessage(p, 'letters'),
    'digits': (p) => _characterMessage(p, 'digits'),
    'alphanumeric': (p) => _characterMessage(p, 'alphanumeric characters'),
    'alphanumericWithSpaces': (p) =>
        _characterMessage(p, 'alphanumeric characters and spaces'),
    'specialCharacters': (p) => _characterMessage(p, 'special characters'),
    'allCharacters': (_) => 'Value contains unsupported characters',
    'contains': (p) => p.containsKey('value')
        ? _stringValueMessage(p, 'contain')
        : 'The list must contain a matching item',
    'startsWith': (p) => _stringValueMessage(p, 'start with'),
    'endsWith': (p) => _stringValueMessage(p, 'end with'),
    'exact': (p) => _valueMessage(p, 'be exactly'),
    'enumerated': (p) {
      final values = p['values'] ?? p['enumValues'];
      return values is List
          ? 'Value must be one of: ${values.join(', ')}'
          : null;
    },
  });

  /// Unknown codes, including missing fallback entries, render as their code.
  String format(String code, Map<String, Object?> parameters) =>
      resolve(code, parameters) ?? code;

  /// A missing translation can fall back to the schema's own message.
  String? resolve(String code, Map<String, Object?> parameters) =>
      _messages[code]?.call(parameters) ?? _fallback?.resolve(code, parameters);

  /// Snapshots additions and overrides without changing this catalog.
  AcanthisMessageCatalog extend(Map<String, AcanthisMessageBuilder> messages) =>
      AcanthisMessageCatalog({..._messages, ...messages}, fallback: _fallback);

  AcanthisMessageCatalog _orElse(AcanthisMessageCatalog catalog) =>
      AcanthisMessageCatalog(
        _messages,
        fallback: _fallback?._orElse(catalog) ?? catalog,
      );
}

final class AcanthisLocaleConfig {
  const AcanthisLocaleConfig({required this.locale, this.catalog});
  factory AcanthisLocaleConfig.forLocale(
    String locale, {
    Map<String, AcanthisMessageCatalog> overrides = const {},
  }) => AcanthisLocaleConfig(
    locale: locale,
    catalog: AcanthisMessageCatalogs.forLocale(locale, overrides: overrides),
  );
  final String locale;
  final AcanthisMessageCatalog? catalog;
}

abstract final class AcanthisI18n {
  static final _key = Object();
  static AcanthisLocaleConfig _defaults = const AcanthisLocaleConfig(
    locale: '',
  );
  static AcanthisLocaleConfig get defaults => _defaults;
  static AcanthisLocaleConfig get current =>
      Zone.current[_key] as AcanthisLocaleConfig? ?? _defaults;
  static AcanthisLocaleConfig configure(AcanthisLocaleConfig config) {
    final previous = _defaults;
    _defaults = config;
    return previous;
  }

  static R runWith<R>(AcanthisLocaleConfig config, R Function() action) =>
      runZoned(action, zoneValues: {_key: config});
}

/// English and Italian catalogs for the built-in diagnostic vocabulary.
abstract final class AcanthisMessageCatalogs {
  static final english = AcanthisMessageCatalog.english;
  static final italian = AcanthisMessageCatalog({
    'custom': (_) => 'Valore non valido',
    'refineWithRefs': (_) => 'Valore non valido',
    'refineWithCause': (_) => 'Valore non valido',
    'type': (_) => 'Tipo di valore non valido',
    'required': (_) => 'È richiesto un valore',
    'unknownKey': (_) => 'Campo sconosciuto',
    'duplicateKey': (_) => 'Più voci producono la stessa chiave',
    'dependency': (_) => 'La dipendenza tra i campi non è soddisfatta',
    'isTrue': (_) => 'Il valore deve essere vero',
    'isFalse': (_) => 'Il valore deve essere falso',
    'literal': (p) => p.containsKey('expected')
        ? 'Il valore deve essere uguale a ${p['expected']}'
        : 'Il valore non corrisponde al valore letterale',
    'jsonSchema.false': (_) => 'Il valore non è consentito da questo contratto',
    'jsonSchema.not': (_) => 'Il valore corrisponde a un contratto escluso',
    'notEmpty': (_) => 'Il valore non deve essere vuoto',
    'email': (_) => 'Il valore deve essere un indirizzo email valido',
    'union': (_) => 'Il valore non corrisponde ad alcuna alternativa',
    'invalidDiscriminator': (p) {
      final expected = p['expected'];
      return expected is List
          ? 'Valore discriminatore non valido; atteso uno di: ${expected.join(', ')}'
          : 'Valore discriminatore non valido';
    },
    'uriScheme': (p) {
      final schemes = p['schemes'];
      return schemes is List
          ? 'Lo schema URI deve essere uno di: ${schemes.join(', ')}'
          : 'Schema URI non valido';
    },
    'uriHost': (p) => p['host'] is String
        ? 'L’host URI deve essere ${p['host']}'
        : 'L’URI deve avere un host non vuoto',
    'uriAbsolute': (_) => 'L’URI deve essere assoluto',
    'uriRelative': (_) => 'L’URI deve essere relativo',
    'duration': (_) => 'Durata non valida',
    'atLeastOneOf': (p) => p['fields'] is List
        ? 'Almeno uno tra ${(p['fields'] as List).join(', ')} è obbligatorio'
        : 'Almeno un campo è obbligatorio',
    'mutuallyExclusive': (p) => p['fields'] is List
        ? 'I campi ${(p['fields'] as List).join(', ')} si escludono a vicenda'
        : 'I campi si escludono a vicenda',
    'exactlyOneOf': (p) => p['fields'] is List
        ? 'Deve essere fornito esattamente uno tra ${(p['fields'] as List).join(', ')}'
        : 'Deve essere fornito esattamente un campo',
    'requiredTogether': (p) => p['fields'] is List
        ? 'I campi ${(p['fields'] as List).join(', ')} devono essere forniti tutti insieme o omessi tutti'
        : 'I campi devono essere forniti insieme',
    'requiredWith': (p) => p['field'] is String
        ? 'Il campo è obbligatorio quando ${p['field']} è presente'
        : 'Il campo è obbligatorio con il campo associato',
    'prohibitedWith': (p) => p['field'] is String
        ? 'Il campo non è consentito quando ${p['field']} è presente'
        : 'Il campo non è consentito con il campo associato',
    'minLength': (p) => _italianLength(p, 'almeno'),
    'maxLength': (p) => _italianLength(p, 'al massimo'),
    'exactLength': (p) => _italianLength(p, 'esattamente'),
    'minProperties': (p) => p['constraintValue'] is int
        ? 'L’oggetto deve avere almeno ${p['constraintValue']} proprietà'
        : null,
    'maxProperties': (p) => p['constraintValue'] is int
        ? 'L’oggetto deve avere al massimo ${p['constraintValue']} proprietà'
        : null,
    'lengthProperties': (p) => p['constraintValue'] is int
        ? 'L’oggetto deve avere esattamente ${p['constraintValue']} proprietà'
        : null,
    'minItems': (p) => p['minItems'] is int
        ? 'La lista deve avere almeno ${p['minItems']} elementi'
        : null,
    'maxItems': (p) => p['maxItems'] is int
        ? 'La lista deve avere al massimo ${p['maxItems']} elementi'
        : null,
    'length': (p) => p['length'] is int
        ? 'La lista deve avere esattamente ${p['length']} elementi'
        : null,
    'uniqueItems': (_) => 'La lista deve avere elementi unici',
    'containsItem': (p) =>
        p.containsKey('item') ? 'La lista deve contenere ${p['item']}' : null,
    'anyOf': (p) => p['items'] is List
        ? 'La lista deve contenere almeno uno dei valori in ${p['items']}'
        : null,
    'everyOf': (p) => p['items'] is List
        ? 'La lista deve contenere solo valori da ${p['items']}'
        : null,
    'variantGuard': (_) => 'Il guardiano della variante non corrisponde',
    'tuple': (p) =>
        p['length'] is int && (p['variadic'] == null || p['variadic'] is bool)
        ? 'Il valore deve avere ${p['variadic'] == true ? 'almeno ' : ''}${p['length']} elementi'
        : null,
    'templateLiteral': (_) => 'Il valore non corrisponde al modello letterale',
    'transform': (_) => 'Impossibile trasformare il valore',
    'lte': (p) => _numMessage(p, 'essere minore o uguale a', italian: true),
    'gte': (p) => _numMessage(p, 'essere maggiore o uguale a', italian: true),
    'lt': (p) => _numMessage(p, 'essere minore di', italian: true),
    'gt': (p) => _numMessage(p, 'essere maggiore di', italian: true),
    'between': (p) => p['min'] is num && p['max'] is num
        ? 'Il valore deve essere tra ${p['min']} e ${p['max']}'
        : null,
    'positive': (_) => 'Il valore deve essere positivo',
    'negative': (_) => 'Il valore deve essere negativo',
    'nonpositive': (_) => 'Il valore deve essere non positivo',
    'nonnegative': (_) => 'Il valore deve essere non negativo',
    'integer': (_) => 'Il valore deve essere un intero',
    'double': (_) => 'Il valore deve essere un double',
    'multipleOf': (p) => _numMessage(p, 'essere un multiplo di', italian: true),
    'finite': (_) => 'Il valore deve essere finito',
    'infinite': (_) => 'Il valore deve essere infinito',
    'nan': (_) => 'Il valore deve essere NaN',
    'notNaN': (_) => 'Il valore non deve essere NaN',
    'uri': (_) => 'Il valore deve essere un URI valido',
    'url': (_) => 'Il valore deve essere un URL valido',
    'uncompromised': (_) => 'Il valore non deve essere compromesso',
    'upperCase': (_) => 'Il valore deve essere in maiuscolo',
    'lowerCase': (_) => 'Il valore deve essere in minuscolo',
    'mixedCase': (_) => 'Il valore deve essere in caso misto',
    'dateTime': (_) => 'Il valore deve essere un datetime valido',
    'isoDateTime': (_) =>
        'Il valore deve essere una data e ora ISO 8601 valida',
    'isoDate': (_) => 'Il valore deve essere una data ISO 8601 valida',
    'isoTime': (_) => 'Il valore deve essere un orario ISO 8601 valido',
    'date': (_) => 'Data non valida',
    'min': (p) => _dateBoundMessage(p, 'successiva o uguale a', italian: true),
    'max': (p) => _dateBoundMessage(p, 'precedente o uguale a', italian: true),
    'differsFrom': (p) => _dateDifferenceMessage(p, false, true),
    'differsFromNow': (p) => _dateDifferenceMessage(p, true, true),
    'passthrough': (_) => 'Valore del campo aggiuntivo non valido',
    'time': (_) => 'Il valore deve essere un tempo valido',
    'hexColor': (_) => 'Il valore deve essere un colore hex valido',
    'cuid': (_) => 'Il valore deve essere un CUID valido',
    'cuid2': (_) => 'Il valore deve essere un CUID2 valido',
    'ulid': (_) => 'Il valore deve essere un ULID valido',
    'uuid': (p) => _uuidMessage(p, italian: true),
    'guid': (_) => 'Il valore deve essere un GUID valido',
    'nanoid': (_) => 'Il valore deve essere un Nano ID valido',
    'jwt': (_) => 'Il valore deve essere un JWT valido',
    'base64': (_) => 'Il valore deve essere Base64 valido',
    'card': (_) => 'Il valore deve essere un numero di carta valido',
    'iban': (_) => 'Il valore deve essere un IBAN valido',
    'pattern': (_) => 'Il valore deve corrispondere al pattern',
    'letters': (p) => _characterMessage(p, 'lettere', italian: true),
    'digits': (p) => _characterMessage(p, 'cifre', italian: true),
    'alphanumeric': (p) =>
        _characterMessage(p, 'caratteri alfanumerici', italian: true),
    'alphanumericWithSpaces': (p) =>
        _characterMessage(p, 'caratteri alfanumerici e spazi', italian: true),
    'specialCharacters': (p) =>
        _characterMessage(p, 'caratteri speciali', italian: true),
    'allCharacters': (_) => 'Il valore contiene caratteri non supportati',
    'contains': (p) => p.containsKey('value')
        ? _stringValueMessage(p, 'contenere', italian: true)
        : 'La lista deve contenere almeno un elemento corrispondente',
    'startsWith': (p) => _stringValueMessage(p, 'iniziare con', italian: true),
    'endsWith': (p) => _stringValueMessage(p, 'finire con', italian: true),
    'exact': (p) => _valueMessage(p, 'essere esattamente', italian: true),
    'enumerated': (p) {
      final values = p['values'] ?? p['enumValues'];
      return values is List
          ? 'Il valore deve essere uno di: ${values.join(', ')}'
          : null;
    },
  });

  /// Snapshot normalized overrides, trying exact locale before base language.
  static AcanthisMessageCatalog forLocale(
    String locale, {
    Map<String, AcanthisMessageCatalog> overrides = const {},
  }) {
    String normalize(String value) =>
        value.trim().replaceAll('_', '-').toLowerCase();
    final tag = normalize(locale);
    final language = tag.split('-').first;
    var catalog = switch (language) {
      'en' => english,
      'it' => italian,
      _ => AcanthisMessageCatalog(const {}),
    };
    final normalized = {
      for (final entry in overrides.entries) normalize(entry.key): entry.value,
    };
    final base = tag == language ? null : normalized[language];
    if (base != null) catalog = base._orElse(catalog);
    return normalized[tag]?._orElse(catalog) ?? catalog;
  }
}

String? _dateBoundMessage(
  Map<String, Object?> parameters,
  String relation, {
  bool italian = false,
}) {
  final value = parameters['value'];
  if (value is! String || DateTime.tryParse(value) == null) return null;
  return italian
      ? 'La data deve essere $relation $value'
      : 'The date must be $relation $value';
}

String? _dateDifferenceMessage(
  Map<String, Object?> parameters,
  bool fromNow,
  bool italian,
) {
  final difference = parameters['difference'];
  final from = parameters['fromDate'];
  if (difference is! int ||
      (!fromNow && (from is! String || DateTime.tryParse(from) == null))) {
    return null;
  }
  final origin = fromNow ? (italian ? 'adesso' : 'now') : from;
  return italian
      ? 'La data deve differire da $origin di almeno $difference ${difference == 1 ? 'microsecondo' : 'microsecondi'}'
      : 'The date must differ from $origin by at least $difference ${difference == 1 ? 'microsecond' : 'microseconds'}';
}

String? _italianLength(Map<String, Object?> parameters, String relation) {
  final limit = parameters['value'];
  return limit is int
      ? 'Il valore deve contenere $relation $limit ${limit == 1 ? 'carattere' : 'caratteri'}'
      : null;
}

String? _lengthMessage(Map<String, Object?> parameters, String relation) {
  final limit = parameters['value'];
  if (limit is! int) return null;
  return 'Value must contain $relation $limit '
      '${limit == 1 ? 'character' : 'characters'}';
}

String? _characterMessage(
  Map<String, Object?> p,
  String characters, {
  bool italian = false,
}) {
  final strict = p['strict'];
  if (strict != null && strict is! bool) return null;
  return italian
      ? 'Il valore deve contenere ${strict == true ? 'solo ' : ''}$characters'
      : 'Value must contain ${strict == true ? 'only ' : ''}$characters';
}

String? _uuidMessage(Map<String, Object?> p, {bool italian = false}) {
  final version = p['version'];
  if (version == null) {
    return italian
        ? 'Il valore deve essere un UUID valido'
        : 'Value must be a valid UUID';
  }
  if (version is! String || version.isEmpty) return null;
  return italian
      ? 'Il valore deve essere un UUID $version valido'
      : 'Value must be a valid UUID $version';
}

String? _numMessage(
  Map<String, Object?> p,
  String relation, {
  bool italian = false,
}) => p['value'] is num
    ? '${italian ? 'Il valore deve' : 'Value must'} $relation ${p['value']}'
    : null;

String? _stringValueMessage(
  Map<String, Object?> p,
  String relation, {
  bool italian = false,
}) => p['value'] is String
    ? '${italian ? 'Il valore deve' : 'Value must'} $relation ${p['value']}'
    : null;

String? _valueMessage(
  Map<String, Object?> p,
  String relation, {
  bool italian = false,
}) => p.containsKey('value')
    ? '${italian ? 'Il valore deve' : 'Value must'} $relation ${p['value']}'
    : null;
