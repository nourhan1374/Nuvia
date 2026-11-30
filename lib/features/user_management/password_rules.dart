import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'auth_validators.dart';

/// Live checklist under the password field: each rule turns green as it is met.
class PasswordRulesChecklist extends StatelessWidget {
  const PasswordRulesChecklist({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final password = controller.text;
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final rule in kPasswordRules)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          rule.test(password) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          key: ValueKey(rule.test(password)),
                          size: 16,
                          color: rule.test(password) ? AppColors.teal : AppColors.textLow,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          rule.label,
                          style: AppText.body(
                            12.5,
                            color: rule.test(password) ? AppColors.textHi : AppColors.textLow,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
