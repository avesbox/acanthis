import 'package:acanthis/acanthis.dart';

extension type const Email._(String value) {}

extension type const UserId._(String value) {}

final class User {
  const User({required this.id, required this.email, required this.age});

  final UserId id;
  final Email email;
  final int age;
}

final userIdSchema = string().notEmpty().brand(
  UserId._,
  name: 'UserId',
  includeBrandExtension: true,
);

final emailSchema = string().trim().email().brand(
  Email._,
  name: 'Email',
  includeBrandExtension: true,
);

Future<void> main() async {
  // 1. Nominal branded extension types with representation-preserving export.
  final UserId id = userIdSchema.parse('usr_42');
  final Email email = emailSchema.parse(' ada@example.com ');
  final List<Email> emails = emailSchema.list().parse([
    'ada@example.com',
    'grace@example.com',
  ]);
  final exported = userIdSchema.toJsonSchema(mode: AcanthisSchemaMode.input);
  if (exported['x-acanthis-brand'] != 'UserId') {
    throw StateError('Expected x-acanthis-brand metadata');
  }

  // 2. Class mapping + instance validation with refs.
  final userInstance = instance<User>()
      .field('id', (u) => u.id, userIdSchema)
      .field('email', (u) => u.email, emailSchema)
      .field('age', (u) => u.age, integer().gte(18))
      .withRefs((refs) => refs.ref('minimumAge', (_) => 18))
      .refineWithRefs(
        (u, refs) => u.age >= refs.call<int>('minimumAge'),
        'User must be an adult',
        name: 'app.adult',
      );

  final userSchema = classSchema<Map<String, Object?>, User>()
      .input(
        object({'id': userIdSchema, 'email': emailSchema, 'age': integer()}),
      )
      .map(
        (data) => User(
          id: data['id'] as UserId,
          email: data['email'] as Email,
          age: data['age'] as int,
        ),
      )
      .validateWith(userInstance)
      .build();

  final user = await userSchema.parseAsync({
    'id': id.value,
    'email': email.value,
    'age': 21,
  });
  print(
    'Validated user: ${userInstance.toMap(user)} (${emails.length} emails)',
  );
  print('Branding AOT verification passed');
}
