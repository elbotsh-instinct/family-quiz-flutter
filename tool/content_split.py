#!/usr/bin/env python3
"""Split a published content pack into the pieces an incremental client fetches.

Why this exists
---------------
The pack is one zip: `bank.json` plus the whole `img/` tree. That means every
publish re-sends everything. The two publishes on 17 December cost 10.7 MB each
to move 144 edited questions in three categories and no pictures at all - 99% of
that download was bytes the phone already had.

This script writes the same content as pieces that carry their own hash, beside
the zip rather than instead of it:

    <out>/content-v2.json     the index: one entry per category, each with its sha256
    <out>/q/<id>.json         one file per category, questions plus the images it uses
    <out>/img/<sha256>.<ext>  every picture, named by its own hash

A client that already holds a category whose hash matches does not fetch it. A
picture whose hash it already has is not fetched either, and a picture used by
several questions is one file.

The old zip and `content.json` are untouched and must keep being published
alongside this: phones on an older build only understand those.

Usage
-----
    tool/content_split.py --bank bank.json --images img --out dist

`bank.json` is the served bank (the same file that goes into the zip). The
output is deterministic: same input, same bytes, so a publish that changed
nothing produces no diff and clients download nothing.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys

# The image extensions the app's own resolver tries, in its order. A ref in
# bank.json is written without one (`rb/snow_0`), so the extension is decided
# here and carried in the category file.
IMAGE_EXTS = ("webp", "jpg", "png", "svg")

# Pictures a question points at. `imgs` is the list form; `img` the single one.
IMAGE_KEYS = ("imgs", "img")


def sha256_file(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def refs_of(question: dict) -> list[str]:
    out: list[str] = []
    for key in IMAGE_KEYS:
        value = question.get(key)
        if isinstance(value, str):
            out.append(value)
        elif isinstance(value, list):
            out.extend(v for v in value if isinstance(v, str))
    return out


def find_image(images_root: str, ref: str) -> tuple[str, str] | None:
    """The file for a ref, and its extension, or None when it is not on disk."""
    for ext in IMAGE_EXTS:
        candidate = os.path.join(images_root, *ref.split("/")) + "." + ext
        if os.path.isfile(candidate):
            return candidate, ext
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bank", required=True, help="the served bank.json")
    parser.add_argument("--images", required=True, help="the img/ directory beside it")
    parser.add_argument("--out", required=True, help="where the split pieces are written")
    parser.add_argument(
        "--prefix",
        default="q",
        help="directory the category files are published under, relative to the index",
    )
    parser.add_argument(
        "--img-prefix",
        default="img",
        help="directory the pictures are published under, relative to the index",
    )
    parser.add_argument(
        "--quiet",
        action="store_true",
        help="print only the one-line summary",
    )
    args = parser.parse_args()

    with open(args.bank, encoding="utf-8") as handle:
        bank = json.load(handle)

    version = bank.get("version")
    cats = bank.get("cats")
    if not isinstance(version, str) or not version.startswith("v"):
        print(f"bank has no usable version: {version!r}", file=sys.stderr)
        return 1
    if not isinstance(cats, list) or not cats:
        print("bank has no categories", file=sys.stderr)
        return 1

    categories_dir = os.path.join(args.out, args.prefix)
    images_dir = os.path.join(args.out, args.img_prefix)
    os.makedirs(categories_dir, exist_ok=True)
    os.makedirs(images_dir, exist_ok=True)

    # Every picture, once, under its own hash. Two refs that point at the same
    # bytes become one file on the phone and one download.
    written_images: dict[str, dict] = {}
    index: list[dict] = []
    total_questions = 0

    for position, cat in enumerate(cats, start=1):
        # Position, not name: the bank's categories have no ids of their own,
        # and the game's order is stable. The name travels with the entry so a
        # client can refuse a file that answers for the wrong category.
        cat_id = f"c{position:02d}"
        name = cat.get("name")
        if not isinstance(name, str) or not name:
            print(f"category {position} has no name", file=sys.stderr)
            return 1

        image_index: dict[str, dict] = {}
        for level in ("easy", "medium", "hard"):
            for question in cat.get(level) or []:
                total_questions += 1
                for ref in refs_of(question):
                    if ref in image_index:
                        continue
                    found = find_image(args.images, ref)
                    if found is None:
                        # A question whose picture is missing is a question the
                        # app must not show. It is named here rather than
                        # silently dropped, so a publish that breaks a ref is
                        # visible in the log.
                        print(f"warning: {cat_id} {question.get('id')} needs {ref}, no file", file=sys.stderr)
                        image_index[ref] = {"missing": True}
                        continue
                    path, ext = found
                    digest = sha256_file(path)
                    size = os.path.getsize(path)
                    image_index[ref] = {"sha256": digest, "ext": ext, "bytes": size}
                    if digest not in written_images:
                        written_images[digest] = {"ext": ext, "bytes": size}
                        shutil.copyfile(path, os.path.join(images_dir, f"{digest}.{ext}"))

        # No version field in the category file, on purpose. The file's identity
        # is its hash: put the publish version in here and every publish changes
        # every category, which is the whole problem this exists to fix. The
        # version travels in the index entry instead.
        payload = {
            "id": cat_id,
            "name": name,
            "images": dict(sorted(image_index.items())),
            "easy": cat.get("easy") or [],
            "medium": cat.get("medium") or [],
            "hard": cat.get("hard") or [],
        }
        body = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        target = os.path.join(categories_dir, f"{cat_id}.json")
        with open(target, "wb") as handle:
            handle.write(body)
        index.append(
            {
                "id": cat_id,
                "name": name,
                "version": version,
                "bytes": len(body),
                "sha256": hashlib.sha256(body).hexdigest(),
                "url": f"{args.prefix}/{cat_id}.json",
            }
        )

    manifest = {
        "format": 2,
        "version": version,
        # Pictures are named by their own hash, so the client builds their url
        # from this prefix rather than carrying one per entry: the same picture
        # is one file however many questions point at it.
        "imageBase": args.img_prefix,
        "categories": index,
    }
    manifest_body = json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=False).encode("utf-8")
    with open(os.path.join(args.out, "content-v2.json"), "wb") as handle:
        handle.write(manifest_body)

    image_bytes = sum(entry["bytes"] for entry in written_images.values())
    category_bytes = sum(entry["bytes"] for entry in index)
    biggest = max(index, key=lambda entry: entry["bytes"])
    print(
        f"{version}: {len(index)} categories, {total_questions} questions, "
        f"{len(written_images)} distinct pictures. "
        f"index {len(manifest_body) / 1024:.1f} KB, categories {category_bytes / 1024:.1f} KB, "
        f"pictures {image_bytes / 1048576:.2f} MB. "
        f"Biggest category {biggest['id']} {biggest['bytes'] / 1024:.1f} KB."
    )
    if not args.quiet:
        for entry in index:
            print(f"  {entry['id']} {entry['name']:<18} {entry['bytes'] / 1024:8.1f} KB  {entry['sha256'][:12]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
