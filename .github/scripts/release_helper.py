#!/usr/bin/env python3
"""Helper for managing SemVer versions, CHANGELOG.md, and GitHub release notes."""

from __future__ import annotations

import argparse
from datetime import date
import os
from pathlib import Path
import re
import subprocess
import sys

SEMVER_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$")
PUBSPEC_VERSION_RE = re.compile(r"^version:\s*([^\s#]+)", re.MULTILINE)


def run_git(*args: str) -> str:
    """Runs a git command and returns stripped stdout, or empty string on error."""
    result = subprocess.run(
        ["git", *args],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        return ""
    return result.stdout.strip()


def read_pubspec_version(pubspec_path: Path) -> tuple[str, int]:
    """Extracts (version_name, build_number) from pubspec.yaml."""
    content = pubspec_path.read_text(encoding="utf-8")
    match = PUBSPEC_VERSION_RE.search(content)
    if not match:
        raise ValueError(f"Could not find 'version:' in {pubspec_path}")

    raw_version = match.group(1).strip()
    semver_match = SEMVER_RE.match(raw_version)
    if not semver_match:
        raise ValueError(f"Unsupported version format in pubspec.yaml: {raw_version}")

    major, minor, patch, build = semver_match.groups()
    return f"{major}.{minor}.{patch}", int(build or "1")


def compute_next_version(
    current_version: str,
    current_build: int,
    bump: str,
    custom_version: str | None,
) -> tuple[str, int]:
    """Calculates the next semantic version name and incremented build number."""
    next_build = current_build + 1
    if custom_version and custom_version.strip():
        cleaned = custom_version.strip().lstrip("v")
        match = SEMVER_RE.match(cleaned)
        if not match:
            raise ValueError(
                f"Invalid custom_version '{custom_version}'. Expected X.Y.Z or X.Y.Z+B."
            )
        major, minor, patch, custom_build = match.groups()
        resolved_build = int(custom_build) if custom_build else next_build
        return f"{major}.{minor}.{patch}", resolved_build

    major, minor, patch = (int(part) for part in current_version.split("."))
    if bump == "major":
        return f"{major + 1}.0.0", next_build
    if bump == "minor":
        return f"{major}.{minor + 1}.0", next_build
    if bump == "patch":
        return f"{major}.{minor}.{patch + 1}", next_build
    raise ValueError(f"Unsupported bump type: {bump}")


def resolve_build_version(
    *,
    pubspec_path: Path,
    github_ref: str,
    github_ref_name: str,
    run_number: str,
    release_tag: str,
    version_name: str,
    build_number: str,
) -> dict[str, str]:
    """Resolves effective version_name, build_number, and release tag for CI builds."""
    pubspec_ver, pubspec_build = read_pubspec_version(pubspec_path)

    resolved_tag = release_tag.strip()
    if not resolved_tag and github_ref.startswith("refs/tags/v"):
        resolved_tag = github_ref_name.strip()

    resolved_version = version_name.strip()
    resolved_build = build_number.strip()

    if not resolved_version:
        if resolved_tag:
            stripped = resolved_tag.lstrip("v")
            resolved_version = stripped.split("+", 1)[0]
            if "+" in stripped and not resolved_build:
                resolved_build = stripped.split("+", 1)[1]
        else:
            resolved_version = pubspec_ver

    if not resolved_build:
        resolved_build = str(pubspec_build) if resolved_tag else (run_number.strip() or str(pubspec_build))

    return {
        "resolved_version": resolved_version,
        "resolved_build": resolved_build,
        "resolved_tag": resolved_tag,
    }


def find_previous_release_ref(exclude_tag: str | None = None) -> str | None:
    """Finds the most recent v* tag (excluding exclude_tag) or last release commit."""
    tags_raw = run_git("tag", "--list", "v*", "--sort=-v:refname")
    for tag in tags_raw.splitlines():
        tag = tag.strip()
        if tag and tag != exclude_tag:
            return tag

    release_commit = run_git("log", "--grep=^chore(release):", "-n", "1", "--format=%H")
    if release_commit:
        return release_commit
    return None


def collect_categorized_commits(since_ref: str | None) -> str:
    """Collects commits since since_ref and formats them by Conventional Commit type."""
    rev_range = f"{since_ref}..HEAD" if since_ref else "HEAD"
    log_raw = run_git("log", rev_range, "--no-merges", "--pretty=format:%h|%s")

    categories: dict[str, list[str]] = {
        "Features": [],
        "Fixes": [],
        "Documentation": [],
        "Other Changes": [],
    }

    for line in log_raw.splitlines():
        if "|" not in line:
            continue
        sha, subject = line.split("|", 1)
        subject = subject.strip()
        if not subject or subject.startswith("chore(release):"):
            continue

        lower = subject.lower()
        if lower.startswith("feat"):
            categories["Features"].append(f"- {subject} (`{sha}`)")
        elif lower.startswith("fix"):
            categories["Fixes"].append(f"- {subject} (`{sha}`)")
        elif lower.startswith("docs"):
            categories["Documentation"].append(f"- {subject} (`{sha}`)")
        else:
            categories["Other Changes"].append(f"- {subject} (`{sha}`)")

    sections: list[str] = []
    for title, items in categories.items():
        if items:
            sections.append(f"### {title}\n" + "\n".join(items))

    if not sections:
        return "### Changes\n- Maintenance and build updates."
    return "\n\n".join(sections)


def update_pubspec_version(pubspec_path: Path, version_name: str, build_number: int) -> None:
    """Writes the updated version: X.Y.Z+B back into pubspec.yaml."""
    content = pubspec_path.read_text(encoding="utf-8")
    updated = PUBSPEC_VERSION_RE.sub(
        f"version: {version_name}+{build_number}",
        content,
        count=1,
    )
    pubspec_path.write_text(updated, encoding="utf-8")


def update_changelog(
    changelog_path: Path,
    version_name: str,
    build_number: int,
    notes_body: str,
    summary: str | None,
) -> None:
    """Prepends a new version entry to CHANGELOG.md."""
    today = date.today().isoformat()
    header = "# Changelog\n\nAll notable changes to **Cam Studio (Flutter)** are documented in this file.\n"
    existing = changelog_path.read_text(encoding="utf-8") if changelog_path.exists() else header

    summary_block = f"\n{summary.strip()}\n" if summary and summary.strip() else ""
    entry = f"## [{version_name}] - {today} (build +{build_number})\n{summary_block}\n{notes_body}\n"

    marker = re.search(r"^## \[", existing, re.MULTILINE)
    if marker:
        prefix = existing[: marker.start()].rstrip()
        suffix = existing[marker.start() :].lstrip()
        new_content = f"{prefix}\n\n{entry}\n{suffix}"
    else:
        new_content = f"{existing.rstrip()}\n\n{entry}"

    changelog_path.write_text(new_content.rstrip() + "\n", encoding="utf-8")


def extract_changelog_section(changelog_path: Path, version_name: str) -> str | None:
    """Extracts the body of ## [version_name] from CHANGELOG.md if present."""
    if not changelog_path.exists():
        return None
    content = changelog_path.read_text(encoding="utf-8")
    pattern = re.compile(
        rf"^## \[{re.escape(version_name)}\][^\n]*\n(.*?)(?=^## \[|\Z)",
        re.MULTILINE | re.DOTALL,
    )
    match = pattern.search(content)
    if not match:
        return None
    body = match.group(1).strip()
    return body or None


def write_github_output(values: dict[str, str]) -> None:
    """Writes key=value pairs once to GITHUB_OUTPUT if set, and echoes to stdout."""
    output_file = os.environ.get("GITHUB_OUTPUT")
    for key, value in values.items():
        print(f"{key}={value}")
    if output_file:
        with open(output_file, "a", encoding="utf-8") as fh:
            for key, value in values.items():
                fh.write(f"{key}={value}\n")


def main() -> int:
    parser = argparse.ArgumentParser(description="Manage Cam Studio versions and changelogs.")
    subparsers = parser.add_subparsers(dest="command", required=True)

    resolve_cmd = subparsers.add_parser("resolve")
    resolve_cmd.add_argument("--pubspec", type=Path, default=Path("pubspec.yaml"))
    resolve_cmd.add_argument("--github-ref", default="")
    resolve_cmd.add_argument("--github-ref-name", default="")
    resolve_cmd.add_argument("--run-number", default="1")
    resolve_cmd.add_argument("--release-tag", default="")
    resolve_cmd.add_argument("--version-name", default="")
    resolve_cmd.add_argument("--build-number", default="")

    bump_cmd = subparsers.add_parser("bump")
    bump_cmd.add_argument("--pubspec", type=Path, default=Path("pubspec.yaml"))
    bump_cmd.add_argument("--changelog", type=Path, default=Path("CHANGELOG.md"))
    bump_cmd.add_argument("--bump", choices=["patch", "minor", "major"], default="patch")
    bump_cmd.add_argument("--custom-version", default="")
    bump_cmd.add_argument("--summary", default="")

    notes_cmd = subparsers.add_parser("notes")
    notes_cmd.add_argument("--version", required=True)
    notes_cmd.add_argument("--build-number", required=True)
    notes_cmd.add_argument("--tag", default="")
    notes_cmd.add_argument("--changelog", type=Path, default=Path("CHANGELOG.md"))
    notes_cmd.add_argument("--out", type=Path, required=True)
    notes_cmd.add_argument("--rolling", action="store_true")

    args = parser.parse_args()

    if args.command == "resolve":
        resolved = resolve_build_version(
            pubspec_path=args.pubspec,
            github_ref=args.github_ref,
            github_ref_name=args.github_ref_name,
            run_number=args.run_number,
            release_tag=args.release_tag,
            version_name=args.version_name,
            build_number=args.build_number,
        )
        write_github_output(resolved)
        return 0

    if args.command == "bump":
        current_version, current_build = read_pubspec_version(args.pubspec)
        next_version, next_build = compute_next_version(
            current_version=current_version,
            current_build=current_build,
            bump=args.bump,
            custom_version=args.custom_version,
        )
        prev_ref = find_previous_release_ref(exclude_tag=f"v{next_version}")
        notes_body = collect_categorized_commits(prev_ref)

        update_pubspec_version(args.pubspec, next_version, next_build)
        update_changelog(
            args.changelog,
            next_version,
            next_build,
            notes_body,
            args.summary,
        )
        write_github_output(
            {
                "version_name": next_version,
                "build_number": str(next_build),
                "tag_name": f"v{next_version}",
            }
        )
        return 0

    if args.command == "notes":
        clean_version = args.version.lstrip("v")
        body = None if args.rolling else extract_changelog_section(args.changelog, clean_version)
        if not body:
            prev_ref = find_previous_release_ref(exclude_tag=args.tag or None)
            body = collect_categorized_commits(prev_ref)

        header = (
            f"Automated debug APK build from `main` (**v{clean_version}+{args.build_number}**)."
            if args.rolling
            else f"**Cam Studio v{clean_version}** (build `+{args.build_number}`)"
        )
        install_note = (
            "### Download & Install (Android)\n"
            "1. Download `cam-studio-debug.apk` from the **Assets** section below.\n"
            "2. Open the APK on your Android phone and allow **Install unknown apps** if prompted."
        )
        full_notes = f"{header}\n\n{body}\n\n{install_note}\n"
        args.out.write_text(full_notes, encoding="utf-8")
        return 0

    return 1


if __name__ == "__main__":
    sys.exit(main())
