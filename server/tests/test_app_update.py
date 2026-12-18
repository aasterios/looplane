"""Phone updates: the newest APK from the dist folder, over the token-protected API."""
import hashlib

from looplane_server.app_update import default_apk_dir, latest_apk, version_code


def test_latest_apk_picks_highest_version(tmp_path):
    assert latest_apk(tmp_path / "missing") is None
    assert latest_apk(tmp_path) is None
    for name in ("Looplane-1.0.9.apk", "Looplane-1.2.0.apk", "Looplane-1.10.0.apk", "Looplane-2.0.apk",
                 "Looplane-9.9.9.apk.part", "other.apk", "Looplane-Windows-3.0.0.zip"):
        (tmp_path / name).write_bytes(b"x")
    release = latest_apk(tmp_path)
    assert release.version == "1.10.0" and release.version_code == 11000
    assert version_code(1, 2, 3) == 10203 < version_code(1, 3, 0)


def test_default_folder_is_project_dist():
    assert default_apk_dir().name == "dist"
    assert (default_apk_dir().parent / "server").is_dir()


def test_android_endpoints(make_app, auth, config, tmp_path):
    config.settings.apk_dir = str(tmp_path / "dist")
    client = make_app().test_client()

    missing = client.get("/api/app/android", headers=auth)
    assert missing.status_code == 404 and missing.get_json()["code"] == "no_apk"
    assert client.get("/api/app/android/apk", headers=auth).status_code == 404

    (tmp_path / "dist").mkdir()
    payload = b"PK" + bytes(range(256)) * 40
    (tmp_path / "dist" / "Looplane-1.0.0.apk").write_bytes(b"old")
    (tmp_path / "dist" / "Looplane-1.0.1.apk").write_bytes(payload)

    assert client.get("/api/app/android").status_code == 401, "needs the token"
    info = client.get("/api/app/android", headers=auth).get_json()
    assert info == {"version": "1.0.1", "version_code": 10001, "size": len(payload),
                    "sha256": hashlib.sha256(payload).hexdigest(), "file": "Looplane-1.0.1.apk"}

    apk = client.get("/api/app/android/apk", headers=auth)
    assert apk.status_code == 200 and apk.data == payload
    assert apk.mimetype == "application/vnd.android.package-archive"
    apk.close()

    part = client.get("/api/app/android/apk", headers={**auth, "Range": "bytes=100-"})
    assert part.status_code == 206 and part.data == payload[100:], "interrupted downloads resume"
    part.close()

    (tmp_path / "dist" / "Looplane-1.0.1.apk").write_bytes(payload + b"!")
    changed = client.get("/api/app/android", headers=auth).get_json()
    assert changed["sha256"] == hashlib.sha256(payload + b"!").hexdigest(), "hash follows the file"


def test_looplane_apks_count_too(tmp_path):
    for name in ("Looplane-1.3.1.apk", "Looplane-1.3.2.apk", "Looplane-Windows-1.3.2.zip"):
        (tmp_path / name).write_bytes(b"x")
    assert latest_apk(tmp_path).version == "1.3.2"
