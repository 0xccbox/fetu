#!/usr/bin/env python3
"""Give release assets short, recognizable labels with platform icons.

GitHub keeps the real filename and digest intact; only the display label in the
release download list changes. Run after assets are uploaded, with GH_TOKEN set.
GitHub rejects 4-byte emoji in labels, so the prefixes use BMP symbols.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

RECOMMENDED = {
    "Fetu-android-arm64.apk": "▶ Android 7+ · APK (ARM64)",
    "Fetu-android-tv.apk": "▣ Android TV / ARM32 · APK (ARM64+ARM32)",
    "Fetu-windows-x64-setup.exe": "⊞ Windows 10/11 x64 · Installer",
    "Fetu-windows-x64.zip": "⊞ Windows x64 · Portable ZIP",
    "Fetu-linux-x64.run": "◆ Linux x64 · Universal installer (.run)",
    "Fetu-linux-x64.deb": "◆ Ubuntu / Debian / Mint · .deb",
    "Fetu-linux-x64.rpm": "◆ Fedora / RHEL / openSUSE · .rpm",
    "Fetu-linux-x64.tar.gz": "◆ Linux x64 · tar.gz (advanced bundle)",
    "Fetu-macos-arm64.zip": "⌘ macOS · Apple Silicon (unsigned ZIP)",
}

SERVICE = {
    "SHA256SUMS": "✓ SHA-256 checksums",
    "SHA256SUMS.sig": "✓ Checksums signature",
    "update-manifest.json": "⚙ Auto-update manifest",
    "update-manifest.sig": "✓ Auto-update manifest signature",
    "fetu.db": "▤ Arch repository · index",
    "fetu.db.tar.gz": "▤ Arch repository · index (tar.gz)",
    "setup_fetu_repo.sh": "⚙ Arch Linux · one-command repository setup",
}


def label_for(name: str, tag: str) -> str | None:
    version = tag.removeprefix("v")
    if name in RECOMMENDED:
        return RECOMMENDED[name]
    if name in SERVICE:
        return SERVICE[name]
    if name == f"fetu-{version}-1-x86_64.pkg.tar.zst":
        return "◆ Arch Linux · package"
    copies = {
        f"Fetu-{tag}-android-arm64.apk": "↪ Android APK · versioned copy",
        f"Fetu-{tag}-android-tv.apk": "↪ Android TV APK · versioned copy",
        f"Fetu-{tag}-windows-x64-setup.exe": "↪ Windows installer · versioned copy",
        f"Fetu-{tag}-windows-x64.zip": "↪ Windows portable · versioned copy",
        f"Fetu-{tag}-linux-x64.run": "↪ Linux universal installer · versioned copy",
        f"Fetu-{tag}-linux-x64.deb": "↪ Linux .deb · versioned copy",
        f"Fetu-{tag}-linux-x64.rpm": "↪ Linux .rpm · versioned copy",
        f"Fetu-{tag}-linux-x64.tar.gz": "↪ Linux .tar.gz · versioned copy",
        f"Fetu-{tag}-macos-arm64.zip": "↪ macOS ZIP · versioned copy",
    }
    return copies.get(name)


def request(url: str, token: str, method: str = "GET", payload: dict | None = None) -> dict:
    data = None if payload is None else json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("Authorization", f"Bearer {token}")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    if data is not None:
        req.add_header("Content-Type", "application/json; charset=utf-8")
    try:
        with urllib.request.urlopen(req, timeout=45) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"GitHub API returned {error.code}: {detail}") from None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("tag")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    repo = os.environ.get("GITHUB_REPOSITORY", "0xccbox/fetu")
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if not token:
        print("GH_TOKEN or GITHUB_TOKEN is required", file=sys.stderr)
        return 2
    api = os.environ.get("GITHUB_API_URL", "https://api.github.com").rstrip("/")
    url = f"{api}/repos/{repo}/releases/tags/{urllib.parse.quote(args.tag, safe='')}"
    release = request(url, token)
    assets = release.get("assets", [])
    unknown = [asset["name"] for asset in assets if label_for(asset["name"], args.tag) is None]
    if unknown:
        print("Unlabelled asset names (add them to label_for()): " + ", ".join(unknown), file=sys.stderr)
        return 1

    updated = 0
    for asset in sorted(assets, key=lambda item: item["name"]):
        label = label_for(asset["name"], args.tag)
        assert label is not None
        if asset.get("label") == label:
            print(f"= {asset['name']} → {label}")
            continue
        if args.dry_run:
            print(f"~ {asset['name']} → {label}")
            updated += 1
            continue
        for attempt in range(4):
            try:
                request(
                    f"{api}/repos/{repo}/releases/assets/{asset['id']}",
                    token,
                    method="PATCH",
                    payload={"label": label},
                )
                break
            except urllib.error.HTTPError:
                raise
            except (urllib.error.URLError, TimeoutError):
                if attempt == 3:
                    raise
                time.sleep(2**attempt)
        print(f"✓ {asset['name']} → {label}")
        updated += 1
    print(f"Done: {updated} label(s) updated, {len(assets)} asset(s) checked.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
