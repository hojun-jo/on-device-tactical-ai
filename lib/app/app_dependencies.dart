import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_data.dart';
import '../domain/app_models.dart';
import '../domain/use_cases.dart';

class AppDependencies {
  AppDependencies._({
    required this.bootstrapAppUseCase,
    required this.runTacticalQueryUseCase,
    required this.loadAuditSummaryUseCase,
    required this.settingsRepository,
  });

  final BootstrapAppUseCase bootstrapAppUseCase;
  final RunTacticalQueryUseCase runTacticalQueryUseCase;
  final LoadAuditSummaryUseCase loadAuditSummaryUseCase;
  final SettingsRepository settingsRepository;

  static Future<AppDependencies> create() async {
    final preferences = await SharedPreferences.getInstance();
    final corpusStoreService = BundledCorpusStoreService();
    final retrievalService = LocalRetrievalService();
    final inferenceService = GemmaInferenceService();
    final preferenceStoreService = PreferenceStoreService(preferences);

    final knowledgeCorpusRepository = AssetKnowledgeCorpusRepository(
      corpusStoreService: corpusStoreService,
    );
    final retrievalRepository = LocalRetrievalRepository(
      corpusStoreService: corpusStoreService,
      retrievalService: retrievalService,
    );
    final inferenceRepository = GemmaInferenceRepository(
      inferenceService: inferenceService,
    );
    final auditRepository = PreferenceAuditRepository(
      preferenceStoreService: preferenceStoreService,
    );
    final settingsRepository = PreferenceSettingsRepository(
      preferenceStoreService: preferenceStoreService,
    );

    final loadAuditSummaryUseCase = LoadAuditSummaryUseCase(
      auditRepository: auditRepository,
      settingsRepository: settingsRepository,
    );

    return AppDependencies._(
      bootstrapAppUseCase: BootstrapAppUseCase(
        knowledgeCorpusRepository: knowledgeCorpusRepository,
        inferenceRepository: inferenceRepository,
        loadAuditSummaryUseCase: loadAuditSummaryUseCase,
      ),
      runTacticalQueryUseCase: RunTacticalQueryUseCase(
        retrievalRepository: retrievalRepository,
        inferenceRepository: inferenceRepository,
        auditRepository: auditRepository,
      ),
      loadAuditSummaryUseCase: loadAuditSummaryUseCase,
      settingsRepository: settingsRepository,
    );
  }
}
