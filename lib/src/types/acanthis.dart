import 'package:acanthis/src/types/date.dart';
import 'package:acanthis/src/types/string.dart';
import 'package:acanthis/src/types/number.dart';

import '../schema_import.dart' as contracts;
import '../common/schema.dart';
import 'list.dart';
import 'object.dart';
import 'record.dart';
import 'lazy.dart';
import 'boolean.dart';
import 'bigint.dart';
import 'brand.dart';
import 'bytes.dart';
import 'duration.dart';
import 'enum.dart';
import 'literal.dart';
import 'nullable.dart';
import 'discriminated_union.dart';
import 'record_tuple.dart';
import 'set.dart';
import 'union.dart';
import 'tuple.dart';
import 'template.dart';
import 'uri.dart';
import 'instance.dart';
import 'class_schema.dart';

abstract class Acanthis {
  static InstanceType<T> instance<T>() => InstanceType<T>();
  static AcanthisBrand<U, B> brand<U, B>(
    Schema<Object?, U> inner,
    B Function(U value) wrap, {
    required String name,
    bool includeBrandExtension = false,
    B? defaultValue,
  }) => AcanthisBrand<U, B>(
    inner: inner,
    wrap: wrap,
    name: name,
    includeBrandExtension: includeBrandExtension,
    defaultValue: defaultValue,
  );
  static ClassSchemaBuilder<I, T> classSchema<I, T>() =>
      ClassSchemaBuilder<I, T>();
  static AcanthisUnion<T> union<T>(List<Object?> elements) =>
      AcanthisUnion<T>(elements);
  static AcanthisDiscriminatedUnion<T> discriminatedUnion<T>(
    String discriminator,
    Map<Object, Schema<Object?, T>> branches,
  ) => AcanthisDiscriminatedUnion<T>(discriminator, branches);
  static AcanthisDiscriminatedUnion<T> discriminatedUnionBy<T>(
    Object? Function(Object? input) extractor,
    Map<Object, Schema<Object?, T>> branches, {
    String? name,
  }) => AcanthisDiscriminatedUnion<T>.by(extractor, branches, name: name);
  static AcanthisTuple tuple(List<Schema<Object?, Object?>> elements) =>
      AcanthisTuple(elements);
  static AcanthisTuple2<A, B> tuple2<A, B>(
    Schema<Object?, A> first,
    Schema<Object?, B> second,
  ) => AcanthisTuple2<A, B>(first, second);
  static AcanthisTuple3<A, B, C> tuple3<A, B, C>(
    Schema<Object?, A> first,
    Schema<Object?, B> second,
    Schema<Object?, C> third,
  ) => AcanthisTuple3<A, B, C>(first, second, third);
  static AcanthisTuple4<A, B, C, D> tuple4<A, B, C, D>(
    Schema<Object?, A> first,
    Schema<Object?, B> second,
    Schema<Object?, C> third,
    Schema<Object?, D> fourth,
  ) => AcanthisTuple4<A, B, C, D>(first, second, third, fourth);
  static AcanthisTuple5<A, B, C, D, E> tuple5<A, B, C, D, E>(
    Schema<Object?, A> first,
    Schema<Object?, B> second,
    Schema<Object?, C> third,
    Schema<Object?, D> fourth,
    Schema<Object?, E> fifth,
  ) => AcanthisTuple5<A, B, C, D, E>(first, second, third, fourth, fifth);
  static AcanthisTemplate template(List<Object?> parts) =>
      AcanthisTemplate(parts);
  static contracts.AcanthisJsonContract importJsonSchema(Object? document) =>
      contracts.fromJsonSchema(document);
  static contracts.AcanthisJsonContract importOpenApiSchema(Object? document) =>
      contracts.fromOpenApiSchema(document);
  static LazyEntry<O> lazy<O>(
    Schema<Object?, O> Function(ObjectSchema parent) resolver,
  ) => LazyEntry(resolver);
  static AcanthisString string() => AcanthisString();
  static AcanthisNumber number() => AcanthisNumber();
  static AcanthisInt integer() => AcanthisInt();
  static AcanthisDouble doubleType() => AcanthisDouble();
  static AcanthisBoolean boolean() => AcanthisBoolean();
  static AcanthisStringBool stringBool({
    Iterable<String> truthy = AcanthisStringBool.defaultTruthy,
    Iterable<String> falsy = AcanthisStringBool.defaultFalsy,
    bool caseSensitive = false,
  }) => AcanthisStringBool(
    truthy: truthy,
    falsy: falsy,
    caseSensitive: caseSensitive,
  );
  static AcanthisEnum<T> enumeration<T extends Enum>(
    List<T> values, {
    String Function(T value)? nameTransformer,
    bool byIndex = false,
  }) => AcanthisEnum<T>(
    values,
    nameTransformer: nameTransformer,
    byIndex: byIndex,
  );
  static AcanthisSet<T> set<T>(Schema<Object?, T> element) =>
      AcanthisSet<T>(element);
  static AcanthisUri uri() => AcanthisUri();
  static AcanthisDuration duration() => AcanthisDuration();
  static AcanthisBigInt bigInt() => AcanthisBigInt();
  static AcanthisBytes bytes() => AcanthisBytes();
  static AcanthisLiteral<T> literal<T>(T value) => AcanthisLiteral<T>(value);
  static AcanthisNullable<T> nullable<T>(
    Schema<Object?, T> element, {
    T? defaultValue,
  }) => AcanthisNullable<T>(element, defaultValue: defaultValue);
  static AcanthisList<T> list<T>(Schema<Object?, T> element) =>
      AcanthisList<T>(element);
  static AcanthisDate date() => AcanthisDate();
  static ObjectSchema object(Map<String, Schema<Object?, Object?>> fields) =>
      ObjectSchema(fields);
  static RecordSchema<K, V> record<K, V>(
    Schema<Object?, K> key,
    Schema<Object?, V> value,
  ) => RecordSchema(key, value);
  static contracts.AcanthisJsonContract fromJsonSchema(Object? document) =>
      contracts.fromJsonSchema(document);
  static contracts.AcanthisJsonContract fromOpenApiSchema(Object? document) =>
      contracts.fromOpenApiSchema(document);
}

typedef AcanthisType = Acanthis;
