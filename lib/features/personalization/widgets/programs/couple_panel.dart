import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/models/sleep_night.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Couple mode (MR19–MR22), built around the shared bed: who sleeps on which
/// side, both sides' nights next to each other, how often one woke the other,
/// and what each of you shares.
class CouplePanel extends StatelessWidget {
  const CouplePanel({super.key, required this.mode});
  final SleepMode mode;

  static const partnerColor = AppColors.lilac;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _BedCard(mode: mode), // MR19
        _NightsCard(mode: mode), // MR20
        _DisturbanceCard(mode: mode), // MR21
        _PrivacyCard(mode: mode), // MR22
      ],
    );
  }
}

String _nightLabel(DateTime morning) => '${weekdayShort[morning.weekday - 1]} ${morning.day}';

// ───────────────────────── The bed (MR19) ─────────────────────────

class _BedCard extends ConsumerWidget {
  const _BedCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(modeProgramsProvider).couple;
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;
    final me = _Half(
      key: const ValueKey('bed-me'),
      name: 'You',
      color: accent,
      shares: c.iShare,
      onTap: null,
    );
    final partner = c.hasPartner
        ? _Half(
            key: const ValueKey('bed-partner'),
            name: c.partnerName,
            color: CouplePanel.partnerColor,
            shares: c.partnerShares,
            onTap: () => _editPartner(context, ref, mode, c),
          )
        : _Half(
            key: const ValueKey('bed-partner'),
            name: 'Add partner',
            color: AppColors.textLow,
            empty: true,
            onTap: () => _editPartner(context, ref, mode, c),
          );
    final left = c.mySide == BedSide.left;

    return ProgramCard(
      icon: Icons.king_bed_rounded,
      title: 'Your bed',
      subtitle: c.hasPartner ? 'Each side gets its own report' : 'Add your partner to split the mattress',
      color: accent,
      action: c.hasPartner ? 'Edit' : 'Add',
      onAction: () => _editPartner(context, ref, mode, c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A bed seen from above: headboard, then the two halves.
          Container(
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            ),
          ),
          Container(
            height: 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              children: [
                Expanded(child: left ? me : partner),
                Container(width: 1, color: Colors.white.withValues(alpha: 0.18)),
                Expanded(child: left ? partner : me),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text('You sleep on the ${left ? 'left' : 'right'}',
                    key: const ValueKey('bed-side'), style: AppText.body(12.5, color: AppColors.textMid)),
              ),
              TextButton.icon(
                key: const ValueKey('bed-swap'),
                onPressed: () {
                  ctrl.updateCouple((x) => x.copyWith(mySide: left ? BedSide.right : BedSide.left));
                  showNuviaSnack(context, 'You are on the ${left ? 'right' : 'left'} now', icon: Icons.swap_horiz_rounded);
                },
                icon: Icon(Icons.swap_horiz_rounded, size: 16, color: accent),
                label: Text('Swap sides', style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
              ),
            ],
          ),
          const Hint('The 12 pressure channels are split down the middle, so each side is measured on its own.'),
        ],
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({super.key, required this.name, required this.color, required this.onTap, this.shares = false, this.empty = false});
  final String name;
  final Color color;
  final VoidCallback? onTap;
  final bool shares;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: color.withValues(alpha: empty ? 0.08 : 0.25),
          child: empty
              ? Icon(Icons.person_add_alt_1_rounded, size: 20, color: color)
              : Text(name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(), style: AppText.display(16, color: color)),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(13, color: empty ? AppColors.textLow : AppColors.textHi, weight: FontWeight.w700)),
        ),
        if (!empty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(shares ? Icons.visibility_rounded : Icons.lock_rounded, size: 12, color: AppColors.textLow),
              const SizedBox(width: 3),
              Text(shares ? 'Sharing' : 'Private', style: AppText.body(10.5, color: AppColors.textLow)),
            ],
          ),
      ],
    );
    return onTap == null
        ? body
        : InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: body);
  }
}

Future<void> _editPartner(BuildContext context, WidgetRef ref, SleepMode mode, CouplePlan c) async {
  final name = TextEditingController(text: c.partnerName);
  final result = await showNuviaSheet<String>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text("Partner's profile", style: AppText.display(20)),
          const SizedBox(height: 6),
          Text('Their own profile on this mattress. Their data stays private unless they share it.',
              style: AppText.body(13)),
          const SizedBox(height: 14),
          NuviaTextField(
              key: const ValueKey('partner-name'),
              controller: name,
              label: "Partner's name",
              icon: Icons.person_rounded,
              textCapitalization: TextCapitalization.words),
          const SizedBox(height: 18),
          GradientButton(
              key: const ValueKey('partner-save'),
              label: 'Save',
              icon: Icons.check_rounded,
              gradient: mode.gradient,
              onPressed: () => Navigator.pop(ctx, 'save')),
          if (c.hasPartner) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                key: const ValueKey('partner-remove'),
                onPressed: () => Navigator.pop(ctx, 'remove'),
                child: Text('Remove partner', style: AppText.body(13, color: AppColors.coral, weight: FontWeight.w700)),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  final n = name.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  if (result == null || !context.mounted) return;
  final ctrl = ref.read(modeProgramsProvider.notifier);
  if (result == 'remove' || n.isEmpty) {
    if (!c.hasPartner) return;
    ctrl.updateCouple((_) => const CouplePlan());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${c.partnerName} removed'),
        action: SnackBarAction(label: 'Undo', onPressed: () => ctrl.updateCouple((_) => c)),
      ));
  } else {
    ctrl.updateCouple((x) => x.copyWith(partnerName: n));
    showNuviaSnack(context, c.hasPartner ? 'Saved' : '$n added to the other side');
  }
}

// ───────────────────────── Both sides, night by night (MR20) ─────────────────────────

class _NightsCard extends ConsumerStatefulWidget {
  const _NightsCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_NightsCard> createState() => _NightsCardState();
}

class _NightsCardState extends ConsumerState<_NightsCard> {
  int _nights = 7;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(modeProgramsProvider).couple;
    if (!c.hasPartner) return const SizedBox.shrink();
    final mine = ref.watch(historyProvider).take(_nights).toList();
    final partner = ref.watch(partnerHistoryProvider);
    final accent = widget.mode.colors.first;
    SleepNight? theirs(DateTime d) {
      for (final p in partner) {
        if (dayOnly(p.date) == dayOnly(d)) return p;
      }
      return null;
    }

    double avg(Iterable<int> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
    final myAvg = avg(mine.map((n) => n.score));
    final theirNights = [for (final n in mine) if (theirs(n.date) case final p?) p];
    final theirAvg = avg(theirNights.map((n) => n.score));

    return ProgramCard(
      icon: Icons.splitscreen_rounded,
      title: 'Side by side',
      subtitle: 'Score and sleep per night',
      color: AppColors.pink,
      action: _nights == 7 ? '14 nights' : '7 nights',
      onAction: () => setState(() => _nights = _nights == 7 ? 14 : 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mine.isEmpty)
            const EmptyLine('Nights appear here as the mattress records them.', icon: Icons.bedtime_off_rounded)
          else ...[
            Row(
              children: [
                Expanded(flex: 3, child: Text('NIGHT', style: AppText.label)),
                Expanded(flex: 4, child: Text('YOU', textAlign: TextAlign.center, style: AppText.label)),
                Expanded(
                  flex: 4,
                  child: Text(c.partnerName.toUpperCase(),
                      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.label),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final n in mine)
              Container(
                key: ValueKey('couple-night-${isoDay(n.date)}'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text(_nightLabel(n.date), style: AppText.body(12, color: AppColors.textMid))),
                    Expanded(flex: 4, child: _cell(n, accent)),
                    Expanded(
                      flex: 4,
                      child: !c.partnerShares
                          ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textLow)
                          : theirs(n.date) == null
                              ? Text('—', textAlign: TextAlign.center, style: AppText.body(12, color: AppColors.textLow))
                              : _cell(theirs(n.date)!, CouplePanel.partnerColor),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.12)))),
              child: Row(
                children: [
                  Expanded(flex: 3, child: Text('Average', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700))),
                  Expanded(
                    flex: 4,
                    child: Text('${myAvg.round()}',
                        key: const ValueKey('couple-avg-me'),
                        textAlign: TextAlign.center,
                        style: AppText.body(13, color: accent, weight: FontWeight.w800)),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(c.partnerShares && theirNights.isNotEmpty ? '${theirAvg.round()}' : '—',
                        key: const ValueKey('couple-avg-partner'),
                        textAlign: TextAlign.center,
                        style: AppText.body(13, color: CouplePanel.partnerColor, weight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            Hint(c.partnerShares
                ? '${c.partnerName}\'s side is demo data until their own account shares it.'
                : '🔒 ${c.partnerName}\'s nights stay private until they choose to share.'),
          ],
        ],
      ),
    );
  }

  Widget _cell(SleepNight n, Color color) => Column(
        children: [
          Text('${n.score}', style: AppText.body(13.5, color: color, weight: FontWeight.w800)),
          Text('${(n.durationMin / 60).toStringAsFixed(1)} h · ${wakeUpsOf(n)} wake',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(10.5)),
        ],
      );
}

// ───────────────────────── Disturbances (MR21) ─────────────────────────

class _DisturbanceCard extends ConsumerStatefulWidget {
  const _DisturbanceCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_DisturbanceCard> createState() => _DisturbanceCardState();
}

class _DisturbanceCardState extends ConsumerState<_DisturbanceCard> {
  int _nights = 7;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(modeProgramsProvider).couple;
    if (!c.hasPartner) return const SizedBox.shrink();
    final on = ref.watch(modePrefsProvider('couple')).isOn('Partner disturbance insights');
    final nights = ref.watch(disturbanceNightsProvider(_nights));
    final wake = nights.fold<int>(0, (a, n) => a + n.wakeUps);
    final move = nights.fold<int>(0, (a, n) => a + n.afterMovement);
    final snore = nights.fold<int>(0, (a, n) => a + n.afterSnoring);
    final linked = move > snore ? move : snore;
    final share = wake == 0 ? 0.0 : linked / wake;

    return ProgramCard(
      icon: Icons.swap_vert_rounded,
      title: 'Woken by the other side',
      subtitle: 'Your wake-ups right after movement or snoring',
      color: AppColors.amber,
      action: on ? (_nights == 7 ? '14 nights' : '7 nights') : null,
      onAction: () => setState(() => _nights = _nights == 7 ? 14 : 7),
      child: !on
          ? const EmptyLine('Turned off in mode settings.', icon: Icons.toggle_off_rounded)
          : nights.isEmpty
              ? const EmptyLine('No nights from both sides to compare yet.', icon: Icons.hourglass_empty_rounded)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(padding: EdgeInsets.only(bottom: 8), child: DemoBadge()),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${(share * 100).round()}%', key: const ValueKey('disturb-share'), style: AppText.display(28)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text('of $wake wake-ups in ${nights.length} nights', style: AppText.body(12)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: share,
                        minHeight: 6,
                        color: AppColors.amber,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(flex: 3, child: Text('NIGHT', style: AppText.label)),
                        Expanded(flex: 3, child: Text('WOKE', textAlign: TextAlign.right, style: AppText.label)),
                        Expanded(flex: 3, child: Text('MOVE', textAlign: TextAlign.right, style: AppText.label)),
                        Expanded(flex: 3, child: Text('SNORE', textAlign: TextAlign.right, style: AppText.label)),
                      ],
                    ),
                    for (final n in nights)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
                        child: Row(
                          children: [
                            Expanded(
                                flex: 3,
                                child: Text(_nightLabel(n.date), style: AppText.body(12, color: AppColors.textMid))),
                            Expanded(flex: 3, child: _num(n.wakeUps, AppColors.textHi)),
                            Expanded(flex: 3, child: _num(n.afterMovement, AppColors.amber)),
                            Expanded(flex: 3, child: _num(n.afterSnoring, AppColors.lilac)),
                          ],
                        ),
                      ),
                    const Hint('Within 10 minutes of movement or snoring sounds on the other side. A possible link, '
                        'not proof. Only event times are compared, never your partner\'s readings.'),
                  ],
                ),
    );
  }

  Widget _num(int v, Color color) => Text('$v',
      textAlign: TextAlign.right,
      style: AppText.body(12.5, color: v == 0 ? AppColors.textLow : color, weight: FontWeight.w700));
}

// ───────────────────────── Privacy (MR22) ─────────────────────────

class _PrivacyCard extends ConsumerWidget {
  const _PrivacyCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(modeProgramsProvider).couple;
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;
    final who = c.hasPartner ? c.partnerName : 'your partner';

    return ProgramCard(
      icon: Icons.lock_rounded,
      title: 'Privacy',
      subtitle: 'Private unless each of you chooses to share',
      color: AppColors.mint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SwitchRow(
            key: const ValueKey('share-mine'),
            title: 'Share my nights with $who',
            subtitle: c.iShare ? '$who sees your score, sleep and wake-ups' : '$who sees nothing of your nights',
            value: c.iShare,
            color: accent,
            onChanged: (v) {
              ctrl.updateCouple((x) => x.copyWith(iShare: v));
              showNuviaSnack(context, v ? 'Your nightly summary is shared' : 'Your nights are private again');
            },
          ),
          if (c.hasPartner)
            _SwitchRow(
              key: const ValueKey('share-theirs'),
              title: '${c.partnerName} shares with me',
              subtitle: 'Demo switch: in the real app only ${c.partnerName} can change this',
              subtitleColor: AppColors.amber,
              value: c.partnerShares,
              color: CouplePanel.partnerColor,
              onChanged: (v) => ctrl.updateCouple((x) => x.copyWith(partnerShares: v)),
            ),
        ],
      ),
    );
  }
}

/// A switch row that needs no Material of its own (works inside any card).
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.onChanged,
    this.subtitleColor,
  });
  final String title;
  final String subtitle;
  final bool value;
  final Color color;
  final ValueChanged<bool> onChanged;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                  Text(subtitle, style: AppText.body(11.5, color: subtitleColor ?? AppColors.textMid)),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      );
}
