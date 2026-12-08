import 'dart:convert';

import 'package:acanthis/acanthis.dart';

import 'billing.dart';
import 'contracts.dart';
import 'shipping.dart';

const orderKey = SchemaKey<Map<String, Object?>, ObjectSchema>(
  'commerce.order.v1',
);

void main() {
  final baseRegistry = (SchemaRegistryBuilder()..add(addressKey, addressSchema))
      .build();

  final ObjectSchema address = baseRegistry.get(addressKey);
  final billing = billingSchema(baseRegistry);
  final shipping = shippingSchema(baseRegistry);

  if (!identical(address, addressSchema) ||
      !identical(billing.fields['billing'], address) ||
      !identical(shipping.fields['shipping'], address)) {
    throw StateError('Registry lookup must preserve schema identity');
  }

  billing.parse({
    'billing': {'city': 'Rome'},
  });
  shipping.parse({
    'shipping': {'city': 'Milan'},
  });

  // Compose into a shared order contract and export named OpenAPI components.
  final order = object({'billing': address, 'shipping': address});
  final fullRegistry =
      (SchemaRegistryBuilder()
            ..addAll(baseRegistry)
            ..add(orderKey, order))
          .build();

  final components = fullRegistry.exportOpenApiComponents(
    mode: AcanthisSchemaMode.input,
    roots: [orderKey],
  );
  print(jsonEncode(components));
  print('Cross-module registry reuse passed');
}
