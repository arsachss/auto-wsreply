/// Messaging apps the user can turn auto-reply on for (package name -> label).
const Map<String, String> supportedApps = {
  'com.whatsapp': 'WhatsApp',
  'com.whatsapp.w4b': 'WhatsApp Business',
  'org.telegram.messenger': 'Telegram',
  'com.facebook.orca': 'Messenger',
  'com.instagram.android': 'Instagram',
  'org.thoughtcrime.securesms': 'Signal',
  'com.google.android.apps.messaging': 'Google Messages (SMS)',
};

/// How a rule decides whether an incoming message matches.
const Map<String, String> matchTypes = {
  'contains': 'Contains',
  'exact': 'Exact match',
  'starts': 'Starts with',
  'all': 'Every message',
};

/// Who a rule applies to.
const Map<String, String> contactModes = {
  'any': 'Everyone',
  'only': 'Only these contacts',
  'except': 'Everyone except',
};

String appLabel(String pkg) => supportedApps[pkg] ?? pkg;

class ReplyRule {
  String id;
  bool enabled;
  String matchType;
  List<String> keywords;
  String reply;
  String contactMode;
  List<String> contacts; // names or phone numbers

  ReplyRule({
    required this.id,
    this.enabled = true,
    this.matchType = 'contains',
    List<String>? keywords,
    this.reply = '',
    this.contactMode = 'any',
    List<String>? contacts,
  })  : keywords = keywords ?? [],
        contacts = contacts ?? [];

  factory ReplyRule.newRule() =>
      ReplyRule(id: DateTime.now().microsecondsSinceEpoch.toString());

  factory ReplyRule.fromJson(Map<String, dynamic> j) => ReplyRule(
        id: j['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
        enabled: j['enabled'] as bool? ?? true,
        matchType: j['matchType'] as String? ?? 'contains',
        keywords: (j['keywords'] as List?)?.map((e) => e.toString()).toList() ?? [],
        reply: j['reply'] as String? ?? '',
        contactMode: j['contactMode'] as String? ?? 'any',
        contacts: (j['contacts'] as List?)?.map((e) => e.toString()).toList() ?? [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'enabled': enabled,
        'matchType': matchType,
        'keywords': keywords,
        'reply': reply,
        'contactMode': contactMode,
        'contacts': contacts,
      };

  ReplyRule copy() => ReplyRule.fromJson(toJson());

  String get summary {
    final what = matchType == 'all'
        ? 'Every message'
        : '${matchTypes[matchType] ?? matchType}: ${keywords.join(', ')}';
    if (contactMode == 'only' && contacts.isNotEmpty) {
      return '$what · only ${contacts.join(', ')}';
    }
    if (contactMode == 'except' && contacts.isNotEmpty) {
      return '$what · except ${contacts.join(', ')}';
    }
    return what;
  }
}

class AppConfig {
  bool enabled;
  Set<String> apps;
  bool replyToGroups;
  bool defaultReplyEnabled;
  String defaultReply;
  int delaySeconds;
  int cooldownMinutes;
  List<ReplyRule> rules;

  AppConfig({
    this.enabled = false,
    Set<String>? apps,
    this.replyToGroups = false,
    this.defaultReplyEnabled = true,
    this.defaultReply =
        "Hi {name}, I'm busy right now and will get back to you soon.",
    this.delaySeconds = 0,
    this.cooldownMinutes = 15,
    List<ReplyRule>? rules,
  })  : apps = apps ?? {'com.whatsapp', 'com.whatsapp.w4b'},
        rules = rules ?? [];

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        enabled: j['enabled'] as bool? ?? false,
        apps: (j['apps'] as List?)?.map((e) => e.toString()).toSet(),
        replyToGroups: j['replyToGroups'] as bool? ?? false,
        defaultReplyEnabled: j['defaultReplyEnabled'] as bool? ?? true,
        defaultReply: j['defaultReply'] as String? ?? '',
        delaySeconds: (j['delaySeconds'] as num?)?.toInt() ?? 0,
        cooldownMinutes: (j['cooldownMinutes'] as num?)?.toInt() ?? 15,
        rules: (j['rules'] as List?)
            ?.map((e) => ReplyRule.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'apps': apps.toList(),
        'replyToGroups': replyToGroups,
        'defaultReplyEnabled': defaultReplyEnabled,
        'defaultReply': defaultReply,
        'delaySeconds': delaySeconds,
        'cooldownMinutes': cooldownMinutes,
        'rules': rules.map((r) => r.toJson()).toList(),
      };
}

class LogEntry {
  final DateTime time;
  final String app;
  final String sender;
  final String message;
  final String reply;
  final String rule;
  final String status;

  LogEntry({
    required this.time,
    required this.app,
    required this.sender,
    required this.message,
    required this.reply,
    required this.rule,
    required this.status,
  });

  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(
        time: DateTime.fromMillisecondsSinceEpoch((j['time'] as num?)?.toInt() ?? 0),
        app: j['app'] as String? ?? '',
        sender: j['sender'] as String? ?? '',
        message: j['message'] as String? ?? '',
        reply: j['reply'] as String? ?? '',
        rule: j['rule'] as String? ?? '',
        status: j['status'] as String? ?? 'sent',
      );
}
