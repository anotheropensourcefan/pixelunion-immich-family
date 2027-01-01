import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_widgets.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/error_handler.dart';

@RoutePage()
class FilenameDateRepairPage extends HookConsumerWidget {
  const FilenameDateRepairPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repair = ref.watch(filenameDateRepairProvider);
    final service = ref.watch(filenameDateRepairServiceProvider);
    final advanced = useState(false);

    Future<void> runScan() async {
      if (!context.mounted) {
        return;
      }
      final user = ref.read(currentUserProvider);
      if (user == null) {
        return;
      }
      try {
        await ref.read(filenameDateRepairProvider.notifier).scan(user.id);
      } catch (error, stack) {
        handleError(error, stack: stack, description: 'Failed to scan filenames for dates');
      }
    }

    useEffect(() {
      // useEffect runs during build, and scan() writes provider state.
      unawaited(Future<void>(() => runScan()));
      return null;
    }, const []);

    Future<void> chooseDayMonth(String preference) async {
      await service.saveDayMonthPreference(preference);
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

    final result = repair.scan;
    final groups = result == null
        ? const <FilenameDatePatternGroup>[]
        : visibleFilenameDateGroups(result, datesToFixOnly: repair.datesToFixOnly);
    final unmatched = result == null
        ? const <FilenameDateUnmatchedItem>[]
        : visibleFilenameDateUnmatched(result.unmatched, datesToFixOnly: repair.datesToFixOnly);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t.filename_date_repair_short_title),
        actions: [
          IconButton(
            tooltip: context.t.filename_date_repair_reload,
            onPressed: repair.loading ? null : () => unawaited(runScan()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: repair.loading && result == null
          ? const Center(child: CircularProgressIndicator())
          : result == null
          ? Center(child: Text(context.t.filename_date_repair_empty))
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(context.t.filename_date_repair_intro, style: context.textTheme.bodyMedium),
                ),
                FilenameDateFilterBar(
                  datesToFixOnly: repair.datesToFixOnly,
                  onChanged: ref.read(filenameDateRepairProvider.notifier).setDatesToFixOnly,
                ),
                if (result.ambiguousDayMonth.isNotEmpty)
                  _DayMonthChooser(
                    sample: result.ambiguousDayMonth.first,
                    onChoose: (preference) => unawaited(chooseDayMonth(preference)),
                  ),
                if (groups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(context.t.filename_date_repair_no_patterns),
                  ),
                for (final group in groups)
                  _PatternCard(
                    group: group,
                    onTap: () => context.pushRoute(FilenameDatePatternRoute(patternId: group.pattern.id)),
                  ),
                _UnmatchedCard(
                  count: unmatched.length,
                  total: result.unmatched.length,
                  onTap: () => context.pushRoute(const FilenameDateUnmatchedRoute()),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextButton(
                    onPressed: () => advanced.value = !advanced.value,
                    child: Text(context.t.advanced),
                  ),
                ),
                if (advanced.value) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: OutlinedButton.icon(
                      onPressed: () => unawaited(addCustomPattern()),
                      icon: const Icon(Icons.add),
                      label: Text(context.t.filename_date_repair_add_regex),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: OutlinedButton.icon(
                      onPressed: result.unmatched.isEmpty
                          ? null
                          : () => context.pushRoute(const FilenameDateUnmatchedRoute()),
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: Text(context.t.filename_date_repair_build_pattern),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({required this.group, required this.onTap});

  final FilenameDatePatternGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ListTile(
        title: Text(group.pattern.label),
        subtitle: Text(
          context.t.filename_date_repair_pattern_count(
            correct: group.alreadyCorrectCount,
            total: group.matchingCount,
            review: group.toReviewCount,
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _UnmatchedCard extends StatelessWidget {
  const _UnmatchedCard({required this.count, required this.total, required this.onTap});

  final int count;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: ListTile(
        title: Text(context.t.filename_date_repair_unmatched),
        subtitle: Text(
          total == 0
              ? context.t.filename_date_repair_unmatched_none
              : context.t.filename_date_repair_unmatched_count(count: count),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _DayMonthChooser extends StatelessWidget {
  const _DayMonthChooser({required this.sample, required this.onChoose});

  final FilenameDateAsset sample;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final dayFirst = matchFilenameDate(sample.name, builtinFilenameDatePatterns.firstWhere((p) => p.id == 'day-first'));
    final monthFirst = matchFilenameDate(
      sample.name,
      builtinFilenameDatePatterns.firstWhere((p) => p.id == 'month-first'),
    );

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t.filename_date_repair_day_month_title, style: context.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(sample.name, style: context.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (dayFirst != null)
                  FilledButton(
                    onPressed: () => onChoose('day-first'),
                    child: Text(
                      context.t.filename_date_repair_day_month_day_first(
                        date: formatFilenameDateDisplay(context, dayFirst.dateOnly),
                      ),
                    ),
                  ),
                if (monthFirst != null)
                  OutlinedButton(
                    onPressed: () => onChoose('month-first'),
                    child: Text(
                      context.t.filename_date_repair_day_month_month_first(
                        date: formatFilenameDateDisplay(context, monthFirst.dateOnly),
                      ),
                    ),
                  ),
              ],
            ),
          ],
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
