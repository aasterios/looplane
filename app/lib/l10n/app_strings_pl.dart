// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_strings.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppStringsPl extends AppStrings {
  AppStringsPl([String locale = 'pl']) : super(locale);

  @override
  String get cancel => 'Anuluj';

  @override
  String get save => 'Zapisz';

  @override
  String get delete => 'Usuń';

  @override
  String get download => 'Pobierz';

  @override
  String get more => 'Więcej';

  @override
  String get selectSeveral => 'Zaznacz kilka';

  @override
  String get tryAgain => 'Spróbuj ponownie';

  @override
  String get downloadAll => 'Pobierz wszystkie';

  @override
  String get previous => 'Poprzedni';

  @override
  String get next => 'Następny';

  @override
  String get close => 'Zamknij';

  @override
  String get hide => 'Ukryj';

  @override
  String get show => 'Pokaż';

  @override
  String get refresh => 'Odśwież';

  @override
  String get noServerConnection => 'Brak połączenia z serwerem.';

  @override
  String get playAction => 'Odtwórz';

  @override
  String get playAll => 'Odtwórz całą';

  @override
  String get createPlaylist => 'Utwórz playlistę';

  @override
  String get keep => 'Zachowaj';

  @override
  String get stopSelecting => 'Zakończ zaznaczanie';

  @override
  String get selectAll => 'Zaznacz wszystkie';

  @override
  String get deselectAll => 'Odznacz wszystkie';

  @override
  String get addSongs => 'Dodaj utwory';

  @override
  String get addToFavorites => 'Dodaj do Ulubionych';

  @override
  String get removeFromFavorites => 'Usuń z Ulubionych';

  @override
  String get queueTitle => 'Kolejka';

  @override
  String get listeningHistory => 'Historia słuchania';

  @override
  String get podcasts => 'Podcasty';

  @override
  String get deleteFromLibrary => 'Usuń z biblioteki';

  @override
  String get connectToServer => 'Połącz z serwerem';

  @override
  String get pairPhone => 'Sparuj telefon';

  @override
  String get rename => 'Zmień nazwę';

  @override
  String get playNext => 'Zagraj następny';

  @override
  String get addToQueue => 'Dodaj do kolejki';

  @override
  String get allYears => 'Wszystkie lata';

  @override
  String get downloadToPlaylist => 'Pobierz do playlisty';

  @override
  String get whatToKeep => 'Co trzymać na telefonie';

  @override
  String get autoDownloadEpisodes => 'Pobieraj nowe odcinki automatycznie';

  @override
  String get stopFollowing => 'Przestań obserwować';

  @override
  String get addPodcast => 'Dodaj podcast';

  @override
  String get syncLog => 'Dziennik synchronizacji';

  @override
  String get listenTime => 'Czas słuchania';

  @override
  String get mostPlayed => 'Najczęściej słuchane';

  @override
  String get shuffleOn => 'Losowo: włączone';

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
  String get playbackChannel => 'Odtwarzanie';

  @override
  String get settingsTitle => 'Ustawienia';

  @override
  String get languageTitle => 'Language / Idioma / Język';

  @override
  String get backgroundPlayTitle => 'Granie przy wygaszonym ekranie';

  @override
  String get backgroundPlayText =>
      'Żeby muzyka grała godzinami bez przerw, pozwól Looplane działać bez ograniczeń baterii. Android zapyta o to w następnym oknie.';

  @override
  String get notNow => 'Nie teraz';

  @override
  String get allow => 'Pozwól';

  @override
  String get musicFolder => 'Folder z muzyką';

  @override
  String get addOwnFiles => 'Dodaj własne pliki';

  @override
  String get addOwnFilesHint =>
      'Wrzuć tu MP3, M4A, FLAC… Looplane doda je do biblioteki i wyśle na telefon.';

  @override
  String get folderOpenFailed => 'Nie udało się otworzyć folderu.';

  @override
  String libraryCounts(Object total, Object here) {
    return 'Utworów: $total, na tym urządzeniu: $here';
  }

  @override
  String usedSpace(Object size) {
    return 'Zajęte miejsce: $size MB';
  }

  @override
  String get batteryUnlimited => 'Odtwarzanie w tle bez limitu baterii';

  @override
  String get batteryOn =>
      'Włączone: Android nie zatrzyma muzyki przy wygaszonym ekranie.';

  @override
  String get batteryOff =>
      'Wyłączone: Android może zatrzymać długie odtwarzanie.';

  @override
  String get turnOn => 'Włącz';

  @override
  String get appVersion => 'Wersja aplikacji';

  @override
  String get whatsNew => 'Co nowego';

  @override
  String get whatsNewHint => 'Zmiany w kolejnych wersjach';

  @override
  String get serverOnline => 'Połączono z serwerem';

  @override
  String get serverUnreachable => 'Serwer nieosiągalny';

  @override
  String get serverRejectedToken => 'Serwer odrzucił token';

  @override
  String get serverChecking => 'Sprawdzam połączenie…';

  @override
  String get serverNotConnected => 'Nie połączono z serwerem';

  @override
  String get serverNeeded =>
      'Wyszukiwanie i pobieranie wymagają połączenia z komputerem.';

  @override
  String get checkAgain => 'Sprawdź ponownie';

  @override
  String get changeServer => 'Zmień serwer';

  @override
  String get pairPhoneHint =>
      'Pokaż kod QR do zeskanowania w Looplane na telefonie';

  @override
  String get momentAgo => 'przed chwilą';

  @override
  String minutesAgo(Object minutes) {
    return '$minutes min temu';
  }

  @override
  String hoursAgo(Object hours) {
    return '$hours godz. temu';
  }

  @override
  String syncError(Object error) {
    return 'Błąd: $error';
  }

  @override
  String get syncWaitingWifi =>
      'Zmiany zsynchronizowane. Pliki pobiorą się po połączeniu z Wi-⁠Fi.';

  @override
  String syncLast(Object when) {
    return 'Ostatnio: $when';
  }

  @override
  String get syncNever => 'Jeszcze nie synchronizowano.';

  @override
  String get syncTitle => 'Synchronizacja';

  @override
  String get syncNow => 'Synchronizuj teraz';

  @override
  String syncPendingCount(Object count) {
    return 'Czeka na wysłanie: $count';
  }

  @override
  String get syncPendingHint =>
      'Zmiany zrobione bez połączenia. Wyślą się, gdy serwer będzie dostępny.';

  @override
  String get wifiOnly => 'Pobieraj pliki tylko przez Wi-⁠Fi';

  @override
  String get wifiOnlyHint =>
      'Na danych komórkowych synchronizują się tylko zmiany (bez plików MP3).';

  @override
  String get syncLogHint => 'Co się zmieniło, konflikty i błędy';

  @override
  String get wholeLibrary => 'Całą bibliotekę';

  @override
  String onlySelectedCount(Object count) {
    return 'Tylko wybrane playlisty ($count). Reszta gra z serwera, gdy jest połączenie.';
  }

  @override
  String get onlySelected => 'Tylko wybrane playlisty';

  @override
  String get onlySelectedHint =>
      'Pliki spoza nich zostaną usunięte z telefonu (zostają na serwerze).';

  @override
  String get noPlaylistsStage =>
      'Nie masz jeszcze playlist. Tworzenie playlist pojawi się w etapie 5.';

  @override
  String get logEmpty => 'Na razie pusto.';

  @override
  String get toolsUpdating =>
      'Serwer aktualizuje narzędzia (zaczeka, aż skończą się trwające pobierania).';

  @override
  String get toolsChecking => 'Sprawdzam…';

  @override
  String get toolsOffline => 'Widoczne po połączeniu z serwerem.';

  @override
  String get toolsNeverChecked => 'jeszcze nie sprawdzano';

  @override
  String toolsCheckedAt(Object when) {
    return 'sprawdzono $when';
  }

  @override
  String toolsSubtitle(Object versions, Object when, Object result) {
    return '$versions\nAktualizują się co tydzień; $when.$result';
  }

  @override
  String get toolsTitle => 'Narzędzia do pobierania';

  @override
  String get update => 'Aktualizuj';

  @override
  String updateAvailable(Object version) {
    return 'Na komputerze jest nowa wersja Looplane ($version). Zainstalujesz ją w Ustawieniach.';
  }

  @override
  String get allowInstall => 'Pozwól na instalację';

  @override
  String get allowInstallText =>
      'Android musi raz pozwolić Looplane instalować aktualizacje. W ustawieniach, które się otworzą, włącz „Zezwalaj z tego źródła” i wróć tutaj. Instalacja ruszy sama.';

  @override
  String get openSettings => 'Otwórz ustawienia';

  @override
  String downloadingVersion(Object version, Object size, Object percent) {
    return 'Pobieram wersję $version ($size MB)… $percent';
  }

  @override
  String installedWithError(Object current, Object error) {
    return 'Zainstalowana: $current.\n$error';
  }

  @override
  String installedChecking(Object current) {
    return 'Zainstalowana: $current. Sprawdzam serwer…';
  }

  @override
  String installedWillCheck(Object current) {
    return 'Zainstalowana: $current. Sprawdzę po połączeniu z serwerem.';
  }

  @override
  String installedNoRelease(Object current) {
    return 'Zainstalowana: $current. Na serwerze nie ma jeszcze wersji do instalacji.';
  }

  @override
  String installedAndServer(Object current, Object version) {
    return 'Zainstalowana: $current. Na serwerze: $version. Muzyka i ustawienia zostaną.';
  }

  @override
  String upToDate(Object current) {
    return 'Masz najnowszą wersję ($current).';
  }

  @override
  String get install => 'Zainstaluj';

  @override
  String get check => 'Sprawdź';

  @override
  String get nextVersion => 'W następnej wersji';

  @override
  String versionNumber(Object version) {
    return 'Wersja $version';
  }

  @override
  String get downloadsTooltip => 'Pobierane';

  @override
  String get nothingDownloading => 'Nic się teraz nie pobiera.';

  @override
  String get hideFailed => 'Ukryj nieudane';

  @override
  String get clearHistoryTitle => 'Wyczyścić historię?';

  @override
  String get clearHistoryText =>
      'Historia i statystyki zostaną wyczyszczone tylko na tym urządzeniu. Na serwerze i na pozostałych urządzeniach zostają w całości. Utwory zostają w Bibliotece.';

  @override
  String get clear => 'Wyczyść';

  @override
  String get clearHistory => 'Wyczyść historię';

  @override
  String get recentTab => 'Ostatnio';

  @override
  String get mostTab => 'Najczęściej';

  @override
  String playedTimes(Object count) {
    return 'odtworzono $count×';
  }

  @override
  String get historyEmpty =>
      'Tu pojawią się utwory, których słuchasz (liczą się po 30 sekundach).';

  @override
  String todayAt(Object time) {
    return 'dziś $time';
  }

  @override
  String yesterdayAt(Object time) {
    return 'wczoraj $time';
  }

  @override
  String get navLibrary => 'Biblioteka';

  @override
  String get navDiscover => 'Odkrywaj';

  @override
  String get navPlaylists => 'Playlisty';

  @override
  String get navStats => 'Statystyki';

  @override
  String scanSummary(
    Object total,
    Object added,
    Object updated,
    Object removed,
  ) {
    return 'Utworów: $total. Nowe: $added, zmienione: $updated, usunięte: $removed.';
  }

  @override
  String get sort => 'Sortuj';

  @override
  String get refreshAndSync => 'Odśwież i synchronizuj';

  @override
  String get searchLibraryHint => 'Szukaj w bibliotece';

  @override
  String get noSearchMatches => 'Nic nie pasuje do wyszukiwania.';

  @override
  String trackCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n utworu',
      many: '$n utworów',
      few: '$n utwory',
      one: '1 utwór',
    );
    return '$_temp0';
  }

  @override
  String songsLabel(int n) {
    return '$n utworów';
  }

  @override
  String timesPlayed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n odtworzenia',
      many: '$n odtworzeń',
      few: '$n odtworzenia',
      one: '1 odtworzenie',
    );
    return '$_temp0';
  }

  @override
  String get neverPlayed => 'nie słuchano';

  @override
  String get libraryHintPhone =>
      'Utwory z serwera pobiorą się same, gdy telefon połączy się z serwerem (Ustawienia → Serwer).';

  @override
  String get libraryHintPc => 'Looplane czyta pliki z folderu serwera.';

  @override
  String get libraryEmpty =>
      'Nie masz jeszcze utworów. Przejdź do Szukaj, żeby coś dodać.';

  @override
  String libraryFolderHint(Object hint, Object folder) {
    return '$hint\nFolder: $folder';
  }

  @override
  String get shuffle => 'Losowo';

  @override
  String get fullPlayer => 'Pełny odtwarzacz';

  @override
  String get addToLibraryOnline => 'Dodaj do Biblioteki (online)';

  @override
  String get downloadToLibrary => 'Pobierz do Biblioteki';

  @override
  String get endlessOnLong =>
      'Graj bez końca: włączone (po kolejce gra losowo z playlisty albo biblioteki)';

  @override
  String get endlessOff => 'Graj bez końca: wyłączone';

  @override
  String get endlessTurnedOff => 'Graj bez końca: wyłączone.';

  @override
  String get endlessTurnedOn =>
      'Graj bez końca: gdy kolejka się skończy, zagra dalej losowo z tej playlisty albo biblioteki.';

  @override
  String get sleepTimer => 'Wyłącznik czasowy';

  @override
  String sleepMinutes(int n) {
    return '$n minut';
  }

  @override
  String sleepHours(num hours, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$text godziny',
      one: '1 godzina',
    );
    return '$_temp0';
  }

  @override
  String get afterThisSong => 'Po tym utworze';

  @override
  String get sleepOff => 'Wyłącz wyłącznik';

  @override
  String get sleepTurnedOff => 'Wyłącznik czasowy wyłączony.';

  @override
  String get sleepAfterSong => 'Muzyka zatrzyma się po tym utworze.';

  @override
  String sleepInMinutes(int minutes) {
    return 'Muzyka ucichnie za $minutes min (ostatnie 10 sekund ściszanie).';
  }

  @override
  String get sleepAfterShort => 'po utworze';

  @override
  String sleepTimerLeft(Object left) {
    return 'Wyłącznik czasowy: $left';
  }

  @override
  String get playbackSpeed => 'Prędkość odtwarzania (długie nagrania)';

  @override
  String get saveQueueTitle => 'Zapisz kolejkę jako playlistę';

  @override
  String savedPlaylist(Object name, Object count) {
    return 'Zapisano „$name” ($count).';
  }

  @override
  String get collapse => 'Zwiń';

  @override
  String get nothingPlaying => 'Nic nie gra.';

  @override
  String get inTowers => 'W wieżach';

  @override
  String get nextUpPrefix => 'Następny: ';

  @override
  String get pause => 'Pauza';

  @override
  String get shuffleOff => 'Losowo: wyłączone';

  @override
  String get repeatOff => 'Powtarzanie: wyłączone';

  @override
  String get repeatAll => 'Powtarzanie: całość';

  @override
  String get repeatOne => 'Powtarzanie: jeden utwór';

  @override
  String get unmute => 'Włącz dźwięk';

  @override
  String get mute => 'Wycisz';

  @override
  String get maxVolume => 'Najgłośniej';

  @override
  String get newPlaylist => 'Nowa playlista';

  @override
  String onDeviceCount(Object count, Object here, int total) {
    return '$count · $here z $total na urządzeniu';
  }

  @override
  String get historySubtitle => 'Ostatnio i najczęściej słuchane';

  @override
  String get podcastsSubtitle => 'Obserwowane podcasty i ich odcinki';

  @override
  String get noPlaylists =>
      'Nie masz jeszcze playlist.\nUtwórz pierwszą przyciskiem na dole albo przytrzymaj utwory w Bibliotece i wybierz „Dodaj do playlisty”.';

  @override
  String removeFilesText(Object name) {
    return 'Usuwam pliki „$name” z tego urządzenia. Utwory z innych pobranych playlist zostają; Biblioteka i playlista się nie zmieniają.';
  }

  @override
  String copyMade(Object name) {
    return 'Utworzono kopię „$name”.';
  }

  @override
  String get deletePlaylistTitle => 'Usunąć playlistę?';

  @override
  String deletePlaylistText(Object name) {
    return 'Playlista „$name” zniknie ze wszystkich urządzeń. Utwory zostają w Bibliotece.';
  }

  @override
  String playlistDeleted(Object name) {
    return 'Usunięto playlistę „$name”.';
  }

  @override
  String get makeCopy => 'Utwórz kopię';

  @override
  String get removeFromDevice => 'Usuń z urządzenia';

  @override
  String get deletePlaylist => 'Usuń playlistę';

  @override
  String addedSongs(Object count) {
    return 'Dodano $count.';
  }

  @override
  String get songAlreadyInThis => 'Utwór jest już na tej playliście.';

  @override
  String get allAlreadyInThis => 'Wszystkie już są na tej playliście.';

  @override
  String removedFromPlaylist(Object count) {
    return 'Usunięto z playlisty: $count.';
  }

  @override
  String get undo => 'Cofnij';

  @override
  String get playlistGone => 'Ta playlista została usunięta.';

  @override
  String get removeFromPlaylist => 'Usuń z playlisty';

  @override
  String get noFavorites =>
      'Nie masz jeszcze ulubionych. Dodaj je sercem w odtwarzaczu albo z menu ⋮ przy utworze.';

  @override
  String get playlistEmpty => 'Playlista jest pusta.';

  @override
  String addedOn(Object date) {
    return 'dodano $date';
  }

  @override
  String episodeCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n odcinka',
      many: '$n odcinków',
      few: '$n odcinki',
      one: '1 odcinek',
    );
    return '$_temp0';
  }

  @override
  String get podcastsNeedServer =>
      'Podcasty są na serwerze. Połącz się z nim, żeby nimi zarządzać.\nPobrane odcinki znajdziesz w Bibliotece także bez połączenia.';

  @override
  String get noPodcasts =>
      'Nie obserwujesz jeszcze żadnego podcastu.\nDodaj go po nazwie albo adresem kanału RSS.';

  @override
  String downloadedCount(Object count) {
    return 'pobrane: $count';
  }

  @override
  String latestOn(Object date) {
    return 'ostatni $date';
  }

  @override
  String get autoDownloads => 'Nowe odcinki pobierają się same';

  @override
  String followingDownloading(Object title) {
    return 'Obserwujesz „$title”. Najnowszy odcinek już się pobiera.';
  }

  @override
  String following(Object title) {
    return 'Obserwujesz „$title”.';
  }

  @override
  String get podcastHint => 'Nazwa podcastu albo adres RSS';

  @override
  String get paste => 'Wklej';

  @override
  String get checksHourly => 'Serwer sprawdza kanał co godzinę';

  @override
  String get followFeed => 'Obserwuj ten kanał';

  @override
  String get nothingFoundPodcast =>
      'Nic nie znalazłem. Spróbuj innej nazwy albo wklej adres RSS.';

  @override
  String get follow => 'Obserwuj';

  @override
  String get noNewEpisodes => 'Brak nowych odcinków.';

  @override
  String newEpisodes(Object count) {
    return 'Nowe odcinki: $count.';
  }

  @override
  String get unfollowTitle => 'Przestać obserwować?';

  @override
  String unfollowText(Object title) {
    return '„$title” nie będzie już sprawdzany. Pobrane odcinki zostaną w Bibliotece.';
  }

  @override
  String get episodeNotHere =>
      'Odcinek jeszcze nie dotarł na to urządzenie. Poczekaj na synchronizację.';

  @override
  String get checkEpisodes => 'Sprawdź nowe odcinki';

  @override
  String get rssCopied => 'Skopiowano adres RSS.';

  @override
  String get copyRss => 'Kopiuj adres RSS';

  @override
  String episodesDownloaded(Object episodes, Object downloaded) {
    return '$episodes · pobrane: $downloaded';
  }

  @override
  String lastCheck(Object error) {
    return 'Ostatnie sprawdzenie: $error';
  }

  @override
  String get serverDownloading => 'Serwer już go pobiera';

  @override
  String get saveAsPlaylist => 'Zapisz jako playlistę';

  @override
  String get queueEmpty => 'Kolejka jest pusta.';

  @override
  String get radioNeedsServer => 'Radio działa tylko z połączeniem z serwerem.';

  @override
  String downloadingSee(Object count) {
    return 'Pobieram $count. Postęp widać przy każdym utworze i w zakładce Szukaj.';
  }

  @override
  String get similarSongs => 'Podobne utwory';

  @override
  String get noSimilar => 'Nie znalazłem podobnych utworów.';

  @override
  String basedOn(Object title) {
    return 'Na podstawie: $title';
  }

  @override
  String radioCount(Object count, Object missing) {
    return '$count z YouTube Music, $missing do pobrania';
  }

  @override
  String get searchHintMusic => 'Szukaj piosenek w YouTube Music';

  @override
  String get searchSourceVideos => 'YouTube: filmy i podcasty';

  @override
  String get searchHintVideos => 'Szukaj filmów i podcastów na YouTube';

  @override
  String get searchHintSoundcloud => 'Szukaj na SoundCloud';

  @override
  String get searchHintSpotify =>
      'Wklej link do utworu, playlisty albo albumu ze Spotify';

  @override
  String get searchNothing => 'Nic nie znalazłem.';

  @override
  String get searchFailed => 'Wyszukiwanie się nie udało.';

  @override
  String get clipboardEmpty => 'Schowek jest pusty.';

  @override
  String get linkSent => 'Wysłano link do serwera.';

  @override
  String downloadingCount(Object count) {
    return 'Pobieram $count.';
  }

  @override
  String downloadingCountTo(Object count, Object name) {
    return 'Pobieram $count do „$name”.';
  }

  @override
  String addedTo(Object name, Object count) {
    return 'Dodano do „$name”: $count.';
  }

  @override
  String get pickedInLibrary => 'Zaznaczone utwory już są w Bibliotece.';

  @override
  String pickedInPlaylist(Object name) {
    return 'Zaznaczone utwory już są na „$name”.';
  }

  @override
  String addingOnlineLibrary(Object count) {
    return 'Dodaję online do Biblioteki: $count…';
  }

  @override
  String addingOnlineTo(Object name, Object count) {
    return 'Dodaję online do „$name”: $count…';
  }

  @override
  String selectedCount(Object count) {
    return 'Zaznaczono: $count';
  }

  @override
  String get addPickedToLibrary =>
      'Dodaj zaznaczone do Biblioteki (online, bez pobierania)';

  @override
  String get addPickedToPlaylist =>
      'Dodaj zaznaczone do playlisty (online, bez pobierania)';

  @override
  String get downloadPickedToPlaylist => 'Pobierz zaznaczone do playlisty';

  @override
  String get downloadPicked => 'Pobierz zaznaczone';

  @override
  String get clearSearch => 'Wyczyść';

  @override
  String get pasteLink => 'Wklej link';

  @override
  String get spotifyCollection => 'Playlista albo album ze Spotify';

  @override
  String get spotifyLink => 'Link do Spotify';

  @override
  String get linkWord => 'Link';

  @override
  String get spotifyCollectionText =>
      'Ze Spotify biorę tylko listę tytułów i wykonawców. Każdy utwór znajdę na YouTube Music; zanim cokolwiek pobiorę, pokażę Ci dopasowania do sprawdzenia.';

  @override
  String get spotifyTrackText =>
      'Ze Spotify biorę tylko tytuł i wykonawcę. Znajdę ten utwór na YouTube Music i pokażę Ci dopasowanie do zatwierdzenia.';

  @override
  String get otherLinkText =>
      'Serwer pobierze utwór z tego linku: YouTube, SoundCloud albo inny serwis, który obsługuje yt-dlp (np. Mixcloud, Vimeo). Serwisów z zabezpieczeniem przed botami (Newgrounds, Bandcamp) ani z DRM Looplane nie obsługuje.';

  @override
  String get showSongs => 'Pokaż utwory';

  @override
  String get findAndMatch => 'Znajdź i dopasuj';

  @override
  String get spotifyNoSearch =>
      'W Spotify nie da się szukać bez klucza API. Skopiuj w Spotify link do utworu, playlisty albo albumu (Udostępnij → Kopiuj link) i wklej go tutaj.';

  @override
  String get searchPrompt =>
      'Wpisz tytuł albo wykonawcę.\nMożesz też wkleić link.';

  @override
  String get listeningNeedsServer =>
      'Słuchanie online wymaga połączenia z serwerem.';

  @override
  String willPlayNextHit(Object title) {
    return 'Zagra jako następne: $title';
  }

  @override
  String loadingTitle(Object title) {
    return 'Wczytuję „$title”…';
  }

  @override
  String get inLibraryNotDownloaded => 'W Bibliotece online (niepobrany)';

  @override
  String get inLibraryOnline => 'Jest w Bibliotece (online)';

  @override
  String get inLibrary => 'Jest w Bibliotece';

  @override
  String get alreadyInLibraryOnline => 'Utwór jest już w Bibliotece (online).';

  @override
  String get alreadyInLibrary => 'Utwór jest już w Bibliotece.';

  @override
  String get addToLibraryNoDownload =>
      'Dodaj do Biblioteki (online, bez pobierania)';

  @override
  String get addToAPlaylistOnline => 'Dodaj do playlisty… (online)';

  @override
  String addToNamedOnline(Object name) {
    return 'Dodaj do „$name” (online)';
  }

  @override
  String playlistGoneNamed(Object name) {
    return 'Playlisty „$name” już nie ma.';
  }

  @override
  String addedHit(Object name, Object title) {
    return 'Dodano do „$name”: $title';
  }

  @override
  String songInPlaylistNamed(Object name) {
    return 'Utwór jest już na playliście „$name”.';
  }

  @override
  String isOn(Object name) {
    return 'Jest na „$name”';
  }

  @override
  String get listenOnline => 'Słuchaj online';

  @override
  String get addingPlaylistTitle => 'Dodawaj do playlisty';

  @override
  String get choosePlaylistForClicks =>
      'Wybierz playlistę: każdy kliknięty utwór trafi do niej';

  @override
  String get choosePlaylistTooltip =>
      'Przyciski playlisty przy wynikach (online i z pobraniem) dodają wtedy od razu do niej';

  @override
  String addingToNamed(Object name) {
    return 'Dodaję do playlisty: $name';
  }

  @override
  String get changePlaylist => 'Zmień playlistę';

  @override
  String get stopAddingToPlaylist => 'Nie dodawaj do playlisty';

  @override
  String willGoTo(Object name) {
    return 'Trafi do „$name”';
  }

  @override
  String get addToPlaylistDots => 'Dodaj do playlisty…';

  @override
  String get downloadToPlaylistDots => 'Pobierz do playlisty…';

  @override
  String addToNamed(Object name) {
    return 'Dodaj do „$name”';
  }

  @override
  String downloadToNamed(Object name) {
    return 'Pobierz do „$name”';
  }

  @override
  String get downloadedInLibrary => 'Pobrany, jest w Bibliotece';

  @override
  String retryDownload(Object error) {
    return 'Ponów pobieranie ($error)';
  }

  @override
  String get didNotWork => 'nie udało się';

  @override
  String get downloadOnlineOnly => 'Pobierz (teraz jest tylko online)';

  @override
  String get downloadToDevice => 'Pobierz na to urządzenie';

  @override
  String get addAndDownload => 'Dodaj do Biblioteki i pobierz';

  @override
  String get spotifyReading =>
      'Czytam dane ze Spotify i szukam na YouTube Music…';

  @override
  String get spotifySong => 'Utwór ze Spotify';

  @override
  String get isThisTheSong => 'Czy to ten utwór? Wybierz wersję do pobrania:';

  @override
  String get notOnYtMusic => 'Nie znalazłem tego utworu na YouTube Music.';

  @override
  String get matchSure => 'Pewne dopasowanie';

  @override
  String get matchPossible => 'Możliwe dopasowanie';

  @override
  String get matchWeak => 'Słabe dopasowanie';

  @override
  String get onlineOnly => 'Wyszukiwanie i dodawanie działają tylko online.';

  @override
  String get serverRejectsDevice =>
      'Serwer nie przyjmuje już tego urządzenia. Połącz je ponownie.';

  @override
  String get connectToSearch =>
      'Żeby szukać i dodawać muzykę, połącz to urządzenie z serwerem na komputerze.';

  @override
  String get serverConnected => 'Połączono z serwerem.';

  @override
  String get noServerOnThisPc =>
      'Nie znalazłem serwera na tym komputerze. Czy jest uruchomiony?';

  @override
  String get scanInstructions =>
      'Na komputerze otwórz Looplane → Ustawienia → „Sparuj telefon” i zeskanuj pokazany kod.';

  @override
  String get scanQr => 'Zeskanuj kod QR';

  @override
  String get orTypeManually => 'Albo wpisz ręcznie';

  @override
  String get connectLocal => 'Połącz z serwerem na tym komputerze';

  @override
  String get serverAddress => 'Adres serwera';

  @override
  String get addressExample => 'np. 192.168.1.20:5000';

  @override
  String get connect => 'Połącz';

  @override
  String get notLooplaneCode => 'To nie jest kod Looplane.';

  @override
  String get scanFromComputer => 'Zeskanuj kod z komputera';

  @override
  String get noCameraAccess =>
      'Looplane nie ma dostępu do aparatu. Zezwól na niego w ustawieniach Androida.';

  @override
  String cameraError(Object error) {
    return 'Aparat nie działa: $error';
  }

  @override
  String get noLanAddress =>
      'Nie znalazłem adresu tego komputera w sieci domowej. Sprawdź, czy serwer działa i czy komputer jest podłączony do sieci.';

  @override
  String get onPhoneDo =>
      'Na telefonie: Ustawienia → Połącz z serwerem → Zeskanuj kod QR.';

  @override
  String tailscaleAddress(Object address) {
    return 'Adres (Tailscale): $address';
  }

  @override
  String homeAddress(Object address) {
    return 'Adres w domu: $address';
  }

  @override
  String awayAddress(Object addresses) {
    return 'Poza domem (Tailscale): $addresses';
  }

  @override
  String get noAwayAccess =>
      'Poza domem telefon nie połączy się z serwerem. Żeby to działało, zainstaluj Tailscale (opis w README) i sparuj telefon ponownie.';

  @override
  String get hideToken => 'Ukryj token';

  @override
  String get showToken => 'Pokaż token';

  @override
  String get copyToken => 'Kopiuj token';

  @override
  String get tokenCopied => 'Token skopiowany.';

  @override
  String get qrWarning =>
      'Kod daje pełny dostęp do Twojej muzyki. Nie pokazuj go innym osobom.';

  @override
  String downloadingSongsNumber(int n) {
    return 'Pobieram $n utworów.';
  }

  @override
  String downloadingIntoPlaylist(int n, Object name) {
    return 'Pobieram $n utworów. Playlista „$name” zapełni się, gdy serwer je pobierze.';
  }

  @override
  String chooseVersion(Object title) {
    return 'Wybierz wersję: $title';
  }

  @override
  String get spotifyImport => 'Import ze Spotify';

  @override
  String get spotifyReadingList => 'Czytam listę utworów ze Spotify…';

  @override
  String createNamedPlaylist(Object name) {
    return 'Utwórz playlistę „$name”';
  }

  @override
  String downloadSelectedCount(Object count) {
    return 'Pobierz zaznaczone ($count)';
  }

  @override
  String get albumWord => 'Album';

  @override
  String get playlistWord => 'Playlista';

  @override
  String searchingYtMusic(Object matched, Object total) {
    return 'Szukam na YouTube Music: $matched z $total…';
  }

  @override
  String matchedSummary(int n) {
    return '$n utworów. Zaznaczone pewne dopasowania; sprawdź resztę.';
  }

  @override
  String get notFoundYtMusic => 'Nie znalazłem na YouTube Music';

  @override
  String get alreadyThere => 'Już w Bibliotece';

  @override
  String get otherVersion => 'Inna wersja';

  @override
  String get timeByWeekday => 'Kiedy słuchasz';

  @override
  String get timeByWeekdayDetail => 'Dzień tygodnia × godzina, czas słuchania';

  @override
  String get noHistory => 'Nie ma jeszcze historii słuchania.';

  @override
  String get noHistoryDetail =>
      'Statystyki pojawią się, gdy posłuchasz czegoś na tym urządzeniu albo na telefonie.';

  @override
  String get noListening => 'bez słuchania';

  @override
  String get nothingThatDay => 'Tego dnia nic nie grało.';

  @override
  String get previousDay => 'Poprzedni dzień';

  @override
  String get nextDay => 'Następny dzień';

  @override
  String get previousMonth => 'Poprzedni miesiąc';

  @override
  String get nextMonth => 'Następny miesiąc';

  @override
  String get hoursOfDay => 'Godziny tego dnia';

  @override
  String get clickDay => 'Kliknij dzień, żeby zobaczyć, co wtedy grało';

  @override
  String get clickMonth => 'Wybierz miesiąc';

  @override
  String get calendar => 'Kalendarz';

  @override
  String get songsTab => 'Utwory';

  @override
  String get artistsTab => 'Wykonawcy';

  @override
  String get allTime => 'Zawsze';

  @override
  String get earlier => 'Wcześniej';

  @override
  String get later => 'Później';

  @override
  String get allArtists => 'Wszyscy wykonawcy';

  @override
  String get artistNothing => 'W tym okresie nic tego wykonawcy nie grało.';

  @override
  String get nothingCounted =>
      'W tym okresie żaden utwór nie grał dłużej niż 30 s, więc nic się nie liczy jako odsłuchanie.';

  @override
  String get showMore => 'Pokaż więcej';

  @override
  String get playArtist => 'Odtwórz utwory wykonawcy';

  @override
  String get songDeleted => 'Utwór usunięty z biblioteki';

  @override
  String get playsLabel => 'Odsłuchane utwory';

  @override
  String distinctSongs(Object count) {
    return 'różnych: $count';
  }

  @override
  String get librarySongs => 'Utwory w bibliotece';

  @override
  String get withAppFor => 'Z Looplane od';

  @override
  String elapsedAgo(Object time) {
    return '$time temu';
  }

  @override
  String get unknownDate => 'nieznana';

  @override
  String get addedToLibraryLabel => 'Dodano do biblioteki';

  @override
  String get playsRow => 'Odsłuchania';

  @override
  String get lastPlayed => 'Ostatnio słuchany';

  @override
  String get notYet => 'jeszcze nie';

  @override
  String get inPlaylists => 'Na playlistach';

  @override
  String addedValue(Object date) {
    return 'dodano $date';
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
  String get mapView => 'Mapa';

  @override
  String get listView => 'Lista';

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
      'Tego utworu nie ma na tym urządzeniu. Połącz się z serwerem, żeby go posłuchać.';

  @override
  String get playlistNameHint => 'Nazwa playlisty';

  @override
  String get newPlaylistDots => 'Nowa playlista…';

  @override
  String addCountToPlaylist(Object count) {
    return 'Dodaj $count do playlisty';
  }

  @override
  String createdPlaylist(Object name, Object count) {
    return 'Utworzono „$name” ($count).';
  }

  @override
  String skippedAlready(Object count) {
    return ' Pominięto $count: już tam były.';
  }

  @override
  String addedCountTo(Object count, Object name, Object skipped) {
    return 'Dodano $count do „$name”.$skipped';
  }

  @override
  String songAlreadyOn(Object name) {
    return 'Utwór jest już na playliście „$name”.';
  }

  @override
  String allAlreadyOn(Object name) {
    return 'Wszystkie już są na „$name”.';
  }

  @override
  String get deleteFromLibraryTitle => 'Usunąć z biblioteki?';

  @override
  String deleteFromLibraryText(Object what) {
    return '$what zniknie z serwera, ze wszystkich urządzeń i ze wszystkich playlist. Tego nie da się cofnąć, ale można później pobrać ponownie.';
  }

  @override
  String deleteCount(Object count) {
    return 'Usuń $count';
  }

  @override
  String get serverWillLearn => ' Serwer dowie się o tym po połączeniu.';

  @override
  String deletedWhat(Object what, Object note) {
    return 'Usunięto: $what.$note';
  }

  @override
  String willPlayNext(Object what) {
    return 'Zagra jako następne: $what';
  }

  @override
  String addedToQueue(Object what) {
    return 'Dodano do kolejki: $what';
  }

  @override
  String addedToFavorites(Object what) {
    return 'Dodano do Ulubionych: $what';
  }

  @override
  String removedFromFavorites(Object what) {
    return 'Usunięto z Ulubionych: $what';
  }

  @override
  String downloadingTitle(Object title) {
    return 'Pobieram „$title”…';
  }

  @override
  String get similarRadio => 'Podobne utwory (radio)';

  @override
  String get songStats => 'Statystyki utworu';

  @override
  String get onlineOnlyNow => 'Teraz jest tylko online';

  @override
  String get removeFromThisPlaylist => 'Usuń z tej playlisty';

  @override
  String get onlineSong =>
      'Utwór online: nie jest pobrany, serwer wczytuje go z sieci przy słuchaniu';

  @override
  String get notOnDevice => 'Nie ma go na tym urządzeniu (gra z serwera)';

  @override
  String selectedColon(Object count) {
    return 'Zaznaczone: $count';
  }

  @override
  String get playShuffled => 'Odtwórz losowo';

  @override
  String get playNextMany => 'Zagraj następne';

  @override
  String get refreshSyncServer => 'Odśwież (synchronizuj z serwerem)';

  @override
  String get offlineShowing =>
      'Brak połączenia z serwerem. Pokazuję to, co jest na tym urządzeniu.';

  @override
  String get wholePlaylistHere => 'Cała playlista jest na tym urządzeniu';

  @override
  String get downloadingFiles => 'Pobieram pliki…';

  @override
  String downloadPlaylist(Object count, Object size) {
    return 'Pobierz całą playlistę (brakuje: $count, $size)';
  }

  @override
  String willDownloadLater(Object name) {
    return 'Brak połączenia z serwerem. Pobiorę „$name”, gdy wróci.';
  }

  @override
  String downloadingNamed(Object name, Object what) {
    return 'Pobieram „$name”: $what.';
  }

  @override
  String willDownloadWifi(Object name) {
    return 'Pobiorę „$name” przez Wi-⁠Fi (w Ustawieniach jest pobieranie tylko przez Wi-⁠Fi).';
  }

  @override
  String addToNamedTitle(Object title) {
    return 'Dodaj do „$title”';
  }

  @override
  String get add => 'Dodaj';

  @override
  String addCount(Object count) {
    return 'Dodaj $count';
  }

  @override
  String selectAllCount(Object count) {
    return 'Zaznacz wszystkie ($count)';
  }

  @override
  String selectAllFound(Object count) {
    return 'Zaznacz wszystkie znalezione ($count)';
  }

  @override
  String get alreadyOnPlaylist => 'już na playliście';

  @override
  String addCountSongs(Object count) {
    return 'Dodaj $count';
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
  String get searchMyselfButton => 'Szukaj sam';

  @override
  String loadingPreview(Object title) {
    return 'Wczytuję „$title”…';
  }

  @override
  String playlistWithSongs(Object name, Object count) {
    return 'Playlista „$name”: $count utworów';
  }

  @override
  String playlistSongsCount(int n) {
    return '$n';
  }

  @override
  String addSongsToPlaylistTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Add $n songs to a playlist',
      one: 'Add $n song to a playlist',
    );
    return '$_temp0';
  }

  @override
  String addingSongsTo(int n, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Adding $n songs to „$name”',
      one: 'Adding $n song to „$name”',
    );
    return '$_temp0';
  }

  @override
  String downloadHitsTitle(int n, Object size) {
    return 'Pobrać $n utworów$size?';
  }

  @override
  String aboutMb(Object mb) {
    return ' (ok. $mb MB)';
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
    return 'Link skopiowany: $uri';
  }

  @override
  String get openOnWiki => 'Open on the wiki';

  @override
  String get lobbyMusic => 'Lobby & winroom music';

  @override
  String get sortTitle => 'Tytuł';

  @override
  String get sortArtist => 'Wykonawca';

  @override
  String get sortRecent => 'Ostatnio dodane';

  @override
  String get sortDuration => 'Długość';

  @override
  String get favorites => 'Ulubione';

  @override
  String get statsYears => 'Lata';

  @override
  String get statsMonths => 'Miesiące';

  @override
  String get statsWeeks => 'Tygodnie';

  @override
  String get statsDays => 'Dni';

  @override
  String get statsHours => 'Godziny';

  @override
  String get unknownArtist => 'Nieznany wykonawca';

  @override
  String get monthNames =>
      'styczeń,luty,marzec,kwiecień,maj,czerwiec,lipiec,sierpień,wrzesień,październik,listopad,grudzień';

  @override
  String get monthNamesInDate =>
      'stycznia,lutego,marca,kwietnia,maja,czerwca,lipca,sierpnia,września,października,listopada,grudnia';

  @override
  String get weekdayShort => 'pon,wt,śr,czw,pt,sob,nd';

  @override
  String get weekdayNames =>
      'poniedziałek,wtorek,środa,czwartek,piątek,sobota,niedziela';

  @override
  String get monthShort => 'sty,lut,mar,kwi,maj,cze,lip,sie,wrz,paź,lis,gru';

  @override
  String dateLong(int day, Object month, int year) {
    return '$day $month $year';
  }

  @override
  String dayAndMonth(int day, Object month) {
    return '$day $month';
  }

  @override
  String weekInMonth(int from, int to, Object month, int year) {
    return '$from–$to $month $year';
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
      other: '$n roku',
      many: '$n lat',
      few: '$n lata',
      one: '$n rok',
    );
    return '$_temp0';
  }

  @override
  String elapsedMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n miesiąca',
      many: '$n miesięcy',
      few: '$n miesiące',
      one: '$n miesiąc',
    );
    return '$_temp0';
  }

  @override
  String elapsedDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n dnia',
      many: '$n dni',
      few: '$n dni',
      one: '$n dzień',
    );
    return '$_temp0';
  }

  @override
  String skippedFloors(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Skipped $n floors without a link',
      one: 'Skipped $n floor without a link',
    );
    return '$_temp0';
  }

  @override
  String floorsInTowers(int floors, int towers) {
    String _temp0 = intl.Intl.pluralLogic(
      floors,
      locale: localeName,
      other: '$floors floors',
      one: '$floors floor',
    );
    String _temp1 = intl.Intl.pluralLogic(
      towers,
      locale: localeName,
      other: '$towers towers',
      one: '$towers tower',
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
  String get devVersion => 'wersja deweloperska';

  @override
  String get dlStarting => 'Wysyłam do serwera…';

  @override
  String get dlQueued => 'W kolejce na serwerze';

  @override
  String dlServer(int percent) {
    return 'Serwer pobiera $percent%';
  }

  @override
  String dlConverting(int percent) {
    return 'Serwer przygotowuje MP3 $percent%';
  }

  @override
  String dlToDevice(int percent) {
    return 'Przesyłam na to urządzenie $percent%';
  }

  @override
  String get dlDone => 'Gotowe';

  @override
  String get dlFailed => 'Nie udało się';

  @override
  String get dlCouldNot => 'Nie udało się pobrać utworu.';

  @override
  String dlSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Pobieram $n utworu',
      many: 'Pobieram $n utworów',
      few: 'Pobieram $n utwory',
      one: 'Pobieram $n utwór',
    );
    return '$_temp0';
  }

  @override
  String dlSummaryQueued(int n) {
    return ' ($n w kolejce)';
  }

  @override
  String dlSummaryFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n nie udało się',
      many: '$n nie udało się',
      few: '$n nie udały się',
      one: '$n nie udało się',
    );
    return '$_temp0';
  }

  @override
  String dlAddedOnline(Object what) {
    return 'Dodano do Biblioteki (online): $what';
  }

  @override
  String dlAddedOnlineGone(Object what, Object name) {
    return 'Dodano do Biblioteki (online): $what. Playlisty „$name” już nie ma.';
  }

  @override
  String dlAddedToOnline(Object name, Object what) {
    return 'Dodano do „$name” (online): $what';
  }

  @override
  String dlAddedGone(Object title, Object name) {
    return 'Dodano do Biblioteki: $title. Playlisty „$name” już nie ma.';
  }

  @override
  String dlAddedTo(Object name, Object title) {
    return 'Dodano do „$name”: $title';
  }

  @override
  String dlSongAlready(Object name, Object title) {
    return 'Utwór jest już na playliście „$name”: $title';
  }

  @override
  String dlAddedLibrary(Object title) {
    return 'Dodano do Biblioteki: $title';
  }

  @override
  String get errNoSpace => 'Na urządzeniu brakuje miejsca.';

  @override
  String get errWrite => 'Nie udało się zapisać pliku na urządzeniu.';

  @override
  String get errBadResponse =>
      'Serwer odpowiedział w niezrozumiały sposób. Zaktualizuj serwer i aplikację.';

  @override
  String get errGeneric => 'Coś poszło nie tak. Spróbuj ponownie.';

  @override
  String get errConflict => 'Na serwerze jest nowsza wersja tej playlisty.';

  @override
  String get errToken =>
      'Serwer nie przyjął tokenu. Sparuj urządzenie ponownie.';

  @override
  String errStatus(int code) {
    return 'Serwer zwrócił błąd ($code).';
  }

  @override
  String errFileStatus(int code) {
    return 'Nie udało się pobrać pliku z serwera ($code).';
  }

  @override
  String get errIncomplete =>
      'Plik pobrał się niekompletnie. Spróbuj ponownie.';

  @override
  String get errChecksum =>
      'Plik pobrał się z błędem (suma kontrolna się nie zgadza).';

  @override
  String get badAddress => 'Nieprawidłowy adres serwera.';

  @override
  String get enterToken => 'Podaj token.';

  @override
  String get otherProgram =>
      'Pod tym adresem działa inny program, nie serwer Looplane.';

  @override
  String get tokenWrong =>
      'Serwer odrzucił token. Sprawdź, czy jest przepisany dokładnie.';

  @override
  String cannotConnect(Object url) {
    return 'Nie mogę połączyć się z $url. Sprawdź, czy telefon jest w tej samej sieci co komputer i czy serwer działa.';
  }

  @override
  String copyName(Object name) {
    return '$name (kopia)';
  }

  @override
  String get sharedFolderKeeps =>
      'Na tym komputerze pliki leżą w folderze serwera, więc zostają.';

  @override
  String get keepsWholeLibrary =>
      'To urządzenie trzyma całą Bibliotekę. Żeby zwolnić miejsce, w Ustawieniach wybierz synchronizację tylko wybranych playlist.';

  @override
  String get syncConnecting => 'Łączę';

  @override
  String get syncSending => 'Wysyłam zmiany';

  @override
  String get syncReceiving => 'Pobieram zmiany';

  @override
  String get syncFiles => 'Pobieram pliki';

  @override
  String syncProgressLine(Object phase, int done, int total, Object current) {
    return '$phase: $done z $total ($current)';
  }

  @override
  String logRemoved(Object title) {
    return 'Usunięto z biblioteki: $title';
  }

  @override
  String logSynced(Object count) {
    return 'Synchronizacja: pobrano $count plików.';
  }

  @override
  String logSyncedFailed(Object count, Object failed) {
    return 'Synchronizacja: pobrano $count plików, nieudane: $failed.';
  }

  @override
  String logSyncFailed(Object error) {
    return 'Synchronizacja nie powiodła się: $error';
  }

  @override
  String logServerNewer(Object name) {
    return 'Playlista „$name”: na serwerze była nowsza zmiana z innego urządzenia, zostaje wersja z serwera.';
  }

  @override
  String logSendFailed(Object kind, Object message) {
    return 'Nie udało się wysłać zmiany ($kind): $message';
  }

  @override
  String logReplaced(Object name) {
    return 'Playlista „$name”: nowsza zmiana z innego urządzenia zastąpiła zmianę z tego urządzenia.';
  }

  @override
  String get addToPlaylistAction => 'Dodaj do playlisty';

  @override
  String get noListeningYear => ' · najwięcej w roku';

  @override
  String get earlierMark => '(earlier)';

  @override
  String dayMonthNumeric(Object day, Object month) {
    return '$day.$month';
  }

  @override
  String dateNumeric(Object day, Object month, Object year) {
    return '$day.$month.$year';
  }

  @override
  String get towerPause => 'Pause';

  @override
  String get continueButton => 'Dalej';

  @override
  String get skip => 'Pomiń';

  @override
  String get tutorialNext => 'Dalej';

  @override
  String get getStarted => 'Zaczynamy';

  @override
  String get howToUse => 'Jak używać Looplane';

  @override
  String get tutorialTickHint => 'Zaznacz każdy punkt, żeby przejść dalej.';

  @override
  String get tutorialBack => 'Wstecz';

  @override
  String get tutorialCopy => 'Kopiuj';

  @override
  String get tutorialCopied => 'Skopiowane';

  @override
  String get tutorialSetupTitle => 'Ustaw serwer na komputerze';

  @override
  String get setupUnpack => 'Rozpakuj folder serwera';

  @override
  String get setupUnpackBody =>
      'Rozpakuj Looplane-Server w stałe miejsce, np. C:\\Looplane-Server. Później go nie przenoś.';

  @override
  String get setupInstall => 'Zainstaluj Pythona i ffmpeg';

  @override
  String get setupInstallBody =>
      'Naciśnij klawisz Windows, otwórz Terminal, uruchom po kolei obie linie i zamknij go. Masz już oba? Zaznacz.';

  @override
  String get setupRun => 'Uruchom skrypt instalacyjny';

  @override
  String get setupRunBody =>
      'W folderze serwera kliknij prawym → Otwórz w terminalu i uruchom to. Pobiera biblioteki serwera i ustawia jego start po każdym zalogowaniu.';

  @override
  String get setupFirewall => 'Zezwól w sieci domowej';

  @override
  String get setupFirewallBody =>
      'Gdy Zapora Windows zapyta o pythonw.exe, zezwól tylko w sieciach prywatnych, nie publicznych.';

  @override
  String get setupCheck => 'Sprawdź, czy odpowiada';

  @override
  String get setupCheckBody =>
      'Otwórz ten adres w przeglądarce na komputerze. Powinno pojawić się \"status\":\"ok\".';

  @override
  String get tutorialConnectTitle => 'Połącz urządzenia';

  @override
  String get connectWifi => 'Telefon w tej samej sieci Wi-⁠Fi';

  @override
  String get connectWifiBody =>
      'Podłącz telefon do tej samej sieci Wi-⁠Fi co komputer.';

  @override
  String get connectShow => 'Pokaż kod';

  @override
  String get connectShowBody =>
      'Na komputerze: Ustawienia → Sparuj telefon. Nie pokazuj kodu nikomu innemu: daje dostęp do Twojej biblioteki.';

  @override
  String get connectScan => 'Zeskanuj go telefonem';

  @override
  String get connectScanBody =>
      'Na telefonie: Ustawienia → Połącz z serwerem → Zeskanuj kod QR.';

  @override
  String get welcomeTagline =>
      'Twoja muzyka na twoim komputerze i na każdym twoim urządzeniu.';

  @override
  String get setupLead =>
      'Looplane trzyma twoją muzykę na twoim komputerze. Ustawiasz to raz, zajmuje to około pięciu minut.';

  @override
  String get connectLead =>
      'Na komputerze nic nie trzeba robić: aplikacja sama znajdzie serwer. Na telefonie:';

  @override
  String get serverGuide => 'Instrukcja instalacji serwera';

  @override
  String get tourTapHint => 'Naciśnij podświetlony przycisk';

  @override
  String get tourDone => 'Rozumiem';

  @override
  String get tourDiscoverTap => 'Otwórz „Odkrywaj”: tu znajdziesz nową muzykę.';

  @override
  String get tourDiscoverSearch =>
      'Wpisz tytuł lub wykonawcę albo wklej link z YouTube, SoundCloud lub Spotify. Pobierz utwór, żeby mieć go na tym urządzeniu, albo dodaj go online i słuchaj bez pobierania.';

  @override
  String get tourTowers =>
      'Muzyka wież: piosenki z każdego piętra w EToH i TEA. Odtwórz całą wieżę albo zrób z niej playlistę.';

  @override
  String get tourLibraryTap => 'Teraz otwórz „Biblioteka”.';

  @override
  String get tourLibrary =>
      'Tu trafia wszystko, co dodasz. Ten przycisk zaznacza kilka utworów naraz, żeby dodać je do playlisty; serce przy utworze dodaje go do Ulubionych.';

  @override
  String get tourPlaylists =>
      'Twoje playlisty i Ulubione są w zakładce „Playlisty”.';

  @override
  String get tourSettingsTap => 'Ostatni przystanek: otwórz „Ustawienia”.';

  @override
  String get tourServer =>
      'Tu łączysz to urządzenie z serwerem. Na telefonie zeskanuj kod QR, który komputer pokazuje w „Sparuj telefon”.';

  @override
  String get tourGuide =>
      'Tu zmienisz wygląd i język oraz ponownie otworzysz ten przewodnik. Nowe wersje pojawiają się niżej, w „Wersja aplikacji”.';

  @override
  String get appearance => 'Wygląd';

  @override
  String get appearanceTheme => 'Motyw';

  @override
  String get themeNight => 'Noc';

  @override
  String get appearanceBackground => 'Tło';

  @override
  String get gradientPlain => 'Jednolite';

  @override
  String get appearanceStrength => 'Siła gradientu';

  @override
  String get strengthSubtle => 'Delikatny';

  @override
  String get strengthBalanced => 'Średni';

  @override
  String get strengthVivid => 'Wyrazisty';

  @override
  String get appearanceAccent => 'Kolor akcentu';

  @override
  String get accentGreen => 'Zielony';

  @override
  String get accentTeal => 'Morski';

  @override
  String get accentLime => 'Limonkowy';

  @override
  String get accentBlue => 'Niebieski';

  @override
  String get accentIndigo => 'Indygo';

  @override
  String get accentViolet => 'Fioletowy';

  @override
  String get accentFuchsia => 'Fuksja';

  @override
  String get accentPink => 'Różowy';

  @override
  String get accentRose => 'Malinowy';

  @override
  String get accentGold => 'Złoty';

  @override
  String get appearanceTextSize => 'Rozmiar tekstu';

  @override
  String get textSmall => 'Mały';

  @override
  String get textDefault => 'Domyślny';

  @override
  String get textLarge => 'Duży';

  @override
  String get textLarger => 'Większy';

  @override
  String get appearanceCompact => 'Zwarte listy';

  @override
  String get appearanceCompactHint => 'Na ekranie mieści się więcej utworów.';

  @override
  String get appearanceReset => 'Przywróć domyślny';

  @override
  String get appearancePreview => 'Podgląd';

  @override
  String get appearancePlayerBar => 'Pasek odtwarzacza';

  @override
  String get playerBarCover => 'Okładka utworu';

  @override
  String get playerBarClear => 'Przezroczysty';

  @override
  String get playerBarPage => 'Kolor tła';

  @override
  String get playerBarBlack => 'Czarny';

  @override
  String get playerBarAccent => 'Kolor akcentu';

  @override
  String get appearanceTiles => 'Kafelki';

  @override
  String get appearanceTilesHint =>
      'Ile tła prześwituje przez kafelki, pola i paski';

  @override
  String tilesSeeThrough(int percent) {
    return '$percent% przezroczystości';
  }

  @override
  String get appearanceFont => 'Czcionka';

  @override
  String get fontSystem => 'Systemowa';

  @override
  String get themeGlass => 'Szkło';

  @override
  String playlistCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n playlisty',
      many: '$n playlist',
      few: '$n playlisty',
      one: '1 playlista',
    );
    return '$_temp0';
  }

  @override
  String get dragToReorder => 'Przeciągnij, aby zmienić kolejność';

  @override
  String get orderDone => 'Gotowe';

  @override
  String get editPlaylist => 'Edytuj';

  @override
  String get editPlaylistHint =>
      'Stuknij −, żeby usunąć utwór; przeciągnij go za uchwyt albo przytrzymaj, żeby go przesunąć.';

  @override
  String get navStatsTab => 'Statystyki';

  @override
  String get volume => 'Głośność';

  @override
  String get removeFromQueue => 'Usuń z kolejki';

  @override
  String get keyboardShortcuts => 'Skróty klawiszowe';

  @override
  String get keyPlayPause => 'Odtwarzaj lub wstrzymaj';

  @override
  String get keyNextPrev => 'Następny lub poprzedni utwór';

  @override
  String get keyVolume => 'Głośniej lub ciszej';

  @override
  String get keySearch => 'Szukaj';

  @override
  String get keyFavorite =>
      'Dodaj grany utwór do Ulubionych albo go z nich usuń';

  @override
  String get keySelectAll => 'Zaznacz wszystkie utwory na liście';

  @override
  String get keyDelete => 'Usuń zaznaczone utwory';

  @override
  String get keySpaceName => 'Spacja';

  @override
  String get keyDeleteName => 'Delete';

  @override
  String get gradNameLooplane => 'Looplane';

  @override
  String get gradNameInstagram => 'Festiwal';

  @override
  String get gradNameSunset => 'Zachód słońca';

  @override
  String get gradNameOcean => 'Ocean';

  @override
  String get gradNamePurpleLove => 'Fioletowa miłość';

  @override
  String get gradNameCoolBlues => 'Chłodne błękity';

  @override
  String get gradNameMojito => 'Mojito';

  @override
  String get gradNameCosmicFusion => 'Kosmiczna fuzja';

  @override
  String get gradNameFrost => 'Szron';

  @override
  String get gradNameFlare => 'Rozbłysk';

  @override
  String get gradNameSweetMorning => 'Słodki poranek';

  @override
  String get gradNameCelestial => 'Niebiański';

  @override
  String get gradNameAmethyst => 'Ametyst';

  @override
  String get gradNameKashmir => 'Kaszmir';

  @override
  String get gradNameWitchingHour => 'Godzina czarownic';

  @override
  String get gradNameNeonLife => 'Neonowe życie';

  @override
  String get gradNameBlurryBeach => 'Rozmyta plaża';

  @override
  String get gradNameBloodyMary => 'Krwawa Mary';

  @override
  String get gradNameMoonlitAsteroid => 'Asteroida w blasku księżyca';
}
