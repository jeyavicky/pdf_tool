// lib/features/convert/convert_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/file_service.dart';
import '../../core/services/convert_service.dart';
import '../../shared/widgets/shared_widgets.dart';
import '../../shared/theme/app_theme.dart';

enum ConvertMode { pdfToWord, wordToPdf, pdfToPpt, pptToPdf, pdfToExcel, excelToPdf }

class ConvertScreen extends ConsumerStatefulWidget {
  final ConvertMode mode;
  const ConvertScreen({super.key, required this.mode});
  @override ConsumerState<ConvertScreen> createState() => _ConvertState();
}
class _ConvertState extends ConsumerState<ConvertScreen> {
  late ConvertMode _mode; String? _inputPath, _outputPath; bool _loading = false;
  ConversionStatus _status = ConversionStatus.authenticating;
  @override void initState() { super.initState(); _mode = widget.mode; }
  _ModeInfo get _info => _modeInfo(_mode);

  @override
  Widget build(BuildContext context) {
    final fs = FileService(); final cs = ConvertService(fs);
    Future<void> pick() async {
      String? path;
      if (_info.pdfInput) { path = (await fs.pickPdf())?.path; } else { path = await fs.pickDocument(_info.exts); }
      if (path == null) return;
      setState(() { _inputPath = path; _outputPath = null; });
    }
    Future<void> convert() async {
      if (_inputPath == null) return;
      setState(() { _loading = true; _status = ConversionStatus.authenticating; });
      try {
        void s(ConversionStatus st) => setState(() => _status = st);
        final path = switch (_mode) {
          ConvertMode.pdfToWord  => await cs.pdfToWord(_inputPath!, onStatus: s),
          ConvertMode.wordToPdf  => await cs.wordToPdf(_inputPath!, onStatus: s),
          ConvertMode.pdfToPpt   => await cs.pdfToPpt(_inputPath!, onStatus: s),
          ConvertMode.pptToPdf   => await cs.pptToPdf(_inputPath!, onStatus: s),
          ConvertMode.pdfToExcel => await cs.pdfToExcel(_inputPath!, onStatus: s),
          ConvertMode.excelToPdf => await cs.excelToPdf(_inputPath!, onStatus: s),
        };
        setState(() => _outputPath = path);
      } on ConversionException catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message), duration: const Duration(seconds: 6)));
      } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally { setState(() => _loading = false); }
    }
    return Scaffold(
      appBar: AppBar(title: Text(_info.title), bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1))),
      body: Stack(children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _DirectionToggle(mode: _mode, onChanged: (m) => setState(() { _mode = m; _inputPath = null; _outputPath = null; })),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(10)),
            child: Row(children: const [Icon(Icons.cloud_outlined, color: AppTheme.primary, size: 16), SizedBox(width: 8), Expanded(child: Text('Uses iLovePDF API (250 free/month). Internet required.', style: TextStyle(fontSize: 12, color: AppTheme.primary)))])),
          const SizedBox(height: 14),
          if (_outputPath != null)
            OutputActionBar(outputPath: _outputPath!, onShare: () => fs.shareFile(_outputPath!), onOpen: () => fs.openFile(_outputPath!), onProcessAnother: () => setState(() { _outputPath = null; _inputPath = null; }))
          else if (_inputPath == null)
            FilePickerCard(label: _info.pickLabel, hint: _info.pickHint, icon: _info.icon, iconColor: ToolColors.convert, iconBg: ToolColors.convertLight, onTap: pick)
          else ...[
            SelectedFileTile(name: _inputPath!.split('/').last, onRemove: () => setState(() => _inputPath = null)),
            const SizedBox(height: 20),
            ElevatedButton.icon(onPressed: convert, icon: const Icon(Icons.cloud_sync), label: Text(_info.actionLabel), style: ElevatedButton.styleFrom(backgroundColor: ToolColors.convert)),
          ],
        ])),
        if (_loading) ProcessingOverlay(statusText: _status.label),
      ]),
    );
  }
}

class _DirectionToggle extends StatelessWidget {
  final ConvertMode mode; final void Function(ConvertMode) onChanged;
  const _DirectionToggle({required this.mode, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pair = _pair(mode); if (pair == null) return const SizedBox.shrink();
    final isA = pair.$1 == mode;
    return Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppTheme.border)),
      child: Row(children: [
        _Opt(label: _modeInfo(pair.$1).shortLabel, sel: isA, onTap: () => onChanged(pair.$1)),
        _Opt(label: _modeInfo(pair.$2).shortLabel, sel: !isA, onTap: () => onChanged(pair.$2)),
      ]));
  }
}
class _Opt extends StatelessWidget {
  final String label; final bool sel; final VoidCallback onTap;
  const _Opt({required this.label, required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(child: GestureDetector(onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 150), padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: sel ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(8), border: sel ? Border.all(color: AppTheme.border) : null),
      child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: sel ? AppTheme.textPrimary : AppTheme.textSecondary)))));
}
class _ModeInfo {
  final String title, shortLabel, pickLabel, pickHint, actionLabel; final IconData icon; final bool pdfInput; final List<String> exts;
  const _ModeInfo({required this.title, required this.shortLabel, required this.pickLabel, required this.pickHint, required this.actionLabel, required this.icon, required this.pdfInput, required this.exts});
}
_ModeInfo _modeInfo(ConvertMode m) => switch (m) {
  ConvertMode.pdfToWord  => const _ModeInfo(title: 'PDF to Word', shortLabel: 'PDF > DOCX', pickLabel: 'Select PDF', pickHint: 'Output will be .docx', actionLabel: 'Convert to Word', icon: Icons.description_outlined, pdfInput: true, exts: ['pdf']),
  ConvertMode.wordToPdf  => const _ModeInfo(title: 'Word to PDF', shortLabel: 'DOCX > PDF', pickLabel: 'Select Word file', pickHint: '.doc or .docx', actionLabel: 'Convert to PDF', icon: Icons.picture_as_pdf_outlined, pdfInput: false, exts: ['doc', 'docx']),
  ConvertMode.pdfToPpt   => const _ModeInfo(title: 'PDF to PowerPoint', shortLabel: 'PDF > PPTX', pickLabel: 'Select PDF', pickHint: 'Output will be .pptx', actionLabel: 'Convert to PowerPoint', icon: Icons.slideshow_outlined, pdfInput: true, exts: ['pdf']),
  ConvertMode.pptToPdf   => const _ModeInfo(title: 'PowerPoint to PDF', shortLabel: 'PPTX > PDF', pickLabel: 'Select PowerPoint', pickHint: '.ppt or .pptx', actionLabel: 'Convert to PDF', icon: Icons.picture_as_pdf_outlined, pdfInput: false, exts: ['ppt', 'pptx']),
  ConvertMode.pdfToExcel => const _ModeInfo(title: 'PDF to Excel', shortLabel: 'PDF > XLSX', pickLabel: 'Select PDF', pickHint: 'Best for PDFs with tables', actionLabel: 'Convert to Excel', icon: Icons.table_chart_outlined, pdfInput: true, exts: ['pdf']),
  ConvertMode.excelToPdf => const _ModeInfo(title: 'Excel to PDF', shortLabel: 'XLSX > PDF', pickLabel: 'Select Excel file', pickHint: '.xls or .xlsx', actionLabel: 'Convert to PDF', icon: Icons.picture_as_pdf_outlined, pdfInput: false, exts: ['xls', 'xlsx']),
};
(ConvertMode, ConvertMode)? _pair(ConvertMode m) => switch (m) {
  ConvertMode.pdfToWord  || ConvertMode.wordToPdf  => (ConvertMode.pdfToWord, ConvertMode.wordToPdf),
  ConvertMode.pdfToPpt   || ConvertMode.pptToPdf   => (ConvertMode.pdfToPpt,  ConvertMode.pptToPdf),
  ConvertMode.pdfToExcel || ConvertMode.excelToPdf => (ConvertMode.pdfToExcel, ConvertMode.excelToPdf),
};
