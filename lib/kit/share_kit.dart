// Share any result as text, a branded picture, or a PDF.
import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'brand.dart';
import 'dates.dart';
import 'store.dart';

class ShareRow {
  final String label, value;
  final bool strong;
  final List<String> steps;
  const ShareRow(
    this.label,
    this.value, {
    this.strong = false,
    this.steps = const <String>[],
  });
}

class ShareDoc {
  final String title;
  final String? subtitle;
  final List<ShareRow> rows;
  final Widget? picture; // e.g. a graph
  const ShareDoc(this.title, this.rows, {this.subtitle, this.picture});

  String toText() {
    final StringBuffer b = StringBuffer(title);
    if (subtitle != null) b.write('\n$subtitle');
    b.write('\n');
    for (final ShareRow r in rows) {
      if (r.value.isEmpty) {
        b.write('\n${r.label}');
      } else if (r.label.isEmpty) {
        b.write('\n${r.value}');
      } else {
        b.write('\n${r.label}  =  ${r.value}');
      }
      for (final String s in r.steps) {
        b.write('\n     $s');
      }
    }
    b.write(
      '\n\nMade with ${appInfo.name} by Ibtidaa Tech\n${appInfo.playUrl}',
    );
    return b.toString();
  }
}

void showShare(BuildContext context, ShareDoc doc) {
  tick();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ShareSheet(doc),
  );
}

Future<void> shareFile(Uint8List bytes, String name, String mime) =>
    Share.shareXFiles(
      <XFile>[XFile.fromData(bytes, name: name, mimeType: mime)],
      fileNameOverrides: <String>[name],
    );

class _ShareSheet extends StatefulWidget {
  final ShareDoc doc;
  const _ShareSheet(this.doc);
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final GlobalKey _card = GlobalKey();
  bool _busy = false;

  Future<ui.Image> _capture() async {
    final RenderRepaintBoundary b =
        _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Very long documents are captured a little smaller to stay in memory.
    final double ratio = (12000 / b.size.height).clamp(1.0, 2.6);
    return b.toImage(pixelRatio: ratio);
  }

  Future<void> _send(String kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ScaffoldMessengerState m = ScaffoldMessenger.of(context);
    final String file =
        '${appInfo.slug}-${DateTime.now().millisecondsSinceEpoch ~/ 1000}';
    try {
      switch (kind) {
        case 'text':
          await Share.share(widget.doc.toText(), subject: widget.doc.title);
        case 'copy':
          await Clipboard.setData(ClipboardData(text: widget.doc.toText()));
          if (mounted) Navigator.pop(context);
          m.showSnackBar(const SnackBar(content: Text('Copied')));
        case 'image':
          final ui.Image i = await _capture();
          final ByteData? d = await i.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await shareFile(d!.buffer.asUint8List(), '$file.png', 'image/png');
        case 'pdf':
          final ui.Image i = await _capture();
          final ByteData? d = await i.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          await shareFile(
            imagePdf(d!.buffer.asUint8List(), i.width, i.height),
            '$file.pdf',
            'application/pdf',
          );
      }
    } catch (_) {
      m.showSnackBar(
        const SnackBar(content: Text('Could not share. Try "Copy" instead.')),
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Brand.of(context).line),
              ),
              child: RepaintBoundary(key: _card, child: _Paper(widget.doc)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Row(
            children: <Widget>[
              for (final (String, String, IconData) a
                  in <(String, String, IconData)>[
                    ('image', 'Picture', Icons.image_outlined),
                    ('pdf', 'PDF', Icons.picture_as_pdf_outlined),
                    ('text', 'Text', Icons.notes),
                    ('copy', 'Copy', Icons.copy_rounded),
                  ])
                Expanded(
                  child: InkWell(
                    key: ValueKey<String>('share-${a.$1}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: _busy ? null : () => _send(a.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            a.$3,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Always light, so it prints and reads well wherever it is sent.
class _Paper extends StatelessWidget {
  final ShareDoc doc;
  const _Paper(this.doc);
  @override
  Widget build(BuildContext context) {
    const TextStyle ink = TextStyle(
      fontFamily: 'Figtree',
      color: kInk,
      fontSize: 15,
      height: 1.35,
    );
    const Color grey = Color(0xFF52647A);
    return Theme(
      data: buildTheme(appInfo, Brightness.light),
      child: Container(
        color: Colors.white,
        child: DefaultTextStyle(
          style: ink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                color: kNavy,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            doc.title,
                            style: ink.copyWith(
                              color: Colors.white,
                              fontSize: 21,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            doc.subtitle ?? fmtDate(DateTime.now()),
                            style: ink.copyWith(
                              color: const Color(0xFFC9DAEE),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Image.asset('assets/app.png', width: 40, height: 40),
                  ],
                ),
              ),
              if (doc.picture != null) doc.picture!,
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final ShareRow r in doc.rows) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            if (r.label.isNotEmpty)
                              Flexible(
                                child: Text(
                                  r.label,
                                  style: r.value.isEmpty
                                      ? ink.copyWith(
                                          fontWeight: FontWeight.w800,
                                        )
                                      : ink,
                                ),
                              ),
                            if (r.label.isNotEmpty && r.value.isNotEmpty)
                              const SizedBox(width: 16),
                            if (r.value.isNotEmpty)
                              Flexible(
                                child: Text(
                                  r.value,
                                  textAlign: r.label.isEmpty
                                      ? TextAlign.left
                                      : TextAlign.right,
                                  style: ink.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: kTabular,
                                    color: r.strong ? kNavy : kInk,
                                    fontSize: r.strong ? 18 : 15,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      for (final String s in r.steps)
                        Padding(
                          padding: const EdgeInsets.only(left: 16, bottom: 4),
                          child: Text(
                            s,
                            style: ink.copyWith(color: grey, fontSize: 13.5),
                          ),
                        ),
                      const Divider(color: Color(0xFFE3EAF3)),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Row(
                  children: <Widget>[
                    Image.asset('assets/full_navy.png', height: 30),
                    const Spacer(),
                    Text(
                      'Made with ${appInfo.name}',
                      style: ink.copyWith(color: grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Smallest valid PDF that holds one picture per A4-width page.
/// Long pictures are split so that each page prints at a readable size.
Uint8List imagePdf(Uint8List rgba, int w, int h) {
  const double pageW = 595, pageH = 842, margin = 24;
  const double drawW = pageW - margin * 2;
  final int perPage = ((pageH - margin * 2) / drawW * w).floor();
  final int pages = (h / perPage).ceil().clamp(1, 400);
  final BytesBuilder out = BytesBuilder();
  final List<int> offsets = <int>[];
  void raw(String s) => out.add(latin1.encode(s));
  void obj(int n, String dict, [List<int>? stream]) {
    offsets.add(out.length);
    raw('$n 0 obj\n$dict\n');
    if (stream != null) {
      raw('stream\n');
      out.add(stream);
      raw('\nendstream\n');
    }
    raw('endobj\n');
  }

  raw('%PDF-1.4\n');
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  final String kids = <String>[
    for (int p = 0; p < pages; p++) '${3 + p * 3} 0 R',
  ].join(' ');
  obj(2, '<< /Type /Pages /Count $pages /Kids [$kids] >>');
  final ZLibCodec zip = ZLibCodec();
  for (int p = 0; p < pages; p++) {
    final int top = p * perPage;
    final int rows = (h - top) < perPage ? h - top : perPage;
    final Uint8List rgb = Uint8List(w * rows * 3);
    int i = top * w * 4, o = 0;
    for (int n = w * rows; n > 0; n--) {
      rgb[o++] = rgba[i];
      rgb[o++] = rgba[i + 1];
      rgb[o++] = rgba[i + 2];
      i += 4;
    }
    final List<int> data = zip.encode(rgb);
    final double dh = drawW * rows / w;
    final List<int> draw = latin1.encode(
      'q ${drawW.toStringAsFixed(2)} 0 0 ${dh.toStringAsFixed(2)} '
      '${margin.toStringAsFixed(2)} ${(pageH - margin - dh).toStringAsFixed(2)} cm /I Do Q',
    );
    final int id = 3 + p * 3;
    obj(
      id,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageW $pageH] /Contents ${id + 1} 0 R /Resources << /XObject << /I ${id + 2} 0 R >> >> >>',
    );
    obj(id + 1, '<< /Length ${draw.length} >>', draw);
    obj(
      id + 2,
      '<< /Type /XObject /Subtype /Image /Width $w /Height $rows /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${data.length} >>',
      data,
    );
  }
  final int xref = out.length;
  raw('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final int o in offsets) {
    raw('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  raw(
    'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return out.toBytes();
}
