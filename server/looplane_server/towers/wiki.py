"""A polite MediaWiki API client: ~1 s between requests, three tries, 50 pages per call."""
from __future__ import annotations

import json
import time
import urllib.parse
import urllib.request
from typing import Callable

USER_AGENT = "Mozilla/5.0 (compatible; Looplane/0.1)"
BATCH = 50
RETRY_DELAYS = (2, 4)  # waits between the three tries


class WikiError(Exception):
    pass


def _urlopen_json(url: str) -> dict:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


class WikiClient:
    def __init__(self, api_url: str, *, fetch: Callable[[str], dict] | None = None, pause_s: float = 1.0,
                 sleep: Callable[[float], None] = time.sleep):
        self.api_url = api_url
        self._fetch = fetch or _urlopen_json
        self.pause_s = pause_s
        self._sleep = sleep
        self._last = 0.0

    def _get(self, **params) -> dict:
        params["format"] = "json"
        url = self.api_url + "?" + urllib.parse.urlencode(params)
        for attempt in range(len(RETRY_DELAYS) + 1):
            wait = self.pause_s - (time.monotonic() - self._last)
            if wait > 0:
                self._sleep(wait)
            try:
                data = self._fetch(url)
                self._last = time.monotonic()
                if "error" in data:
                    raise WikiError(str(data["error"].get("info") or data["error"]))
                return data
            except WikiError:
                raise
            except Exception as exc:
                self._last = time.monotonic()
                if attempt == len(RETRY_DELAYS):
                    raise WikiError(str(exc)) from exc
                self._sleep(RETRY_DELAYS[attempt])
        raise WikiError("unreachable")

    def category_members(self, category: str) -> list[tuple[int, str]]:
        members: list[tuple[int, str]] = []
        extra: dict = {}
        while True:
            data = self._get(action="query", list="categorymembers", cmtitle=f"Category:{category}",
                             cmnamespace=0, cmlimit=500, **extra)
            members += [(m["pageid"], m["title"]) for m in data.get("query", {}).get("categorymembers", [])]
            cont = data.get("continue", {}).get("cmcontinue")
            if not cont:
                return members
            extra = {"cmcontinue": cont}

    def page_info(self, page_ids: list[int]) -> dict[int, int]:
        out: dict[int, int] = {}
        for i in range(0, len(page_ids), BATCH):
            data = self._get(action="query", prop="info", pageids="|".join(map(str, page_ids[i:i + BATCH])))
            for page in data.get("query", {}).get("pages", {}).values():
                if "lastrevid" in page:
                    out[int(page["pageid"])] = int(page["lastrevid"])
        return out

    def page_contents(self, page_ids: list[int]) -> dict[int, tuple[str, str, set[str]]]:
        out: dict[int, tuple[str, str, set[str]]] = {}
        for i in range(0, len(page_ids), BATCH):
            batch = "|".join(map(str, page_ids[i:i + BATCH]))
            texts: dict[int, tuple[str, str]] = {}
            cats: dict[int, set[str]] = {}
            extra: dict = {}
            while True:
                data = self._get(action="query", prop="revisions|categories", rvprop="content", rvslots="main",
                                 cllimit="max", pageids=batch, **extra)
                for page in data.get("query", {}).get("pages", {}).values():
                    pid = int(page["pageid"])
                    revisions = page.get("revisions")
                    if revisions:
                        slot = revisions[0].get("slots", {}).get("main", {})
                        texts[pid] = (page["title"], slot.get("*") or slot.get("content") or "")
                    for cat in page.get("categories", []):
                        cats.setdefault(pid, set()).add(cat["title"].split(":", 1)[-1])
                cont = data.get("continue")
                if not cont:
                    break
                extra = {k: v for k, v in cont.items() if k != "continue"}
            for pid, (title, text) in texts.items():
                out[pid] = (title, text, cats.get(pid, set()))
        return out

    def page_wikitext(self, title: str) -> str:
        data = self._get(action="parse", page=title, prop="wikitext", redirects=1)
        return data["parse"]["wikitext"]["*"]

    def revisions(self, title: str, on_page: Callable[[int], None] | None = None) -> list[tuple[int, int, str]]:
        """Every revision of a page as (revid, timestamp ms, wikitext), oldest first."""
        from datetime import datetime

        out: list[tuple[int, int, str]] = []
        extra: dict = {}
        while True:
            data = self._get(action="query", prop="revisions", titles=title, rvprop="ids|timestamp|content",
                             rvslots="main", rvlimit=50, rvdir="newer", **extra)
            for page in data.get("query", {}).get("pages", {}).values():
                for rev in page.get("revisions", []):
                    slot = rev.get("slots", {}).get("main", {})
                    ts = int(datetime.fromisoformat(rev["timestamp"].replace("Z", "+00:00")).timestamp() * 1000)
                    out.append((int(rev["revid"]), ts, slot.get("*") or slot.get("content") or ""))
            if on_page:
                on_page(len(out))
            cont = data.get("continue", {}).get("rvcontinue")
            if not cont:
                return out
            extra = {"rvcontinue": cont}
