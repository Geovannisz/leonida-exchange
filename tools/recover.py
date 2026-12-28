"""Recover one copied Vodka SARC story slot into a NEW ZIP. Requires Python 3.11+ and Luau CLI."""
import argparse
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from zipfile import ZipFile, BadZipFile, ZIP_DEFLATED
import zlib

ROOT = Path(__file__).resolve().parents[1]
NAME = "Leonida Exchange 0.1"
NATIVE = {"Save Game Data", "Save Game Header"}
PAGE = 4096
MAX_CONTAINER = 32 * 1024 * 1024
MODULES = ("messages_en", "dividends", "catalog", "sites", "fleets", "economy", "portfolio", "desk", "desk_save", "save", "clock", "market")


def check(condition, reason):
    if not condition:
        raise ValueError(reason)


def page(i):
    return NAME if i == 1 else f"{NAME} p{i}"


def read_files(path):
    """Accept exactly one slot. No extraction, sidecars or arbitrary paths."""
    if path.is_dir():
        files = list(path.iterdir())
        check(len(files) <= 68 and all(f.is_file() and not f.is_symlink() for f in files),
              "Select a single copied v-number directory containing regular files.")
        before = {f: (f.stat().st_size, f.stat().st_mtime_ns) for f in files}
        check(sum(size for size, _ in before.values()) <= MAX_CONTAINER, "Container too large.")
        data = {f.name: f.read_bytes() for f in files}
        check(before == {f: (f.stat().st_size, f.stat().st_mtime_ns) for f in path.iterdir()},
              "Files changed during read. Close the game and copy again.")
        return path.name, data
    check(path.stat().st_size <= MAX_CONTAINER, "Archive too large.")
    with ZipFile(path) as archive:
        names = archive.namelist()
        check(0 < len(names) <= 69 and len(names) == len(set(names)), "Empty, duplicate or oversized archive.")
        check(sum(f.file_size for f in archive.infolist()) <= MAX_CONTAINER, "Container too large.")
        folder = names[0].split("/")[0]
        check(all(n.startswith(folder + "/") for n in names), "ZIP must contain one v-number directory only.")
        return folder, {n[len(folder)+1:]: archive.read(n) for n in names if n != folder + "/"}


def parse(files):
    check("blobs" in files and "manifest" in files, "Missing blobs or manifest.")
    count = int.from_bytes(files["blobs"], "little") if len(files["blobs"]) == 4 else 0
    check(3 <= count <= 66 and set(files) == {"blobs", "manifest", *map(str, range(count))},
          "Missing or extra blob files. Restore a complete backup.")
    names = []
    b = files["manifest"]
    check(len(b) <= 68 * (count + 2), "Oversized manifest.")
    for _ in range(count + 2):
        size = int.from_bytes(b[:4], "little")
        check(0 < size <= 64 and len(b) >= 4 + size, "Invalid manifest name length.")
        name = b[4:4 + size].decode("ascii")
        check(name.isprintable(), "Invalid blob name.")
        names.append(name)
        b = b[4 + size:]
    check(not b and names[0] == names[1] and re.fullmatch(r"SARC00(?:0[0-9]|1[0-5])", names[0]),
          "Invalid or unsupported story slot manifest.")
    check(len(set(names[2:])) == count, "Duplicate blob names.")
    blobs = {name: files[str(i)] for i, name in enumerate(names[2:])}
    check(NATIVE <= blobs.keys(), "Missing campaign data.")
    header = blobs["Save Game Header"]
    length = len(blobs["Save Game Data"])
    check(len(header) == 0x128 and length >= 0x171 and struct.unpack_from("<II", header) == (6, length),
          "Unsupported campaign header or truncated campaign payload.")
    return names[0], blobs


def verify(raw):
    check(len(raw) >= 15 and raw[:3] in (b"LX2", b"LX3", b"LX4", b"LX5", b"LX6"),
          "Expected a checksummed LX2-LX6 portfolio. LX1 does not need multi-page recovery.")
    body = raw[15:]
    check(len(body) == int.from_bytes(raw[3:7], "little") and len(raw) <= 16 * PAGE, "Incorrect portfolio length.")
    x, y = len(body), 0
    end = len(body) // 4 * 4
    for (word,) in struct.iter_unpack("<I", body[:end]):
        x = (x + word) % 4294967291
        y = (y + x) % 4294967291
    for byte in body[end:]:
        x = (x + byte) % 4294967291
        y = (y + x) % 4294967291
    check(raw[7:15] == struct.pack("<II", x, y), "Portfolio checksum mismatch. Use another complete backup.")


def portfolio(blobs, *, salvage=False):
    check(NAME in blobs, "Missing Leonida root. Select a story slot containing a portfolio.")
    size = int.from_bytes(blobs[NAME][3:7], "little") + 15
    check(size <= 16 * PAGE, "Unsupported portfolio length.")
    if salvage:
        check(blobs[NAME][:3]==b"LX5" and size>2*PAGE, "Expected a paged LX5 save.")
    parts = []
    other = blobs.copy()
    for i in range(1, (size + PAGE - 1) // PAGE + 1):
        part = other.pop(page(i), None)
        check(part is not None, f"Missing Leonida page {i}. Restore a complete backup.")
        expected=min(PAGE,size-len(parts)*PAGE)
        if salvage and i*PAGE>=size:
            check(0<len(part)<expected, "Only a short final LX5 page is eligible.")
        else:
            check(len(part)==expected, f"Wrong length for Leonida page {i}: expected {expected}, got {len(part)}.")
        parts.append(part)
    check(not any(k.startswith(NAME + " p") for k in other), "Extra Leonida pages. Keep this copy for manual review.")
    raw = b"".join(parts)
    if not salvage:
        verify(raw)
    return raw, other


def cache_path(raw):
    index = 0
    for byte in raw[7:15]:
        index = (index * 31 + byte) % 128
    return f"LeonidaExchange.history.cache/{index}.lx6"


def convert(raw, pages, luau, cached=None, *, salvage=False):
    exe = shutil.which(luau)
    check(exe, "Install the Luau CLI and pass --luau with the path to luau.exe.")
    parts = ["local modules = {}", "local function require(name) return assert(modules[name]) end"]
    for name in MODULES:
        unit = "lx_" + name
        body = (ROOT / "scripts/lib" / (unit + ".luau")).read_text(encoding="utf-8-sig")
        parts.append(f"modules.{unit} = (function()\n{body}\nend)()")
    parts.append("local salvage = "+("true" if salvage else "false"))
    literal = "".join("\\%03d" % byte for byte in raw)
    parts.append(f'local raw, budget = "{literal}", {PAGE * pages}')
    if cached is not None:
        verify(cached)
        literal = "".join("\\%03d" % byte for byte in cached)
        parts.append(f'local cached = "{literal}"')
    parts.append((ROOT / "tools/recover.luau").read_text(encoding="utf-8-sig"))
    with tempfile.TemporaryDirectory(prefix="lx-recovery-") as tmp:
        fixture = Path(tmp) / "recover.luau"
        fixture.write_text("\n".join(parts), encoding="utf-8")
        run = subprocess.run([str(Path(exe).resolve()), str(fixture)], cwd=tmp, timeout=30, capture_output=True)
    if run.returncode:
        raise ValueError("Financial/history validation failed or page budget too small. "
                         "Keep original. Check the backup and available slots. " +
                         run.stderr.decode(errors="replace").split("\n")[0][:200])
    stats, small, full = run.stdout.decode("ascii").splitlines()
    small, full = bytes.fromhex(small), bytes.fromhex(full)
    for value in (small, full):
        verify(value)
    check(small.startswith(b"LX6") and len(small) <= PAGE * pages, "Invalid recovery output.")
    return small, full, tuple(map(int, stats.split()))


def serialize(slot, blobs):
    names = sorted(blobs)
    manifest = b"".join(struct.pack("<I", len(k)) + k.encode("ascii") for k in [slot, slot, *names])
    return {"blobs": struct.pack("<I", len(names)), "manifest": manifest,
            **{str(i): blobs[k] for i, k in enumerate(names)}}


def recover(source, output, pages=12, luau="luau", *, salvage=False, cache_root=None):
    check(1 <= pages <= 15, "Choose 1-15 available pages.")
    check(output.suffix.lower() == ".zip" and not os.path.lexists(output), "Choose an unused output ZIP path.")
    if source.is_dir():
        check(not output.resolve().is_relative_to(source.resolve()), "Choose a destination outside the source.")
    folder, files = read_files(source)
    check(re.fullmatch(r"v[0-9]{1,10}", folder), "Expected a directory such as v3073.")
    slot, blobs = parse(files)
    raw, other = portfolio(blobs, salvage=salvage)
    pages = min(pages, 16 - len((other.keys() - NATIVE) | {"vise.social.player"}))
    check(pages > 0, "No remaining VISE slots. Keep the backup for manual review.")
    cached = None
    if raw.startswith(b"LX6") and (source.is_dir() or cache_root is not None):
        path = (cache_root or source.parent) / cache_path(raw)
        if cache_root is not None:
            for item in (path.parent,path):
                if os.path.lexists(item):
                    check(not item.lstat().st_file_attributes & 1024, "Linked cache entry.")
        if path.is_file() and path.stat().st_size <= 32 * PAGE:
            record = path.read_bytes()
            if record.startswith(raw):
                cached = record[len(raw):]
    if raw.startswith(b"LX6") and cached is None:
        print("No matching external cache. Only history in the selected slot can be recovered.", file=sys.stderr)
    small, full, stats = convert(raw, pages, luau, cached, salvage=salvage)
    if salvage:
        check(stats==(0,0,0) and full==small, "Unexpected account or chart data.")
    check(len(small) < len(raw), "No reduction. Keep the original or choose a smaller --pages budget.")
    new = {page(i // PAGE + 1): small[i:i + PAGE] for i in range(0, len(small), PAGE)}
    expected = {folder + "/" + k: v for k, v in serialize(slot, other | new).items()}
    if full != small:
        expected[cache_path(small)] = small + full
    with tempfile.TemporaryDirectory(dir=output.parent, prefix="lx-export-") as temp:
        result = Path(temp) / "verified.zip"
        with ZipFile(result, "x", ZIP_DEFLATED) as z:
            z.mkdir(folder + "/")
            for name, value in expected.items():
                z.writestr(name, value)
        with ZipFile(result) as z:
            check(all(z.read(k) == v for k, v in expected.items()), "ZIP verification failed.")
            newslot, saved = parse({k.split("/")[1]: z.read(k) for k in expected if k.startswith(folder + "/")})
            check(newslot == slot and portfolio(saved) == (small, other), "Readback mismatch.")
        if os.name == "nt":
            result.rename(output)  # Windows rejects an existing target.
        else:
            os.link(result, output)
    return slot, len(raw), len(small), len(new), *stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Copied v-number folder or ZIP containing one folder")
    parser.add_argument("output", type=Path, help="New ZIP outside the source")
    parser.add_argument("--pages", type=int, default=12, help="Maximum available LX pages (default 12)")
    parser.add_argument("--luau", default="luau", help="Path to Luau CLI")
    args = parser.parse_args()
    try:
        slot, old, new, pages, positions, trades, bars = recover(**vars(args))
    except (OSError, ValueError, RuntimeError, BadZipFile, zlib.error, subprocess.SubprocessError) as exc:
        print(f"Recovery stopped. Source unchanged. {exc}", file=sys.stderr)
        return 1
    print(f"{slot} {old} -> {new} bytes ({pages} pages), {positions} positions, {trades} ledger rows, {bars} candles.")
    print(f"Verified copy only: {args.output}. Keep the original and back up any cache before importing.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
