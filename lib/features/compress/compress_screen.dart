// lib/features/compress/compress_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

class CompressScreen extends ConsumerStatefulWidget {
  const CompressScreen({super.key});
  @override ConsumerState<CompressScreen> createState() => _CompressState();
}
class _CompressState extends ConsumerState<CompressScreen> {
  PdfDocumentModel? _file; String? _out; bool _loading = false;
  CompressionLevel _lvl = CompressionLevel.medium;
  @override
  Widget build(BuildContext context) {
    final fs = FileService(); final pe = PdfEngine(fs);
    Future<void> pick() async { final f = await fs.pickPdf(); if (f == null) return; setState(() { _file = f; _out = null; }); }
    Future<void> compress() async {
      if (_file == null) return; setState(() => _loading = true);
      try {
        final path = await pe.compressPdf(inputPath: _file!.path, level: _lvl, outputFileName: 'compressed_${DateTime.now().millisecondsSinceEpoch}.pdf');
        setState(() => _out = path);
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally { setState(() => _loading = false); }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Compress PDF'), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_out != null) ...[
            _SizeDiff(inPath: _file!.path, outPath: _out!),
            const SizedBox(height: 12),
            OutputActionBar(outputPath: _out!, onShare: () => fs.shareFile(_out!), onOpen: () => fs.openFile(_out!), onProcessAnother: () => setState(() { _file = null; _out = null; })),
          ] else if (_file == null)
            FilePickerCard(label: 'Select PDF to compress', hint: 'Tap to choose', icon: Icons.compress, iconColor: ToolColors.organize, iconBg: ToolColors.organizeLight, onTap: pick)
          else ...[
            SelectedFileTile(name: _file!.name, size: _file!.sizeFormatted, onRemove: () => setState(() => _file = null)),
            const SizedBox(height: 20),
            const SectionHeader(title: 'COMPRESSION LEVEL'),
            QualitySelector(options: const ['Low', 'Medium', 'High'], selected: _lvl.index, onSelected: (i) => setState(() => _lvl = CompressionLevel.values[i])),
            const SizedBox(height: 6),
            Text(_hint(_lvl), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(height: 20),
            ElevatedButton.icon(onPressed: compress, icon: const Icon(Icons.compress), label: const Text('Compress PDF'), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.organize)),
          ],
        ])),
        if (_loading) const ProcessingOverlay(statusText: 'Compressing...'),
      ]),
    );
  }
  String _hint(CompressionLevel l) => switch (l) {
    CompressionLevel.low    => 'Smallest size. Some image quality loss.',
    CompressionLevel.medium => 'Good balance of size and quality.',
    CompressionLevel.high   => 'Best quality. Moderate size reduction.',
  };
}
class _SizeDiff extends StatelessWidget {
  final String inPath, outPath;
  const _SizeDiff({required this.inPath, required this.outPath});
  @override
  Widget build(BuildContext context) {
    final inB  = File(inPath).existsSync()  ? File(inPath).lengthSync()  : 0;
    final outB = File(outPath).existsSync() ? File(outPath).lengthSync() : 0;
    final saved = (inB - outB).clamp(0, inB);
    final pct = inB > 0 ? ((saved / inB) * 100).toStringAsFixed(1) : '0';
    String f(int b) => b < 1048576 ? '${(b/1024).toStringAsFixed(1)} KB' : '${(b/1048576).toStringAsFixed(1)} MB';
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.successLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.success.withOpacity(0.3))),
      child: Row(children: [
        const Icon(Icons.trending_down, color: AppTheme.success, size: 28), const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reduced by $pct%', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.success)),
          Text('${f(inB)} -> ${f(outB)}  (saved ${f(saved)})', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
      ]));
  }
}
