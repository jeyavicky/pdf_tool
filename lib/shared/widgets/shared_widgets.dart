// lib/shared/widgets/shared_widgets.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:percent_indicator/percent_indicator.dart';
import '../theme/app_theme.dart';

class FilePickerCard extends StatelessWidget {
  final String label, hint;
  final IconData icon;
  final Color iconColor, iconBg;
  final VoidCallback onTap;
  const FilePickerCard({super.key, required this.label, required this.hint,
    required this.icon, required this.iconColor, required this.iconBg, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: DottedBorder(
      color: AppTheme.border, strokeWidth: 1.5, dashPattern: const [8,4],
      borderType: BorderType.RRect, radius: const Radius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        color: Colors.white,
        child: Column(children: [
          Container(width: 64, height: 64,
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: iconColor, size: 32)),
          const SizedBox(height: 14),
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text(hint, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        ]),
      ),
    ),
  );
}

class SelectedFileTile extends StatelessWidget {
  final String name;
  final String? size, pageInfo;
  final VoidCallback? onRemove;
  final Widget? trailing;
  const SelectedFileTile({super.key, required this.name, this.size, this.pageInfo, this.onRemove, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppTheme.border)),
    child: Row(children: [
      Container(width: 36, height: 36,
        decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.picture_as_pdf, color: AppTheme.primary, size: 20)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.textPrimary)),
        if (size != null || pageInfo != null)
          Text([if (size != null) size!, if (pageInfo != null) pageInfo!].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      ])),
      if (trailing != null) ...[const SizedBox(width: 4), trailing!],
      if (onRemove != null)
        IconButton(icon: const Icon(Icons.close, size: 18), onPressed: onRemove,
          padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          color: AppTheme.textSecondary),
    ]),
  );
}

class ProcessingOverlay extends StatelessWidget {
  final String statusText;
  final double? progress;
  const ProcessingOverlay({super.key, required this.statusText, this.progress});

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.black54,
    child: Center(child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 40),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        progress == null
          ? const CircularProgressIndicator(color: AppTheme.primary)
          : CircularPercentIndicator(
              radius: 40.0, lineWidth: 6.0, percent: progress!.clamp(0.0, 1.0),
              center: Text('${(progress! * 100).toInt()}%',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.primary)),
              progressColor: AppTheme.primary, backgroundColor: AppTheme.primaryLight),
        const SizedBox(height: 16),
        Text(statusText, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.textPrimary)),
      ]),
    )),
  );
}

class OutputActionBar extends StatelessWidget {
  final String outputPath;
  final VoidCallback onShare, onOpen, onProcessAnother;
  const OutputActionBar({super.key, required this.outputPath,
    required this.onShare, required this.onOpen, required this.onProcessAnother});

  @override
  Widget build(BuildContext context) {
    final name = outputPath.split('/').last;
    final f = File(outputPath);
    final bytes = f.existsSync() ? f.lengthSync() : 0;
    final sz = bytes < 1048576 ? '${(bytes/1024).toStringAsFixed(1)} KB' : '${(bytes/1048576).toStringAsFixed(1)} MB';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppTheme.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(color: AppTheme.successLight, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.check_circle, color: AppTheme.success)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('File ready!', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            Text('Saved to PDF Tool Output folder', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ])),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            const Icon(Icons.description_outlined, size: 16, color: AppTheme.textSecondary),
            const SizedBox(width: 8),
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary))),
            Text(sz, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: onShare,
            icon: const Icon(Icons.share_outlined, size: 18), label: const Text('Share'))),
          const SizedBox(width: 10),
          Expanded(child: ElevatedButton.icon(onPressed: onOpen,
            icon: const Icon(Icons.open_in_new, size: 18), label: const Text('Open'))),
        ]),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity,
          child: TextButton(onPressed: onProcessAnother, child: const Text('Process another file'))),
      ]),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader({super.key, required this.title, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textSecondary, letterSpacing: 0.6)),
      if (trailing != null) ...[const Spacer(), trailing!],
    ]),
  );
}

class QualitySelector extends StatelessWidget {
  final List<String> options;
  final int selected;
  final void Function(int) onSelected;
  const QualitySelector({super.key, required this.options, required this.selected, required this.onSelected});
  @override
  Widget build(BuildContext context) => Row(
    children: options.asMap().entries.map((e) {
      final sel = e.key == selected;
      return Expanded(child: GestureDetector(
        onTap: () => onSelected(e.key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: EdgeInsets.only(left: e.key == 0 ? 0 : 4, right: e.key == options.length-1 ? 0 : 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: sel ? AppTheme.primary : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: sel ? AppTheme.primary : AppTheme.border)),
          child: Text(e.value, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500,
              color: sel ? Colors.white : AppTheme.textSecondary)),
        ),
      ));
    }).toList(),
  );
}
