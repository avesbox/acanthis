import 'dart:convert';

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/assist/assist.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import 'dto.dart';
import 'rules.dart';
import 'schema.dart';

export 'dto.dart' show generateDto;

/// Quick fix switching synchronous parse/validate calls on async schemas to their async counterparts.
class UseAsyncParse extends ResolvedCorrectionProducer {
  UseAsyncParse({required super.context});
  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;
  @override
  FixKind get fixKind => const FixKind(
    'acanthis.useAsyncParse',
    30,
    'Use asynchronous validation',
  );
  @override
  Future<void> compute(ChangeBuilder builder) async {
    final call = node.thisOrAncestorOfType<MethodInvocation>();
    if (call == null) return;
    final name = call.methodName.name;
    if (name != 'parse' &&
        name != 'tryParse' &&
        name != 'validate' &&
        name != 'tryValidate' &&
        name != 'watch') {
      return;
    }
    final offset = call.methodName.offset;
    await builder.addDartFileEdit(file, (edit) {
      edit.addSimpleReplacement(
        SourceRange(offset, name.length),
        '${name}Async',
      );
    });
  }
}

class FillMissingSchemaKeys extends ResolvedCorrectionProducer {
  FillMissingSchemaKeys({required super.context});
  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;
  @override
  FixKind get fixKind => const FixKind(
    'acanthis.fillMissingSchemaKeys',
    30,
    'Fill missing schema keys',
  );

  @override
  Future<void> compute(ChangeBuilder builder) async {
    if (!importsAcanthis(unitResult.libraryElement)) return;
    MethodInvocation? call = node.thisOrAncestorOfType<MethodInvocation>();
    Map<SetOrMapLiteral, List<Field>>? missing;
    while (call != null) {
      final visitor = SchemaVisitor((_) {});
      unit.accept(_AssistWalk(visitor, beforeOffset: call.offset));
      final candidate = visitor.missingLiteralEntries(call);
      if (candidate != null && candidate.isNotEmpty) {
        missing = candidate;
        break;
      }
      call = call.parent?.thisOrAncestorOfType<MethodInvocation>();
    }
    if (call == null || missing == null || missing.isEmpty) return;
    final content = unitResult.content;
    final eol = content.contains('\r\n') ? '\r\n' : '\n';
    for (final entry in missing.entries) {
      final literal = entry.key;
      final lineStart = content.lastIndexOf('\n', literal.offset) + 1;
      final indent =
          RegExp(r'^\s*')
              .stringMatch(content.substring(lineStart, literal.offset)) ??
          '';
      final entries = entry.value
          .map(
            (field) =>
                '$indent  ${_inputKey(field.fieldName)}: ${_inputPlaceholder(field)},',
          )
          .join(eol);
      if (literal.inConstantContext && entries.contains('DateTime(')) {
        continue;
      }
      final closingLineStart =
          content.lastIndexOf('\n', literal.rightBracket.offset - 1) + 1;
      final closingIndent = content.substring(
        closingLineStart,
        literal.rightBracket.offset,
      );
      final closingOnOwnLine = closingIndent.trim().isEmpty;
      await builder.addDartFileEdit(file, (edit) {
        if (literal.elements.isNotEmpty &&
            literal.elements.last.endToken.next?.lexeme != ',') {
          edit.addSimpleInsertion(literal.elements.last.end, ',');
        }
        edit.addSimpleReplacement(
          SourceRange(
            closingOnOwnLine ? closingLineStart : literal.rightBracket.offset,
            closingOnOwnLine ? closingIndent.length : 0,
          ),
          closingOnOwnLine
              ? '$entries$eol$closingIndent'
              : '$eol$entries$eol$indent',
        );
      });
    }
  }
}

String _inputKey(String name) => jsonEncode(name).replaceAll(r'$', r'\$');

String _inputPlaceholder(Field field) {
  if (field.isNullable) return 'null';
  final children = field.objectFields;
  if (children != null) {
    return '{${children.where((child) => !child.isOptional && !child.hasDefault).map((child) => '${_inputKey(child.fieldName)}: ${_inputPlaceholder(child)}').join(', ')}}';
  }
  // shortcut: these are editable placeholders, parse to enforce runtime constraints.
  return switch (field.typeDisplayString) {
    'String' => "''",
    'int' || 'num' => '0',
    'double' => '0.0',
    'bool' => 'false',
    'DateTime' => 'DateTime(1970)',
    final type when type.startsWith('List<') => '[]',
    final type when type.startsWith('Map<') => '{}',
    _ => 'null /* TODO: supply a schema input value */',
  };
}

/// No fields: the SDK's producer context is owned by this one assist request.
class GenerateDto extends ResolvedCorrectionProducer {
  GenerateDto({required super.context});
  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;
  @override
  AssistKind get assistKind => const AssistKind(
    'acanthis.generateDto',
    30,
    'Generate or sync typed schema DTO',
  );
  @override
  FixKind get fixKind =>
      const FixKind('acanthis.syncDto', 30, 'Regenerate schema DTO');
  @override
  Future<void> compute(ChangeBuilder builder) async {
    if (!importsAcanthis(unitResult.libraryElement)) return;
    var variable = node.thisOrAncestorOfType<VariableDeclaration>();
    // `final` and selections spanning the initializer cover the declaration
    // list or its wrapper, rather than the VariableDeclaration itself.
    if (variable == null) {
      for (final declaration in unit.declarations) {
        if (declaration is TopLevelVariableDeclaration &&
            declaration.variables.variables.length == 1 &&
            selectionOffset >= declaration.offset &&
            selectionOffset <= declaration.end &&
            (selectionEnd <= declaration.end ||
                unitResult.content
                    .substring(declaration.end, selectionEnd)
                    .trim()
                    .isEmpty)) {
          variable = declaration.variables.variables.single;
          break;
        }
      }
    }
    if (variable == null ||
        variable.parent?.parent is! TopLevelVariableDeclaration) {
      return;
    }
    final visitor = SchemaVisitor((_) {});
    unit.accept(_AssistWalk(visitor));
    final shape = visitor.declarations[variable.offset];
    if (shape?.fields == null) return;
    final sourceName = variable.name.lexeme;
    final base = sourceName.endsWith('Schema')
        ? sourceName.substring(0, sourceName.length - 6)
        : sourceName;
    if (base.isEmpty) return;
    final name = '${base[0].toUpperCase()}${base.substring(1)}Dto';
    final generated = generateDto(name, shape!.fields!);
    if (generated == null) return;
    // Type display strings are unqualified. Do not insert a type that is only
    // available through an import prefix or hidden behind a library boundary.
    final types = _TypeNames();
    final generatedUnit = parseString(content: generated).unit;
    generatedUnit.accept(types);
    final generatedNames = {
      for (final declaration in generatedUnit.declarations)
        if (declaration is ExtensionTypeDeclaration)
          declaration.primaryConstructor.typeName.lexeme,
    };
    final visible = <String>{'dynamic', 'void', ...generatedNames};
    for (final fragment in unitResult.libraryElement.fragments) {
      for (final import in fragment.libraryImports) {
        if (import.prefix == null) {
          visible.addAll(import.namespace.definedNames2.keys);
        }
      }
    }
    for (final declaration in unit.declarations) {
      final declaredName = declaration.declaredFragment?.element.name;
      if (declaredName != null) visible.add(declaredName);
    }
    if (!visible.containsAll(types.names)) return;
    final content = unitResult.content;
    final eol = content.contains('\r\n') ? '\r\n' : '\n';
    final startMarker = '// acanthis:begin $sourceName$eol';
    final endMarker = '// acanthis:end $sourceName';
    final block = findDtoBlock(content, sourceName);
    if (block == null &&
        RegExp(
          r'^// acanthis:begin ' + RegExp.escape(sourceName) + r'\r?$',
          multiLine: true,
        ).hasMatch(content)) {
      return;
    }
    for (final declaration in unit.declarations) {
      final Iterable<String?> names = declaration is TopLevelVariableDeclaration
          ? declaration.variables.variables.map((v) => v.name.lexeme)
          : [declaration.declaredFragment?.element.name];
      if (names.any(generatedNames.contains) &&
          (block == null ||
              declaration.offset < block.start ||
              declaration.end > block.end)) {
        return;
      }
    }
    if (block != null) {
      // The marked region is generator-owned; user code belongs outside it.
      final old = content.substring(block.bodyStart, block.bodyEnd).trimLeft();
      if (!old.startsWith('extension type const $name(') &&
          !old.startsWith('extension type $name._(')) {
        return;
      }
      var ownsDeclaration = false;
      for (final declaration in unit.declarations) {
        if (declaration is ExtensionTypeDeclaration &&
            declaration.declaredFragment?.element.name == name &&
            declaration.offset >= block.bodyStart &&
            declaration.end <= block.bodyEnd) {
          ownsDeclaration = true;
          break;
        }
      }
      if (!ownsDeclaration) return;
    }
    final text = '$startMarker${generated.replaceAll('\n', eol)}$endMarker';
    final offset = block == null ? unit.end : block.start;
    final length = block == null ? 0 : block.end - block.start;
    await builder.addDartFileEdit(file, (edit) {
      edit.addSimpleReplacement(
        SourceRange(offset, length),
        block == null ? '$eol$eol$text$eol' : text,
      );
    });
  }
}

// Only assists perform this additional walk, on demand, never in lint analysis.
class _AssistWalk extends RecursiveAstVisitor<void> {
  final SchemaVisitor visitor;
  final int? beforeOffset;
  _AssistWalk(this.visitor, {this.beforeOffset});
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (beforeOffset == null || node.offset < beforeOffset!) {
      visitor.visitVariableDeclaration(node);
    }
    super.visitVariableDeclaration(node);
  }
}

class _TypeNames extends RecursiveAstVisitor<void> {
  final names = <String>{};
  @override
  void visitNamedType(NamedType node) {
    names.add(node.name.lexeme);
    super.visitNamedType(node);
  }
}

class SuggestSchemaKey extends ResolvedCorrectionProducer {
  SuggestSchemaKey({required super.context});
  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;
  @override
  AssistKind get assistKind => const AssistKind(
    'acanthis.suggestKey',
    30,
    'Choose an upstream schema key',
  );
  @override
  Future<void> compute(ChangeBuilder builder) async {
    final literal = node.thisOrAncestorOfType<SimpleStringLiteral>();
    if (literal == null) return;
    AstNode argument = literal;
    if (argument.parent is ListLiteral ||
        (argument.parent is SetOrMapLiteral &&
            (argument.parent as SetOrMapLiteral).isSet)) {
      argument = argument.parent!;
    }
    if (argument.parent is NamedExpression) argument = argument.parent!;
    final arguments = argument.parent;
    if (arguments is! ArgumentList || arguments.parent is! MethodInvocation) {
      return;
    }
    final call = arguments.parent as MethodInvocation;
    final name = call.methodName.name;
    if (!{
          'pick',
          'omit',
          'optionals',
          'addFieldDependency',
          'checkFields',
          'checkFieldsAsync',
        }.contains(name) ||
        !isAcanthisCall(call) ||
        call.target == null) {
      return;
    }
    if (name == 'addFieldDependency' &&
        (argument is! NamedExpression ||
            !{
              'dependent',
              'dependendsOn',
            }.contains(argument.name.label.name))) {
      return;
    }
    if ((name == 'checkFields' || name == 'checkFieldsAsync') &&
        argument is NamedExpression &&
        argument.name.label.name != 'at') {
      return;
    }
    final visitor = SchemaVisitor((_) {});
    unit.accept(_AssistWalk(visitor));
    final shape = inspectChain(call.target!, visitor.known, (_) {});
    final keys = shape?.fields
        ?.map((f) => f.fieldName)
        .where((key) => key.startsWith(literal.value))
        .toList();
    if (keys == null || keys.isEmpty) return;
    final suggestions = keys
        .map((key) => jsonEncode(key).replaceAll(r'$', r'\$'))
        .toList();
    await builder.addDartFileEdit(file, (edit) {
      edit.addReplacement(SourceRange(literal.offset, literal.length), (
        replacement,
      ) {
        replacement.addSimpleLinkedEdit(
          'schemaKey',
          suggestions.first,
          kind: LinkedEditSuggestionKind.VARIABLE,
          suggestions: suggestions,
        );
      });
    });
  }
}

class GenerateSchema extends ResolvedCorrectionProducer {
  GenerateSchema({required super.context});
  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;
  @override
  AssistKind get assistKind => const AssistKind(
    'acanthis.generateSchema',
    30,
    'Generate Acanthis schema from class',
  );
  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    if (declaration == null || !importsAcanthis(unitResult.libraryElement)) {
      return;
    }
    // shortcut: own instance fields only, extend when inherited models are requested.
    if (declaration.extendsClause != null || declaration.withClause != null) {
      return;
    }
    final className = declaration.namePart.typeName.lexeme;
    final name = '${className[0].toLowerCase()}${className.substring(1)}Schema';
    final declaredNames = <String>{};
    for (final element in unitResult.libraryElement.topLevelVariables) {
      if (element.name != null) declaredNames.add(element.name!);
    }
    for (final d in unit.declarations) {
      final declaredName = d.declaredFragment?.element.name;
      if (declaredName != null) declaredNames.add(declaredName);
    }
    if (declaredNames.contains(name)) return;
    String? prefix;
    Set<String>? available;
    for (final fragment in unitResult.libraryElement.fragments) {
      for (final import in fragment.libraryImports) {
        if (isAcanthisUri(import.importedLibrary?.uri) &&
            import.namespace.definedNames2.containsKey('object')) {
          final importPrefix = import.prefix?.element.name;
          prefix = importPrefix == null ? '' : '$importPrefix.';
          available = import.namespace.definedNames2.keys.toSet();
          break;
        }
      }
      if (prefix != null) break;
    }
    if (prefix == null) return;
    final fields = <String>[];
    for (final member in declaration.body.members) {
      if (member is! FieldDeclaration || member.isStatic) continue;
      for (final field in member.fields.variables) {
        final type = field.declaredFragment?.element.type;
        if (type == null) return;
        final schema = schemaForType(type, prefix);
        if (schema == null) return;
        final key = jsonEncode(field.name.lexeme).replaceAll(r'$', r'\$');
        fields.add('  $key: $schema,');
      }
    }
    if (fields.isEmpty) return;
    final eol = unitResult.content.contains('\r\n') ? '\r\n' : '\n';
    final source =
        '$eol${eol}final $name = ${prefix}object({$eol'
        '${fields.join(eol)}$eol});$eol';
    final factories = _FactoryNames();
    parseString(content: source).unit.accept(factories);
    if (!available!.containsAll(factories.names) ||
        (prefix.isEmpty && factories.names.any(declaredNames.contains))) {
      return;
    }
    await builder.addDartFileEdit(file, (edit) {
      edit.addSimpleInsertion(declaration.end, source);
    });
  }
}

class _FactoryNames extends RecursiveAstVisitor<void> {
  final names = <String>{};
  @override
  void visitMethodInvocation(MethodInvocation node) {
    names.add(node.methodName.name);
    super.visitMethodInvocation(node);
  }
}

String? schemaForType(DartType type, String prefix) {
  if (type is! InterfaceType ||
      type.element.library.uri.toString() != 'dart:core') {
    return null;
  }
  final factory = switch (type.element.name) {
    'String' => 'string()',
    'int' => 'integer()',
    'double' => 'doubleType()',
    'num' => 'number()',
    'bool' => 'boolean()',
    'DateTime' => 'date()',
    _ => null,
  };
  String? schema = factory == null ? null : '$prefix$factory';
  if (type.element.name == 'List' && type.typeArguments.length == 1) {
    final item = schemaForType(type.typeArguments.single, prefix);
    if (item != null) schema = '${prefix}list($item)';
  } else if (type.element.name == 'Map' && type.typeArguments.length == 2) {
    final key = schemaForType(type.typeArguments[0], prefix);
    final value = schemaForType(type.typeArguments[1], prefix);
    if (key != null && value != null) {
      schema = '${prefix}record($key, $value)';
    }
  }
  if (schema == null) return null;
  return type.nullabilitySuffix == NullabilitySuffix.question
      ? '${prefix}nullable($schema)'
      : schema;
}
