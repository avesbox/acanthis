import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

class Field {
  final String fieldName;
  final String typeDisplayString;
  final bool isNullable;
  final List<Field>? objectFields;
  final bool isDirectObject;
  final bool isAsync;
  final bool isOptional;
  final bool hasDefault;
  final bool hasAliases;

  const Field({
    required this.fieldName,
    required this.typeDisplayString,
    required this.isNullable,
    this.objectFields,
    this.isDirectObject = false,
    this.isAsync = false,
    this.isOptional = false,
    this.hasDefault = false,
    this.hasAliases = false,
  });
}

Field _optionalField(Field field, {bool deep = false}) => Field(
  fieldName: field.fieldName,
  typeDisplayString: field.isNullable
      ? field.typeDisplayString
      : '${field.typeDisplayString}?',
  isNullable: true,
  objectFields: deep && field.isDirectObject
      ? field.objectFields
            ?.map((child) => _optionalField(child, deep: true))
            .toList()
      : field.objectFields,
  isDirectObject: field.isDirectObject,
  isAsync: field.isAsync,
  isOptional: true,
  hasDefault: field.hasDefault,
  hasAliases: field.hasAliases,
);

typedef Shape = ({
  List<Field>? fields,
  bool isAsync,
  bool localAsync,
  bool isPassthrough,
  bool isPartial,
  bool hasAliases,
});
typedef Issue = ({String code, int offset, int length, String argument});

const _positionalSchemaFactories = {
  'list',
  'set',
  'nullable',
  'record',
  'tuple2',
  'tuple3',
  'tuple4',
  'tuple5',
  'pipe',
};

const _listSchemaFactories = {'tuple', 'union', 'template', 'or', 'and'};

const _nonObjectFactories = {
  'string',
  'number',
  'integer',
  'doubleType',
  'boolean',
  'stringBool',
  'date',
  'uri',
  'duration',
  'bigInt',
  'bytes',
  'enumeration',
  'literal',
  'list',
  'set',
  'nullable',
  'record',
  'tuple',
  'tuple2',
  'tuple3',
  'tuple4',
  'tuple5',
  'union',
  'discriminatedUnion',
  'discriminatedUnionBy',
  'template',
  'instance',
  'or',
  'and',
};

const _shapePreservingChecks = {
  'refine',
  'warn',
  'withCheck',
  'minProperties',
  'maxProperties',
  'lengthProperties',
  'meta',
  'withDefault',
};

const _aliasAndSiblingMethods = {
  'alias',
  'aliases',
  'atLeastOneOf',
  'mutuallyExclusive',
  'exactlyOneOf',
  'requiredTogether',
  'requiredWith',
  'prohibitedWith',
};

const _syncParseMethods = {
  'parse',
  'tryParse',
  'validate',
  'tryValidate',
  'watch',
};

const _operationDroppingMethods = {'unwrap', 'exclude', 'extract'};

bool isAcanthisUri(Uri? uri) =>
    uri?.scheme == 'package' && uri!.path.startsWith('acanthis/');

// A once-per-library O(imports) check; no AST listeners are installed on a miss.
bool importsAcanthis(LibraryElement? library) {
  if (library == null) return false;
  for (final fragment in library.fragments) {
    for (final import in fragment.libraryImports) {
      if (isAcanthisUri(import.importedLibrary?.uri)) return true;
    }
  }
  return false;
}

Expression unwrap(Expression expression) {
  while (expression is ParenthesizedExpression) {
    expression = expression.expression;
  }
  return expression;
}

bool isAcanthisCall(MethodInvocation node) =>
    isAcanthisUri(node.methodName.element?.library?.uri);

/// Only primitive descriptors escape this function. Unknown map entries bail
/// out instead of producing an incomplete DTO or false unknown-key warnings.
List<Field>? extractFields(
  MethodInvocation node, [
  Map<String, Shape> known = const {},
]) {
  if (!{'object', 'merge', 'extend'}.contains(node.methodName.name) ||
      !isAcanthisCall(node)) {
    return null;
  }
  final arguments = node.argumentList.arguments;
  if (arguments.length != 1) return null;
  final literal = unwrap(arguments.first);
  if (literal is! SetOrMapLiteral || !literal.isMap) return null;
  final fields = <Field>[];
  final names = <String>{};
  for (final entry in literal.elements) {
    if (entry is! MapLiteralEntry) return null;
    final key = entry.key;
    if (key is! StringLiteral || key.stringValue == null) return null;
    final name = key.stringValue!;
    if (!names.add(name)) return null;
    final schema = _schemaType(entry.value.staticType);
    if (schema == null || schema.typeArguments.length != 2) return null;
    final output = schema.typeArguments[1];
    var unwrappedNullable = false;
    var unwrappedAsync = false;
    var child = unwrap(entry.value);
    while (child is MethodInvocation &&
        const {
          'meta',
          'withDefault',
          'refine',
          'warn',
          'withCheck',
          'refineAsync',
        }.contains(child.methodName.name) &&
        isAcanthisCall(child) &&
        child.target != null) {
      if (child.methodName.name == 'refineAsync') unwrappedAsync = true;
      child = unwrap(child.target!);
    }
    if (child is MethodInvocation &&
        child.methodName.name == 'nullable' &&
        isAcanthisCall(child)) {
      final positional = child.argumentList.arguments
          .where((a) => a is! NamedExpression)
          .toList();
      if (positional.length == 1) {
        child = unwrap(positional.single);
        unwrappedNullable = true;
      } else if (positional.isEmpty && child.target != null) {
        child = unwrap(child.target!);
        unwrappedNullable = true;
      }
    }
    final nested = inspectChain(child, known, (_) {});
    fields.add(
      Field(
        fieldName: name,
        typeDisplayString: output.getDisplayString(),
        isNullable:
            output.nullabilitySuffix == NullabilitySuffix.question ||
            output is DynamicType ||
            output is VoidType,
        hasDefault: _hasDefault(entry.value),
        hasAliases: nested?.hasAliases ?? false,
        objectFields: nested?.fields,
        isDirectObject: !unwrappedNullable && nested?.fields != null,
        isAsync:
            unwrappedAsync ||
            (nested?.isAsync ?? containsAsync(entry.value, known)),
      ),
    );
  }
  return fields;
}

// Only explicit defaults are trusted; callbacks and imported schema bodies are not evaluated.
bool _hasDefault(Expression expression) {
  expression = unwrap(expression);
  while (expression is MethodInvocation) {
    if (expression.methodName.name == 'withDefault' &&
        isAcanthisCall(expression)) {
      return true;
    }
    if (isAcanthisCall(expression) &&
        expression.argumentList.arguments.any(
          (argument) =>
              argument is NamedExpression &&
              argument.name.label.name == 'defaultValue' &&
              argument.expression is! NullLiteral,
        )) {
      return true;
    }
    final target = expression.target;
    if (target == null) break;
    expression = unwrap(target);
  }
  return false;
}

bool _isSchema(InterfaceType type) =>
    type.element.name == 'Schema' && isAcanthisUri(type.element.library.uri);

InterfaceType? _schemaType(DartType? type) {
  if (type is! InterfaceType) return null;
  if (_isSchema(type)) return type;
  for (final supertype in type.allSupertypes) {
    if (_isSchema(supertype)) return supertype;
  }
  return null;
}

bool _isAsyncRuleCreation(Expression expression) {
  expression = unwrap(expression);
  if (expression is! InstanceCreationExpression) return false;
  final constructor = expression.constructorName;
  if (constructor.name?.name != 'async') return false;
  final typeElement = constructor.type.element;
  return typeElement?.name == 'AcanthisRule' &&
      isAcanthisUri(typeElement?.library?.uri);
}

void _enqueueCallArguments(MethodInvocation call, List<Expression> pending) {
  final name = call.methodName.name;
  if ((name == 'object' ||
          name == 'merge' ||
          name == 'extend' ||
          name == 'discriminatedUnion' ||
          name == 'discriminatedUnionBy') &&
      isAcanthisCall(call)) {
    for (final argument in call.argumentList.arguments) {
      final value = unwrap(argument);
      if (value is SetOrMapLiteral && value.isMap) {
        for (final entry in value.elements) {
          if (entry is MapLiteralEntry) pending.add(entry.value);
        }
      }
    }
  } else if (name == 'passthrough' && isAcanthisCall(call)) {
    for (final argument in call.argumentList.arguments) {
      if (argument is NamedExpression && argument.name.label.name == 'type') {
        pending.add(argument.expression);
      }
    }
  } else if (_positionalSchemaFactories.contains(name) &&
      isAcanthisCall(call)) {
    for (final argument in call.argumentList.arguments) {
      if (argument is! NamedExpression) pending.add(argument);
    }
  } else if (_listSchemaFactories.contains(name) && isAcanthisCall(call)) {
    for (final argument in call.argumentList.arguments) {
      final value = unwrap(argument);
      if (value is ListLiteral) {
        for (final item in value.elements) {
          if (item is Expression) pending.add(item);
        }
      }
    }
  } else if (name == 'variant' && isAcanthisCall(call)) {
    for (final argument in call.argumentList.arguments) {
      if (argument is NamedExpression && argument.name.label.name == 'schema') {
        pending.add(argument.expression);
      }
    }
  }
}

/// Iterative inspection of inline child schemas, without entering callbacks.
bool containsAsync(Expression object, Map<String, Shape> known) =>
    _containsAsyncPending([object], known);

bool _callArgumentsContainAsync(
  MethodInvocation call,
  Map<String, Shape> known,
) {
  final pending = <Expression>[];
  _enqueueCallArguments(call, pending);
  return pending.isNotEmpty && _containsAsyncPending(pending, known);
}

bool _containsAsyncPending(
  List<Expression> pending,
  Map<String, Shape> known,
) {
  while (pending.isNotEmpty) {
    var current = unwrap(pending.removeLast());
    while (current is MethodInvocation) {
      final name = current.methodName.name;
      if ((name == 'refineAsync' ||
              name == 'transformAsync' ||
              name == 'uncompromised' ||
              name == 'checkFieldsAsync') &&
          isAcanthisCall(current)) {
        return true;
      }
      if (name == 'rule' && isAcanthisCall(current)) {
        for (final argument in current.argumentList.arguments) {
          if (_isAsyncRuleCreation(argument)) return true;
        }
      } else {
        _enqueueCallArguments(current, pending);
      }
      final target = current.target;
      if (target == null) break;
      current = unwrap(target);
    }
    if (current is InstanceCreationExpression &&
        current.constructorName.type.element?.name == 'AcanthisVariant' &&
        isAcanthisUri(current.constructorName.type.element?.library?.uri)) {
      for (final argument in current.argumentList.arguments) {
        if (argument is NamedExpression &&
            argument.name.label.name == 'schema') {
          pending.add(argument.expression);
        }
      }
    }
    if (current is SimpleIdentifier) {
      final element = current.element;
      if (element != null && known[symbolKey(element)]?.isAsync == true) {
        return true;
      }
    }
  }
  return false;
}

bool _hasFieldPath(Map<String, Field> rootFields, List<String> segments) {
  if (segments.isEmpty) return true;
  var current = rootFields[segments.first];
  if (current == null) return false;
  for (var i = 1; i < segments.length; i++) {
    final nested = current!.objectFields;
    if (nested == null) return true;
    Field? next;
    for (final field in nested) {
      if (field.fieldName == segments[i]) {
        next = field;
        break;
      }
    }
    if (next == null) return false;
    current = next;
  }
  return true;
}

void _checkRulePath(
  Expression expression,
  Map<String, Field> fields,
  void Function(Issue) report,
) {
  expression = unwrap(expression);
  if (expression is StringLiteral) {
    final key = expression.stringValue;
    if (key != null && !fields.containsKey(key)) {
      report((
        code: 'key',
        offset: expression.offset,
        length: expression.length,
        argument: key,
      ));
    }
    return;
  }
  if (expression is ListLiteral) {
    final segments = <String>[];
    for (final element in expression.elements) {
      if (element is IntegerLiteral) return;
      if (element is! StringLiteral || element.stringValue == null) return;
      final segment = element.stringValue!;
      segments.add(segment);
      if (!_hasFieldPath(fields, segments)) {
        report((
          code: 'key',
          offset: element.offset,
          length: element.length,
          argument: segment,
        ));
        return;
      }
    }
  }
}

void _checkRulePathList(
  Expression expression,
  Map<String, Field> fields,
  void Function(Issue) report,
) {
  expression = unwrap(expression);
  if (expression is ListLiteral) {
    for (final item in expression.elements) {
      if (item is Expression) _checkRulePath(item, fields, report);
    }
  } else if (expression is SetOrMapLiteral && expression.isSet) {
    for (final item in expression.elements) {
      if (item is Expression) _checkRulePath(item, fields, report);
    }
  }
}

String? _unknownKeysPolicyName(Expression expression) {
  expression = unwrap(expression);
  if (expression is PrefixedIdentifier) return expression.identifier.name;
  if (expression is PropertyAccess) return expression.propertyName.name;
  if (expression is DotShorthandPropertyAccess) {
    return expression.propertyName.name;
  }
  return null;
}

/// One fluent chain, inner to outer, in O(chain length + literal key count).
/// The invocation list is request-local and never escapes this function.
Shape? inspectChain(
  Expression expression,
  Map<String, Shape> known,
  void Function(Issue) report,
) {
  final root = unwrap(expression);
  if (root is! MethodInvocation && root is! SimpleIdentifier) return null;
  final chain = <MethodInvocation>[];
  var current = root;
  while (current is MethodInvocation) {
    chain.add(current);
    final target = current.target;
    if (target == null) break;
    current = unwrap(target);
  }
  Shape? shape;
  if (current is SimpleIdentifier) {
    final element = current.element;
    if (element != null) shape = known[symbolKey(element)];
  }
  Map<String, Field>? fields;
  var async = shape?.localAsync ?? false;
  var passthrough = shape?.isPassthrough ?? false;
  var partial = shape?.isPartial ?? false;
  var hasAliases = shape?.hasAliases ?? false;
  if (shape?.fields != null) {
    fields = {for (final field in shape!.fields!) field.fieldName: field};
  }
  for (var i = chain.length - 1; i >= 0; i--) {
    final call = chain[i];
    final name = call.methodName.name;
    if (name == 'object') {
      if (!isAcanthisCall(call)) return null;
      final extracted = extractFields(call, known);
      fields = extracted == null
          ? null
          : {for (final field in extracted) field.fieldName: field};
      async = extracted == null && _callArgumentsContainAsync(call, known);
      passthrough = false;
      partial = false;
      hasAliases = false;
      continue;
    }
    if (name == 'merge' || name == 'extend') {
      if (!isAcanthisCall(call)) return null;
      final additions = extractFields(call, known);
      if (fields == null || additions == null) {
        async = async || fields?.values.any((field) => field.isAsync) == true;
        fields = null;
        async = async || _callArgumentsContainAsync(call, known);
      } else {
        for (var field in additions) {
          final previous = fields[field.fieldName];
          if (name == 'extend' && previous != null) continue;
          // Both methods retain the receiver's optional-field set.
          if (partial || previous?.isOptional == true) {
            field = _optionalField(field);
          }
          fields[field.fieldName] = field;
        }
      }
      continue;
    }
    if (_nonObjectFactories.contains(name)) {
      if (!isAcanthisCall(call)) return null;
      final inheritedAsync =
          call.target != null &&
          (async || fields?.values.any((field) => field.isAsync) == true);
      fields = null;
      async = inheritedAsync || _callArgumentsContainAsync(call, known);
      passthrough = false;
      partial = false;
      hasAliases = false;
      continue;
    }
    if (name == 'partial' || name == 'patch') {
      if (!isAcanthisCall(call)) return null;
      partial = true;
      var deep = false;
      for (final argument in call.argumentList.arguments) {
        if (argument is! NamedExpression ||
            argument.name.label.name != 'deep' ||
            argument.expression is! BooleanLiteral) {
          return null;
        }
        deep = (argument.expression as BooleanLiteral).value;
      }
      fields = fields?.map(
        (key, field) => MapEntry(key, _optionalField(field, deep: deep)),
      );
      continue;
    }
    if (_shapePreservingChecks.contains(name)) {
      if (!isAcanthisCall(call)) return null;
      continue;
    }
    if (name == 'namingConvention') {
      if (!isAcanthisCall(call)) return null;
      hasAliases = true;
      continue;
    }
    if (_aliasAndSiblingMethods.contains(name)) {
      if (!isAcanthisCall(call)) return null;
      if (name == 'alias' || name == 'aliases') hasAliases = true;
      if (fields != null) {
        final positional = call.argumentList.arguments
            .where((arg) => arg is! NamedExpression)
            .toList();
        if (name == 'alias' && positional.isNotEmpty) {
          _checkRulePath(positional.first, fields, report);
        } else if (name == 'aliases' && positional.isNotEmpty) {
          final map = unwrap(positional.first);
          if (map is SetOrMapLiteral && map.isMap) {
            for (final entry in map.elements) {
              if (entry is MapLiteralEntry) {
                _checkRulePath(entry.key, fields, report);
              }
            }
          }
        } else if (name == 'requiredWith' || name == 'prohibitedWith') {
          if (positional.isNotEmpty) {
            _checkRulePath(positional[0], fields, report);
          }
          if (positional.length >= 2) {
            _checkRulePathList(positional[1], fields, report);
          }
        } else if (positional.isNotEmpty) {
          _checkRulePathList(positional.first, fields, report);
        }
      }
      continue;
    }
    if (name == 'uncompromised') {
      if (!isAcanthisCall(call)) return null;
      async = true;
      continue;
    }
    if (name == 'transform' ||
        name == 'withTransform' ||
        name == 'transformAsync' ||
        name == 'mapOutput' ||
        name == 'pipe') {
      if (!isAcanthisCall(call)) return null;
      async =
          async ||
          fields?.values.any((field) => field.isAsync) == true ||
          name == 'transformAsync' ||
          (name == 'pipe' && _callArgumentsContainAsync(call, known));
      fields = null;
      passthrough = false;
      partial = false;
      hasAliases = false;
      continue;
    }
    if (name == 'unknownKeys') {
      if (!isAcanthisCall(call)) return null;
      final args = call.argumentList.arguments;
      final policy = args.length == 1
          ? _unknownKeysPolicyName(args.single)
          : null;
      if (policy == 'preserve') {
        passthrough = true;
      } else if (policy == 'strip' || policy == 'reject') {
        passthrough = false;
      }
      continue;
    }
    if (name == 'checkFields' || name == 'checkFieldsAsync') {
      if (!isAcanthisCall(call)) return null;
      if (name == 'checkFieldsAsync') async = true;
      if (fields != null) {
        for (final argument in call.argumentList.arguments) {
          if (argument is NamedExpression) {
            if (argument.name.label.name == 'at') {
              _checkRulePath(argument.expression, fields, report);
            }
          } else {
            _checkRulePathList(argument, fields, report);
          }
        }
      }
      continue;
    }
    if (name == 'rule') {
      if (!isAcanthisCall(call)) return null;
      if (call.argumentList.arguments.length == 1) {
        final arg = unwrap(call.argumentList.arguments.single);
        if (_isAsyncRuleCreation(arg)) async = true;
        if (fields != null &&
            arg is InstanceCreationExpression &&
            arg.constructorName.type.element?.name == 'AcanthisRule' &&
            isAcanthisUri(arg.constructorName.type.element?.library?.uri)) {
          for (final ruleArg in arg.argumentList.arguments) {
            if (ruleArg is NamedExpression &&
                (ruleArg.name.label.name == 'inputs' ||
                    ruleArg.name.label.name == 'outputs')) {
              _checkRulePathList(ruleArg.expression, fields, report);
            }
          }
        }
      }
      continue;
    }
    // Lexical filtering precedes semantic access.
    if (name != 'pick' &&
        name != 'omit' &&
        name != 'optionals' &&
        name != 'addFieldDependency' &&
        name != 'passthrough' &&
        name != 'refineAsync' &&
        !_syncParseMethods.contains(name)) {
      if (!isAcanthisCall(call) ||
          _operationDroppingMethods.contains(name) ||
          _schemaType(call.staticType) == null) {
        return null;
      }
      // shortcut: unknown schema transforms invalidate object shape, while
      // preserving async tracking for scalar/collection checks (e.g. min/notEmpty).
      async = async || fields?.values.any((field) => field.isAsync) == true;
      fields = null;
      passthrough = false;
      partial = false;
      hasAliases = false;
      continue;
    }
    if (!isAcanthisCall(call)) return null;
    if (name == 'passthrough') {
      passthrough = true;
      for (final argument in call.argumentList.arguments) {
        if (argument is NamedExpression &&
            argument.name.label.name == 'type' &&
            containsAsync(argument.expression, known)) {
          async = true;
        }
      }
      continue;
    }
    if (name == 'refineAsync') {
      async = true;
      continue;
    }
    if (_syncParseMethods.contains(name)) {
      if (async || fields?.values.any((field) => field.isAsync) == true) {
        report((
          code: 'async',
          offset: call.methodName.offset,
          length: name.length,
          argument: '${name}Async',
        ));
      }
      return null;
    }
    if (fields == null) continue;
    final keys = <String>{};
    var complete = true;
    for (final argument in call.argumentList.arguments) {
      Iterable<Expression> values;
      if (name == 'addFieldDependency') {
        if (argument is! NamedExpression ||
            (argument.name.label.name != 'dependent' &&
                argument.name.label.name != 'dependendsOn')) {
          continue;
        }
        values = [argument.expression];
      } else {
        final NodeList<CollectionElement> elements;
        if (argument is ListLiteral) {
          elements = argument.elements;
        } else if (argument is SetOrMapLiteral && argument.isSet) {
          elements = argument.elements;
        } else {
          complete = false;
          continue;
        }
        final items = <Expression>[];
        for (final item in elements) {
          if (item is Expression) {
            items.add(item);
          } else {
            complete = false;
          }
        }
        values = items;
      }
      for (final value in values) {
        if (value is! StringLiteral || value.stringValue == null) {
          complete = false;
          continue;
        }
        final key = value.stringValue!;
        keys.add(key);
        final exists = name == 'addFieldDependency' && key.contains('.')
            ? _hasFieldPath(fields, key.split('.'))
            : fields.containsKey(key);
        if (!passthrough && !exists) {
          report((
            code: 'key',
            offset: value.offset,
            length: value.length,
            argument: key,
          ));
        }
      }
    }
    if (name == 'addFieldDependency') continue;
    if (!complete) {
      async = async || fields.values.any((field) => field.isAsync);
      fields = null;
      continue;
    }
    if (name == 'pick') {
      final selected = <String, Field>{};
      for (final key in keys) {
        final field = fields[key];
        if (field != null) selected[key] = field;
      }
      fields = selected;
    }
    if (name == 'omit') {
      for (final key in keys) {
        fields.remove(key);
      }
    }
    if (name == 'optionals') {
      for (final key in keys) {
        final field = fields[key];
        if (field != null) {
          fields[key] = _optionalField(field);
        }
      }
    }
  }
  return fields == null && !async
      ? null
      : (
          fields: fields?.values.toList(),
          isAsync:
              async || fields?.values.any((field) => field.isAsync) == true,
          localAsync: async,
          isPassthrough: passthrough,
          isPartial: partial,
          hasAliases: hasAliases,
        );
}

String symbolKey(Element element) {
  if (element is PropertyAccessorElement) element = element.variable;
  return '${element.firstFragment.libraryFragment?.source.fullName}:'
      '${element.firstFragment.nameOffset}';
}

/// Only adjacent known checks are combined: transforms may change the value.
void inspectConstraints(MethodInvocation node, void Function(Issue) report) {
  const checks = {
    'min',
    'max',
    'length',
    'minProperties',
    'maxProperties',
    'lengthProperties',
    'gte',
    'lte',
    'gt',
    'lt',
    'between',
    'exact',
    'positive',
    'negative',
    'nonNegative',
    'nonPositive',
    'notEmpty',
    'required',
    'isTrue',
    'isFalse',
  };
  final chain = <MethodInvocation>[];
  Expression current = node;
  while (current is MethodInvocation) {
    chain.add(current);
    final target = current.target;
    if (target == null) break;
    current = unwrap(target);
  }
  num? low, high;
  var lowOpen = false, highOpen = false;
  var seenTrue = false, seenFalse = false;
  num? number(Expression expression) {
    expression = unwrap(expression);
    if (expression is IntegerLiteral) return expression.value;
    if (expression is DoubleLiteral) return expression.value;
    if (expression is PrefixExpression && expression.operator.lexeme == '-') {
      final value = number(expression.operand);
      return value == null ? null : -value;
    }
    return null;
  }

  void tightenLow(num value, bool open) {
    if (low == null || value > low! || (value == low && open)) {
      low = value;
      lowOpen = open;
    }
  }

  void tightenHigh(num value, bool open) {
    if (high == null || value < high! || (value == high && open)) {
      high = value;
      highOpen = open;
    }
  }

  for (final call in chain.reversed) {
    final name = call.methodName.name;
    if (!checks.contains(name) || !isAcanthisCall(call)) {
      low = high = null;
      lowOpen = highOpen = false;
      seenTrue = seenFalse = false;
      continue;
    }
    if (name == 'isTrue' || name == 'isFalse') {
      if (name == 'isTrue') seenTrue = true;
      if (name == 'isFalse') seenFalse = true;
      if (seenTrue && seenFalse) {
        report((
          code: 'constraints',
          offset: call.methodName.offset,
          length: name.length,
          argument: 'isTrue and isFalse',
        ));
        return;
      }
      continue;
    }
    final args = call.argumentList.arguments;
    switch (name) {
      case 'positive':
        tightenLow(0, true);
      case 'nonNegative':
        tightenLow(0, false);
      case 'negative':
        tightenHigh(0, true);
      case 'nonPositive':
        tightenHigh(0, false);
      case 'notEmpty' || 'required':
        tightenLow(1, false);
      case 'between':
        final lowerValue = args.isEmpty ? null : number(args.first);
        final upperValue = args.length == 2 ? number(args[1]) : null;
        if (lowerValue != null) tightenLow(lowerValue, false);
        if (upperValue != null) tightenHigh(upperValue, false);
      default:
        final value = args.isEmpty ? null : number(args.first);
        if (value == null) continue;
        if (name == 'min' ||
            name == 'max' ||
            name == 'length' ||
            name == 'minProperties' ||
            name == 'maxProperties' ||
            name == 'lengthProperties') {
          tightenLow(0, false);
        }
        if (name == 'min' ||
            name == 'minProperties' ||
            name == 'gte' ||
            name == 'gt' ||
            name == 'length' ||
            name == 'lengthProperties' ||
            name == 'exact') {
          tightenLow(value, name == 'gt');
        }
        if (name == 'max' ||
            name == 'maxProperties' ||
            name == 'lte' ||
            name == 'lt' ||
            name == 'length' ||
            name == 'lengthProperties' ||
            name == 'exact') {
          tightenHigh(value, name == 'lt');
        }
    }
    if (low != null &&
        high != null &&
        (low! > high! || (low == high && (lowOpen || highOpen)))) {
      report((
        code: 'constraints',
        offset: call.methodName.offset,
        length: name.length,
        argument: 'lower bound $low, upper bound $high',
      ));
      return;
    }
  }
}
