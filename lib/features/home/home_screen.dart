// lib/features/home/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/theme/app_theme.dart';
import '../auth/providers/auth_provider.dart';
import '../merge/merge_screen.dart';
import '../split/split_screen.dart';
import '../compress/compress_screen.dart';
import '../edit/edit_screen.dart';
import '../pdf_to_image/pdf_to_image_screen.dart';
import '../image_to_pdf/image_to_pdf_screen.dart';
import '../convert/convert_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 110, pinned: true,
          backgroundColor: Colors.white, elevation: 0,
          actions: [
            Consumer(
              builder: (context, ref, child) {
                return IconButton(
                  icon: const Icon(Icons.logout, color: AppTheme.textSecondary),
                  onPressed: () => ref.read(authServiceProvider).signOut(),
                );
              },
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            title: const Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PDF Tool', style: TextStyle(color: AppTheme.textPrimary, fontSize: 22, fontWeight: FontWeight.w700)),
                Text('12 tools - offline and cloud', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ),
        SliverPadding(padding: const EdgeInsets.all(16),
          sliver: SliverList(delegate: SliverChildListDelegate([
            _CatLabel(title: 'ORGANIZE', color: ToolColors.organize),
            const SizedBox(height: 10),
            _Card(icon: Icons.merge_type, title: 'Merge PDF', sub: 'Combine files in custom order', ic: ToolColors.organize, ib: ToolColors.organizeLight, cloud: false, onTap: () => _push(context, const MergeScreen())),
            _Card(icon: Icons.call_split, title: 'Split PDF', sub: 'Extract pages or ranges', ic: ToolColors.organize, ib: ToolColors.organizeLight, cloud: false, onTap: () => _push(context, const SplitScreen())),
            _Card(icon: Icons.compress, title: 'Compress PDF', sub: 'Reduce file size', ic: ToolColors.organize, ib: ToolColors.organizeLight, cloud: false, onTap: () => _push(context, const CompressScreen())),
            const SizedBox(height: 24),
            _CatLabel(title: 'CONVERT', color: ToolColors.convert),
            const SizedBox(height: 10),
            _Card(icon: Icons.description_outlined, title: 'PDF / Word', sub: 'DOC/DOCX - requires internet', ic: ToolColors.convert, ib: ToolColors.convertLight, cloud: true, onTap: () => _push(context, const ConvertScreen(mode: ConvertMode.pdfToWord))),
            _Card(icon: Icons.slideshow_outlined, title: 'PDF / PowerPoint', sub: 'PPT/PPTX - requires internet', ic: ToolColors.convert, ib: ToolColors.convertLight, cloud: true, onTap: () => _push(context, const ConvertScreen(mode: ConvertMode.pdfToPpt))),
            _Card(icon: Icons.table_chart_outlined, title: 'PDF / Excel', sub: 'XLSX - requires internet', ic: ToolColors.convert, ib: ToolColors.convertLight, cloud: true, onTap: () => _push(context, const ConvertScreen(mode: ConvertMode.pdfToExcel))),
            const SizedBox(height: 24),
            _CatLabel(title: 'CREATE AND EDIT', color: ToolColors.create),
            const SizedBox(height: 10),
            _Card(icon: Icons.edit_outlined, title: 'Edit PDF', sub: 'Text, shapes, freehand annotations', ic: ToolColors.create, ib: ToolColors.createLight, cloud: false, onTap: () => _push(context, const EditScreen())),
            _Card(icon: Icons.image_outlined, title: 'PDF to Image', sub: 'Export pages as JPG', ic: ToolColors.create, ib: ToolColors.createLight, cloud: false, onTap: () => _push(context, const PdfToImageScreen())),
            _Card(icon: Icons.photo_library_outlined, title: 'Image to PDF', sub: 'Convert JPG/PNG to PDF', ic: ToolColors.create, ib: ToolColors.createLight, cloud: false, onTap: () => _push(context, const ImageToPdfScreen())),
            const SizedBox(height: 32),
          ])),
        ),
      ]),
    );
  }
  void _push(BuildContext ctx, Widget s) => Navigator.push(ctx, MaterialPageRoute(builder: (_) => s));
}

class _CatLabel extends StatelessWidget {
  final String title; final Color color;
  const _CatLabel({required this.title, required this.color});
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 4, height: 16, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 8),
    Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color, letterSpacing: 1.2)),
  ]);
}

class _Card extends StatelessWidget {
  final IconData icon; final String title, sub; final Color ic, ib; final bool cloud; final VoidCallback onTap;
  const _Card({required this.icon, required this.title, required this.sub, required this.ic, required this.ib, required this.cloud, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(color: Colors.white, borderRadius: BorderRadius.circular(12),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.border)),
          child: Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: ib, borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: ic, size: 22)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
              Text(sub, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ])),
            _Badge(cloud: cloud),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppTheme.textHint, size: 18),
          ]),
        ),
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  final bool cloud;
  const _Badge({required this.cloud});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: cloud ? AppTheme.primaryLight : AppTheme.successLight, borderRadius: BorderRadius.circular(99)),
    child: Text(cloud ? 'Cloud' : 'Offline', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: cloud ? AppTheme.primary : AppTheme.success)),
  );
}
