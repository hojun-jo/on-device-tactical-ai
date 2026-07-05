import 'app_models.dart';

class BootstrapSnapshot {
  const BootstrapSnapshot({
    required this.corpusSummary,
    required this.auditSummary,
    required this.inferenceRuntime,
    required this.situationCards,
  });

  final BundledCorpusSummary corpusSummary;
  final AuditSummary auditSummary;
  final InferenceRuntimeSummary inferenceRuntime;
  final List<SituationCardSpec> situationCards;
}

class TacticalQueryResult {
  const TacticalQueryResult({
    required this.answer,
    required this.citations,
    required this.auditSummary,
  });

  final TacticalAnswer answer;
  final List<CitationRef> citations;
  final AuditSummary auditSummary;
}

class BootstrapAppUseCase {
  const BootstrapAppUseCase({
    required KnowledgeCorpusRepository knowledgeCorpusRepository,
    required InferenceRepository inferenceRepository,
    required LoadAuditSummaryUseCase loadAuditSummaryUseCase,
  }) : _knowledgeCorpusRepository = knowledgeCorpusRepository,
       _inferenceRepository = inferenceRepository,
       _loadAuditSummaryUseCase = loadAuditSummaryUseCase;

  final KnowledgeCorpusRepository _knowledgeCorpusRepository;
  final InferenceRepository _inferenceRepository;
  final LoadAuditSummaryUseCase _loadAuditSummaryUseCase;

  Future<BootstrapSnapshot> execute() async {
    final summary = await _knowledgeCorpusRepository.getBundledCorpusSummary();
    final auditSummary = await _loadAuditSummaryUseCase.execute();
    final inferenceRuntime = await _inferenceRepository.prepare();
    return BootstrapSnapshot(
      corpusSummary: summary,
      auditSummary: auditSummary,
      inferenceRuntime: inferenceRuntime,
      situationCards: situationCardSpecs,
    );
  }
}

class LoadAuditSummaryUseCase {
  const LoadAuditSummaryUseCase({
    required AuditRepository auditRepository,
    required SettingsRepository settingsRepository,
  }) : _auditRepository = auditRepository,
       _settingsRepository = settingsRepository;

  final AuditRepository _auditRepository;
  final SettingsRepository _settingsRepository;

  Future<AuditSummary> execute() async {
    final baseSummary = await _auditRepository.getSummary();
    final mode = await _settingsRepository.getAuditMode();
    return AuditSummary(
      auditMode: mode,
      recentQueryCount: baseSummary.recentQueryCount,
      averageLatencyMs: baseSummary.averageLatencyMs,
      lastRunAt: baseSummary.lastRunAt,
    );
  }
}

class RunTacticalQueryUseCase {
  RunTacticalQueryUseCase({
    required RetrievalRepository retrievalRepository,
    required InferenceRepository inferenceRepository,
    required AuditRepository auditRepository,
  }) : _retrievalRepository = retrievalRepository,
       _inferenceRepository = inferenceRepository,
       _auditRepository = auditRepository;

  final RetrievalRepository _retrievalRepository;
  final InferenceRepository _inferenceRepository;
  final AuditRepository _auditRepository;
  final NormalizedQueryBuilder _queryBuilder = const NormalizedQueryBuilder();

  NormalizedQuery buildQuery({
    required QueryMode queryMode,
    required String freeText,
    required String? cardType,
    required Map<String, String> situationFields,
  }) {
    return _queryBuilder.build(
      queryMode: queryMode,
      freeText: freeText,
      cardType: cardType,
      situationFields: situationFields,
    );
  }

  Future<List<RetrievalHit>> retrieve(NormalizedQuery query) {
    return _retrievalRepository.search(query);
  }

  Future<TacticalQueryResult> generateAndAudit({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
    required AuditMode auditMode,
    required Duration latency,
  }) async {
    final generation = await _inferenceRepository.generateAnswer(
      query: query,
      retrievalHits: retrievalHits,
    );
    final citations = retrievalHits
        .take(3)
        .map(
          (hit) => CitationRef(
            title: hit.title,
            sourcePdf: hit.sourcePdf,
            pageStart: hit.pageStart,
            pageEnd: hit.pageEnd,
            snippet: _shortSnippet(hit.text),
          ),
        )
        .toList(growable: false);

    final summaryText = switch (auditMode) {
      AuditMode.standard => generation.answer.coreJudgment,
      AuditMode.sensitive => null,
    };

    await _auditRepository.appendEntry(
      AuditEntry(
        createdAt: DateTime.now(),
        intent: query.intent,
        queryMode: query.queryMode,
        cardType: query.cardType,
        resultType: retrievalHits.isEmpty ? 'limited_answer' : 'answer_ready',
        latencyMs: latency.inMilliseconds,
        tokenCount: generation.tokenCount,
        hasCitation: citations.isNotEmpty,
        summaryText: summaryText,
      ),
    );

    final auditSummary = await _auditRepository.getSummary();
    return TacticalQueryResult(
      answer: generation.answer,
      citations: citations,
      auditSummary: AuditSummary(
        auditMode: auditMode,
        recentQueryCount: auditSummary.recentQueryCount,
        averageLatencyMs: auditSummary.averageLatencyMs,
        lastRunAt: auditSummary.lastRunAt,
      ),
    );
  }

  String _shortSnippet(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 180) {
      return normalized;
    }
    return '${normalized.substring(0, 177)}...';
  }
}

class NormalizedQueryBuilder {
  const NormalizedQueryBuilder();

  NormalizedQuery build({
    required QueryMode queryMode,
    required String freeText,
    required String? cardType,
    required Map<String, String> situationFields,
  }) {
    final trimmedFreeText = freeText.trim();
    final card = _findCard(cardType);

    final searchTerms = <String>{
      if (card != null) ...card.searchSeeds,
      ..._translateFreeText(trimmedFreeText),
    };
    final displaySegments = <String>[];

    for (final entry in situationFields.entries) {
      final option = _findFieldOption(entry.key, entry.value);
      if (option == null) {
        continue;
      }
      searchTerms.add(option.searchTerm);
      final label = situationFieldLabels[entry.key] ?? entry.key;
      displaySegments.add('$label: ${option.label}');
    }

    if (trimmedFreeText.isNotEmpty) {
      displaySegments.insert(0, trimmedFreeText);
    }
    if (card != null) {
      displaySegments.insert(0, card.label);
    }

    final normalizedFields = Map<String, String>.from(situationFields);
    return NormalizedQuery(
      intent: card?.intent ?? 'free_query',
      queryMode: queryMode,
      cardType: card?.id,
      freeText: trimmedFreeText,
      situationFields: normalizedFields,
      displayText: displaySegments.join(' / '),
      searchText: searchTerms.join(' '),
    );
  }

  SituationCardSpec? _findCard(String? cardType) {
    if (cardType == null) {
      return null;
    }
    for (final card in situationCardSpecs) {
      if (card.id == cardType) {
        return card;
      }
    }
    return null;
  }

  SituationFieldOption? _findFieldOption(String fieldKey, String value) {
    final options = situationFieldOptions[fieldKey];
    if (options == null) {
      return null;
    }
    for (final option in options) {
      if (option.value == value) {
        return option;
      }
    }
    return null;
  }

  List<String> _translateFreeText(String input) {
    if (input.isEmpty) {
      return const <String>[];
    }

    final lower = input.toLowerCase();
    final terms = <String>{lower};
    final mappings = <String, String>{
      '통신': 'communications',
      '두절': 'lost communications',
      '야간': 'night',
      '산악': 'mountain',
      '이동': 'movement',
      '적': 'enemy',
      '접촉': 'enemy contact',
      '보급': 'sustainment',
      '부상': 'casualty',
      '후송': 'evacuation',
      '매복': 'ambush',
      '지휘': 'command and control',
    };

    for (final entry in mappings.entries) {
      if (lower.contains(entry.key)) {
        terms.add(entry.value);
      }
    }
    return terms.toList(growable: false);
  }
}
