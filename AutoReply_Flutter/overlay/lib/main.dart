import 'package:flutter/material.dart';

import 'models.dart';
import 'native_bridge.dart';
import 'rule_editor.dart';

void main() => runApp(const AutoReplyApp());

class AutoReplyApp extends StatelessWidget {
  const AutoReplyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF25D366);
    return MaterialApp(
      title: 'Auto Reply',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  AppConfig? _config;
  bool _hasPermission = false;
  List<LogEntry> _log = [];
  int _tab = 0;
  final _defaultReplyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _defaultReplyCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the permission screen, or after replies were sent.
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _load() async {
    final cfg = await NativeBridge.loadConfig();
    final perm = await NativeBridge.hasPermission();
    final log = await NativeBridge.loadLog();
    if (!mounted) return;
    setState(() {
      _config = cfg;
      _hasPermission = perm;
      _log = log;
      _defaultReplyCtrl.text = cfg.defaultReply;
    });
  }

  Future<void> _refreshStatus() async {
    final perm = await NativeBridge.hasPermission();
    final log = await NativeBridge.loadLog();
    if (!mounted) return;
    setState(() {
      _hasPermission = perm;
      _log = log;
    });
  }

  void _update(void Function(AppConfig c) change) {
    final c = _config;
    if (c == null) return;
    setState(() => change(c));
    NativeBridge.saveConfig(c);
  }

  @override
  Widget build(BuildContext context) {
    if (_config == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    const titles = ['Auto Reply', 'Reply rules', 'Reply log'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          if (_tab == 2 && _log.isNotEmpty)
            IconButton(
              tooltip: 'Clear log',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _clearLog,
            ),
        ],
      ),
      body: switch (_tab) {
        0 => _buildHome(),
        1 => _buildRules(),
        _ => _buildLog(),
      },
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              onPressed: _addRule,
              icon: const Icon(Icons.add),
              label: const Text('Add rule'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2) _refreshStatus();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.rule_outlined), selectedIcon: Icon(Icons.rule), label: 'Rules'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Log'),
        ],
      ),
    );
  }

  // ---------------- Home tab ----------------

  Widget _buildHome() {
    final c = _config!;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (!_hasPermission)
          Card(
            margin: const EdgeInsets.all(16),
            color: scheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Notification access needed',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                      'Auto Reply reads incoming message notifications and answers '
                      'them with the notification\'s Reply button. Turn on access '
                      'for "Auto Reply" on the next screen.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: NativeBridge.openPermissionSettings,
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Grant access'),
                  ),
                ],
              ),
            ),
          ),
        Card(
          margin: EdgeInsets.fromLTRB(16, _hasPermission ? 16 : 0, 16, 0),
          child: SwitchListTile(
            title: Text('Auto reply', style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text(c.enabled ? 'On — replying to new messages' : 'Off'),
            value: c.enabled,
            onChanged: (v) => _update((c) => c.enabled = v),
          ),
        ),
        _section('Default reply'),
        SwitchListTile(
          title: const Text('Reply when no rule matches'),
          value: c.defaultReplyEnabled,
          onChanged: (v) => _update((c) => c.defaultReplyEnabled = v),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _defaultReplyCtrl,
            enabled: c.defaultReplyEnabled,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              helperText: "Use {name} for the sender's name",
            ),
            onChanged: (v) => _update((c) => c.defaultReply = v),
          ),
        ),
        _section('Reply in these apps'),
        for (final e in supportedApps.entries)
          CheckboxListTile(
            title: Text(e.value),
            value: c.apps.contains(e.key),
            onChanged: (v) => _update((c) {
              if (v == true) {
                c.apps.add(e.key);
              } else {
                c.apps.remove(e.key);
              }
            }),
          ),
        _section('Options'),
        SwitchListTile(
          title: const Text('Reply in group chats'),
          value: c.replyToGroups,
          onChanged: (v) => _update((c) => c.replyToGroups = v),
        ),
        ListTile(
          title: const Text('Reply delay'),
          subtitle: const Text('Wait before sending'),
          trailing: _intDropdown(
            value: c.delaySeconds,
            options: const [0, 2, 5, 10, 30, 60],
            label: (s) => s == 0 ? 'None' : '$s sec',
            onChanged: (v) => _update((c) => c.delaySeconds = v),
          ),
        ),
        ListTile(
          title: const Text('Reply once per contact'),
          subtitle: const Text('Avoids spamming the same person'),
          trailing: _intDropdown(
            value: c.cooldownMinutes,
            options: const [0, 1, 5, 15, 30, 60, 180, 720, 1440],
            label: (m) => m == 0
                ? 'Every message'
                : m < 60
                    ? 'every $m min'
                    : 'every ${m ~/ 60} h',
            onChanged: (v) => _update((c) => c.cooldownMinutes = v),
          ),
        ),
      ],
    );
  }

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  Widget _intDropdown({
    required int value,
    required List<int> options,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
  }) {
    final all = {...options, value}.toList()..sort();
    return DropdownButton<int>(
      value: value,
      underline: const SizedBox.shrink(),
      items: all.map((o) => DropdownMenuItem(value: o, child: Text(label(o)))).toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  // ---------------- Rules tab ----------------

  Widget _buildRules() {
    final rules = _config!.rules;
    if (rules.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No rules yet.\n\nAdd a rule to send a specific reply when a message '
            'contains certain words — for example, reply with your prices when '
            'someone asks "how much".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      header: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Rules are checked top to bottom and the first match wins. '
          'Long-press a rule to reorder it.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      itemCount: rules.length,
      onReorder: (oldIndex, newIndex) => _update((c) {
        final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
        final r = c.rules.removeAt(oldIndex);
        c.rules.insert(target, r);
      }),
      itemBuilder: (ctx, i) {
        final r = rules[i];
        return ListTile(
          key: ValueKey(r.id),
          title: Text(r.summary, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(r.reply, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: Switch(
            value: r.enabled,
            onChanged: (v) => _update((_) => r.enabled = v),
          ),
          onTap: () => _editRule(i),
        );
      },
    );
  }

  Future<void> _addRule() async {
    final res = await Navigator.push<RuleEditorResult>(
      context,
      MaterialPageRoute(builder: (_) => RuleEditorPage(rule: ReplyRule.newRule())),
    );
    final rule = res?.rule;
    if (rule != null) _update((c) => c.rules.add(rule));
  }

  Future<void> _editRule(int i) async {
    final res = await Navigator.push<RuleEditorResult>(
      context,
      MaterialPageRoute(
        builder: (_) => RuleEditorPage(rule: _config!.rules[i].copy(), isNew: false),
      ),
    );
    if (res == null) return;
    _update((c) {
      if (res.deleted) {
        c.rules.removeAt(i);
      } else if (res.rule != null) {
        c.rules[i] = res.rule!;
      }
    });
  }

  // ---------------- Log tab ----------------

  Widget _buildLog() {
    if (_log.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshStatus,
        child: ListView(
          children: const [
            SizedBox(height: 120),
            Center(child: Text('No replies sent yet.')),
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _refreshStatus,
      child: ListView.separated(
        itemCount: _log.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (ctx, i) {
          final e = _log[i];
          final ok = e.status == 'sent';
          return ListTile(
            leading: Icon(ok ? Icons.check_circle_outline : Icons.error_outline,
                color: ok ? scheme.primary : scheme.error),
            title: Text('${e.sender} · ${appLabel(e.app)}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('"${e.message}"\n↳ ${e.reply}',
                maxLines: 4, overflow: TextOverflow.ellipsis),
            isThreeLine: true,
            trailing: Text(_fmtTime(e.time), style: Theme.of(context).textTheme.bodySmall),
          );
        },
      ),
    );
  }

  Future<void> _clearLog() async {
    await NativeBridge.clearLog();
    if (mounted) setState(() => _log = []);
  }

  String _fmtTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now();
    final hm = '${two(t.hour)}:${two(t.minute)}';
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? hm : '${t.day}/${t.month}\n$hm';
  }
}
