import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/wiki_links.dart';
import '../net/open_link.dart';
import '../l10n/l10n.dart';

/// Opens [title]'s page on [game]'s wiki; when the browser can't be opened, the
/// address is copied instead.
Future<void> openWikiPage(BuildContext context, String game, String title) async {
  final uri = wikiPage(game, title);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (await openLink(uri)) return;
  await Clipboard.setData(ClipboardData(text: uri.toString()));
  messenger?.showSnackBar(SnackBar(content: Text(l10n.linkCopied(uri))));
}

/// A round "Wiki" button for the dark tower and realm screens.
class WikiButton extends StatelessWidget {
  const WikiButton({super.key, required this.game, required this.title, this.size = 40});

  final String game;
  final String title;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: l10n.openOnWiki,
        child: Material(
          color: const Color(0x14FFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => openWikiPage(context, game, title),
            child: SizedBox.square(
              dimension: size,
              child: const Icon(Icons.menu_book_outlined, size: 20, color: Colors.white),
            ),
          ),
        ),
      );
}

/// The realm bar's round button for the realm's lobby and winroom music.
class RealmMusicButton extends StatelessWidget {
  const RealmMusicButton({super.key, required this.onTap, this.size = 40});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: l10n.lobbyMusic,
        child: Material(
          color: const Color(0x14FFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: const Icon(Icons.music_note_outlined, size: 20, color: Colors.white),
            ),
          ),
        ),
      );
}
