"""Render PDF pages to page_N.png images, scaled to fit max_dim.

Usage: python convert_pdf_to_images.py input.pdf images/
"""

import os
import sys

from pdf2image import convert_from_path


def convert(pdf_path, output_dir, max_dim=1000):
    os.makedirs(output_dir, exist_ok=True)
    images = convert_from_path(pdf_path, dpi=200)
    for number, image in enumerate(images, 1):
        width, height = image.size
        if width > max_dim or height > max_dim:
            factor = min(max_dim / width, max_dim / height)
            image = image.resize((int(width * factor), int(height * factor)))
        target = os.path.join(output_dir, f"page_{number}.png")
        image.save(target)
        print(f"Saved page {number} as {target} (size: {image.size})")
    print(f"Converted {len(images)} pages to PNG images")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: convert_pdf_to_images.py <input pdf> <output directory>")
        sys.exit(1)
    convert(sys.argv[1], sys.argv[2])
