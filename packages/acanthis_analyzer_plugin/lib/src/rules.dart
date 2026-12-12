import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import 'package:analyzer/dart/analysis/utilities.dart';

import 'dto.dart';
import 'schema.dart';

/// Multi-diagnostic warning rule inspecting Acanthis schema declarations and calls.
class AcanthisRules extends MultiAnalysisRule {
  static const literalCode = LintCode(
    'invalid_literal_schema_input',
    'Missing required schema keys: {0}.',
    severity: .WARNING,
  );
  static const driftCode = LintCode(
    'out_of_sync_schema_dto',
    'The generated DTO is out of sync with {0}.',
    severity: .WARNING,
  );
  static const constraintsCode = LintCode(
    'acanthis_contradictory_constraints',
    'These schema constraints cannot all be satisfied: {0}.',
    severity: .WARNING,
  );
  static const keyCode = LintCode(
    'acanthis_unknown_key',
    'The upstream object schema has no field named "{0}".',
    severity: .WARNING,
  );
  static const asyncCode = LintCode(
    'acanthis_sync_parse_async_schema',
    'This schema has async refinements. Use {0}().',
    severity: .WARNING,
  );

  AcanthisRules()
    : super(
        name: 'acanthis_schemas',
        description: 'Check Acanthis schema keys and async parse calls.',
      );

  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    literalCode,
    driftCode,
    keyCode,
    asyncCode,
    constraintsCode,
  ];

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    if (!importsAcanthis(context.libraryElement)) return;
    final visitor = SchemaVisitor(
      (issue) {
        reportAtOffset(
          issue.offset,
          issue.length,
          diagnosticCode: switch (issue.code) {
            'literal' => literalCode,
            'drift' => driftCode,
            'key' => keyCode,
            'constraints' => constraintsCode,
            _ => asyncCode,
          },
          arguments: [issue.argument],
        );
      },
      contents: {
        for (final unit in context.allUnits) unit.file.path: unit.content,
      },
    );
    registry.addCompilationUnit(this, visitor);
    registry.addMethodInvocation(this, visitor);
    registry.addVariableDeclaration(this, visitor);
  }
}

/// Owned by the current analysis request. All stored schema data is primitive;
/// no context, node, element, type, session, or result is retained here.
class SchemaVisitor extends SimpleAstVisitor<void> {
  final void Function(Issue) report;
  final known = <String, Shape>{};
  final knownInputs = <String, Shape>{};
  final declarations = <int, Shape>{};

  final Map<String, String> contents;
  String? content;
  SchemaVisitor(this.report, {this.contents = const {}});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    content = contents[node.declaredFragment?.source.fullName];
    known.clear();
    knownInputs.clear();
    declarations.clear();
  }

  Shape? inspectInput(Expression expression) {
    expression = unwrap(expression);
    while (expression is MethodInvocation &&
        (expression.methodName.name == 'mapOutput' ||
            expression.methodName.name == 'pipe') &&
        isAcanthisCall(expression) &&
        expression.target != null) {
      expression = unwrap(expression.target!);
    }
    return inspectChain(expression, knownInputs, (_) {});
  }

  List<Field>? missingLiteralFields(MethodInvocation call) {
    return missingLiteralEntries(call)?.values
        .expand((fields) => fields)
        .toList();
  }

  Map<SetOrMapLiteral, List<Field>>? missingLiteralEntries(
    MethodInvocation call,
  ) {
    if (!{
          'parse',
          'tryParse',
          'parseAsync',
          'tryParseAsync',
          'validate',
          'tryValidate',
          'validateAsync',
          'tryValidateAsync',
          'watch',
          'watchAsync',
        }.contains(call.methodName.name) ||
        !isAcanthisCall(call) ||
        call.target == null) {
      return null;
    }
    final positional = call.argumentList.arguments
        .where((argument) => argument is! NamedExpression)
        .toList();
    if (positional.length != 1) return null;
    final literal = unwrap(positional.single);
    if (literal is! SetOrMapLiteral || !literal.isMap) return null;
    final shape = inspectInput(call.target!);
    if (shape == null || shape.hasAliases || shape.fields == null) return null;
    final fields = shape.fields!;
    final missing = <SetOrMapLiteral, List<Field>>{};
    void collect(SetOrMapLiteral literal, List<Field> fields) {
      final entries = <String, Expression>{};
      for (final entry in literal.elements) {
        if (entry is! MapLiteralEntry || entry.key is! StringLiteral) return;
        final key = (entry.key as StringLiteral).stringValue;
        if (key == null) return;
        entries[key] = entry.value;
      }
      final absent = fields
          .where(
            (field) =>
                !field.isOptional &&
                !field.hasDefault &&
                !entries.containsKey(field.fieldName),
          )
          .toList();
      if (absent.isNotEmpty) missing[literal] = absent;
      for (final field in fields) {
        final value = entries[field.fieldName];
        if (value == null || field.objectFields == null || field.hasAliases) {
          continue;
        }
        final nested = unwrap(value);
        if (nested is SetOrMapLiteral && nested.isMap) {
          collect(nested, field.objectFields!);
        }
      }
    }

    collect(literal, fields);
    return missing;
  }

  void inspectLiteral(MethodInvocation call) {
    final missing = missingLiteralFields(call);
    if (missing == null || missing.isEmpty) return;
    final literal = unwrap(
      call.argumentList.arguments.firstWhere((arg) => arg is! NamedExpression),
    );
    report((
      code: 'literal',
      offset: literal.offset,
      length: literal.length,
      argument: missing.map((field) => "'${field.fieldName}'").join(', '),
    ));
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final initializer = node.initializer;
    if (initializer == null) return;
    final inputShape = inspectInput(initializer);
    final inputElement = node.declaredFragment?.element;
    if (inputShape != null &&
        inputElement != null &&
        (inputElement.isFinal || inputElement.isConst)) {
      knownInputs[symbolKey(inputElement)] = inputShape;
    }
    final shape = inspectChain(initializer, known, report);
    if (shape == null) return;
    declarations[node.offset] = shape;
    final source = content;
    if (source != null &&
        shape.fields != null &&
        node.parent?.parent is TopLevelVariableDeclaration) {
      final sourceName = node.name.lexeme;
      final base = sourceName.endsWith('Schema')
          ? sourceName.substring(0, sourceName.length - 6)
          : sourceName;
      final block = findDtoBlock(source, sourceName);
      if (block != null && base.isNotEmpty) {
        final expected = generateDto(
          '${base[0].toUpperCase()}${base.substring(1)}Dto',
          shape.fields!,
        );
        final actual = source.substring(block.bodyStart, block.bodyEnd);
        if (expected != null &&
            parseString(
                  content: actual,
                  throwIfDiagnostics: false,
                ).unit.toSource() !=
                parseString(content: expected).unit.toSource()) {
          report((
            code: 'drift',
            offset: node.name.offset,
            length: sourceName.length,
            argument: sourceName,
          ));
        }
      }
    }
    final element = node.declaredFragment?.element;
    // Mutable aliases cannot be trusted after an assignment.
    if (element != null && (element.isFinal || element.isConst)) {
      known[symbolKey(element)] = shape;
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!isAcanthisCall(node)) return;
    AstNode outer = node;
    while (outer.parent is ParenthesizedExpression) {
      outer = outer.parent!;
    }
    final parent = outer.parent;
    inspectLiteral(node);
    if (parent is MethodInvocation &&
        identical(parent.target, outer) &&
        isAcanthisCall(parent)) {
      return;
    }
    inspectConstraints(node, report);
    if (parent is VariableDeclaration && identical(parent.initializer, outer)) {
      return;
    }
    inspectChain(node, known, report);
  }
}
