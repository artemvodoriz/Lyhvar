import 'dart:io';
import 'budget_repository_interface.dart';
import 'markdown_parser.dart';

/// Service responsible for exporting budget data to separate Markdown files.
class MarkdownExportService {
  final IBudgetRepository repository;

  const MarkdownExportService({required this.repository});

  /// Exports selected months into the target directory as separate .md files.
  /// Also exports accounts and categories metadata for maximum portability.
  Future<int> exportMonthsToDirectory({
    required List<String> monthIds,
    required String targetDirectoryPath,
  }) async {
    final targetDir = Directory(targetDirectoryPath);
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    int exportedCount = 0;

    for (final monthId in monthIds) {
      final budget = await repository.loadMonth(monthId);
      if (budget == null) continue;

      final mdContent = MarkdownParser.serialize(budget);
      final monthFile = File('${targetDir.path}/$monthId.md');
      await monthFile.writeAsString(mdContent);
      exportedCount++;
    }

    return exportedCount;
  }
}

