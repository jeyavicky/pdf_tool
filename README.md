# PDF Tool — Flutter App

A full-featured PDF manipulation app for Android, built with Flutter,
Syncfusion PDF, pdfx, and the iLovePDF API.

---

## Features

| Feature | Mode | Library |
|---|---|---|
| Merge PDF | Offline | syncfusion_flutter_pdf |
| Split PDF | Offline | syncfusion_flutter_pdf |
| Compress PDF | Offline | syncfusion_flutter_pdf |
| Edit PDF (annotate) | Offline | syncfusion_flutter_pdf + pdfx |
| PDF → JPG | Offline | pdfx |
| JPG → PDF | Offline | syncfusion_flutter_pdf |
| PDF ↔ Word | Cloud | iLovePDF API |
| PDF ↔ PowerPoint | Cloud | iLovePDF API |
| PDF ↔ Excel | Cloud | iLovePDF API |

---

## Setup (do this first)

### 1 — Syncfusion free community license

1. Go to **https://syncfusion.com/products/communitylicense**
2. Sign up (free, no credit card)
3. Copy your license key
4. Open `lib/main.dart` and replace the placeholder:
   ```dart
   const String _syncfusionKey = '853325'; // <- put your real key here
   ```
   Without a valid key, Syncfusion PDF output will carry a trial watermark.

### 2 — iLovePDF free API key (needed only for the cloud conversion screens)

1. Go to **https://developer.ilovepdf.com**
2. Register (free tier: 250 conversions/month)
3. Create a project → copy your **Public Key**
4. Open `lib/core/services/convert_service.dart` and replace:
   ```dart
   const String _publicKey = 'YOUR_ILOVEPDF_PUBLIC_KEY';
   ```

### 3 — Point Android Studio at your Flutter/Android SDKs

`android/local.properties` is machine-specific and is normally not
checked into version control. Either:
- delete it and let Android Studio regenerate it when you open the
  project, or
- edit `flutter.sdk` and `sdk.dir` in it to match your own machine's
  paths.

### 4 — Install dependencies & run

```bash
flutter pub get
flutter run
```

---

## What was fixed in this version

The original zip did not build. The issues found and corrected:

1. **`lib/main.dart`** — `SyncfusionLicense` was imported from
   `syncfusion_flutter_pdf/pdf.dart`, but that class lives in
   `syncfusion_flutter_core`, not the PDF package. This is a hard compile
   error ("Undefined name 'SyncfusionLicense'"). Fixed the import and
   added `syncfusion_flutter_core` as an explicit dependency in
   `pubspec.yaml` (it was previously only an undeclared transitive dep).

2. **`lib/core/services/pdf_engine.dart`**
   - `mergePdfs` / `splitPdf` used `spdf.PdfDocumentImporter` and
     `PdfDocument.importPages(...)`. **Neither exists** in
     `syncfusion_flutter_pdf` — that API is only in Syncfusion's
     .NET/WinForms PDF library. The Flutter package can only copy page
     content across documents via `page.createTemplate()` +
     `graphics.drawPdfTemplate(...)`, using `PdfSection`s to preserve
     each page's original size. Both methods were rewritten using this
     (Syncfusion's own documented) approach.
   - `drawEllipse(pen: pen, bounds: bounds)` doesn't compile — unlike
     `drawRectangle`, `drawEllipse` takes its bounds as a **positional**
     argument: `drawEllipse(bounds, pen: pen)`.
   - The file's own header comment said `dart:ui` had been "removed as
     unused", but `Rect`, `Offset`, and `Color` are used throughout the
     file — without the import, nothing in it compiles. Restored.
   - `pageImage.bytes.clear()` in `pdfToJpg` throws `UnsupportedError` at
     runtime — `Uint8List` is fixed-length and doesn't support `.clear()`.
     Removed (the bytes are simply released via GC).
   - `compressPdf`'s "Low" and "High" quality levels both mapped to
     `PdfCompressionLevel.best`, making them behave identically. "High"
     (best quality / least compression) now maps to `.none`.
   - `imagesToPdf` accepted `orientation` / `pageSize` parameters but
     never applied them to the generated document (every PDF silently
     used the library default). Now applied via `doc.pageSettings`.

3. **Escaped `$` in string interpolation** — `merge_screen.dart`,
   `compress_screen.dart`, `pdf_to_image_screen.dart`,
   `image_to_pdf_screen.dart`, and `convert_screen.dart` all had
   interpolations written as `'\${expr}'` inside single-quoted strings.
   In Dart, `\$` is an *escaped* dollar sign, so these printed the
   literal text `${expr}` instead of interpolating the value (e.g. file
   names like `merged_${DateTime.now()...}.pdf`, or error messages like
   `Merge failed: $e` shown verbatim instead of the real message). Fixed
   all instances to real interpolation.

4. **`image_to_pdf_screen.dart`** called
   `pe.imagesToPdf(imagePaths: ..., marginPts: ..., outputFileName: ...)`
   without the `orientation` / `pageSize` arguments, which were
   `required` on `PdfEngine.imagesToPdf` — a compile error. Since the
   engine now genuinely uses these values, added a page-size and
   orientation selector to the Image → PDF screen and wired it through.

5. **`android/app/src/main/res`** had no `mipmap-*/ic_launcher.png`
   files at all, even though `AndroidManifest.xml` references
   `android:icon="@mipmap/ic_launcher"`. This fails the build at the
   resource-linking (`aapt`) step. Generated a simple launcher icon at
   all five standard densities (mdpi through xxxhdpi).

6. **`android/local.properties`** had a corrupted line —
   `flutter.versionName=1.0.0flutter pub deps` (a stray shell command had
   been appended to the version string), which produces an invalid
   Android `versionName` and breaks the Gradle build. Fixed, and the
   machine-specific SDK paths were replaced with clearly-marked
   placeholders (see Setup step 3 above).

7. Removed stray build artifacts that had been zipped up by mistake
   (`build/`, `.dart_tool/`, `.idea/`, `.flutter-plugins-dependencies`,
   `android/.gradle/`) and a literal directory named
   `lib/{core/{services,models,utils},features/...}` — the leftover
   result of running a brace-expansion `mkdir` command in a shell that
   didn't expand it. None of this is needed; Flutter/Gradle regenerate
   their caches on first build.

---

## Project structure

```
lib/
├── main.dart                          # App entry point, license registration
├── core/
│   ├── models/models.dart             # PdfDocumentModel, AnnotationModel
│   └── services/
│       ├── file_service.dart          # Pick, save, share, open files
│       ├── pdf_engine.dart            # Merge, split, compress, JPG↔PDF, annotations
│       └── convert_service.dart       # iLovePDF API — Word/Excel/PPT conversions
├── features/
│   ├── home/home_screen.dart          # Home screen — all tools
│   ├── merge/merge_screen.dart        # Merge with drag-to-reorder
│   ├── split/split_screen.dart        # Split: single page, range, or all pages
│   ├── compress/compress_screen.dart  # Compress PDF
│   ├── edit/edit_screen.dart          # PDF annotation editor
│   ├── pdf_to_image/pdf_to_image_screen.dart
│   ├── image_to_pdf/image_to_pdf_screen.dart
│   └── convert/convert_screen.dart    # Cloud conversions (Word/PPT/Excel ↔ PDF)
└── shared/
    ├── theme/app_theme.dart           # Colors, ThemeData
    └── widgets/shared_widgets.dart    # Reusable widgets
```

---

## Common issues

**"License key not registered" watermark on PDFs**
→ Set your real key in `lib/main.dart` (`_syncfusionKey`).

**Cloud conversion returns HTTP 401**
→ Check your iLovePDF public key in `lib/core/services/convert_service.dart`.

**Gradle can't find the Flutter SDK**
→ Fix (or delete and regenerate) `android/local.properties`.

**File picker returns null on Android 13+**
→ `READ_MEDIA_IMAGES` permission is already declared in `AndroidManifest.xml`.

**Large PDFs are slow**
→ All heavy operations run inside `compute()` isolates. This is expected
for very large files; the merge/split template-copy approach in
particular is heavier than a true page-import would be, since Syncfusion's
Flutter PDF package doesn't expose one (see fix #2 above).
