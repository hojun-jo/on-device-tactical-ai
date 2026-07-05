import 'package:flutter/material.dart';

import '../domain/app_models.dart';
import '../domain/use_cases.dart';

class BootViewModel extends ChangeNotifier {
  BootViewModel({required BootstrapAppUseCase bootstrapAppUseCase})
    : _bootstrapAppUseCase = bootstrapAppUseCase;

  final BootstrapAppUseCase _bootstrapAppUseCase;

  bool _isLoading = false;
  String? _errorMessage;
  BootstrapSnapshot? _snapshot;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  BootstrapSnapshot? get snapshot => _snapshot;

  Future<void> load() async {
    if (_isLoading) {
      return;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _snapshot = await _bootstrapAppUseCase.execute();
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

class BootScreen extends StatelessWidget {
  const BootScreen({super.key, required this.viewModel});

  final BootViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFF24342C), Color(0xFF6D5A39)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ListenableBuilder(
                  listenable: viewModel,
                  builder: (context, child) {
                    final snapshot = viewModel.snapshot;
                    return Card(
                      color: Colors.white.withValues(alpha: 0.92),
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'On-Device Tactical AI',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '오프라인 코퍼스와 질의 환경을 초기화합니다.',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 24),
                            if (viewModel.isLoading)
                              const Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text('번들 코퍼스와 로컬 설정을 점검하는 중입니다.'),
                                  ),
                                ],
                              )
                            else if (viewModel.errorMessage != null)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '초기화 실패',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(viewModel.errorMessage!),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: viewModel.load,
                                    child: const Text('다시 시도'),
                                  ),
                                ],
                              )
                            else if (snapshot != null)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '준비 완료',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: <Widget>[
                                      _BootStat(
                                        label: '문서',
                                        value:
                                            '${snapshot.corpusSummary.documents.length}종',
                                      ),
                                      _BootStat(
                                        label: '청크',
                                        value:
                                            '${snapshot.corpusSummary.chunkCount}개',
                                      ),
                                      _BootStat(
                                        label: '상황 카드',
                                        value:
                                            '${snapshot.situationCards.length}종',
                                      ),
                                      _BootStat(
                                        label: '모델',
                                        value:
                                            snapshot.inferenceRuntime.modelId,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    '런타임: ${snapshot.inferenceRuntime.backendLabel} · ${snapshot.inferenceRuntime.statusLabel}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BootStat extends StatelessWidget {
  const _BootStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 2),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class TacticalAssistantState {
  const TacticalAssistantState({
    required this.phase,
    required this.queryMode,
    required this.queryText,
    required this.selectedCardId,
    required this.situationFields,
    required this.retrievalHits,
    required this.citations,
    required this.answer,
    required this.corpusSummary,
    required this.inferenceRuntime,
    required this.auditSummary,
    required this.situationCards,
    required this.hasSearched,
    required this.errorMessage,
  });

  final TacticalAssistantPhase phase;
  final QueryMode queryMode;
  final String queryText;
  final String? selectedCardId;
  final Map<String, String> situationFields;
  final List<RetrievalHit> retrievalHits;
  final List<CitationRef> citations;
  final TacticalAnswer? answer;
  final BundledCorpusSummary corpusSummary;
  final InferenceRuntimeSummary inferenceRuntime;
  final AuditSummary auditSummary;
  final List<SituationCardSpec> situationCards;
  final bool hasSearched;
  final String? errorMessage;

  static const Object _sentinel = Object();

  TacticalAssistantState copyWith({
    TacticalAssistantPhase? phase,
    QueryMode? queryMode,
    String? queryText,
    Object? selectedCardId = _sentinel,
    Map<String, String>? situationFields,
    List<RetrievalHit>? retrievalHits,
    List<CitationRef>? citations,
    Object? answer = _sentinel,
    BundledCorpusSummary? corpusSummary,
    InferenceRuntimeSummary? inferenceRuntime,
    AuditSummary? auditSummary,
    List<SituationCardSpec>? situationCards,
    bool? hasSearched,
    Object? errorMessage = _sentinel,
  }) {
    return TacticalAssistantState(
      phase: phase ?? this.phase,
      queryMode: queryMode ?? this.queryMode,
      queryText: queryText ?? this.queryText,
      selectedCardId: identical(selectedCardId, _sentinel)
          ? this.selectedCardId
          : selectedCardId as String?,
      situationFields: situationFields ?? this.situationFields,
      retrievalHits: retrievalHits ?? this.retrievalHits,
      citations: citations ?? this.citations,
      answer: identical(answer, _sentinel)
          ? this.answer
          : answer as TacticalAnswer?,
      corpusSummary: corpusSummary ?? this.corpusSummary,
      inferenceRuntime: inferenceRuntime ?? this.inferenceRuntime,
      auditSummary: auditSummary ?? this.auditSummary,
      situationCards: situationCards ?? this.situationCards,
      hasSearched: hasSearched ?? this.hasSearched,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

class TacticalAssistantViewModel extends ChangeNotifier {
  TacticalAssistantViewModel({
    required RunTacticalQueryUseCase runTacticalQueryUseCase,
    required LoadAuditSummaryUseCase loadAuditSummaryUseCase,
    required SettingsRepository settingsRepository,
    required BootstrapSnapshot snapshot,
  }) : _runTacticalQueryUseCase = runTacticalQueryUseCase,
       _loadAuditSummaryUseCase = loadAuditSummaryUseCase,
       _settingsRepository = settingsRepository,
       _state = TacticalAssistantState(
         phase: TacticalAssistantPhase.ready,
         queryMode: QueryMode.situationCard,
         queryText: '',
         selectedCardId: situationCardSpecs.first.id,
         situationFields: <String, String>{
           'terrain': 'mountain',
           'time': 'night',
           'enemyThreat': 'unknown',
           'communicationState': 'lost',
           'supplyState': 'limited',
         },
         retrievalHits: const <RetrievalHit>[],
         citations: const <CitationRef>[],
         answer: null,
         corpusSummary: snapshot.corpusSummary,
         inferenceRuntime: snapshot.inferenceRuntime,
         auditSummary: snapshot.auditSummary,
         situationCards: snapshot.situationCards,
         hasSearched: false,
         errorMessage: null,
       );

  final RunTacticalQueryUseCase _runTacticalQueryUseCase;
  final LoadAuditSummaryUseCase _loadAuditSummaryUseCase;
  final SettingsRepository _settingsRepository;

  TacticalAssistantState _state;
  TacticalAssistantState get state => _state;

  void setQueryMode(QueryMode mode) {
    _state = _state.copyWith(queryMode: mode, errorMessage: null);
    notifyListeners();
  }

  void updateQueryText(String value) {
    _state = _state.copyWith(queryText: value, errorMessage: null);
    notifyListeners();
  }

  void selectCard(String? cardId) {
    if (cardId == null) {
      return;
    }
    _state = _state.copyWith(selectedCardId: cardId, errorMessage: null);
    notifyListeners();
  }

  void updateSituationField(String fieldKey, String? value) {
    if (value == null) {
      return;
    }
    final nextFields = Map<String, String>.from(_state.situationFields);
    nextFields[fieldKey] = value;
    _state = _state.copyWith(situationFields: nextFields, errorMessage: null);
    notifyListeners();
  }

  Future<void> setSensitiveAuditMode(bool enabled) async {
    final nextMode = enabled ? AuditMode.sensitive : AuditMode.standard;
    await _settingsRepository.setAuditMode(nextMode);
    final summary = await _loadAuditSummaryUseCase.execute();
    _state = _state.copyWith(auditSummary: summary);
    notifyListeners();
  }

  Future<void> runQuery() async {
    final validationError = _validate();
    if (validationError != null) {
      _state = _state.copyWith(
        phase: TacticalAssistantPhase.error,
        errorMessage: validationError,
      );
      notifyListeners();
      return;
    }

    final query = _runTacticalQueryUseCase.buildQuery(
      queryMode: _state.queryMode,
      freeText: _state.queryText,
      cardType: _state.queryMode == QueryMode.situationCard
          ? _state.selectedCardId
          : null,
      situationFields: _state.queryMode == QueryMode.situationCard
          ? _state.situationFields
          : const <String, String>{},
    );

    final stopwatch = Stopwatch()..start();
    _state = _state.copyWith(
      phase: TacticalAssistantPhase.retrieving,
      hasSearched: true,
      errorMessage: null,
      retrievalHits: const <RetrievalHit>[],
      citations: const <CitationRef>[],
      answer: null,
    );
    notifyListeners();

    try {
      final hits = await _runTacticalQueryUseCase.retrieve(query);
      _state = _state.copyWith(
        phase: TacticalAssistantPhase.generating,
        retrievalHits: hits,
      );
      notifyListeners();

      final result = await _runTacticalQueryUseCase.generateAndAudit(
        query: query,
        retrievalHits: hits,
        auditMode: _state.auditSummary.auditMode,
        latency: stopwatch.elapsed,
      );

      _state = _state.copyWith(
        phase: TacticalAssistantPhase.answerReady,
        answer: result.answer,
        citations: result.citations,
        auditSummary: result.auditSummary,
      );
    } catch (error) {
      _state = _state.copyWith(
        phase: TacticalAssistantPhase.error,
        errorMessage: error.toString(),
      );
    } finally {
      notifyListeners();
    }
  }

  String? _validate() {
    if (_state.queryMode == QueryMode.freeText &&
        _state.queryText.trim().isEmpty) {
      return '자유 질의를 입력하세요.';
    }
    if (_state.queryMode == QueryMode.situationCard) {
      if (_state.selectedCardId == null) {
        return '상황 카드를 선택하세요.';
      }
      for (final key in situationFieldLabels.keys) {
        if (!_state.situationFields.containsKey(key)) {
          return '${situationFieldLabels[key]} 값을 채우세요.';
        }
      }
    }
    return null;
  }
}

class TacticalAssistantScreen extends StatelessWidget {
  const TacticalAssistantScreen({super.key, required this.viewModel});

  final TacticalAssistantViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('On-Device Tactical AI')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, child) {
            final state = viewModel.state;
            return LayoutBuilder(
              builder: (context, constraints) {
                final largeLayout = constraints.maxWidth >= 1080;
                if (largeLayout) {
                  return Row(
                    children: <Widget>[
                      SizedBox(
                        width: 420,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 12, 20),
                          child: Column(
                            children: _buildLeftColumn(context, state),
                          ),
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 8, 20, 20),
                          child: Column(
                            children: _buildRightColumn(context, state),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    ..._buildLeftColumn(context, state),
                    const SizedBox(height: 16),
                    ..._buildRightColumn(context, state),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildLeftColumn(
    BuildContext context,
    TacticalAssistantState state,
  ) {
    return <Widget>[
      _SectionCard(
        title: '질의 입력',
        child: _QueryPanel(viewModel: viewModel, state: state),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: '상황 카드',
        child: _SituationCardPanel(viewModel: viewModel, state: state),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: '코퍼스 상태',
        child: _CorpusPanel(state: state),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: '감사 로그',
        child: _AuditPanel(viewModel: viewModel, state: state),
      ),
    ];
  }

  List<Widget> _buildRightColumn(
    BuildContext context,
    TacticalAssistantState state,
  ) {
    return <Widget>[
      _SectionCard(
        title: '응답',
        child: _AnswerPanel(state: state),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: '근거 조각',
        child: _CitationPanel(state: state),
      ),
    ];
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _QueryPanel extends StatelessWidget {
  const _QueryPanel({required this.viewModel, required this.state});

  final TacticalAssistantViewModel viewModel;
  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            ChoiceChip(
              label: const Text('상황 카드'),
              selected: state.queryMode == QueryMode.situationCard,
              onSelected: (_) =>
                  viewModel.setQueryMode(QueryMode.situationCard),
            ),
            ChoiceChip(
              label: const Text('자유 질의'),
              selected: state.queryMode == QueryMode.freeText,
              onSelected: (_) => viewModel.setQueryMode(QueryMode.freeText),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          minLines: 3,
          maxLines: 5,
          onChanged: viewModel.updateQueryText,
          decoration: InputDecoration(
            labelText: state.queryMode == QueryMode.freeText ? '질문' : '보조 문맥',
            hintText: state.queryMode == QueryMode.freeText
                ? '예: 야간 산악 이동 중 통신 두절 시 우선 조치는?'
                : '상황 카드를 보완할 짧은 문장을 입력하세요.',
          ),
        ),
        const SizedBox(height: 14),
        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              state.errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: FilledButton.icon(
                onPressed:
                    state.phase == TacticalAssistantPhase.retrieving ||
                        state.phase == TacticalAssistantPhase.generating
                    ? null
                    : viewModel.runQuery,
                icon: const Icon(Icons.play_arrow),
                label: Text(_runButtonLabel(state.phase)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _runButtonLabel(TacticalAssistantPhase phase) {
    return switch (phase) {
      TacticalAssistantPhase.retrieving => '검색 중...',
      TacticalAssistantPhase.generating => '응답 생성 중...',
      _ => '질의 실행',
    };
  }
}

class _SituationCardPanel extends StatelessWidget {
  const _SituationCardPanel({required this.viewModel, required this.state});

  final TacticalAssistantViewModel viewModel;
  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    if (state.queryMode != QueryMode.situationCard) {
      return Text(
        '자유 질의 모드에서는 상황 카드 입력을 생략합니다.',
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    final selectedCard = state.situationCards.firstWhere(
      (card) => card.id == state.selectedCardId,
      orElse: () => state.situationCards.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DropdownButtonFormField<String>(
          initialValue: state.selectedCardId,
          decoration: const InputDecoration(labelText: '카드 종류'),
          items: state.situationCards
              .map(
                (card) => DropdownMenuItem<String>(
                  value: card.id,
                  child: Text(card.label),
                ),
              )
              .toList(growable: false),
          onChanged: viewModel.selectCard,
        ),
        const SizedBox(height: 12),
        Text(
          selectedCard.description,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ...situationFieldLabels.entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: state.situationFields[entry.key],
              decoration: InputDecoration(labelText: entry.value),
              items: situationFieldOptions[entry.key]!
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option.value,
                      child: Text(option.label),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) =>
                  viewModel.updateSituationField(entry.key, value),
            ),
          ),
        ),
      ],
    );
  }
}

class _CorpusPanel extends StatelessWidget {
  const _CorpusPanel({required this.state});

  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    final summary = state.corpusSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('팩 ID: ${summary.packId}'),
        const SizedBox(height: 6),
        Text('문서 ${summary.documents.length}종 · 청크 ${summary.chunkCount}개'),
        const SizedBox(height: 6),
        Text(
          '모델 ${state.inferenceRuntime.modelId} · ${state.inferenceRuntime.backendLabel} · ${state.inferenceRuntime.statusLabel}',
        ),
        const SizedBox(height: 14),
        ...summary.documents.map(
          (doc) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      doc.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${doc.pageCount}p · ${doc.chunkCount} chunks'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AuditPanel extends StatelessWidget {
  const _AuditPanel({required this.viewModel, required this.state});

  final TacticalAssistantViewModel viewModel;
  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    final summary = state.auditSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: summary.auditMode == AuditMode.sensitive,
          onChanged: viewModel.setSensitiveAuditMode,
          title: const Text('민감 로그 축약'),
          subtitle: const Text('ON이면 summaryText를 저장하지 않습니다.'),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            _AuditStat(label: '최근 질의', value: '${summary.recentQueryCount}건'),
            _AuditStat(label: '평균 응답', value: '${summary.averageLatencyMs}ms'),
            _AuditStat(
              label: '최근 실행',
              value: summary.lastRunAt == null
                  ? '없음'
                  : '${summary.lastRunAt!.hour.toString().padLeft(2, '0')}:${summary.lastRunAt!.minute.toString().padLeft(2, '0')}',
            ),
          ],
        ),
      ],
    );
  }
}

class _AuditStat extends StatelessWidget {
  const _AuditStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 2),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerPanel extends StatelessWidget {
  const _AnswerPanel({required this.state});

  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    if (!state.hasSearched) {
      return const Text('질의를 실행하면 구조화된 답변이 여기에 표시됩니다.');
    }

    if (state.phase == TacticalAssistantPhase.retrieving ||
        state.phase == TacticalAssistantPhase.generating) {
      return const Row(
        children: <Widget>[
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Expanded(child: Text('검색 근거와 응답을 구성하는 중입니다.')),
        ],
      );
    }

    final answer = state.answer;
    if (answer == null) {
      return Text(state.errorMessage ?? '응답을 만들지 못했습니다.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _AnswerBlock(title: '핵심 판단', body: SelectableText(answer.coreJudgment)),
        const SizedBox(height: 16),
        _AnswerBlock(
          title: '즉시 조치',
          body: _BulletList(items: answer.immediateActions),
        ),
        const SizedBox(height: 16),
        _AnswerBlock(
          title: '근거',
          body: _BulletList(items: answer.grounds),
        ),
        const SizedBox(height: 16),
        _AnswerBlock(
          title: '주의사항',
          body: _BulletList(items: answer.cautions),
        ),
        if (answer.followUpQuestions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _AnswerBlock(
            title: '후속 질문',
            body: _BulletList(items: answer.followUpQuestions),
          ),
        ],
      ],
    );
  }
}

class _AnswerBlock extends StatelessWidget {
  const _AnswerBlock({required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            body,
          ],
        ),
      ),
    );
  }
}

class _BulletList extends StatelessWidget {
  const _BulletList({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items
          .map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('• '),
                  Expanded(child: Text(item)),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _CitationPanel extends StatelessWidget {
  const _CitationPanel({required this.state});

  final TacticalAssistantState state;

  @override
  Widget build(BuildContext context) {
    if (!state.hasSearched) {
      return const Text('검색 전에는 근거 조각이 없습니다.');
    }
    if (state.retrievalHits.isEmpty) {
      return const Text('현재 질의에서 일치한 근거 조각을 찾지 못했습니다.');
    }

    return Column(
      children: state.retrievalHits
          .map(
            (hit) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.10),
                  ),
                  color: Colors.white,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              hit.title,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            'score ${hit.score.toStringAsFixed(1)}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${hit.sourcePdf} · p.${hit.pageStart}-${hit.pageEnd}',
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _snippet(hit.text),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  String _snippet(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 280) {
      return normalized;
    }
    return '${normalized.substring(0, 277)}...';
  }
}
