class PDFValidationError(Exception):
    pass


_PDF_MIME_TYPES = {"application/pdf", "application/x-pdf"}


def validate_pdf_upload(data: bytes, content_type: str | None) -> None:
    if not data.startswith(b"%PDF"):
        raise PDFValidationError("File does not start with the '%PDF' signature.")
    if content_type and content_type.lower() not in _PDF_MIME_TYPES:
        raise PDFValidationError(f"Invalid MIME type: {content_type}. Expected application/pdf.")
