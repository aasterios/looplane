"""Messages in the language the app asks for (Accept-Language)."""
import ast
from pathlib import Path

import pytest

from looplane_server.i18n import pick_language, translate
from looplane_server.jobs import final_message

from conftest import FakeDownloader, wait_for_job

SOURCES = Path(__file__).resolve().parent.parent / "looplane_server"


@pytest.mark.parametrize("header, language", [
    (None, "en"),
    ("", "en"),
    ("pl", "pl"),
    ("es", "es"),
    ("es-ES,es;q=0.9,en;q=0.5", "es"),
    ("de-DE", "en"),
    ("de, pl;q=0.5", "pl"),
])
def test_language_comes_from_the_header_and_defaults_to_english(header, language):
    assert pick_language(header) == language


def test_a_message_is_translated_and_polish_stays_as_written():
    assert translate("Nie ma takiego utworu.", "en") == "There is no such song."
    assert translate("Nie ma takiego utworu.", "es") == "No existe esa canción."
    assert translate("Nie ma takiego utworu.", "pl") == "Nie ma takiego utworu."


def test_the_tower_section_messages_stay_english_in_polish():
    assert translate("No such tower.", "pl") == "No such tower."
    assert translate("No such tower.", "en") == "No such tower."
    assert translate("No such tower.", "es") == "No existe esa torre."


def test_values_inside_a_message_are_kept():
    assert translate("Ten utwór już jest w bibliotece: Żółw", "en") == "This song is already in the library: Żółw"
    assert translate("Serwer podcastu odpowiedział błędem 503.", "es") == \
        "El servidor del pódcast respondió con el error 503."
    assert translate("Towers updated: 7", "es") == "Torres actualizadas: 7"


def test_the_final_message_of_a_job_is_translated_in_both_parts():
    message = final_message("Nie udało się pobrać utworu. Spróbuję ponownie.", 3)
    assert translate(message, "en") == "Couldn't download the song. I tried 3 times; try again later."


def test_unknown_text_and_nothing_pass_through():
    assert translate("Something from a wiki", "es") == "Something from a wiki"
    assert translate(None, "en") is None


def test_an_error_answer_follows_the_header(make_app, auth):
    client = make_app(start_workers=False).test_client()
    english = client.get("/api/jobs/999", headers=auth).get_json()
    assert english["error"] == "There is no such task." and english["code"] == "job_not_found"
    polish = client.get("/api/jobs/999", headers={**auth, "Accept-Language": "pl"}).get_json()
    assert polish["error"] == "Nie ma takiego zadania."
    spanish = client.get("/api/jobs/999", headers={**auth, "Accept-Language": "es"}).get_json()
    assert spanish["error"] == "No existe esa tarea."
    refused = client.get("/api/jobs/999").get_json()
    assert refused["error"].startswith("Access denied")


def test_a_stored_job_error_is_translated_when_read(make_app, auth):
    from looplane_server.downloader import DownloadError

    failing = FakeDownloader(fail_times=9, error=DownloadError("Ten film jest prywatny.", retryable=False))
    client = make_app(downloader=failing).test_client()
    created = client.post("/api/tracks", json={"url": "https://www.youtube.com/watch?v=abcdefghijk"}, headers=auth).get_json()
    job_id = created["job"]["id"]
    assert wait_for_job(client, job_id, auth)["error"] == "This video is private."
    polish = client.get(f"/api/jobs/{job_id}", headers={**auth, "Accept-Language": "pl"}).get_json()
    assert polish["error"] == "Ten film jest prywatny."
    listed = client.get("/api/jobs", headers={**auth, "Accept-Language": "es"}).get_json()["jobs"]
    assert listed[0]["error"] == "Este vídeo es privado."


# -- every message has its translations --------------------------------------------

SINKS = {"DownloadError", "SpotifyError", "PodcastError", "InboxError"}


def _template(node):
    """A string literal or f-string with every value replaced by 7, else None."""
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return node.value
    if isinstance(node, ast.JoinedStr):
        return "".join(part.value if isinstance(part, ast.Constant) else "7" for part in node.values)
    return None


def _messages(tree):
    for node in ast.walk(tree):
        if isinstance(node, ast.Call):
            name = getattr(node.func, "id", getattr(node.func, "attr", None))
            if name == "error" and isinstance(node.func, ast.Name) and len(node.args) >= 3:
                yield node.args[2]
            elif name in SINKS and node.args:
                yield node.args[0]
        elif isinstance(node, ast.Assign):
            names = [t.id for t in node.targets if isinstance(t, ast.Name)]
            if any(n.endswith("_MESSAGE") or n.startswith("UNKNOWN_") for n in names):
                yield node.value
        elif isinstance(node, ast.FunctionDef) and node.name == "describe_error":
            for child in ast.walk(node):
                if isinstance(child, ast.Dict):
                    yield from child.values
                elif isinstance(child, ast.Return) and isinstance(child.value, ast.Tuple):
                    yield child.value.elts[0]
        elif isinstance(node, ast.Dict):
            for key, value in zip(node.keys, node.values):
                if isinstance(key, ast.Constant) and key.value in ("error", "message"):
                    yield value


def _all_messages():
    for path in sorted(SOURCES.rglob("*.py")):
        # The legacy API is not used by the app and was always in English.
        if path.name in ("legacy.py", "migrate_legacy.py", "i18n.py"):
            continue
        for node in _messages(ast.parse(path.read_text(encoding="utf-8"))):
            text = _template(node)
            if text and " " in text:
                yield path.name, text


def test_every_message_has_an_english_and_a_spanish_version():
    english_sources = set()
    for path in sorted((SOURCES / "towers").glob("*.py")):
        for node in _messages(ast.parse(path.read_text(encoding="utf-8"))):
            text = _template(node)
            if text:
                english_sources.add(text)
    messages = list(_all_messages())
    assert len(messages) > 60
    missing = [
        (name, text, language)
        for name, text in messages
        for language in ("en", "es")
        if translate(text, language) == text and not (language == "en" and (text in english_sources or text.isascii()
                                                      and text.startswith(("No ", "Could ", "The ", "Fresh", "Towers", "Refreshing"))))
    ]
    assert not missing
    # What a job says after its last try.
    for name, text in messages:
        if "Spróbuję" in text:
            final = final_message(text, 3)
            assert translate(final, "en") != final, final
            assert not any(word in translate(final, "es") for word in ("Spróbuj", "Nie ", "razy")), final


def test_a_podcasts_stored_error_is_translated_when_read(make_app, auth):
    app = make_app(start_workers=False)
    db = app.extensions["looplane"].db
    with db.write() as conn:
        conn.execute(
            "INSERT INTO podcasts (id, feed_url, title, auto_download, added_at, last_error) "
            "VALUES ('01234567-89ab-cdef-0123-456789abcdef', 'https://example.com/feed', 'Show', 0, 1, 'To nie jest kanał RSS podcastu.')")
    client = app.test_client()
    english = client.get("/api/podcasts", headers=auth).get_json()["podcasts"][0]
    assert english["last_error"] == "That isn't a podcast RSS feed."
    spanish = client.get("/api/podcasts/01234567-89ab-cdef-0123-456789abcdef/episodes",
                         headers={**auth, "Accept-Language": "es"}).get_json()
    assert spanish["podcast"]["last_error"] == "Eso no es un canal RSS de pódcast."
