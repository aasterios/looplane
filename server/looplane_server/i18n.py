"""Messages for people, in the language the app asks for (Accept-Language).

The code writes each message once, in its own words: mostly Polish, the tower section
in English. That text is the key below. Logs and the database keep it as written; it is
translated on the way out. Polish (the app's Polish) reads exactly as written.

A {name} in a key stands for a value that is kept as it is; {text} is a whole other
message and is translated too."""
from __future__ import annotations

import re

from flask import has_request_context, request
from werkzeug.datastructures import LanguageAccept
from werkzeug.http import parse_accept_header

LANGUAGES = ("en", "es", "pl")
DEFAULT = "en"

#: source -> (English, Spanish). English None: the source is already English.
MESSAGES: dict[str, tuple[str | None, str]] = {
    # -- the API -------------------------------------------------------------------
    "Brak dostępu: nieprawidłowy token. Sparuj urządzenie ponownie.": (
        "Access denied: invalid token. Pair the device again.",
        "Acceso denegado: token no válido. Vuelve a vincular el dispositivo."),
    "Dostęp tylko z sieci domowej lub Tailscale.": (
        "Access only from the home network or Tailscale.",
        "Acceso solo desde la red de casa o Tailscale."),
    "Nie znaleziono.": ("Not found.", "No encontrado."),
    "Niedozwolona metoda.": ("Method not allowed.", "Método no permitido."),
    "Błąd serwera. Szczegóły są w logach.": (
        "Server error. Details are in the logs.",
        "Error del servidor. Los detalles están en los registros."),
    "Zapytanie jest za długie.": ("The query is too long.", "La búsqueda es demasiado larga."),
    "Nieznany typ wyszukiwania. Użyj: {types}.": (
        "Unknown search type. Use: {types}.",
        "Tipo de búsqueda desconocido. Usa: {types}."),
    "Wyszukiwanie chwilowo nie działa. Spróbuj za chwilę.": (
        "Search isn't working right now. Try again in a moment.",
        "La búsqueda no funciona en este momento. Inténtalo en un momento."),
    "Nie udało się pobrać podobnych utworów. Spróbuj za chwilę.": (
        "Couldn't get similar songs. Try again in a moment.",
        "No se han podido obtener canciones parecidas. Inténtalo en un momento."),
    "Podaj od 1 do 10 utworów.": ("Give 1 to 10 songs.", "Indica de 1 a 10 canciones."),
    "Wpisz nazwę podcastu.": ("Type the name of a podcast.", "Escribe el nombre de un pódcast."),
    "Wyszukiwanie podcastów chwilowo nie działa. Spróbuj za chwilę.": (
        "Podcast search isn't working right now. Try again in a moment.",
        "La búsqueda de pódcast no funciona en este momento. Inténtalo en un momento."),
    "Podaj adres kanału RSS podcastu.": (
        "Give the address of the podcast's RSS feed.",
        "Indica la dirección del canal RSS del pódcast."),
    "Nie ma takiego podcastu.": ("There is no such podcast.", "No existe ese pódcast."),
    "Nie ma takiego odcinka.": ("There is no such episode.", "No existe ese episodio."),
    "Nie ma takiego utworu.": ("There is no such song.", "No existe esa canción."),
    "Nie ma takiej playlisty.": ("There is no such playlist.", "No existe esa lista."),
    "Nie ma takiego zadania.": ("There is no such task.", "No existe esa tarea."),
    "Na serwerze nie ma jeszcze wersji do instalacji. Zbuduj ją na komputerze: tool/build_release.ps1.": (
        "The server has no installable version yet. Build it on the computer: tool/build_release.ps1.",
        "El servidor aún no tiene una versión instalable. Créala en el ordenador: tool/build_release.ps1."),
    "Utwory ze Spotify najpierw dopasowuję do YouTube Music: użyj /api/spotify/match.": (
        "Spotify songs are matched on YouTube Music first: use /api/spotify/match.",
        "Las canciones de Spotify primero se buscan en YouTube Music: usa /api/spotify/match."),
    "Tego linku nie obsługuję. Działają linki do YouTube, SoundCloud, Spotify "
    "i innych serwisów, które obsługuje yt-dlp (bez zabezpieczeń przed botami).": (
        "I can't handle this link. Links to YouTube, SoundCloud, Spotify and other sites "
        "that yt-dlp supports (without bot protection) work.",
        "No puedo con este enlace. Funcionan los enlaces de YouTube, SoundCloud, Spotify y "
        "otros sitios compatibles con yt-dlp (sin protección contra bots)."),
    "Nie wiem, skąd wczytać ten utwór.": (
        "I don't know where to load this song from.",
        "No sé de dónde cargar esta canción."),
    "Wczytywanie utworu trwa za długo. Spróbuj za chwilę.": (
        "Loading the song is taking too long. Try again in a moment.",
        "La canción tarda demasiado en cargar. Inténtalo en un momento."),
    "Ten utwór nie ma okładki.": ("This song has no cover.", "Esta canción no tiene carátula."),
    "Lista utworów jest nieprawidłowa.": (
        "The list of songs is invalid.", "La lista de canciones no es válida."),
    "Lista odsłuchań jest nieprawidłowa.": (
        "The list of plays is invalid.", "La lista de reproducciones no es válida."),
    "Identyfikator playlisty musi być UUID.": (
        "The playlist id must be a UUID.", "El identificador de la lista debe ser un UUID."),
    "Podaj nazwę playlisty (do 200 znaków).": (
        "Give the playlist a name (up to 200 characters).",
        "Ponle un nombre a la lista (hasta 200 caracteres)."),
    "updated_at musi być liczbą milisekund.": (
        "updated_at must be a number of milliseconds.",
        "updated_at debe ser un número de milisegundos."),
    "Niektórych utworów nie ma w bibliotece.": (
        "Some of the songs aren't in the library.",
        "Algunas canciones no están en la biblioteca."),
    "Wpisz, czego szukasz.": ("Type what you're looking for.", "Escribe lo que buscas."),
    # -- downloads -----------------------------------------------------------------
    "Ten serwis wymaga zalogowania. Looplane nie loguje się na Twoje konta, więc stąd nie pobierze.": (
        "This site requires signing in. Looplane doesn't sign in to your accounts, "
        "so it can't download from here.",
        "Este sitio exige iniciar sesión. Looplane no entra en tus cuentas, así que no puede "
        "descargar desde aquí."),
    "Ten serwis blokuje automatyczne pobieranie (zabezpieczenie przed botami). "
    "Looplane nie obchodzi takich zabezpieczeń, więc stąd nie pobierze.": (
        "This site blocks automated downloads (bot protection). Looplane doesn't get around "
        "such protection, so it can't download from here.",
        "Este sitio bloquea las descargas automáticas (protección contra bots). Looplane no "
        "salta esas protecciones, así que no puede descargar desde aquí."),
    "Ten film nie ma ścieżki dźwiękowej do pobrania.": (
        "This video has no audio song to download.",
        "Este vídeo no tiene pista de audio para descargar."),
    "Ten film jest niedostępny.": ("This video is unavailable.", "Este vídeo no está disponible."),
    "Ten film jest prywatny.": ("This video is private.", "Este vídeo es privado."),
    "Ten film jest tylko dla członków kanału.": (
        "This video is for channel members only.",
        "Este vídeo es solo para miembros del canal."),
    "Ten film ma ograniczenie wiekowe i wymaga logowania.": (
        "This video is age-restricted and requires signing in.",
        "Este vídeo tiene restricción de edad y exige iniciar sesión."),
    "Nie można pobrać transmisji na żywo.": (
        "Live streams can't be downloaded.", "No se pueden descargar emisiones en directo."),
    "Ten film jest zablokowany w Twoim kraju.": (
        "This video is blocked in your country.", "Este vídeo está bloqueado en tu país."),
    "Nagranie transmisji jest niedostępne.": (
        "The recording of the stream is unavailable.",
        "La grabación de la emisión no está disponible."),
    "Problem z połączeniem internetowym. Spróbuję ponownie.": (
        "Problem with the internet connection. I'll try again.",
        "Problema con la conexión a internet. Lo intentaré de nuevo."),
    "Problem z połączeniem internetowym.": (
        "Problem with the internet connection.", "Problema con la conexión a internet."),
    "Nie udało się przerobić pobranego pliku na MP3. Plik może być uszkodzony.": (
        "Couldn't convert the downloaded file to MP3. The file may be damaged.",
        "No se ha podido convertir el archivo descargado a MP3. Puede que esté dañado."),
    "Na dysku serwera brakuje miejsca.": (
        "The server's disk is out of space.", "No queda espacio en el disco del servidor."),
    "Nie udało się pobrać utworu. Spróbuję ponownie.": (
        "Couldn't download the song. I'll try again.",
        "No se ha podido descargar la canción. Lo intentaré de nuevo."),
    "Nie udało się pobrać utworu.": (
        "Couldn't download the song.", "No se ha podido descargar la canción."),
    "YouTube zablokował pobieranie, aktualizuję narzędzie… Spróbuję ponownie za kilka minut.": (
        "YouTube blocked the download, updating the tool… I'll try again in a few minutes.",
        "YouTube ha bloqueado la descarga, actualizando la herramienta… Lo intentaré de nuevo "
        "en unos minutos."),
    "YouTube zablokował pobieranie.": (
        "YouTube blocked the download.", "YouTube ha bloqueado la descarga."),
    "Ten utwór jest na SoundCloud dostępny tylko jako 30-sekundowy fragment (SoundCloud Go+). "
    "Pełnej wersji nie da się pobrać.": (
        "This song is only available on SoundCloud as a 30-second preview (SoundCloud Go+). "
        "The full version can't be downloaded.",
        "Esta canción solo está en SoundCloud como fragmento de 30 segundos (SoundCloud Go+). "
        "No se puede descargar la versión completa."),
    "Nie znalazłem tego utworu na SoundCloud.": (
        "I couldn't find this song on SoundCloud.",
        "No he encontrado esta canción en SoundCloud."),
    "Nie udało się odczytać tego linku.": (
        "Couldn't read this link.", "No se ha podido leer este enlace."),
    "To lista utworów, a nie pojedynczy utwór. Wklej link do jednego utworu.": (
        "That's a list of songs, not a single one. Paste a link to one song.",
        "Es una lista de canciones, no una sola. Pega el enlace de una canción."),
    "Ten utwór jest niedostępny.": ("This song is unavailable.", "Esta canción no está disponible."),
    "Ten utwór jest chroniony DRM i nie da się go pobrać.": (
        "This song is DRM-protected and can't be downloaded.",
        "Esta canción está protegida con DRM y no se puede descargar."),
    "Nieprawidłowy adres odcinka.": ("Invalid episode address.", "Dirección del episodio no válida."),
    "Tego odcinka nie ma już na serwerze podcastu.": (
        "This episode is no longer on the podcast's server.",
        "Este episodio ya no está en el servidor del pódcast."),
    "Serwer podcastu odmówił pobrania odcinka.": (
        "The podcast's server refused to send the episode.",
        "El servidor del pódcast ha rechazado la descarga del episodio."),
    "Nie udało się pobrać odcinka. Spróbuję ponownie.": (
        "Couldn't download the episode. I'll try again.",
        "No se ha podido descargar el episodio. Lo intentaré de nuevo."),
    "Nie udało się pobrać odcinka.": (
        "Couldn't download the episode.", "No se ha podido descargar el episodio."),
    "Ten serwis nie jest obsługiwany.": (
        "This site isn't supported.", "Este sitio no es compatible."),
    "{text} Próbowałem {attempts} razy; spróbuj ponownie później.": (
        "{text} I tried {attempts} times; try again later.",
        "{text} Lo he intentado {attempts} veces; vuelve a probar más tarde."),
    "Nie udało się wczytać utworu.": (
        "Couldn't load the song.", "No se ha podido cargar la canción."),
    # -- Spotify, podcasts, own files, tools ---------------------------------------
    "Nie udało się odczytać danych utworu ze Spotify.": (
        "Couldn't read the song's details from Spotify.",
        "No se han podido leer los datos de la canción en Spotify."),
    "Na razie obsługuję tylko linki do pojedynczych utworów ze Spotify.": (
        "For now I only handle links to single Spotify songs.",
        "Por ahora solo admito enlaces a canciones sueltas de Spotify."),
    "Nie udało się połączyć ze Spotify. Spróbuj za chwilę.": (
        "Couldn't connect to Spotify. Try again in a moment.",
        "No se ha podido conectar con Spotify. Inténtalo en un momento."),
    "Nie znalazłem tej playlisty ani albumu. Czy jest publiczna?": (
        "I couldn't find that playlist or album. Is it public?",
        "No he encontrado esa lista ni ese álbum. ¿Es público?"),
    "To nie jest kanał RSS podcastu.": (
        "That isn't a podcast RSS feed.", "Eso no es un canal RSS de pódcast."),
    "Podaj adres kanału RSS zaczynający się od http:// albo https://.": (
        "Give an RSS feed address starting with http:// or https://.",
        "Indica una dirección RSS que empiece por http:// o https://."),
    "Serwer podcastu odpowiedział błędem {code}.": (
        "The podcast's server answered with error {code}.",
        "El servidor del pódcast respondió con el error {code}."),
    "Nie udało się pobrać kanału RSS. Sprawdź adres i połączenie.": (
        "Couldn't get the RSS feed. Check the address and the connection.",
        "No se ha podido obtener el canal RSS. Comprueba la dirección y la conexión."),
    "Ten utwór już jest w bibliotece: {title}": (
        "This song is already in the library: {title}",
        "Esta canción ya está en la biblioteca: {title}"),
    "Nie udało się odczytać pliku jako muzyki.": (
        "Couldn't read the file as music.", "No se ha podido leer el archivo como música."),
    "Narzędzia są zajęte, aktualizacja później.": (
        "The tools are busy, updating later.",
        "Las herramientas están ocupadas; se actualizarán más tarde."),
    "Aktualizacja się nie udała: {details}": (
        "The update failed: {details}", "La actualización ha fallado: {details}"),
    "Zaktualizowano: {packages}": ("Updated: {packages}", "Actualizado: {packages}"),
    "Narzędzia są aktualne.": ("The tools are up to date.", "Las herramientas están al día."),
    "Na serwerze jest nowsza wersja tej playlisty.": (
        "The server has a newer version of this playlist.",
        "El servidor tiene una versión más reciente de esta lista."),
    "To nie jest link do Spotify.": ("That isn't a Spotify link.", "Eso no es un enlace de Spotify."),
    "To nie jest link do playlisty ani albumu ze Spotify.": (
        "That isn't a link to a Spotify playlist or album.",
        "Eso no es un enlace a una lista o un álbum de Spotify."),
    "Podaj auto_download: true albo false.": (
        "Give auto_download: true or false.", "Indica auto_download: true o false."),
    "Pliku tego utworu nie ma na serwerze.": (
        "This song's file isn't on the server.", "El archivo de esta canción no está en el servidor."),
    "Podaj link do utworu.": ("Give a link to a song.", "Indica el enlace de una canción."),
    "To nie jest link do pojedynczego utworu na SoundCloud.": (
        "That isn't a link to a single SoundCloud song.",
        "Eso no es un enlace a una sola canción de SoundCloud."),
    "Odcinek jest pusty.": ("The episode is empty.", "El episodio está vacío."),
    # -- the tower section, already English ----------------------------------------
    "No such tower.": (None, "No existe esa torre."),
    "No such game.": (None, "No existe ese juego."),
    "No such floor.": (None, "No existe ese piso."),
    "Section and position are needed.": (None, "Faltan la sección y la posición."),
    "Section, position and video_id are needed.": (None, "Faltan la sección, la posición y video_id."),
    "Could not find this song.": (None, "No se ha podido encontrar esta canción."),
    "Search is not working right now. Try again in a moment.": (
        None, "La búsqueda no funciona en este momento. Inténtalo en un momento."),
    "Could not load the history from the wiki. Try again later.": (
        None, "No se ha podido cargar el historial de la wiki. Inténtalo más tarde."),
    "Fresh, checked a moment ago": (None, "Al día, comprobado hace un momento"),
    "The wiki is not responding. Showing the last copy.": (
        None, "La wiki no responde. Se muestra la última copia."),
    "Refreshing from the wiki…": (None, "Actualizando desde la wiki…"),
    "Towers updated: {count}": (None, "Torres actualizadas: {count}"),
}


def _pattern(template: str) -> re.Pattern:
    parts = re.split(r"\{(\w+)\}", template)
    return re.compile(
        "".join(re.escape(p) if i % 2 == 0 else f"(?P<{p}>.+?)" for i, p in enumerate(parts)) + r"\Z",
        re.DOTALL,
    )


#: Templates, most specific first ({text} … matches almost anything that ends like it).
TEMPLATES = sorted(
    ((_pattern(source), source) for source in MESSAGES if "{" in source),
    key=lambda item: -len(item[1]),
)


def pick_language(header: str | None) -> str:
    accepted = parse_accept_header(header or "", LanguageAccept)
    return accepted.best_match(LANGUAGES, default=DEFAULT)


def request_language() -> str:
    return pick_language(request.headers.get("Accept-Language")) if has_request_context() else DEFAULT


def translate(text: str | None, language: str) -> str | None:
    """[text] in [language]; unknown text (and everything in Polish) comes back as it is."""
    if not text or language == "pl":
        return text
    index = 0 if language == "en" else 1
    if text in MESSAGES:
        return MESSAGES[text][index] or text
    for pattern, source in TEMPLATES:
        found = pattern.match(text)
        if not found:
            continue
        values = found.groupdict()
        if "text" in values:
            values["text"] = translate(values["text"], language)
        return (MESSAGES[source][index] or source).format(**values)
    return text


def localized(data: dict) -> dict:
    """A copy of an answer with its message in the request's language."""
    language = request_language()
    return {**data, **{key: translate(data[key], language) for key in ("error", "message", "last_result", "last_error") if data.get(key)}}
