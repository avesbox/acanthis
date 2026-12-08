import 'package:acanthis/acanthis.dart';

// Restart the Dart Analysis Server after changing the plugin.
// This file intentionally produces 16 plugin diagnostics: 6 unknown keys,
// 2 synchronous parses of an async schema, 4 missing literal-input key warnings,
// and 4 contradictory constraints. Edit a generated DTO to trigger drift detection.
// main() only runs valid examples; the manual-check functions are not called.

// Select this declaration (or place the cursor on its name/final keyword) and
// invoke "Generate or sync typed schema DTO". Edit a field and invoke it again
// to check that the marked UserDto region below is synced.
final userSchema = object({'name': string(), 'age': integer()})
    .passthrough()
    .refineAsync(CallbackAsyncCheck((_, _) async {}));

void demonstrateAsyncWarnings() {
  userSchema.pick(['unknown']); // No warning: passthrough allows extra keys.
  userSchema.parse({}); // Quick fix: "Use asynchronous validation".
  userSchema.tryParse({}); // Quick fix changes this to tryParseAsync.
  userSchema.parseAsync(
    {},
  ); // Quick fix: "Fill missing schema keys" adds name/age placeholders.
}

// acanthis:begin userSchema
extension type UserDto._(Map<String, dynamic> _data) {
  UserDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String get name => _data["name"] as String;
  static const String ageKey = "age";
  int get age => _data["age"] as int;
  factory UserDto.create({required String name, required int age}) =>
      UserDto({"name": name, "age": age});
  UserDto copyWith({String? name, int? age}) => UserDto({
    ..._data,
    if (name != null) "name": name,
    if (age != null) "age": age,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}
// acanthis:end userSchema

final typedUserSchema = userSchema.mapOutput(UserDto.new);

// Nested schemas can be earlier final aliases in this unit.
final addressSchema = object({'city': string(), 'zip': integer()})
    .extend({'country': string()});

// Run "Generate or sync typed schema DTO" here to regenerate ProfileDto and
// both child types together. Change ProfileDto.active to int to trigger a
// drift warning on profileSchema, then invoke "Regenerate schema DTO".
final profileSchema =
    object({
          'name': string(),
          'address': addressSchema,
          'contact': object({'email': string()}).nullable(),
        })
        .optionals(['contact'])
        .extend({'name': integer(), 'active': boolean()}) // name stays String.
        .merge({'active': string()}); // active becomes String.

// acanthis:begin profileSchema
extension type ProfileDto._(Map<String, dynamic> _data) {
  ProfileDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String get name => _data["name"] as String;
  static const String addressKey = "address";
  ProfileDtoAddress get address =>
      ProfileDtoAddress(_data["address"] as Map<String, dynamic>);
  static const String contactKey = "contact";
  ProfileDtoContact? get contact => _data["contact"] == null
      ? null
      : ProfileDtoContact(_data["contact"] as Map<String, dynamic>);
  static const String activeKey = "active";
  String get active => _data["active"] as String;
  factory ProfileDto.create({
    required String name,
    required ProfileDtoAddress address,
    ProfileDtoContact? contact,
    required String active,
  }) => ProfileDto({
    "name": name,
    "address": address,
    if (contact != null) "contact": contact,
    "active": active,
  });
  ProfileDto copyWith({
    String? name,
    ProfileDtoAddress? address,
    ProfileDtoContact? contact,
    String? active,
  }) => ProfileDto({
    ..._data,
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
    if (active != null) "active": active,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type ProfileDtoAddress._(Map<String, dynamic> _data) {
  ProfileDtoAddress(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String cityKey = "city";
  String get city => _data["city"] as String;
  static const String zipKey = "zip";
  int get zip => _data["zip"] as int;
  static const String countryKey = "country";
  String get country => _data["country"] as String;
  factory ProfileDtoAddress.create({
    required String city,
    required int zip,
    required String country,
  }) => ProfileDtoAddress({"city": city, "zip": zip, "country": country});
  ProfileDtoAddress copyWith({String? city, int? zip, String? country}) =>
      ProfileDtoAddress({
        ..._data,
        if (city != null) "city": city,
        if (zip != null) "zip": zip,
        if (country != null) "country": country,
      });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type ProfileDtoContact._(Map<String, dynamic> _data) {
  ProfileDtoContact(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory ProfileDtoContact.create({required String email}) =>
      ProfileDtoContact({"email": email});
  ProfileDtoContact copyWith({String? email}) =>
      ProfileDtoContact({..._data, if (email != null) "email": email});
  Map<String, dynamic> toJson() => Map.of(_data);
}

// acanthis:end profileSchema

final typedProfileSchema = profileSchema.mapOutput(ProfileDto.new);

void demonstrateMappedInputWarning() {
  // Mapped-output aliases still validate the original input shape: missing address.
  // "Fill missing schema keys" inserts address with city, zip, and country.
  typedProfileSchema.parse({'name': 'John', 'active': 'yes'});
}

// This declaration also supports DTO generation: the resulting DTO has only
// a nullable name getter. address was removed; contact/active were not picked.
final summarySchema = profileSchema
    .pick(['name', 'address'])
    .omit(['address'])
    .optionals(['name']);

// Each derived declaration supports "Generate or sync typed schema DTO".
// omit removes active; optionals makes only name optional; address stays required.
final createProfileSchema = profileSchema.omit(['active']).optionals(['name']);

// partial makes top-level fields optional, but address.city remains required.
final patchProfileSchema = createProfileSchema.partial();

// deep: true also makes the directly nested address fields optional.
// The nullable contact wrapper keeps its child email required.
final deepPatchProfileSchema = createProfileSchema.partial(deep: true);

// patch is an alias for partial. Later additions also remain optional.
final extendedPatchSchema = createProfileSchema.patch().extend({
  'revision': integer(),
});

// Remove the email getter below to trigger out_of_sync_schema_dto on staleSchema.
// Invoke "Regenerate schema DTO" there to restore the generator-owned block.
final staleSchema = object({'name': string(), 'email': string().email()});

// acanthis:begin staleSchema
extension type StaleDto._(Map<String, dynamic> _data) {
  StaleDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String get name => _data["name"] as String;
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory StaleDto.create({required String name, required String email}) =>
      StaleDto({"name": name, "email": email});
  StaleDto copyWith({String? name, String? email}) => StaleDto({
    ..._data,
    if (name != null) "name": name,
    if (email != null) "email": email,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}
// acanthis:end staleSchema

void demonstrateKeyWarnings() {
  profileSchema.pick(['missing']); // Unknown key.
  profileSchema.omit(['missing']); // Unknown key.
  profileSchema.optionals(['missing']); // Unknown key.
  profileSchema.addFieldDependency(
    dependent: 'missingDependent', // Unknown key.
    dependendsOn: 'missingDependency', // Unknown key.
    dependency: (a, b) => true,
  );
}

void demonstrateKeySuggestions() {
  // Put the cursor inside '' and invoke "Choose an upstream schema key".
  // The empty string deliberately produces the sixth unknown-key warning.
  // This is a code action, not completion while typing. Linked-edit choices
  // depend on IDE support. Type a prefix such as 'na' to filter the choices.
  profileSchema.pick(['']);
  // Try the same action on these existing keys and dependency arguments.
  profileSchema.omit(['name']);
  profileSchema.optionals(['contact']);
  profileSchema.addFieldDependency(
    dependent: 'name',
    dependendsOn: 'address',
    dependency: (a, b) => true,
  );
  // Only name remains in the upstream shape at this point.
  summarySchema.pick(['name']);
}

void demonstrateContradictoryConstraints() {
  string().min(10).max(2); // Minimum length exceeds maximum.
  list(integer()).max(1).min(3); // Order does not affect detection.
  integer().gte(5).lt(5); // An exclusive upper bound makes this impossible.
  string().length(3).max(2); // Exact length conflicts with maximum.

  string().min(2).max(10); // Valid.
  integer().gte(5).lte(5); // Valid: equality is allowed at both ends.
}

// Put the cursor on Customer and invoke "Generate Acanthis schema from class".
// Expect customerSchema with string, nullable list of integer, boolean and date
// factories. Static fields are skipped. The action leaves this class intact.
class Customer {
  final String name;
  final List<int>? scores;
  final bool active;
  final DateTime created;
  static const version = 1;

  Customer(this.name, this.scores, this.active, this.created);
}

// Conservative bailout: spreads keep this schema's fields unknown, so the DTO
// assist is unavailable. Nested unknown objects and objects in lists keep maps.
final extraFields = {'label': string()};
final unknownShapeSchema = object({...extraFields});

void demonstrateDtoConstruction() {
  // Typed named arguments provide autocomplete; schema constraints still need parsing.
  final user = UserDto.create(name: 'Ada', age: 30);
  final updated = user.copyWith(age: 31);
  assert(user.age == 30 && updated.age == 31);

  // Constants work with payloads, error maps, or form bindings.
  final json = updated.toJson();
  assert(json[UserDto.nameKey] == 'Ada');
  json[UserDto.ageKey] = 99; // toJson returns a shallow mutable copy.
  assert(updated.age == 31);

  final profile = ProfileDto.create(
    name: 'Ada',
    address: ProfileDtoAddress.create(
      city: 'Rome',
      zip: 12345,
      country: 'Italy',
    ),
    contact: ProfileDtoContact.create(email: 'ada@example.com'),
    active: 'yes',
  );
  final moved = profile.copyWith(
    address: profile.address.copyWith(city: 'Milan'),
  );
  assert(moved.address.city == 'Milan' && profile.address.city == 'Rome');
  // null means unchanged; copyWith cannot clear a nullable field.
  assert(profile.copyWith(contact: null).contact?.email == 'ada@example.com');

  final summary = SummaryDto.create(); // Optional name can be absent.
  assert(summary.name == null);
  final create = CreateProfileDto.create(
    address: CreateProfileDtoAddress(profile.address.toJson()),
  );
  assert(create.name == null && create.contact == null);
  final patch = PatchProfileDto.create();
  assert(patch.address == null);
  final deepPatch = DeepPatchProfileDto.create(
    address: DeepPatchProfileDtoAddress.create(city: 'Turin'),
  );
  assert(deepPatch.address?.zip == null);
  final extended = ExtendedPatchDto.create(revision: 2);
  assert(extended.address == null && extended.revision == 2);

  // Parsed derived outputs can use the same DTO constructors.
  final parsed = deepPatchProfileSchema
      .mapOutput(DeepPatchProfileDto.new)
      .parse({
        'address': {'city': 'Turin'},
      });
  assert(parsed.address?.city == 'Turin' && parsed.address?.zip == null);
}

void main() async {
  demonstrateDtoConstruction();
  final user = await typedUserSchema.parseAsync({'name': 'John', 'age': 30});
  final profile = typedProfileSchema.parse({
    'name': 'John',
    'address': {'city': 'Rome', 'zip': 12345, 'country': 'Italy'},
    'contact': {'email': 'john@example.com'},
    'active': 'yes',
  });
  final withoutContact = typedProfileSchema.parse({
    'name': 'Jane',
    'address': {'city': 'Milan', 'zip': 20100, 'country': 'Italy'},
    'active': 'yes',
  });
  print(user.name);
  print('${profile.name}: ${profile.address.city}, ${profile.address.country}');
  print(profile.contact?.email);
  print(withoutContact.contact); // null: optional nested getter.
}

// acanthis:begin summarySchema
extension type SummaryDto._(Map<String, dynamic> _data) {
  SummaryDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String? get name => _data["name"] as String?;
  factory SummaryDto.create({String? name}) =>
      SummaryDto({if (name != null) "name": name});
  SummaryDto copyWith({String? name}) =>
      SummaryDto({..._data, if (name != null) "name": name});
  Map<String, dynamic> toJson() => Map.of(_data);
}
// acanthis:end summarySchema

// acanthis:begin createProfileSchema
extension type CreateProfileDto._(Map<String, dynamic> _data) {
  CreateProfileDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String? get name => _data["name"] as String?;
  static const String addressKey = "address";
  CreateProfileDtoAddress get address =>
      CreateProfileDtoAddress(_data["address"] as Map<String, dynamic>);
  static const String contactKey = "contact";
  CreateProfileDtoContact? get contact => _data["contact"] == null
      ? null
      : CreateProfileDtoContact(_data["contact"] as Map<String, dynamic>);
  factory CreateProfileDto.create({
    String? name,
    required CreateProfileDtoAddress address,
    CreateProfileDtoContact? contact,
  }) => CreateProfileDto({
    if (name != null) "name": name,
    "address": address,
    if (contact != null) "contact": contact,
  });
  CreateProfileDto copyWith({
    String? name,
    CreateProfileDtoAddress? address,
    CreateProfileDtoContact? contact,
  }) => CreateProfileDto({
    ..._data,
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type CreateProfileDtoAddress._(Map<String, dynamic> _data) {
  CreateProfileDtoAddress(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String cityKey = "city";
  String get city => _data["city"] as String;
  static const String zipKey = "zip";
  int get zip => _data["zip"] as int;
  static const String countryKey = "country";
  String get country => _data["country"] as String;
  factory CreateProfileDtoAddress.create({
    required String city,
    required int zip,
    required String country,
  }) => CreateProfileDtoAddress({"city": city, "zip": zip, "country": country});
  CreateProfileDtoAddress copyWith({String? city, int? zip, String? country}) =>
      CreateProfileDtoAddress({
        ..._data,
        if (city != null) "city": city,
        if (zip != null) "zip": zip,
        if (country != null) "country": country,
      });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type CreateProfileDtoContact._(Map<String, dynamic> _data) {
  CreateProfileDtoContact(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory CreateProfileDtoContact.create({required String email}) =>
      CreateProfileDtoContact({"email": email});
  CreateProfileDtoContact copyWith({String? email}) =>
      CreateProfileDtoContact({..._data, if (email != null) "email": email});
  Map<String, dynamic> toJson() => Map.of(_data);
}

// acanthis:end createProfileSchema

// acanthis:begin patchProfileSchema
extension type PatchProfileDto._(Map<String, dynamic> _data) {
  PatchProfileDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String? get name => _data["name"] as String?;
  static const String addressKey = "address";
  PatchProfileDtoAddress? get address => _data["address"] == null
      ? null
      : PatchProfileDtoAddress(_data["address"] as Map<String, dynamic>);
  static const String contactKey = "contact";
  PatchProfileDtoContact? get contact => _data["contact"] == null
      ? null
      : PatchProfileDtoContact(_data["contact"] as Map<String, dynamic>);
  factory PatchProfileDto.create({
    String? name,
    PatchProfileDtoAddress? address,
    PatchProfileDtoContact? contact,
  }) => PatchProfileDto({
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
  });
  PatchProfileDto copyWith({
    String? name,
    PatchProfileDtoAddress? address,
    PatchProfileDtoContact? contact,
  }) => PatchProfileDto({
    ..._data,
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type PatchProfileDtoAddress._(Map<String, dynamic> _data) {
  PatchProfileDtoAddress(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String cityKey = "city";
  String get city => _data["city"] as String;
  static const String zipKey = "zip";
  int get zip => _data["zip"] as int;
  static const String countryKey = "country";
  String get country => _data["country"] as String;
  factory PatchProfileDtoAddress.create({
    required String city,
    required int zip,
    required String country,
  }) => PatchProfileDtoAddress({"city": city, "zip": zip, "country": country});
  PatchProfileDtoAddress copyWith({String? city, int? zip, String? country}) =>
      PatchProfileDtoAddress({
        ..._data,
        if (city != null) "city": city,
        if (zip != null) "zip": zip,
        if (country != null) "country": country,
      });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type PatchProfileDtoContact._(Map<String, dynamic> _data) {
  PatchProfileDtoContact(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory PatchProfileDtoContact.create({required String email}) =>
      PatchProfileDtoContact({"email": email});
  PatchProfileDtoContact copyWith({String? email}) =>
      PatchProfileDtoContact({..._data, if (email != null) "email": email});
  Map<String, dynamic> toJson() => Map.of(_data);
}

// acanthis:end patchProfileSchema

// acanthis:begin deepPatchProfileSchema
extension type DeepPatchProfileDto._(Map<String, dynamic> _data) {
  DeepPatchProfileDto(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String? get name => _data["name"] as String?;
  static const String addressKey = "address";
  DeepPatchProfileDtoAddress? get address => _data["address"] == null
      ? null
      : DeepPatchProfileDtoAddress(_data["address"] as Map<String, dynamic>);
  static const String contactKey = "contact";
  DeepPatchProfileDtoContact? get contact => _data["contact"] == null
      ? null
      : DeepPatchProfileDtoContact(_data["contact"] as Map<String, dynamic>);
  factory DeepPatchProfileDto.create({
    String? name,
    DeepPatchProfileDtoAddress? address,
    DeepPatchProfileDtoContact? contact,
  }) => DeepPatchProfileDto({
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
  });
  DeepPatchProfileDto copyWith({
    String? name,
    DeepPatchProfileDtoAddress? address,
    DeepPatchProfileDtoContact? contact,
  }) => DeepPatchProfileDto({
    ..._data,
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type DeepPatchProfileDtoAddress._(Map<String, dynamic> _data) {
  DeepPatchProfileDtoAddress(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String cityKey = "city";
  String? get city => _data["city"] as String?;
  static const String zipKey = "zip";
  int? get zip => _data["zip"] as int?;
  static const String countryKey = "country";
  String? get country => _data["country"] as String?;
  factory DeepPatchProfileDtoAddress.create({
    String? city,
    int? zip,
    String? country,
  }) => DeepPatchProfileDtoAddress({
    if (city != null) "city": city,
    if (zip != null) "zip": zip,
    if (country != null) "country": country,
  });
  DeepPatchProfileDtoAddress copyWith({
    String? city,
    int? zip,
    String? country,
  }) => DeepPatchProfileDtoAddress({
    ..._data,
    if (city != null) "city": city,
    if (zip != null) "zip": zip,
    if (country != null) "country": country,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type DeepPatchProfileDtoContact._(Map<String, dynamic> _data) {
  DeepPatchProfileDtoContact(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory DeepPatchProfileDtoContact.create({required String email}) =>
      DeepPatchProfileDtoContact({"email": email});
  DeepPatchProfileDtoContact copyWith({String? email}) =>
      DeepPatchProfileDtoContact({..._data, if (email != null) "email": email});
  Map<String, dynamic> toJson() => Map.of(_data);
}

// acanthis:end deepPatchProfileSchema

// acanthis:begin extendedPatchSchema
extension type ExtendedPatchDto._(Map<String, dynamic> _data) {
  ExtendedPatchDto(Map<String, dynamic> data) : this._(Map.unmodifiable(data));
  static const String nameKey = "name";
  String? get name => _data["name"] as String?;
  static const String addressKey = "address";
  ExtendedPatchDtoAddress? get address => _data["address"] == null
      ? null
      : ExtendedPatchDtoAddress(_data["address"] as Map<String, dynamic>);
  static const String contactKey = "contact";
  ExtendedPatchDtoContact? get contact => _data["contact"] == null
      ? null
      : ExtendedPatchDtoContact(_data["contact"] as Map<String, dynamic>);
  static const String revisionKey = "revision";
  int? get revision => _data["revision"] as int?;
  factory ExtendedPatchDto.create({
    String? name,
    ExtendedPatchDtoAddress? address,
    ExtendedPatchDtoContact? contact,
    int? revision,
  }) => ExtendedPatchDto({
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
    if (revision != null) "revision": revision,
  });
  ExtendedPatchDto copyWith({
    String? name,
    ExtendedPatchDtoAddress? address,
    ExtendedPatchDtoContact? contact,
    int? revision,
  }) => ExtendedPatchDto({
    ..._data,
    if (name != null) "name": name,
    if (address != null) "address": address,
    if (contact != null) "contact": contact,
    if (revision != null) "revision": revision,
  });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type ExtendedPatchDtoAddress._(Map<String, dynamic> _data) {
  ExtendedPatchDtoAddress(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String cityKey = "city";
  String get city => _data["city"] as String;
  static const String zipKey = "zip";
  int get zip => _data["zip"] as int;
  static const String countryKey = "country";
  String get country => _data["country"] as String;
  factory ExtendedPatchDtoAddress.create({
    required String city,
    required int zip,
    required String country,
  }) => ExtendedPatchDtoAddress({"city": city, "zip": zip, "country": country});
  ExtendedPatchDtoAddress copyWith({String? city, int? zip, String? country}) =>
      ExtendedPatchDtoAddress({
        ..._data,
        if (city != null) "city": city,
        if (zip != null) "zip": zip,
        if (country != null) "country": country,
      });
  Map<String, dynamic> toJson() => Map.of(_data);
}

extension type ExtendedPatchDtoContact._(Map<String, dynamic> _data) {
  ExtendedPatchDtoContact(Map<String, dynamic> data)
    : this._(Map.unmodifiable(data));
  static const String emailKey = "email";
  String get email => _data["email"] as String;
  factory ExtendedPatchDtoContact.create({required String email}) =>
      ExtendedPatchDtoContact({"email": email});
  ExtendedPatchDtoContact copyWith({String? email}) =>
      ExtendedPatchDtoContact({..._data, if (email != null) "email": email});
  Map<String, dynamic> toJson() => Map.of(_data);
}

// acanthis:end extendedPatchSchema
