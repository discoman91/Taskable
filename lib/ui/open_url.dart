import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/urls.dart';
import '../l10n/l10n.dart';

/// Ouvre une adresse web ou mail avec l'application par défaut de l'appareil.
Future<void> openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !const {'https', 'http', 'mailto'}.contains(uri.scheme)) {
    return;
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Petite icône à droite d'un titre qui contient une adresse : l'ouvre (la
/// première s'il y en a plusieurs). Rien sinon.
class TitleUrlButton extends StatelessWidget {
  const TitleUrlButton(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final url = findUrls(title).firstOrNull;
    if (url == null) return const SizedBox.shrink();
    return IconButton(
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.open_in_browser, size: 20),
      color: Theme.of(context).colorScheme.primary,
      tooltip: tr('task.openUrl'),
      onPressed: () => openUrl(url),
    );
  }
}
