// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppStringsEn extends AppStrings {
  AppStringsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get download => 'Download';

  @override
  String get more => 'More';

  @override
  String get selectSeveral => 'Select several';

  @override
  String get tryAgain => 'Try again';

  @override
  String get downloadAll => 'Download all';

  @override
  String get previous => 'Previous';

  @override
  String get next => 'Next';

  @override
  String get close => 'Close';

  @override
  String get hide => 'Hide';

  @override
  String get show => 'Show';

  @override
  String get refresh => 'Refresh';

  @override
  String get noServerConnection => 'No connection to the server.';

  @override
  String get playAction => 'Play';

  @override
  String get playAll => 'Play all';

  @override
  String get createPlaylist => 'Create playlist';

  @override
  String get keep => 'Keep';

  @override
  String get stopSelecting => 'Stop selecting';

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String get addSongs => 'Add songs';

  @override
  String get addToFavorites => 'Add to Favorites';

  @override
  String get removeFromFavorites => 'Remove from Favorites';

  @override
  String get queueTitle => 'Queue';

  @override
  String get listeningHistory => 'Listening history';

  @override
  String get podcasts => 'Podcasts';

  @override
  String get deleteFromLibrary => 'Delete from library';

  @override
  String get connectToServer => 'Connect to server';

  @override
  String get pairPhone => 'Pair a phone';

  @override
  String get rename => 'Rename';

  @override
  String get playNext => 'Play next';

  @override
  String get addToQueue => 'Add to queue';

  @override
  String get allYears => 'All years';

  @override
  String get downloadToPlaylist => 'Download to playlist';

  @override
  String get whatToKeep => 'What to keep on the phone';

  @override
  String get autoDownloadEpisodes => 'Download new episodes automatically';

  @override
  String get stopFollowing => 'Stop following';

  @override
  String get addPodcast => 'Add podcast';

  @override
  String get syncLog => 'Sync log';

  @override
  String get listenTime => 'Listening time';

  @override
  String get mostPlayed => 'Most played';

  @override
  String get shuffleOn => 'Shuffle: on';

  @override
  String get towerMusicOffline =>
      'Tower music needs a connection to the server.';

  @override
  String get searchMyself => 'Search myself';

  @override
  String get findSong => 'Find song';

  @override
  String get changeSong => 'Change song';

  @override
  String get unknownSong => 'Unknown song';

  @override
  String get musicHistory => 'Music history';

  @override
  String get towerNothingFound => 'Nothing found.';

  @override
  String get towerClear => 'Clear';

  @override
  String get towerPlay => 'Play';

  @override
  String get towerTryAgain => 'Try again';

  @override
  String get towerAddToPlaylist => 'Add to playlist';

  @override
  String get towerBack => 'Back';

  @override
  String get couldNotFindSong => 'Could not find this song.';

  @override
  String get playbackChannel => 'Playback';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageTitle => 'Language / Idioma / Język';

  @override
  String get backgroundPlayTitle => 'Playing with the screen off';

  @override
  String get backgroundPlayText =>
      'To keep music playing for hours without breaks, let Looplane run without battery limits. Android will ask about this in the next window.';

  @override
  String get notNow => 'Not now';

  @override
  String get allow => 'Allow';

  @override
  String get musicFolder => 'Music folder';

  @override
  String get addOwnFiles => 'Add your own files';

  @override
  String get addOwnFilesHint =>
      'Drop MP3, M4A, FLAC… here. Looplane adds them to the library and sends them to your phone.';

  @override
  String get folderOpenFailed => 'Couldn\'t open the folder.';

  @override
  String libraryCounts(Object total, Object here) {
    return 'Songs: $total, on this device: $here';
  }

  @override
  String usedSpace(Object size) {
    return 'Space used: $size MB';
  }

  @override
  String get batteryUnlimited => 'Background playback without battery limits';

  @override
  String get batteryOn =>
      'On: Android won\'t stop the music with the screen off.';

  @override
  String get batteryOff => 'Off: Android may stop long playback.';

  @override
  String get turnOn => 'Turn on';

  @override
  String get appVersion => 'App version';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get whatsNewHint => 'Changes in each version';

  @override
  String get serverOnline => 'Connected to the server';

  @override
  String get serverUnreachable => 'Server unreachable';

  @override
  String get serverRejectedToken => 'The server rejected the token';

  @override
  String get serverChecking => 'Checking the connection…';

  @override
  String get serverNotConnected => 'Not connected to a server';

  @override
  String get serverNeeded =>
      'Searching and downloading need a connection to the computer.';

  @override
  String get checkAgain => 'Check again';

  @override
  String get changeServer => 'Change server';

  @override
  String get pairPhoneHint => 'Show a QR code to scan in Looplane on the phone';

  @override
  String get momentAgo => 'just now';

  @override
  String minutesAgo(Object minutes) {
    return '$minutes min ago';
  }

  @override
  String hoursAgo(Object hours) {
    return '$hours h ago';
  }

  @override
  String syncError(Object error) {
    return 'Error: $error';
  }

  @override
  String get syncWaitingWifi =>
      'Changes are synced. Files will download when you\'re on Wi-⁠Fi.';

  @override
  String syncLast(Object when) {
    return 'Last: $when';
  }

  @override
  String get syncNever => 'Not synced yet.';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncNow => 'Sync now';

  @override
  String syncPendingCount(Object count) {
    return 'Waiting to be sent: $count';
  }

  @override
  String get syncPendingHint =>
      'Changes made offline. They\'ll be sent when the server is reachable.';

  @override
  String get wifiOnly => 'Download files on Wi-⁠Fi only';

  @override
  String get wifiOnlyHint =>
      'On mobile data only the changes sync (no MP3 files).';

  @override
  String get syncLogHint => 'What changed, conflicts and errors';

  @override
  String get wholeLibrary => 'The whole library';

  @override
  String onlySelectedCount(Object count) {
    return 'Only selected playlists ($count). The rest plays from the server when connected.';
  }

  @override
  String get onlySelected => 'Only selected playlists';

  @override
  String get onlySelectedHint =>
      'Files outside them are removed from the phone (they stay on the server).';

  @override
  String get noPlaylistsStage =>
      'You have no playlists yet. Creating playlists comes in stage 5.';

  @override
  String get logEmpty => 'Nothing yet.';

  @override
  String get toolsUpdating =>
      'The server is updating its tools (it waits for running downloads to finish).';

  @override
  String get toolsChecking => 'Checking…';

  @override
  String get toolsOffline => 'Shown when connected to the server.';

  @override
  String get toolsNeverChecked => 'not checked yet';

  @override
  String toolsCheckedAt(Object when) {
    return 'checked $when';
  }

  @override
  String toolsSubtitle(Object versions, Object when, Object result) {
    return '$versions\nThey update every week; $when.$result';
  }

  @override
  String get toolsTitle => 'Download tools';

  @override
  String get update => 'Update';

  @override
  String updateAvailable(Object version) {
    return 'The computer has a new version of Looplane ($version). You can install it in Settings.';
  }

  @override
  String get allowInstall => 'Allow installing';

  @override
  String get allowInstallText =>
      'Android has to let Looplane install updates once. In the settings that open, turn on \"Allow from this source\" and come back here. The installation starts by itself.';

  @override
  String get openSettings => 'Open settings';

  @override
  String downloadingVersion(Object version, Object size, Object percent) {
    return 'Downloading version $version ($size MB)… $percent';
  }

  @override
  String installedWithError(Object current, Object error) {
    return 'Installed: $current.\n$error';
  }

  @override
  String installedChecking(Object current) {
    return 'Installed: $current. Checking the server…';
  }

  @override
  String installedWillCheck(Object current) {
    return 'Installed: $current. I\'ll check once connected to the server.';
  }

  @override
  String installedNoRelease(Object current) {
    return 'Installed: $current. The server has no installable version yet.';
  }

  @override
  String installedAndServer(Object current, Object version) {
    return 'Installed: $current. On the server: $version. Your music and settings stay.';
  }

  @override
  String upToDate(Object current) {
    return 'You have the latest version ($current).';
  }

  @override
  String get install => 'Install';

  @override
  String get check => 'Check';

  @override
  String get nextVersion => 'In the next version';

  @override
  String versionNumber(Object version) {
    return 'Version $version';
  }

  @override
  String get downloadsTooltip => 'Downloads';

  @override
  String get nothingDownloading => 'Nothing is downloading right now.';

  @override
  String get hideFailed => 'Hide failed';

  @override
  String get clearHistoryTitle => 'Clear the history?';

  @override
  String get clearHistoryText =>
      'History and statistics are cleared only on this device. They stay complete on the server and on your other devices. Songs stay in the Library.';

  @override
  String get clear => 'Clear';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get recentTab => 'Recent';

  @override
  String get mostTab => 'Most played';

  @override
  String playedTimes(Object count) {
    return 'played $count×';
  }

  @override
  String get historyEmpty =>
      'Songs you listen to will appear here (they count after 30 seconds).';

  @override
  String todayAt(Object time) {
    return 'today $time';
  }

  @override
  String yesterdayAt(Object time) {
    return 'yesterday $time';
  }

  @override
  String get navLibrary => 'Library';

  @override
  String get navDiscover => 'Discover';

  @override
  String get navPlaylists => 'Playlists';

  @override
  String get navStats => 'Statistics';

  @override
  String scanSummary(
    Object total,
    Object added,
    Object updated,
    Object removed,
  ) {
    return 'Songs: $total. New: $added, changed: $updated, removed: $removed.';
  }

  @override
  String get sort => 'Sort';

  @override
  String get refreshAndSync => 'Refresh and sync';

  @override
  String get searchLibraryHint => 'Search the library';

  @override
  String get noSearchMatches => 'Nothing matches the search.';

  @override
  String trackCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String songsLabel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '$n song',
    );
    return '$_temp0';
  }

  @override
  String timesPlayed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n plays',
      one: '1 play',
    );
    return '$_temp0';
  }

  @override
  String get neverPlayed => 'never played';

  @override
  String get libraryHintPhone =>
      'Songs from the server download by themselves once the phone connects to it (Settings → Server).';

  @override
  String get libraryHintPc =>
      'Looplane reads the files in the server\'s folder.';

  @override
  String get libraryEmpty =>
      'You have no songs yet. Go to Search to add something.';

  @override
  String libraryFolderHint(Object hint, Object folder) {
    return '$hint\nFolder: $folder';
  }

  @override
  String get shuffle => 'Shuffle';

  @override
  String get fullPlayer => 'Full player';

  @override
  String get addToLibraryOnline => 'Add to Library (online)';

  @override
  String get downloadToLibrary => 'Download to Library';

  @override
  String get endlessOnLong =>
      'Endless play: on (after the queue, random songs from the playlist or library)';

  @override
  String get endlessOff => 'Endless play: off';

  @override
  String get endlessTurnedOff => 'Endless play: off.';

  @override
  String get endlessTurnedOn =>
      'Endless play: when the queue ends, it goes on with random songs from this playlist or library.';

  @override
  String get sleepTimer => 'Sleep timer';

  @override
  String sleepMinutes(int n) {
    return '$n minutes';
  }

  @override
  String sleepHours(num hours, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$text hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get afterThisSong => 'After this song';

  @override
  String get sleepOff => 'Turn the timer off';

  @override
  String get sleepTurnedOff => 'Sleep timer turned off.';

  @override
  String get sleepAfterSong => 'The music will stop after this song.';

  @override
  String sleepInMinutes(int minutes) {
    return 'The music fades out in $minutes min (the last 10 seconds fade).';
  }

  @override
  String get sleepAfterShort => 'after song';

  @override
  String sleepTimerLeft(Object left) {
    return 'Sleep timer: $left';
  }

  @override
  String get playbackSpeed => 'Playback speed (long recordings)';

  @override
  String get saveQueueTitle => 'Save the queue as a playlist';

  @override
  String savedPlaylist(Object name, Object count) {
    return 'Saved \"$name\" ($count).';
  }

  @override
  String get collapse => 'Collapse';

  @override
  String get nothingPlaying => 'Nothing is playing.';

  @override
  String get inTowers => 'In towers';

  @override
  String get nextUpPrefix => 'Next: ';

  @override
  String get pause => 'Pause';

  @override
  String get shuffleOff => 'Shuffle: off';

  @override
  String get repeatOff => 'Repeat: off';

  @override
  String get repeatAll => 'Repeat: all';

  @override
  String get repeatOne => 'Repeat: one song';

  @override
  String get unmute => 'Turn sound on';

  @override
  String get mute => 'Mute';

  @override
  String get maxVolume => 'Loudest';

  @override
  String get newPlaylist => 'New playlist';

  @override
  String onDeviceCount(Object count, Object here, int total) {
    return '$count · $here of $total on this device';
  }

  @override
  String get historySubtitle => 'Recently and most played';

  @override
  String get podcastsSubtitle => 'Followed podcasts and their episodes';

  @override
  String get noPlaylists =>
      'You have no playlists yet.\nCreate the first with the button below, or hold songs in the Library and choose \"Add to playlist\".';

  @override
  String removeFilesText(Object name) {
    return 'I\'ll delete the files of \"$name\" from this device. Songs from other downloaded playlists stay; the Library and the playlist don\'t change.';
  }

  @override
  String copyMade(Object name) {
    return 'Made a copy of \"$name\".';
  }

  @override
  String get deletePlaylistTitle => 'Delete the playlist?';

  @override
  String deletePlaylistText(Object name) {
    return 'The playlist \"$name\" will disappear from all devices. The songs stay in the Library.';
  }

  @override
  String playlistDeleted(Object name) {
    return 'Deleted the playlist \"$name\".';
  }

  @override
  String get makeCopy => 'Make a copy';

  @override
  String get removeFromDevice => 'Remove from device';

  @override
  String get deletePlaylist => 'Delete playlist';

  @override
  String addedSongs(Object count) {
    return 'Added $count.';
  }

  @override
  String get songAlreadyInThis => 'The song is already in this playlist.';

  @override
  String get allAlreadyInThis => 'All of them are already in this playlist.';

  @override
  String removedFromPlaylist(Object count) {
    return 'Removed from the playlist: $count.';
  }

  @override
  String get undo => 'Undo';

  @override
  String get playlistGone => 'This playlist was deleted.';

  @override
  String get removeFromPlaylist => 'Remove from playlist';

  @override
  String get noFavorites =>
      'You have no favorites yet. Add them with the heart in the player or from the ⋮ menu of a song.';

  @override
  String get playlistEmpty => 'The playlist is empty.';

  @override
  String addedOn(Object date) {
    return 'added $date';
  }

  @override
  String episodeCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get podcastsNeedServer =>
      'Podcasts live on the server. Connect to it to manage them.\nDownloaded episodes are in the Library even offline.';

  @override
  String get noPodcasts =>
      'You don\'t follow any podcast yet.\nAdd one by name or by its RSS feed address.';

  @override
  String downloadedCount(Object count) {
    return 'downloaded: $count';
  }

  @override
  String latestOn(Object date) {
    return 'latest $date';
  }

  @override
  String get autoDownloads => 'New episodes download by themselves';

  @override
  String followingDownloading(Object title) {
    return 'You\'re following \"$title\". The newest episode is downloading.';
  }

  @override
  String following(Object title) {
    return 'You\'re following \"$title\".';
  }

  @override
  String get podcastHint => 'Podcast name or RSS address';

  @override
  String get paste => 'Paste';

  @override
  String get checksHourly => 'The server checks the feed every hour';

  @override
  String get followFeed => 'Follow this feed';

  @override
  String get nothingFoundPodcast =>
      'I found nothing. Try another name or paste the RSS address.';

  @override
  String get follow => 'Follow';

  @override
  String get noNewEpisodes => 'No new episodes.';

  @override
  String newEpisodes(Object count) {
    return 'New episodes: $count.';
  }

  @override
  String get unfollowTitle => 'Stop following?';

  @override
  String unfollowText(Object title) {
    return '\"$title\" won\'t be checked any more. Downloaded episodes stay in the Library.';
  }

  @override
  String get episodeNotHere =>
      'The episode hasn\'t reached this device yet. Wait for the sync.';

  @override
  String get checkEpisodes => 'Check for new episodes';

  @override
  String get rssCopied => 'RSS address copied.';

  @override
  String get copyRss => 'Copy RSS address';

  @override
  String episodesDownloaded(Object episodes, Object downloaded) {
    return '$episodes · downloaded: $downloaded';
  }

  @override
  String lastCheck(Object error) {
    return 'Last check: $error';
  }

  @override
  String get serverDownloading => 'The server is already downloading it';

  @override
  String get saveAsPlaylist => 'Save as playlist';

  @override
  String get queueEmpty => 'The queue is empty.';

  @override
  String get radioNeedsServer =>
      'Radio only works with a connection to the server.';

  @override
  String downloadingSee(Object count) {
    return 'Downloading $count. Progress shows next to each song and in the Search tab.';
  }

  @override
  String get similarSongs => 'Similar songs';

  @override
  String get noSimilar => 'I found no similar songs.';

  @override
  String basedOn(Object title) {
    return 'Based on: $title';
  }

  @override
  String radioCount(Object count, Object missing) {
    return '$count from YouTube Music, $missing to download';
  }

  @override
  String get searchHintMusic => 'Search for songs on YouTube Music';

  @override
  String get searchSourceVideos => 'YouTube: videos and podcasts';

  @override
  String get searchHintVideos => 'Search for videos and podcasts on YouTube';

  @override
  String get searchHintSoundcloud => 'Search SoundCloud';

  @override
  String get searchHintSpotify =>
      'Paste a link to a Spotify song, playlist or album';

  @override
  String get searchNothing => 'I found nothing.';

  @override
  String get searchFailed => 'The search failed.';

  @override
  String get clipboardEmpty => 'The clipboard is empty.';

  @override
  String get linkSent => 'Link sent to the server.';

  @override
  String downloadingCount(Object count) {
    return 'Downloading $count.';
  }

  @override
  String downloadingCountTo(Object count, Object name) {
    return 'Downloading $count to \"$name\".';
  }

  @override
  String addedTo(Object name, Object count) {
    return 'Added to \"$name\": $count.';
  }

  @override
  String get pickedInLibrary =>
      'The selected songs are already in the Library.';

  @override
  String pickedInPlaylist(Object name) {
    return 'The selected songs are already in \"$name\".';
  }

  @override
  String addingOnlineLibrary(Object count) {
    return 'Adding online to the Library: $count…';
  }

  @override
  String addingOnlineTo(Object name, Object count) {
    return 'Adding online to \"$name\": $count…';
  }

  @override
  String selectedCount(Object count) {
    return 'Selected: $count';
  }

  @override
  String get addPickedToLibrary =>
      'Add the selected to the Library (online, no download)';

  @override
  String get addPickedToPlaylist =>
      'Add the selected to a playlist (online, no download)';

  @override
  String get downloadPickedToPlaylist => 'Download the selected to a playlist';

  @override
  String get downloadPicked => 'Download the selected';

  @override
  String get clearSearch => 'Clear';

  @override
  String get pasteLink => 'Paste link';

  @override
  String get spotifyCollection => 'Spotify playlist or album';

  @override
  String get spotifyLink => 'Spotify link';

  @override
  String get linkWord => 'Link';

  @override
  String get spotifyCollectionText =>
      'From Spotify I only take the list of titles and artists. I\'ll find each song on YouTube Music; before downloading anything, I\'ll show you the matches to check.';

  @override
  String get spotifyTrackText =>
      'From Spotify I only take the title and artist. I\'ll find the song on YouTube Music and show you the match to confirm.';

  @override
  String get otherLinkText =>
      'The server will download the song from this link: YouTube, SoundCloud or another site that yt-dlp supports (e.g. Mixcloud, Vimeo). Looplane doesn\'t handle sites with bot protection (Newgrounds, Bandcamp) or with DRM.';

  @override
  String get showSongs => 'Show songs';

  @override
  String get findAndMatch => 'Find and match';

  @override
  String get spotifyNoSearch =>
      'Spotify can\'t be searched without an API key. In Spotify, copy the link to a song, playlist or album (Share → Copy link) and paste it here.';

  @override
  String get searchPrompt =>
      'Type a title or artist.\nYou can also paste a link.';

  @override
  String get listeningNeedsServer =>
      'Listening online needs a connection to the server.';

  @override
  String willPlayNextHit(Object title) {
    return 'Will play next: $title';
  }

  @override
  String loadingTitle(Object title) {
    return 'Loading \"$title\"…';
  }

  @override
  String get inLibraryNotDownloaded => 'In the Library online (not downloaded)';

  @override
  String get inLibraryOnline => 'In the Library (online)';

  @override
  String get inLibrary => 'In the Library';

  @override
  String get alreadyInLibraryOnline =>
      'The song is already in the Library (online).';

  @override
  String get alreadyInLibrary => 'The song is already in the Library.';

  @override
  String get addToLibraryNoDownload => 'Add to Library (online, no download)';

  @override
  String get addToAPlaylistOnline => 'Add to a playlist… (online)';

  @override
  String addToNamedOnline(Object name) {
    return 'Add to \"$name\" (online)';
  }

  @override
  String playlistGoneNamed(Object name) {
    return 'The playlist \"$name\" no longer exists.';
  }

  @override
  String addedHit(Object name, Object title) {
    return 'Added to \"$name\": $title';
  }

  @override
  String songInPlaylistNamed(Object name) {
    return 'The song is already in the playlist \"$name\".';
  }

  @override
  String isOn(Object name) {
    return 'It\'s in \"$name\"';
  }

  @override
  String get listenOnline => 'Listen online';

  @override
  String get addingPlaylistTitle => 'Add to playlist';

  @override
  String get choosePlaylistForClicks =>
      'Choose a playlist: every song you click goes into it';

  @override
  String get choosePlaylistTooltip =>
      'The playlist buttons next to results (online and with download) then add straight to it';

  @override
  String addingToNamed(Object name) {
    return 'Adding to playlist: $name';
  }

  @override
  String get changePlaylist => 'Change playlist';

  @override
  String get stopAddingToPlaylist => 'Don\'t add to a playlist';

  @override
  String willGoTo(Object name) {
    return 'Will go to \"$name\"';
  }

  @override
  String get addToPlaylistDots => 'Add to playlist…';

  @override
  String get downloadToPlaylistDots => 'Download to playlist…';

  @override
  String addToNamed(Object name) {
    return 'Add to \"$name\"';
  }

  @override
  String downloadToNamed(Object name) {
    return 'Download to \"$name\"';
  }

  @override
  String get downloadedInLibrary => 'Downloaded, in the Library';

  @override
  String retryDownload(Object error) {
    return 'Retry download ($error)';
  }

  @override
  String get didNotWork => 'it didn\'t work';

  @override
  String get downloadOnlineOnly => 'Download (online only now)';

  @override
  String get downloadToDevice => 'Download to this device';

  @override
  String get addAndDownload => 'Add to Library and download';

  @override
  String get spotifyReading =>
      'Reading from Spotify and searching YouTube Music…';

  @override
  String get spotifySong => 'Song from Spotify';

  @override
  String get isThisTheSong =>
      'Is this the song? Choose the version to download:';

  @override
  String get notOnYtMusic => 'I didn\'t find this song on YouTube Music.';

  @override
  String get matchSure => 'Sure match';

  @override
  String get matchPossible => 'Possible match';

  @override
  String get matchWeak => 'Weak match';

  @override
  String get onlineOnly => 'Searching and adding only work online.';

  @override
  String get serverRejectsDevice =>
      'The server no longer accepts this device. Connect it again.';

  @override
  String get connectToSearch =>
      'To search and add music, connect this device to the server on your computer.';

  @override
  String get serverConnected => 'Connected to the server.';

  @override
  String get noServerOnThisPc =>
      'I found no server on this computer. Is it running?';

  @override
  String get scanInstructions =>
      'On the computer open Looplane → Settings → \"Pair a phone\" and scan the code shown.';

  @override
  String get scanQr => 'Scan QR code';

  @override
  String get orTypeManually => 'Or type it in';

  @override
  String get connectLocal => 'Connect to the server on this computer';

  @override
  String get serverAddress => 'Server address';

  @override
  String get addressExample => 'e.g. 192.168.1.20:5000';

  @override
  String get connect => 'Connect';

  @override
  String get notLooplaneCode => 'This isn\'t a Looplane code.';

  @override
  String get scanFromComputer => 'Scan the code from the computer';

  @override
  String get noCameraAccess =>
      'Looplane has no access to the camera. Allow it in Android settings.';

  @override
  String cameraError(Object error) {
    return 'The camera isn\'t working: $error';
  }

  @override
  String get noLanAddress =>
      'I found no address of this computer on the home network. Check that the server is running and the computer is connected.';

  @override
  String get onPhoneDo =>
      'On the phone: Settings → Connect to server → Scan QR code.';

  @override
  String tailscaleAddress(Object address) {
    return 'Address (Tailscale): $address';
  }

  @override
  String homeAddress(Object address) {
    return 'Home address: $address';
  }

  @override
  String awayAddress(Object addresses) {
    return 'Away from home (Tailscale): $addresses';
  }

  @override
  String get noAwayAccess =>
      'Away from home the phone won\'t reach the server. To make it work, install Tailscale (see the README) and pair the phone again.';

  @override
  String get hideToken => 'Hide token';

  @override
  String get showToken => 'Show token';

  @override
  String get copyToken => 'Copy token';

  @override
  String get tokenCopied => 'Token copied.';

  @override
  String get qrWarning =>
      'The code gives full access to your music. Don\'t show it to others.';

  @override
  String downloadingSongsNumber(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return 'Downloading $_temp0.';
  }

  @override
  String downloadingIntoPlaylist(int n, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return 'Downloading $_temp0. The playlist \"$name\" will fill up as the server downloads them.';
  }

  @override
  String chooseVersion(Object title) {
    return 'Choose a version: $title';
  }

  @override
  String get spotifyImport => 'Import from Spotify';

  @override
  String get spotifyReadingList => 'Reading the list of songs from Spotify…';

  @override
  String createNamedPlaylist(Object name) {
    return 'Create the playlist \"$name\"';
  }

  @override
  String downloadSelectedCount(Object count) {
    return 'Download selected ($count)';
  }

  @override
  String get albumWord => 'Album';

  @override
  String get playlistWord => 'Playlist';

  @override
  String searchingYtMusic(Object matched, Object total) {
    return 'Searching YouTube Music: $matched of $total…';
  }

  @override
  String matchedSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return '$_temp0. Sure matches are selected; check the rest.';
  }

  @override
  String get notFoundYtMusic => 'Not found on YouTube Music';

  @override
  String get alreadyThere => 'Already in the Library';

  @override
  String get otherVersion => 'Other version';

  @override
  String get timeByWeekday => 'When you listen';

  @override
  String get timeByWeekdayDetail => 'Day of the week × hour, listening time';

  @override
  String get noHistory => 'There is no listening history yet.';

  @override
  String get noHistoryDetail =>
      'Statistics appear once you listen to something on this device or on the phone.';

  @override
  String get noListening => 'nothing played';

  @override
  String get nothingThatDay => 'Nothing played that day.';

  @override
  String get previousDay => 'Previous day';

  @override
  String get nextDay => 'Next day';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get hoursOfDay => 'Hours of this day';

  @override
  String get clickDay => 'Click a day to see what played then';

  @override
  String get clickMonth => 'Pick a month';

  @override
  String get calendar => 'Calendar';

  @override
  String get songsTab => 'Songs';

  @override
  String get artistsTab => 'Artists';

  @override
  String get allTime => 'All time';

  @override
  String get earlier => 'Earlier';

  @override
  String get later => 'Later';

  @override
  String get allArtists => 'All artists';

  @override
  String get artistNothing => 'Nothing by this artist played in this period.';

  @override
  String get nothingCounted =>
      'No song played longer than 30 s in this period, so nothing counts as a play.';

  @override
  String get showMore => 'Show more';

  @override
  String get playArtist => 'Play the artist\'s songs';

  @override
  String get songDeleted => 'Song deleted from the library';

  @override
  String get playsLabel => 'Songs played';

  @override
  String distinctSongs(Object count) {
    return 'different: $count';
  }

  @override
  String get librarySongs => 'Songs in the library';

  @override
  String get withAppFor => 'With Looplane for';

  @override
  String elapsedAgo(Object time) {
    return '$time ago';
  }

  @override
  String get unknownDate => 'unknown';

  @override
  String get addedToLibraryLabel => 'Added to the library';

  @override
  String get playsRow => 'Plays';

  @override
  String get lastPlayed => 'Last played';

  @override
  String get notYet => 'not yet';

  @override
  String get inPlaylists => 'In playlists';

  @override
  String addedValue(Object date) {
    return 'added $date';
  }

  @override
  String get towersFresh => 'Fresh, checked a moment ago';

  @override
  String get refreshingWiki =>
      'Refreshing from the wiki… Come back in a few minutes.';

  @override
  String get refreshFromWiki => 'Refresh from the wiki';

  @override
  String get noTowers => 'No towers copied from the wiki yet.';

  @override
  String get serverCopiesWiki =>
      'The server copies the wiki in the background. Try again in a few minutes.';

  @override
  String get towerOrSong => 'Tower or song';

  @override
  String get towerSearchPrompt => 'Type a tower name, acronym, artist or song.';

  @override
  String get nothingInTowers => 'Nothing found in the towers.';

  @override
  String get towersHeader => 'Towers';

  @override
  String get musicInTowers => 'Music in towers';

  @override
  String get towerMusic => 'Tower music';

  @override
  String get searchInTowers => 'Search in towers';

  @override
  String get searchInTowersHint => 'Tower names and floor music';

  @override
  String towerCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n towers',
      one: '$n tower',
    );
    return '$_temp0';
  }

  @override
  String get noTowersCopied => 'No towers copied from the wiki yet';

  @override
  String asOf(Object date) {
    return 'as of $date';
  }

  @override
  String get mapView => 'Map';

  @override
  String get listView => 'List';

  @override
  String get towerWord => 'Tower';

  @override
  String floorsUnknown(Object floors) {
    return '$floors floors';
  }

  @override
  String get ringSelect => ' · ★ Ring Select';

  @override
  String get noRealmBefore => 'No realm before';

  @override
  String get noRealmAfter => 'No realm after';

  @override
  String backToRealm(Object group, Object title) {
    return 'Back to $group · $title';
  }

  @override
  String onToRealm(Object group, Object title) {
    return 'On to $group · $title';
  }

  @override
  String subrealm(Object title) {
    return 'Subrealm: $title';
  }

  @override
  String get songNotHere =>
      'This song isn\'t on this device. Connect to the server to listen to it.';

  @override
  String get playlistNameHint => 'Playlist name';

  @override
  String get newPlaylistDots => 'New playlist…';

  @override
  String addCountToPlaylist(Object count) {
    return 'Add $count to a playlist';
  }

  @override
  String createdPlaylist(Object name, Object count) {
    return 'Created \"$name\" ($count).';
  }

  @override
  String skippedAlready(Object count) {
    return ' Skipped $count: already there.';
  }

  @override
  String addedCountTo(Object count, Object name, Object skipped) {
    return 'Added $count to \"$name\".$skipped';
  }

  @override
  String songAlreadyOn(Object name) {
    return 'The song is already in the playlist \"$name\".';
  }

  @override
  String allAlreadyOn(Object name) {
    return 'All of them are already in \"$name\".';
  }

  @override
  String get deleteFromLibraryTitle => 'Delete from the library?';

  @override
  String deleteFromLibraryText(Object what) {
    return '$what will disappear from the server, all devices and all playlists. This can\'t be undone, but you can download it again later.';
  }

  @override
  String deleteCount(Object count) {
    return 'Delete $count';
  }

  @override
  String get serverWillLearn =>
      ' The server will learn about it once connected.';

  @override
  String deletedWhat(Object what, Object note) {
    return 'Deleted: $what.$note';
  }

  @override
  String willPlayNext(Object what) {
    return 'Will play next: $what';
  }

  @override
  String addedToQueue(Object what) {
    return 'Added to the queue: $what';
  }

  @override
  String addedToFavorites(Object what) {
    return 'Added to Favorites: $what';
  }

  @override
  String removedFromFavorites(Object what) {
    return 'Removed from Favorites: $what';
  }

  @override
  String downloadingTitle(Object title) {
    return 'Downloading \"$title\"…';
  }

  @override
  String get similarRadio => 'Similar songs (radio)';

  @override
  String get songStats => 'Song statistics';

  @override
  String get onlineOnlyNow => 'Online only for now';

  @override
  String get removeFromThisPlaylist => 'Remove from this playlist';

  @override
  String get onlineSong =>
      'Online song: not downloaded, the server streams it from the internet when you listen';

  @override
  String get notOnDevice => 'Not on this device (plays from the server)';

  @override
  String selectedColon(Object count) {
    return 'Selected: $count';
  }

  @override
  String get playShuffled => 'Play shuffled';

  @override
  String get playNextMany => 'Play next';

  @override
  String get refreshSyncServer => 'Refresh (sync with the server)';

  @override
  String get offlineShowing =>
      'No connection to the server. Showing what\'s on this device.';

  @override
  String get wholePlaylistHere => 'The whole playlist is on this device';

  @override
  String get downloadingFiles => 'Downloading files…';

  @override
  String downloadPlaylist(Object count, Object size) {
    return 'Download the whole playlist (missing: $count, $size)';
  }

  @override
  String willDownloadLater(Object name) {
    return 'No connection to the server. I\'ll download \"$name\" when it\'s back.';
  }

  @override
  String downloadingNamed(Object name, Object what) {
    return 'Downloading \"$name\": $what.';
  }

  @override
  String willDownloadWifi(Object name) {
    return 'I\'ll download \"$name\" on Wi-⁠Fi (Settings has downloading on Wi-⁠Fi only).';
  }

  @override
  String addToNamedTitle(Object title) {
    return 'Add to \"$title\"';
  }

  @override
  String get add => 'Add';

  @override
  String addCount(Object count) {
    return 'Add $count';
  }

  @override
  String selectAllCount(Object count) {
    return 'Select all ($count)';
  }

  @override
  String selectAllFound(Object count) {
    return 'Select all found ($count)';
  }

  @override
  String get alreadyOnPlaylist => 'already in the playlist';

  @override
  String addCountSongs(Object count) {
    return 'Add $count';
  }

  @override
  String get changingNeedsServer =>
      'Changing a song needs a connection to the server.';

  @override
  String get foundASong => 'Found a song';

  @override
  String foundOf(Object found, Object asked) {
    return 'Found $found of $asked';
  }

  @override
  String get searchMyselfButton => 'Search myself';

  @override
  String loadingPreview(Object title) {
    return 'Loading \"$title\"…';
  }

  @override
  String playlistWithSongs(Object name, Object count) {
    return 'Playlist \"$name\": $count';
  }

  @override
  String playlistSongsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String addSongsToPlaylistTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Add $n songs to a playlist',
      one: 'Add 1 song to a playlist',
    );
    return '$_temp0';
  }

  @override
  String addingSongsTo(int n, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Adding $n songs to \"$name\"',
      one: 'Adding 1 song to \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String downloadHitsTitle(int n, Object size) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '1 song',
    );
    return 'Download $_temp0$size?';
  }

  @override
  String aboutMb(Object mb) {
    return ' (about $mb MB)';
  }

  @override
  String get findThem => 'Find them';

  @override
  String get couldNotFindSongs => 'Could not find these songs.';

  @override
  String inTowersTitle(Object title) {
    return 'In towers · $title';
  }

  @override
  String get playsInNoTower => 'This song plays in no tower.';

  @override
  String inTowersCount(Object count) {
    return 'In towers: $count';
  }

  @override
  String songsPicked(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs picked',
      one: '$n song picked',
    );
    return '$_temp0';
  }

  @override
  String get changeTheSong => 'Change the song';

  @override
  String get pickerHint => 'Artist - title, or a YouTube link';

  @override
  String towerSearchFailed(Object error) {
    return 'Search failed: $error';
  }

  @override
  String builtBy(Object names) {
    return 'Built by $names';
  }

  @override
  String get pageGone => 'This page is gone from the wiki.';

  @override
  String get noTowerMusic => 'The wiki lists no music for this tower.';

  @override
  String earlierMusicSongs(Object section, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n songs',
      one: '$n song',
    );
    return 'Earlier music ($section · $_temp0)';
  }

  @override
  String get notesWord => 'notes';

  @override
  String get linkUnavailable => 'the wiki link is unavailable';

  @override
  String get linkDead => 'the wiki link no longer works';

  @override
  String get linkNone => 'no link on the wiki';

  @override
  String get wikiUnknownSong => 'The wiki does not know this song yet.';

  @override
  String get historyLoadFailed =>
      'Could not load the history from the wiki. Try again later.';

  @override
  String get readingHistory => 'Reading the page history…';

  @override
  String versionsRead(Object count) {
    return '$count page versions read';
  }

  @override
  String get historySlow => 'Long pages can take a minute.';

  @override
  String get noHistoryMusic => 'The page history has no floor music.';

  @override
  String musicHistoryTitle(Object title) {
    return 'Music history · $title';
  }

  @override
  String get towerListenOnline => 'Listen online';

  @override
  String get notFromWiki => 'Not from the wiki: found by searching YouTube';

  @override
  String get notFromWikiShort => 'YouTube · not from the wiki';

  @override
  String get noWikiMusic => 'no music on the wiki';

  @override
  String get goneFromWiki => 'gone from the wiki';

  @override
  String get monthAbbr => 'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec';

  @override
  String shortDateFormat(Object month, int day, int year) {
    return '$month $day, $year';
  }

  @override
  String otherMusicNarrow(Object count) {
    return 'Other music ($count)';
  }

  @override
  String otherMusicTitle(Object count) {
    return 'Other music · $count';
  }

  @override
  String get towerMore => 'More';

  @override
  String floorOne(Object floor) {
    return 'Floor $floor';
  }

  @override
  String floorRange(Object from, Object to) {
    return 'Floors $from–$to';
  }

  @override
  String floorsMore(Object floors, Object count) {
    return '$floors · $count more';
  }

  @override
  String noSongOn(Object label) {
    return '$label · no song';
  }

  @override
  String get picked => 'Picked';

  @override
  String get pick => 'Pick';

  @override
  String get moreFloorSongs => 'More songs from this floor';

  @override
  String linkCopied(Object uri) {
    return 'Link copied: $uri';
  }

  @override
  String get openOnWiki => 'Open on the wiki';

  @override
  String get lobbyMusic => 'Lobby & winroom music';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortArtist => 'Artist';

  @override
  String get sortRecent => 'Recently added';

  @override
  String get sortDuration => 'Duration';

  @override
  String get favorites => 'Favorites';

  @override
  String get statsYears => 'Years';

  @override
  String get statsMonths => 'Months';

  @override
  String get statsWeeks => 'Weeks';

  @override
  String get statsDays => 'Days';

  @override
  String get statsHours => 'Hours';

  @override
  String get unknownArtist => 'Unknown artist';

  @override
  String get monthNames =>
      'January,February,March,April,May,June,July,August,September,October,November,December';

  @override
  String get monthNamesInDate =>
      'January,February,March,April,May,June,July,August,September,October,November,December';

  @override
  String get weekdayShort => 'Mon,Tue,Wed,Thu,Fri,Sat,Sun';

  @override
  String get weekdayNames =>
      'Monday,Tuesday,Wednesday,Thursday,Friday,Saturday,Sunday';

  @override
  String get monthShort => 'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec';

  @override
  String dateLong(int day, Object month, int year) {
    return '$month $day, $year';
  }

  @override
  String dayAndMonth(int day, Object month) {
    return '$month $day';
  }

  @override
  String weekInMonth(int from, int to, Object month, int year) {
    return '$month $from–$to, $year';
  }

  @override
  String weekAcrossMonths(Object start, Object end) {
    return '$start – $end';
  }

  @override
  String elapsedYears(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String elapsedMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String elapsedDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String skippedFloors(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Skipped $n floors without a link',
      one: 'Skipped 1 floor without a link',
    );
    return '$_temp0';
  }

  @override
  String floorsInTowers(int floors, int towers) {
    String _temp0 = intl.Intl.pluralLogic(
      floors,
      locale: localeName,
      other: '$floors floors',
      one: '1 floor',
    );
    String _temp1 = intl.Intl.pluralLogic(
      towers,
      locale: localeName,
      other: '$towers towers',
      one: '1 tower',
    );
    return '$_temp0 in $_temp1';
  }

  @override
  String get sectionAlternative => 'Alternative';

  @override
  String get sectionTemporarily => 'Temporarily';

  @override
  String get sectionPreviously => 'Previously';

  @override
  String areaTag(int number) {
    return 'Area $number';
  }

  @override
  String get hintEtoh =>
      'Every tower of a realm but its citadels stands on its strip. Tap a realm.';

  @override
  String get hintTea =>
      'Every tower of an area but its citadels and obelisks stands on its strip. Tap an area.';

  @override
  String get devVersion => 'development version';

  @override
  String get dlStarting => 'Sending to the server…';

  @override
  String get dlQueued => 'Queued on the server';

  @override
  String dlServer(int percent) {
    return 'Server downloading $percent%';
  }

  @override
  String dlConverting(int percent) {
    return 'Server preparing MP3 $percent%';
  }

  @override
  String dlToDevice(int percent) {
    return 'Sending to this device $percent%';
  }

  @override
  String get dlDone => 'Done';

  @override
  String get dlFailed => 'Failed';

  @override
  String get dlCouldNot => 'Couldn\'t download the song.';

  @override
  String dlSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Downloading $n songs',
      one: 'Downloading 1 song',
    );
    return '$_temp0';
  }

  @override
  String dlSummaryQueued(int n) {
    return ' ($n queued)';
  }

  @override
  String dlSummaryFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n failed',
      one: '1 failed',
    );
    return '$_temp0';
  }

  @override
  String dlAddedOnline(Object what) {
    return 'Added to the Library (online): $what';
  }

  @override
  String dlAddedOnlineGone(Object what, Object name) {
    return 'Added to the Library (online): $what. The playlist \"$name\" no longer exists.';
  }

  @override
  String dlAddedToOnline(Object name, Object what) {
    return 'Added to \"$name\" (online): $what';
  }

  @override
  String dlAddedGone(Object title, Object name) {
    return 'Added to the Library: $title. The playlist \"$name\" no longer exists.';
  }

  @override
  String dlAddedTo(Object name, Object title) {
    return 'Added to \"$name\": $title';
  }

  @override
  String dlSongAlready(Object name, Object title) {
    return 'The song is already in the playlist \"$name\": $title';
  }

  @override
  String dlAddedLibrary(Object title) {
    return 'Added to the Library: $title';
  }

  @override
  String get errNoSpace => 'The device is out of space.';

  @override
  String get errWrite => 'Couldn\'t save the file on the device.';

  @override
  String get errBadResponse =>
      'The server answered in a way the app doesn\'t understand. Update the server and the app.';

  @override
  String get errGeneric => 'Something went wrong. Try again.';

  @override
  String get errConflict => 'The server has a newer version of this playlist.';

  @override
  String get errToken =>
      'The server didn\'t accept the token. Pair the device again.';

  @override
  String errStatus(int code) {
    return 'The server returned an error ($code).';
  }

  @override
  String errFileStatus(int code) {
    return 'Couldn\'t get the file from the server ($code).';
  }

  @override
  String get errIncomplete => 'The file arrived incomplete. Try again.';

  @override
  String get errChecksum =>
      'The file arrived damaged (the checksum doesn\'t match).';

  @override
  String get badAddress => 'Invalid server address.';

  @override
  String get enterToken => 'Enter the token.';

  @override
  String get otherProgram =>
      'Another program is running at this address, not the Looplane server.';

  @override
  String get tokenWrong =>
      'The server rejected the token. Check that it\'s copied exactly.';

  @override
  String cannotConnect(Object url) {
    return 'I can\'t connect to $url. Check that the phone is on the same network as the computer and that the server is running.';
  }

  @override
  String copyName(Object name) {
    return '$name (copy)';
  }

  @override
  String get sharedFolderKeeps =>
      'On this computer the files are in the server\'s folder, so they stay.';

  @override
  String get keepsWholeLibrary =>
      'This device keeps the whole Library. To free up space, choose syncing only selected playlists in Settings.';

  @override
  String get syncConnecting => 'Connecting';

  @override
  String get syncSending => 'Sending changes';

  @override
  String get syncReceiving => 'Getting changes';

  @override
  String get syncFiles => 'Downloading files';

  @override
  String syncProgressLine(Object phase, int done, int total, Object current) {
    return '$phase: $done of $total ($current)';
  }

  @override
  String logRemoved(Object title) {
    return 'Removed from the library: $title';
  }

  @override
  String logSynced(Object count) {
    return 'Sync: downloaded $count files.';
  }

  @override
  String logSyncedFailed(Object count, Object failed) {
    return 'Sync: downloaded $count files, failed: $failed.';
  }

  @override
  String logSyncFailed(Object error) {
    return 'Sync failed: $error';
  }

  @override
  String logServerNewer(Object name) {
    return 'Playlist \"$name\": the server had a newer change from another device; the server\'s version stays.';
  }

  @override
  String logSendFailed(Object kind, Object message) {
    return 'Couldn\'t send a change ($kind): $message';
  }

  @override
  String logReplaced(Object name) {
    return 'Playlist \"$name\": a newer change from another device replaced the change from this device.';
  }

  @override
  String get addToPlaylistAction => 'Add to playlist';

  @override
  String get noListeningYear => ' · most of the year';

  @override
  String get earlierMark => '(earlier)';

  @override
  String dayMonthNumeric(Object day, Object month) {
    return '$month/$day';
  }

  @override
  String dateNumeric(Object day, Object month, Object year) {
    return '$month/$day/$year';
  }

  @override
  String get towerPause => 'Pause';

  @override
  String get continueButton => 'Continue';

  @override
  String get skip => 'Skip';

  @override
  String get tutorialNext => 'Next';

  @override
  String get getStarted => 'Get started';

  @override
  String get howToUse => 'How to use Looplane';

  @override
  String get tutorialTickHint => 'Tick each point to continue.';

  @override
  String get tutorialBack => 'Back';

  @override
  String get tutorialCopy => 'Copy';

  @override
  String get tutorialCopied => 'Copied';

  @override
  String get tutorialSetupTitle => 'Set up the server on your computer';

  @override
  String get setupUnpack => 'Unpack the server folder';

  @override
  String get setupUnpackBody =>
      'Unzip Looplane-Server to a place where it can stay, for example C:\\Looplane-Server. Don’t move it later.';

  @override
  String get setupInstall => 'Install Python and ffmpeg';

  @override
  String get setupInstallBody =>
      'Press the Windows key, open Terminal, run both lines one at a time, then close it. Already installed? Just tick.';

  @override
  String get setupRun => 'Run the setup script';

  @override
  String get setupRunBody =>
      'In the server folder, right-click → Open in Terminal, then run this. It downloads the server’s libraries and makes the server start whenever you sign in.';

  @override
  String get setupFirewall => 'Allow it on your home network';

  @override
  String get setupFirewallBody =>
      'If Windows Firewall asks about pythonw.exe, allow private networks only, not public ones.';

  @override
  String get setupCheck => 'Check that it answers';

  @override
  String get setupCheckBody =>
      'Open this address in a browser on the computer. You should see \"status\":\"ok\".';

  @override
  String get tutorialConnectTitle => 'Connect your devices';

  @override
  String get connectWifi => 'Phone on the same Wi-⁠Fi';

  @override
  String get connectWifiBody =>
      'Put the phone on the same Wi-⁠Fi as the computer.';

  @override
  String get connectShow => 'Show the code';

  @override
  String get connectShowBody =>
      'On the computer: Settings → Pair a phone. Show the code to nobody else: it opens your library.';

  @override
  String get connectScan => 'Scan it with the phone';

  @override
  String get connectScanBody =>
      'On the phone: Settings → Connect to server → Scan QR code.';

  @override
  String get welcomeTagline =>
      'Your music on your own computer, and on every device you use.';

  @override
  String get setupLead =>
      'Looplane keeps your music on your own computer. Set it up once; it takes about five minutes.';

  @override
  String get connectLead =>
      'On the computer there is nothing to do: the app finds the server by itself. On a phone:';

  @override
  String get serverGuide => 'Server setup guide';

  @override
  String get tourTapHint => 'Press the highlighted button';

  @override
  String get tourDone => 'Got it';

  @override
  String get tourDiscoverTap =>
      'Open Discover: this is where you find new music.';

  @override
  String get tourDiscoverSearch =>
      'Type a title or an artist, or paste a link from YouTube, SoundCloud or Spotify. Download a song to keep it on this device, or add it online to listen without downloading.';

  @override
  String get tourTowers =>
      'Tower music: the songs of every floor in EToH and TEA. Play a whole tower, or make a playlist from it.';

  @override
  String get tourLibraryTap => 'Now open Library.';

  @override
  String get tourLibrary =>
      'Everything you add lands here. This button picks several songs at once, to add them to a playlist; the heart on a song adds it to Favorites.';

  @override
  String get tourPlaylists => 'Your playlists and Favorites live in Playlists.';

  @override
  String get tourSettingsTap => 'Last stop: open Settings.';

  @override
  String get tourServer =>
      'Connect this device to the server here. On a phone, scan the QR code that the computer shows under Pair a phone.';

  @override
  String get tourGuide =>
      'Change the look and the language, and open this guide again here. New versions appear further down, under App version.';

  @override
  String get appearance => 'Appearance';

  @override
  String get appearanceTheme => 'Theme';

  @override
  String get themeNight => 'Night';

  @override
  String get appearanceBackground => 'Background';

  @override
  String get gradientPlain => 'Plain';

  @override
  String get appearanceStrength => 'Gradient strength';

  @override
  String get strengthSubtle => 'Subtle';

  @override
  String get strengthBalanced => 'Balanced';

  @override
  String get strengthVivid => 'Vivid';

  @override
  String get appearanceAccent => 'Accent color';

  @override
  String get accentGreen => 'Green';

  @override
  String get accentTeal => 'Teal';

  @override
  String get accentLime => 'Lime';

  @override
  String get accentBlue => 'Blue';

  @override
  String get accentIndigo => 'Indigo';

  @override
  String get accentViolet => 'Violet';

  @override
  String get accentFuchsia => 'Fuchsia';

  @override
  String get accentPink => 'Pink';

  @override
  String get accentRose => 'Rose';

  @override
  String get accentGold => 'Gold';

  @override
  String get appearanceTextSize => 'Text size';

  @override
  String get textSmall => 'Small';

  @override
  String get textDefault => 'Default';

  @override
  String get textLarge => 'Large';

  @override
  String get textLarger => 'Larger';

  @override
  String get appearanceCompact => 'Compact lists';

  @override
  String get appearanceCompactHint => 'More songs fit on the screen.';

  @override
  String get appearanceReset => 'Back to default';

  @override
  String get appearancePreview => 'Preview';

  @override
  String get appearancePlayerBar => 'Player bar';

  @override
  String get playerBarCover => 'Song cover';

  @override
  String get playerBarClear => 'See-through';

  @override
  String get playerBarPage => 'Background';

  @override
  String get playerBarBlack => 'Black';

  @override
  String get playerBarAccent => 'Accent';

  @override
  String get appearanceTiles => 'Tiles';

  @override
  String get appearanceTilesHint =>
      'How much of the background shows through tiles, fields and bars';

  @override
  String tilesSeeThrough(int percent) {
    return '$percent% see-through';
  }

  @override
  String get appearanceFont => 'Font';

  @override
  String get fontSystem => 'System';

  @override
  String get themeGlass => 'Glass';

  @override
  String playlistCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n playlists',
      one: '1 playlist',
    );
    return '$_temp0';
  }

  @override
  String get dragToReorder => 'Drag to change the order';

  @override
  String get orderDone => 'Done';

  @override
  String get editPlaylist => 'Edit';

  @override
  String get editPlaylistHint =>
      'Tap − to remove a song; drag its grip, or hold it, to move it.';

  @override
  String get navStatsTab => 'Stats';

  @override
  String get volume => 'Volume';

  @override
  String get removeFromQueue => 'Remove from the queue';

  @override
  String get keyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get keyPlayPause => 'Play or pause';

  @override
  String get keyNextPrev => 'Next or previous song';

  @override
  String get keyVolume => 'Louder or quieter';

  @override
  String get keySearch => 'Search';

  @override
  String get keyFavorite => 'Add the playing song to Favorites, or take it out';

  @override
  String get keySelectAll => 'Select every song in the list';

  @override
  String get keyDelete => 'Remove the selected songs';

  @override
  String get keySpaceName => 'Space';

  @override
  String get keyDeleteName => 'Delete';

  @override
  String get gradNameLooplane => 'Looplane';

  @override
  String get gradNameInstagram => 'Festival';

  @override
  String get gradNameSunset => 'Sunset';

  @override
  String get gradNameOcean => 'Ocean';

  @override
  String get gradNamePurpleLove => 'Purple Love';

  @override
  String get gradNameCoolBlues => 'Cool Blues';

  @override
  String get gradNameMojito => 'Mojito';

  @override
  String get gradNameCosmicFusion => 'Cosmic Fusion';

  @override
  String get gradNameFrost => 'Frost';

  @override
  String get gradNameFlare => 'Flare';

  @override
  String get gradNameSweetMorning => 'Sweet Morning';

  @override
  String get gradNameCelestial => 'Celestial';

  @override
  String get gradNameAmethyst => 'Amethyst';

  @override
  String get gradNameKashmir => 'Kashmir';

  @override
  String get gradNameWitchingHour => 'Witching Hour';

  @override
  String get gradNameNeonLife => 'Neon Life';

  @override
  String get gradNameBlurryBeach => 'Blurry Beach';

  @override
  String get gradNameBloodyMary => 'Bloody Mary';

  @override
  String get gradNameMoonlitAsteroid => 'Moonlit Asteroid';
}
