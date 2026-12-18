import 'package:material_ui/material_ui.dart';

/// What the guided tour points at. Each key sits on one widget of the app; a step whose
/// widget is not on screen (not connected, still loading) is left out.
abstract final class TourKeys {
  /// The five tabs, in the order of the menu: Library, Discover, Playlists, Stats, Settings.
  static final tabs = List.generate(5, (i) => GlobalKey(debugLabel: 'tour tab $i'));

  /// The search box in Discover.
  static final discoverSearch = GlobalKey(debugLabel: 'tour discover search');

  /// Discover's page, for when there is no search box (not connected yet).
  static final discoverBody = GlobalKey(debugLabel: 'tour discover body');

  /// Tower music in Discover.
  static final discoverTowers = GlobalKey(debugLabel: 'tour discover towers');

  /// Library's "Select several" button.
  static final librarySelect = GlobalKey(debugLabel: 'tour library select');

  /// Settings: Connect to server.
  static final serverConnect = GlobalKey(debugLabel: 'tour server connect');

  /// Settings: language and this guide.
  static final settingsGuide = GlobalKey(debugLabel: 'tour settings guide');
}
