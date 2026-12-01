import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

// Secure doctor ↔ patient messaging (front-end demo).
//
// Messages go through sending → sent → delivered → read, the patient "types"
// and a reply arrives a few seconds later, so the screen behaves like a real
// chat. Replace ChatNotifier.send with the backend call when it exists.

enum MsgFrom { doctor, patient, system }

enum MsgStatus { sending, sent, delivered, read }

/// text · shared sleep summary · visit proposal · data request · care plan
enum MsgKind { text, report, visit, request, plan }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.from,
    required this.time,
    this.text = '',
    this.kind = MsgKind.text,
    this.status = MsgStatus.read,
    this.meta = const {},
  });

  final String id;
  final MsgFrom from;
  final DateTime time;
  final String text;
  final MsgKind kind;
  final MsgStatus status;
  final Map<String, String> meta;

  ChatMessage withStatus(MsgStatus s) =>
      ChatMessage(id: id, from: from, time: time, text: text, kind: kind, status: s, meta: meta);

  /// One-line preview for the inbox.
  String get preview => switch (kind) {
        MsgKind.report => '📊 Sleep summary · ${meta['nights'] ?? '14'} nights',
        MsgKind.visit => '📅 Visit proposal',
        MsgKind.request => '📝 ${meta['what'] ?? 'Data request'}',
        MsgKind.plan => '✅ Care plan',
        MsgKind.text => text,
      };
}

class ChatThread {
  const ChatThread({this.messages = const [], this.unread = 0, this.typing = false});

  final List<ChatMessage> messages; // oldest first
  final int unread;
  final bool typing;

  ChatMessage? get last => messages.isEmpty ? null : messages.last;

  ChatThread copyWith({List<ChatMessage>? messages, int? unread, bool? typing}) => ChatThread(
        messages: messages ?? this.messages,
        unread: unread ?? this.unread,
        typing: typing ?? this.typing,
      );
}

/// Minutes since each patient was last active in the app (< 5 = online).
const kLastSeenMinutes = <String, int>{
  'omar': 2,
  'sara': 95,
  'lina': 40,
  'youssef': 300,
  'nadia': 1,
  'mariam': 3100,
  'hany': 180,
};

bool isOnline(String patientId) => (kLastSeenMinutes[patientId] ?? 9999) < 5;

String lastSeenLabel(String patientId) {
  final m = kLastSeenMinutes[patientId] ?? 9999;
  if (m < 5) return 'Online';
  if (m < 60) return 'Last seen $m min ago';
  if (m < 1440) return 'Last seen ${m ~/ 60} h ago';
  return 'Last seen ${m ~/ 1440} d ago';
}

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

int _daysBefore(DateTime t) {
  final now = DateTime.now();
  final a = DateTime(now.year, now.month, now.day);
  final b = DateTime(t.year, t.month, t.day);
  return (a.difference(b).inHours / 24).round();
}

/// "14:05" today, "Yesterday", "Tue", or "3 Nov".
String chatTime(DateTime t) {
  final d = _daysBefore(t);
  if (d <= 0) return _hhmm(t);
  if (d == 1) return 'Yesterday';
  if (d < 7) return _wd[t.weekday - 1];
  return '${t.day} ${_mo[t.month - 1]}';
}

/// Separator label between days in a conversation.
String chatDay(DateTime t) {
  final d = _daysBefore(t);
  if (d <= 0) return 'Today';
  if (d == 1) return 'Yesterday';
  return '${_wd[t.weekday - 1]}, ${t.day} ${_mo[t.month - 1]}';
}

String chatClock(DateTime t) => _hhmm(t);

/// Ready-made doctor messages shown above the keyboard.
const kQuickReplies = [
  'How did you sleep last night?',
  'Please keep using the mattress every night.',
  'Your recent nights look better 👏',
  'Please book a visit this week.',
  'Any side effects from the medication?',
];

final chatProvider = NotifierProvider<ChatNotifier, Map<String, ChatThread>>(ChatNotifier.new);

/// Total unread patient messages.
final unreadMessagesProvider = Provider<int>(
  (ref) => ref.watch(chatProvider).values.fold<int>(0, (a, t) => a + t.unread),
);

class ChatNotifier extends Notifier<Map<String, ChatThread>> {
  final _timers = <Timer>[];
  var _seq = 0;

  @override
  Map<String, ChatThread> build() {
    ref.onDispose(() {
      for (final t in _timers) {
        t.cancel();
      }
    });
    return _seed();
  }

  void send(String patientId, {String text = '', MsgKind kind = MsgKind.text, Map<String, String> meta = const {}}) {
    final id = 'm${DateTime.now().microsecondsSinceEpoch}-${_seq++}';
    final msg = ChatMessage(
      id: id,
      from: MsgFrom.doctor,
      time: DateTime.now(),
      text: text,
      kind: kind,
      status: MsgStatus.sending,
      meta: meta,
    );
    _update(patientId, (t) => t.copyWith(messages: [...t.messages, msg]));

    _later(350, () => _setStatus(patientId, id, MsgStatus.sent));
    _later(900, () => _setStatus(patientId, id, MsgStatus.delivered));
    _later(1800, () {
      _setStatus(patientId, id, MsgStatus.read);
      _update(patientId, (t) => t.copyWith(typing: true));
    });
    _later(3800, () {
      final count = (state[patientId]?.messages ?? const <ChatMessage>[]).where((m) => m.from == MsgFrom.patient).length;
      final reply = ChatMessage(
        id: '$id-r',
        from: MsgFrom.patient,
        time: DateTime.now(),
        text: _autoReply(patientId, text, kind, count),
      );
      _update(patientId, (t) => t.copyWith(messages: [...t.messages, reply], typing: false, unread: t.unread + 1));
    });
  }

  void markRead(String patientId) {
    final t = state[patientId];
    if (t == null || t.unread == 0) return;
    state = {...state, patientId: t.copyWith(unread: 0)};
  }

  void _later(int ms, void Function() fn) => _timers.add(Timer(Duration(milliseconds: ms), fn));

  void _update(String patientId, ChatThread Function(ChatThread) f) {
    final cur = state[patientId] ?? const ChatThread();
    state = {...state, patientId: f(cur)};
  }

  void _setStatus(String patientId, String messageId, MsgStatus s) => _update(
        patientId,
        (t) => t.copyWith(messages: [
          for (final m in t.messages) m.id == messageId ? m.withStatus(s) : m,
        ]),
      );

  // ── Demo content

  static String _autoReply(String patientId, String text, MsgKind kind, int count) {
    switch (kind) {
      case MsgKind.report:
        return 'Thank you, I can see the summary in my app.';
      case MsgKind.visit:
        return 'Confirmed, I will be there. Thank you doctor 🙏';
      case MsgKind.request:
        return 'OK, I will start tonight and fill it in every morning.';
      case MsgKind.plan:
        return 'Got it. I saved the plan and will follow it.';
      case MsgKind.text:
        break;
    }
    final t = text.toLowerCase();
    if (t.contains('visit') || t.contains('appointment') || t.contains('book')) {
      return 'Sure, I will book it today. Thank you.';
    }
    if (t.contains('mattress') || t.contains('sync') || t.contains('connect')) {
      return 'Sorry! I unplugged it while cleaning the room. It is connected again now 👍';
    }
    if (t.contains('side effect') || t.contains('medication') || t.contains('medicine')) {
      return 'No side effects so far, I take it every morning.';
    }
    if (t.contains('how did you sleep') || t.contains('sleep last night')) {
      return switch (patientId) {
        'omar' => 'Not great, I woke up twice and my mouth was very dry.',
        'nadia' => 'About 5 hours after my shift. Better than last week.',
        'lina' => 'I fell asleep in about 20 minutes! That is a record for me.',
        'hany' => 'He woke up three times, but slept well after 3 am.',
        _ => 'Quite well, thank you.',
      };
    }
    final bank = _replyBank[patientId] ?? _genericReplies;
    return bank[count % bank.length];
  }

  static const _genericReplies = [
    'Thank you doctor, I will do that.',
    'OK, noted 👍',
    'Thanks for checking on me.',
  ];

  static const _replyBank = <String, List<String>>{
    'omar': [
      'OK doctor. My wife says the snoring is a bit better when I sleep on my side.',
      'I will try. Should I stop drinking coffee in the evening too?',
      'Thank you. See you at the appointment.',
    ],
    'sara': ['Thanks! The cough is much better this week.', 'Will do 😊'],
    'lina': ['Thank you! The routine is getting easier.', 'OK, I will keep the 07:30 wake-up time.'],
    'nadia': ['Thanks doctor. Night shifts make it hard but I am trying.', 'OK, I will use the blackout curtains.'],
    'mariam': ['Sorry for the late reply. I will check it now.'],
    'hany': ['This is his daughter. Thank you, I will tell him.', 'Noted, we will bring his inhaler to the visit.'],
    'youssef': ['Thanks doc! Recovery feels good this week 💪'],
  };

  static Map<String, ChatThread> _seed() {
    final now = DateTime.now();
    DateTime at(int daysAgo, int h, int m) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));
    ChatMessage pt(String id, DateTime t, String text) => ChatMessage(id: id, from: MsgFrom.patient, time: t, text: text);
    ChatMessage dr(String id, DateTime t, String text, {MsgStatus status = MsgStatus.read}) =>
        ChatMessage(id: id, from: MsgFrom.doctor, time: t, text: text, status: status);

    return {
      'omar': ChatThread(unread: 2, messages: [
        pt('o1', at(3, 21, 10),
            'Good evening doctor, the app says my breathing was irregular again last night. Should I be worried?'),
        dr('o2', at(3, 21, 42),
            'Thanks for letting me know, Omar. I am reviewing your data now. Please sleep on your side and avoid heavy meals late in the evening.'),
        ChatMessage(
          id: 'o3',
          from: MsgFrom.doctor,
          time: at(3, 21, 43),
          kind: MsgKind.report,
          meta: const {'score': '62', 'hours': '6.1', 'rdi': '16.4', 'nights': '14'},
        ),
        pt('o4', at(3, 22, 5), 'OK, I will try. My wife says the snoring is a little better.'),
        pt('o5', ago(260), 'Good morning. I woke up with a headache again today.'),
        pt('o6', ago(258), 'Is our appointment still at 2 pm?'),
      ]),
      'sara': ChatThread(messages: [
        dr('s1', at(5, 18, 20), 'Hi Sara, how is the night cough since we changed the inhaler?'),
        pt('s2', at(5, 19, 2), 'Much better, only 2 coughing nights this week 🙏'),
        dr('s3', at(5, 19, 10), 'Great. Keep going and we will review everything on Thursday.'),
      ]),
      'lina': ChatThread(messages: [
        pt('l1', at(2, 9, 15), 'I tried the fixed wake-up time. The first 3 days were hard but I fall asleep faster now.'),
        dr('l2', at(2, 11, 30), "That's exactly what we expect with CBT-I. Keep the 07:30 wake time, even at weekends."),
        pt('l3', at(1, 8, 2), 'Will do! 😊'),
      ]),
      'nadia': ChatThread(unread: 1, messages: [
        dr('n1', at(4, 10, 0), 'Hi Nadia, how are you coping with the new shift pattern?'),
        pt('n2', at(4, 13, 40), 'Still tired, but the anchor sleep idea helps a bit.'),
        pt('n3', ago(150), "Night shifts again this week. I only managed 4 hours after Monday's shift."),
      ]),
      'mariam': ChatThread(messages: [
        dr('m1', at(2, 12, 5),
            "Hi Mariam, your mattress hasn't synced since Sunday. Could you check the connection?",
            status: MsgStatus.delivered),
      ]),
      'hany': ChatThread(messages: [
        pt('h1', at(1, 20, 30), "This is Hany's daughter. He is getting up 3–4 times a night to use the bathroom."),
        dr('h2', at(1, 21, 0), "Thank you, that's very helpful. We will look at it at tomorrow's visit."),
      ]),
      'youssef': const ChatThread(),
    };
  }
}
