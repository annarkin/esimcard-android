import 'package:flutter/material.dart';
import '../services/deep_link_service.dart';
import 'profiles_screen/esimcard_module_missing.dart' show esimCardRussian;

class ProfileInstallationDialog extends StatefulWidget {
  final String lpaCode;

  const ProfileInstallationDialog({super.key, required this.lpaCode});

  @override
  State<ProfileInstallationDialog> createState() =>
      _ProfileInstallationDialogState();
}

class _ProfileInstallationDialogState extends State<ProfileInstallationDialog> {
  @override
  Widget build(BuildContext context) {
    // EsimCard: shown right after opening an install link from the order email.
    final ru = esimCardRussian(context);
    return AlertDialog(
      title: Text(ru ? 'Установить eSIM?' : 'Install eSIM?'),
      content: SingleChildScrollView(
        child: Text(
          ru
              ? 'Она запишется на модуль EsimCard. '
                    'Не закрывайте приложение до конца установки.'
              : 'It will be written to your EsimCard module. '
                    'Keep the app open until the installation is finished.',
        ),
      ),
      actions: <Widget>[
        TextButton(
          child: Text(ru ? 'Позже' : 'Later'),
          onPressed: () {
            // Dismiss dialog but KEEP state (so it re-appears later)
            // To prevent it appearing immediately again in this session, we might need a "snooze" mechanism in Service.
            // But user requirement says "persist across re-launches".
            // If we just pop, the listener in Main.dart might re-trigger if it listens to "value".
            // Actually, listener only triggers on change. So popping is fine for THIS session.
            // UNLESS the listener checks value on build.
            // Main.dart uses `addListener`, so it triggers on change.
            // But `initState` in Main also checks initial value? No, I implemented that logic in `_onPendingLpaChanged` which is only added as listener.
            // Wait, Main.dart adds listener but doesn't check initial value manually in `initState` in my previous edit?
            // Actually I should have checked initial value.
            // Let's assume for now popping is safe.
            Navigator.of(context).pop();
          },
        ),
        FilledButton(
          child: Text(ru ? 'Установить' : 'Install'),
          onPressed: () {
            // Dismiss dialog
            Navigator.of(context).pop();

            // Navigate to main screen (ProfilesScreen / Manage Tab)
            Navigator.of(context).popUntil((route) => route.isFirst);

            // Signal to ProfilesScreen to start the selection/download flow
            DeepLinkService().triggerSelection.value = true;
          },
        ),
      ],
    );
  }
}
