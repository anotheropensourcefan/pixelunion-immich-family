import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/filename_date_pattern_grid.page.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/utils/error_handler.dart';

@RoutePage()
class FilenameDateRepairPage extends HookConsumerWidget {
  const FilenameDateRepairPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scan = useState<FilenameDateScanResult?>(null);
    final loading = useState(true);
    final applying = useState(false);
    final readonly = ref.watch(readonlyModeProvider);
    final service = ref.watch(filenameDateRepairServiceProvider);

    Future<void> runScan() async {
      final user = ref.read(currentUserProvider);
      if (user == null) {
        loading.value = false;
        return;
      }

      loading.value = true;
      try {
        scan.value = await service.scan(user.id);
      } catch (error, stack) {
        handleError(error, stack: stack, description: 'Failed to scan filenames for dates');
      } finally {
        loading.value = false;
      }
    }

    useEffect(() {
      unawaited(runScan());
      return null;
    }, const []);

    Future<void> persistCustomPatterns() {
      return service.saveCustomPatterns(service.loadPatterns());
    }

    Future<void> updateGroup(int index, FilenameDatePatternGroup group) async {
      final current = scan.value;
      if (current == null) {
        return;
      }

      final groups = [...current.groups];
      groups[index] = group;
      scan.value = FilenameDateScanResult(groups: groups, unmatched: current.unmatched);
      await persistCustomPatterns();
    }

    Future<void> editPattern(int index) async {
      final current = scan.value;
      if (current == null) {
        return;
      }

      final edited = await _editRegex(context, current.groups[index].pattern.regex);
      if (edited == null || edited == current.groups[index].pattern.regex) {
        return;
      }

      if (!customRegexHasRequiredGroups(edited) || tryCompileFilenameDateRegex(edited) == null) {
        if (context.mounted) {
          ref.read(toastServiceProvider).error(context.t.filename_date_repair_invalid_regex);
        }
        return;
      }

      final pattern = current.groups[index].pattern.copyWith(regex: edited, label: edited, builtin: false);
      final patterns = service.loadPatterns().map((item) => item.id == pattern.id ? pattern : item).toList();
      if (patterns.every((item) => item.id != pattern.id)) {
        patterns.add(pattern);
      }
      await service.saveCustomPatterns(patterns);
      await runScan();
    }

    Future<void> addCustomPattern() async {
      final regex = await _editRegex(context, r'(?<year>\d{4})(?<month>\d{2})(?<day>\d{2})');
      if (regex == null) {
        return;
      }
      if (!customRegexHasRequiredGroups(regex) || tryCompileFilenameDateRegex(regex) == null) {
        if (context.mounted) {
          ref.read(toastServiceProvider).error(context.t.filename_date_repair_invalid_regex);
        }
        return;
      }

      final pattern = FilenameDatePattern(
        id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
        label: regex,
        regex: regex,
        builtin: false,
      );
      await service.saveCustomPatterns([...service.loadPatterns().where((item) => !item.builtin), pattern]);
      await runScan();
    }

    Future<void> applyAccepted() async {
      final current = scan.value;
      if (current == null || readonly) {
        return;
      }

      applying.value = true;
      try {
        final count = await service.apply(current.groups);
        if (context.mounted) {
          ref.read(toastServiceProvider).success(context.t.filename_date_repair_applied(count: count));
        }
        await runScan();
      } catch (error, stack) {
        handleError(error, stack: stack, description: 'Failed to apply filename dates');
      } finally {
        applying.value = false;
      }
    }

    Future<void> openPatternDetails(FilenameDatePatternGroup group) {
      return Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => FilenameDatePatternGridPage(group: group)));
    }

    final result = scan.value;
    final acceptedCount =
        result?.groups
            .where((group) => group.decision == FilenameDatePatternDecision.accepted)
            .fold<int>(0, (sum, group) => sum + group.pendingCandidates.length) ??
        0;

    return Scaffold(
      appBar: AppBar(title: Text(context.t.filename_date_repair_title)),
      body: loading.value
          ? const Center(child: CircularProgressIndicator())
          : result == null
          ? Center(child: Text(context.t.filename_date_repair_empty))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(context.t.filename_date_repair_intro, style: context.textTheme.bodyMedium),
                const SizedBox(height: 16),
                if (result.groups.isEmpty) Text(context.t.filename_date_repair_no_patterns),
                for (var i = 0; i < result.groups.length; i++)
                  _PatternCard(
                    group: result.groups[i],
                    onOpenDetails: () => unawaited(openPatternDetails(result.groups[i])),
                    onAccept: () => unawaited(
                      updateGroup(i, result.groups[i].copyWith(decision: FilenameDatePatternDecision.accepted)),
                    ),
                    onReject: () => unawaited(
                      updateGroup(i, result.groups[i].copyWith(decision: FilenameDatePatternDecision.rejected)),
                    ),
                    onEdit: () => unawaited(editPattern(i)),
                  ),
                const SizedBox(height: 16),
                Text(context.t.filename_date_repair_unmatched, style: context.textTheme.titleSmall),
                const SizedBox(height: 8),
                if (result.unmatched.isEmpty) Text(context.t.filename_date_repair_unmatched_none),
                for (final asset in result.unmatched) Text(asset.name, style: context.textTheme.bodySmall),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => unawaited(addCustomPattern()),
                  icon: const Icon(Icons.add),
                  label: Text(context.t.filename_date_repair_add_regex),
                ),
                const SizedBox(height: 24),
                if (!readonly)
                  FilledButton(
                    onPressed: acceptedCount == 0 || applying.value ? null : () => unawaited(applyAccepted()),
                    child: applying.value
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(context.t.filename_date_repair_apply(count: acceptedCount)),
                  ),
              ],
            ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({
    required this.group,
    required this.onOpenDetails,
    required this.onAccept,
    required this.onReject,
    required this.onEdit,
  });

  final FilenameDatePatternGroup group;
  final VoidCallback onOpenDetails;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final pendingCount = group.pendingCandidates.length;
    final skippedCount = group.candidates.length - pendingCount;
    final decisionLabel = switch (group.decision) {
      FilenameDatePatternDecision.accepted => context.t.filename_date_repair_accepted,
      FilenameDatePatternDecision.rejected => context.t.filename_date_repair_rejected,
      FilenameDatePatternDecision.pending => context.t.filename_date_repair_pending,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDetails,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(group.pattern.label, style: context.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(group.pattern.regex, style: context.textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(context.t.filename_date_repair_match_count(count: group.candidates.length)),
              Text(context.t.filename_date_repair_pending_count(count: pendingCount)),
              if (skippedCount > 0) Text(context.t.filename_date_repair_skipped_count(count: skippedCount)),
              Text(decisionLabel),
              const SizedBox(height: 4),
              Text(context.t.filename_date_repair_open_grid, style: context.textTheme.bodySmall),
              if (pendingCount == 0) ...[
                const SizedBox(height: 8),
                Text(context.t.filename_date_repair_no_pending, style: context.textTheme.bodySmall),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(onPressed: onAccept, child: Text(context.t.accept)),
                  TextButton(onPressed: onEdit, child: Text(context.t.edit)),
                  TextButton(onPressed: onReject, child: Text(context.t.filename_date_repair_reject)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _editRegex(BuildContext context, String initial) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(context.t.filename_date_repair_edit_regex),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(hintText: context.t.filename_date_repair_regex_hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(context.t.confirm),
          ),
        ],
      );
    },
  );
  controller.dispose();
  return result;
}
