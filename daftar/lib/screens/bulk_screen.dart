import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/phone.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import 'round_screen.dart';

const _whatsappGreen = Color(0xFF1E8A57);

/// WhatsApp to many customers: each one's own balance, or the same message to everybody.
///
/// WhatsApp does not let other apps send by themselves, and blocks numbers that try. So the owner always
/// presses send in WhatsApp: once for a whole broadcast list, or once per customer with the next one opening by itself.
class BulkScreen extends StatelessWidget {
  final bool lateOnly;
  const BulkScreen({super.key, this.lateOnly = false});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(context.t('bulk')),
            bottom: TabBar(tabs: [
              Tab(key: const Key('tab-remind'), text: context.t('bulk_remind')),
              Tab(key: const Key('tab-all'), text: context.t('bulk_all')),
            ]),
          ),
          body: TabBarView(children: [_Reminders(lateOnly: lateOnly), const _OneMessage()]),
        ),
      );
}

class _Reminders extends StatefulWidget {
  final bool lateOnly;
  const _Reminders({required this.lateOnly});

  @override
  State<_Reminders> createState() => _RemindersState();
}

class _RemindersState extends State<_Reminders> with AutomaticKeepAliveClientMixin {
  /// Enough for any shop; the list itself is built lazily.
  static const _max = 2000;

  List<Customer>? _owing;
  int _noPhone = 0;
  late bool _late = widget.lateOnly;
  final _picked = <int>{};
  int _seen = -1;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = Provider.of<Ledger>(context).revision;
    if (rev != _seen) {
      _seen = rev;
      _load();
    }
  }

  Future<void> _load() async {
    final db = context.read<Ledger>().db;
    final dial = context.read<AppState>().country.dial;
    final all = await db.customers(filter: CustomerFilter.owing, sort: CustomerSort.highest, limit: _max);
    if (!mounted) return;
    final list = all.where((c) => waNumber(c.phone, dial) != null).toList();
    setState(() {
      _noPhone = all.length - list.length;
      _owing = list;
      _pickAll();
    });
  }

  List<Customer> get _shown {
    final now = DateTime.now();
    return [
      for (final c in _owing ?? const <Customer>[])
        if (!_late || c.overdue(now)) c,
    ];
  }

  /// Everyone shown except those already reminded today.
  void _pickAll() {
    final now = DateTime.now();
    _picked
      ..clear()
      ..addAll([
        for (final c in _shown)
          if (!c.remindedOn(now)) c.id,
      ]);
  }

  Future<void> _start() async {
    final msgs = messagesOf(context);
    final ledger = context.read<Ledger>();
    final people = _shown.where((c) => _picked.contains(c.id)).toList();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RoundScreen(customers: people, message: msgs.reminder, onOpened: (c) => ledger.db.markReminded(c.id)),
    ));
    await _load();
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final owing = _owing;
    if (owing == null) return const SizedBox.shrink();
    final hint = Theme.of(context).hintColor;
    if (owing.isEmpty) return _Note(context.t('bulk_none'));
    final now = DateTime.now();
    final late = owing.where((c) => c.overdue(now)).length;
    final shown = _shown;
    final n = shown.where((c) => _picked.contains(c.id)).length;
    return Column(children: [
      Expanded(
        child: ListView.builder(
          key: const Key('bulk-list'),
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: shown.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('bulk_remind_help'), style: TextStyle(fontSize: 13.5, height: 1.6, color: hint)),
                  if (_noPhone > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(context.tr('bulk_no_phone', {'n': _noPhone}), style: TextStyle(fontSize: 12.5, color: hint)),
                    ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    for (final (v, k, count) in [(false, 'bulk_owing', owing.length), (true, 'bulk_late', late)])
                      ChoiceChip(
                        key: Key(k),
                        label: Text(context.tr(k, {'n': count})),
                        selected: _late == v,
                        onSelected: (_) => setState(() {
                          _late = v;
                          _pickAll();
                        }),
                      ),
                    TextButton(
                      key: const Key('bulk-select-all'),
                      onPressed: () => setState(() => _picked.addAll(shown.map((c) => c.id))),
                      child: Text(context.tr('bulk_select_all')),
                    ),
                  ]),
                ]),
              );
            }
            final c = shown[i - 1];
            final done = c.remindedOn(now);
            return CheckboxListTile(
              key: Key('pick-${c.id}'),
              value: _picked.contains(c.id),
              onChanged: (v) => setState(() => v == true ? _picked.add(c.id) : _picked.remove(c.id)),
              title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text.rich(
                TextSpan(children: [
                  TextSpan(text: messagesOf(context).owedText(c), style: TextStyle(color: AppColors.debt(context), fontWeight: FontWeight.w700)),
                  if (done) TextSpan(text: '  •  ${context.tr('bulk_today')}', style: TextStyle(color: AppColors.pay(context))),
                ]),
              ),
              secondary: Avatar(c.name),
            );
          },
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('bulk-start'),
              style: FilledButton.styleFrom(backgroundColor: _whatsappGreen, foregroundColor: Colors.white),
              onPressed: n == 0 ? null : _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(context.t('bulk_start', {'n': n})),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _OneMessage extends StatefulWidget {
  const _OneMessage();

  @override
  State<_OneMessage> createState() => _OneMessageState();
}

class _OneMessageState extends State<_OneMessage> with AutomaticKeepAliveClientMixin {
  late final _text = TextEditingController(text: context.read<AppState>().bulkText);
  List<Customer>? _people;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final dial = context.read<AppState>().country.dial;
    final all = await context.read<Ledger>().db.customersWithPhone();
    if (mounted) setState(() => _people = all.where((c) => waNumber(c.phone, dial) != null).toList());
  }

  bool _ready() {
    if (_text.text.trim().isNotEmpty) return true;
    setState(() => _error = context.tr('bulk_msg_empty'));
    return false;
  }

  Future<void> _saveContacts() async {
    final app = context.read<AppState>();
    final people = _people!;
    try {
      final path = await Phone.writeContacts(people, (c) => '+${waNumber(c.phone, app.country.dial)}');
      if (await Phone.openContacts(path)) return;
      toast(tx(app.lang, 'bulk_saved'));
      await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'text/x-vcard')]));
    } catch (e) {
      debugPrint('contacts: $e');
      toast(tx(app.lang, 'open_failed'));
    }
  }

  /// The WhatsApp to use: the only one installed, or the owner's pick when there are two.
  Future<String?> _whatsapp() async {
    final apps = await Phone.whatsapps();
    if (!mounted) return null;
    if (apps.isEmpty) {
      toast(context.tr('wa_missing'));
      return null;
    }
    if (apps.length == 1) return apps.first;
    return showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(title: Text(c.tr('wa_which')), children: [
        for (final (id, name) in const [('com.whatsapp.w4b', 'WhatsApp Business'), ('com.whatsapp', 'WhatsApp')])
          SimpleDialogOption(onPressed: () => Navigator.pop(c, id), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(name))),
      ]),
    );
  }

  Future<void> _openWhatsapp() async {
    final app = await _whatsapp();
    if (app != null) await Phone.openApp(app);
  }

  Future<void> _sendList() async {
    if (!_ready()) return;
    final text = _text.text.trim();
    final app = await _whatsapp();
    if (app == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!await Phone.sendTo(app, text)) await Phone.openApp(app);
    StorePrompts.success();
  }

  Future<void> _sendEach() async {
    if (!_ready()) return;
    final msgs = messagesOf(context);
    final text = _text.text;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RoundScreen(customers: _people!, message: (c) => msgs.personal(text, c)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final people = _people;
    if (people == null) return const SizedBox.shrink();
    if (people.isEmpty) return _Note(context.t('bulk_none_phone'));
    final hint = Theme.of(context).hintColor;
    return ListView(
      key: const Key('one-message'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        TextField(
          key: const Key('bulk-text'),
          controller: _text,
          minLines: 3,
          maxLines: 7,
          maxLength: 700,
          onChanged: (v) {
            context.read<AppState>().setBulkText(v);
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            labelText: context.t('bulk_msg'),
            hintText: context.t('bulk_msg_hint'),
            errorText: _error,
            counterText: '',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('send-list'),
          style: FilledButton.styleFrom(backgroundColor: _whatsappGreen, foregroundColor: Colors.white),
          onPressed: _sendList,
          icon: const Icon(Icons.campaign_rounded),
          label: Text(context.t('bulk_send_list'), textAlign: TextAlign.center),
        ),
        const SizedBox(height: 6),
        Text(context.t('bulk_send_list_help'), style: TextStyle(fontSize: 13, height: 1.6, color: hint)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('send-each'),
          onPressed: _sendEach,
          icon: const Icon(Icons.chat_rounded, color: _whatsappGreen),
          label: Text(context.t('bulk_send_each', {'n': people.length}), textAlign: TextAlign.center),
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(context.t('bulk_once'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              ),
              _Step(
                key: const Key('save-contacts'),
                n: 1,
                title: context.t('bulk_step1'),
                help: context.t('bulk_step1_help', {'n': people.length}),
                icon: Icons.person_add_alt_1_rounded,
                onTap: _saveContacts,
              ),
              _Step(
                key: const Key('open-whatsapp'),
                n: 2,
                title: context.t('bulk_step2'),
                help: context.t('bulk_step2_help'),
                icon: Icons.open_in_new_rounded,
                onTap: _openWhatsapp,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Text(context.t('bulk_rule'), style: TextStyle(fontSize: 12.5, height: 1.65, color: hint)),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String title;
  final String help;
  final IconData icon;
  final VoidCallback onTap;
  const _Step({super.key, required this.n, required this.title, required this.help, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: _whatsappGreen.withValues(alpha: .14),
          child: Text('$n', style: const TextStyle(color: _whatsappGreen, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(help, style: const TextStyle(height: 1.5)),
        trailing: Icon(icon, size: 20),
      );
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, height: 1.6)),
        ),
      );
}
