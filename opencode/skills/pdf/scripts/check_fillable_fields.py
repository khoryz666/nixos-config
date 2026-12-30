"""Report whether a PDF has fillable form fields.

Usage: python check_fillable_fields.py input.pdf
"""

import sys

from pypdf import PdfReader


if len(sys.argv) != 2:
    sys.exit("Usage: python check_fillable_fields.py input.pdf")

if PdfReader(sys.argv[1]).get_fields():
    print("This PDF has fillable form fields")
else:
    print("This PDF does not have fillable form fields; you will need to visually determine where to enter data")
