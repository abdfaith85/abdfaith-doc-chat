"""Document ingest: PDF / Word / scanned images, with Arabic OCR notes.

Reads a file (or a whole folder) and returns a list of Page objects,
each with normalised Arabic text and its source location.

Design notes (see ARCHITECTURE.md):
- Text PDFs are read directly with pypdf, page by page.
- Scanned PDFs / images go through Tesseract with the Arabic (``ara``)
  language pack. Low-confidence pages are flagged for manual review
  instead of silently entering the index.
- Arabic normalisation is applied for *indexing*; the original text is
  always kept for display and citation.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path

# --- Arabic text normalisation -------------------------------------------

_ALEF_VARIANTS = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا"})
_YA_VARIANTS = str.maketrans({"ى": "ي", "ئ": "ي"})
_DIACRITICS = re.compile(r"[\u064b-\u0652\u0670\u0640]")
_TATWEEL = "ـ"


def normalise_arabic(text: str, *, strip_diacritics: bool = True) -> str:
    """Normalise Arabic text for indexing/search.

    Unifies alef forms, alef-maqsura -> ya, removes tatweel and (optionally)
    diacritics, and collapses whitespace. The display copy is untouched.
    """
    text = unicodedata.normalize("NFKC", text)
    text = text.translate(_ALEF_VARIANTS).translate(_YA_VARIANTS)
    text = text.replace(_TATWEEL, "")
    if strip_diacritics:
        text = _DIACRITICS.sub("", text)
    # Common OCR repair: a split definite article "ا ل" inside a word.
    text = re.sub(r"\bا\s+ل(?=[\u0621-\u064a])", "ال", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text


def clean_extracted_text(text: str) -> str:
    """Remove repeated headers/footers and blank-line noise, keep content."""
    lines = [line.strip() for line in text.splitlines()]
    seen: dict[str, int] = {}
    kept: list[str] = []
    for line in lines:
        if not line:
            continue
        seen[line] = seen.get(line, 0) + 1
        # Drop a line repeated on many pages (likely a header/footer).
        if seen[line] > 5 and len(line) < 80:
            continue
        kept.append(line)
    return "\n".join(kept)


# --- Data model ------------------------------------------------------------


@dataclass
class Page:
    """One page (or paragraph block) of extracted text."""

    source: str            # file name, e.g. "contract.pdf"
    path: Path
    page_number: int       # 1-based; 0 for whole-document formats
    text: str              # original text, for display/citation
    ocr: bool = False      # True when the text came from OCR
    ocr_confidence: float | None = None
    needs_review: bool = False

    @property
    def searchable_text(self) -> str:
        return normalise_arabic(self.text)


@dataclass
class IngestResult:
    pages: list[Page] = field(default_factory=list)
    skipped: list[str] = field(default_factory=list)

    @property
    def total_chars(self) -> int:
        return sum(len(p.text) for p in self.pages)


# --- Readers ---------------------------------------------------------------

SUPPORTED_SUFFIXES = {".pdf", ".docx", ".png", ".jpg", ".jpeg", ".tif", ".tiff"}


def read_pdf(path: Path, *, ocr_enabled: bool = True, min_ocr_confidence: float = 60.0) -> list[Page]:
    """Read a PDF. Text pages directly; near-empty pages via OCR if enabled."""
    from pypdf import PdfReader

    reader = PdfReader(str(path))
    pages: list[Page] = []
    for i, pdf_page in enumerate(reader.pages, start=1):
        text = clean_extracted_text(pdf_page.extract_text() or "")
        if len(text.strip()) >= 40:
            pages.append(Page(source=path.name, path=path, page_number=i, text=text))
        elif ocr_enabled:
            pages.append(_ocr_pdf_page(path, i))
        else:
            pages.append(Page(source=path.name, path=path, page_number=i,
                              text=text, needs_review=True))
    return pages


def _ocr_pdf_page(path: Path, page_number: int) -> Page:
    """OCR one scanned PDF page. Requires Tesseract + the `ara` pack.

    Rendering the page to an image needs ``pdf2image``/poppler; if it is
    unavailable we return an empty flagged page rather than failing the run.
    """
    try:
        from pdf2image import convert_from_path  # type: ignore
        import pytesseract  # type: ignore
        from PIL import Image  # noqa: F401

        images = convert_from_path(str(path), dpi=300,
                                   first_page=page_number, last_page=page_number)
        image = images[0]
        data = pytesseract.image_to_data(image, lang="ara", output_type=pytesseract.Output.DICT)
        words = [w for w, c in zip(data["text"], data["conf"])
                 if w.strip() and int(c) >= 0]
        confs = [int(c) for c in data["conf"] if int(c) >= 0]
        confidence = sum(confs) / len(confs) if confs else 0.0
        text = clean_extracted_text(" ".join(words))
        return Page(source=path.name, path=path, page_number=page_number,
                    text=text, ocr=True, ocr_confidence=confidence,
                    needs_review=confidence < 60.0)
    except Exception as exc:  # missing poppler/tesseract: flag, don't crash
        return Page(source=path.name, path=path, page_number=page_number,
                    text="", ocr=True, ocr_confidence=0.0, needs_review=True)


def read_docx(path: Path) -> list[Page]:
    """Read a Word document, paragraph by paragraph, in order."""
    from docx import Document

    doc = Document(str(path))
    paragraphs = [p.text.strip() for p in doc.paragraphs if p.text.strip()]
    text = "\n".join(paragraphs)
    return [Page(source=path.name, path=path, page_number=0,
                 text=clean_extracted_text(text))]


def read_image(path: Path) -> list[Page]:
    """OCR a single image file (PNG/JPG/TIFF) in Arabic."""
    import pytesseract  # type: ignore
    from PIL import Image

    image = Image.open(path)
    data = pytesseract.image_to_data(image, lang="ara", output_type=pytesseract.Output.DICT)
    words = [w for w in data["text"] if w.strip()]
    confs = [int(c) for c in data["conf"] if int(c) >= 0]
    confidence = sum(confs) / len(confs) if confs else 0.0
    text = clean_extracted_text(" ".join(words))
    return [Page(source=path.name, path=path, page_number=0, text=text,
                 ocr=True, ocr_confidence=confidence,
                 needs_review=confidence < 60.0)]


def ingest_file(path: Path, *, ocr_enabled: bool = True) -> list[Page]:
    """Dispatch on file suffix. Raises ValueError for unsupported files."""
    suffix = path.suffix.lower()
    if suffix == ".pdf":
        return read_pdf(path, ocr_enabled=ocr_enabled)
    if suffix == ".docx":
        return read_docx(path)
    if suffix in {".png", ".jpg", ".jpeg", ".tif", ".tiff"}:
        return read_image(path)
    raise ValueError(f"Unsupported file type: {suffix} ({path.name})")


def ingest_folder(folder: Path | str, *, ocr_enabled: bool = True) -> IngestResult:
    """Ingest every supported file in a folder (non-recursive)."""
    folder = Path(folder)
    result = IngestResult()
    for path in sorted(folder.iterdir()):
        if not path.is_file() or path.suffix.lower() not in SUPPORTED_SUFFIXES:
            continue
        try:
            result.pages.extend(ingest_file(path, ocr_enabled=ocr_enabled))
        except Exception as exc:
            result.skipped.append(f"{path.name}: {exc}")
    return result
