// lib/features/pdf_to_image/pdf_to_image_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

class PdfToImageScreen extends ConsumerStatefulWidget {
  const PdfToImageScreen({super.key});
  @override ConsumerState<PdfToImageScreen> createState() => _PdfToImageState();
}
class _PdfToImageState extends ConsumerState<PdfToImageScreen> {
  PdfDocumentModel? _file; List<String> _out = []; bool _loading = false;
  int _dpi = 150, _cur = 0, _tot = 0;
  @override
  Widget build(BuildContext context) {
    final fs = FileService(); final pe = PdfEngine(fs);
    Future<void> pick() async {
      final f = await fs.pickPdf(); if (f == null) return;
      final n = await fs.getPageCount(f.path);
      setState(() { _file = PdfDocumentModel(path: f.path, name: f.name, sizeBytes: f.sizeBytes, pageCount: n, addedAt: f.addedAt); _out = []; });
    }
    Future<void> convert() async {
      if (_file == null) return;
      setState(() { _loading = true; _cur = 0; _tot = _file!.pageCount; });
      try {
        final paths = await pe.pdfToJpg(inputPath: _file!.path, dpi: _dpi, outputBaseName: _file!.name.replaceAll('.pdf', ''), onProgress: (c, t) => setState(() { _cur = c; _tot = t; }));
        setState(() => _out = paths);
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally { setState(() => _loading = false); }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('PDF to Image'), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_file == null)
            FilePickerCard(label: 'Select PDF to convert', hint: 'Each page becomes a JPG image', icon: Icons.image_outlined, iconColor: ToolColors.create, iconBg: ToolColors.createLight, onTap: pick)
          else ...[
            SelectedFileTile(name: _file!.name, size: _file!.sizeFormatted, pageInfo: '${_file!.pageCount} pages', onRemove: () => setState(() { _file = null; _out = []; })),
            const SizedBox(height: 20),
            const SectionHeader(title: 'IMAGE QUALITY (DPI)'),
            QualitySelector(options: const ['72 dpi', '150 dpi', '300 dpi'], selected: [72,150,300].indexOf(_dpi), onSelected: (i) => setState(() => _dpi = [72,150,300][i])),
            const SizedBox(height: 6),
            const Text('Higher DPI = sharper image, larger file.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(height: 20),
            if (_out.isEmpty)
              ElevatedButton.icon(onPressed: convert, icon: const Icon(Icons.image_outlined), label: const Text('Convert to JPG'), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.create)),
            if (_out.isNotEmpty) ...[
              SectionHeader(title: '${_out.length} IMAGES CREATED'),
              GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 0.75),
                itemCount: _out.length,
                itemBuilder: (_, i) => _Thumb(path: _out[i], pageNum: i+1, onShare: () => fs.shareFile(_out[i]))),
            ],
          ],
        ])),
        if (_loading) ProcessingOverlay(statusText: 'Rendering page $_cur of $_tot...', progress: _tot > 0 ? _cur/_tot : null),
      ]),
    );
  }
}
class _Thumb extends StatelessWidget {
  final String path; final int pageNum; final VoidCallback onShare;
  const _Thumb({required this.path, required this.pageNum, required this.onShare});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: AppTheme.border)),
    child: ClipRRect(borderRadius: BorderRadius.circular(10),
      child: Stack(fit: StackFit.expand, children: [
        Image.file(File(path), fit: BoxFit.cover),
        Positioned(bottom: 0, left: 0, right: 0,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), color: Colors.black54,
            child: Row(children: [
              Text('Page $pageNum', style: const TextStyle(color: Colors.white, fontSize: 11)),
              const Spacer(),
              GestureDetector(onTap: onShare, child: const Icon(Icons.share_outlined, color: Colors.white, size: 14)),
            ]))),
      ])),
  );
}
