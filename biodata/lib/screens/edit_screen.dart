import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/bio.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import 'home_screen.dart';
import 'page_screen.dart';

/// The form. Every change is saved at once, so nothing is lost when a call comes in.
class EditScreen extends StatefulWidget {
  final Desk desk;
  final Bio bio;
  const EditScreen({super.key, required this.desk, required this.bio});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _picker = ImagePicker();
  final _boxes = <String, TextEditingController>{};

  Bio get bio => widget.bio;
  Map<String, String> get _labels => labels[bio.lang]!;

  @override
  void initState() {
    super.initState();
    _recover();
  }

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _box(String key) => _boxes.putIfAbsent(key, () => TextEditingController(text: bio.values[key] ?? ''));

  void _set(String key, String value) {
    bio.values[key] = value;
    widget.desk.save();
  }

  void _fill(String key, String value) {
    _box(key).text = value;
    _set(key, value);
    setState(() {});
  }

  /// Android may close the app while the gallery is open; the photo is handed over on the next start.
  Future<void> _recover() async {
    try {
      final file = (await _picker.retrieveLostData()).file;
      if (file != null) widget.desk.setPhoto(bio, await file.readAsBytes());
      if (mounted) setState(() {});
    } catch (_) {
      // Nothing to recover.
    }
  }

  Future<void> _photo() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 900, maxHeight: 900, imageQuality: 88);
      if (file == null) return;
      widget.desk.setPhoto(bio, await file.readAsBytes());
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('photo: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('photoFail')), behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _date() async {
    final now = DateTime.now();
    // Marriage biodata is for adults only.
    final last = DateTime(now.year - 18, now.month, now.day);
    final start = bio.born;
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 90),
      lastDate: last,
      initialDate: start != null && start.isBefore(last) ? start : DateTime(now.year - 25),
      initialDatePickerMode: DatePickerMode.year,
      helpText: _labels['dob'],
    );
    if (d != null) _fill('dob', '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}');
  }

  Future<void> _height() async {
    final cm = bio.lang == 'id' || bio.lang == 'ar';
    final unit = bio.lang == 'ar' ? 'سم' : 'cm';
    final all = [
      if (cm)
        for (var c = 140; c <= 205; c++) '$c $unit'
      else
        for (var inch = 54; inch <= 81; inch++) '${inch ~/ 12}\'${inch % 12}" (${(inch * 2.54).round()} cm)',
    ];
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView.builder(
          controller: ScrollController(initialScrollOffset: 52.0 * all.length * .3),
          itemExtent: 52,
          itemCount: all.length,
          itemBuilder: (_, i) => ListTile(title: Text(all[i], textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)), onTap: () => Navigator.pop(sheet, all[i])),
        ),
      ),
    );
    if (v != null) _fill('height', v);
  }

  Future<void> _line(String section, [int? at]) async {
    final list = bio.extra.putIfAbsent(section, () => []);
    final got = await showDialog<Line>(context: context, builder: (_) => _LineDialog(at == null ? const Line('', '') : list[at]));
    if (got == null) return;
    setState(() {
      if (got.value.trim().isEmpty) {
        if (at != null) list.removeAt(at);
      } else if (at == null) {
        list.add(got);
      } else {
        list[at] = got;
      }
    });
    widget.desk.save();
  }

  void _open() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PageScreen(desk: widget.desk, bio: bio)));
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.desk.photo(bio);
    return Scaffold(
      backgroundColor: Pal.ground,
      appBar: AppBar(
        backgroundColor: Pal.green,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali'], fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
        title: Text(context.t('edit')),
      ),
      body: ListView(
        key: const Key('form'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          _card([
            Text(context.t('docLang'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Pal.ink)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final l in spoken)
                ChoiceChip(
                  key: Key('doc-$l'),
                  label: Text(Lang.names[l]!),
                  selected: bio.lang == l,
                  showCheckmark: false,
                  selectedColor: Pal.gold,
                  labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Pal.ink),
                  onSelected: (_) {
                    setState(() => bio.lang = l);
                    widget.desk.save();
                  },
                ),
            ]),
            const Divider(height: 26),
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 76,
                  height: 92,
                  child: photo == null
                      ? const ColoredBox(color: Color(0xFFE9E4D8), child: Icon(Icons.person_rounded, size: 46, color: Color(0xFFB5AD99)))
                      : Image.memory(photo, fit: BoxFit.cover, alignment: const Alignment(0, -.5), errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t('photo'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Pal.ink)),
                  Wrap(children: [
                    TextButton(key: const Key('photo'), onPressed: _photo, child: Text(context.t(photo == null ? 'addPhoto' : 'changePhoto'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    if (photo != null) TextButton(onPressed: () => setState(() => widget.desk.setPhoto(bio, null)), child: Text(context.t('removePhoto'))),
                  ]),
                ]),
              ),
            ]),
            SwitchListTile(
              key: const Key('bismillah'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('bismillah'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Pal.ink)),
              value: bio.bismillah,
              onChanged: (v) {
                setState(() => bio.bismillah = v);
                widget.desk.save();
              },
            ),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(8, 2, 8, 12), child: Text(context.t('leave'), style: const TextStyle(fontSize: 14.5, height: 1.5, color: Color(0xFF5B665F)))),
          for (final s in sections.keys) _section(s),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: FilledButton.icon(
            key: const Key('open-page'),
            style: FilledButton.styleFrom(backgroundColor: Pal.green, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(54)),
            onPressed: _open,
            icon: const Icon(Icons.description_rounded),
            label: Text(context.t('page')),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      );

  Widget _section(String s) {
    final extra = bio.extra[s] ?? const <Line>[];
    return _card([
      Text(_labels['s_$s']!, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Pal.green)),
      const SizedBox(height: 10),
      if (freeText.contains(s)) _field(s, null, lines: 5) else ...[
        for (final f in sections[s]!) _field(f, _labels[f]),
        for (var i = 0; i < extra.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(extra[i].label.isEmpty ? extra[i].value : extra[i].label, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: extra[i].label.isEmpty ? null : Text(extra[i].value),
            trailing: const Icon(Icons.edit_rounded, size: 20),
            onTap: () => _line(s, i),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(key: Key('add-$s'), onPressed: () => _line(s), icon: const Icon(Icons.add_rounded), label: Text(context.t('addLine'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ),
      ],
    ]);
  }

  Widget _field(String key, String? label, {int lines = 1}) {
    final picks = key == 'dob' || key == 'height';
    final ready = answers[bio.lang]![key] ?? const <String>[];
    final box = _box(key);
    if (key == 'dob') box.text = bio.shown('dob');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          key: Key('f-$key'),
          controller: box,
          readOnly: key == 'dob',
          minLines: lines,
          maxLines: lines == 1 ? 2 : 8,
          maxLength: lines == 1 ? null : 600,
          textInputAction: lines == 1 ? TextInputAction.next : TextInputAction.newline,
          keyboardType: key == 'phone' ? TextInputType.phone : (lines == 1 ? TextInputType.text : TextInputType.multiline),
          inputFormatters: [if (lines == 1) FilteringTextInputFormatter.singleLineFormatter],
          style: const TextStyle(fontSize: 16.5, height: 1.4),
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: const Color(0xFFF8F6F0),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            suffixIcon: picks ? IconButton(key: Key('pick-$key'), tooltip: context.t('pickDate'), icon: Icon(key == 'dob' ? Icons.calendar_month_rounded : Icons.height_rounded), onPressed: key == 'dob' ? _date : _height) : null,
          ),
          onTap: key == 'dob' ? _date : null,
          onChanged: (v) {
            final was = (bio.values[key] ?? '').isEmpty;
            _set(key, v);
            if (was != v.isEmpty) setState(() {});
          },
        ),
        if (ready.isNotEmpty && bio[key].isEmpty)
          SizedBox(
            height: 46,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final a in ready)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8, top: 6),
                  child: ActionChip(
                    key: Key('a-$key-${ready.indexOf(a)}'),
                    label: Text(a, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    backgroundColor: const Color(0xFFE7F0EC),
                    side: BorderSide.none,
                    onPressed: () => _fill(key, a),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _LineDialog extends StatefulWidget {
  final Line now;
  const _LineDialog(this.now);

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  late final _label = TextEditingController(text: widget.now.label);
  late final _value = TextEditingController(text: widget.now.value);

  @override
  void dispose() {
    _label.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('addLine'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(key: const Key('line-label'), controller: _label, maxLength: 40, decoration: InputDecoration(labelText: context.t('lineLabel'))),
            TextField(key: const Key('line-value'), controller: _value, maxLength: 160, maxLines: 3, minLines: 1, decoration: InputDecoration(labelText: context.t('lineValue'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          FilledButton(key: const Key('line-ok'), onPressed: () => Navigator.pop(context, Line(_label.text.trim(), _value.text.trim())), child: Text(context.t('ok'))),
        ],
      );
}
