// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_strings.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppStringsEs extends AppStrings {
  AppStringsEs([String locale = 'es']) : super(locale);

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get delete => 'Eliminar';

  @override
  String get download => 'Descargar';

  @override
  String get more => 'Más';

  @override
  String get selectSeveral => 'Seleccionar varias';

  @override
  String get tryAgain => 'Reintentar';

  @override
  String get downloadAll => 'Descargar todo';

  @override
  String get previous => 'Anterior';

  @override
  String get next => 'Siguiente';

  @override
  String get close => 'Cerrar';

  @override
  String get hide => 'Ocultar';

  @override
  String get show => 'Mostrar';

  @override
  String get refresh => 'Actualizar';

  @override
  String get noServerConnection => 'Sin conexión con el servidor.';

  @override
  String get playAction => 'Reproducir';

  @override
  String get playAll => 'Reproducir todo';

  @override
  String get createPlaylist => 'Crear lista';

  @override
  String get keep => 'Conservar';

  @override
  String get stopSelecting => 'Dejar de seleccionar';

  @override
  String get selectAll => 'Seleccionar todo';

  @override
  String get deselectAll => 'Deseleccionar todo';

  @override
  String get addSongs => 'Añadir canciones';

  @override
  String get addToFavorites => 'Añadir a Favoritos';

  @override
  String get removeFromFavorites => 'Quitar de Favoritos';

  @override
  String get queueTitle => 'Cola';

  @override
  String get listeningHistory => 'Historial de escucha';

  @override
  String get podcasts => 'Pódcast';

  @override
  String get deleteFromLibrary => 'Eliminar de la biblioteca';

  @override
  String get connectToServer => 'Conectar con el servidor';

  @override
  String get pairPhone => 'Vincular un teléfono';

  @override
  String get rename => 'Cambiar nombre';

  @override
  String get playNext => 'Reproducir a continuación';

  @override
  String get addToQueue => 'Añadir a la cola';

  @override
  String get allYears => 'Todos los años';

  @override
  String get downloadToPlaylist => 'Descargar a una lista';

  @override
  String get whatToKeep => 'Qué guardar en el teléfono';

  @override
  String get autoDownloadEpisodes =>
      'Descargar los episodios nuevos automáticamente';

  @override
  String get stopFollowing => 'Dejar de seguir';

  @override
  String get addPodcast => 'Añadir pódcast';

  @override
  String get syncLog => 'Registro de sincronización';

  @override
  String get listenTime => 'Tiempo de escucha';

  @override
  String get mostPlayed => 'Más escuchadas';

  @override
  String get shuffleOn => 'Aleatorio: activado';

  @override
  String get towerMusicOffline =>
      'La música de las torres necesita conexión con el servidor.';

  @override
  String get searchMyself => 'Buscar yo';

  @override
  String get findSong => 'Buscar canción';

  @override
  String get changeSong => 'Cambiar canción';

  @override
  String get unknownSong => 'Canción desconocida';

  @override
  String get musicHistory => 'Historial de la música';

  @override
  String get towerNothingFound => 'No se ha encontrado nada.';

  @override
  String get towerClear => 'Borrar';

  @override
  String get towerPlay => 'Reproducir';

  @override
  String get towerTryAgain => 'Reintentar';

  @override
  String get towerAddToPlaylist => 'Añadir a la lista';

  @override
  String get towerBack => 'Atrás';

  @override
  String get couldNotFindSong => 'No se ha podido encontrar esta canción.';

  @override
  String get playbackChannel => 'Reproducción';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get languageTitle => 'Language / Idioma / Język';

  @override
  String get backgroundPlayTitle => 'Reproducir con la pantalla apagada';

  @override
  String get backgroundPlayText =>
      'Para que la música suene durante horas sin cortes, deja que Looplane funcione sin límites de batería. Android lo preguntará en la siguiente ventana.';

  @override
  String get notNow => 'Ahora no';

  @override
  String get allow => 'Permitir';

  @override
  String get musicFolder => 'Carpeta de música';

  @override
  String get addOwnFiles => 'Añade tus archivos';

  @override
  String get addOwnFilesHint =>
      'Pon aquí MP3, M4A, FLAC… Looplane los añade a la biblioteca y los envía al teléfono.';

  @override
  String get folderOpenFailed => 'No se ha podido abrir la carpeta.';

  @override
  String libraryCounts(Object total, Object here) {
    return 'Canciones: $total, en este dispositivo: $here';
  }

  @override
  String usedSpace(Object size) {
    return 'Espacio ocupado: $size MB';
  }

  @override
  String get batteryUnlimited =>
      'Reproducción en segundo plano sin límite de batería';

  @override
  String get batteryOn =>
      'Activado: Android no detendrá la música con la pantalla apagada.';

  @override
  String get batteryOff =>
      'Desactivado: Android puede detener las reproducciones largas.';

  @override
  String get turnOn => 'Activar';

  @override
  String get appVersion => 'Versión de la app';

  @override
  String get whatsNew => 'Novedades';

  @override
  String get whatsNewHint => 'Cambios de cada versión';

  @override
  String get serverOnline => 'Conectado al servidor';

  @override
  String get serverUnreachable => 'Servidor inaccesible';

  @override
  String get serverRejectedToken => 'El servidor ha rechazado el token';

  @override
  String get serverChecking => 'Comprobando la conexión…';

  @override
  String get serverNotConnected => 'No conectado a un servidor';

  @override
  String get serverNeeded =>
      'Para buscar y descargar hace falta conexión con el ordenador.';

  @override
  String get checkAgain => 'Volver a comprobar';

  @override
  String get changeServer => 'Cambiar de servidor';

  @override
  String get pairPhoneHint =>
      'Muestra un código QR para escanear en Looplane en el teléfono';

  @override
  String get momentAgo => 'hace un momento';

  @override
  String minutesAgo(Object minutes) {
    return 'hace $minutes min';
  }

  @override
  String hoursAgo(Object hours) {
    return 'hace $hours h';
  }

  @override
  String syncError(Object error) {
    return 'Error: $error';
  }

  @override
  String get syncWaitingWifi =>
      'Los cambios están sincronizados. Los archivos se descargarán con Wi-⁠Fi.';

  @override
  String syncLast(Object when) {
    return 'Última: $when';
  }

  @override
  String get syncNever => 'Aún no se ha sincronizado.';

  @override
  String get syncTitle => 'Sincronización';

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String syncPendingCount(Object count) {
    return 'Pendiente de enviar: $count';
  }

  @override
  String get syncPendingHint =>
      'Cambios hechos sin conexión. Se enviarán cuando el servidor esté disponible.';

  @override
  String get wifiOnly => 'Descargar archivos solo con Wi-⁠Fi';

  @override
  String get wifiOnlyHint =>
      'Con datos móviles solo se sincronizan los cambios (sin archivos MP3).';

  @override
  String get syncLogHint => 'Qué ha cambiado, conflictos y errores';

  @override
  String get wholeLibrary => 'Toda la biblioteca';

  @override
  String onlySelectedCount(Object count) {
    return 'Solo las listas elegidas ($count). El resto suena desde el servidor cuando hay conexión.';
  }

  @override
  String get onlySelected => 'Solo las listas elegidas';

  @override
  String get onlySelectedHint =>
      'Los archivos que no estén en ellas se borran del teléfono (siguen en el servidor).';

  @override
  String get noPlaylistsStage =>
      'Aún no tienes listas. Crear listas llegará en la etapa 5.';

  @override
  String get logEmpty => 'Aún no hay nada.';

  @override
  String get toolsUpdating =>
      'El servidor está actualizando las herramientas (espera a que terminen las descargas en curso).';

  @override
  String get toolsChecking => 'Comprobando…';

  @override
  String get toolsOffline => 'Se muestra al conectar con el servidor.';

  @override
  String get toolsNeverChecked => 'aún sin comprobar';

  @override
  String toolsCheckedAt(Object when) {
    return 'comprobado $when';
  }

  @override
  String toolsSubtitle(Object versions, Object when, Object result) {
    return '$versions\nSe actualizan cada semana; $when.$result';
  }

  @override
  String get toolsTitle => 'Herramientas de descarga';

  @override
  String get update => 'Actualizar';

  @override
  String updateAvailable(Object version) {
    return 'El ordenador tiene una versión nueva de Looplane ($version). Puedes instalarla en Ajustes.';
  }

  @override
  String get allowInstall => 'Permitir la instalación';

  @override
  String get allowInstallText =>
      'Android tiene que permitir una vez que Looplane instale actualizaciones. En los ajustes que se abren, activa «Permitir desde esta fuente» y vuelve aquí. La instalación empieza sola.';

  @override
  String get openSettings => 'Abrir ajustes';

  @override
  String downloadingVersion(Object version, Object size, Object percent) {
    return 'Descargando la versión $version ($size MB)… $percent';
  }

  @override
  String installedWithError(Object current, Object error) {
    return 'Instalada: $current.\n$error';
  }

  @override
  String installedChecking(Object current) {
    return 'Instalada: $current. Consultando el servidor…';
  }

  @override
  String installedWillCheck(Object current) {
    return 'Instalada: $current. Lo comprobaré al conectar con el servidor.';
  }

  @override
  String installedNoRelease(Object current) {
    return 'Instalada: $current. El servidor aún no tiene una versión instalable.';
  }

  @override
  String installedAndServer(Object current, Object version) {
    return 'Instalada: $current. En el servidor: $version. La música y los ajustes se conservan.';
  }

  @override
  String upToDate(Object current) {
    return 'Tienes la última versión ($current).';
  }

  @override
  String get install => 'Instalar';

  @override
  String get check => 'Comprobar';

  @override
  String get nextVersion => 'En la próxima versión';

  @override
  String versionNumber(Object version) {
    return 'Versión $version';
  }

  @override
  String get downloadsTooltip => 'Descargas';

  @override
  String get nothingDownloading => 'No se está descargando nada ahora.';

  @override
  String get hideFailed => 'Ocultar fallidas';

  @override
  String get clearHistoryTitle => '¿Borrar el historial?';

  @override
  String get clearHistoryText =>
      'El historial y las estadísticas se borran solo en este dispositivo. En el servidor y en los demás dispositivos se conservan enteros. Las canciones siguen en la Biblioteca.';

  @override
  String get clear => 'Borrar';

  @override
  String get clearHistory => 'Borrar el historial';

  @override
  String get recentTab => 'Recientes';

  @override
  String get mostTab => 'Más escuchadas';

  @override
  String playedTimes(Object count) {
    return 'sonó $count×';
  }

  @override
  String get historyEmpty =>
      'Aquí aparecerán las canciones que escuches (cuentan a partir de 30 segundos).';

  @override
  String todayAt(Object time) {
    return 'hoy $time';
  }

  @override
  String yesterdayAt(Object time) {
    return 'ayer $time';
  }

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get navDiscover => 'Descubrir';

  @override
  String get navPlaylists => 'Listas';

  @override
  String get navStats => 'Estadísticas';

  @override
  String scanSummary(
    Object total,
    Object added,
    Object updated,
    Object removed,
  ) {
    return 'Canciones: $total. Nuevas: $added, cambiadas: $updated, eliminadas: $removed.';
  }

  @override
  String get sort => 'Ordenar';

  @override
  String get refreshAndSync => 'Actualizar y sincronizar';

  @override
  String get searchLibraryHint => 'Buscar en la biblioteca';

  @override
  String get noSearchMatches => 'Nada coincide con la búsqueda.';

  @override
  String trackCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return '$_temp0';
  }

  @override
  String songsLabel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '$n canción',
    );
    return '$_temp0';
  }

  @override
  String timesPlayed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n reproducciones',
      one: '1 reproducción',
    );
    return '$_temp0';
  }

  @override
  String get neverPlayed => 'sin escuchar';

  @override
  String get libraryHintPhone =>
      'Las canciones del servidor se descargan solas cuando el teléfono conecta con él (Ajustes → Servidor).';

  @override
  String get libraryHintPc =>
      'Looplane lee los archivos de la carpeta del servidor.';

  @override
  String get libraryEmpty =>
      'Aún no tienes canciones. Ve a Buscar para añadir algo.';

  @override
  String libraryFolderHint(Object hint, Object folder) {
    return '$hint\nCarpeta: $folder';
  }

  @override
  String get shuffle => 'Aleatorio';

  @override
  String get fullPlayer => 'Reproductor completo';

  @override
  String get addToLibraryOnline => 'Añadir a la Biblioteca (online)';

  @override
  String get downloadToLibrary => 'Descargar a la Biblioteca';

  @override
  String get endlessOnLong =>
      'Reproducción sin fin: activada (tras la cola, canciones al azar de la lista o la biblioteca)';

  @override
  String get endlessOff => 'Reproducción sin fin: desactivada';

  @override
  String get endlessTurnedOff => 'Reproducción sin fin: desactivada.';

  @override
  String get endlessTurnedOn =>
      'Reproducción sin fin: cuando acabe la cola, seguirá con canciones al azar de esta lista o biblioteca.';

  @override
  String get sleepTimer => 'Temporizador de apagado';

  @override
  String sleepMinutes(int n) {
    return '$n minutos';
  }

  @override
  String sleepHours(num hours, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$text horas',
      one: '1 hora',
    );
    return '$_temp0';
  }

  @override
  String get afterThisSong => 'Después de esta canción';

  @override
  String get sleepOff => 'Desactivar el temporizador';

  @override
  String get sleepTurnedOff => 'Temporizador desactivado.';

  @override
  String get sleepAfterSong => 'La música se detendrá tras esta canción.';

  @override
  String sleepInMinutes(int minutes) {
    return 'La música se apagará en $minutes min (los últimos 10 segundos se atenúan).';
  }

  @override
  String get sleepAfterShort => 'tras la canción';

  @override
  String sleepTimerLeft(Object left) {
    return 'Temporizador de apagado: $left';
  }

  @override
  String get playbackSpeed => 'Velocidad de reproducción (grabaciones largas)';

  @override
  String get saveQueueTitle => 'Guardar la cola como lista';

  @override
  String savedPlaylist(Object name, Object count) {
    return 'Se ha guardado «$name» ($count).';
  }

  @override
  String get collapse => 'Contraer';

  @override
  String get nothingPlaying => 'No está sonando nada.';

  @override
  String get inTowers => 'En torres';

  @override
  String get nextUpPrefix => 'A continuación: ';

  @override
  String get pause => 'Pausa';

  @override
  String get shuffleOff => 'Aleatorio: desactivado';

  @override
  String get repeatOff => 'Repetir: desactivado';

  @override
  String get repeatAll => 'Repetir: todo';

  @override
  String get repeatOne => 'Repetir: una canción';

  @override
  String get unmute => 'Activar el sonido';

  @override
  String get mute => 'Silenciar';

  @override
  String get maxVolume => 'Volumen máximo';

  @override
  String get newPlaylist => 'Nueva lista';

  @override
  String onDeviceCount(Object count, Object here, int total) {
    return '$count · $here de $total en el dispositivo';
  }

  @override
  String get historySubtitle => 'Lo último y lo más escuchado';

  @override
  String get podcastsSubtitle => 'Pódcast que sigues y sus episodios';

  @override
  String get noPlaylists =>
      'Aún no tienes listas.\nCrea la primera con el botón de abajo, o mantén pulsadas canciones en la Biblioteca y elige «Añadir a la lista».';

  @override
  String removeFilesText(Object name) {
    return 'Se borrarán de este dispositivo los archivos de «$name». Las canciones de otras listas descargadas se conservan; la Biblioteca y la lista no cambian.';
  }

  @override
  String copyMade(Object name) {
    return 'Se ha creado una copia de «$name».';
  }

  @override
  String get deletePlaylistTitle => '¿Eliminar la lista?';

  @override
  String deletePlaylistText(Object name) {
    return 'La lista «$name» desaparecerá de todos los dispositivos. Las canciones siguen en la Biblioteca.';
  }

  @override
  String playlistDeleted(Object name) {
    return 'Se ha eliminado la lista «$name».';
  }

  @override
  String get makeCopy => 'Crear una copia';

  @override
  String get removeFromDevice => 'Quitar del dispositivo';

  @override
  String get deletePlaylist => 'Eliminar lista';

  @override
  String addedSongs(Object count) {
    return 'Añadidas: $count.';
  }

  @override
  String get songAlreadyInThis => 'La canción ya está en esta lista.';

  @override
  String get allAlreadyInThis => 'Todas ya están en esta lista.';

  @override
  String removedFromPlaylist(Object count) {
    return 'Quitado de la lista: $count.';
  }

  @override
  String get undo => 'Deshacer';

  @override
  String get playlistGone => 'Esta lista se ha eliminado.';

  @override
  String get removeFromPlaylist => 'Quitar de la lista';

  @override
  String get noFavorites =>
      'Aún no tienes favoritos. Añádelos con el corazón del reproductor o desde el menú ⋮ de una canción.';

  @override
  String get playlistEmpty => 'La lista está vacía.';

  @override
  String addedOn(Object date) {
    return 'añadida el $date';
  }

  @override
  String episodeCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n episodios',
      one: '1 episodio',
    );
    return '$_temp0';
  }

  @override
  String get podcastsNeedServer =>
      'Los pódcast están en el servidor. Conéctate para gestionarlos.\nLos episodios descargados están en la Biblioteca también sin conexión.';

  @override
  String get noPodcasts =>
      'Aún no sigues ningún pódcast.\nAñade uno por su nombre o por la dirección del canal RSS.';

  @override
  String downloadedCount(Object count) {
    return 'descargados: $count';
  }

  @override
  String latestOn(Object date) {
    return 'último $date';
  }

  @override
  String get autoDownloads => 'Los episodios nuevos se descargan solos';

  @override
  String followingDownloading(Object title) {
    return 'Sigues «$title». El episodio más reciente ya se está descargando.';
  }

  @override
  String following(Object title) {
    return 'Sigues «$title».';
  }

  @override
  String get podcastHint => 'Nombre del pódcast o dirección RSS';

  @override
  String get paste => 'Pegar';

  @override
  String get checksHourly => 'El servidor comprueba el canal cada hora';

  @override
  String get followFeed => 'Seguir este canal';

  @override
  String get nothingFoundPodcast =>
      'No he encontrado nada. Prueba con otro nombre o pega la dirección RSS.';

  @override
  String get follow => 'Seguir';

  @override
  String get noNewEpisodes => 'No hay episodios nuevos.';

  @override
  String newEpisodes(Object count) {
    return 'Episodios nuevos: $count.';
  }

  @override
  String get unfollowTitle => '¿Dejar de seguir?';

  @override
  String unfollowText(Object title) {
    return '«$title» ya no se comprobará. Los episodios descargados siguen en la Biblioteca.';
  }

  @override
  String get episodeNotHere =>
      'El episodio aún no ha llegado a este dispositivo. Espera a la sincronización.';

  @override
  String get checkEpisodes => 'Buscar episodios nuevos';

  @override
  String get rssCopied => 'Dirección RSS copiada.';

  @override
  String get copyRss => 'Copiar la dirección RSS';

  @override
  String episodesDownloaded(Object episodes, Object downloaded) {
    return '$episodes · descargados: $downloaded';
  }

  @override
  String lastCheck(Object error) {
    return 'Última comprobación: $error';
  }

  @override
  String get serverDownloading => 'El servidor ya lo está descargando';

  @override
  String get saveAsPlaylist => 'Guardar como lista';

  @override
  String get queueEmpty => 'La cola está vacía.';

  @override
  String get radioNeedsServer =>
      'La radio solo funciona con conexión al servidor.';

  @override
  String downloadingSee(Object count) {
    return 'Descargando $count. El progreso se ve en cada canción y en la pestaña Buscar.';
  }

  @override
  String get similarSongs => 'Canciones parecidas';

  @override
  String get noSimilar => 'No he encontrado canciones parecidas.';

  @override
  String basedOn(Object title) {
    return 'Basado en: $title';
  }

  @override
  String radioCount(Object count, Object missing) {
    return '$count de YouTube Music, $missing por descargar';
  }

  @override
  String get searchHintMusic => 'Busca canciones en YouTube Music';

  @override
  String get searchSourceVideos => 'YouTube: vídeos y pódcast';

  @override
  String get searchHintVideos => 'Busca vídeos y pódcast en YouTube';

  @override
  String get searchHintSoundcloud => 'Busca en SoundCloud';

  @override
  String get searchHintSpotify =>
      'Pega el enlace de una canción, lista o álbum de Spotify';

  @override
  String get searchNothing => 'No he encontrado nada.';

  @override
  String get searchFailed => 'La búsqueda ha fallado.';

  @override
  String get clipboardEmpty => 'El portapapeles está vacío.';

  @override
  String get linkSent => 'Enlace enviado al servidor.';

  @override
  String downloadingCount(Object count) {
    return 'Descargando $count.';
  }

  @override
  String downloadingCountTo(Object count, Object name) {
    return 'Descargando $count a «$name».';
  }

  @override
  String addedTo(Object name, Object count) {
    return 'Añadido a «$name»: $count.';
  }

  @override
  String get pickedInLibrary =>
      'Las canciones elegidas ya están en la Biblioteca.';

  @override
  String pickedInPlaylist(Object name) {
    return 'Las canciones elegidas ya están en «$name».';
  }

  @override
  String addingOnlineLibrary(Object count) {
    return 'Añadiendo online a la Biblioteca: $count…';
  }

  @override
  String addingOnlineTo(Object name, Object count) {
    return 'Añadiendo online a «$name»: $count…';
  }

  @override
  String selectedCount(Object count) {
    return 'Seleccionadas: $count';
  }

  @override
  String get addPickedToLibrary =>
      'Añadir las elegidas a la Biblioteca (online, sin descargar)';

  @override
  String get addPickedToPlaylist =>
      'Añadir las elegidas a una lista (online, sin descargar)';

  @override
  String get downloadPickedToPlaylist => 'Descargar las elegidas a una lista';

  @override
  String get downloadPicked => 'Descargar las elegidas';

  @override
  String get clearSearch => 'Borrar';

  @override
  String get pasteLink => 'Pegar enlace';

  @override
  String get spotifyCollection => 'Lista o álbum de Spotify';

  @override
  String get spotifyLink => 'Enlace de Spotify';

  @override
  String get linkWord => 'Enlace';

  @override
  String get spotifyCollectionText =>
      'De Spotify solo tomo la lista de títulos y artistas. Buscaré cada canción en YouTube Music; antes de descargar nada, te enseñaré las coincidencias para revisarlas.';

  @override
  String get spotifyTrackText =>
      'De Spotify solo tomo el título y el artista. Buscaré la canción en YouTube Music y te enseñaré la coincidencia para que la confirmes.';

  @override
  String get otherLinkText =>
      'El servidor descargará la canción de este enlace: YouTube, SoundCloud u otro sitio compatible con yt-dlp (p. ej. Mixcloud, Vimeo). Looplane no admite sitios con protección contra bots (Newgrounds, Bandcamp) ni con DRM.';

  @override
  String get showSongs => 'Mostrar canciones';

  @override
  String get findAndMatch => 'Buscar y comparar';

  @override
  String get spotifyNoSearch =>
      'En Spotify no se puede buscar sin una clave de API. En Spotify, copia el enlace de una canción, lista o álbum (Compartir → Copiar enlace) y pégalo aquí.';

  @override
  String get searchPrompt =>
      'Escribe un título o un artista.\nTambién puedes pegar un enlace.';

  @override
  String get listeningNeedsServer =>
      'Para escuchar online hace falta conexión con el servidor.';

  @override
  String willPlayNextHit(Object title) {
    return 'Sonará a continuación: $title';
  }

  @override
  String loadingTitle(Object title) {
    return 'Cargando «$title»…';
  }

  @override
  String get inLibraryNotDownloaded =>
      'En la Biblioteca online (sin descargar)';

  @override
  String get inLibraryOnline => 'En la Biblioteca (online)';

  @override
  String get inLibrary => 'En la Biblioteca';

  @override
  String get alreadyInLibraryOnline =>
      'La canción ya está en la Biblioteca (online).';

  @override
  String get alreadyInLibrary => 'La canción ya está en la Biblioteca.';

  @override
  String get addToLibraryNoDownload =>
      'Añadir a la Biblioteca (online, sin descargar)';

  @override
  String get addToAPlaylistOnline => 'Añadir a una lista… (online)';

  @override
  String addToNamedOnline(Object name) {
    return 'Añadir a «$name» (online)';
  }

  @override
  String playlistGoneNamed(Object name) {
    return 'La lista «$name» ya no existe.';
  }

  @override
  String addedHit(Object name, Object title) {
    return 'Añadido a «$name»: $title';
  }

  @override
  String songInPlaylistNamed(Object name) {
    return 'La canción ya está en la lista «$name».';
  }

  @override
  String isOn(Object name) {
    return 'Está en «$name»';
  }

  @override
  String get listenOnline => 'Escuchar online';

  @override
  String get addingPlaylistTitle => 'Añadir a la lista';

  @override
  String get choosePlaylistForClicks =>
      'Elige una lista: cada canción que pulses irá a ella';

  @override
  String get choosePlaylistTooltip =>
      'Los botones de lista junto a los resultados (online y con descarga) añadirán directamente a ella';

  @override
  String addingToNamed(Object name) {
    return 'Añadiendo a la lista: $name';
  }

  @override
  String get changePlaylist => 'Cambiar de lista';

  @override
  String get stopAddingToPlaylist => 'No añadir a una lista';

  @override
  String willGoTo(Object name) {
    return 'Irá a «$name»';
  }

  @override
  String get addToPlaylistDots => 'Añadir a la lista…';

  @override
  String get downloadToPlaylistDots => 'Descargar a una lista…';

  @override
  String addToNamed(Object name) {
    return 'Añadir a «$name»';
  }

  @override
  String downloadToNamed(Object name) {
    return 'Descargar a «$name»';
  }

  @override
  String get downloadedInLibrary => 'Descargada, en la Biblioteca';

  @override
  String retryDownload(Object error) {
    return 'Reintentar la descarga ($error)';
  }

  @override
  String get didNotWork => 'no ha funcionado';

  @override
  String get downloadOnlineOnly => 'Descargar (ahora solo online)';

  @override
  String get downloadToDevice => 'Descargar a este dispositivo';

  @override
  String get addAndDownload => 'Añadir a la Biblioteca y descargar';

  @override
  String get spotifyReading =>
      'Leyendo de Spotify y buscando en YouTube Music…';

  @override
  String get spotifySong => 'Canción de Spotify';

  @override
  String get isThisTheSong =>
      '¿Es esta la canción? Elige la versión para descargar:';

  @override
  String get notOnYtMusic => 'No he encontrado esta canción en YouTube Music.';

  @override
  String get matchSure => 'Coincidencia segura';

  @override
  String get matchPossible => 'Coincidencia posible';

  @override
  String get matchWeak => 'Coincidencia débil';

  @override
  String get onlineOnly => 'Buscar y añadir solo funciona con conexión.';

  @override
  String get serverRejectsDevice =>
      'El servidor ya no acepta este dispositivo. Vuelve a conectarlo.';

  @override
  String get connectToSearch =>
      'Para buscar y añadir música, conecta este dispositivo al servidor de tu ordenador.';

  @override
  String get serverConnected => 'Conectado al servidor.';

  @override
  String get noServerOnThisPc =>
      'No he encontrado el servidor en este ordenador. ¿Está en marcha?';

  @override
  String get scanInstructions =>
      'En el ordenador abre Looplane → Ajustes → «Vincular un teléfono» y escanea el código.';

  @override
  String get scanQr => 'Escanear código QR';

  @override
  String get orTypeManually => 'O escríbelo a mano';

  @override
  String get connectLocal => 'Conectar con el servidor de este ordenador';

  @override
  String get serverAddress => 'Dirección del servidor';

  @override
  String get addressExample => 'p. ej. 192.168.1.20:5000';

  @override
  String get connect => 'Conectar';

  @override
  String get notLooplaneCode => 'Este no es un código de Looplane.';

  @override
  String get scanFromComputer => 'Escanea el código del ordenador';

  @override
  String get noCameraAccess =>
      'Looplane no tiene acceso a la cámara. Permítelo en los ajustes de Android.';

  @override
  String cameraError(Object error) {
    return 'La cámara no funciona: $error';
  }

  @override
  String get noLanAddress =>
      'No he encontrado la dirección de este ordenador en la red de casa. Comprueba que el servidor está en marcha y el ordenador conectado.';

  @override
  String get onPhoneDo =>
      'En el teléfono: Ajustes → Conectar con el servidor → Escanear código QR.';

  @override
  String tailscaleAddress(Object address) {
    return 'Dirección (Tailscale): $address';
  }

  @override
  String homeAddress(Object address) {
    return 'Dirección en casa: $address';
  }

  @override
  String awayAddress(Object addresses) {
    return 'Fuera de casa (Tailscale): $addresses';
  }

  @override
  String get noAwayAccess =>
      'Fuera de casa el teléfono no podrá conectar con el servidor. Para que funcione, instala Tailscale (mira el README) y vuelve a vincular el teléfono.';

  @override
  String get hideToken => 'Ocultar token';

  @override
  String get showToken => 'Mostrar token';

  @override
  String get copyToken => 'Copiar token';

  @override
  String get tokenCopied => 'Token copiado.';

  @override
  String get qrWarning =>
      'El código da acceso completo a tu música. No se lo enseñes a nadie.';

  @override
  String downloadingSongsNumber(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return 'Descargando $_temp0.';
  }

  @override
  String downloadingIntoPlaylist(int n, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return 'Descargando $_temp0. La lista «$name» se irá llenando a medida que el servidor las descargue.';
  }

  @override
  String chooseVersion(Object title) {
    return 'Elige una versión: $title';
  }

  @override
  String get spotifyImport => 'Importar de Spotify';

  @override
  String get spotifyReadingList => 'Leyendo la lista de canciones de Spotify…';

  @override
  String createNamedPlaylist(Object name) {
    return 'Crear la lista «$name»';
  }

  @override
  String downloadSelectedCount(Object count) {
    return 'Descargar seleccionadas ($count)';
  }

  @override
  String get albumWord => 'Álbum';

  @override
  String get playlistWord => 'Lista';

  @override
  String searchingYtMusic(Object matched, Object total) {
    return 'Buscando en YouTube Music: $matched de $total…';
  }

  @override
  String matchedSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return '$_temp0. Las coincidencias seguras están marcadas; revisa el resto.';
  }

  @override
  String get notFoundYtMusic => 'No encontrada en YouTube Music';

  @override
  String get alreadyThere => 'Ya en la Biblioteca';

  @override
  String get otherVersion => 'Otra versión';

  @override
  String get timeByWeekday => 'Cuándo escuchas';

  @override
  String get timeByWeekdayDetail =>
      'Día de la semana × hora, tiempo de escucha';

  @override
  String get noHistory => 'Aún no hay historial de escucha.';

  @override
  String get noHistoryDetail =>
      'Las estadísticas aparecen cuando escuches algo en este dispositivo o en el teléfono.';

  @override
  String get noListening => 'sin escucha';

  @override
  String get nothingThatDay => 'Ese día no sonó nada.';

  @override
  String get previousDay => 'Día anterior';

  @override
  String get nextDay => 'Día siguiente';

  @override
  String get previousMonth => 'Mes anterior';

  @override
  String get nextMonth => 'Mes siguiente';

  @override
  String get hoursOfDay => 'Horas de este día';

  @override
  String get clickDay => 'Pulsa un día para ver qué sonó';

  @override
  String get clickMonth => 'Elige un mes';

  @override
  String get calendar => 'Calendario';

  @override
  String get songsTab => 'Canciones';

  @override
  String get artistsTab => 'Artistas';

  @override
  String get allTime => 'Siempre';

  @override
  String get earlier => 'Antes';

  @override
  String get later => 'Después';

  @override
  String get allArtists => 'Todos los artistas';

  @override
  String get artistNothing => 'En este periodo no sonó nada de este artista.';

  @override
  String get nothingCounted =>
      'En este periodo ninguna canción sonó más de 30 s, así que nada cuenta como reproducción.';

  @override
  String get showMore => 'Ver más';

  @override
  String get playArtist => 'Reproducir las canciones del artista';

  @override
  String get songDeleted => 'Canción eliminada de la biblioteca';

  @override
  String get playsLabel => 'Canciones escuchadas';

  @override
  String distinctSongs(Object count) {
    return 'distintas: $count';
  }

  @override
  String get librarySongs => 'Canciones en la biblioteca';

  @override
  String get withAppFor => 'Con Looplane desde hace';

  @override
  String elapsedAgo(Object time) {
    return 'hace $time';
  }

  @override
  String get unknownDate => 'desconocida';

  @override
  String get addedToLibraryLabel => 'Añadida a la biblioteca';

  @override
  String get playsRow => 'Reproducciones';

  @override
  String get lastPlayed => 'Última escucha';

  @override
  String get notYet => 'todavía no';

  @override
  String get inPlaylists => 'En listas';

  @override
  String addedValue(Object date) {
    return 'añadida el $date';
  }

  @override
  String get towersFresh => 'Al día, comprobado hace un momento';

  @override
  String get refreshingWiki =>
      'Actualizando desde la wiki… Vuelve en unos minutos.';

  @override
  String get refreshFromWiki => 'Actualizar desde la wiki';

  @override
  String get noTowers => 'Aún no se han copiado torres de la wiki.';

  @override
  String get serverCopiesWiki =>
      'El servidor copia la wiki en segundo plano. Inténtalo en unos minutos.';

  @override
  String get towerOrSong => 'Torre o canción';

  @override
  String get towerSearchPrompt =>
      'Escribe el nombre o las siglas de una torre, un artista o una canción.';

  @override
  String get nothingInTowers => 'No se ha encontrado nada en las torres.';

  @override
  String get towersHeader => 'Torres';

  @override
  String get musicInTowers => 'Música en torres';

  @override
  String get towerMusic => 'Música de torres';

  @override
  String get searchInTowers => 'Buscar en torres';

  @override
  String get searchInTowersHint => 'Nombres de torres y música de los pisos';

  @override
  String towerCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n torres',
      one: '$n torre',
    );
    return '$_temp0';
  }

  @override
  String get noTowersCopied => 'Aún no se han copiado torres de la wiki';

  @override
  String asOf(Object date) {
    return 'a fecha de $date';
  }

  @override
  String get mapView => 'Mapa';

  @override
  String get listView => 'Lista';

  @override
  String get towerWord => 'Torre';

  @override
  String floorsUnknown(Object floors) {
    return '$floors pisos';
  }

  @override
  String get ringSelect => ' · ★ Selección de anillo';

  @override
  String get noRealmBefore => 'No hay reino anterior';

  @override
  String get noRealmAfter => 'No hay reino siguiente';

  @override
  String backToRealm(Object group, Object title) {
    return 'Volver a $group · $title';
  }

  @override
  String onToRealm(Object group, Object title) {
    return 'Seguir a $group · $title';
  }

  @override
  String subrealm(Object title) {
    return 'Subreino: $title';
  }

  @override
  String get songNotHere =>
      'Esta canción no está en este dispositivo. Conecta con el servidor para escucharla.';

  @override
  String get playlistNameHint => 'Nombre de la lista';

  @override
  String get newPlaylistDots => 'Nueva lista…';

  @override
  String addCountToPlaylist(Object count) {
    return 'Añadir $count a una lista';
  }

  @override
  String createdPlaylist(Object name, Object count) {
    return 'Se ha creado «$name» ($count).';
  }

  @override
  String skippedAlready(Object count) {
    return ' Omitidas $count: ya estaban.';
  }

  @override
  String addedCountTo(Object count, Object name, Object skipped) {
    return 'Añadidas $count a «$name».$skipped';
  }

  @override
  String songAlreadyOn(Object name) {
    return 'La canción ya está en la lista «$name».';
  }

  @override
  String allAlreadyOn(Object name) {
    return 'Todas ya están en «$name».';
  }

  @override
  String get deleteFromLibraryTitle => '¿Eliminar de la biblioteca?';

  @override
  String deleteFromLibraryText(Object what) {
    return '$what desaparecerá del servidor, de todos los dispositivos y de todas las listas. No se puede deshacer, pero puedes volver a descargarlo.';
  }

  @override
  String deleteCount(Object count) {
    return 'Eliminar $count';
  }

  @override
  String get serverWillLearn => ' El servidor se enterará al conectarse.';

  @override
  String deletedWhat(Object what, Object note) {
    return 'Eliminado: $what.$note';
  }

  @override
  String willPlayNext(Object what) {
    return 'Sonará a continuación: $what';
  }

  @override
  String addedToQueue(Object what) {
    return 'Añadido a la cola: $what';
  }

  @override
  String addedToFavorites(Object what) {
    return 'Añadido a Favoritos: $what';
  }

  @override
  String removedFromFavorites(Object what) {
    return 'Quitado de Favoritos: $what';
  }

  @override
  String downloadingTitle(Object title) {
    return 'Descargando «$title»…';
  }

  @override
  String get similarRadio => 'Canciones parecidas (radio)';

  @override
  String get songStats => 'Estadísticas de la canción';

  @override
  String get onlineOnlyNow => 'Ahora solo online';

  @override
  String get removeFromThisPlaylist => 'Quitar de esta lista';

  @override
  String get onlineSong =>
      'Canción online: no está descargada, el servidor la transmite desde internet al escucharla';

  @override
  String get notOnDevice =>
      'No está en este dispositivo (suena desde el servidor)';

  @override
  String selectedColon(Object count) {
    return 'Seleccionadas: $count';
  }

  @override
  String get playShuffled => 'Reproducir en aleatorio';

  @override
  String get playNextMany => 'Reproducir a continuación';

  @override
  String get refreshSyncServer => 'Actualizar (sincronizar con el servidor)';

  @override
  String get offlineShowing =>
      'Sin conexión con el servidor. Se muestra lo que hay en este dispositivo.';

  @override
  String get wholePlaylistHere => 'Toda la lista está en este dispositivo';

  @override
  String get downloadingFiles => 'Descargando archivos…';

  @override
  String downloadPlaylist(Object count, Object size) {
    return 'Descargar toda la lista (faltan: $count, $size)';
  }

  @override
  String willDownloadLater(Object name) {
    return 'Sin conexión con el servidor. Descargaré «$name» cuando vuelva.';
  }

  @override
  String downloadingNamed(Object name, Object what) {
    return 'Descargando «$name»: $what.';
  }

  @override
  String willDownloadWifi(Object name) {
    return 'Descargaré «$name» con Wi-⁠Fi (en Ajustes está activado descargar solo con Wi-⁠Fi).';
  }

  @override
  String addToNamedTitle(Object title) {
    return 'Añadir a «$title»';
  }

  @override
  String get add => 'Añadir';

  @override
  String addCount(Object count) {
    return 'Añadir $count';
  }

  @override
  String selectAllCount(Object count) {
    return 'Seleccionar todo ($count)';
  }

  @override
  String selectAllFound(Object count) {
    return 'Seleccionar todo lo encontrado ($count)';
  }

  @override
  String get alreadyOnPlaylist => 'ya en la lista';

  @override
  String addCountSongs(Object count) {
    return 'Añadir $count';
  }

  @override
  String get changingNeedsServer =>
      'Para cambiar una canción hace falta conexión con el servidor.';

  @override
  String get foundASong => 'Se ha encontrado una canción';

  @override
  String foundOf(Object found, Object asked) {
    return 'Encontradas $found de $asked';
  }

  @override
  String get searchMyselfButton => 'Buscar yo';

  @override
  String loadingPreview(Object title) {
    return 'Cargando «$title»…';
  }

  @override
  String playlistWithSongs(Object name, Object count) {
    return 'Lista «$name»: $count';
  }

  @override
  String playlistSongsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return '$_temp0';
  }

  @override
  String addSongsToPlaylistTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Añadir $n canciones a una lista',
      one: 'Añadir 1 canción a una lista',
    );
    return '$_temp0';
  }

  @override
  String addingSongsTo(int n, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Añadiendo $n canciones a «$name»',
      one: 'Añadiendo 1 canción a «$name»',
    );
    return '$_temp0';
  }

  @override
  String downloadHitsTitle(int n, Object size) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '1 canción',
    );
    return '¿Descargar $_temp0$size?';
  }

  @override
  String aboutMb(Object mb) {
    return ' (unos $mb MB)';
  }

  @override
  String get findThem => 'Buscarlas';

  @override
  String get couldNotFindSongs => 'No se han podido encontrar estas canciones.';

  @override
  String inTowersTitle(Object title) {
    return 'En torres · $title';
  }

  @override
  String get playsInNoTower => 'Esta canción no suena en ninguna torre.';

  @override
  String inTowersCount(Object count) {
    return 'En torres: $count';
  }

  @override
  String songsPicked(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones elegidas',
      one: '$n canción elegida',
    );
    return '$_temp0';
  }

  @override
  String get changeTheSong => 'Cambiar la canción';

  @override
  String get pickerHint => 'Artista - título, o un enlace de YouTube';

  @override
  String towerSearchFailed(Object error) {
    return 'La búsqueda ha fallado: $error';
  }

  @override
  String builtBy(Object names) {
    return 'Creada por $names';
  }

  @override
  String get pageGone => 'Esta página ya no está en la wiki.';

  @override
  String get noTowerMusic => 'La wiki no indica música para esta torre.';

  @override
  String earlierMusicSongs(Object section, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n canciones',
      one: '$n canción',
    );
    return 'Música anterior ($section · $_temp0)';
  }

  @override
  String get notesWord => 'notas';

  @override
  String get linkUnavailable => 'el enlace de la wiki no está disponible';

  @override
  String get linkDead => 'el enlace de la wiki ya no funciona';

  @override
  String get linkNone => 'sin enlace en la wiki';

  @override
  String get wikiUnknownSong => 'La wiki aún no conoce esta canción.';

  @override
  String get historyLoadFailed =>
      'No se ha podido cargar el historial de la wiki. Inténtalo más tarde.';

  @override
  String get readingHistory => 'Leyendo el historial de la página…';

  @override
  String versionsRead(Object count) {
    return '$count versiones de la página leídas';
  }

  @override
  String get historySlow => 'Las páginas largas pueden tardar un minuto.';

  @override
  String get noHistoryMusic =>
      'El historial de la página no tiene música de pisos.';

  @override
  String musicHistoryTitle(Object title) {
    return 'Historial de la música · $title';
  }

  @override
  String get towerListenOnline => 'Escuchar online';

  @override
  String get notFromWiki => 'No es de la wiki: encontrada buscando en YouTube';

  @override
  String get notFromWikiShort => 'YouTube · no es de la wiki';

  @override
  String get noWikiMusic => 'sin música en la wiki';

  @override
  String get goneFromWiki => 'ya no está en la wiki';

  @override
  String get monthAbbr => 'ene,feb,mar,abr,may,jun,jul,ago,sep,oct,nov,dic';

  @override
  String shortDateFormat(Object month, int day, int year) {
    return '$day $month $year';
  }

  @override
  String otherMusicNarrow(Object count) {
    return 'Otra música ($count)';
  }

  @override
  String otherMusicTitle(Object count) {
    return 'Otra música · $count';
  }

  @override
  String get towerMore => 'Más';

  @override
  String floorOne(Object floor) {
    return 'Piso $floor';
  }

  @override
  String floorRange(Object from, Object to) {
    return 'Pisos $from–$to';
  }

  @override
  String floorsMore(Object floors, Object count) {
    return '$floors · $count más';
  }

  @override
  String noSongOn(Object label) {
    return '$label · sin canción';
  }

  @override
  String get picked => 'Elegida';

  @override
  String get pick => 'Elegir';

  @override
  String get moreFloorSongs => 'Más canciones de este piso';

  @override
  String linkCopied(Object uri) {
    return 'Enlace copiado: $uri';
  }

  @override
  String get openOnWiki => 'Abrir en la wiki';

  @override
  String get lobbyMusic => 'Música de lobby y winroom';

  @override
  String get sortTitle => 'Título';

  @override
  String get sortArtist => 'Artista';

  @override
  String get sortRecent => 'Añadidas recientemente';

  @override
  String get sortDuration => 'Duración';

  @override
  String get favorites => 'Favoritos';

  @override
  String get statsYears => 'Años';

  @override
  String get statsMonths => 'Meses';

  @override
  String get statsWeeks => 'Semanas';

  @override
  String get statsDays => 'Días';

  @override
  String get statsHours => 'Horas';

  @override
  String get unknownArtist => 'Artista desconocido';

  @override
  String get monthNames =>
      'enero,febrero,marzo,abril,mayo,junio,julio,agosto,septiembre,octubre,noviembre,diciembre';

  @override
  String get monthNamesInDate =>
      'enero,febrero,marzo,abril,mayo,junio,julio,agosto,septiembre,octubre,noviembre,diciembre';

  @override
  String get weekdayShort => 'lun,mar,mié,jue,vie,sáb,dom';

  @override
  String get weekdayNames =>
      'lunes,martes,miércoles,jueves,viernes,sábado,domingo';

  @override
  String get monthShort => 'ene,feb,mar,abr,may,jun,jul,ago,sep,oct,nov,dic';

  @override
  String dateLong(int day, Object month, int year) {
    return '$day de $month de $year';
  }

  @override
  String dayAndMonth(int day, Object month) {
    return '$day de $month';
  }

  @override
  String weekInMonth(int from, int to, Object month, int year) {
    return '$from–$to de $month de $year';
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
      other: '$n años',
      one: '1 año',
    );
    return '$_temp0';
  }

  @override
  String elapsedMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n meses',
      one: '1 mes',
    );
    return '$_temp0';
  }

  @override
  String elapsedDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String skippedFloors(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Se han omitido $n pisos sin enlace',
      one: 'Se ha omitido 1 piso sin enlace',
    );
    return '$_temp0';
  }

  @override
  String floorsInTowers(int floors, int towers) {
    String _temp0 = intl.Intl.pluralLogic(
      floors,
      locale: localeName,
      other: '$floors pisos',
      one: '1 piso',
    );
    String _temp1 = intl.Intl.pluralLogic(
      towers,
      locale: localeName,
      other: '$towers torres',
      one: '1 torre',
    );
    return '$_temp0 en $_temp1';
  }

  @override
  String get sectionAlternative => 'Alternativa';

  @override
  String get sectionTemporarily => 'Temporalmente';

  @override
  String get sectionPreviously => 'Antes';

  @override
  String areaTag(int number) {
    return 'Área $number';
  }

  @override
  String get hintEtoh =>
      'Cada torre de un reino, salvo sus ciudadelas, está en su franja. Toca un reino.';

  @override
  String get hintTea =>
      'Cada torre de un área, salvo sus ciudadelas y obeliscos, está en su franja. Toca un área.';

  @override
  String get devVersion => 'versión de desarrollo';

  @override
  String get dlStarting => 'Enviando al servidor…';

  @override
  String get dlQueued => 'En cola en el servidor';

  @override
  String dlServer(int percent) {
    return 'El servidor descarga $percent%';
  }

  @override
  String dlConverting(int percent) {
    return 'El servidor prepara el MP3 $percent%';
  }

  @override
  String dlToDevice(int percent) {
    return 'Transfiriendo a este dispositivo $percent%';
  }

  @override
  String get dlDone => 'Listo';

  @override
  String get dlFailed => 'Ha fallado';

  @override
  String get dlCouldNot => 'No se ha podido descargar la canción.';

  @override
  String dlSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Descargando $n canciones',
      one: 'Descargando 1 canción',
    );
    return '$_temp0';
  }

  @override
  String dlSummaryQueued(int n) {
    return ' ($n en cola)';
  }

  @override
  String dlSummaryFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n han fallado',
      one: '1 ha fallado',
    );
    return '$_temp0';
  }

  @override
  String dlAddedOnline(Object what) {
    return 'Añadido a la Biblioteca (online): $what';
  }

  @override
  String dlAddedOnlineGone(Object what, Object name) {
    return 'Añadido a la Biblioteca (online): $what. La lista «$name» ya no existe.';
  }

  @override
  String dlAddedToOnline(Object name, Object what) {
    return 'Añadido a «$name» (online): $what';
  }

  @override
  String dlAddedGone(Object title, Object name) {
    return 'Añadida a la Biblioteca: $title. La lista «$name» ya no existe.';
  }

  @override
  String dlAddedTo(Object name, Object title) {
    return 'Añadida a «$name»: $title';
  }

  @override
  String dlSongAlready(Object name, Object title) {
    return 'La canción ya está en la lista «$name»: $title';
  }

  @override
  String dlAddedLibrary(Object title) {
    return 'Añadida a la Biblioteca: $title';
  }

  @override
  String get errNoSpace => 'No queda espacio en el dispositivo.';

  @override
  String get errWrite =>
      'No se ha podido guardar el archivo en el dispositivo.';

  @override
  String get errBadResponse =>
      'El servidor ha respondido de forma incomprensible. Actualiza el servidor y la app.';

  @override
  String get errGeneric => 'Algo ha salido mal. Inténtalo de nuevo.';

  @override
  String get errConflict =>
      'El servidor tiene una versión más reciente de esta lista.';

  @override
  String get errToken =>
      'El servidor no ha aceptado el token. Vuelve a vincular el dispositivo.';

  @override
  String errStatus(int code) {
    return 'El servidor devolvió un error ($code).';
  }

  @override
  String errFileStatus(int code) {
    return 'No se ha podido obtener el archivo del servidor ($code).';
  }

  @override
  String get errIncomplete =>
      'El archivo llegó incompleto. Inténtalo de nuevo.';

  @override
  String get errChecksum =>
      'El archivo llegó dañado (la suma de comprobación no coincide).';

  @override
  String get badAddress => 'Dirección del servidor no válida.';

  @override
  String get enterToken => 'Introduce el token.';

  @override
  String get otherProgram =>
      'En esta dirección hay otro programa, no el servidor de Looplane.';

  @override
  String get tokenWrong =>
      'El servidor ha rechazado el token. Comprueba que esté copiado exactamente.';

  @override
  String cannotConnect(Object url) {
    return 'No puedo conectar con $url. Comprueba que el teléfono está en la misma red que el ordenador y que el servidor está en marcha.';
  }

  @override
  String copyName(Object name) {
    return '$name (copia)';
  }

  @override
  String get sharedFolderKeeps =>
      'En este ordenador los archivos están en la carpeta del servidor, así que se quedan.';

  @override
  String get keepsWholeLibrary =>
      'Este dispositivo guarda toda la Biblioteca. Para liberar espacio, elige en Ajustes sincronizar solo las listas elegidas.';

  @override
  String get syncConnecting => 'Conectando';

  @override
  String get syncSending => 'Enviando cambios';

  @override
  String get syncReceiving => 'Recibiendo cambios';

  @override
  String get syncFiles => 'Descargando archivos';

  @override
  String syncProgressLine(Object phase, int done, int total, Object current) {
    return '$phase: $done de $total ($current)';
  }

  @override
  String logRemoved(Object title) {
    return 'Eliminada de la biblioteca: $title';
  }

  @override
  String logSynced(Object count) {
    return 'Sincronización: $count archivos descargados.';
  }

  @override
  String logSyncedFailed(Object count, Object failed) {
    return 'Sincronización: $count archivos descargados, fallidos: $failed.';
  }

  @override
  String logSyncFailed(Object error) {
    return 'La sincronización ha fallado: $error';
  }

  @override
  String logServerNewer(Object name) {
    return 'Lista «$name»: el servidor tenía un cambio más reciente de otro dispositivo; se queda la versión del servidor.';
  }

  @override
  String logSendFailed(Object kind, Object message) {
    return 'No se ha podido enviar un cambio ($kind): $message';
  }

  @override
  String logReplaced(Object name) {
    return 'Lista «$name»: un cambio más reciente de otro dispositivo sustituyó al de este dispositivo.';
  }

  @override
  String get addToPlaylistAction => 'Añadir a la lista';

  @override
  String get noListeningYear => ' · lo más del año';

  @override
  String get earlierMark => '(anterior)';

  @override
  String dayMonthNumeric(Object day, Object month) {
    return '$day/$month';
  }

  @override
  String dateNumeric(Object day, Object month, Object year) {
    return '$day/$month/$year';
  }

  @override
  String get towerPause => 'Pausa';

  @override
  String get continueButton => 'Continuar';

  @override
  String get skip => 'Saltar';

  @override
  String get tutorialNext => 'Siguiente';

  @override
  String get getStarted => 'Empezar';

  @override
  String get howToUse => 'Cómo usar Looplane';

  @override
  String get tutorialTickHint => 'Marca cada punto para continuar.';

  @override
  String get tutorialBack => 'Atrás';

  @override
  String get tutorialCopy => 'Copiar';

  @override
  String get tutorialCopied => 'Copiado';

  @override
  String get tutorialSetupTitle => 'Instala el servidor en tu ordenador';

  @override
  String get setupUnpack => 'Descomprime la carpeta del servidor';

  @override
  String get setupUnpackBody =>
      'Descomprime Looplane-Server en un sitio fijo, por ejemplo C:\\Looplane-Server. No la muevas después.';

  @override
  String get setupInstall => 'Instala Python y ffmpeg';

  @override
  String get setupInstallBody =>
      'Pulsa la tecla Windows, abre Terminal, ejecuta las dos líneas de una en una y ciérralo. ¿Ya instalados? Márcalo.';

  @override
  String get setupRun => 'Ejecuta el script de instalación';

  @override
  String get setupRunBody =>
      'En la carpeta del servidor, clic derecho → Abrir en Terminal, y ejecuta esto. Descarga las bibliotecas del servidor y hace que arranque cada vez que inicies sesión.';

  @override
  String get setupFirewall => 'Permítelo en tu red de casa';

  @override
  String get setupFirewallBody =>
      'Si el Firewall de Windows pregunta por pythonw.exe, permite solo redes privadas, no públicas.';

  @override
  String get setupCheck => 'Comprueba que responde';

  @override
  String get setupCheckBody =>
      'Abre esta dirección en un navegador del ordenador. Debe aparecer \"status\":\"ok\".';

  @override
  String get tutorialConnectTitle => 'Conecta tus dispositivos';

  @override
  String get connectWifi => 'El teléfono en la misma Wi-⁠Fi';

  @override
  String get connectWifiBody =>
      'Conecta el teléfono a la misma Wi-⁠Fi que el ordenador.';

  @override
  String get connectShow => 'Muestra el código';

  @override
  String get connectShowBody =>
      'En el ordenador: Ajustes → Vincular un teléfono. No enseñes el código a nadie más: da acceso a tu biblioteca.';

  @override
  String get connectScan => 'Escanéalo con el teléfono';

  @override
  String get connectScanBody =>
      'En el teléfono: Ajustes → Conectar con el servidor → Escanear código QR.';

  @override
  String get welcomeTagline =>
      'Tu música en tu propio ordenador y en todos tus dispositivos.';

  @override
  String get setupLead =>
      'Looplane guarda tu música en tu propio ordenador. Configúralo una vez; tarda unos cinco minutos.';

  @override
  String get connectLead =>
      'En el ordenador no hay que hacer nada: la app encuentra el servidor sola. En un teléfono:';

  @override
  String get serverGuide => 'Guía para instalar el servidor';

  @override
  String get tourTapHint => 'Pulsa el botón resaltado';

  @override
  String get tourDone => 'Entendido';

  @override
  String get tourDiscoverTap => 'Abre Descubrir: aquí encuentras música nueva.';

  @override
  String get tourDiscoverSearch =>
      'Escribe un título o un artista, o pega un enlace de YouTube, SoundCloud o Spotify. Descarga una canción para tenerla en este dispositivo, o añádela online para escucharla sin descargar.';

  @override
  String get tourTowers =>
      'Música de torres: las canciones de cada piso de EToH y TEA. Reproduce una torre entera o crea una lista con ella.';

  @override
  String get tourLibraryTap => 'Ahora abre Biblioteca.';

  @override
  String get tourLibrary =>
      'Aquí está todo lo que añades. Este botón elige varias canciones a la vez para añadirlas a una lista; el corazón de una canción la añade a Favoritos.';

  @override
  String get tourPlaylists => 'Tus listas y Favoritos están en Listas.';

  @override
  String get tourSettingsTap => 'Última parada: abre Ajustes.';

  @override
  String get tourServer =>
      'Aquí conectas este dispositivo al servidor. En un teléfono, escanea el código QR que muestra el ordenador en Vincular un teléfono.';

  @override
  String get tourGuide =>
      'Aquí cambias la apariencia y el idioma, y vuelves a abrir esta guía. Las nuevas versiones aparecen más abajo, en Versión de la app.';

  @override
  String get appearance => 'Apariencia';

  @override
  String get appearanceTheme => 'Tema';

  @override
  String get themeNight => 'Noche';

  @override
  String get appearanceBackground => 'Fondo';

  @override
  String get gradientPlain => 'Liso';

  @override
  String get appearanceStrength => 'Intensidad del degradado';

  @override
  String get strengthSubtle => 'Suave';

  @override
  String get strengthBalanced => 'Equilibrado';

  @override
  String get strengthVivid => 'Intenso';

  @override
  String get appearanceAccent => 'Color de acento';

  @override
  String get accentGreen => 'Verde';

  @override
  String get accentTeal => 'Verde azulado';

  @override
  String get accentLime => 'Lima';

  @override
  String get accentBlue => 'Azul';

  @override
  String get accentIndigo => 'Índigo';

  @override
  String get accentViolet => 'Violeta';

  @override
  String get accentFuchsia => 'Fucsia';

  @override
  String get accentPink => 'Rosa';

  @override
  String get accentRose => 'Frambuesa';

  @override
  String get accentGold => 'Dorado';

  @override
  String get appearanceTextSize => 'Tamaño del texto';

  @override
  String get textSmall => 'Pequeño';

  @override
  String get textDefault => 'Predeterminado';

  @override
  String get textLarge => 'Grande';

  @override
  String get textLarger => 'Más grande';

  @override
  String get appearanceCompact => 'Listas compactas';

  @override
  String get appearanceCompactHint => 'Caben más canciones en la pantalla.';

  @override
  String get appearanceReset => 'Restablecer';

  @override
  String get appearancePreview => 'Vista previa';

  @override
  String get appearancePlayerBar => 'Barra del reproductor';

  @override
  String get playerBarCover => 'Portada';

  @override
  String get playerBarClear => 'Transparente';

  @override
  String get playerBarPage => 'Fondo';

  @override
  String get playerBarBlack => 'Negro';

  @override
  String get playerBarAccent => 'Acento';

  @override
  String get appearanceTiles => 'Mosaicos';

  @override
  String get appearanceTilesHint =>
      'Cuánto fondo se ve a través de mosaicos, campos y barras';

  @override
  String tilesSeeThrough(int percent) {
    return '$percent % transparente';
  }

  @override
  String get appearanceFont => 'Fuente';

  @override
  String get fontSystem => 'Sistema';

  @override
  String get themeGlass => 'Cristal';

  @override
  String playlistCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n listas',
      one: '1 lista',
    );
    return '$_temp0';
  }

  @override
  String get dragToReorder => 'Arrastra para cambiar el orden';

  @override
  String get orderDone => 'Listo';

  @override
  String get editPlaylist => 'Editar';

  @override
  String get editPlaylistHint =>
      'Toca − para quitar una canción; arrástrala por su asa, o mantenla pulsada, para moverla.';

  @override
  String get navStatsTab => 'Resumen';

  @override
  String get volume => 'Volumen';

  @override
  String get removeFromQueue => 'Quitar de la cola';

  @override
  String get keyboardShortcuts => 'Atajos de teclado';

  @override
  String get keyPlayPause => 'Reproducir o pausar';

  @override
  String get keyNextPrev => 'Canción siguiente o anterior';

  @override
  String get keyVolume => 'Subir o bajar el volumen';

  @override
  String get keySearch => 'Buscar';

  @override
  String get keyFavorite =>
      'Añadir la canción que suena a Favoritos, o quitarla';

  @override
  String get keySelectAll => 'Seleccionar todas las canciones de la lista';

  @override
  String get keyDelete => 'Quitar las canciones seleccionadas';

  @override
  String get keySpaceName => 'Espacio';

  @override
  String get keyDeleteName => 'Supr';

  @override
  String get gradNameLooplane => 'Looplane';

  @override
  String get gradNameInstagram => 'Festival';

  @override
  String get gradNameSunset => 'Atardecer';

  @override
  String get gradNameOcean => 'Océano';

  @override
  String get gradNamePurpleLove => 'Amor púrpura';

  @override
  String get gradNameCoolBlues => 'Azules fríos';

  @override
  String get gradNameMojito => 'Mojito';

  @override
  String get gradNameCosmicFusion => 'Fusión cósmica';

  @override
  String get gradNameFrost => 'Escarcha';

  @override
  String get gradNameFlare => 'Destello';

  @override
  String get gradNameSweetMorning => 'Dulce mañana';

  @override
  String get gradNameCelestial => 'Celestial';

  @override
  String get gradNameAmethyst => 'Amatista';

  @override
  String get gradNameKashmir => 'Cachemira';

  @override
  String get gradNameWitchingHour => 'Hora bruja';

  @override
  String get gradNameNeonLife => 'Vida neón';

  @override
  String get gradNameBlurryBeach => 'Playa difusa';

  @override
  String get gradNameBloodyMary => 'Bloody Mary';

  @override
  String get gradNameMoonlitAsteroid => 'Asteroide bajo la luna';
}
