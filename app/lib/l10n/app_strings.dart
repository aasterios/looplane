import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_strings_en.dart';
import 'app_strings_es.dart';
import 'app_strings_pl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppStrings
/// returned by `AppStrings.of(context)`.
///
/// Applications need to include `AppStrings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_strings.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppStrings.localizationsDelegates,
///   supportedLocales: AppStrings.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppStrings.supportedLocales
/// property.
abstract class AppStrings {
  AppStrings(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings)!;
  }

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('pl'),
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @selectSeveral.
  ///
  /// In en, this message translates to:
  /// **'Select several'**
  String get selectSeveral;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @downloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get downloadAll;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @hide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @noServerConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server.'**
  String get noServerConnection;

  /// No description provided for @playAction.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playAction;

  /// No description provided for @playAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get playAll;

  /// No description provided for @createPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create playlist'**
  String get createPlaylist;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @stopSelecting.
  ///
  /// In en, this message translates to:
  /// **'Stop selecting'**
  String get stopSelecting;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAll;

  /// No description provided for @addSongs.
  ///
  /// In en, this message translates to:
  /// **'Add songs'**
  String get addSongs;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get removeFromFavorites;

  /// No description provided for @queueTitle.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get queueTitle;

  /// No description provided for @listeningHistory.
  ///
  /// In en, this message translates to:
  /// **'Listening history'**
  String get listeningHistory;

  /// No description provided for @podcasts.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get podcasts;

  /// No description provided for @deleteFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Delete from library'**
  String get deleteFromLibrary;

  /// No description provided for @connectToServer.
  ///
  /// In en, this message translates to:
  /// **'Connect to server'**
  String get connectToServer;

  /// No description provided for @pairPhone.
  ///
  /// In en, this message translates to:
  /// **'Pair a phone'**
  String get pairPhone;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @playNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playNext;

  /// No description provided for @addToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get addToQueue;

  /// No description provided for @allYears.
  ///
  /// In en, this message translates to:
  /// **'All years'**
  String get allYears;

  /// No description provided for @downloadToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Download to playlist'**
  String get downloadToPlaylist;

  /// No description provided for @whatToKeep.
  ///
  /// In en, this message translates to:
  /// **'What to keep on the phone'**
  String get whatToKeep;

  /// No description provided for @autoDownloadEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Download new episodes automatically'**
  String get autoDownloadEpisodes;

  /// No description provided for @stopFollowing.
  ///
  /// In en, this message translates to:
  /// **'Stop following'**
  String get stopFollowing;

  /// No description provided for @addPodcast.
  ///
  /// In en, this message translates to:
  /// **'Add podcast'**
  String get addPodcast;

  /// No description provided for @syncLog.
  ///
  /// In en, this message translates to:
  /// **'Sync log'**
  String get syncLog;

  /// No description provided for @listenTime.
  ///
  /// In en, this message translates to:
  /// **'Listening time'**
  String get listenTime;

  /// No description provided for @mostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get mostPlayed;

  /// No description provided for @shuffleOn.
  ///
  /// In en, this message translates to:
  /// **'Shuffle: on'**
  String get shuffleOn;

  /// No description provided for @towerMusicOffline.
  ///
  /// In en, this message translates to:
  /// **'Tower music needs a connection to the server.'**
  String get towerMusicOffline;

  /// No description provided for @searchMyself.
  ///
  /// In en, this message translates to:
  /// **'Search myself'**
  String get searchMyself;

  /// No description provided for @findSong.
  ///
  /// In en, this message translates to:
  /// **'Find song'**
  String get findSong;

  /// No description provided for @changeSong.
  ///
  /// In en, this message translates to:
  /// **'Change song'**
  String get changeSong;

  /// No description provided for @unknownSong.
  ///
  /// In en, this message translates to:
  /// **'Unknown song'**
  String get unknownSong;

  /// No description provided for @musicHistory.
  ///
  /// In en, this message translates to:
  /// **'Music history'**
  String get musicHistory;

  /// No description provided for @towerNothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found.'**
  String get towerNothingFound;

  /// No description provided for @towerClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get towerClear;

  /// No description provided for @towerPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get towerPlay;

  /// No description provided for @towerTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get towerTryAgain;

  /// No description provided for @towerAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get towerAddToPlaylist;

  /// No description provided for @towerBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get towerBack;

  /// No description provided for @couldNotFindSong.
  ///
  /// In en, this message translates to:
  /// **'Could not find this song.'**
  String get couldNotFindSong;

  /// No description provided for @playbackChannel.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playbackChannel;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language / Idioma / Język'**
  String get languageTitle;

  /// No description provided for @backgroundPlayTitle.
  ///
  /// In en, this message translates to:
  /// **'Playing with the screen off'**
  String get backgroundPlayTitle;

  /// No description provided for @backgroundPlayText.
  ///
  /// In en, this message translates to:
  /// **'To keep music playing for hours without breaks, let Looplane run without battery limits. Android will ask about this in the next window.'**
  String get backgroundPlayText;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @musicFolder.
  ///
  /// In en, this message translates to:
  /// **'Music folder'**
  String get musicFolder;

  /// No description provided for @addOwnFiles.
  ///
  /// In en, this message translates to:
  /// **'Add your own files'**
  String get addOwnFiles;

  /// No description provided for @addOwnFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Drop MP3, M4A, FLAC… here. Looplane adds them to the library and sends them to your phone.'**
  String get addOwnFilesHint;

  /// No description provided for @folderOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the folder.'**
  String get folderOpenFailed;

  /// No description provided for @libraryCounts.
  ///
  /// In en, this message translates to:
  /// **'Songs: {total}, on this device: {here}'**
  String libraryCounts(Object total, Object here);

  /// No description provided for @usedSpace.
  ///
  /// In en, this message translates to:
  /// **'Space used: {size} MB'**
  String usedSpace(Object size);

  /// No description provided for @batteryUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Background playback without battery limits'**
  String get batteryUnlimited;

  /// No description provided for @batteryOn.
  ///
  /// In en, this message translates to:
  /// **'On: Android won\'t stop the music with the screen off.'**
  String get batteryOn;

  /// No description provided for @batteryOff.
  ///
  /// In en, this message translates to:
  /// **'Off: Android may stop long playback.'**
  String get batteryOff;

  /// No description provided for @turnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get turnOn;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get appVersion;

  /// No description provided for @whatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNew;

  /// No description provided for @whatsNewHint.
  ///
  /// In en, this message translates to:
  /// **'Changes in each version'**
  String get whatsNewHint;

  /// No description provided for @serverOnline.
  ///
  /// In en, this message translates to:
  /// **'Connected to the server'**
  String get serverOnline;

  /// No description provided for @serverUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable'**
  String get serverUnreachable;

  /// No description provided for @serverRejectedToken.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the token'**
  String get serverRejectedToken;

  /// No description provided for @serverChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the connection…'**
  String get serverChecking;

  /// No description provided for @serverNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected to a server'**
  String get serverNotConnected;

  /// No description provided for @serverNeeded.
  ///
  /// In en, this message translates to:
  /// **'Searching and downloading need a connection to the computer.'**
  String get serverNeeded;

  /// No description provided for @checkAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get checkAgain;

  /// No description provided for @changeServer.
  ///
  /// In en, this message translates to:
  /// **'Change server'**
  String get changeServer;

  /// No description provided for @pairPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Show a QR code to scan in Looplane on the phone'**
  String get pairPhoneHint;

  /// No description provided for @momentAgo.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get momentAgo;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String minutesAgo(Object minutes);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours} h ago'**
  String hoursAgo(Object hours);

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String syncError(Object error);

  /// No description provided for @syncWaitingWifi.
  ///
  /// In en, this message translates to:
  /// **'Changes are synced. Files will download when you\'re on Wi-⁠Fi.'**
  String get syncWaitingWifi;

  /// No description provided for @syncLast.
  ///
  /// In en, this message translates to:
  /// **'Last: {when}'**
  String syncLast(Object when);

  /// No description provided for @syncNever.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet.'**
  String get syncNever;

  /// No description provided for @syncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncTitle;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncPendingCount.
  ///
  /// In en, this message translates to:
  /// **'Waiting to be sent: {count}'**
  String syncPendingCount(Object count);

  /// No description provided for @syncPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Changes made offline. They\'ll be sent when the server is reachable.'**
  String get syncPendingHint;

  /// No description provided for @wifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Download files on Wi-⁠Fi only'**
  String get wifiOnly;

  /// No description provided for @wifiOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'On mobile data only the changes sync (no MP3 files).'**
  String get wifiOnlyHint;

  /// No description provided for @syncLogHint.
  ///
  /// In en, this message translates to:
  /// **'What changed, conflicts and errors'**
  String get syncLogHint;

  /// No description provided for @wholeLibrary.
  ///
  /// In en, this message translates to:
  /// **'The whole library'**
  String get wholeLibrary;

  /// No description provided for @onlySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Only selected playlists ({count}). The rest plays from the server when connected.'**
  String onlySelectedCount(Object count);

  /// No description provided for @onlySelected.
  ///
  /// In en, this message translates to:
  /// **'Only selected playlists'**
  String get onlySelected;

  /// No description provided for @onlySelectedHint.
  ///
  /// In en, this message translates to:
  /// **'Files outside them are removed from the phone (they stay on the server).'**
  String get onlySelectedHint;

  /// No description provided for @noPlaylistsStage.
  ///
  /// In en, this message translates to:
  /// **'You have no playlists yet. Creating playlists comes in stage 5.'**
  String get noPlaylistsStage;

  /// No description provided for @logEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet.'**
  String get logEmpty;

  /// No description provided for @toolsUpdating.
  ///
  /// In en, this message translates to:
  /// **'The server is updating its tools (it waits for running downloads to finish).'**
  String get toolsUpdating;

  /// No description provided for @toolsChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get toolsChecking;

  /// No description provided for @toolsOffline.
  ///
  /// In en, this message translates to:
  /// **'Shown when connected to the server.'**
  String get toolsOffline;

  /// No description provided for @toolsNeverChecked.
  ///
  /// In en, this message translates to:
  /// **'not checked yet'**
  String get toolsNeverChecked;

  /// No description provided for @toolsCheckedAt.
  ///
  /// In en, this message translates to:
  /// **'checked {when}'**
  String toolsCheckedAt(Object when);

  /// No description provided for @toolsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{versions}\nThey update every week; {when}.{result}'**
  String toolsSubtitle(Object versions, Object when, Object result);

  /// No description provided for @toolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Download tools'**
  String get toolsTitle;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'The computer has a new version of Looplane ({version}). You can install it in Settings.'**
  String updateAvailable(Object version);

  /// No description provided for @allowInstall.
  ///
  /// In en, this message translates to:
  /// **'Allow installing'**
  String get allowInstall;

  /// No description provided for @allowInstallText.
  ///
  /// In en, this message translates to:
  /// **'Android has to let Looplane install updates once. In the settings that open, turn on \"Allow from this source\" and come back here. The installation starts by itself.'**
  String get allowInstallText;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @downloadingVersion.
  ///
  /// In en, this message translates to:
  /// **'Downloading version {version} ({size} MB)… {percent}'**
  String downloadingVersion(Object version, Object size, Object percent);

  /// No description provided for @installedWithError.
  ///
  /// In en, this message translates to:
  /// **'Installed: {current}.\n{error}'**
  String installedWithError(Object current, Object error);

  /// No description provided for @installedChecking.
  ///
  /// In en, this message translates to:
  /// **'Installed: {current}. Checking the server…'**
  String installedChecking(Object current);

  /// No description provided for @installedWillCheck.
  ///
  /// In en, this message translates to:
  /// **'Installed: {current}. I\'ll check once connected to the server.'**
  String installedWillCheck(Object current);

  /// No description provided for @installedNoRelease.
  ///
  /// In en, this message translates to:
  /// **'Installed: {current}. The server has no installable version yet.'**
  String installedNoRelease(Object current);

  /// No description provided for @installedAndServer.
  ///
  /// In en, this message translates to:
  /// **'Installed: {current}. On the server: {version}. Your music and settings stay.'**
  String installedAndServer(Object current, Object version);

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version ({current}).'**
  String upToDate(Object current);

  /// No description provided for @install.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get install;

  /// No description provided for @check.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get check;

  /// No description provided for @nextVersion.
  ///
  /// In en, this message translates to:
  /// **'In the next version'**
  String get nextVersion;

  /// No description provided for @versionNumber.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionNumber(Object version);

  /// No description provided for @downloadsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTooltip;

  /// No description provided for @nothingDownloading.
  ///
  /// In en, this message translates to:
  /// **'Nothing is downloading right now.'**
  String get nothingDownloading;

  /// No description provided for @hideFailed.
  ///
  /// In en, this message translates to:
  /// **'Hide failed'**
  String get hideFailed;

  /// No description provided for @clearHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear the history?'**
  String get clearHistoryTitle;

  /// No description provided for @clearHistoryText.
  ///
  /// In en, this message translates to:
  /// **'History and statistics are cleared only on this device. They stay complete on the server and on your other devices. Songs stay in the Library.'**
  String get clearHistoryText;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @recentTab.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentTab;

  /// No description provided for @mostTab.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get mostTab;

  /// No description provided for @playedTimes.
  ///
  /// In en, this message translates to:
  /// **'played {count}×'**
  String playedTimes(Object count);

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Songs you listen to will appear here (they count after 30 seconds).'**
  String get historyEmpty;

  /// No description provided for @todayAt.
  ///
  /// In en, this message translates to:
  /// **'today {time}'**
  String todayAt(Object time);

  /// No description provided for @yesterdayAt.
  ///
  /// In en, this message translates to:
  /// **'yesterday {time}'**
  String yesterdayAt(Object time);

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get navDiscover;

  /// No description provided for @navPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get navPlaylists;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get navStats;

  /// No description provided for @scanSummary.
  ///
  /// In en, this message translates to:
  /// **'Songs: {total}. New: {added}, changed: {updated}, removed: {removed}.'**
  String scanSummary(
    Object total,
    Object added,
    Object updated,
    Object removed,
  );

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @refreshAndSync.
  ///
  /// In en, this message translates to:
  /// **'Refresh and sync'**
  String get refreshAndSync;

  /// No description provided for @searchLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Search the library'**
  String get searchLibraryHint;

  /// No description provided for @noSearchMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches the search.'**
  String get noSearchMatches;

  /// No description provided for @trackCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 song} other{{n} songs}}'**
  String trackCount(int n);

  /// No description provided for @songsLabel.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} song} other{{n} songs}}'**
  String songsLabel(int n);

  /// No description provided for @timesPlayed.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 play} other{{n} plays}}'**
  String timesPlayed(int n);

  /// No description provided for @neverPlayed.
  ///
  /// In en, this message translates to:
  /// **'never played'**
  String get neverPlayed;

  /// No description provided for @libraryHintPhone.
  ///
  /// In en, this message translates to:
  /// **'Songs from the server download by themselves once the phone connects to it (Settings → Server).'**
  String get libraryHintPhone;

  /// No description provided for @libraryHintPc.
  ///
  /// In en, this message translates to:
  /// **'Looplane reads the files in the server\'s folder.'**
  String get libraryHintPc;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'You have no songs yet. Go to Search to add something.'**
  String get libraryEmpty;

  /// No description provided for @libraryFolderHint.
  ///
  /// In en, this message translates to:
  /// **'{hint}\nFolder: {folder}'**
  String libraryFolderHint(Object hint, Object folder);

  /// No description provided for @shuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffle;

  /// No description provided for @fullPlayer.
  ///
  /// In en, this message translates to:
  /// **'Full player'**
  String get fullPlayer;

  /// No description provided for @addToLibraryOnline.
  ///
  /// In en, this message translates to:
  /// **'Add to Library (online)'**
  String get addToLibraryOnline;

  /// No description provided for @downloadToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Download to Library'**
  String get downloadToLibrary;

  /// No description provided for @endlessOnLong.
  ///
  /// In en, this message translates to:
  /// **'Endless play: on (after the queue, random songs from the playlist or library)'**
  String get endlessOnLong;

  /// No description provided for @endlessOff.
  ///
  /// In en, this message translates to:
  /// **'Endless play: off'**
  String get endlessOff;

  /// No description provided for @endlessTurnedOff.
  ///
  /// In en, this message translates to:
  /// **'Endless play: off.'**
  String get endlessTurnedOff;

  /// No description provided for @endlessTurnedOn.
  ///
  /// In en, this message translates to:
  /// **'Endless play: when the queue ends, it goes on with random songs from this playlist or library.'**
  String get endlessTurnedOn;

  /// No description provided for @sleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTimer;

  /// No description provided for @sleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} minutes'**
  String sleepMinutes(int n);

  /// No description provided for @sleepHours.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{1 hour} other{{text} hours}}'**
  String sleepHours(num hours, String text);

  /// No description provided for @afterThisSong.
  ///
  /// In en, this message translates to:
  /// **'After this song'**
  String get afterThisSong;

  /// No description provided for @sleepOff.
  ///
  /// In en, this message translates to:
  /// **'Turn the timer off'**
  String get sleepOff;

  /// No description provided for @sleepTurnedOff.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer turned off.'**
  String get sleepTurnedOff;

  /// No description provided for @sleepAfterSong.
  ///
  /// In en, this message translates to:
  /// **'The music will stop after this song.'**
  String get sleepAfterSong;

  /// No description provided for @sleepInMinutes.
  ///
  /// In en, this message translates to:
  /// **'The music fades out in {minutes} min (the last 10 seconds fade).'**
  String sleepInMinutes(int minutes);

  /// No description provided for @sleepAfterShort.
  ///
  /// In en, this message translates to:
  /// **'after song'**
  String get sleepAfterShort;

  /// No description provided for @sleepTimerLeft.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: {left}'**
  String sleepTimerLeft(Object left);

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed (long recordings)'**
  String get playbackSpeed;

  /// No description provided for @saveQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Save the queue as a playlist'**
  String get saveQueueTitle;

  /// No description provided for @savedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\" ({count}).'**
  String savedPlaylist(Object name, Object count);

  /// No description provided for @collapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get collapse;

  /// No description provided for @nothingPlaying.
  ///
  /// In en, this message translates to:
  /// **'Nothing is playing.'**
  String get nothingPlaying;

  /// No description provided for @inTowers.
  ///
  /// In en, this message translates to:
  /// **'In towers'**
  String get inTowers;

  /// No description provided for @nextUpPrefix.
  ///
  /// In en, this message translates to:
  /// **'Next: '**
  String get nextUpPrefix;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @shuffleOff.
  ///
  /// In en, this message translates to:
  /// **'Shuffle: off'**
  String get shuffleOff;

  /// No description provided for @repeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat: off'**
  String get repeatOff;

  /// No description provided for @repeatAll.
  ///
  /// In en, this message translates to:
  /// **'Repeat: all'**
  String get repeatAll;

  /// No description provided for @repeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat: one song'**
  String get repeatOne;

  /// No description provided for @unmute.
  ///
  /// In en, this message translates to:
  /// **'Turn sound on'**
  String get unmute;

  /// No description provided for @mute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get mute;

  /// No description provided for @maxVolume.
  ///
  /// In en, this message translates to:
  /// **'Loudest'**
  String get maxVolume;

  /// No description provided for @newPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get newPlaylist;

  /// No description provided for @onDeviceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} · {here} of {total} on this device'**
  String onDeviceCount(Object count, Object here, int total);

  /// No description provided for @historySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recently and most played'**
  String get historySubtitle;

  /// No description provided for @podcastsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Followed podcasts and their episodes'**
  String get podcastsSubtitle;

  /// No description provided for @noPlaylists.
  ///
  /// In en, this message translates to:
  /// **'You have no playlists yet.\nCreate the first with the button below, or hold songs in the Library and choose \"Add to playlist\".'**
  String get noPlaylists;

  /// No description provided for @removeFilesText.
  ///
  /// In en, this message translates to:
  /// **'I\'ll delete the files of \"{name}\" from this device. Songs from other downloaded playlists stay; the Library and the playlist don\'t change.'**
  String removeFilesText(Object name);

  /// No description provided for @copyMade.
  ///
  /// In en, this message translates to:
  /// **'Made a copy of \"{name}\".'**
  String copyMade(Object name);

  /// No description provided for @deletePlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the playlist?'**
  String get deletePlaylistTitle;

  /// No description provided for @deletePlaylistText.
  ///
  /// In en, this message translates to:
  /// **'The playlist \"{name}\" will disappear from all devices. The songs stay in the Library.'**
  String deletePlaylistText(Object name);

  /// No description provided for @playlistDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted the playlist \"{name}\".'**
  String playlistDeleted(Object name);

  /// No description provided for @makeCopy.
  ///
  /// In en, this message translates to:
  /// **'Make a copy'**
  String get makeCopy;

  /// No description provided for @removeFromDevice.
  ///
  /// In en, this message translates to:
  /// **'Remove from device'**
  String get removeFromDevice;

  /// No description provided for @deletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get deletePlaylist;

  /// No description provided for @addedSongs.
  ///
  /// In en, this message translates to:
  /// **'Added {count}.'**
  String addedSongs(Object count);

  /// No description provided for @songAlreadyInThis.
  ///
  /// In en, this message translates to:
  /// **'The song is already in this playlist.'**
  String get songAlreadyInThis;

  /// No description provided for @allAlreadyInThis.
  ///
  /// In en, this message translates to:
  /// **'All of them are already in this playlist.'**
  String get allAlreadyInThis;

  /// No description provided for @removedFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Removed from the playlist: {count}.'**
  String removedFromPlaylist(Object count);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @playlistGone.
  ///
  /// In en, this message translates to:
  /// **'This playlist was deleted.'**
  String get playlistGone;

  /// No description provided for @removeFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get removeFromPlaylist;

  /// No description provided for @noFavorites.
  ///
  /// In en, this message translates to:
  /// **'You have no favorites yet. Add them with the heart in the player or from the ⋮ menu of a song.'**
  String get noFavorites;

  /// No description provided for @playlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'The playlist is empty.'**
  String get playlistEmpty;

  /// No description provided for @addedOn.
  ///
  /// In en, this message translates to:
  /// **'added {date}'**
  String addedOn(Object date);

  /// No description provided for @episodeCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 episode} other{{n} episodes}}'**
  String episodeCount(int n);

  /// No description provided for @podcastsNeedServer.
  ///
  /// In en, this message translates to:
  /// **'Podcasts live on the server. Connect to it to manage them.\nDownloaded episodes are in the Library even offline.'**
  String get podcastsNeedServer;

  /// No description provided for @noPodcasts.
  ///
  /// In en, this message translates to:
  /// **'You don\'t follow any podcast yet.\nAdd one by name or by its RSS feed address.'**
  String get noPodcasts;

  /// No description provided for @downloadedCount.
  ///
  /// In en, this message translates to:
  /// **'downloaded: {count}'**
  String downloadedCount(Object count);

  /// No description provided for @latestOn.
  ///
  /// In en, this message translates to:
  /// **'latest {date}'**
  String latestOn(Object date);

  /// No description provided for @autoDownloads.
  ///
  /// In en, this message translates to:
  /// **'New episodes download by themselves'**
  String get autoDownloads;

  /// No description provided for @followingDownloading.
  ///
  /// In en, this message translates to:
  /// **'You\'re following \"{title}\". The newest episode is downloading.'**
  String followingDownloading(Object title);

  /// No description provided for @following.
  ///
  /// In en, this message translates to:
  /// **'You\'re following \"{title}\".'**
  String following(Object title);

  /// No description provided for @podcastHint.
  ///
  /// In en, this message translates to:
  /// **'Podcast name or RSS address'**
  String get podcastHint;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @checksHourly.
  ///
  /// In en, this message translates to:
  /// **'The server checks the feed every hour'**
  String get checksHourly;

  /// No description provided for @followFeed.
  ///
  /// In en, this message translates to:
  /// **'Follow this feed'**
  String get followFeed;

  /// No description provided for @nothingFoundPodcast.
  ///
  /// In en, this message translates to:
  /// **'I found nothing. Try another name or paste the RSS address.'**
  String get nothingFoundPodcast;

  /// No description provided for @follow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get follow;

  /// No description provided for @noNewEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No new episodes.'**
  String get noNewEpisodes;

  /// No description provided for @newEpisodes.
  ///
  /// In en, this message translates to:
  /// **'New episodes: {count}.'**
  String newEpisodes(Object count);

  /// No description provided for @unfollowTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop following?'**
  String get unfollowTitle;

  /// No description provided for @unfollowText.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" won\'t be checked any more. Downloaded episodes stay in the Library.'**
  String unfollowText(Object title);

  /// No description provided for @episodeNotHere.
  ///
  /// In en, this message translates to:
  /// **'The episode hasn\'t reached this device yet. Wait for the sync.'**
  String get episodeNotHere;

  /// No description provided for @checkEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Check for new episodes'**
  String get checkEpisodes;

  /// No description provided for @rssCopied.
  ///
  /// In en, this message translates to:
  /// **'RSS address copied.'**
  String get rssCopied;

  /// No description provided for @copyRss.
  ///
  /// In en, this message translates to:
  /// **'Copy RSS address'**
  String get copyRss;

  /// No description provided for @episodesDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{episodes} · downloaded: {downloaded}'**
  String episodesDownloaded(Object episodes, Object downloaded);

  /// No description provided for @lastCheck.
  ///
  /// In en, this message translates to:
  /// **'Last check: {error}'**
  String lastCheck(Object error);

  /// No description provided for @serverDownloading.
  ///
  /// In en, this message translates to:
  /// **'The server is already downloading it'**
  String get serverDownloading;

  /// No description provided for @saveAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save as playlist'**
  String get saveAsPlaylist;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'The queue is empty.'**
  String get queueEmpty;

  /// No description provided for @radioNeedsServer.
  ///
  /// In en, this message translates to:
  /// **'Radio only works with a connection to the server.'**
  String get radioNeedsServer;

  /// No description provided for @downloadingSee.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count}. Progress shows next to each song and in the Search tab.'**
  String downloadingSee(Object count);

  /// No description provided for @similarSongs.
  ///
  /// In en, this message translates to:
  /// **'Similar songs'**
  String get similarSongs;

  /// No description provided for @noSimilar.
  ///
  /// In en, this message translates to:
  /// **'I found no similar songs.'**
  String get noSimilar;

  /// No description provided for @basedOn.
  ///
  /// In en, this message translates to:
  /// **'Based on: {title}'**
  String basedOn(Object title);

  /// No description provided for @radioCount.
  ///
  /// In en, this message translates to:
  /// **'{count} from YouTube Music, {missing} to download'**
  String radioCount(Object count, Object missing);

  /// No description provided for @searchHintMusic.
  ///
  /// In en, this message translates to:
  /// **'Search for songs on YouTube Music'**
  String get searchHintMusic;

  /// No description provided for @searchSourceVideos.
  ///
  /// In en, this message translates to:
  /// **'YouTube: videos and podcasts'**
  String get searchSourceVideos;

  /// No description provided for @searchHintVideos.
  ///
  /// In en, this message translates to:
  /// **'Search for videos and podcasts on YouTube'**
  String get searchHintVideos;

  /// No description provided for @searchHintSoundcloud.
  ///
  /// In en, this message translates to:
  /// **'Search SoundCloud'**
  String get searchHintSoundcloud;

  /// No description provided for @searchHintSpotify.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to a Spotify song, playlist or album'**
  String get searchHintSpotify;

  /// No description provided for @searchNothing.
  ///
  /// In en, this message translates to:
  /// **'I found nothing.'**
  String get searchNothing;

  /// No description provided for @searchFailed.
  ///
  /// In en, this message translates to:
  /// **'The search failed.'**
  String get searchFailed;

  /// No description provided for @clipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'The clipboard is empty.'**
  String get clipboardEmpty;

  /// No description provided for @linkSent.
  ///
  /// In en, this message translates to:
  /// **'Link sent to the server.'**
  String get linkSent;

  /// No description provided for @downloadingCount.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count}.'**
  String downloadingCount(Object count);

  /// No description provided for @downloadingCountTo.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} to \"{name}\".'**
  String downloadingCountTo(Object count, Object name);

  /// No description provided for @addedTo.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\": {count}.'**
  String addedTo(Object name, Object count);

  /// No description provided for @pickedInLibrary.
  ///
  /// In en, this message translates to:
  /// **'The selected songs are already in the Library.'**
  String get pickedInLibrary;

  /// No description provided for @pickedInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'The selected songs are already in \"{name}\".'**
  String pickedInPlaylist(Object name);

  /// No description provided for @addingOnlineLibrary.
  ///
  /// In en, this message translates to:
  /// **'Adding online to the Library: {count}…'**
  String addingOnlineLibrary(Object count);

  /// No description provided for @addingOnlineTo.
  ///
  /// In en, this message translates to:
  /// **'Adding online to \"{name}\": {count}…'**
  String addingOnlineTo(Object name, Object count);

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'Selected: {count}'**
  String selectedCount(Object count);

  /// No description provided for @addPickedToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add the selected to the Library (online, no download)'**
  String get addPickedToLibrary;

  /// No description provided for @addPickedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add the selected to a playlist (online, no download)'**
  String get addPickedToPlaylist;

  /// No description provided for @downloadPickedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Download the selected to a playlist'**
  String get downloadPickedToPlaylist;

  /// No description provided for @downloadPicked.
  ///
  /// In en, this message translates to:
  /// **'Download the selected'**
  String get downloadPicked;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearSearch;

  /// No description provided for @pasteLink.
  ///
  /// In en, this message translates to:
  /// **'Paste link'**
  String get pasteLink;

  /// No description provided for @spotifyCollection.
  ///
  /// In en, this message translates to:
  /// **'Spotify playlist or album'**
  String get spotifyCollection;

  /// No description provided for @spotifyLink.
  ///
  /// In en, this message translates to:
  /// **'Spotify link'**
  String get spotifyLink;

  /// No description provided for @linkWord.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkWord;

  /// No description provided for @spotifyCollectionText.
  ///
  /// In en, this message translates to:
  /// **'From Spotify I only take the list of titles and artists. I\'ll find each song on YouTube Music; before downloading anything, I\'ll show you the matches to check.'**
  String get spotifyCollectionText;

  /// No description provided for @spotifyTrackText.
  ///
  /// In en, this message translates to:
  /// **'From Spotify I only take the title and artist. I\'ll find the song on YouTube Music and show you the match to confirm.'**
  String get spotifyTrackText;

  /// No description provided for @otherLinkText.
  ///
  /// In en, this message translates to:
  /// **'The server will download the song from this link: YouTube, SoundCloud or another site that yt-dlp supports (e.g. Mixcloud, Vimeo). Looplane doesn\'t handle sites with bot protection (Newgrounds, Bandcamp) or with DRM.'**
  String get otherLinkText;

  /// No description provided for @showSongs.
  ///
  /// In en, this message translates to:
  /// **'Show songs'**
  String get showSongs;

  /// No description provided for @findAndMatch.
  ///
  /// In en, this message translates to:
  /// **'Find and match'**
  String get findAndMatch;

  /// No description provided for @spotifyNoSearch.
  ///
  /// In en, this message translates to:
  /// **'Spotify can\'t be searched without an API key. In Spotify, copy the link to a song, playlist or album (Share → Copy link) and paste it here.'**
  String get spotifyNoSearch;

  /// No description provided for @searchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type a title or artist.\nYou can also paste a link.'**
  String get searchPrompt;

  /// No description provided for @listeningNeedsServer.
  ///
  /// In en, this message translates to:
  /// **'Listening online needs a connection to the server.'**
  String get listeningNeedsServer;

  /// No description provided for @willPlayNextHit.
  ///
  /// In en, this message translates to:
  /// **'Will play next: {title}'**
  String willPlayNextHit(Object title);

  /// No description provided for @loadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Loading \"{title}\"…'**
  String loadingTitle(Object title);

  /// No description provided for @inLibraryNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'In the Library online (not downloaded)'**
  String get inLibraryNotDownloaded;

  /// No description provided for @inLibraryOnline.
  ///
  /// In en, this message translates to:
  /// **'In the Library (online)'**
  String get inLibraryOnline;

  /// No description provided for @inLibrary.
  ///
  /// In en, this message translates to:
  /// **'In the Library'**
  String get inLibrary;

  /// No description provided for @alreadyInLibraryOnline.
  ///
  /// In en, this message translates to:
  /// **'The song is already in the Library (online).'**
  String get alreadyInLibraryOnline;

  /// No description provided for @alreadyInLibrary.
  ///
  /// In en, this message translates to:
  /// **'The song is already in the Library.'**
  String get alreadyInLibrary;

  /// No description provided for @addToLibraryNoDownload.
  ///
  /// In en, this message translates to:
  /// **'Add to Library (online, no download)'**
  String get addToLibraryNoDownload;

  /// No description provided for @addToAPlaylistOnline.
  ///
  /// In en, this message translates to:
  /// **'Add to a playlist… (online)'**
  String get addToAPlaylistOnline;

  /// No description provided for @addToNamedOnline.
  ///
  /// In en, this message translates to:
  /// **'Add to \"{name}\" (online)'**
  String addToNamedOnline(Object name);

  /// No description provided for @playlistGoneNamed.
  ///
  /// In en, this message translates to:
  /// **'The playlist \"{name}\" no longer exists.'**
  String playlistGoneNamed(Object name);

  /// No description provided for @addedHit.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\": {title}'**
  String addedHit(Object name, Object title);

  /// No description provided for @songInPlaylistNamed.
  ///
  /// In en, this message translates to:
  /// **'The song is already in the playlist \"{name}\".'**
  String songInPlaylistNamed(Object name);

  /// No description provided for @isOn.
  ///
  /// In en, this message translates to:
  /// **'It\'s in \"{name}\"'**
  String isOn(Object name);

  /// No description provided for @listenOnline.
  ///
  /// In en, this message translates to:
  /// **'Listen online'**
  String get listenOnline;

  /// No description provided for @addingPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get addingPlaylistTitle;

  /// No description provided for @choosePlaylistForClicks.
  ///
  /// In en, this message translates to:
  /// **'Choose a playlist: every song you click goes into it'**
  String get choosePlaylistForClicks;

  /// No description provided for @choosePlaylistTooltip.
  ///
  /// In en, this message translates to:
  /// **'The playlist buttons next to results (online and with download) then add straight to it'**
  String get choosePlaylistTooltip;

  /// No description provided for @addingToNamed.
  ///
  /// In en, this message translates to:
  /// **'Adding to playlist: {name}'**
  String addingToNamed(Object name);

  /// No description provided for @changePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Change playlist'**
  String get changePlaylist;

  /// No description provided for @stopAddingToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Don\'t add to a playlist'**
  String get stopAddingToPlaylist;

  /// No description provided for @willGoTo.
  ///
  /// In en, this message translates to:
  /// **'Will go to \"{name}\"'**
  String willGoTo(Object name);

  /// No description provided for @addToPlaylistDots.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist…'**
  String get addToPlaylistDots;

  /// No description provided for @downloadToPlaylistDots.
  ///
  /// In en, this message translates to:
  /// **'Download to playlist…'**
  String get downloadToPlaylistDots;

  /// No description provided for @addToNamed.
  ///
  /// In en, this message translates to:
  /// **'Add to \"{name}\"'**
  String addToNamed(Object name);

  /// No description provided for @downloadToNamed.
  ///
  /// In en, this message translates to:
  /// **'Download to \"{name}\"'**
  String downloadToNamed(Object name);

  /// No description provided for @downloadedInLibrary.
  ///
  /// In en, this message translates to:
  /// **'Downloaded, in the Library'**
  String get downloadedInLibrary;

  /// No description provided for @retryDownload.
  ///
  /// In en, this message translates to:
  /// **'Retry download ({error})'**
  String retryDownload(Object error);

  /// No description provided for @didNotWork.
  ///
  /// In en, this message translates to:
  /// **'it didn\'t work'**
  String get didNotWork;

  /// No description provided for @downloadOnlineOnly.
  ///
  /// In en, this message translates to:
  /// **'Download (online only now)'**
  String get downloadOnlineOnly;

  /// No description provided for @downloadToDevice.
  ///
  /// In en, this message translates to:
  /// **'Download to this device'**
  String get downloadToDevice;

  /// No description provided for @addAndDownload.
  ///
  /// In en, this message translates to:
  /// **'Add to Library and download'**
  String get addAndDownload;

  /// No description provided for @spotifyReading.
  ///
  /// In en, this message translates to:
  /// **'Reading from Spotify and searching YouTube Music…'**
  String get spotifyReading;

  /// No description provided for @spotifySong.
  ///
  /// In en, this message translates to:
  /// **'Song from Spotify'**
  String get spotifySong;

  /// No description provided for @isThisTheSong.
  ///
  /// In en, this message translates to:
  /// **'Is this the song? Choose the version to download:'**
  String get isThisTheSong;

  /// No description provided for @notOnYtMusic.
  ///
  /// In en, this message translates to:
  /// **'I didn\'t find this song on YouTube Music.'**
  String get notOnYtMusic;

  /// No description provided for @matchSure.
  ///
  /// In en, this message translates to:
  /// **'Sure match'**
  String get matchSure;

  /// No description provided for @matchPossible.
  ///
  /// In en, this message translates to:
  /// **'Possible match'**
  String get matchPossible;

  /// No description provided for @matchWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak match'**
  String get matchWeak;

  /// No description provided for @onlineOnly.
  ///
  /// In en, this message translates to:
  /// **'Searching and adding only work online.'**
  String get onlineOnly;

  /// No description provided for @serverRejectsDevice.
  ///
  /// In en, this message translates to:
  /// **'The server no longer accepts this device. Connect it again.'**
  String get serverRejectsDevice;

  /// No description provided for @connectToSearch.
  ///
  /// In en, this message translates to:
  /// **'To search and add music, connect this device to the server on your computer.'**
  String get connectToSearch;

  /// No description provided for @serverConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to the server.'**
  String get serverConnected;

  /// No description provided for @noServerOnThisPc.
  ///
  /// In en, this message translates to:
  /// **'I found no server on this computer. Is it running?'**
  String get noServerOnThisPc;

  /// No description provided for @scanInstructions.
  ///
  /// In en, this message translates to:
  /// **'On the computer open Looplane → Settings → \"Pair a phone\" and scan the code shown.'**
  String get scanInstructions;

  /// No description provided for @scanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scanQr;

  /// No description provided for @orTypeManually.
  ///
  /// In en, this message translates to:
  /// **'Or type it in'**
  String get orTypeManually;

  /// No description provided for @connectLocal.
  ///
  /// In en, this message translates to:
  /// **'Connect to the server on this computer'**
  String get connectLocal;

  /// No description provided for @serverAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddress;

  /// No description provided for @addressExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.20:5000'**
  String get addressExample;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @notLooplaneCode.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a Looplane code.'**
  String get notLooplaneCode;

  /// No description provided for @scanFromComputer.
  ///
  /// In en, this message translates to:
  /// **'Scan the code from the computer'**
  String get scanFromComputer;

  /// No description provided for @noCameraAccess.
  ///
  /// In en, this message translates to:
  /// **'Looplane has no access to the camera. Allow it in Android settings.'**
  String get noCameraAccess;

  /// No description provided for @cameraError.
  ///
  /// In en, this message translates to:
  /// **'The camera isn\'t working: {error}'**
  String cameraError(Object error);

  /// No description provided for @noLanAddress.
  ///
  /// In en, this message translates to:
  /// **'I found no address of this computer on the home network. Check that the server is running and the computer is connected.'**
  String get noLanAddress;

  /// No description provided for @onPhoneDo.
  ///
  /// In en, this message translates to:
  /// **'On the phone: Settings → Connect to server → Scan QR code.'**
  String get onPhoneDo;

  /// No description provided for @tailscaleAddress.
  ///
  /// In en, this message translates to:
  /// **'Address (Tailscale): {address}'**
  String tailscaleAddress(Object address);

  /// No description provided for @homeAddress.
  ///
  /// In en, this message translates to:
  /// **'Home address: {address}'**
  String homeAddress(Object address);

  /// No description provided for @awayAddress.
  ///
  /// In en, this message translates to:
  /// **'Away from home (Tailscale): {addresses}'**
  String awayAddress(Object addresses);

  /// No description provided for @noAwayAccess.
  ///
  /// In en, this message translates to:
  /// **'Away from home the phone won\'t reach the server. To make it work, install Tailscale (see the README) and pair the phone again.'**
  String get noAwayAccess;

  /// No description provided for @hideToken.
  ///
  /// In en, this message translates to:
  /// **'Hide token'**
  String get hideToken;

  /// No description provided for @showToken.
  ///
  /// In en, this message translates to:
  /// **'Show token'**
  String get showToken;

  /// No description provided for @copyToken.
  ///
  /// In en, this message translates to:
  /// **'Copy token'**
  String get copyToken;

  /// No description provided for @tokenCopied.
  ///
  /// In en, this message translates to:
  /// **'Token copied.'**
  String get tokenCopied;

  /// No description provided for @qrWarning.
  ///
  /// In en, this message translates to:
  /// **'The code gives full access to your music. Don\'t show it to others.'**
  String get qrWarning;

  /// No description provided for @downloadingSongsNumber.
  ///
  /// In en, this message translates to:
  /// **'Downloading {n, plural, one{1 song} other{{n} songs}}.'**
  String downloadingSongsNumber(int n);

  /// No description provided for @downloadingIntoPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Downloading {n, plural, one{1 song} other{{n} songs}}. The playlist \"{name}\" will fill up as the server downloads them.'**
  String downloadingIntoPlaylist(int n, Object name);

  /// No description provided for @chooseVersion.
  ///
  /// In en, this message translates to:
  /// **'Choose a version: {title}'**
  String chooseVersion(Object title);

  /// No description provided for @spotifyImport.
  ///
  /// In en, this message translates to:
  /// **'Import from Spotify'**
  String get spotifyImport;

  /// No description provided for @spotifyReadingList.
  ///
  /// In en, this message translates to:
  /// **'Reading the list of songs from Spotify…'**
  String get spotifyReadingList;

  /// No description provided for @createNamedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create the playlist \"{name}\"'**
  String createNamedPlaylist(Object name);

  /// No description provided for @downloadSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Download selected ({count})'**
  String downloadSelectedCount(Object count);

  /// No description provided for @albumWord.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get albumWord;

  /// No description provided for @playlistWord.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlistWord;

  /// No description provided for @searchingYtMusic.
  ///
  /// In en, this message translates to:
  /// **'Searching YouTube Music: {matched} of {total}…'**
  String searchingYtMusic(Object matched, Object total);

  /// No description provided for @matchedSummary.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 song} other{{n} songs}}. Sure matches are selected; check the rest.'**
  String matchedSummary(int n);

  /// No description provided for @notFoundYtMusic.
  ///
  /// In en, this message translates to:
  /// **'Not found on YouTube Music'**
  String get notFoundYtMusic;

  /// No description provided for @alreadyThere.
  ///
  /// In en, this message translates to:
  /// **'Already in the Library'**
  String get alreadyThere;

  /// No description provided for @otherVersion.
  ///
  /// In en, this message translates to:
  /// **'Other version'**
  String get otherVersion;

  /// No description provided for @timeByWeekday.
  ///
  /// In en, this message translates to:
  /// **'When you listen'**
  String get timeByWeekday;

  /// No description provided for @timeByWeekdayDetail.
  ///
  /// In en, this message translates to:
  /// **'Day of the week × hour, listening time'**
  String get timeByWeekdayDetail;

  /// No description provided for @noHistory.
  ///
  /// In en, this message translates to:
  /// **'There is no listening history yet.'**
  String get noHistory;

  /// No description provided for @noHistoryDetail.
  ///
  /// In en, this message translates to:
  /// **'Statistics appear once you listen to something on this device or on the phone.'**
  String get noHistoryDetail;

  /// No description provided for @noListening.
  ///
  /// In en, this message translates to:
  /// **'nothing played'**
  String get noListening;

  /// No description provided for @nothingThatDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing played that day.'**
  String get nothingThatDay;

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @hoursOfDay.
  ///
  /// In en, this message translates to:
  /// **'Hours of this day'**
  String get hoursOfDay;

  /// No description provided for @clickDay.
  ///
  /// In en, this message translates to:
  /// **'Click a day to see what played then'**
  String get clickDay;

  /// No description provided for @clickMonth.
  ///
  /// In en, this message translates to:
  /// **'Pick a month'**
  String get clickMonth;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @songsTab.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get songsTab;

  /// No description provided for @artistsTab.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get artistsTab;

  /// No description provided for @allTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get allTime;

  /// No description provided for @earlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get earlier;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @allArtists.
  ///
  /// In en, this message translates to:
  /// **'All artists'**
  String get allArtists;

  /// No description provided for @artistNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing by this artist played in this period.'**
  String get artistNothing;

  /// No description provided for @nothingCounted.
  ///
  /// In en, this message translates to:
  /// **'No song played longer than 30 s in this period, so nothing counts as a play.'**
  String get nothingCounted;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @playArtist.
  ///
  /// In en, this message translates to:
  /// **'Play the artist\'s songs'**
  String get playArtist;

  /// No description provided for @songDeleted.
  ///
  /// In en, this message translates to:
  /// **'Song deleted from the library'**
  String get songDeleted;

  /// No description provided for @playsLabel.
  ///
  /// In en, this message translates to:
  /// **'Songs played'**
  String get playsLabel;

  /// No description provided for @distinctSongs.
  ///
  /// In en, this message translates to:
  /// **'different: {count}'**
  String distinctSongs(Object count);

  /// No description provided for @librarySongs.
  ///
  /// In en, this message translates to:
  /// **'Songs in the library'**
  String get librarySongs;

  /// No description provided for @withAppFor.
  ///
  /// In en, this message translates to:
  /// **'With Looplane for'**
  String get withAppFor;

  /// No description provided for @elapsedAgo.
  ///
  /// In en, this message translates to:
  /// **'{time} ago'**
  String elapsedAgo(Object time);

  /// No description provided for @unknownDate.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get unknownDate;

  /// No description provided for @addedToLibraryLabel.
  ///
  /// In en, this message translates to:
  /// **'Added to the library'**
  String get addedToLibraryLabel;

  /// No description provided for @playsRow.
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get playsRow;

  /// No description provided for @lastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get lastPlayed;

  /// No description provided for @notYet.
  ///
  /// In en, this message translates to:
  /// **'not yet'**
  String get notYet;

  /// No description provided for @inPlaylists.
  ///
  /// In en, this message translates to:
  /// **'In playlists'**
  String get inPlaylists;

  /// No description provided for @addedValue.
  ///
  /// In en, this message translates to:
  /// **'added {date}'**
  String addedValue(Object date);

  /// No description provided for @towersFresh.
  ///
  /// In en, this message translates to:
  /// **'Fresh, checked a moment ago'**
  String get towersFresh;

  /// No description provided for @refreshingWiki.
  ///
  /// In en, this message translates to:
  /// **'Refreshing from the wiki… Come back in a few minutes.'**
  String get refreshingWiki;

  /// No description provided for @refreshFromWiki.
  ///
  /// In en, this message translates to:
  /// **'Refresh from the wiki'**
  String get refreshFromWiki;

  /// No description provided for @noTowers.
  ///
  /// In en, this message translates to:
  /// **'No towers copied from the wiki yet.'**
  String get noTowers;

  /// No description provided for @serverCopiesWiki.
  ///
  /// In en, this message translates to:
  /// **'The server copies the wiki in the background. Try again in a few minutes.'**
  String get serverCopiesWiki;

  /// No description provided for @towerOrSong.
  ///
  /// In en, this message translates to:
  /// **'Tower or song'**
  String get towerOrSong;

  /// No description provided for @towerSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type a tower name, acronym, artist or song.'**
  String get towerSearchPrompt;

  /// No description provided for @nothingInTowers.
  ///
  /// In en, this message translates to:
  /// **'Nothing found in the towers.'**
  String get nothingInTowers;

  /// No description provided for @towersHeader.
  ///
  /// In en, this message translates to:
  /// **'Towers'**
  String get towersHeader;

  /// No description provided for @musicInTowers.
  ///
  /// In en, this message translates to:
  /// **'Music in towers'**
  String get musicInTowers;

  /// No description provided for @towerMusic.
  ///
  /// In en, this message translates to:
  /// **'Tower music'**
  String get towerMusic;

  /// No description provided for @searchInTowers.
  ///
  /// In en, this message translates to:
  /// **'Search in towers'**
  String get searchInTowers;

  /// No description provided for @searchInTowersHint.
  ///
  /// In en, this message translates to:
  /// **'Tower names and floor music'**
  String get searchInTowersHint;

  /// No description provided for @towerCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} tower} other{{n} towers}}'**
  String towerCount(int n);

  /// No description provided for @noTowersCopied.
  ///
  /// In en, this message translates to:
  /// **'No towers copied from the wiki yet'**
  String get noTowersCopied;

  /// No description provided for @asOf.
  ///
  /// In en, this message translates to:
  /// **'as of {date}'**
  String asOf(Object date);

  /// No description provided for @mapView.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapView;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get listView;

  /// No description provided for @towerWord.
  ///
  /// In en, this message translates to:
  /// **'Tower'**
  String get towerWord;

  /// No description provided for @floorsUnknown.
  ///
  /// In en, this message translates to:
  /// **'{floors} floors'**
  String floorsUnknown(Object floors);

  /// No description provided for @ringSelect.
  ///
  /// In en, this message translates to:
  /// **' · ★ Ring Select'**
  String get ringSelect;

  /// No description provided for @noRealmBefore.
  ///
  /// In en, this message translates to:
  /// **'No realm before'**
  String get noRealmBefore;

  /// No description provided for @noRealmAfter.
  ///
  /// In en, this message translates to:
  /// **'No realm after'**
  String get noRealmAfter;

  /// No description provided for @backToRealm.
  ///
  /// In en, this message translates to:
  /// **'Back to {group} · {title}'**
  String backToRealm(Object group, Object title);

  /// No description provided for @onToRealm.
  ///
  /// In en, this message translates to:
  /// **'On to {group} · {title}'**
  String onToRealm(Object group, Object title);

  /// No description provided for @subrealm.
  ///
  /// In en, this message translates to:
  /// **'Subrealm: {title}'**
  String subrealm(Object title);

  /// No description provided for @songNotHere.
  ///
  /// In en, this message translates to:
  /// **'This song isn\'t on this device. Connect to the server to listen to it.'**
  String get songNotHere;

  /// No description provided for @playlistNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistNameHint;

  /// No description provided for @newPlaylistDots.
  ///
  /// In en, this message translates to:
  /// **'New playlist…'**
  String get newPlaylistDots;

  /// No description provided for @addCountToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add {count} to a playlist'**
  String addCountToPlaylist(Object count);

  /// No description provided for @createdPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Created \"{name}\" ({count}).'**
  String createdPlaylist(Object name, Object count);

  /// No description provided for @skippedAlready.
  ///
  /// In en, this message translates to:
  /// **' Skipped {count}: already there.'**
  String skippedAlready(Object count);

  /// No description provided for @addedCountTo.
  ///
  /// In en, this message translates to:
  /// **'Added {count} to \"{name}\".{skipped}'**
  String addedCountTo(Object count, Object name, Object skipped);

  /// No description provided for @songAlreadyOn.
  ///
  /// In en, this message translates to:
  /// **'The song is already in the playlist \"{name}\".'**
  String songAlreadyOn(Object name);

  /// No description provided for @allAlreadyOn.
  ///
  /// In en, this message translates to:
  /// **'All of them are already in \"{name}\".'**
  String allAlreadyOn(Object name);

  /// No description provided for @deleteFromLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete from the library?'**
  String get deleteFromLibraryTitle;

  /// No description provided for @deleteFromLibraryText.
  ///
  /// In en, this message translates to:
  /// **'{what} will disappear from the server, all devices and all playlists. This can\'t be undone, but you can download it again later.'**
  String deleteFromLibraryText(Object what);

  /// No description provided for @deleteCount.
  ///
  /// In en, this message translates to:
  /// **'Delete {count}'**
  String deleteCount(Object count);

  /// No description provided for @serverWillLearn.
  ///
  /// In en, this message translates to:
  /// **' The server will learn about it once connected.'**
  String get serverWillLearn;

  /// No description provided for @deletedWhat.
  ///
  /// In en, this message translates to:
  /// **'Deleted: {what}.{note}'**
  String deletedWhat(Object what, Object note);

  /// No description provided for @willPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Will play next: {what}'**
  String willPlayNext(Object what);

  /// No description provided for @addedToQueue.
  ///
  /// In en, this message translates to:
  /// **'Added to the queue: {what}'**
  String addedToQueue(Object what);

  /// No description provided for @addedToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Added to Favorites: {what}'**
  String addedToFavorites(Object what);

  /// No description provided for @removedFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Removed from Favorites: {what}'**
  String removedFromFavorites(Object what);

  /// No description provided for @downloadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloading \"{title}\"…'**
  String downloadingTitle(Object title);

  /// No description provided for @similarRadio.
  ///
  /// In en, this message translates to:
  /// **'Similar songs (radio)'**
  String get similarRadio;

  /// No description provided for @songStats.
  ///
  /// In en, this message translates to:
  /// **'Song statistics'**
  String get songStats;

  /// No description provided for @onlineOnlyNow.
  ///
  /// In en, this message translates to:
  /// **'Online only for now'**
  String get onlineOnlyNow;

  /// No description provided for @removeFromThisPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from this playlist'**
  String get removeFromThisPlaylist;

  /// No description provided for @onlineSong.
  ///
  /// In en, this message translates to:
  /// **'Online song: not downloaded, the server streams it from the internet when you listen'**
  String get onlineSong;

  /// No description provided for @notOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Not on this device (plays from the server)'**
  String get notOnDevice;

  /// No description provided for @selectedColon.
  ///
  /// In en, this message translates to:
  /// **'Selected: {count}'**
  String selectedColon(Object count);

  /// No description provided for @playShuffled.
  ///
  /// In en, this message translates to:
  /// **'Play shuffled'**
  String get playShuffled;

  /// No description provided for @playNextMany.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playNextMany;

  /// No description provided for @refreshSyncServer.
  ///
  /// In en, this message translates to:
  /// **'Refresh (sync with the server)'**
  String get refreshSyncServer;

  /// No description provided for @offlineShowing.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. Showing what\'s on this device.'**
  String get offlineShowing;

  /// No description provided for @wholePlaylistHere.
  ///
  /// In en, this message translates to:
  /// **'The whole playlist is on this device'**
  String get wholePlaylistHere;

  /// No description provided for @downloadingFiles.
  ///
  /// In en, this message translates to:
  /// **'Downloading files…'**
  String get downloadingFiles;

  /// No description provided for @downloadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Download the whole playlist (missing: {count}, {size})'**
  String downloadPlaylist(Object count, Object size);

  /// No description provided for @willDownloadLater.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. I\'ll download \"{name}\" when it\'s back.'**
  String willDownloadLater(Object name);

  /// No description provided for @downloadingNamed.
  ///
  /// In en, this message translates to:
  /// **'Downloading \"{name}\": {what}.'**
  String downloadingNamed(Object name, Object what);

  /// No description provided for @willDownloadWifi.
  ///
  /// In en, this message translates to:
  /// **'I\'ll download \"{name}\" on Wi-⁠Fi (Settings has downloading on Wi-⁠Fi only).'**
  String willDownloadWifi(Object name);

  /// No description provided for @addToNamedTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to \"{title}\"'**
  String addToNamedTitle(Object title);

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @addCount.
  ///
  /// In en, this message translates to:
  /// **'Add {count}'**
  String addCount(Object count);

  /// No description provided for @selectAllCount.
  ///
  /// In en, this message translates to:
  /// **'Select all ({count})'**
  String selectAllCount(Object count);

  /// No description provided for @selectAllFound.
  ///
  /// In en, this message translates to:
  /// **'Select all found ({count})'**
  String selectAllFound(Object count);

  /// No description provided for @alreadyOnPlaylist.
  ///
  /// In en, this message translates to:
  /// **'already in the playlist'**
  String get alreadyOnPlaylist;

  /// No description provided for @addCountSongs.
  ///
  /// In en, this message translates to:
  /// **'Add {count}'**
  String addCountSongs(Object count);

  /// No description provided for @changingNeedsServer.
  ///
  /// In en, this message translates to:
  /// **'Changing a song needs a connection to the server.'**
  String get changingNeedsServer;

  /// No description provided for @foundASong.
  ///
  /// In en, this message translates to:
  /// **'Found a song'**
  String get foundASong;

  /// No description provided for @foundOf.
  ///
  /// In en, this message translates to:
  /// **'Found {found} of {asked}'**
  String foundOf(Object found, Object asked);

  /// No description provided for @searchMyselfButton.
  ///
  /// In en, this message translates to:
  /// **'Search myself'**
  String get searchMyselfButton;

  /// No description provided for @loadingPreview.
  ///
  /// In en, this message translates to:
  /// **'Loading \"{title}\"…'**
  String loadingPreview(Object title);

  /// No description provided for @playlistWithSongs.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\": {count}'**
  String playlistWithSongs(Object name, Object count);

  /// No description provided for @playlistSongsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 song} other{{n} songs}}'**
  String playlistSongsCount(int n);

  /// No description provided for @addSongsToPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Add 1 song to a playlist} other{Add {n} songs to a playlist}}'**
  String addSongsToPlaylistTitle(int n);

  /// No description provided for @addingSongsTo.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Adding 1 song to \"{name}\"} other{Adding {n} songs to \"{name}\"}}'**
  String addingSongsTo(int n, Object name);

  /// No description provided for @downloadHitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Download {n, plural, one{1 song} other{{n} songs}}{size}?'**
  String downloadHitsTitle(int n, Object size);

  /// No description provided for @aboutMb.
  ///
  /// In en, this message translates to:
  /// **' (about {mb} MB)'**
  String aboutMb(Object mb);

  /// No description provided for @findThem.
  ///
  /// In en, this message translates to:
  /// **'Find them'**
  String get findThem;

  /// No description provided for @couldNotFindSongs.
  ///
  /// In en, this message translates to:
  /// **'Could not find these songs.'**
  String get couldNotFindSongs;

  /// No description provided for @inTowersTitle.
  ///
  /// In en, this message translates to:
  /// **'In towers · {title}'**
  String inTowersTitle(Object title);

  /// No description provided for @playsInNoTower.
  ///
  /// In en, this message translates to:
  /// **'This song plays in no tower.'**
  String get playsInNoTower;

  /// No description provided for @inTowersCount.
  ///
  /// In en, this message translates to:
  /// **'In towers: {count}'**
  String inTowersCount(Object count);

  /// No description provided for @songsPicked.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} song picked} other{{n} songs picked}}'**
  String songsPicked(int n);

  /// No description provided for @changeTheSong.
  ///
  /// In en, this message translates to:
  /// **'Change the song'**
  String get changeTheSong;

  /// No description provided for @pickerHint.
  ///
  /// In en, this message translates to:
  /// **'Artist - title, or a YouTube link'**
  String get pickerHint;

  /// No description provided for @towerSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String towerSearchFailed(Object error);

  /// No description provided for @builtBy.
  ///
  /// In en, this message translates to:
  /// **'Built by {names}'**
  String builtBy(Object names);

  /// No description provided for @pageGone.
  ///
  /// In en, this message translates to:
  /// **'This page is gone from the wiki.'**
  String get pageGone;

  /// No description provided for @noTowerMusic.
  ///
  /// In en, this message translates to:
  /// **'The wiki lists no music for this tower.'**
  String get noTowerMusic;

  /// No description provided for @earlierMusicSongs.
  ///
  /// In en, this message translates to:
  /// **'Earlier music ({section} · {n, plural, one{{n} song} other{{n} songs}})'**
  String earlierMusicSongs(Object section, int n);

  /// No description provided for @notesWord.
  ///
  /// In en, this message translates to:
  /// **'notes'**
  String get notesWord;

  /// No description provided for @linkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'the wiki link is unavailable'**
  String get linkUnavailable;

  /// No description provided for @linkDead.
  ///
  /// In en, this message translates to:
  /// **'the wiki link no longer works'**
  String get linkDead;

  /// No description provided for @linkNone.
  ///
  /// In en, this message translates to:
  /// **'no link on the wiki'**
  String get linkNone;

  /// No description provided for @wikiUnknownSong.
  ///
  /// In en, this message translates to:
  /// **'The wiki does not know this song yet.'**
  String get wikiUnknownSong;

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the history from the wiki. Try again later.'**
  String get historyLoadFailed;

  /// No description provided for @readingHistory.
  ///
  /// In en, this message translates to:
  /// **'Reading the page history…'**
  String get readingHistory;

  /// No description provided for @versionsRead.
  ///
  /// In en, this message translates to:
  /// **'{count} page versions read'**
  String versionsRead(Object count);

  /// No description provided for @historySlow.
  ///
  /// In en, this message translates to:
  /// **'Long pages can take a minute.'**
  String get historySlow;

  /// No description provided for @noHistoryMusic.
  ///
  /// In en, this message translates to:
  /// **'The page history has no floor music.'**
  String get noHistoryMusic;

  /// No description provided for @musicHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Music history · {title}'**
  String musicHistoryTitle(Object title);

  /// No description provided for @towerListenOnline.
  ///
  /// In en, this message translates to:
  /// **'Listen online'**
  String get towerListenOnline;

  /// No description provided for @notFromWiki.
  ///
  /// In en, this message translates to:
  /// **'Not from the wiki: found by searching YouTube'**
  String get notFromWiki;

  /// No description provided for @notFromWikiShort.
  ///
  /// In en, this message translates to:
  /// **'YouTube · not from the wiki'**
  String get notFromWikiShort;

  /// No description provided for @noWikiMusic.
  ///
  /// In en, this message translates to:
  /// **'no music on the wiki'**
  String get noWikiMusic;

  /// No description provided for @goneFromWiki.
  ///
  /// In en, this message translates to:
  /// **'gone from the wiki'**
  String get goneFromWiki;

  /// No description provided for @monthAbbr.
  ///
  /// In en, this message translates to:
  /// **'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec'**
  String get monthAbbr;

  /// No description provided for @shortDateFormat.
  ///
  /// In en, this message translates to:
  /// **'{month} {day}, {year}'**
  String shortDateFormat(Object month, int day, int year);

  /// No description provided for @otherMusicNarrow.
  ///
  /// In en, this message translates to:
  /// **'Other music ({count})'**
  String otherMusicNarrow(Object count);

  /// No description provided for @otherMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'Other music · {count}'**
  String otherMusicTitle(Object count);

  /// No description provided for @towerMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get towerMore;

  /// No description provided for @floorOne.
  ///
  /// In en, this message translates to:
  /// **'Floor {floor}'**
  String floorOne(Object floor);

  /// No description provided for @floorRange.
  ///
  /// In en, this message translates to:
  /// **'Floors {from}–{to}'**
  String floorRange(Object from, Object to);

  /// No description provided for @floorsMore.
  ///
  /// In en, this message translates to:
  /// **'{floors} · {count} more'**
  String floorsMore(Object floors, Object count);

  /// No description provided for @noSongOn.
  ///
  /// In en, this message translates to:
  /// **'{label} · no song'**
  String noSongOn(Object label);

  /// No description provided for @picked.
  ///
  /// In en, this message translates to:
  /// **'Picked'**
  String get picked;

  /// No description provided for @pick.
  ///
  /// In en, this message translates to:
  /// **'Pick'**
  String get pick;

  /// No description provided for @moreFloorSongs.
  ///
  /// In en, this message translates to:
  /// **'More songs from this floor'**
  String get moreFloorSongs;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied: {uri}'**
  String linkCopied(Object uri);

  /// No description provided for @openOnWiki.
  ///
  /// In en, this message translates to:
  /// **'Open on the wiki'**
  String get openOnWiki;

  /// No description provided for @lobbyMusic.
  ///
  /// In en, this message translates to:
  /// **'Lobby & winroom music'**
  String get lobbyMusic;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get sortArtist;

  /// No description provided for @sortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get sortRecent;

  /// No description provided for @sortDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sortDuration;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @statsYears.
  ///
  /// In en, this message translates to:
  /// **'Years'**
  String get statsYears;

  /// No description provided for @statsMonths.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get statsMonths;

  /// No description provided for @statsWeeks.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get statsWeeks;

  /// No description provided for @statsDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get statsDays;

  /// No description provided for @statsHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get statsHours;

  /// No description provided for @unknownArtist.
  ///
  /// In en, this message translates to:
  /// **'Unknown artist'**
  String get unknownArtist;

  /// No description provided for @monthNames.
  ///
  /// In en, this message translates to:
  /// **'January,February,March,April,May,June,July,August,September,October,November,December'**
  String get monthNames;

  /// No description provided for @monthNamesInDate.
  ///
  /// In en, this message translates to:
  /// **'January,February,March,April,May,June,July,August,September,October,November,December'**
  String get monthNamesInDate;

  /// No description provided for @weekdayShort.
  ///
  /// In en, this message translates to:
  /// **'Mon,Tue,Wed,Thu,Fri,Sat,Sun'**
  String get weekdayShort;

  /// No description provided for @weekdayNames.
  ///
  /// In en, this message translates to:
  /// **'Monday,Tuesday,Wednesday,Thursday,Friday,Saturday,Sunday'**
  String get weekdayNames;

  /// No description provided for @monthShort.
  ///
  /// In en, this message translates to:
  /// **'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec'**
  String get monthShort;

  /// No description provided for @dateLong.
  ///
  /// In en, this message translates to:
  /// **'{month} {day}, {year}'**
  String dateLong(int day, Object month, int year);

  /// No description provided for @dayAndMonth.
  ///
  /// In en, this message translates to:
  /// **'{month} {day}'**
  String dayAndMonth(int day, Object month);

  /// No description provided for @weekInMonth.
  ///
  /// In en, this message translates to:
  /// **'{month} {from}–{to}, {year}'**
  String weekInMonth(int from, int to, Object month, int year);

  /// No description provided for @weekAcrossMonths.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String weekAcrossMonths(Object start, Object end);

  /// No description provided for @elapsedYears.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 year} other{{n} years}}'**
  String elapsedYears(int n);

  /// No description provided for @elapsedMonths.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 month} other{{n} months}}'**
  String elapsedMonths(int n);

  /// No description provided for @elapsedDays.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 day} other{{n} days}}'**
  String elapsedDays(int n);

  /// No description provided for @skippedFloors.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Skipped 1 floor without a link} other{Skipped {n} floors without a link}}'**
  String skippedFloors(int n);

  /// No description provided for @floorsInTowers.
  ///
  /// In en, this message translates to:
  /// **'{floors, plural, one{1 floor} other{{floors} floors}} in {towers, plural, one{1 tower} other{{towers} towers}}'**
  String floorsInTowers(int floors, int towers);

  /// No description provided for @sectionAlternative.
  ///
  /// In en, this message translates to:
  /// **'Alternative'**
  String get sectionAlternative;

  /// No description provided for @sectionTemporarily.
  ///
  /// In en, this message translates to:
  /// **'Temporarily'**
  String get sectionTemporarily;

  /// No description provided for @sectionPreviously.
  ///
  /// In en, this message translates to:
  /// **'Previously'**
  String get sectionPreviously;

  /// No description provided for @areaTag.
  ///
  /// In en, this message translates to:
  /// **'Area {number}'**
  String areaTag(int number);

  /// No description provided for @hintEtoh.
  ///
  /// In en, this message translates to:
  /// **'Every tower of a realm but its citadels stands on its strip. Tap a realm.'**
  String get hintEtoh;

  /// No description provided for @hintTea.
  ///
  /// In en, this message translates to:
  /// **'Every tower of an area but its citadels and obelisks stands on its strip. Tap an area.'**
  String get hintTea;

  /// No description provided for @devVersion.
  ///
  /// In en, this message translates to:
  /// **'development version'**
  String get devVersion;

  /// No description provided for @dlStarting.
  ///
  /// In en, this message translates to:
  /// **'Sending to the server…'**
  String get dlStarting;

  /// No description provided for @dlQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued on the server'**
  String get dlQueued;

  /// No description provided for @dlServer.
  ///
  /// In en, this message translates to:
  /// **'Server downloading {percent}%'**
  String dlServer(int percent);

  /// No description provided for @dlConverting.
  ///
  /// In en, this message translates to:
  /// **'Server preparing MP3 {percent}%'**
  String dlConverting(int percent);

  /// No description provided for @dlToDevice.
  ///
  /// In en, this message translates to:
  /// **'Sending to this device {percent}%'**
  String dlToDevice(int percent);

  /// No description provided for @dlDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get dlDone;

  /// No description provided for @dlFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get dlFailed;

  /// No description provided for @dlCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the song.'**
  String get dlCouldNot;

  /// No description provided for @dlSummary.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Downloading 1 song} other{Downloading {n} songs}}'**
  String dlSummary(int n);

  /// No description provided for @dlSummaryQueued.
  ///
  /// In en, this message translates to:
  /// **' ({n} queued)'**
  String dlSummaryQueued(int n);

  /// No description provided for @dlSummaryFailed.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 failed} other{{n} failed}}'**
  String dlSummaryFailed(int n);

  /// No description provided for @dlAddedOnline.
  ///
  /// In en, this message translates to:
  /// **'Added to the Library (online): {what}'**
  String dlAddedOnline(Object what);

  /// No description provided for @dlAddedOnlineGone.
  ///
  /// In en, this message translates to:
  /// **'Added to the Library (online): {what}. The playlist \"{name}\" no longer exists.'**
  String dlAddedOnlineGone(Object what, Object name);

  /// No description provided for @dlAddedToOnline.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\" (online): {what}'**
  String dlAddedToOnline(Object name, Object what);

  /// No description provided for @dlAddedGone.
  ///
  /// In en, this message translates to:
  /// **'Added to the Library: {title}. The playlist \"{name}\" no longer exists.'**
  String dlAddedGone(Object title, Object name);

  /// No description provided for @dlAddedTo.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\": {title}'**
  String dlAddedTo(Object name, Object title);

  /// No description provided for @dlSongAlready.
  ///
  /// In en, this message translates to:
  /// **'The song is already in the playlist \"{name}\": {title}'**
  String dlSongAlready(Object name, Object title);

  /// No description provided for @dlAddedLibrary.
  ///
  /// In en, this message translates to:
  /// **'Added to the Library: {title}'**
  String dlAddedLibrary(Object title);

  /// No description provided for @errNoSpace.
  ///
  /// In en, this message translates to:
  /// **'The device is out of space.'**
  String get errNoSpace;

  /// No description provided for @errWrite.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the file on the device.'**
  String get errWrite;

  /// No description provided for @errBadResponse.
  ///
  /// In en, this message translates to:
  /// **'The server answered in a way the app doesn\'t understand. Update the server and the app.'**
  String get errBadResponse;

  /// No description provided for @errGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errGeneric;

  /// No description provided for @errConflict.
  ///
  /// In en, this message translates to:
  /// **'The server has a newer version of this playlist.'**
  String get errConflict;

  /// No description provided for @errToken.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t accept the token. Pair the device again.'**
  String get errToken;

  /// No description provided for @errStatus.
  ///
  /// In en, this message translates to:
  /// **'The server returned an error ({code}).'**
  String errStatus(int code);

  /// No description provided for @errFileStatus.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get the file from the server ({code}).'**
  String errFileStatus(int code);

  /// No description provided for @errIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The file arrived incomplete. Try again.'**
  String get errIncomplete;

  /// No description provided for @errChecksum.
  ///
  /// In en, this message translates to:
  /// **'The file arrived damaged (the checksum doesn\'t match).'**
  String get errChecksum;

  /// No description provided for @badAddress.
  ///
  /// In en, this message translates to:
  /// **'Invalid server address.'**
  String get badAddress;

  /// No description provided for @enterToken.
  ///
  /// In en, this message translates to:
  /// **'Enter the token.'**
  String get enterToken;

  /// No description provided for @otherProgram.
  ///
  /// In en, this message translates to:
  /// **'Another program is running at this address, not the Looplane server.'**
  String get otherProgram;

  /// No description provided for @tokenWrong.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the token. Check that it\'s copied exactly.'**
  String get tokenWrong;

  /// No description provided for @cannotConnect.
  ///
  /// In en, this message translates to:
  /// **'I can\'t connect to {url}. Check that the phone is on the same network as the computer and that the server is running.'**
  String cannotConnect(Object url);

  /// No description provided for @copyName.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String copyName(Object name);

  /// No description provided for @sharedFolderKeeps.
  ///
  /// In en, this message translates to:
  /// **'On this computer the files are in the server\'s folder, so they stay.'**
  String get sharedFolderKeeps;

  /// No description provided for @keepsWholeLibrary.
  ///
  /// In en, this message translates to:
  /// **'This device keeps the whole Library. To free up space, choose syncing only selected playlists in Settings.'**
  String get keepsWholeLibrary;

  /// No description provided for @syncConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get syncConnecting;

  /// No description provided for @syncSending.
  ///
  /// In en, this message translates to:
  /// **'Sending changes'**
  String get syncSending;

  /// No description provided for @syncReceiving.
  ///
  /// In en, this message translates to:
  /// **'Getting changes'**
  String get syncReceiving;

  /// No description provided for @syncFiles.
  ///
  /// In en, this message translates to:
  /// **'Downloading files'**
  String get syncFiles;

  /// No description provided for @syncProgressLine.
  ///
  /// In en, this message translates to:
  /// **'{phase}: {done} of {total} ({current})'**
  String syncProgressLine(Object phase, int done, int total, Object current);

  /// No description provided for @logRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from the library: {title}'**
  String logRemoved(Object title);

  /// No description provided for @logSynced.
  ///
  /// In en, this message translates to:
  /// **'Sync: downloaded {count} files.'**
  String logSynced(Object count);

  /// No description provided for @logSyncedFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync: downloaded {count} files, failed: {failed}.'**
  String logSyncedFailed(Object count, Object failed);

  /// No description provided for @logSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed: {error}'**
  String logSyncFailed(Object error);

  /// No description provided for @logServerNewer.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\": the server had a newer change from another device; the server\'s version stays.'**
  String logServerNewer(Object name);

  /// No description provided for @logSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send a change ({kind}): {message}'**
  String logSendFailed(Object kind, Object message);

  /// No description provided for @logReplaced.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\": a newer change from another device replaced the change from this device.'**
  String logReplaced(Object name);

  /// No description provided for @addToPlaylistAction.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get addToPlaylistAction;

  /// No description provided for @noListeningYear.
  ///
  /// In en, this message translates to:
  /// **' · most of the year'**
  String get noListeningYear;

  /// No description provided for @earlierMark.
  ///
  /// In en, this message translates to:
  /// **'(earlier)'**
  String get earlierMark;

  /// No description provided for @dayMonthNumeric.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day}'**
  String dayMonthNumeric(Object day, Object month);

  /// No description provided for @dateNumeric.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day}/{year}'**
  String dateNumeric(Object day, Object month, Object year);

  /// No description provided for @towerPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get towerPause;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @tutorialNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tutorialNext;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @howToUse.
  ///
  /// In en, this message translates to:
  /// **'How to use Looplane'**
  String get howToUse;

  /// No description provided for @tutorialTickHint.
  ///
  /// In en, this message translates to:
  /// **'Tick each point to continue.'**
  String get tutorialTickHint;

  /// No description provided for @tutorialBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get tutorialBack;

  /// No description provided for @tutorialCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get tutorialCopy;

  /// No description provided for @tutorialCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get tutorialCopied;

  /// No description provided for @tutorialSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up the server on your computer'**
  String get tutorialSetupTitle;

  /// No description provided for @setupUnpack.
  ///
  /// In en, this message translates to:
  /// **'Unpack the server folder'**
  String get setupUnpack;

  /// No description provided for @setupUnpackBody.
  ///
  /// In en, this message translates to:
  /// **'Unzip Looplane-Server to a place where it can stay, for example C:\\Looplane-Server. Don’t move it later.'**
  String get setupUnpackBody;

  /// No description provided for @setupInstall.
  ///
  /// In en, this message translates to:
  /// **'Install Python and ffmpeg'**
  String get setupInstall;

  /// No description provided for @setupInstallBody.
  ///
  /// In en, this message translates to:
  /// **'Press the Windows key, open Terminal, run both lines one at a time, then close it. Already installed? Just tick.'**
  String get setupInstallBody;

  /// No description provided for @setupRun.
  ///
  /// In en, this message translates to:
  /// **'Run the setup script'**
  String get setupRun;

  /// No description provided for @setupRunBody.
  ///
  /// In en, this message translates to:
  /// **'In the server folder, right-click → Open in Terminal, then run this. It downloads the server’s libraries and makes the server start whenever you sign in.'**
  String get setupRunBody;

  /// No description provided for @setupFirewall.
  ///
  /// In en, this message translates to:
  /// **'Allow it on your home network'**
  String get setupFirewall;

  /// No description provided for @setupFirewallBody.
  ///
  /// In en, this message translates to:
  /// **'If Windows Firewall asks about pythonw.exe, allow private networks only, not public ones.'**
  String get setupFirewallBody;

  /// No description provided for @setupCheck.
  ///
  /// In en, this message translates to:
  /// **'Check that it answers'**
  String get setupCheck;

  /// No description provided for @setupCheckBody.
  ///
  /// In en, this message translates to:
  /// **'Open this address in a browser on the computer. You should see \"status\":\"ok\".'**
  String get setupCheckBody;

  /// No description provided for @tutorialConnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect your devices'**
  String get tutorialConnectTitle;

  /// No description provided for @connectWifi.
  ///
  /// In en, this message translates to:
  /// **'Phone on the same Wi-⁠Fi'**
  String get connectWifi;

  /// No description provided for @connectWifiBody.
  ///
  /// In en, this message translates to:
  /// **'Put the phone on the same Wi-⁠Fi as the computer.'**
  String get connectWifiBody;

  /// No description provided for @connectShow.
  ///
  /// In en, this message translates to:
  /// **'Show the code'**
  String get connectShow;

  /// No description provided for @connectShowBody.
  ///
  /// In en, this message translates to:
  /// **'On the computer: Settings → Pair a phone. Show the code to nobody else: it opens your library.'**
  String get connectShowBody;

  /// No description provided for @connectScan.
  ///
  /// In en, this message translates to:
  /// **'Scan it with the phone'**
  String get connectScan;

  /// No description provided for @connectScanBody.
  ///
  /// In en, this message translates to:
  /// **'On the phone: Settings → Connect to server → Scan QR code.'**
  String get connectScanBody;

  /// No description provided for @welcomeTagline.
  ///
  /// In en, this message translates to:
  /// **'Your music on your own computer, and on every device you use.'**
  String get welcomeTagline;

  /// No description provided for @setupLead.
  ///
  /// In en, this message translates to:
  /// **'Looplane keeps your music on your own computer. Set it up once; it takes about five minutes.'**
  String get setupLead;

  /// No description provided for @connectLead.
  ///
  /// In en, this message translates to:
  /// **'On the computer there is nothing to do: the app finds the server by itself. On a phone:'**
  String get connectLead;

  /// No description provided for @serverGuide.
  ///
  /// In en, this message translates to:
  /// **'Server setup guide'**
  String get serverGuide;

  /// No description provided for @tourTapHint.
  ///
  /// In en, this message translates to:
  /// **'Press the highlighted button'**
  String get tourTapHint;

  /// No description provided for @tourDone.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get tourDone;

  /// No description provided for @tourDiscoverTap.
  ///
  /// In en, this message translates to:
  /// **'Open Discover: this is where you find new music.'**
  String get tourDiscoverTap;

  /// No description provided for @tourDiscoverSearch.
  ///
  /// In en, this message translates to:
  /// **'Type a title or an artist, or paste a link from YouTube, SoundCloud or Spotify. Download a song to keep it on this device, or add it online to listen without downloading.'**
  String get tourDiscoverSearch;

  /// No description provided for @tourTowers.
  ///
  /// In en, this message translates to:
  /// **'Tower music: the songs of every floor in EToH and TEA. Play a whole tower, or make a playlist from it.'**
  String get tourTowers;

  /// No description provided for @tourLibraryTap.
  ///
  /// In en, this message translates to:
  /// **'Now open Library.'**
  String get tourLibraryTap;

  /// No description provided for @tourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Everything you add lands here. This button picks several songs at once, to add them to a playlist; the heart on a song adds it to Favorites.'**
  String get tourLibrary;

  /// No description provided for @tourPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Your playlists and Favorites live in Playlists.'**
  String get tourPlaylists;

  /// No description provided for @tourSettingsTap.
  ///
  /// In en, this message translates to:
  /// **'Last stop: open Settings.'**
  String get tourSettingsTap;

  /// No description provided for @tourServer.
  ///
  /// In en, this message translates to:
  /// **'Connect this device to the server here. On a phone, scan the QR code that the computer shows under Pair a phone.'**
  String get tourServer;

  /// No description provided for @tourGuide.
  ///
  /// In en, this message translates to:
  /// **'Change the look and the language, and open this guide again here. New versions appear further down, under App version.'**
  String get tourGuide;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @appearanceTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get appearanceTheme;

  /// No description provided for @themeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get themeNight;

  /// No description provided for @appearanceBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get appearanceBackground;

  /// No description provided for @gradientPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get gradientPlain;

  /// No description provided for @appearanceStrength.
  ///
  /// In en, this message translates to:
  /// **'Gradient strength'**
  String get appearanceStrength;

  /// No description provided for @strengthSubtle.
  ///
  /// In en, this message translates to:
  /// **'Subtle'**
  String get strengthSubtle;

  /// No description provided for @strengthBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get strengthBalanced;

  /// No description provided for @strengthVivid.
  ///
  /// In en, this message translates to:
  /// **'Vivid'**
  String get strengthVivid;

  /// No description provided for @appearanceAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get appearanceAccent;

  /// No description provided for @accentGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get accentGreen;

  /// No description provided for @accentTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get accentTeal;

  /// No description provided for @accentLime.
  ///
  /// In en, this message translates to:
  /// **'Lime'**
  String get accentLime;

  /// No description provided for @accentBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get accentBlue;

  /// No description provided for @accentIndigo.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get accentIndigo;

  /// No description provided for @accentViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get accentViolet;

  /// No description provided for @accentFuchsia.
  ///
  /// In en, this message translates to:
  /// **'Fuchsia'**
  String get accentFuchsia;

  /// No description provided for @accentPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get accentPink;

  /// No description provided for @accentRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get accentRose;

  /// No description provided for @accentGold.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get accentGold;

  /// No description provided for @appearanceTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get appearanceTextSize;

  /// No description provided for @textSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get textSmall;

  /// No description provided for @textDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get textDefault;

  /// No description provided for @textLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get textLarge;

  /// No description provided for @textLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger'**
  String get textLarger;

  /// No description provided for @appearanceCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact lists'**
  String get appearanceCompact;

  /// No description provided for @appearanceCompactHint.
  ///
  /// In en, this message translates to:
  /// **'More songs fit on the screen.'**
  String get appearanceCompactHint;

  /// No description provided for @appearanceReset.
  ///
  /// In en, this message translates to:
  /// **'Back to default'**
  String get appearanceReset;

  /// No description provided for @appearancePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get appearancePreview;

  /// No description provided for @appearancePlayerBar.
  ///
  /// In en, this message translates to:
  /// **'Player bar'**
  String get appearancePlayerBar;

  /// No description provided for @playerBarCover.
  ///
  /// In en, this message translates to:
  /// **'Song cover'**
  String get playerBarCover;

  /// No description provided for @playerBarClear.
  ///
  /// In en, this message translates to:
  /// **'See-through'**
  String get playerBarClear;

  /// No description provided for @playerBarPage.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get playerBarPage;

  /// No description provided for @playerBarBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get playerBarBlack;

  /// No description provided for @playerBarAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get playerBarAccent;

  /// No description provided for @appearanceTiles.
  ///
  /// In en, this message translates to:
  /// **'Tiles'**
  String get appearanceTiles;

  /// No description provided for @appearanceTilesHint.
  ///
  /// In en, this message translates to:
  /// **'How much of the background shows through tiles, fields and bars'**
  String get appearanceTilesHint;

  /// No description provided for @tilesSeeThrough.
  ///
  /// In en, this message translates to:
  /// **'{percent}% see-through'**
  String tilesSeeThrough(int percent);

  /// No description provided for @appearanceFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get appearanceFont;

  /// No description provided for @fontSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get fontSystem;

  /// No description provided for @themeGlass.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get themeGlass;

  /// No description provided for @playlistCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 playlist} other{{n} playlists}}'**
  String playlistCount(int n);

  /// No description provided for @dragToReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to change the order'**
  String get dragToReorder;

  /// No description provided for @orderDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get orderDone;

  /// No description provided for @editPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editPlaylist;

  /// No description provided for @editPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'Tap − to remove a song; drag its grip, or hold it, to move it.'**
  String get editPlaylistHint;

  /// No description provided for @navStatsTab.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get navStatsTab;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @removeFromQueue.
  ///
  /// In en, this message translates to:
  /// **'Remove from the queue'**
  String get removeFromQueue;

  /// No description provided for @keyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get keyboardShortcuts;

  /// No description provided for @keyPlayPause.
  ///
  /// In en, this message translates to:
  /// **'Play or pause'**
  String get keyPlayPause;

  /// No description provided for @keyNextPrev.
  ///
  /// In en, this message translates to:
  /// **'Next or previous song'**
  String get keyNextPrev;

  /// No description provided for @keyVolume.
  ///
  /// In en, this message translates to:
  /// **'Louder or quieter'**
  String get keyVolume;

  /// No description provided for @keySearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get keySearch;

  /// No description provided for @keyFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add the playing song to Favorites, or take it out'**
  String get keyFavorite;

  /// No description provided for @keySelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select every song in the list'**
  String get keySelectAll;

  /// No description provided for @keyDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove the selected songs'**
  String get keyDelete;

  /// No description provided for @keySpaceName.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get keySpaceName;

  /// No description provided for @keyDeleteName.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get keyDeleteName;

  /// No description provided for @gradNameLooplane.
  ///
  /// In en, this message translates to:
  /// **'Looplane'**
  String get gradNameLooplane;

  /// No description provided for @gradNameInstagram.
  ///
  /// In en, this message translates to:
  /// **'Festival'**
  String get gradNameInstagram;

  /// No description provided for @gradNameSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get gradNameSunset;

  /// No description provided for @gradNameOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get gradNameOcean;

  /// No description provided for @gradNamePurpleLove.
  ///
  /// In en, this message translates to:
  /// **'Purple Love'**
  String get gradNamePurpleLove;

  /// No description provided for @gradNameCoolBlues.
  ///
  /// In en, this message translates to:
  /// **'Cool Blues'**
  String get gradNameCoolBlues;

  /// No description provided for @gradNameMojito.
  ///
  /// In en, this message translates to:
  /// **'Mojito'**
  String get gradNameMojito;

  /// No description provided for @gradNameCosmicFusion.
  ///
  /// In en, this message translates to:
  /// **'Cosmic Fusion'**
  String get gradNameCosmicFusion;

  /// No description provided for @gradNameFrost.
  ///
  /// In en, this message translates to:
  /// **'Frost'**
  String get gradNameFrost;

  /// No description provided for @gradNameFlare.
  ///
  /// In en, this message translates to:
  /// **'Flare'**
  String get gradNameFlare;

  /// No description provided for @gradNameSweetMorning.
  ///
  /// In en, this message translates to:
  /// **'Sweet Morning'**
  String get gradNameSweetMorning;

  /// No description provided for @gradNameCelestial.
  ///
  /// In en, this message translates to:
  /// **'Celestial'**
  String get gradNameCelestial;

  /// No description provided for @gradNameAmethyst.
  ///
  /// In en, this message translates to:
  /// **'Amethyst'**
  String get gradNameAmethyst;

  /// No description provided for @gradNameKashmir.
  ///
  /// In en, this message translates to:
  /// **'Kashmir'**
  String get gradNameKashmir;

  /// No description provided for @gradNameWitchingHour.
  ///
  /// In en, this message translates to:
  /// **'Witching Hour'**
  String get gradNameWitchingHour;

  /// No description provided for @gradNameNeonLife.
  ///
  /// In en, this message translates to:
  /// **'Neon Life'**
  String get gradNameNeonLife;

  /// No description provided for @gradNameBlurryBeach.
  ///
  /// In en, this message translates to:
  /// **'Blurry Beach'**
  String get gradNameBlurryBeach;

  /// No description provided for @gradNameBloodyMary.
  ///
  /// In en, this message translates to:
  /// **'Bloody Mary'**
  String get gradNameBloodyMary;

  /// No description provided for @gradNameMoonlitAsteroid.
  ///
  /// In en, this message translates to:
  /// **'Moonlit Asteroid'**
  String get gradNameMoonlitAsteroid;
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture<AppStrings>(lookupAppStrings(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'pl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

AppStrings lookupAppStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppStringsEn();
    case 'es':
      return AppStringsEs();
    case 'pl':
      return AppStringsPl();
  }

  throw FlutterError(
    'AppStrings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
