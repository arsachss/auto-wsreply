import 'package:flutter/material.dart';

import 'models.dart';

class RuleEditorResult {
  final ReplyRule? rule;
  final bool deleted;
  const RuleEditorResult({this.rule, this.deleted = false});
}

class RuleEditorPage extends StatefulWidget {
  final ReplyRule rule;
  final bool isNew;
  const RuleEditorPage({super.key, required this.rule, this.isNew = true});

  @override
  State<RuleEditorPage> createState() => _RuleEditorPageState();
}

class _RuleEditorPageState extends State<RuleEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late String _matchType;
  late String _contactMode;
  late final TextEditingController _keywords;
  late final TextEditingController _contacts;
  late final TextEditingController _reply;

  @override
  void initState() {
    super.initState();
    _matchType = widget.rule.matchType;
    _contactMode = widget.rule.contactMode;
    _keywords = TextEditingController(text: widget.rule.keywords.join(', '));
    _contacts = TextEditingController(text: widget.rule.contacts.join(', '));
    _reply = TextEditingController(text: widget.rule.reply);
  }

  @override
  void dispose() {
    _keywords.dispose();
    _contacts.dispose();
    _reply.dispose();
    super.dispose();
  }

  List<String> _parseKeywords(String? v) => (v ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(
      context,
      RuleEditorResult(
        rule: ReplyRule(
          id: widget.rule.id,
          enabled: widget.rule.enabled,
          matchType: _matchType,
          keywords: _matchType == 'all' ? [] : _parseKeywords(_keywords.text),
          reply: _reply.text.trim(),
          contactMode: _contactMode,
          contacts: _contactMode == 'any' ? [] : _parseKeywords(_contacts.text),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this rule?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context, const RuleEditorResult(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'New rule' : 'Edit rule'),
        actions: [
          if (!widget.isNew)
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: _confirmDelete),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('When the message…', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: matchTypes.entries
                  .map((e) => ChoiceChip(
                        label: Text(e.value),
                        selected: _matchType == e.key,
                        onSelected: (_) => setState(() => _matchType = e.key),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 20),
            if (_matchType != 'all') ...[
              TextFormField(
                controller: _keywords,
                decoration: const InputDecoration(
                  labelText: 'Keywords',
                  helperText: 'Separate with commas, e.g. price, cost, how much',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    _parseKeywords(v).isEmpty ? 'Add at least one keyword' : null,
              ),
              const SizedBox(height: 20),
            ],
            Text('From…', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: contactModes.entries
                  .map((e) => ChoiceChip(
                        label: Text(e.value),
                        selected: _contactMode == e.key,
                        onSelected: (_) => setState(() => _contactMode = e.key),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            if (_contactMode != 'any') ...[
              TextFormField(
                controller: _contacts,
                decoration: const InputDecoration(
                  labelText: 'Names or phone numbers',
                  helperText: 'Separate with commas, e.g. Ali, 0123456789\n'
                      'Saved contacts: type the name exactly as saved in your phone',
                  helperMaxLines: 3,
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    _parseKeywords(v).isEmpty ? 'Add at least one name or number' : null,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            TextFormField(
              controller: _reply,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Reply with',
                helperText: "Use {name} for the sender's name",
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Reply cannot be empty' : null,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Save rule'),
            ),
          ],
        ),
      ),
    );
  }
}
