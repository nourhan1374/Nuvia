import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/starfield_background.dart';
import 'doctor_chat.dart';
import 'doctor_data.dart';
import 'doctor_state.dart';
import 'doctor_widgets.dart';
import '../../core/widgets/motion.dart';

/// Secure chat between the doctor and one patient.
///
/// Clinical context strip at the top (risk, last night, open alerts), message
/// bubbles with delivery/read ticks and day separators, a typing indicator,
/// quick replies, and attachments: sleep summary, visit proposal, sleep-diary
/// request and care plan.
class DoctorChatScreen extends ConsumerStatefulWidget {
  const DoctorChatScreen({super.key, required this.patientId});
  final String patientId;

  @override
  ConsumerState<DoctorChatScreen> createState() => _DoctorChatScreenState();
}

class _DoctorChatScreenState extends ConsumerState<DoctorChatScreen> {
  final _input = TextEditingController();
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(_onText);
  }

  void _onText() {
    final v = _input.text.trim().isNotEmpty;
    if (v != _canSend) setState(() => _canSend = v);
  }

  @override
  void dispose() {
    _input.removeListener(_onText);
    _input.dispose();
    super.dispose();
  }

  void _back() => context.canPop() ? context.pop() : context.go('/doctor');

  void _send(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    ref.read(chatProvider.notifier).send(widget.patientId, text: t);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = DoctorData.byId(widget.patientId);
    final thread = ref.watch(chatProvider)[widget.patientId] ?? const ChatThread();

    // Opening the chat (or a reply arriving while it is open) reads the messages.
    if (thread.unread > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(chatProvider.notifier).markRead(widget.patientId);
      });
    }

    if (p == null || !p.consented) return _locked(p);

    final reviewed = ref.watch(reviewedAlertsProvider);
    final alerts = p.alertsWith(thresholdsOf(ref, p.id)).where((a) => !reviewed.contains(a.id)).length;
    final last = p.lastNight;
    final first = p.name.split(' ').first;
    final online = isOnline(p.id);

    // Chronological entries with day separators; the list is shown reversed so
    // the newest message sits just above the keyboard.
    final entries = <Widget>[_ChNotice(first)];
    DateTime? prevDay;
    for (final m in thread.messages) {
      final day = DateTime(m.time.year, m.time.month, m.time.day);
      if (prevDay == null || day != prevDay) {
        entries.add(_ChDaySeparator(chatDay(m.time)));
        prevDay = day;
      }
      entries.add(_ChBubble(message: m));
    }
    if (thread.typing) entries.add(const _ChTyping());

    return StarfieldBackground(
      showClouds: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              // ── Header
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                child: Row(
                  children: [
                    CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
                    const SizedBox(width: 10),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PatientAvatar(p, size: 42),
                        if (online) const Positioned(right: 0, bottom: 0, child: _ChOnlineDot()),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w700)),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              thread.typing ? 'typing…' : lastSeenLabel(p.id),
                              key: ValueKey(thread.typing),
                              style: AppText.body(
                                11.5,
                                color: thread.typing
                                    ? AppColors.teal
                                    : online
                                        ? AppColors.mint
                                        : AppColors.textLow,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CircleIconButton(
                      icon: Icons.call_rounded,
                      onTap: () => showNuviaSnack(context, 'Calling ${p.phone}…', icon: Icons.call_rounded),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.monitor_heart_rounded,
                      onTap: () => context.push('/doctor/patient/${p.id}'),
                    ),
                  ],
                ),
              ),

              // ── Clinical context
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  radius: 16,
                  onTap: () => context.push('/doctor/patient/${p.id}'),
                  child: Row(
                    children: [
                      RiskChip(p.risk, compact: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          last == null
                              ? 'No nights recorded'
                              : 'Last night ${last.score} · ${last.hours} h · RDI ${last.rdi.toStringAsFixed(1)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(11.5),
                        ),
                      ),
                      if (alerts > 0) ...[
                        const SizedBox(width: 6),
                        ChipTag('$alerts', color: AppColors.coral, icon: Icons.notifications_active_rounded),
                      ],
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textLow, size: 20),
                    ],
                  ),
                ),
              ),

              // ── Messages
              Expanded(
                child: thread.messages.isEmpty && !thread.typing
                    ? _ChEmpty(first)
                    : ListView(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        children: entries.reversed.toList(),
                      ),
              ),

              // ── Quick replies
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final q in kQuickReplies)
                      Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 4),
                        child: Pressable(
                          onTap: () => _send(q),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.lavender.withValues(alpha: 0.25)),
                            ),
                            child: Text(q, style: AppText.body(12, color: AppColors.textHi)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Input bar
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1630).withValues(alpha: 0.92),
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Pressable(
                      onTap: () => _showAttach(p),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        child: const Icon(Icons.add_rounded, color: AppColors.lavender),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        child: TextField(
                          controller: _input,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          style: AppText.body(14, color: AppColors.textHi),
                          cursorColor: AppColors.lavender,
                          onSubmitted: _send,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Message $first…',
                            hintStyle: AppText.body(14, color: AppColors.textLow),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pressable(
                      onTap: _canSend ? () => _send(_input.text) : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: _canSend ? AppColors.aurora : null,
                          color: _canSend ? null : Colors.white.withValues(alpha: 0.08),
                        ),
                        child: Icon(Icons.send_rounded, size: 19, color: _canSend ? Colors.white : AppColors.textLow),
                      ),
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

  // ───────────── Attachments ─────────────

  void _showAttach(DoctorPatient p) {
    final first = p.name.split(' ').first;
    final plan = ref.read(carePlanProvider)[p.id] ?? const <CareTask>[];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgTop,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ChHandle(),
              const SizedBox(height: 18),
              Text('Share with $first', style: AppText.display(20)),
              const SizedBox(height: 10),
              _ChAttachRow(
                Icons.insights_rounded,
                AppColors.teal,
                'Sleep summary',
                'Score, sleep and breathing for the last 14 nights',
                () {
                  Navigator.pop(sheet);
                  ref.read(chatProvider.notifier).send(p.id, kind: MsgKind.report, meta: {
                    'score': p.avgScore.round().toString(),
                    'hours': p.avgHours.toStringAsFixed(1),
                    'rdi': p.avgRdi.toStringAsFixed(1),
                    'nights': '${p.withinDays(14).length}',
                  });
                },
              ),
              _ChAttachRow(
                Icons.event_available_rounded,
                AppColors.lavender,
                'Propose a visit',
                'Pick a date and time · also books it in your schedule',
                () {
                  Navigator.pop(sheet);
                  _proposeVisit(p);
                },
              ),
              _ChAttachRow(
                Icons.assignment_rounded,
                AppColors.amber,
                'Request a sleep diary',
                '7 mornings, about 2 minutes each',
                () {
                  Navigator.pop(sheet);
                  ref
                      .read(chatProvider.notifier)
                      .send(p.id, kind: MsgKind.request, meta: const {'what': 'Sleep diary · 7 mornings'});
                },
              ),
              _ChAttachRow(
                Icons.checklist_rounded,
                AppColors.mint,
                'Send care plan',
                plan.isEmpty ? 'No tasks yet' : '${plan.length} tasks from the Care tab',
                () {
                  Navigator.pop(sheet);
                  final items = plan.isEmpty
                      ? 'No tasks yet'
                      : plan.map((t) => '${t.done ? '✓' : '•'} ${t.title}').join('\n');
                  ref.read(chatProvider.notifier).send(p.id, kind: MsgKind.plan, meta: {'items': items});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _proposeVisit(DoctorPatient p) async {
    final current = ref.read(visitOverridesProvider)[p.id] ?? p.nextVisit;
    final when = await pickVisitTime(context, current, p.name);
    if (when == null || !mounted) return;
    ref.read(visitOverridesProvider.notifier).update((m) => {...m, p.id: when});
    ref.read(chatProvider.notifier).send(p.id, kind: MsgKind.visit, meta: {'when': when.toIso8601String()});
  }

  Widget _locked(DoctorPatient? p) {
    return StarfieldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
                const Spacer(),
                const Center(child: IconBubble(Icons.lock_rounded, size: 72)),
                const SizedBox(height: 16),
                Center(child: Text('Chat not available', style: AppText.display(20))),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    p == null ? 'Patient not found.' : '${p.name} has not accepted your invitation yet.',
                    textAlign: TextAlign.center,
                    style: AppText.body(14),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Inbox tile (used on the dashboard) ─────────────────────────

/// One conversation in the doctor's inbox.
class ConversationTile extends ConsumerWidget {
  const ConversationTile({super.key, required this.patient});
  final DoctorPatient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = patient;
    final thread = ref.watch(chatProvider)[p.id] ?? const ChatThread();
    final last = thread.last;
    final unread = thread.unread;
    final String preview;
    if (thread.typing) {
      preview = 'typing…';
    } else if (last == null) {
      preview = 'No messages yet · say hello';
    } else {
      preview = '${last.from == MsgFrom.doctor ? 'You: ' : ''}${last.preview}';
    }

    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: () => context.push('/doctor/chat/${p.id}'),
      borderColor: unread > 0 ? AppColors.sky.withValues(alpha: 0.45) : null,
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PatientAvatar(p, size: 48),
              if (isOnline(p.id)) const Positioned(right: 0, bottom: 1, child: _ChOnlineDot()),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                    ),
                    if (last != null)
                      Text(chatTime(last.time),
                          style: AppText.body(11, color: unread > 0 ? AppColors.sky : AppColors.textLow)),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (!thread.typing && last != null && last.from == MsgFrom.doctor) ...[
                      _chTicks(last.status),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(
                          12.5,
                          color: thread.typing
                              ? AppColors.teal
                              : unread > 0
                                  ? AppColors.textHi
                                  : AppColors.textMid,
                          weight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (unread > 0)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.sky, borderRadius: BorderRadius.circular(10)),
                        child: Text('$unread',
                            style: AppText.body(11, color: AppColors.bgDeep, weight: FontWeight.w800)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(p.condition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(11, color: AppColors.textLow)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Private building blocks ─────────────────────────

Widget _chTicks(MsgStatus s) => switch (s) {
      MsgStatus.sending => const Icon(Icons.schedule_rounded, size: 12, color: AppColors.textLow),
      MsgStatus.sent => const Icon(Icons.done_rounded, size: 13, color: AppColors.textLow),
      MsgStatus.delivered => const Icon(Icons.done_all_rounded, size: 13, color: AppColors.textLow),
      MsgStatus.read => const Icon(Icons.done_all_rounded, size: 13, color: AppColors.sky),
    };

class _ChOnlineDot extends StatelessWidget {
  const _ChOnlineDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: AppColors.mint,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.bgTop, width: 2),
      ),
    );
  }
}

class _ChHandle extends StatelessWidget {
  const _ChHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
      ),
    );
  }
}

class _ChNotice extends StatelessWidget {
  const _ChNotice(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.mint.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.mint.withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded, size: 13, color: AppColors.mint),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Secure chat · only you and $name can read these messages',
                  textAlign: TextAlign.center,
                  style: AppText.body(11, color: AppColors.textMid),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChDaySeparator extends StatelessWidget {
  const _ChDaySeparator(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.06))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, style: AppText.body(11, color: AppColors.textLow, weight: FontWeight.w600)),
          ),
          Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.06))),
        ],
      ),
    );
  }
}

class _ChBubble extends StatelessWidget {
  const _ChBubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final mine = m.from == MsgFrom.doctor;
    final maxW = MediaQuery.sizeOf(context).width * 0.76;
    final Widget body = switch (m.kind) {
      MsgKind.text => Text(m.text, style: AppText.body(14, color: Colors.white, height: 1.35)),
      MsgKind.report => _ChReportCard(m.meta),
      MsgKind.visit => _ChInfoCard(
          Icons.event_available_rounded,
          'Visit proposal',
          () {
            final when = DateTime.tryParse(m.meta['when'] ?? '');
            return when == null ? 'Date to be confirmed' : visitLabel(when);
          }(),
        ),
      MsgKind.request => _ChInfoCard(Icons.assignment_rounded, 'Data request', m.meta['what'] ?? ''),
      MsgKind.plan => _ChInfoCard(Icons.checklist_rounded, 'Care plan', m.meta['items'] ?? ''),
    };

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  gradient: mine ? AppColors.aurora : null,
                  color: mine ? null : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 18 : 6),
                    bottomRight: Radius.circular(mine ? 6 : 18),
                  ),
                  border: mine ? null : Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: body,
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(chatClock(m.time), style: AppText.body(11, color: AppColors.textLow)),
                  if (mine) ...[const SizedBox(width: 4), _chTicks(m.status)],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChReportCard extends StatelessWidget {
  const _ChReportCard(this.meta);
  final Map<String, String> meta;

  Widget _kv(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppText.display(16, color: Colors.white)),
          Text(label, style: AppText.body(11, color: Colors.white70)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.insights_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text('Sleep summary', style: AppText.body(13.5, color: Colors.white, weight: FontWeight.w700)),
          ],
        ),
        Text('Last ${meta['nights'] ?? '14'} nights · shared from NUVIA',
            style: AppText.body(11, color: Colors.white70)),
        const SizedBox(height: 10),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _kv('Score', meta['score'] ?? '–'),
            const SizedBox(width: 16),
            _kv('Sleep', '${meta['hours'] ?? '–'} h'),
            const SizedBox(width: 16),
            _kv('RDI', meta['rdi'] ?? '–'),
          ],
        ),
      ],
    );
  }
}

class _ChInfoCard extends StatelessWidget {
  const _ChInfoCard(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(title, style: AppText.body(13.5, color: Colors.white, weight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        Text(body, style: AppText.body(13, color: Colors.white, height: 1.4)),
      ],
    );
  }
}

class _ChTyping extends StatefulWidget {
  const _ChTyping();

  @override
  State<_ChTyping> createState() => _ChTypingState();
}

class _ChTypingState extends State<_ChTyping> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _dot(int i) {
    final t = (_c.value - i * 0.2) % 1.0;
    return t < 0.5 ? t * 2 : (1 - t) * 2;
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.3 + 0.7 * _dot(i)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChEmpty extends StatelessWidget {
  const _ChEmpty(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconBubble(Icons.forum_rounded, color: AppColors.sky, size: 64),
            const SizedBox(height: 14),
            Text('Start a secure conversation with $name',
                textAlign: TextAlign.center, style: AppText.display(16)),
            const SizedBox(height: 6),
            Text('Use a quick reply below, share a sleep summary with +, or write your own message.',
                textAlign: TextAlign.center, style: AppText.body(12.5)),
          ],
        ),
      ),
    );
  }
}

class _ChAttachRow extends StatelessWidget {
  const _ChAttachRow(this.icon, this.color, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            IconBubble(icon, color: color, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                  Text(subtitle, style: AppText.body(11.5, color: AppColors.textLow)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
          ],
        ),
      ),
    );
  }
}
