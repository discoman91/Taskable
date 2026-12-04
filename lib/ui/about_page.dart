import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../config/app_version.dart';
import '../l10n/l10n.dart';

/// Écran « À propos » : version et « Demande de support » (mail prêt à écrire,
/// version dans le sujet).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static Future<bool> _openSupportMail() async {
    final subject = '${AppConfig.appName} Support $appVersion';
    final body =
        '\n\n—\n${AppConfig.appName} $appVersion (${defaultTargetPlatform.name})';
    try {
      return await launchUrl(
        Uri(
          scheme: 'mailto',
          path: AppConfig.supportEmail,
          query:
              'subject=${Uri.encodeComponent(subject)}'
              '&body=${Uri.encodeComponent(body)}',
        ),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Messagerie indisponible : $e');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('about.title'))),
    body: ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text(AppConfig.appName),
          subtitle: Text(tr('about.version', {'version': appVersion})),
        ),
        ListTile(
          leading: const Icon(Icons.support_agent),
          title: Text(tr('about.support')),
          trailing: Icon(
            Icons.mail_outline,
            color: Theme.of(context).colorScheme.primary,
          ),
          onTap: () async {
            if (await _openSupportMail() || !context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(tr('about.noMail'))));
          },
        ),
      ],
    ),
  );
}
