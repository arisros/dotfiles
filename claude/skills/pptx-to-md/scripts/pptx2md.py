#!/usr/bin/env python3
"""Convert .pptx decks to markdown with slide snapshots and extracted pictures.

Output, next to each deck:
  <deck name>.md
  images/<deck-slug>/sNN-slide.png      full slide render
  images/<deck-slug>/sNN-<hash>.png     picture embedded in the deck
"""

import argparse
import hashlib
import io
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

import fitz
from PIL import Image
from pptx import Presentation
from pptx.enum.shapes import MSO_SHAPE_TYPE

TODO = "TODO"
SNAPSHOT_WIDTH = 1600
ROW_SEPARATOR = " | "


def slugify(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def render_pdf(pptx_path, pdf_path):
    soffice = shutil.which("soffice") or shutil.which("libreoffice")
    if soffice:
        subprocess.run(
            [soffice, "--headless", "--convert-to", "pdf", "--outdir", str(pdf_path.parent), str(pptx_path)],
            check=True,
            capture_output=True,
        )
        produced = pdf_path.parent / (pptx_path.stem + ".pdf")
        if produced != pdf_path:
            produced.rename(pdf_path)
        return
    if not Path("/Applications/Keynote.app").exists():
        raise RuntimeError("no slide renderer: install LibreOffice or Keynote, or pass --no-render")
    was_running = subprocess.run(["pgrep", "-x", "Keynote"], capture_output=True).returncode == 0
    script = f'''
    tell application "Keynote"
        set d to open POSIX file "{pptx_path}"
        export d to POSIX file "{pdf_path}" as PDF
        close d saving no
        if not {str(was_running).lower()} and (count of documents) is 0 then quit
    end tell
    '''
    subprocess.run(["osascript", "-e", script], check=True, capture_output=True, timeout=300)


def render_snapshots(pptx_path, image_dir, slide_numbers):
    """Returns {slide number: file name}. PDF export drops hidden slides, so pages map to visible ones."""
    with tempfile.TemporaryDirectory(dir=image_dir) as tmp:
        pdf_path = Path(tmp) / "deck.pdf"
        render_pdf(pptx_path, pdf_path)
        doc = fitz.open(pdf_path)
        if doc.page_count != len(slide_numbers):
            raise RuntimeError(
                f"renderer produced {doc.page_count} pages for {len(slide_numbers)} visible slides"
            )
        names = {}
        for page, number in zip(doc, slide_numbers):
            zoom = SNAPSHOT_WIDTH / page.rect.width
            name = f"s{number:02d}-slide.png"
            page.get_pixmap(matrix=fitz.Matrix(zoom, zoom)).save(image_dir / name)
            names[number] = name
        return names


def group_transform(group, parent):
    """Maps child coordinates of a group into slide coordinates."""
    xfrm = group._element.grpSpPr.xfrm
    px, py, psx, psy = parent
    if xfrm is None or xfrm.chExt is None or not xfrm.chExt.cx or not xfrm.chExt.cy:
        return parent
    sx = xfrm.ext.cx / xfrm.chExt.cx
    sy = xfrm.ext.cy / xfrm.chExt.cy
    ox = xfrm.off.x - xfrm.chOff.x * sx
    oy = xfrm.off.y - xfrm.chOff.y * sy
    return (px + ox * psx, py + oy * psy, psx * sx, psy * sy)


def walk(shapes, transform=(0, 0, 1, 1)):
    ox, oy, sx, sy = transform
    for shape in shapes:
        if shape.shape_type == MSO_SHAPE_TYPE.GROUP:
            yield from walk(shape.shapes, group_transform(shape, transform))
            continue
        top = oy + (shape.top or 0) * sy
        left = ox + (shape.left or 0) * sx
        yield shape, top, left, (shape.width or 0) * sx, (shape.height or 0) * sy


def clean(text):
    return re.sub(r"\s+", " ", text.replace("\x0b", " ")).strip()


def paragraphs(shape):
    out = []
    for para in shape.text_frame.paragraphs:
        text = clean("".join(run.text for run in para.runs) or para.text)
        if text:
            out.append((para.level or 0, text))
    return out


def table_markdown(table):
    rows = [[clean(cell.text).replace("|", "\\|") for cell in row.cells] for row in table.rows]
    if not any(cell for row in rows for cell in row):
        return ""
    width = max(len(r) for r in rows)
    rows = [r + [""] * (width - len(r)) for r in rows]
    lines = ["| " + " | ".join(rows[0]) + " |", "|" + "---|" * width]
    lines += ["| " + " | ".join(r) + " |" for r in rows[1:]]
    return "\n".join(lines)


def crop_from_snapshot(item, snapshot, slide_size, target):
    """WMF/EMF cannot be decoded by Pillow, so take the picture's region out of the slide render."""
    image = Image.open(snapshot)
    kx, ky = image.width / slide_size[0], image.height / slide_size[1]
    box = (
        max(0, int(item["left"] * kx)),
        max(0, int(item["top"] * ky)),
        min(image.width, int((item["left"] + item["width"]) * kx)),
        min(image.height, int((item["top"] + item["height"]) * ky)),
    )
    if box[2] <= box[0] or box[3] <= box[1]:
        return False
    image.crop(box).save(target)
    return True


def apply_crop(image, shape):
    """The blob holds the uncropped original, the slide may show only part of it."""
    left, top = getattr(shape, "crop_left", 0) or 0, getattr(shape, "crop_top", 0) or 0
    right, bottom = getattr(shape, "crop_right", 0) or 0, getattr(shape, "crop_bottom", 0) or 0
    if not any((left, top, right, bottom)):
        return image
    box = (
        int(image.width * max(left, 0)),
        int(image.height * max(top, 0)),
        int(image.width * (1 - max(right, 0))),
        int(image.height * (1 - max(bottom, 0))),
    )
    return image.crop(box) if box[2] > box[0] and box[3] > box[1] else image


def save_picture(item, image_dir, slide_number, saved, snapshot, slide_size):
    """Returns the file name, reusing the first save of an identical blob."""
    shape = item["shape"]
    try:
        blob = shape.image.blob
    except Exception:
        return None
    crop = repr([getattr(shape, f"crop_{side}", 0) for side in ("left", "top", "right", "bottom")])
    digest = hashlib.sha1(blob + crop.encode()).hexdigest()[:8]
    if digest in saved:
        return saved[digest]
    try:
        image = Image.open(io.BytesIO(blob))
        image.load()
        image = apply_crop(image, shape)
        name = f"s{slide_number:02d}-{digest}.png"
        image.save(image_dir / name)
    except Exception:
        name = f"s{slide_number:02d}-{digest}.png"
        if not (snapshot and crop_from_snapshot(item, snapshot, slide_size, image_dir / name)):
            name = f"s{slide_number:02d}-{digest}.{shape.image.ext}"
            (image_dir / name).write_bytes(blob)
    saved[digest] = name
    return name


def picture_digest(shape):
    try:
        return hashlib.sha1(shape.image.blob).hexdigest()[:8]
    except Exception:
        return None


def is_picture(shape):
    return shape.shape_type == MSO_SHAPE_TYPE.PICTURE or (
        shape.is_placeholder and hasattr(shape, "image")
    )


def slide_items(slide):
    items = []
    for shape, top, left, width, height in walk(slide.shapes):
        item = {"top": top, "left": left, "width": width, "height": height, "shape": shape}
        if is_picture(shape):
            items.append({**item, "kind": "picture"})
        elif getattr(shape, "has_table", False) and shape.has_table:
            items.append({**item, "kind": "table"})
        elif shape.has_text_frame:
            paras = paragraphs(shape)
            if paras:
                items.append({**item, "kind": "text", "paras": paras})
    return items


def rows_of(items):
    """Single-line text boxes sharing a baseline band become one row, left to right."""
    rows = []
    for item in sorted(items, key=lambda i: (i["top"], i["left"])):
        single = item["kind"] == "text" and len(item["paras"]) == 1
        center = item["top"] + item["height"] / 2
        row = rows[-1] if rows else None
        if single and row and row["single"] and row["top"] <= center <= row["bottom"]:
            row["items"].append(item)
            continue
        rows.append(
            {"single": single, "top": item["top"], "bottom": item["top"] + item["height"], "items": [item]}
        )
    return rows


def image_block(alt, rel_path):
    return f"![{alt}]({rel_path})\n\n> **Image content:**\n>\n> {TODO}"


def convert(pptx_path, render=True, force=False):
    pptx_path = pptx_path.resolve()
    md_path = pptx_path.with_suffix(".md")
    if md_path.exists() and not force:
        print(f"skip (exists, use --force): {md_path.name}")
        return None
    slug = slugify(pptx_path.stem)
    image_dir = pptx_path.parent / "images" / slug
    image_dir.mkdir(parents=True, exist_ok=True)
    rel = f"images/{slug}"

    deck = Presentation(str(pptx_path))
    slides = list(deck.slides)
    visible = [i for i, s in enumerate(slides, 1) if s._element.get("show") != "0"]

    snapshots = {}
    if render:
        try:
            snapshots = render_snapshots(pptx_path, image_dir, visible)
        except Exception as error:
            print(f"warning: no snapshots for {pptx_path.name}: {error}", file=sys.stderr)

    per_slide = [slide_items(s) for s in slides]
    usage = Counter()
    for items in per_slide:
        usage.update({picture_digest(i["shape"]) for i in items if i["kind"] == "picture"})
    decoration = {d for d, n in usage.items() if d and n >= 3 and n > len(slides) / 2}

    saved = {}
    slide_size = (deck.slide_width, deck.slide_height)
    out = [f"# {pptx_path.stem}", "", f"Source: `{pptx_path.name}` ({len(slides)} slides)", ""]
    todo = 0
    for number, (slide, items) in enumerate(zip(slides, per_slide), 1):
        tag = f"s{number:02d}"
        out += [f"## Slide {number}" + ("" if number in visible else " (hidden)"), ""]
        if number in snapshots:
            out += [image_block(f"{tag} slide", f"{rel}/{snapshots[number]}"), ""]
            todo += 1
        for row in rows_of(items):
            first = row["items"][0]
            if first["kind"] != "text" and out[-1] != "":
                out.append("")
            if first["kind"] == "picture":
                if picture_digest(first["shape"]) in decoration:
                    continue
                snapshot = image_dir / snapshots[number] if number in snapshots else None
                name = save_picture(first, image_dir, number, saved, snapshot, slide_size)
                if name:
                    out += [image_block(tag, f"{rel}/{name}"), ""]
                    todo += 1
            elif first["kind"] == "table":
                table = table_markdown(first["shape"].table)
                if table:
                    out += [table, ""]
            elif len(row["items"]) > 1:
                cells = sorted(row["items"], key=lambda i: i["left"])
                out += ["- " + ROW_SEPARATOR.join(c["paras"][0][1] for c in cells)]
            else:
                out += ["  " * level + f"- {text}" for level, text in first["paras"]]
            if out[-1] != "" and first["kind"] != "text":
                out.append("")
        if out[-1] != "":
            out.append("")
        if slide.has_notes_slide:
            notes = clean(slide.notes_slide.notes_text_frame.text)
            if notes:
                out += [f"Notes: {notes}", ""]

    md_path.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")
    print(f"{md_path.name}: {len(slides)} slides, {len(snapshots)} snapshots, {len(saved)} pictures, {todo} {TODO}")
    return md_path


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="+", type=Path, help=".pptx files or directories containing them")
    parser.add_argument("--no-render", action="store_true", help="skip full slide snapshots")
    parser.add_argument("--force", action="store_true", help="overwrite an existing .md (loses transcriptions)")
    args = parser.parse_args()

    decks = []
    for path in args.paths:
        if path.is_dir():
            decks += sorted(p for p in path.glob("*.pptx") if not p.name.startswith("~$"))
        else:
            decks.append(path)
    if not decks:
        sys.exit("no .pptx found")
    for deck in decks:
        convert(deck, render=not args.no_render, force=args.force)


if __name__ == "__main__":
    main()
