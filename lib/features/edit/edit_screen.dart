// lib/features/edit/edit_screen.dart
//
// FIXES vs original:
//   - pdfx imported as 'px' alias (no PdfDocument/PdfPage name clash)
//   - No 'hide' directives needed
//   - Clean separation: px = render pages,  spdf (in pdf_engine) = save

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart' as px;
import '../../core/models/models.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_engine.dart';
import '../../shared/widgets/shared_widgets.dart';

enum EditTool { select, text, rectangle, circle, freehand }

final _eFileP  = StateProvider<PdfDocumentModel?>((ref) => null);
final _eAnnotP = StateProvider<List<AnnotationModel>>((ref) => []);
final _eOutP   = StateProvider<String?>((ref) => null);
final _eLoadP  = StateProvider<bool>((ref) => false);

class EditScreen extends ConsumerStatefulWidget {
  const EditScreen({super.key});
  @override
  ConsumerState<EditScreen> createState() => _EditState();
}

class _EditState extends ConsumerState<EditScreen> {
  EditTool     _tool     = EditTool.select;
  Color        _color    = Colors.red;
  double       _stroke   = 2.0;
  double       _fontSize = 14.0;
  int          _page     = 0;
  List<Offset> _live     = [];
  Uint8List?   _img;
  px.PdfDocument? _pdfDoc; // pdfx document for page rendering

  @override
  void dispose() {
    _pdfDoc?.close();
    super.dispose();
  }

  // Render one page from the PDF using pdfx
  Future<void> _loadPage(String path, int index) async {
    await _pdfDoc?.close();
    _pdfDoc = await px.PdfDocument.openFile(path);

    final px.PdfPage       page = await _pdfDoc!.getPage(index + 1);
    final px.PdfPageImage? img  = await page.render(
      width           : page.width  * 2,
      height          : page.height * 2,
      format          : px.PdfPageImageFormat.jpeg,
      backgroundColor : '#FFFFFF',
    );
    await page.close();

    if (img != null && mounted) {
      setState(() => _img = img.bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final file    = ref.watch(_eFileP);
    final annots  = ref.watch(_eAnnotP);
    final output  = ref.watch(_eOutP);
    final loading = ref.watch(_eLoadP);
    final fs = FileService();
    final pe = PdfEngine(fs);

    Future<void> pick() async {
      final f = await fs.pickPdf();
      if (f == null) return;
      final count = await fs.getPageCount(f.path);
      ref.read(_eFileP.notifier).state = PdfDocumentModel(
        path: f.path, name: f.name, sizeBytes: f.sizeBytes,
        pageCount: count, addedAt: f.addedAt,
      );
      ref.read(_eAnnotP.notifier).state = [];
      ref.read(_eOutP.notifier).state   = null;
      setState(() { _page = 0; _img = null; });
      await _loadPage(f.path, 0);
    }

    Future<void> save() async {
      if (file == null) return;
      ref.read(_eLoadP.notifier).state = true;
      try {
        final path = await pe.savePdfWithAnnotations(
          inputPath      : file.path,
          annotations    : annots,
          outputFileName : 'edited_${DateTime.now().millisecondsSinceEpoch}.pdf',
        );
        ref.read(_eOutP.notifier).state = path;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Save failed: $e')));
        }
      } finally {
        ref.read(_eLoadP.notifier).state = false;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        backgroundColor : const Color(0xFF2D2D2D),
        foregroundColor : Colors.white,
        title: Text(file?.name ?? 'Edit PDF',
          style: const TextStyle(color: Colors.white, fontSize: 15)),
        actions: [
          if (annots.isNotEmpty)
            IconButton(
              icon     : const Icon(Icons.undo, color: Colors.white70),
              tooltip  : 'Undo last annotation',
              onPressed: () {
                final l = [...annots];
                l.removeLast();
                ref.read(_eAnnotP.notifier).state = l;
              },
            ),
          if (file != null && annots.isNotEmpty)
            TextButton(
              onPressed: save,
              child: const Text('Save PDF',
                style: TextStyle(
                  color: Colors.lightBlueAccent,
                  fontWeight: FontWeight.w600)),
            ),
        ],
      ),
      body: Stack(children: [
        Column(children: [
          // Toolbar
          if (file != null)
            _Toolbar(
              tool      : _tool,
              color     : _color,
              stroke    : _stroke,
              fontSize  : _fontSize,
              onTool    : (t) => setState(() => _tool = t),
              onColor   : (c) => setState(() => _color = c),
              onStroke  : (s) => setState(() => _stroke = s),
              onFontSize: (f) => setState(() => _fontSize = f),
            ),

          // Drawing canvas
          Expanded(
            child: file == null
                ? Center(child: GestureDetector(
                    onTap: pick,
                    child: const Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.edit_document, size: 64, color: Colors.white24),
                      SizedBox(height: 12),
                      Text('Tap to pick a PDF to edit',
                        style: TextStyle(color: Colors.white54, fontSize: 15)),
                    ]),
                  ))
                : _Canvas(
                    imgBytes  : _img,
                    annots    : annots.where((a) => a.pageIndex == _page).toList(),
                    tool      : _tool,
                    color     : _color,
                    stroke    : _stroke,
                    fontSize  : _fontSize,
                    pageIndex : _page,
                    liveStroke: _live,
                    onAdd     : (a) => ref.read(_eAnnotP.notifier).state = [...annots, a],
                    onStroke  : (pts) => setState(() => _live = pts),
                    onTextReq : (pos) => _textDialog(pos, annots),
                  ),
          ),

          // Page navigator
          if (file != null && file.pageCount > 1)
            _PageNav(
              current   : _page,
              total     : file.pageCount,
              onChanged : (p) async {
                setState(() { _page = p; _img = null; });
                await _loadPage(file.path, p);
              },
            ),
        ]),

        // Output bar
        if (output != null)
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              color  : Colors.white,
              padding: const EdgeInsets.all(16),
              child  : OutputActionBar(
                outputPath      : output,
                onShare         : () => fs.shareFile(output),
                onOpen          : () => fs.openFile(output),
                onProcessAnother: () {
                  ref.read(_eOutP.notifier).state  = null;
                  ref.read(_eFileP.notifier).state = null;
                  ref.read(_eAnnotP.notifier).state = [];
                },
              ),
            ),
          ),

        if (loading)
          const ProcessingOverlay(statusText: 'Saving annotations to PDF...'),
      ]),
    );
  }

  void _textDialog(Offset pos, List<AnnotationModel> current) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title  : const Text('Add text'),
        content: TextField(
          controller: ctrl,
          autofocus : true,
          maxLines  : 3,
          decoration: const InputDecoration(hintText: 'Type here...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (ctrl.text.isNotEmpty) {
                ref.read(_eAnnotP.notifier).state = [
                  ...current,
                  AnnotationModel(
                    id        : DateTime.now().microsecondsSinceEpoch.toString(),
                    type      : AnnotationType.text,
                    position  : pos,
                    color     : _color,
                    fontSize  : _fontSize,
                    text      : ctrl.text,
                    pageIndex : _page,
                  ),
                ];
              }
            },
            child: const Text('Add')),
        ],
      ),
    );
  }
}

// ─── Toolbar ─────────────────────────────────────────────────────────────────
class _Toolbar extends StatelessWidget {
  final EditTool tool;
  final Color    color;
  final double   stroke, fontSize;
  final void Function(EditTool) onTool;
  final void Function(Color)   onColor;
  final void Function(double)  onStroke;
  final void Function(double)  onFontSize;

  const _Toolbar({
    required this.tool,   required this.color,
    required this.stroke, required this.fontSize,
    required this.onTool, required this.onColor,
    required this.onStroke, required this.onFontSize,
  });

  @override
  Widget build(BuildContext context) => Container(
    color  : const Color(0xFF2D2D2D),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child  : SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        ...[
          (EditTool.select,    Icons.near_me,         'Select'),
          (EditTool.text,      Icons.text_fields,     'Text'),
          (EditTool.rectangle, Icons.crop_square,     'Rectangle'),
          (EditTool.circle,    Icons.circle_outlined, 'Circle'),
          (EditTool.freehand,  Icons.brush_outlined,  'Draw'),
        ].map((t) => _ToolBtn(
          icon: t.$2, tip: t.$3,
          sel : tool == t.$1,
          onTap: () => onTool(t.$1))),

        const SizedBox(width: 8),

        // Colour picker
        GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title  : const Text('Colour'),
              content: SingleChildScrollView(child: ColorPicker(
                pickerColor: color, onColorChanged: onColor, enableAlpha: false)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done')),
              ],
            ),
          ),
          child: Container(
            width : 28, height: 28,
            decoration: BoxDecoration(
              color : color, shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2)),
          ),
        ),
        const SizedBox(width: 8),

        // Stroke slider (hidden when text tool selected)
        if (tool != EditTool.text) ...[
          const Icon(Icons.line_weight, color: Colors.white54, size: 14),
          SizedBox(width: 80, child: Slider(
            value: stroke, min: 1, max: 10,
            activeColor  : Colors.white70,
            inactiveColor: Colors.white24,
            onChanged    : onStroke,
          )),
        ],

        // Font size slider (shown only for text tool)
        if (tool == EditTool.text) ...[
          const Icon(Icons.format_size, color: Colors.white54, size: 14),
          SizedBox(width: 80, child: Slider(
            value: fontSize, min: 8, max: 48,
            activeColor  : Colors.white70,
            inactiveColor: Colors.white24,
            onChanged    : onFontSize,
          )),
        ],
      ]),
    ),
  );
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String   tip;
  final bool     sel;
  final VoidCallback onTap;
  const _ToolBtn({required this.icon, required this.tip, required this.sel, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child  : GestureDetector(
      onTap: onTap,
      child: Container(
        width : 36, height: 36,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          color        : sel ? Colors.blueAccent : Colors.transparent,
          borderRadius : BorderRadius.circular(6)),
        child: Icon(icon,
          color: sel ? Colors.white : Colors.white60, size: 20),
      ),
    ),
  );
}

// ─── Drawing Canvas ───────────────────────────────────────────────────────────
class _Canvas extends StatefulWidget {
  final Uint8List?          imgBytes;
  final List<AnnotationModel> annots;
  final EditTool            tool;
  final Color               color;
  final double              stroke, fontSize;
  final int                 pageIndex;
  final List<Offset>        liveStroke;
  final void Function(AnnotationModel) onAdd;
  final void Function(List<Offset>)    onStroke;
  final void Function(Offset)          onTextReq;

  const _Canvas({
    required this.imgBytes,  required this.annots,
    required this.tool,      required this.color,
    required this.stroke,    required this.fontSize,
    required this.pageIndex, required this.liveStroke,
    required this.onAdd,     required this.onStroke,
    required this.onTextReq,
  });

  @override
  State<_Canvas> createState() => _CanvasState();
}

class _CanvasState extends State<_Canvas> {
  Offset? _s, _e;
  String _id() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    minScale: 0.5, maxScale: 4,
    child: Center(
      child: widget.imgBytes == null
          ? const Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(color: Colors.white30),
              SizedBox(height: 10),
              Text('Rendering page...', style: TextStyle(color: Colors.white38, fontSize: 12)),
            ])
          : GestureDetector(
              onTapUp: (d) {
                if (widget.tool == EditTool.text) {
                  widget.onTextReq(d.localPosition);
                }
              },
              onPanStart: (d) {
                if (widget.tool == EditTool.freehand) {
                  widget.onStroke([d.localPosition]);
                } else if (widget.tool != EditTool.select &&
                           widget.tool != EditTool.text) {
                  setState(() { _s = d.localPosition; _e = d.localPosition; });
                }
              },
              onPanUpdate: (d) {
                if (widget.tool == EditTool.freehand) {
                  widget.onStroke([...widget.liveStroke, d.localPosition]);
                } else {
                  setState(() => _e = d.localPosition);
                }
              },
              onPanEnd: (_) {
                if (widget.tool == EditTool.freehand &&
                    widget.liveStroke.length > 1) {
                  widget.onAdd(AnnotationModel(
                    id        : _id(),
                    type      : AnnotationType.freehand,
                    position  : widget.liveStroke.first,
                    color     : widget.color,
                    strokeWidth: widget.stroke,
                    points    : List.from(widget.liveStroke),
                    pageIndex : widget.pageIndex,
                  ));
                  widget.onStroke([]);
                } else if (_s != null && _e != null) {
                  final r = Rect.fromPoints(_s!, _e!);
                  widget.onAdd(AnnotationModel(
                    id        : _id(),
                    type      : widget.tool == EditTool.rectangle
                                ? AnnotationType.rectangle
                                : AnnotationType.circle,
                    position  : r.topLeft,
                    size      : r.size,
                    color     : widget.color,
                    strokeWidth: widget.stroke,
                    pageIndex : widget.pageIndex,
                  ));
                  setState(() { _s = null; _e = null; });
                }
              },
              child: CustomPaint(
                painter: _Painter(
                  annots     : widget.annots,
                  liveStroke : widget.liveStroke,
                  strokeColor: widget.color,
                  strokeWidth: widget.stroke,
                  dragS      : _s, dragE: _e,
                  tool       : widget.tool,
                ),
                child: Image.memory(widget.imgBytes!, fit: BoxFit.contain),
              ),
            ),
    ),
  );
}

// ─── CustomPainter ────────────────────────────────────────────────────────────
class _Painter extends CustomPainter {
  final List<AnnotationModel> annots;
  final List<Offset>          liveStroke;
  final Color                 strokeColor;
  final double                strokeWidth;
  final Offset?               dragS, dragE;
  final EditTool              tool;

  const _Painter({
    required this.annots,      required this.liveStroke,
    required this.strokeColor, required this.strokeWidth,
    this.dragS, this.dragE,    required this.tool,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final a in annots) {
      final p = Paint()
        ..color      = a.color
        ..strokeWidth= a.strokeWidth
        ..style      = PaintingStyle.stroke
        ..strokeCap  = StrokeCap.round;

      switch (a.type) {
        case AnnotationType.text:
          (TextPainter(
            text: TextSpan(text: a.text,
              style: TextStyle(color: a.color, fontSize: a.fontSize,
                fontWeight: FontWeight.w500)),
            textDirection: TextDirection.ltr)
            ..layout(maxWidth: size.width - a.position.dx))
            .paint(canvas, a.position);

        case AnnotationType.rectangle:
          canvas.drawRect(Rect.fromLTWH(
            a.position.dx, a.position.dy, a.size.width, a.size.height), p);

        case AnnotationType.circle:
          canvas.drawOval(Rect.fromLTWH(
            a.position.dx, a.position.dy, a.size.width, a.size.height), p);

        case AnnotationType.freehand:
          final pts = a.points ?? [];
          for (int i = 0; i < pts.length - 1; i++) {
            canvas.drawLine(pts[i], pts[i + 1], p);
          }
      }
    }

    // Live freehand stroke preview
    if (liveStroke.length > 1) {
      final p = Paint()
        ..color      = strokeColor
        ..strokeWidth= strokeWidth
        ..style      = PaintingStyle.stroke
        ..strokeCap  = StrokeCap.round;
      for (int i = 0; i < liveStroke.length - 1; i++) {
        canvas.drawLine(liveStroke[i], liveStroke[i + 1], p);
      }
    }

    // Live shape drag preview
    if (dragS != null && dragE != null) {
      final p = Paint()
        ..color      = strokeColor.withOpacity(0.7)
        ..strokeWidth= strokeWidth
        ..style      = PaintingStyle.stroke;
      final r = Rect.fromPoints(dragS!, dragE!);
      if (tool == EditTool.rectangle) canvas.drawRect(r, p);
      if (tool == EditTool.circle)    canvas.drawOval(r, p);
    }
  }

  @override
  bool shouldRepaint(_Painter old) => true;
}

// ─── Page Navigator ───────────────────────────────────────────────────────────
class _PageNav extends StatelessWidget {
  final int current, total;
  final void Function(int) onChanged;
  const _PageNav({required this.current, required this.total, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
    color  : const Color(0xFF2D2D2D),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(
        icon     : const Icon(Icons.chevron_left, color: Colors.white70),
        onPressed: current > 0 ? () => onChanged(current - 1) : null),
      Text('Page ${current + 1} of $total',
        style: const TextStyle(color: Colors.white70, fontSize: 13)),
      IconButton(
        icon     : const Icon(Icons.chevron_right, color: Colors.white70),
        onPressed: current < total - 1 ? () => onChanged(current + 1) : null),
    ]),
  );
}
