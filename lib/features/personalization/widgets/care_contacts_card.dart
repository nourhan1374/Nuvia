import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../state/personalization_models.dart';
import '../state/personalization_providers.dart';

/// "People & permissions" for care modes (Elderly, Baby & Parent, Caretaker).
/// Everyone starts as a pending invite: data is shared only after they accept.
class CareContactsCard extends ConsumerWidget {
  const CareContactsCard({super.key, required this.mode});
  final SleepMode mode;

  String get _caption => switch (mode.id) {
        'elderly' => 'Caregivers who receive your bed-exit notifications. They see a summary only, never your vitals.',
        'baby' => 'Parents and carers who can open the parent view.',
        'caretaker' => 'People you look after. They choose what to share; you never see their vitals.',
        _ => 'People linked to this mode.',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(careContactsProvider)[mode.id] ?? const <CareContact>[];
    final accent = mode.colors.first;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_caption, style: AppText.body(12.5)),
          const SizedBox(height: 14),
          if (contacts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('No one linked yet.', style: AppText.body(13, color: AppColors.textHi)),
            ),
          for (final c in contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Pressable(
                onTap: () => _showContactSheet(context, mode, c),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: accent.withValues(alpha: 0.25),
                      child: Text(c.initial, style: AppText.display(15)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c.name} · ${c.relation}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                          Text(c.access.label, style: AppText.body(12)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ChipTag(c.consented ? 'Consented' : 'Pending', color: c.consented ? AppColors.mint : AppColors.amber),
                  ],
                ),
              ),
            ),
          OutlineButtonX(
            label: 'Invite someone',
            icon: Icons.person_add_alt_1_rounded,
            color: accent,
            onPressed: () => _showInviteSheet(context, mode),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Sheets ─────────────────────────

Widget _sheetFrame(BuildContext context, {required String title, required Widget child}) {
  return Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Container(
      margin: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 18),
              Text(title, style: AppText.display(20)),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Radio-style list for choosing what a person can see.
class _AccessPicker extends StatelessWidget {
  const _AccessPicker({required this.modeId, required this.value, required this.color, required this.onChanged});
  final String modeId;
  final CareAccess value;
  final Color color;
  final ValueChanged<CareAccess> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final a in CareAccess.allowedFor(modeId)) // caregivers never get vitals (CR03)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pressable(
              onTap: () => onChanged(a),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: a == value ? color.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.05),
                  border: Border.all(color: a == value ? color.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  children: [
                    Icon(
                      a == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: a == value ? color : AppColors.textLow,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(a.label, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600))),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Which notifications a person receives (UR10).
class _NoticePicker extends StatelessWidget {
  const _NoticePicker({required this.modeId, required this.selected, required this.color, required this.onToggle});
  final String modeId;
  final Set<CareNotice> selected;
  final Color color;
  final ValueChanged<CareNotice> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final n in CareNotice.forMode(modeId))
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: color,
            value: selected.contains(n),
            onChanged: (_) => onToggle(n),
            title: Text(n.label, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
          ),
      ],
    );
  }
}

Future<void> _showInviteSheet(BuildContext context, SleepMode mode) {
  return showModalBottomSheet<void>(
    useRootNavigator: true, // above the tab bar
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _InviteSheet(mode: mode, hostContext: context),
  );
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.mode, required this.hostContext});
  final SleepMode mode;

  /// Context of the screen that opened the sheet, used for the snack bar.
  final BuildContext hostContext;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relation = TextEditingController();
  CareAccess _access = CareAccess.summary;
  late Set<CareNotice> _notices = CareNotice.defaultsFor(widget.mode.id);

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    super.dispose();
  }

  void _send() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final contact = ref.read(careContactsProvider.notifier).invite(
          widget.mode.id,
          name: _name.text,
          relation: _relation.text,
          access: _access,
          notices: _notices,
        );
    Navigator.of(context).pop();
    if (widget.hostContext.mounted) {
      showNuviaSnack(widget.hostContext, 'Invite sent to ${contact.name} — sharing starts once they accept');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.mode.colors.first;
    return _sheetFrame(
      context,
      title: 'Invite someone',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NuviaTextField(
              controller: _name,
              label: 'Name',
              icon: Icons.person_rounded,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name (at least 2 letters)' : null,
            ),
            const SizedBox(height: 12),
            NuviaTextField(
              controller: _relation,
              label: 'Relationship',
              hint: 'e.g. Daughter, Partner, Nurse',
              icon: Icons.diversity_3_rounded,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter how you know them' : null,
            ),
            const SizedBox(height: 18),
            Text('What they can see', style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
            const SizedBox(height: 10),
            _AccessPicker(modeId: widget.mode.id, value: _access, color: accent, onChanged: (a) => setState(() => _access = a)),
            const SizedBox(height: 12),
            Text('Notifications they receive', style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
            _NoticePicker(
              modeId: widget.mode.id,
              selected: _notices,
              color: accent,
              onToggle: (n) => setState(() => _notices = _notices.contains(n) ? ({..._notices}..remove(n)) : {..._notices, n}),
            ),
            const SizedBox(height: 6),
            Text(
              'They will get a link and must accept before anything is shared. You can change or remove access at any time.',
              style: AppText.body(11.5, color: AppColors.textLow, height: 1.45),
            ),
            const SizedBox(height: 16),
            GradientButton(label: 'Send invite', icon: Icons.send_rounded, gradient: widget.mode.gradient, onPressed: _send),
          ],
        ),
      ),
    );
  }
}

Future<void> _showContactSheet(BuildContext context, SleepMode mode, CareContact contact) {
  return showModalBottomSheet<void>(
    useRootNavigator: true, // above the tab bar
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Consumer(
      builder: (sheetContext, ref, _) {
        final list = ref.watch(careContactsProvider)[mode.id] ?? const <CareContact>[];
        CareContact? current;
        for (final c in list) {
          if (c.id == contact.id) current = c;
        }
        if (current == null) return const SizedBox.shrink();
        final c = current;
        return _sheetFrame(
          sheetContext,
          title: c.name,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChipTag(c.relation, color: mode.colors.first),
                  ChipTag(c.consented ? 'Consented' : 'Waiting for them to accept',
                      color: c.consented ? AppColors.mint : AppColors.amber),
                ],
              ),
              const SizedBox(height: 18),
              Text('What they can see', style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
              const SizedBox(height: 10),
              _AccessPicker(
                modeId: mode.id,
                value: c.access,
                color: mode.colors.first,
                onChanged: (a) => ref.read(careContactsProvider.notifier).setAccess(mode.id, c.id, a),
              ),
              const SizedBox(height: 12),
              Text('Notifications they receive', style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
              _NoticePicker(
                modeId: mode.id,
                selected: c.notices,
                color: mode.colors.first,
                onToggle: (n) => ref.read(careContactsProvider.notifier).toggleNotice(mode.id, c.id, n),
              ),
              if (!c.consented)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => ref.read(careContactsProvider.notifier).simulateAccept(mode.id, c.id),
                    icon: const Icon(Icons.science_rounded, size: 16, color: AppColors.amber),
                    label: Text('Demo: mark as accepted (no invite backend yet)',
                        style: AppText.body(12, color: AppColors.amber, weight: FontWeight.w700)),
                  ),
                ),
              const SizedBox(height: 10),
              OutlineButtonX(
                label: 'Remove ${c.name}',
                icon: Icons.person_remove_rounded,
                color: AppColors.coral,
                onPressed: () {
                  ref.read(careContactsProvider.notifier).remove(mode.id, c.id);
                  Navigator.of(sheetContext).pop();
                  showNuviaSnack(context, '${c.name} no longer has access', icon: Icons.person_remove_rounded);
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}
