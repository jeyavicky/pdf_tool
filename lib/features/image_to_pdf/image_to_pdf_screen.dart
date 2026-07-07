// lib/features/image_to_pdf/image_to_pdf_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

class ImageToPdfScreen extends ConsumerStatefulWidget {
  const ImageToPdfScreen({super.key});
  @override ConsumerState<ImageToPdfScreen> createState() => _ImgToPdfState();
}
class _ImgToPdfState extends ConsumerState<ImageToPdfScreen> {
  List<String> _imgs = []; String? _out; bool _loading = false; double _margin = 36;
  PageSize _pageSize = PageSize.a4;
  PageOrientation _orientation = PageOrientation.portrait;
  @override
  Widget build(BuildContext context) {
    final fs = FileService(); final pe = PdfEngine(fs);
    Future<void> pick() async { final paths = await fs.pickImages(); setState(() { _imgs = [..._imgs, ...paths]; _out = null; }); }
    Future<void> convert() async {
      if (_imgs.isEmpty) return; setState(() => _loading = true);
      try {
        // FIX: orientation/pageSize were previously required parameters
        // that this call never supplied - it did not compile. Now passed
        // through from the UI state below.
        final path = await pe.imagesToPdf(imagePaths: _imgs, marginPts: _margin, orientation: _orientation, pageSize: _pageSize, outputFileName: 'images_to_pdf_${DateTime.now().millisecondsSinceEpoch}.pdf');
        setState(() => _out = path);
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally { setState(() => _loading = false); }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Image to PDF'), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_out != null)
            OutputActionBar(outputPath: _out!, onShare: () => fs.shareFile(_out!), onOpen: () => fs.openFile(_out!), onProcessAnother: () => setState(() { _out = null; _imgs = []; }))
          else ...[
            FilePickerCard(label: 'Add images', hint: 'JPG/PNG - each image = one PDF page', icon: Icons.photo_library_outlined, iconColor: ToolColors.create, iconBg: ToolColors.createLight, onTap: pick),
            if (_imgs.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionHeader(title: '${_imgs.length} IMAGES', trailing: TextButton(onPressed: () => setState(() => _imgs = []), child: const Text('Clear all'))),
              SizedBox(height: 96, child: ReorderableListView.builder(scrollDirection: Axis.horizontal, itemCount: _imgs.length,
                onReorder: (o, n) { if (n > o) n--; final l = [..._imgs]; l.insert(n, l.removeAt(o)); setState(() => _imgs = l); },
                itemBuilder: (_, i) => Padding(key: ValueKey(_imgs[i]+i.toString()), padding: const EdgeInsets.only(right: 8),
                  child: Stack(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(_imgs[i]), width: 72, height: 96, fit: BoxFit.cover)),
                    Positioned(top: 2, right: 2, child: GestureDetector(onTap: () { final l = [..._imgs]; l.removeAt(i); setState(() => _imgs = l); },
                      child: Container(decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, color: Colors.white, size: 14)))),
                  ])))),
              const SizedBox(height: 20),
              const SectionHeader(title: 'PAGE SIZE'),
              QualitySelector(options: const ['A4', 'Letter', 'Legal'], selected: _pageSize.index, onSelected: (i) => setState(() => _pageSize = PageSize.values[i])),
              const SizedBox(height: 20),
              const SectionHeader(title: 'ORIENTATION'),
              QualitySelector(options: const ['Portrait', 'Landscape'], selected: _orientation.index, onSelected: (i) => setState(() => _orientation = PageOrientation.values[i])),
              const SizedBox(height: 20),
              const SectionHeader(title: 'PAGE MARGIN'),
              Slider(value: _margin, min: 0, max: 72, divisions: 4,
                label: _margin == 0 ? 'No margin' : '${(_margin/72).toStringAsFixed(1)}" margin',
                activeColor: ToolColors.create, onChanged: (v) => setState(() => _margin = v)),
              const SizedBox(height: 16),
              ElevatedButton.icon(onPressed: convert, icon: const Icon(Icons.picture_as_pdf), label: Text('Create PDF (${_imgs.length} pages)'), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.create)),
            ],
          ],
        ])),
        if (_loading) const ProcessingOverlay(statusText: 'Building PDF...'),
      ]),
    );
  }
}
