import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:immich_ui/immich_ui.dart';

class AccessibleServersSettings extends HookConsumerWidget {
  const AccessibleServersSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = useState(PuSavedServersService.list());
    final currentHost = PuSavedServersService.currentHost();
    final controller = useTextEditingController();

    Future<void> reload() async {
      await PuSavedServersService.recordCurrentSession();
      servers.value = PuSavedServersService.list();
    }

    useEffect(() {
      unawaited(reload());
      return null;
    }, []);

    Future<void> addServer() async {
      final added = await PuSavedServersService.addManual(controller.text);
      if (!context.mounted) {
        return;
      }
      if (!added) {
        ImmichToast.show(context: context, msg: context.t.accessible_servers_invalid);
        return;
      }
      controller.clear();
      servers.value = PuSavedServersService.list();
      ImmichToast.show(context: context, msg: context.t.accessible_servers_added);
    }

    Future<void> removeServer(PuSavedServer server) async {
      final removed = await PuSavedServersService.remove(server.host);
      if (!context.mounted) {
        return;
      }
      if (!removed) {
        ImmichToast.show(context: context, msg: context.t.accessible_servers_cannot_remove_current);
        return;
      }
      servers.value = PuSavedServersService.list();
    }

    return SettingsSubPageScaffold(
      settings: [
        SettingGroupTitle(
          title: context.t.accessible_servers,
          subtitle: context.t.accessible_servers_subtitle,
          icon: Icons.dns_outlined,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: context.t.accessible_servers_add,
                    hintText: context.t.accessible_servers_add_hint,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => unawaited(addServer()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => unawaited(addServer()), child: Text(context.t.add)),
            ],
          ),
        ),
        if (servers.value.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(context.t.accessible_servers_empty),
          )
        else
          for (final server in servers.value)
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: Text(server.name),
              subtitle: Text(
                server.host == currentHost
                    ? '${server.host} · ${context.t.accessible_servers_current}'
                    : server.host,
              ),
              trailing: server.host == currentHost
                  ? null
                  : IconButton(
                      tooltip: context.t.remove,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => unawaited(removeServer(server)),
                    ),
            ),
      ],
    );
  }
}
