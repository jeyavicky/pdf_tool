// lib/core/services/file_service.dart
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';
// aliased to avoid name clash with pdfx
import 'package:syncfusion_flutter_pdf/pdf.dart' as spdf;
import '../models/models.dart';

class FileService {
  Future<PdfDocumentModel?> pickPdf() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: false);
    if (r == null || r.files.isEmpty) return null;
    return _toModel(r.files.first.path!);
  }
  Future<List<PdfDocumentModel>> pickMultiplePdfs() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], allowMultiple: true, withData: false);
    if (r == null) return [];
    return r.files.where((f) => f.path != null).map((f) => _toModel(f.path!)).toList();
  }
  Future<List<String>> pickImages() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true, withData: false);
    if (r == null) return [];
    return r.files.where((f) => f.path != null).map((f) => f.path!).toList();
  }
  Future<String?> pickDocument(List<String> extensions) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: extensions, withData: false);
    return r?.files.firstOrNull?.path;
  }
  Future<String> saveOutput(List<int> bytes, String fileName) async {
    final dir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${dir.path}/PDF_Tool_Output');
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
    final path = '${outDir.path}/$fileName';
    await File(path).writeAsBytes(bytes);
    return path;
  }
  Future<void> shareFile(String path) async => Share.shareXFiles([XFile(path)]);
  Future<void> openFile(String path) async => OpenFilex.open(path);
  Future<int> getPageCount(String path) async {
    final bytes = await File(path).readAsBytes();
    final doc = spdf.PdfDocument(inputBytes: bytes);
    final count = doc.pages.count;
    doc.dispose();
    return count;
  }
  PdfDocumentModel _toModel(String path) {
    final f = File(path);
    return PdfDocumentModel(path: path, name: path.split('/').last,
      sizeBytes: f.existsSync() ? f.lengthSync() : 0, pageCount: 0, addedAt: DateTime.now());
  }
}
