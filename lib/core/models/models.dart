// lib/core/models/models.dart
// FIX: dart:ui MUST be imported before any class declarations
import 'dart:ui';

class PdfDocumentModel {
  final String path;
  final String name;
  final int sizeBytes;
  final int pageCount;
  final DateTime addedAt;
  PdfDocumentModel({required this.path, required this.name,
    required this.sizeBytes, required this.pageCount, required this.addedAt});
  String get sizeFormatted {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1048576) return '${(sizeBytes/1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes/1048576).toStringAsFixed(1)} MB';
  }
}

enum AnnotationType { text, rectangle, circle, freehand }

class AnnotationModel {
  final String id;
  final AnnotationType type;
  final Offset position;
  final Size size;
  final Color color;
  final double strokeWidth;
  final String? text;
  final List<Offset>? points;
  final double fontSize;
  final int pageIndex;
  AnnotationModel({required this.id, required this.type, required this.position,
    this.size = const Size(120,60), required this.color, this.strokeWidth = 2.0,
    this.text, this.points, this.fontSize = 14.0, required this.pageIndex});
}
