# ADR 030: The report as a PDF and a table

Date: 2026-12-24. Status: accepted.

## Context

A person wants to send a month to somebody or keep it. The PDF needs text, tables and a chart, in English, Arabic and German. The privacy
export (ADR 025) already had a small page writer.

## Decision

- **UIKit draws the text, `ImageRenderer` draws only the chart.** The page writer from the export moved to `DesignSystem`, and now serves
  both. Text stays text: it can be searched, copied and read aloud. The chart goes in as shapes, so it is sharp in print. Its numbers are in the
  table under it.
- **The person sees the PDF before sharing it.** Files are written with complete protection to a temporary folder, and removed when the
  preview closes, when the person leaves the screen or logs out, and at launch without a session.
- **The CSV has every transaction of the period**, also transfers and other currencies, with ISO dates, a point in the amounts and English
  headings, so that a spreadsheet can read it whatever the language. It starts with a byte order mark, because Excel shows Arabic wrongly
  without it.
- **A name that starts with `=`, `+`, `-` or `@` gets an apostrophe in front.** A shop chooses its own name, and a spreadsheet would run it
  as a formula.
- **No table when a transaction is missing**, for the same reason as in ADR 029.

## Rejected

- **`ImageRenderer` for the whole page.** The PDF would look like the screen for free, but breaking a long table over pages has to be
  done by hand, and Arabic text comes out as shapes that nobody can search.
- **HTML printed to a PDF.** It needs a web view and escaping of names that others chose.
- **PDFKit to make it.** PDFKit shows and edits documents. It is used for the preview.

## Consequences

- The PDF has no tags for headings and tables. VoiceOver reads its text line by line. The screen is the accessible version.
- A shared copy is out of the app's hands.
