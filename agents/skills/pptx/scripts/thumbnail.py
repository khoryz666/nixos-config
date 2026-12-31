"""Build labelled JPEG grids of PowerPoint slides.

Usage:
    python thumbnail.py input.pptx [output_prefix] [--cols N]
"""

import argparse
import posixpath
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import defusedxml.minidom
from defusedxml import ElementTree
from PIL import Image, ImageDraw, ImageFont

from office.common import SLIDE_REL_TYPE, opc_target
from office.soffice import run_soffice

THUMBNAIL_WIDTH = 300
CONVERSION_DPI = 100
MAX_COLS = 6
DEFAULT_COLS = 3
JPEG_QUALITY = 95
GRID_PADDING = 20
BORDER_WIDTH = 2


def is_hidden(archive, part):
    try:
        with archive.open(part) as stream:
            for _, element in ElementTree.iterparse(stream, events=("start",)):
                return element.get("show") in ("0", "false")
    except Exception:
        return False
    return False


def slide_info(path):
    with zipfile.ZipFile(path) as archive:
        rels = defusedxml.minidom.parseString(
            archive.read("ppt/_rels/presentation.xml.rels")
        )
        ids = {}
        for rel in rels.getElementsByTagName("Relationship"):
            if rel.getAttribute("Type") != SLIDE_REL_TYPE:
                continue
            part = opc_target(
                rel.getAttribute("Target"),
                "ppt/presentation.xml",
                rel.getAttribute("TargetMode"),
            )
            if part:
                ids[rel.getAttribute("Id")] = part
        pres = defusedxml.minidom.parseString(archive.read("ppt/presentation.xml"))
        present = set(archive.namelist())
        slides = []
        for entry in pres.getElementsByTagName("p:sldId"):
            part = ids.get(entry.getAttribute("r:id"))
            if part and part in present:
                slides.append(
                    {"name": posixpath.basename(part), "hidden": is_hidden(archive, part)}
                )
        return slides


def convert_to_images(pptx_path, temp_dir):
    pdf_path = temp_dir / f"{pptx_path.stem}.pdf"
    result = run_soffice(
        ["--headless", "--convert-to", "pdf", "--outdir", str(temp_dir), str(pptx_path)],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0 or not pdf_path.exists():
        detail = (result.stderr or result.stdout or "").strip()
        raise RuntimeError(f"PDF conversion failed: {detail}" if detail else "PDF conversion failed")
    result = subprocess.run(
        ["pdftoppm", "-jpeg", "-r", str(CONVERSION_DPI), str(pdf_path), str(temp_dir / "slide")],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or "").strip()
        raise RuntimeError(f"Image conversion failed: {detail}" if detail else "Image conversion failed")
    images = list(temp_dir.glob("slide-*.jpg"))
    return sorted(
        images,
        key=lambda path: int(match.group(1))
        if (match := re.search(r"slide-(\d+)\.jpg$", path.name))
        else 0,
    )


def hidden_placeholder(size):
    image = Image.new("RGB", size, color="#F0F0F0")
    draw = ImageDraw.Draw(image)
    width = max(5, min(size) // 100)
    draw.line([(0, 0), size], fill="#CCCCCC", width=width)
    draw.line([(size[0], 0), (0, size[1])], fill="#CCCCCC", width=width)
    return image


def build_slide_list(info, images, temp_dir):
    visible = sum(1 for item in info if not item["hidden"])
    rendered_hidden = len(images) == len(info) != visible
    if not rendered_hidden and visible != len(images):
        raise ValueError(
            f"LibreOffice rendered {len(images)} page(s) for {visible} visible slide(s) "
            f"of {len(info)}; thumbnails would be mislabeled"
        )
    if images:
        with Image.open(images[0]) as image:
            size = image.size
    else:
        size = (1920, 1080)

    slides = []
    index = 0
    for item in info:
        if item["hidden"] and not rendered_hidden:
            target = temp_dir / f"hidden-{item['name']}.jpg"
            hidden_placeholder(size).save(target, "JPEG")
            slides.append((target, f"{item['name']} (hidden)"))
        else:
            label = f"{item['name']} (hidden)" if item["hidden"] else item["name"]
            slides.append((images[index], label))
            index += 1
    return slides


def create_grid(slides, cols, width):
    font_size = int(width * 0.10)
    label_padding = int(font_size * 0.4)
    with Image.open(slides[0][0]) as image:
        aspect = image.height / image.width
    height = int(width * aspect)
    rows = (len(slides) + cols - 1) // cols
    grid_width = cols * width + (cols + 1) * GRID_PADDING
    grid_height = rows * (height + font_size + label_padding * 2) + (rows + 1) * GRID_PADDING
    grid = Image.new("RGB", (grid_width, grid_height), "white")
    draw = ImageDraw.Draw(grid)
    try:
        font = ImageFont.load_default(size=font_size)
    except Exception:
        font = ImageFont.load_default()

    for index, (image_path, label) in enumerate(slides):
        row, col = divmod(index, cols)
        x = col * width + (col + 1) * GRID_PADDING
        y_base = row * (height + font_size + label_padding * 2) + (row + 1) * GRID_PADDING
        box = draw.textbbox((0, 0), label, font=font)
        text_width = box[2] - box[0]
        draw.text(
            (x + (width - text_width) // 2, y_base + label_padding),
            label,
            fill="black",
            font=font,
        )
        y_image = y_base + label_padding + font_size + label_padding
        with Image.open(image_path) as image:
            image.thumbnail((width, height), Image.Resampling.LANCZOS)
            w, h = image.size
            tx = x + (width - w) // 2
            ty = y_image + (height - h) // 2
            grid.paste(image, (tx, ty))
            if BORDER_WIDTH > 0:
                draw.rectangle(
                    [
                        (tx - BORDER_WIDTH, ty - BORDER_WIDTH),
                        (tx + w + BORDER_WIDTH - 1, ty + h + BORDER_WIDTH - 1),
                    ],
                    outline="gray",
                    width=BORDER_WIDTH,
                )
    return grid


def create_grids(slides, cols, width, output_path):
    per_grid = cols * (cols + 1)
    files = []
    for chunk, start in enumerate(range(0, len(slides), per_grid), 1):
        grid = create_grid(slides[start : start + per_grid], cols, width)
        if len(slides) <= per_grid:
            target = output_path
        else:
            target = output_path.parent / f"{output_path.stem}-{chunk}{output_path.suffix}"
        target.parent.mkdir(parents=True, exist_ok=True)
        grid.save(str(target), quality=JPEG_QUALITY)
        files.append(str(target))
    return files


def main():
    parser = argparse.ArgumentParser(description="Create thumbnail grids from PowerPoint slides.")
    parser.add_argument("input", help="Input PowerPoint file (.pptx)")
    parser.add_argument("output_prefix", nargs="?", default="thumbnails")
    parser.add_argument("--cols", type=int, default=DEFAULT_COLS)
    args = parser.parse_args()

    if args.cols < 1:
        print("Error: --cols must be at least 1", file=sys.stderr)
        sys.exit(1)
    cols = min(args.cols, MAX_COLS)
    if args.cols > MAX_COLS:
        print(f"Warning: Columns limited to {MAX_COLS}")
    input_path = Path(args.input)
    if not input_path.exists() or input_path.suffix.lower() != ".pptx":
        print(f"Error: Invalid PowerPoint file: {args.input}", file=sys.stderr)
        sys.exit(1)

    output_path = Path(f"{args.output_prefix}.jpg")
    try:
        info = slide_info(input_path)
        with tempfile.TemporaryDirectory() as temp_dir:
            temp_path = Path(temp_dir)
            images = convert_to_images(input_path, temp_path)
            if not images and not any(item["hidden"] for item in info):
                print("Error: No slides found", file=sys.stderr)
                sys.exit(1)
            slides = build_slide_list(info, images, temp_path)
            files = create_grids(slides, cols, THUMBNAIL_WIDTH, output_path)
        print(f"Created {len(files)} grid(s):")
        for path in files:
            print(f"  {path}")
    except Exception as error:
        print(f"Error: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
