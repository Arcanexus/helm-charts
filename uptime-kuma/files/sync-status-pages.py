"""Apply Uptime Kuma status pages from a JSON file (status pages as code).

Each page: {"slug", "title", optional page settings (description, footerText,
showCertificateExpiry, showPoweredBy, showTags, theme, autoRefreshInterval,
customCSS, showOnlyLastHeartbeat, domainNameList), "groups": [{"name",
"monitors": [{"name", optional "url"}]}]}.
Monitors are referenced by name; when a name exists twice the newest monitor
(highest id) wins. A monitor "url" is shown as the clickable link.
The page content (groups and monitors) is replaced as a whole, like the UI does.
Settings not given keep their current value. Uses the same Socket.IO API as the
web UI (login, getStatusPage, addStatusPage, saveStatusPage).
"""
import json
import os
import sys
import threading
import time
import urllib.request

import socketio

URL = os.environ.get("KUMA_URL", "http://uptime-kuma-http:3001").rstrip("/")
USER = os.environ["KUMA_USERNAME"]
PASSWORD = os.environ["KUMA_PASSWORD"]
PAGES_FILE = os.environ.get("PAGES_FILE", "/sync/status-pages.json")
# Wait for monitors created by AutoKuma after the same sync
WAIT_SECONDS = int(os.environ.get("WAIT_FOR_MONITORS_SECONDS", "600"))
SETTINGS = ("title", "description", "footerText", "showCertificateExpiry", "showPoweredBy",
            "showTags", "theme", "autoRefreshInterval", "customCSS", "showOnlyLastHeartbeat",
            "domainNameList", "rssTitle")


def log(msg):
    print(msg, flush=True)


def session():
    """Connect, log in and return (client, monitors by id, status pages by slug)."""
    sio = socketio.Client(reconnection=False)
    got_monitors, got_pages = threading.Event(), threading.Event()
    state = {"monitors": {}, "pages": {}}

    @sio.on("monitorList")
    def _monitors(data):
        state["monitors"] = data or {}
        got_monitors.set()

    @sio.on("statusPageList")
    def _pages(data):
        state["pages"] = {p["slug"]: p for p in (data or {}).values()}
        got_pages.set()

    sio.connect(URL, transports=["websocket"], wait_timeout=30)
    res = sio.call("login", {"username": USER, "password": PASSWORD, "token": ""}, timeout=60)
    if not res or not res.get("ok"):
        raise SystemExit(f"login failed: {res and res.get('msg')}")
    if not got_monitors.wait(60) or not got_pages.wait(60):
        raise SystemExit("no monitor or status page list received after login")
    return sio, state["monitors"], state["pages"]


def resolve(pages, monitors):
    """Monitor ids by name (newest wins) and the names not found."""
    by_name = {}
    for m in monitors.values():
        name = (m.get("name") or "").strip()
        if name and (name not in by_name or int(m["id"]) > by_name[name]):
            by_name[name] = int(m["id"])
    wanted = {mon["name"].strip() for p in pages for g in p.get("groups", []) for mon in g.get("monitors", [])}
    return by_name, sorted(wanted - set(by_name))


def public_groups(slug):
    """Current groups of a page (to keep their ids), by stripped name."""
    try:
        with urllib.request.urlopen(f"{URL}/api/status-page/{slug}", timeout=30) as r:
            data = json.load(r)
        return {(g.get("name") or "").strip(): g["id"] for g in data.get("publicGroupList", [])}
    except Exception as e:  # page just created or not published: new groups
        log(f"  {slug}: current groups not readable ({e}), groups will be recreated")
        return {}


def main():
    pages = json.load(open(PAGES_FILE))
    deadline = time.time() + WAIT_SECONDS
    while True:
        try:
            sio, monitors, existing = session()
        except Exception as e:  # Kuma still starting (e.g. restarted by this sync)
            if time.time() >= deadline:
                raise
            log(f"Uptime Kuma not reachable yet ({e!r}), retrying in 15s")
            time.sleep(15)
            continue
        by_name, missing = resolve(pages, monitors)
        if not missing or time.time() >= deadline:
            break
        log(f"waiting for {len(missing)} monitors: {', '.join(missing)}")
        sio.disconnect()
        time.sleep(30)

    failed = False
    for page in pages:
        slug = page["slug"]
        if slug not in existing:
            res = sio.call("addStatusPage", (page["title"], slug), timeout=60)
            if not res.get("ok"):
                log(f"{slug}: add failed: {res.get('msg')}")
                failed = True
                continue
            log(f"{slug}: created")
        res = sio.call("getStatusPage", slug, timeout=60)
        if not res.get("ok"):
            log(f"{slug}: read failed: {res.get('msg')}")
            failed = True
            continue
        config = res["config"]
        for key in SETTINGS:
            if key in page:
                config[key] = page[key]
        config["slug"] = slug
        icon = page.get("icon", config.get("icon") or "/icon.svg")

        group_ids = public_groups(slug)
        groups = []
        for g in page.get("groups", []):
            monitor_list = []
            for mon in g.get("monitors", []):
                mid = by_name.get(mon["name"].strip())
                if mid is None:
                    log(f"{slug}: monitor not found, skipped: {mon['name']}")
                    failed = True
                    continue
                entry = {"id": mid, "sendUrl": bool(mon.get("url"))}
                if mon.get("url"):
                    entry["url"] = mon["url"]
                monitor_list.append(entry)
            group = {"name": g["name"], "monitorList": monitor_list}
            if g["name"].strip() in group_ids:
                group["id"] = group_ids[g["name"].strip()]
            groups.append(group)

        res = sio.call("saveStatusPage", (slug, config, icon, groups), timeout=120)
        if res.get("ok"):
            log(f"{slug}: saved, {len(groups)} groups, {sum(len(g['monitorList']) for g in groups)} monitors")
        else:
            log(f"{slug}: save failed: {res.get('msg')}")
            failed = True
    sio.disconnect()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
