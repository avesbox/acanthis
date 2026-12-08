import 'dart:convert';

import 'package:acanthis/acanthis.dart';

final class Account {
  const Account({required this.name, required this.email, this.nickname});

  factory Account.fromMap(Map<String, Object?> data) => Account(
    name: data['name'] as String,
    email: data['email'] as String,
    nickname: data['nickname'] as String?,
  );

  final String name;
  final String email;
  final String? nickname;

  Map<String, Object?> toJson() => {
    'name': name,
    'email': email,
    'nickname': nickname,
  };
}

typedef ApiResponse = ({int status, Map<String, Object?> body});

final accountInput = object({
  'name': string().trim().min(2),
  'email': string().email(),
  'nickname': string().nullable(),
}).optionals(['nickname']).unknownKeys(AcanthisUnknownKeys.reject);

final accountPatch = accountInput.patch();

Map<String, Object?>? _decodeJsonObject(String body) {
  try {
    final decoded = jsonDecode(body);
    return decoded is Map<String, Object?> ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// Validates a full creation payload against [accountInput] (required fields).
ApiResponse createAccount(String body) {
  final decoded = _decodeJsonObject(body);
  if (decoded == null) {
    return (status: 400, body: {'error': 'Expected a valid JSON object'});
  }

  return switch (accountInput.tryParse(decoded)) {
    AcanthisValid(:final value) => (
      status: 201,
      body: Account.fromMap(value).toJson(),
    ),
    AcanthisInvalid(:final issues) => (status: 422, body: issues.toTransport()),
  };
}

/// Validates a partial update against [accountPatch], merges supplied fields
/// onto [existing], and re-validates the complete account with [accountInput].
ApiResponse patchAccount(String body, Account existing) {
  final decoded = _decodeJsonObject(body);
  if (decoded == null) {
    return (status: 400, body: {'error': 'Expected a valid JSON object'});
  }

  final patchResult = accountPatch.tryParse(decoded);
  if (patchResult case AcanthisInvalid(:final issues)) {
    return (status: 422, body: issues.toTransport());
  }

  final merged = {...existing.toJson(), ...patchResult.value};
  return switch (accountInput.tryParse(merged)) {
    AcanthisValid(:final value) => (
      status: 200,
      body: Account.fromMap(value).toJson(),
    ),
    AcanthisInvalid(:final issues) => (status: 422, body: issues.toTransport()),
  };
}

void main() {
  // POST /accounts — valid full payload (optional nickname omitted or supplied).
  print(
    'POST valid: '
    '${createAccount('{"name":" Ada ","email":"ada@example.com","nickname":"Countess"}')}',
  );

  // POST /accounts — invalid field values return 422 with transport issues.
  print(
    'POST invalid: '
    '${createAccount('{"name":"A","email":"invalid"}')}',
  );

  // POST /accounts — malformed JSON or non-object payload returns 400.
  print('POST malformed JSON: ${createAccount('[')}');
  print('POST non-object JSON: ${createAccount('[]')}');

  // PATCH /accounts/1 — partial payloads validated with accountPatch.
  const existing = Account(
    name: 'Ada',
    email: 'ada@example.com',
    nickname: 'Countess',
  );
  print(
    'PATCH clear nickname: '
    '${patchAccount('{"nickname":null}', existing)}',
  );
  print(
    'PATCH empty body (no-op): '
    '${patchAccount('{}', existing)}',
  );
}
