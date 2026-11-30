import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'auth_validators.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Birth-date picker with three wheels (Day · Month · Year) so the month and
/// year can be changed in one swipe each, with the day always kept valid.
/// Returns null if dismissed.
Future<DateTime?> showBirthDatePicker(BuildContext context, {DateTime? selected}) {
  final now = DateTime.now();
  final first = DateTime(now.year - kMaxAge, now.month, now.day);
  final last = DateTime(now.year - kMinAge, now.month, now.day);
  var initial = selected ?? DateTime(now.year - 25, now.month, now.day);
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _BirthDateSheet(initial: initial, first: first, last: last),
  );
}

class _BirthDateSheet extends StatefulWidget {
  const _BirthDateSheet({required this.initial, required this.first, required this.last});
  final DateTime initial;
  final DateTime first;
  final DateTime last;

  @override
  State<_BirthDateSheet> createState() => _BirthDateSheetState();
}

class _BirthDateSheetState extends State<_BirthDateSheet> {
  late int _year = widget.initial.year;
  late int _month = widget.initial.month;
  late int _day = widget.initial.day;

  late final FixedExtentScrollController _dayC = FixedExtentScrollController(initialItem: _day - 1);
  late final FixedExtentScrollController _monthC = FixedExtentScrollController(initialItem: _month - 1);
  late final FixedExtentScrollController _yearC =
      FixedExtentScrollController(initialItem: widget.last.year - _year);

  // Years listed newest first (most people were born recently → short scroll).
  List<int> get _years => [for (var y = widget.last.year; y >= widget.first.year; y--) y];

  int _daysIn(int y, int m) => DateUtils.getDaysInMonth(y, m);

  @override
  void dispose() {
    _dayC.dispose();
    _monthC.dispose();
    _yearC.dispose();
    super.dispose();
  }

  /// Keeps the chosen date inside [first, last] and the day inside the month.
  void _normalise() {
    var d = _day.clamp(1, _daysIn(_year, _month));
    var date = DateTime(_year, _month, d);
    if (date.isBefore(widget.first)) date = widget.first;
    if (date.isAfter(widget.last)) date = widget.last;
    final yearChanged = date.year != _year;
    final monthChanged = date.month != _month;
    final dayChanged = date.day != _day;
    setState(() {
      _year = date.year;
      _month = date.month;
      _day = date.day;
    });
    if (dayChanged && _dayC.hasClients) _dayC.animateToItem(_day - 1, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    if (monthChanged && _monthC.hasClients) _monthC.animateToItem(_month - 1, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    if (yearChanged && _yearC.hasClients) _yearC.animateToItem(widget.last.year - _year, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
    required int selectedIndex,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: 44,
        diameterRatio: 1.7,
        perspective: 0.004,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          onChanged(i);
        },
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (context, i) {
            final on = i == selectedIndex;
            return Center(
              child: Text(
                label(i),
                style: AppText.display(on ? 20 : 16, weight: on ? FontWeight.w700 : FontWeight.w400)
                    .copyWith(color: on ? AppColors.textHi : AppColors.textLow),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final years = _years;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final preview = DateTime(_year, _month, _day.clamp(1, _daysIn(_year, _month)));
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottom + 20),
      decoration: BoxDecoration(
        color: const Color(0xFF111A33),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(height: 16),
          Text('Select your birth date', style: AppText.display(20)),
          const SizedBox(height: 4),
          Text(formatBirthDate(preview), style: AppText.body(14, color: AppColors.teal, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            child: Stack(
              children: [
                // Highlight band behind the selected row.
                Align(
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                ),
                Row(
                  children: [
                    _wheel(
                      controller: _dayC,
                      count: _daysIn(_year, _month),
                      selectedIndex: _day - 1,
                      label: (i) => '${i + 1}',
                      onChanged: (i) {
                        _day = i + 1;
                        _normalise();
                      },
                    ),
                    _wheel(
                      controller: _monthC,
                      count: 12,
                      flex: 2,
                      selectedIndex: _month - 1,
                      label: (i) => _monthNames[i],
                      onChanged: (i) {
                        _month = i + 1;
                        _normalise();
                      },
                    ),
                    _wheel(
                      controller: _yearC,
                      count: years.length,
                      selectedIndex: widget.last.year - _year,
                      label: (i) => '${years[i]}',
                      onChanged: (i) {
                        _year = years[i];
                        _normalise();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: 'Confirm',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(preview),
          ),
        ],
      ),
    );
  }
}
