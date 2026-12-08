Future<String> defaultPasswordRangeLookup(String prefix) {
  throw UnsupportedError(
    'Default password range lookup requires dart:io. '
    'Provide a custom PasswordRangeLookup callback on web and Wasm platforms.',
  );
}
