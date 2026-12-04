import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

/// Not exhaustive. Later the backend can serve the full list.
const List<String> kNationalities = [
  'Afghan', 'Albanian', 'Algerian', 'American', 'Argentine', 'Armenian', 'Australian', 'Austrian',
  'Azerbaijani', 'Bahraini', 'Bangladeshi', 'Belgian', 'Bolivian', 'Bosnian', 'Brazilian', 'British',
  'Bulgarian', 'Cameroonian', 'Canadian', 'Chilean', 'Chinese', 'Colombian', 'Croatian', 'Cuban',
  'Cypriot', 'Czech', 'Danish', 'Dutch', 'Ecuadorian', 'Egyptian', 'Emirati', 'Eritrean', 'Estonian',
  'Ethiopian', 'Filipino', 'Finnish', 'French', 'Georgian', 'German', 'Ghanaian', 'Greek', 'Hungarian',
  'Icelandic', 'Indian', 'Indonesian', 'Iranian', 'Iraqi', 'Irish', 'Israeli', 'Italian', 'Ivorian',
  'Jamaican', 'Japanese', 'Jordanian', 'Kazakh', 'Kenyan', 'Kuwaiti', 'Latvian', 'Lebanese', 'Libyan',
  'Lithuanian', 'Malaysian', 'Mauritanian', 'Mexican', 'Moroccan', 'Nepali', 'New Zealander', 'Nigerian',
  'Norwegian', 'Omani', 'Pakistani', 'Palestinian', 'Peruvian', 'Polish', 'Portuguese', 'Qatari',
  'Romanian', 'Russian', 'Saudi', 'Senegalese', 'Serbian', 'Singaporean', 'Slovak', 'Slovenian',
  'Somali', 'South African', 'South Korean', 'Spanish', 'Sri Lankan', 'Sudanese', 'Swedish', 'Swiss',
  'Syrian', 'Tanzanian', 'Thai', 'Tunisian', 'Turkish', 'Ugandan', 'Ukrainian', 'Uruguayan',
  'Venezuelan', 'Vietnamese', 'Yemeni', 'Zimbabwean', 'Other',
];

/// Bottom sheet with a search box. Returns the chosen nationality, or null if dismissed.
Future<String?> showNationalityPicker(BuildContext context, {String? selected}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _NationalitySheet(selected: selected),
  );
}

class _NationalitySheet extends StatefulWidget {
  const _NationalitySheet({this.selected});

  final String? selected;

  @override
  State<_NationalitySheet> createState() => _NationalitySheetState();
}

class _NationalitySheetState extends State<_NationalitySheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = kNationalities.where((n) => n.toLowerCase().contains(_query.trim().toLowerCase())).toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = (MediaQuery.sizeOf(context).height - keyboard) * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        height: height,
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 16),
            Text('Select nationality', style: AppText.display(19)),
            const SizedBox(height: 14),
            NuviaTextField(
              controller: _search,
              label: 'Search',
              icon: Icons.search_rounded,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: items.isEmpty
                  ? Center(child: Text('No match', style: AppText.body(14)))
                  // The list gets its own Material: ListTile draws its tap ripple on
                  // the nearest Material, which would otherwise sit under this card.
                  : Material(
                      type: MaterialType.transparency,
                      child: ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final n = items[i];
                          final isSelected = n == widget.selected;
                          return ListTile(
                            title: Text(
                              n,
                              style: AppText.body(
                                15,
                                color: isSelected ? AppColors.lavender : AppColors.textHi,
                                weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            trailing: isSelected ? const Icon(Icons.check_rounded, color: AppColors.lavender) : null,
                            onTap: () => Navigator.pop(context, n),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
