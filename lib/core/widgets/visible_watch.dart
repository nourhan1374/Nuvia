import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Watches [provider] only while this screen is showing. On a hidden tab it
/// reads the last value without listening, so a fast live feed doesn't keep
/// rebuilding screens nobody can see. The screen catches up as soon as it
/// shows again (TickerMode turns back on and rebuilds it).
T watchWhileVisible<T>(BuildContext context, WidgetRef ref, ProviderListenable<T> provider) =>
    TickerMode.valuesOf(context).enabled ? ref.watch(provider) : ref.read(provider);
