"""Check, install or distribute only the Canvas files. Requires Python 3.9+."""

import argparse
import difflib
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "tools" / "canvas-files.json"


def normalized(data):
    return data.replace(b"\r\n", b"\n")


def digest(data):
    return hashlib.sha256(normalized(data)).hexdigest()


def sources():
    """A null digest denotes a new file in the overlay."""
    for name, base in json.loads(MANIFEST.read_text(encoding="utf-8")).items():
        path = PurePosixPath(name)
        if (path.is_absolute() or "\\" in name or ":" in name or ".." in path.parts
                or str(path) != name or not name.isascii()
                or not (name == "UDKGame/Config/DefaultRenegadeX.ini"
                        or (name.startswith("Development/Src/") and name.endswith(".uc")))):
            raise ValueError(f"Unexpected source path {name!r}")
        source = (ROOT / path).resolve()
        if ROOT not in source.parents:
            raise ValueError(f"Source resolves outside the overlay {name}")
        data = normalized(source.read_bytes())
        yield name, base, data


def plan(sdk, pristine=False, *, previous=None, overlay=None):
    """Preflight every target before changing any file."""
    changes, conflicts = [], []
    installed = 0
    sdk = sdk.resolve(strict=True)
    for name, base, data in (sources() if overlay is None else overlay):
        target = sdk / name
        if sdk not in target.resolve().parents or target.is_symlink():
            conflicts.append(f"Unexpected target path {name}")
            continue
        old = target.read_bytes() if target.exists() else None
        if not pristine and old is not None and normalized(old) == data:
            installed += 1
            continue
        actual = None if old is None else digest(old)
        if previous is not None and name in previous:
            if actual != previous[name]:
                conflicts.append(f"SDK file changed since the last sync {name}")
                continue
        elif actual != base:
            conflicts.append(f"Missing or modified SDK file {name}" if base else
                             f"An existing file conflicts with {name}")
            continue
        # SDK source is CRLF on Windows. Keep LF for an existing LF file.
        if old is None or b"\r\n" in old:
            data = data.replace(b"\n", b"\r\n")
        changes.append((name, target, old, data))
    if conflicts:
        raise ValueError("\n".join(conflicts) + "\nNo files changed.")
    print(f"{len(changes)} files to apply, {installed} already current")
    return changes


def replace_file(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        temporary = Path(stream.name)
        try:
            stream.write(data)
        except BaseException:
            stream.close()
            temporary.unlink(missing_ok=True)
            raise
    try:
        if path.exists():
            temporary.chmod(path.stat().st_mode)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def install(changes, *, receipt=None):
    written = []
    try:
        # Save the sync receipt last, so a failed write rolls back the SDK too.
        steps = changes if receipt is None else [*changes, receipt]
        for name, target, old, data in steps:
            if (target.read_bytes() if target.exists() else None) != old:
                raise ValueError(f"Changed after check {name}")
            replace_file(target, data)
            written.append((target, old, data))
    except BaseException:
        for target, old, data in reversed(written):
            if target.is_file() and target.read_bytes() == data:
                if old is None:
                    target.unlink()
                else:
                    replace_file(target, old)
        raise
    print(f"Installed {len(changes)} SDK file{'s' if len(changes) != 1 else ''}")


def sync(sdk, dry_run=False):
    """Update a development SDK only where the previous deployment is still intact."""
    sdk = sdk.resolve(strict=True)
    if sdk == ROOT:
        raise ValueError("Use the SDK directory containing Binaries, Development and UDKGame.")
    key = hashlib.sha256(os.fsencode(os.path.normcase(str(sdk)))).hexdigest()
    receipt = ROOT / ".local" / (key + ".json")
    if receipt.is_symlink() or receipt.resolve() != receipt:
        raise ValueError("Unexpected sync receipt path")
    old = receipt.read_bytes() if receipt.exists() else None
    previous = json.loads(old) if old is not None else {}
    if not isinstance(previous, dict) or any(
            not isinstance(value, str) or len(value) != 64 for value in previous.values()):
        raise ValueError("Invalid sync receipt")

    # Read each source once. Record the same bytes used to plan the writes.
    overlay = list(sources())
    changes = plan(sdk, previous=previous, overlay=overlay)
    for name, *_ in changes:
        print(name)
    if dry_run:
        return
    hashes = {name: digest(data) for name, _, data in overlay}
    state = json.dumps(hashes, sort_keys=True, indent=2).encode("utf-8")
    receipt.parent.mkdir(exist_ok=True)
    update = None if old == state else ("sync receipt", receipt, old, state)
    install(changes, receipt=update)


def bundle(output):
    """Use a stable order, timestamp and line endings regardless of checkout."""
    with zipfile.ZipFile(output, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, _, data in sources():
            archive.writestr(zipfile.ZipInfo(name), data.replace(b"\n", b"\r\n"),
                             compress_type=zipfile.ZIP_DEFLATED)
    print(f"Wrote {output}")


def patch(output, changes):
    """Produce a unified patch matching the supplied clean SDK's line endings."""
    with output.open("xb") as stream:
        for name, _, old, data in changes:
            path = name.encode("ascii")
            stream.write(b"diff --git a/" + path + b" b/" + path + b"\n")
            before = b"a/" + path
            if old is None:
                stream.write(b"new file mode 100644\n")
                before = b"/dev/null"
            diff = difflib.diff_bytes(difflib.unified_diff,
                                      (old or b"").splitlines(keepends=True),
                                      data.splitlines(keepends=True), before, b"b/" + path)
            for line in diff:
                stream.write(line)
                if not line.endswith(b"\n"):
                    stream.write(b"\n\\ No newline at end of file\n")
    print(f"Wrote {output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    commands = {
        "check": "Check a clean SDK or verify an exact installation",
        "install": "Apply the overlay to a matching clean SDK",
        "sync": "Update a local development SDK across repeated edits",
        "patch": "Generate a patch against a clean SDK",
        "zip": "Package the source overlay",
    }
    for verb, description in commands.items():
        cmd = sub.add_parser(verb, help=description)
        if verb != "zip":
            cmd.add_argument("sdk", type=Path, help="directory containing Development and UDKGame")
        if verb == "sync":
            cmd.add_argument("--dry-run", action="store_true", help="show changes without writing")
        if verb in ("zip", "patch"):
            cmd.add_argument("output", type=Path, help="new output file")
    args = parser.parse_args()
    if args.action == "zip":
        bundle(args.output)
    elif args.action == "sync":
        sync(args.sdk, args.dry_run)
    else:
        changes = plan(args.sdk, pristine=args.action == "patch")
        if args.action == "install":
            install(changes)
        elif args.action == "patch":
            patch(args.output, changes)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        sys.exit(str(exc))
