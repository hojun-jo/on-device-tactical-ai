import 'package:flutter/material.dart';

import '../ui/app_screens.dart';
import 'app_dependencies.dart';

class TacticalAiApp extends StatefulWidget {
  const TacticalAiApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<TacticalAiApp> createState() => _TacticalAiAppState();
}

class _TacticalAiAppState extends State<TacticalAiApp> {
  late final BootViewModel _bootViewModel;
  TacticalAssistantViewModel? _assistantViewModel;

  @override
  void initState() {
    super.initState();
    _bootViewModel = BootViewModel(
      bootstrapAppUseCase: widget.dependencies.bootstrapAppUseCase,
    )..addListener(_handleBootState);
    _bootViewModel.load();
  }

  @override
  void dispose() {
    _bootViewModel
      ..removeListener(_handleBootState)
      ..dispose();
    _assistantViewModel?.dispose();
    super.dispose();
  }

  void _handleBootState() {
    final snapshot = _bootViewModel.snapshot;
    if (snapshot == null || _assistantViewModel != null) {
      return;
    }
    setState(() {
      _assistantViewModel = TacticalAssistantViewModel(
        runTacticalQueryUseCase: widget.dependencies.runTacticalQueryUseCase,
        loadAuditSummaryUseCase: widget.dependencies.loadAuditSummaryUseCase,
        settingsRepository: widget.dependencies.settingsRepository,
        snapshot: snapshot,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final assistantViewModel = _assistantViewModel;
    return MaterialApp(
      title: 'On-Device Tactical AI',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: assistantViewModel == null
          ? BootScreen(viewModel: _bootViewModel)
          : TacticalAssistantScreen(viewModel: assistantViewModel),
    );
  }

  ThemeData _buildTheme() {
    const sand = Color(0xFFD8CEB4);
    const olive = Color(0xFF2F4638);
    const bronze = Color(0xFF9D7E4E);
    const canvas = Color(0xFFEEF0E8);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: olive,
          brightness: Brightness.light,
        ).copyWith(
          primary: olive,
          secondary: bronze,
          surface: Colors.white,
          surfaceContainerHighest: sand.withValues(alpha: 0.32),
        );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      useMaterial3: true,
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: olive.withValues(alpha: 0.08)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: sand.withValues(alpha: 0.45),
        selectedColor: olive.withValues(alpha: 0.14),
        disabledColor: sand.withValues(alpha: 0.25),
        side: BorderSide(color: olive.withValues(alpha: 0.08)),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(
          color: olive,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: olive.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: olive.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: bronze, width: 1.4),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: olive,
        centerTitle: false,
      ),
    );
  }
}
