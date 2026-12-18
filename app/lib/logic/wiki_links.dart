/// Wiki pages of the tower games: towers, realms and subrealms all have one.
const _wikis = {
  'etoh': 'jtoh.fandom.com',
  'tea': 'pom2.fandom.com',
};

/// The page called [title] on [game]'s wiki, or null for a game without one.
Uri? wikiPageOrNull(String game, String title) {
  final host = _wikis[game];
  if (host == null) return null;
  final path = Uri.encodeComponent(title.trim().replaceAll(' ', '_'));
  return Uri.parse('https://$host/wiki/$path');
}

/// The page called [title] on [game]'s wiki (EToH's when the game is unknown).
Uri wikiPage(String game, String title) => wikiPageOrNull(game, title) ?? wikiPageOrNull('etoh', title)!;
