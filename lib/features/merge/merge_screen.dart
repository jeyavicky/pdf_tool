// lib/features/merge/merge_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

final _mFilesP   = StateProvider<List<PdfDocumentModel>>((ref) => []);
final _mOutputP  = StateProvider<String?>((ref) => null);
final _mLoadingP = StateProvider<bool>((ref) => false);

class MergeScreen extends ConsumerWidget {
  const MergeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(_mFilesP);
    final output = ref.watch(_mOutputP);
    final loading = ref.watch(_mLoadingP);
    final fs = FileService(); final pe = PdfEngine(fs);

    Future<void> add() async {
      final picked = await fs.pickMultiplePdfs();
      if (picked.isEmpty) return;
      final list = [...files];
      for (final f in picked) { final n = await fs.getPageCount(f.path); list.add(PdfDocumentModel(path: f.path, name: f.name, sizeBytes: f.sizeBytes, pageCount: n, addedAt: f.addedAt)); }
      ref.read(_mFilesP.notifier).state = list;
    }

    Future<void> merge() async {
      if (files.length < 2) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least 2 PDFs'))); return; }
      ref.read(_mLoadingP.notifier).state = true;
      try {
        final path = await pe.mergePdfs(inputPaths: files.map((f) => f.path).toList(), outputFileName: 'merged_${DateTime.now().millisecondsSinceEpoch}.pdf');
        ref.read(_mOutputP.notifier).state = path;
        ref.read(_mFilesP.notifier).state = [];
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Merge failed: $e')));
      } finally { ref.read(_mLoadingP.notifier).state = false; }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Merge PDF'), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (output != null)
            OutputActionBar(outputPath: output, onShare: () => fs.shareFile(output), onOpen: () => fs.openFile(output), onProcessAnother: () => ref.read(_mOutputP.notifier).state = null)
          else ...[
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(10)),
              child: Row(children: const [Icon(Icons.info_outline, color: AppTheme.primary, size: 16), SizedBox(width: 8), Expanded(child: Text('Add PDFs then drag to reorder.', style: TextStyle(fontSize: 12, color: AppTheme.primary)))])),
            const SizedBox(height: 14),
            FilePickerCard(label: 'Add PDF files', hint: 'Tap to pick PDFs', icon: Icons.add_circle_outline, iconColor: ToolColors.organize, iconBg: ToolColors.organizeLight, onTap: add),
            if (files.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionHeader(title: '${files.length} FILES', trailing: TextButton(onPressed: () => ref.read(_mFilesP.notifier).state = [], child: const Text('Clear all'))),
              ReorderableListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: files.length,
                onReorder: (o, n) { if (n > o) n--; final list = [...files]; list.insert(n, list.removeAt(o)); ref.read(_mFilesP.notifier).state = list; },
                itemBuilder: (_, i) => Padding(key: ValueKey(files[i].path + i.toString()), padding: const EdgeInsets.only(bottom: 8),
                  child: SelectedFileTile(name: '${i+1}. ${files[i].name}', size: files[i].sizeFormatted,
                    pageInfo: files[i].pageCount > 0 ? '${files[i].pageCount} pages' : null,
                    trailing: const Icon(Icons.drag_handle, color: AppTheme.textHint),
                    onRemove: () { final list = [...files]; list.removeAt(i); ref.read(_mFilesP.notifier).state = list; }))),
              const SizedBox(height: 16),
              ElevatedButton.icon(onPressed: files.length >= 2 ? merge : null, icon: const Icon(Icons.merge_type), label: Text('Merge ${files.length} PDFs'), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.organize)),
            ],
          ],
        ])),
        if (loading) const ProcessingOverlay(statusText: 'Merging PDFs...'),
      ]),
    );
  }
}
