import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../services/voice.dart';
import 'common.dart';
import 'setup_screen.dart';
import 'today_screen.dart';
import 'topic_screen.dart';

class HomeScreen extends StatefulWidget {
  final Talk talk;
  final Voice voice;
  const HomeScreen({super.key, required this.talk, required this.voice});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  Talk get talk => widget.talk;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _go(Widget screen) async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final found = talk.find(query);
    final topics = talk.topics.where((t) => t.id != 'answers').toList();
    return Scaffold(
      backgroundColor: Pal.ground,
      body: CustomScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, slivers: [
        SliverToBoxAdapter(child: _top(context)),
        if (query.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          if (found.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(30), child: Text(context.t('nothing'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5)))),
          SliverList.builder(itemCount: found.length, itemBuilder: (_, i) => PhraseTile(talk: talk, voice: widget.voice, phrase: found[i])),
        ] else ...[
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard())),
          SliverToBoxAdapter(child: _today(context)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 140, mainAxisExtent: 128, crossAxisSpacing: 10, mainAxisSpacing: 10),
              itemCount: topics.length,
              itemBuilder: (_, i) => _topic(topics[i]),
            ),
          ),
          if (talk.saved.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(22, 14, 22, 12), child: Text(context.t('saved'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Pal.ink))),
            ),
            SliverList.builder(itemCount: talk.saved.length, itemBuilder: (_, i) => PhraseTile(talk: talk, voice: widget.voice, phrase: talk[talk.saved[i]])),
          ],
        ],
        SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
      ]),
    );
  }

  Widget _top(BuildContext context) => Container(
        padding: EdgeInsetsDirectional.fromSTEB(18, MediaQuery.paddingOf(context).top + 4, 18, 18),
        decoration: const BoxDecoration(color: Pal.orange, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(context.t('app'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, height: 1.6, fontWeight: FontWeight.w800, color: Colors.white))),
            IconButton(
              key: const Key('settings'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              onPressed: () => showKitSettings(context, about: context.t('about')),
              icon: const Icon(Icons.settings_rounded, color: Colors.white),
            ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: _side(const Key('pair-mine'), Lang.names[talk.mine]!, Pal.sun)),
            IconButton(key: const Key('swap'), tooltip: context.t('theirs'), onPressed: talk.swap, icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 32)),
            Expanded(child: _side(const Key('pair-theirs'), Lang.names[talk.theirs]!, const Color(0xFFBFE4EA))),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 16.5),
            decoration: InputDecoration(
              hintText: context.t('search'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty ? null : IconButton(key: const Key('search-clear'), onPressed: () => setState(_search.clear), icon: const Icon(Icons.close_rounded)),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
        ]),
      );

  Widget _side(Key key, String name, Color color) => Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(16),
          onTap: () => _go(SetupScreen(talk: talk)),
          child: SizedBox(
            height: 50,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.ink))),
              ),
            ),
          ),
        ),
      );

  Widget _today(BuildContext context) {
    final done = talk.today.values.where((v) => v).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Material(
        color: Pal.teal,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: const Key('today'),
          borderRadius: BorderRadius.circular(20),
          onTap: () => _go(TodayScreen(talk: talk, voice: widget.voice)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(children: [
              const Icon(Icons.checklist_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 14),
              Expanded(child: Text(context.t('today'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white))),
              Text('$done / ${talk.today.length}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.sun)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _topic(Topic t) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('topic-${t.id}'),
          onTap: () => _go(TopicScreen(talk: talk, voice: widget.voice, topic: t)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
            child: Column(children: [
              Picture(t.picture, size: 56),
              Expanded(
                child: Center(
                  child: Text(context.t('c_${t.id}'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700, color: Pal.ink)),
                ),
              ),
            ]),
          ),
        ),
      );
}
