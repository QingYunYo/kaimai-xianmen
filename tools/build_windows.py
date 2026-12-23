#!/usr/bin/env python3
"""Build the Windows x64 playable bundle from this checkout.

    python tools/build_windows.py
    python tools/build_windows.py --download-templates

The release directory is disposable build output. Art is staged from the
manifest because Godot excludes art/ via .gdignore and the game reads raw PNGs.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
GODOT_VERSION = "4.8.stable"
GODOT_CONSOLE = ROOT / "tools" / "godot-4.8_console.exe"
GODOT_EDITOR = ROOT / "tools" / "godot-4.8.exe"
EXPORT_STAGE = ROOT / "tools" / ".cache" / "export-stage"
TEMPLATE_NAME = "Godot_v4.8-stable_export_templates.tpz"
TEMPLATE_URL = "https://github.com/godotengine/godot/releases/download/4.8-stable/" + TEMPLATE_NAME
TEMPLATE_SHA512 = "1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307"
TEMPLATE_ARCHIVE = ROOT / "tools" / ".cache" / TEMPLATE_NAME
TEMPLATE_DIR = ROOT / "tools" / "export_templates" / GODOT_VERSION
TEMPLATE_RELEASE = "windows_release_x86_64.exe"
TEMPLATE_MEMBERS = (
    TEMPLATE_RELEASE,
    "windows_release_x86_64_console.exe",
    "version.txt",
)
DOWNLOAD_RATE_LIMIT = 32 * 1024 * 1024

PRESET = "Windows Desktop"
EXE_NAME = "Kaishan.exe"
BUNDLE_NAME = "kaishan-windows-x64"
RELEASE_ROOT = ROOT / "release"
BUNDLE_DIR = RELEASE_ROOT / BUNDLE_NAME
ZIP_PATH = RELEASE_ROOT / (BUNDLE_NAME + ".zip")


class BuildError(RuntimeError):
    pass


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def sha512_file(path: Path) -> str:
    digest = hashlib.sha512()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def download_archive(destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    partial = destination.with_name(destination.name + ".part")
    started = time.monotonic()
    received = 0
    try:
        with urllib.request.urlopen(TEMPLATE_URL, timeout=60) as response, partial.open("wb") as output:
            total = int(response.headers.get("Content-Length", "0"))
            while True:
                block = response.read(1024 * 1024)
                if not block:
                    break
                output.write(block)
                received += len(block)
                expected_elapsed = received / DOWNLOAD_RATE_LIMIT
                actual_elapsed = time.monotonic() - started
                if expected_elapsed > actual_elapsed:
                    time.sleep(expected_elapsed - actual_elapsed)
                if total and received % (64 * 1024 * 1024) < len(block):
                    print(f"template download: {received * 100 // total}% ({received // (1024 * 1024)} MiB)", flush=True)
        if total and received != total:
            raise BuildError(f"template download ended at {received} of {total} bytes")
        actual_sha512 = sha512_file(partial)
        if actual_sha512 != TEMPLATE_SHA512:
            raise BuildError(f"official template SHA-512 mismatch: {actual_sha512}")
        partial.replace(destination)
    finally:
        if partial.exists():
            partial.unlink()


def ensure_template(allow_download: bool) -> Path:
    installed = TEMPLATE_DIR / TEMPLATE_RELEASE
    if installed.is_file() and installed.stat().st_size > 0:
        return installed
    if not TEMPLATE_ARCHIVE.is_file():
        if not allow_download:
            raise BuildError(
                f"missing {installed}. Supply the official archive at {TEMPLATE_ARCHIVE} or rerun with --download-templates."
            )
        download_archive(TEMPLATE_ARCHIVE)
    actual_sha512 = sha512_file(TEMPLATE_ARCHIVE)
    if actual_sha512 != TEMPLATE_SHA512:
        raise BuildError(f"SHA-512 mismatch for {TEMPLATE_ARCHIVE}: {actual_sha512}")
    TEMPLATE_DIR.mkdir(parents=True, exist_ok=True)
    found_release = False
    with zipfile.ZipFile(TEMPLATE_ARCHIVE) as archive:
        members = {PurePosixPath(name).name: name for name in archive.namelist() if not name.endswith("/")}
        for filename in TEMPLATE_MEMBERS:
            archive_name = members.get(filename)
            if archive_name is None:
                if filename == TEMPLATE_RELEASE:
                    raise BuildError(f"official archive does not contain {TEMPLATE_RELEASE}")
                continue
            target = TEMPLATE_DIR / filename
            partial = target.with_name(target.name + ".part")
            with archive.open(archive_name) as source, partial.open("wb") as output:
                shutil.copyfileobj(source, output, 1024 * 1024)
            partial.replace(target)
            found_release = found_release or filename == TEMPLATE_RELEASE
    if not found_release or not installed.is_file():
        raise BuildError("Windows release template was not installed")
    version_file = TEMPLATE_DIR / "version.txt"
    if version_file.is_file():
        version = version_file.read_text(encoding="utf-8").strip()
        if version != GODOT_VERSION:
            raise BuildError(f"template version mismatch: expected {GODOT_VERSION}, got {version!r}")
    return installed


def run_checked(command: list[str], cwd: Path = ROOT, isolated_appdata: Path | None = None) -> str:
    print("+", " ".join(str(part) for part in command), flush=True)
    environment = os.environ.copy()
    environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
    if isolated_appdata is not None:
        isolated_appdata.mkdir(parents=True, exist_ok=True)
        environment["APPDATA"] = str(isolated_appdata)
    result = subprocess.run(command, cwd=cwd, env=environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
    output = result.stdout or ""
    if result.returncode != 0:
        print(output[-8000:], file=sys.stderr)
        raise BuildError(f"command failed with exit code {result.returncode}: {command[0]}")
    return output


def require_clean_godot_log(output: str, phase: str) -> None:
    benign = ("Failed to read the root certificate store.",)
    problems = []
    for line in output.splitlines():
        if "ERROR:" in line and not any(reason in line for reason in benign):
            problems.append(line.strip())
    if problems:
        for line in problems[:20]:
            print(f"{phase} error: {line}", file=sys.stderr)
        raise BuildError(f"{phase} reported {len(problems)} error(s); refusing to package an incomplete export")


def prepare_export_stage(template: Path) -> None:
    """Export from a fresh copy so a stale or read-only editor cache cannot leak into the build."""
    if EXPORT_STAGE.exists():
        shutil.rmtree(EXPORT_STAGE)
    EXPORT_STAGE.mkdir(parents=True)
    shutil.copy2(ROOT / "project.godot", EXPORT_STAGE / "project.godot")
    shutil.copytree(ROOT / "assets" / "brand", EXPORT_STAGE / "assets" / "brand", ignore=shutil.ignore_patterns("*.import"))
    for directory in ("scenes", "scripts"):
        shutil.copytree(ROOT / directory, EXPORT_STAGE / directory, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
    (EXPORT_STAGE / "i18n").mkdir()
    shutil.copy2(ROOT / "i18n" / "text.csv", EXPORT_STAGE / "i18n" / "text.csv")
    (EXPORT_STAGE / "art").mkdir()
    shutil.copy2(ROOT / "art" / ".gdignore", EXPORT_STAGE / "art" / ".gdignore")
    presets = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    resource_template = 'custom_template/release="res://tools/export_templates/4.8.stable/windows_release_x86_64.exe"'
    if resource_template not in presets:
        raise BuildError("export_presets.cfg is missing the pinned Windows release template")
    presets = presets.replace(resource_template, f'custom_template/release="{template.resolve().as_posix()}"')
    (EXPORT_STAGE / "export_presets.cfg").write_text(presets, encoding="utf-8", newline="\n")
    print("export stage:", EXPORT_STAGE)


def validate_art() -> dict:
    output = run_checked([sys.executable, str(ROOT / "tools" / "art" / "validate_art.py")])
    summary = next((line for line in output.splitlines() if line.startswith("ART VALIDATION:")), "")
    if "PASS" not in summary:
        raise BuildError("art validation did not report PASS:\n" + output[-4000:])
    print(summary)
    manifest_path = ROOT / "art" / "inkvein_v1" / "pack.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    return {"summary": summary, "manifest_path": manifest_path, "manifest": manifest}


def stage_art(art: dict, destination: Path) -> int:
    source_root = ROOT / "art" / "inkvein_v1"
    entries = list(art["manifest"].get("files", [])) + [{"path": "pack.json"}]
    for entry in entries:
        relative = PurePosixPath(str(entry["path"]))
        if relative.is_absolute() or ".." in relative.parts:
            raise BuildError(f"unsafe art manifest path: {relative}")
        source = source_root.joinpath(*relative.parts)
        target = destination.joinpath(*relative.parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        if "sha256" in entry and sha256_file(target) != entry["sha256"]:
            raise BuildError(f"art checksum mismatch while staging {relative}")
        if "bytes" in entry and target.stat().st_size != int(entry["bytes"]):
            raise BuildError(f"art size mismatch while staging {relative}")
    return len(entries)


def bundle_readme() -> str:
    return "\n".join([
        "开脉仙门 · 墨青灵脉 — M3-alpha 五行司职试玩候选（Windows 64 位）",
        "",
        "启动：先完整解压压缩包，再双击 Kaishan.exe。",
        "Kaishan.pck、art 与 i18n 文件夹必须与 Kaishan.exe 保持在同一目录，不能只复制单个 exe。",
        "本包不需要安装 Godot，也不需要 Python。",
        "",
        "内容：截至 2026-12-22 的 M3-alpha 可试玩候选，含原有灵脉产线、弟子修炼与结丹、问道台测灵招募与定向、以及本次五行司职首片。",
        "当前美术包为 r15（1.5.0），新增原创天工阁、青芽灵圃、赤阳灵圃三图；完整素材以包内 art/inkvein_v1/pack.json 为准。",
        "五行司职：首座问道台落成后开放 7 天工阁、8 青芽灵圃、9 赤阳灵圃；天工阁可用灵石制凡阶营造匣，两圃供青芽草与赤阳花；选中丹炉或天工阁可为待命弟子安排驻派或召回。具体规则见游戏内宗门志的五行页与掌门手札。",
        "这是来源透明的可试玩候选，不是正式发行版；完整高阶设施、玄天阶问道、音频、手柄、正式平衡校准与全流程真人验收仍不包含或未完成。",
        "当前可执行文件未经代码签名，首次在本机构建或仅从可信来源取得压缩包。",
        "",
        "存档：首次运行时游戏会创建自己的设置与存档目录，并保留 1 个自动档、3 个手动档。",
        "本包使用存档 schema 5，可读取旧 schema 2/3/4；试玩前建议另存重要进度，测试或体验干净流程时可将 APPDATA 指向独立临时目录。",
        "",
        "常用操作：1 灵渠 / 2 聚灵阵 / 3 丹炉 / 4 修炼室 / 5 聚灵石阵 / 6 问道台 / 7 天工阁 / 8 青芽灵圃 / 9 赤阳灵圃；工具按解锁进度显示，0 或右键取消，退格进入拆除。",
        "滚轮缩放，WASD 或方向键平移，中键拖动，F 全图，H 归位，P 暂停，Esc 收起书页或打开暂停。",
        "更详细的引导与操作说明在游戏内「掌门手札」、选中建筑右栏与底部工具栏。",
        "",
    ])


def build_bundle(art: dict, template: Path) -> dict:
    if BUNDLE_DIR.exists():
        shutil.rmtree(BUNDLE_DIR)
    BUNDLE_DIR.mkdir(parents=True)
    exported_exe = BUNDLE_DIR / EXE_NAME
    prepare_export_stage(template)
    try:
        editor_userdata = EXPORT_STAGE / ".appdata"
        imported = run_checked([str(GODOT_EDITOR), "--headless", "--path", str(EXPORT_STAGE), "--import"], isolated_appdata=editor_userdata)
        require_clean_godot_log(imported, "import")
        output = run_checked([str(GODOT_EDITOR), "--headless", "--path", str(EXPORT_STAGE), "--export-release", PRESET, str(exported_exe)], isolated_appdata=editor_userdata)
        require_clean_godot_log(output, "export")
    finally:
        shutil.rmtree(EXPORT_STAGE, ignore_errors=True)
    exported_pck = exported_exe.with_suffix(".pck")
    if not exported_exe.is_file() or exported_exe.stat().st_size == 0:
        raise BuildError("export command returned success but produced no executable")
    if not exported_pck.is_file() or exported_pck.stat().st_size == 0:
        raise BuildError("export command returned success but produced no PCK")
    if exported_exe.read_bytes()[:2] != b"MZ":
        raise BuildError("exported executable is not a Windows PE binary")

    art_count = stage_art(art, BUNDLE_DIR / "art" / "inkvein_v1")
    bundled_csv = BUNDLE_DIR / "i18n" / "text.csv"
    bundled_csv.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "i18n" / "text.csv", bundled_csv)
    (BUNDLE_DIR / "PLAYING.txt").write_text(bundle_readme(), encoding="utf-8", newline="\n")
    info = {
        "schema": "kaishan-release-build-v1",
        "application": "开脉仙门 · 墨青灵脉",
        "target": "windows-x86_64",
        "preset": PRESET,
        "engine_version": GODOT_VERSION,
        "built_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "candidate": True,
        "art_pack": str(art["manifest"].get("id", "inkvein_v1")),
        "art_status": str(art["manifest"].get("integration", {}).get("status", "")),
        "art_pack_sha256": sha256_file(art["manifest_path"]),
        "art_files": art_count,
        "art_validation": art["summary"],
        "runtime_text": {"path": "i18n/text.csv", "bytes": bundled_csv.stat().st_size, "sha256": sha256_file(bundled_csv)},
        "artifacts": {
            EXE_NAME: {"bytes": exported_exe.stat().st_size, "sha256": sha256_file(exported_exe)},
            exported_pck.name: {"bytes": exported_pck.stat().st_size, "sha256": sha256_file(exported_pck)},
        },
    }
    info_path = BUNDLE_DIR / "BUILD-INFO.json"
    info_path.write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")

    sums = []
    for path in sorted(p for p in BUNDLE_DIR.rglob("*") if p.is_file() and p.name != "SHA256SUMS.txt"):
        sums.append(f"{sha256_file(path)}  {path.relative_to(BUNDLE_DIR).as_posix()}")
    (BUNDLE_DIR / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n", encoding="utf-8", newline="\n")
    return info


def zip_bundle() -> dict:
    partial = ZIP_PATH.with_name(ZIP_PATH.name + ".part")
    with zipfile.ZipFile(partial, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(p for p in BUNDLE_DIR.rglob("*") if p.is_file()):
            archive.write(path, f"{BUNDLE_NAME}/{path.relative_to(BUNDLE_DIR).as_posix()}")
    partial.replace(ZIP_PATH)
    with zipfile.ZipFile(ZIP_PATH) as archive:
        corrupt = archive.testzip()
        if corrupt is not None:
            raise BuildError(f"ZIP integrity check failed at {corrupt}")
        names = archive.namelist()
    return {"path": str(ZIP_PATH), "bytes": ZIP_PATH.stat().st_size, "sha256": sha256_file(ZIP_PATH), "entries": len(names)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--download-templates", action="store_true", help="download official Godot 4.8 templates if no cached archive exists")
    args = parser.parse_args()
    try:
        if not GODOT_CONSOLE.is_file():
            raise BuildError(f"Godot console launcher missing: {GODOT_CONSOLE}")
        version_output = run_checked([str(GODOT_CONSOLE), "--version"]).strip()
        if GODOT_VERSION not in version_output:
            raise BuildError(f"unexpected Godot version: {version_output!r}")
        template = ensure_template(args.download_templates)
        print("template:", template)
        art = validate_art()
        info = build_bundle(art, template)
        archive = zip_bundle()
    except (BuildError, OSError, zipfile.BadZipFile) as error:
        print(f"WINDOWS BUILD FAILED: {error}", file=sys.stderr)
        return 1
    print("WINDOWS BUILD OK")
    print(json.dumps({"bundle": str(BUNDLE_DIR), "art_status": info["art_status"], "art_files": info["art_files"], "artifacts": info["artifacts"], "archive": archive}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
