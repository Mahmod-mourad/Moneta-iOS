# ADR 030: The report as a PDF and a table

Date: 2026-12-24. Status: accepted.

## Context

A person wants to send a month to somebody or keep it. The PDF needs text, tables and a chart, in English, Arabic and German. The privacy
export (ADR 025) already had a small page writer.

## Decision

- **UIKit draws the text, `ImageRenderer` draws only the chart.** The page writer from the export moved to `DesignSystem`, and now serves
  both. Text stays text: `PDFPageTests` finds Arabic, English and German words with Apple's PDFKit.
  This needed another Arabic font. The system's one looks right, but the PDF then keeps letters that cannot be searched, so Arabic is drawn in
  Geeza Pro. The first version claimed searchable text without a test for an Arabic word, and a later check found that it was not. The chart goes in as shapes, so it is sharp in print. Its labels are text in the system's font, so copying them from an Arabic page does not work. The same
  names and the numbers are in the table under it.
- **The person sees the PDF before sharing it.** Files are written with complete protection to a temporary folder, and removed when the
  preview closes, when the person leaves the screen or logs out, and at every start of the app.
- **The CSV has every transaction of the period**, also transfers and other currencies, with ISO dates, a point in the amounts and English
  headings, so that a program reads it the same in every language. A spreadsheet that expects semicolons, as in Germany, has to import it. It starts with a byte order mark, because Excel shows Arabic wrongly
  without it.
- **A name that starts with `=`, `+`, `-` or `@` gets an apostrophe in front (also after invisible characters, and for the full-width and small signs), and semicolons and tabs in names become spaces.** A shop chooses its own name, and a spreadsheet would run it
  as a formula.
- **Both are made from the rows that the screen shows.** They always agree. When a transaction is missing there is neither, for the same reason
  as in ADR 029. When the bank could not be reached, the PDF says so, and the names of the files end with `-saved`.

## Rejected

- **`ImageRenderer` for the whole page.** The PDF would look like the screen for free, but breaking a long table over pages has to be
  done by hand, and Arabic text comes out as shapes that nobody can search.
- **HTML printed to a PDF.** It needs a web view and escaping of names that others chose.
- **PDFKit to make it.** PDFKit shows and edits documents. It is used for the preview.

## Consequences

- The PDF has no tags for headings and tables. VoiceOver reads its text line by line. The screen is the accessible version.
- Copying Arabic was tried with two readers. PDFKit gives most words as they are, but not one with a mark on a joined "لا", as in "محلّات". Poppler
  (`pdftotext`) also swaps two letters where they are drawn as one, as in "لم", and takes Arabic percentages apart. Adobe's and Chrome's readers were not tried, and reading aloud was not either.
- A shared copy is out of the app's hands.
