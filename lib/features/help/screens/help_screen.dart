import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';

enum HelpTopic {
  announce(Icons.add_road),
  delay(Icons.schedule),
  offline(Icons.wifi_off),
  ussd(Icons.dialpad_outlined),
  money(Icons.payments_outlined),
  pin(Icons.lock_reset);

  const HelpTopic(this.icon);
  final IconData icon;
}

/// Short answers for drivers. Works without internet and before signing in.
class HelpScreen extends StatelessWidget {
  final LanguageController languageController;

  /// Shown first and already open.
  final HelpTopic? openTopic;

  const HelpScreen({
    super.key,
    required this.languageController,
    this.openTopic,
  });

  @override
  Widget build(BuildContext context) {
    final topics = <HelpTopic>[
      ?openTopic,
      for (final topic in HelpTopic.values)
        if (topic != openTopic) topic,
    ];
    return ListenableBuilder(
      listenable: languageController,
      builder: (context, _) {
        final tr = languageController.tr;
        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: HighlandAppBar(
            time: DayTime.noon,
            title: Text(tr('help_title')),
          ),
          body: HighlandPage(
            sceneHeight: 150,
            scene: HighlandScene(
              time: DayTime.noon,
              horizon: 90,
              sun: (size) => Offset(size.width * 0.78, 44),
              sunRadius: 18,
              seed: 31,
            ),
            children: [
              for (final topic in topics)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      key: Key('help_${topic.name}'),
                      initiallyExpanded: topic == openTopic,
                      shape: const Border(),
                      leading: Icon(topic.icon, color: AppTheme.brandTeal),
                      childrenPadding:
                          const EdgeInsets.fromLTRB(18, 0, 18, 18),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Text(
                        tr('help_${topic.name}_q'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      children: [
                        Text(
                          tr('help_${topic.name}_a'),
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }
}
