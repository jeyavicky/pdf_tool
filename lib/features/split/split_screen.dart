// lib/features/split/split_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

enum SplitMode { single, range, all }

class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({super.key});
  @override ConsumerState<SplitScreen> createState() => _SplitState();
}
class _SplitState extends ConsumerState<SplitScreen> {
  PdfDocumentModel? _file; List<String> _out = []; bool _loading = false;
  SplitMode _mode = SplitMode.single;
  final _pageC = TextEditingController(text: '1');
  final _fromC = TextEditingController(text: '1');
  final _toC   = TextEditingController(text: '1');
  @override void dispose() { _pageC.dispose(); _fromC.dispose(); _toC.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final fs = FileService(); final pe = PdfEngine(fs);
    Future<void> pick() async {
      final f = await fs.pickPdf(); if (f == null) return;
      final n = await fs.getPageCount(f.path);
      setState(() { _file = PdfDocumentModel(path: f.path, name: f.name, sizeBytes: f.sizeBytes, pageCount: n, addedAt: f.addedAt); _out = []; _toC.text = n.toString(); });
    }
    Future<void> split() async {
      if (_file == null) return; setState(() => _loading = true);
      try {
        final base = _file!.name.replaceAll('.pdf', '');
        final List<({int from, int to, String name})> ranges;
        if (_mode == SplitMode.single) {
          final p = (int.tryParse(_pageC.text) ?? 1).clamp(1, _file!.pageCount);
          ranges = [(from: p-1, to: p-1, name: '${base}_page$p.pdf')];
        } else if (_mode == SplitMode.range) {
          final f2 = (int.tryParse(_fromC.text) ?? 1).clamp(1, _file!.pageCount);
          final t2 = (int.tryParse(_toC.text) ?? _file!.pageCount).clamp(f2, _file!.pageCount);
          ranges = [(from: f2-1, to: t2-1, name: '${base}_pages${f2}_to_$t2.pdf')];
        } else {
          ranges = List.generate(_file!.pageCount, (i) => (from: i, to: i, name: '${base}_page${i+1}.pdf'));
        }
        final paths = await pe.splitPdf(inputPath: _file!.path, ranges: ranges);
        setState(() => _out = paths);
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Split failed: $e')));
      } finally { setState(() => _loading = false); }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Split PDF'), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_file == null)
            FilePickerCard(label: 'Select PDF to split', hint: 'Tap to choose a PDF', icon: Icons.call_split, iconColor: ToolColors.organize, iconBg: ToolColors.organizeLight, onTap: pick)
          else ...[
            SelectedFileTile(name: _file!.name, size: _file!.sizeFormatted, pageInfo: '${_file!.pageCount} pages', onRemove: () => setState(() { _file = null; _out = []; })),
            const SizedBox(height: 20),
            const SectionHeader(title: 'SPLIT MODE'),
            _opt(SplitMode.single, 'Single page', 'One page into a new PDF'),
            _opt(SplitMode.range, 'Page range', 'A range of pages into a new PDF'),
            _opt(SplitMode.all, 'All pages', 'Every page into its own PDF'),
            const SizedBox(height: 14),
            if (_mode == SplitMode.single) ...[
              const SectionHeader(title: 'PAGE NUMBER'),
              TextField(controller: _pageC, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: InputDecoration(hintText: '1', helperText: '1 - ${_file!.pageCount}')),
            ] else if (_mode == SplitMode.range) ...[
              const SectionHeader(title: 'PAGE RANGE'),
              Row(children: [
                Expanded(child: TextField(controller: _fromC, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: 'From'))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('to', style: TextStyle(color: AppTheme.textSecondary))),
                Expanded(child: TextField(controller: _toC, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: 'To'))),
              ]),
            ] else
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppTheme.warningLight, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [const Icon(Icons.warning_amber, color: AppTheme.warning, size: 16), const SizedBox(width: 8), Expanded(child: Text('Creates ${_file!.pageCount} separate PDF files.', style: const TextStyle(fontSize: 12, color: AppTheme.warning)))])),
            const SizedBox(height: 20),
            ElevatedButton.icon(onPressed: split, icon: const Icon(Icons.call_split), label: const Text('Split PDF'), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.organize)),
            if (_out.isNotEmpty) ...[
              const SizedBox(height: 24),
              SectionHeader(title: '${_out.length} FILES CREATED'),
              ..._out.map((p) => Padding(padding: const EdgeInsets.only(bottom: 8),
                child: SelectedFileTile(name: p.split('/').last,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.share_outlined, size: 18), onPressed: () => fs.shareFile(p), color: AppTheme.primary),
                    IconButton(icon: const Icon(Icons.open_in_new, size: 18), onPressed: () => fs.openFile(p), color: AppTheme.primary),
                  ])))),
            ],
          ],
        ])),
        if (_loading) const ProcessingOverlay(statusText: 'Splitting PDF...'),
      ]),
    );
  }
  Widget _opt(SplitMode m, String title, String sub) {
    final sel = _mode == m;
    return GestureDetector(onTap: () => setState(() => _mode = m),
      child: AnimatedContainer(duration: const Duration(milliseconds: 150), margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: sel ? ToolColors.organizeLight : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: sel ? ToolColors.organize : AppTheme.border, width: sel ? 1.5 : 1)),
        child: Row(children: [
          Icon(sel ? Icons.radio_button_checked : Icons.radio_button_off, color: sel ? ToolColors.organize : AppTheme.textHint, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w500, color: sel ? ToolColors.organize : AppTheme.textPrimary)),
            Text(sub, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ])),
        ]),
      ));
  }
}
