import 'package:flutter/material.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';

/// Profile-menu rows that switch to another saved PixelUnion server.
class AppBarSwitchServers extends StatelessWidget {
  const AppBarSwitchServers({super.key, required this.servers, required this.onSwitch, this.switchingHost});

  final List<PuSavedServer> servers;
  final void Function(PuSavedServer server) onSwitch;
  final String? switchingHost;

  @override
  Widget build(BuildContext context) {
    if (servers.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = context.themeData;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final server in servers)
          ListTile(
            dense: true,
            visualDensity: VisualDensity.standard,
            contentPadding: const EdgeInsets.only(left: 30, right: 30),
            minLeadingWidth: 40,
            leading: SizedBox(
              child: Icon(Icons.dns_outlined, color: theme.textTheme.labelLarge?.color?.withAlpha(250), size: 20),
            ),
            title: Text(
              context.t.switch_to_server(server: server.name),
              style: theme.textTheme.labelLarge?.copyWith(color: theme.textTheme.labelLarge?.color?.withAlpha(250)),
            ),
            onTap: switchingHost == null ? () => onSwitch(server) : null,
            trailing: switchingHost == server.host
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
          ),
      ],
    );
  }
}
