// lib/core/services/pdf_engine.dart
//
// FIXES APPLIED:
// 1. Removed wrong 'hide' import  - use aliases instead (spdf / px)
// 2. Removed unused imports (dart:isolate, dart:ui, image package)
// 3. pdfx PdfDocument.openFile now uses px alias - no name clash
// 4. FIXED g.drawEllipse - was passing Rect as brush param (crash)
// 5. Removed unused pdfPageSize constant
// 6. Removed empty for-loop in compress
// 7. FIXED merge/split: syncfusion_flutter_pdf has NO PdfDocumentImporter
//    and NO PdfDocument.importPages() API (that only exists in the
//    .NET/WinForms version of Syncfusion PDF). The Flutter package can
//    only copy page *content* across documents via PdfTemplate +
//    drawPdfTemplate, using PdfSections to preserve each page's original
//    size. Rewritten accordingly (see Syncfusion's own "Combine multiple
//    PDF documents" KB sample).
// 8. FIXED compress: 'high' (best quality) was mapped to the same
//    PdfCompressionLevel.best as 'low' (smallest size) - they were
//    indistinguishable. 'high' now maps to .none (preserve quality).
// 9. FIXED imagesToPdf: orientation/pageSize parameters were accepted
//    but never actually applied to the generated document.
// 10. RESTORED 'dart:ui' import. It was previously (wrongly) removed as
//     "unused" but Rect/Offset/Color are used throughout this file
//     (annotation drawing, image placement, page templates) - without it
//     the file does not compile ("Undefined name 'Rect'" etc).
//
// ALIASES:
//   spdf = syncfusion_flutter_pdf  - create/edit/save PDFs
//   px   = pdfx                    - render PDF pages to images

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/foundation.dart' show compute;
import 'package:syncfusion_flutter_pdf/pdf.dart' as spdf;
import 'package:pdfx/pdfx.dart' as px;
import '../models/models.dart';
import 'file_service.dart';

enum CompressionLevel { low, medium, high }
enum PageOrientation  { portrait, landscape }
enum PageSize         { a4, letter, legal }

class PdfEngine {
  final FileService _fileService;
  PdfEngine(this._fileService);

  // MERGE
  Future<String> mergePdfs({
    required List<String> inputPaths,
    required String outputFileName,
    void Function(double progress)? onProgress,
  }) async {
    final bytes = await compute(_mergePdfsIsolate, inputPaths);
    return _fileService.saveOutput(bytes, outputFileName);
  }

  static Future<List<int>> _mergePdfsIsolate(List<String> paths) async {
    final mergedDoc = spdf.PdfDocument();
    spdf.PdfSection? section;

    for (final path in paths) {
      final bytes     = await File(path).readAsBytes();
      final sourceDoc = spdf.PdfDocument(inputBytes: bytes);

      for (int i = 0; i < sourceDoc.pages.count; i++) {
        // Copy each page's rendered content as a template into the
        // merged document. This is the only way to combine pages across
        // documents in syncfusion_flutter_pdf (no importPages API exists
        // in the Flutter package, unlike the .NET version).
        final template = sourceDoc.pages[i].createTemplate();

        // Start a new section whenever the page size changes, so mixed
        // page sizes across the merged files are preserved correctly.
        if (section == null || section.pageSettings.size != template.size) {
          section = mergedDoc.sections!.add();
          section.pageSettings.size = template.size;
          section.pageSettings.margins.all = 0;
        }
        section.pages.add().graphics.drawPdfTemplate(template, Offset.zero);
      }

      sourceDoc.dispose();
    }

    final result = await mergedDoc.save();
    mergedDoc.dispose();
    return result;
  }

  // SPLIT
  Future<List<String>> splitPdf({
    required String inputPath,
    required List<({int from, int to, String name})> ranges,
  }) async {
    final srcBytes = await File(inputPath).readAsBytes();
    final results  = <String>[];
    for (final range in ranges) {
      final outBytes = await compute(_splitRangeIsolate, {
        'bytes': srcBytes,
        'from' : range.from,
        'to'   : range.to,
      });
      results.add(await _fileService.saveOutput(outBytes, range.name));
    }
    return results;
  }

  static Future<List<int>> _splitRangeIsolate(Map<String, dynamic> args) async {
    final bytes = args['bytes'] as Uint8List;
    final from  = args['from']  as int;
    final to    = args['to']    as int;

    final sourceDoc = spdf.PdfDocument(inputBytes: bytes);
    final newDoc     = spdf.PdfDocument();
    spdf.PdfSection? section;

    final safeFrom = from.clamp(0, sourceDoc.pages.count - 1);
    final safeTo   = to.clamp(safeFrom, sourceDoc.pages.count - 1);

    // Same template-copy approach as merge (see note above) -
    // syncfusion_flutter_pdf has no direct page-range import API.
    for (int i = safeFrom; i <= safeTo; i++) {
      final template = sourceDoc.pages[i].createTemplate();
      if (section == null || section.pageSettings.size != template.size) {
        section = newDoc.sections!.add();
        section.pageSettings.size = template.size;
        section.pageSettings.margins.all = 0;
      }
      section.pages.add().graphics.drawPdfTemplate(template, Offset.zero);
    }

    final result = await newDoc.save();
    sourceDoc.dispose();
    newDoc.dispose();
    return result;
  }

  // COMPRESS
  Future<String> compressPdf({
    required String inputPath,
    required CompressionLevel level,
    required String outputFileName,
  }) async {
    final bytes      = await File(inputPath).readAsBytes();
    final compressed = await compute(_compressIsolate, {
      'bytes': bytes,
      'level': level.index,
    });
    return _fileService.saveOutput(compressed, outputFileName);
  }

  static Future<List<int>> _compressIsolate(Map<String, dynamic> args) async {
    final bytes = args['bytes'] as Uint8List;
    final level = CompressionLevel.values[args['level'] as int];
    final doc   = spdf.PdfDocument(inputBytes: bytes);

    // 'Low' in the UI means "smallest size" (most aggressive compression),
    // 'High' means "best quality" (least compression). The original code
    // mapped both low and high to .best, making them indistinguishable.
    doc.compressionLevel = switch (level) {
      CompressionLevel.low    => spdf.PdfCompressionLevel.best,
      CompressionLevel.medium => spdf.PdfCompressionLevel.normal,
      CompressionLevel.high   => spdf.PdfCompressionLevel.none,
    };

    final result = await doc.save();
    doc.dispose();
    return result;
  }

  // PDF to JPG  (px alias = pdfx renderer)
  Future<List<String>> pdfToJpg({
    required String inputPath,
    required int dpi,
    required String outputBaseName,
    void Function(int current, int total)? onProgress,
  }) async {
    final document  = await px.PdfDocument.openFile(inputPath);
    final pageCount = document.pagesCount;
    final paths     = <String>[];

    for (int i = 1; i <= pageCount; i++) {
      onProgress?.call(i, pageCount);
      final px.PdfPage       page      = await document.getPage(i);
      final double           scale     = dpi / 72.0;
      final px.PdfPageImage? pageImage = await page.render(
        width           : page.width  * scale,
        height          : page.height * scale,
        format          : px.PdfPageImageFormat.jpeg,
        backgroundColor : '#FFFFFF',
      );
      await page.close();

      if (pageImage != null) {
        final path = await _fileService.saveOutput(
          pageImage.bytes.toList(),
          '${outputBaseName}_page_$i.jpg',
        );
        paths.add(path);
        // FIX: pageImage.bytes is a Uint8List (fixed-length), which does
        // NOT support .clear() - that throws UnsupportedError at runtime.
        // Nothing to do here; the bytes are simply released once
        // pageImage goes out of scope.
      }
    }

    await document.close();
    return paths;
  }

  // IMAGES to PDF  (spdf alias = syncfusion)
  Future<String> imagesToPdf({
    required List<String> imagePaths,
    PageOrientation orientation = PageOrientation.portrait,
    PageSize pageSize = PageSize.a4,
    required double marginPts,
    required String outputFileName,
  }) async {
    final imageBytes = await Future.wait(
      imagePaths.map((p) => File(p).readAsBytes()),
    );
    final outBytes = await compute(_imagesToPdfIsolate, {
      'imageBytesList' : imageBytes,
      'margin'         : marginPts,
      // FIX: these were accepted as parameters but never actually passed
      // to the isolate / applied to the generated document.
      'orientation'    : orientation.index,
      'pageSize'       : pageSize.index,
    });
    return _fileService.saveOutput(outBytes, outputFileName);
  }

  static Future<List<int>> _imagesToPdfIsolate(Map<String, dynamic> args) async {
    final imageBytesList = args['imageBytesList'] as List<Uint8List>;
    final marginPts      = args['margin']         as double;
    final orientation    = PageOrientation.values[args['orientation'] as int];
    final pageSize       = PageSize.values[args['pageSize'] as int];
    final doc            = spdf.PdfDocument();

    // FIX: previously these settings were computed but never applied -
    // every generated PDF silently used the library's default page size.
    doc.pageSettings.size = switch (pageSize) {
      PageSize.a4     => spdf.PdfPageSize.a4,
      PageSize.letter => spdf.PdfPageSize.letter,
      PageSize.legal  => spdf.PdfPageSize.legal,
    };
    doc.pageSettings.orientation = orientation == PageOrientation.landscape
        ? spdf.PdfPageOrientation.landscape
        : spdf.PdfPageOrientation.portrait;

    for (final bytes in imageBytesList) {
      final page = doc.pages.add();
      page.graphics.drawImage(
        spdf.PdfBitmap(bytes),
        Rect.fromLTWH(marginPts, marginPts,
          page.size.width  - marginPts * 2,
          page.size.height - marginPts * 2),
      );
    }

    final result = await doc.save();
    doc.dispose();
    return result;
  }

  // SAVE ANNOTATIONS onto PDF
  // FIX: drawEllipse second param is 'bounds' not 'brush'
  Future<String> savePdfWithAnnotations({
    required String inputPath,
    required List<AnnotationModel> annotations,
    required String outputFileName,
  }) async {
    final bytes = await File(inputPath).readAsBytes();
    final doc   = spdf.PdfDocument(inputBytes: bytes);

    for (final annotation in annotations) {
      if (annotation.pageIndex >= doc.pages.count) continue;
      _drawAnnotation(doc.pages[annotation.pageIndex], annotation);
    }

    final result = await doc.save();
    doc.dispose();
    return _fileService.saveOutput(result, outputFileName);
  }

  void _drawAnnotation(spdf.PdfPage page, AnnotationModel annotation) {
    final g = page.graphics;

    final color = spdf.PdfColor(
      annotation.color.red,
      annotation.color.green,
      annotation.color.blue,
    );
    final pen    = spdf.PdfPen(color, width: annotation.strokeWidth);
    final bounds = Rect.fromLTWH(
      annotation.position.dx,
      annotation.position.dy,
      annotation.size.width,
      annotation.size.height,
    );

    switch (annotation.type) {
      case AnnotationType.text:
        g.drawString(
          annotation.text ?? '',
          spdf.PdfStandardFont(spdf.PdfFontFamily.helvetica, annotation.fontSize),
          brush  : spdf.PdfSolidBrush(color),
          bounds : bounds,
        );

      case AnnotationType.rectangle:
        g.drawRectangle(pen: pen, bounds: bounds);

      // FIXED (again): drawEllipse takes its bounds as a POSITIONAL
      // argument, unlike drawRectangle where bounds: is named. Calling it
      // with bounds: as a named arg does not compile.
      case AnnotationType.circle:
        g.drawEllipse(bounds, pen: pen);

      case AnnotationType.freehand:
        final points = annotation.points ?? [];
        if (points.length < 2) return;
        for (int i = 0; i < points.length - 1; i++) {
          g.drawLine(pen, points[i], points[i + 1]);
        }
    }
  }
}
