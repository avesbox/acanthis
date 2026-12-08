import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/assists.dart';
import 'src/rules.dart';

/// Top-level plugin instance discovered by the Dart analysis server.
final plugin = AcanthisPlugin();

/// Native `analysis_server_plugin` implementation registering Acanthis
/// schema diagnostics, quick fixes, and code-generation assists.
class AcanthisPlugin extends Plugin {
  @override
  String get name => 'acanthis_analyzer_plugin';

  @override
  void register(PluginRegistry registry) {
    registry.registerWarningRule(AcanthisRules());
    registry.registerFixForRule(
      AcanthisRules.literalCode,
      FillMissingSchemaKeys.new,
    );
    registry.registerFixForRule(AcanthisRules.asyncCode, UseAsyncParse.new);
    registry.registerFixForRule(AcanthisRules.driftCode, GenerateDto.new);
    registry.registerAssist(GenerateDto.new);
    registry.registerAssist(GenerateSchema.new);
    registry.registerAssist(SuggestSchemaKey.new);
  }
}
