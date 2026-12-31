import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../l10n/strings.dart';
import '../paper/paper.dart';
import '../services/documents.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';

Documents documentsOf(BuildContext context) => Documents(messagesOf(context), shopInfo: context.read<AppState>().shopInfo);

/// The invoice or receipt of [e].
Future<void> openInvoice(BuildContext context, Customer c, Entry e) async {
  final db = context.read<Ledger>().db;
  final docs = documentsOf(context);
  final nav = Navigator.of(context);
  final doc = docs.invoice(c, e, after: await db.balanceAfter(e));
  await nav.push(MaterialPageRoute(builder: (_) => PaperScreen(doc)));
}

Future<void> openStatement(BuildContext context, Customer c) async {
  final db = context.read<Ledger>().db;
  final docs = documentsOf(context);
  final nav = Navigator.of(context);
  final totals = await db.customerTotals(c.id);
  final entries = await db.allEntries(c.id, limit: Documents.maxStatement);
  final doc = docs.statement(c, entries, totals: totals, total: await db.countEntries(c.id));
  await nav.push(MaterialPageRoute(builder: (_) => PaperScreen(doc)));
}

/// Shows a document and shares it as a PDF or, when it is one page, as a picture.
class PaperScreen extends StatefulWidget {
  final PaperDoc doc;
  const PaperScreen(this.doc, {super.key});

  @override
  State<PaperScreen> createState() => _PaperScreenState();
}

class _PaperScreenState extends State<PaperScreen> {
  bool _busy = false;

  Future<void> _share({required bool pdf}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final lang = context.read<AppState>().lang;
    try {
      final doc = widget.doc;
      final bytes = pdf ? await doc.pdf() : await doc.png(0);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, '${docFileName(doc.title)}.${pdf ? 'pdf' : 'png'}'));
      await file.writeAsBytes(bytes, flush: true);
      final r = await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: pdf ? 'application/pdf' : 'image/png')], title: doc.title));
      if (r.status != ShareResultStatus.dismissed) await StorePrompts.success();
    } catch (e) {
      debugPrint('document: $e');
      toast(tx(lang, 'doc_failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.doc.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: PaperPreview(widget.doc),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: _busy
                ? SizedBox(
                    height: 52,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6)),
                      const SizedBox(width: 12),
                      Flexible(child: Text(context.t('doc_working'))),
                    ]),
                  )
                : Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('send-pdf'),
                        onPressed: () => _share(pdf: true),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: FittedBox(child: Text(context.t('doc_pdf'))),
                      ),
                    ),
                    if (widget.doc.pageCount == 1) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('send-picture'),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
                          onPressed: () => _share(pdf: false),
                          icon: const Icon(Icons.image_outlined),
                          label: FittedBox(child: Text(context.t('doc_image'))),
                        ),
                      ),
                    ],
                  ]),
          ),
        ),
      );
}

/// "WhatsApp message" or "PDF or picture"; runs the choice after the sheet closes.
Future<void> chooseHowToSend(BuildContext context, {required VoidCallback text, required VoidCallback document}) async {
  final r = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tx(c.read<AppState>().lang, 'send_title'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        ),
        for (final (i, icon, k) in [(0, Icons.chat_rounded, 'send_text'), (1, Icons.picture_as_pdf_rounded, 'send_doc')])
          ListTile(
            key: Key(k),
            leading: Icon(icon, color: i == 0 ? const Color(0xFF1E8A57) : null),
            title: Text(c.tr(k), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(c.tr('${k}_help')),
            onTap: () => Navigator.pop(c, i),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (r == 0) text();
  if (r == 1) document();
}
