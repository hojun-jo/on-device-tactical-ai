enum QueryMode { freeText, situationCard }

enum TacticalAssistantPhase {
  booting,
  ready,
  retrieving,
  generating,
  answerReady,
  error,
}

enum AuditMode { standard, sensitive }

class CorpusDocumentSummary {
  const CorpusDocumentSummary({
    required this.docId,
    required this.title,
    required this.sourcePdf,
    required this.pageCount,
    required this.paragraphCount,
    required this.chunkCount,
  });

  final String docId;
  final String title;
  final String sourcePdf;
  final int pageCount;
  final int paragraphCount;
  final int chunkCount;
}

class BundledCorpusSummary {
  const BundledCorpusSummary({
    required this.packId,
    required this.generatedAt,
    required this.documents,
    required this.chunkCount,
  });

  final String packId;
  final DateTime generatedAt;
  final List<CorpusDocumentSummary> documents;
  final int chunkCount;
}

class InferenceRuntimeSummary {
  const InferenceRuntimeSummary({
    required this.modelId,
    required this.backendLabel,
    required this.statusLabel,
  });

  final String modelId;
  final String backendLabel;
  final String statusLabel;
}

class RetrievalHit {
  const RetrievalHit({
    required this.id,
    required this.docId,
    required this.title,
    required this.sourcePdf,
    required this.pageStart,
    required this.pageEnd,
    required this.text,
    required this.score,
  });

  final String id;
  final String docId;
  final String title;
  final String sourcePdf;
  final int pageStart;
  final int pageEnd;
  final String text;
  final double score;
}

class CitationRef {
  const CitationRef({
    required this.title,
    required this.sourcePdf,
    required this.pageStart,
    required this.pageEnd,
    required this.snippet,
  });

  final String title;
  final String sourcePdf;
  final int pageStart;
  final int pageEnd;
  final String snippet;
}

class TacticalAnswer {
  const TacticalAnswer({
    required this.coreJudgment,
    required this.immediateActions,
    required this.grounds,
    required this.cautions,
    required this.followUpQuestions,
  });

  final String coreJudgment;
  final List<String> immediateActions;
  final List<String> grounds;
  final List<String> cautions;
  final List<String> followUpQuestions;
}

class InferenceGeneration {
  const InferenceGeneration({required this.answer, required this.tokenCount});

  final TacticalAnswer answer;
  final int tokenCount;
}

class AuditEntry {
  const AuditEntry({
    required this.createdAt,
    required this.intent,
    required this.queryMode,
    required this.cardType,
    required this.resultType,
    required this.latencyMs,
    required this.tokenCount,
    required this.hasCitation,
    required this.summaryText,
  });

  final DateTime createdAt;
  final String intent;
  final QueryMode queryMode;
  final String? cardType;
  final String resultType;
  final int latencyMs;
  final int tokenCount;
  final bool hasCitation;
  final String? summaryText;
}

class AuditSummary {
  const AuditSummary({
    required this.auditMode,
    required this.recentQueryCount,
    required this.averageLatencyMs,
    required this.lastRunAt,
  });

  final AuditMode auditMode;
  final int recentQueryCount;
  final int averageLatencyMs;
  final DateTime? lastRunAt;
}

class SituationCardSpec {
  const SituationCardSpec({
    required this.id,
    required this.label,
    required this.intent,
    required this.description,
    required this.searchSeeds,
    required this.immediateActions,
    required this.cautions,
    required this.followUpPrompts,
  });

  final String id;
  final String label;
  final String intent;
  final String description;
  final List<String> searchSeeds;
  final List<String> immediateActions;
  final List<String> cautions;
  final List<String> followUpPrompts;
}

class SituationFieldOption {
  const SituationFieldOption({
    required this.value,
    required this.label,
    required this.searchTerm,
  });

  final String value;
  final String label;
  final String searchTerm;
}

class NormalizedQuery {
  const NormalizedQuery({
    required this.intent,
    required this.queryMode,
    required this.cardType,
    required this.freeText,
    required this.situationFields,
    required this.displayText,
    required this.searchText,
  });

  final String intent;
  final QueryMode queryMode;
  final String? cardType;
  final String freeText;
  final Map<String, String> situationFields;
  final String displayText;
  final String searchText;
}

abstract interface class KnowledgeCorpusRepository {
  Future<BundledCorpusSummary> getBundledCorpusSummary();
}

abstract interface class RetrievalRepository {
  Future<List<RetrievalHit>> search(NormalizedQuery query, {int topK = 4});
}

abstract interface class InferenceRepository {
  Future<InferenceRuntimeSummary> prepare();

  Future<InferenceGeneration> generateAnswer({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  });
}

abstract interface class AuditRepository {
  Future<void> appendEntry(AuditEntry entry);
  Future<List<AuditEntry>> getRecentEntries({int limit = 20});
  Future<AuditSummary> getSummary();
}

abstract interface class SettingsRepository {
  Future<AuditMode> getAuditMode();
  Future<void> setAuditMode(AuditMode mode);
}

const Map<String, String> situationFieldLabels = <String, String>{
  'terrain': '지형',
  'time': '시간대',
  'enemyThreat': '적 위협',
  'communicationState': '통신 상태',
  'supplyState': '보급 상태',
};

const Map<String, List<SituationFieldOption>>
situationFieldOptions = <String, List<SituationFieldOption>>{
  'terrain': <SituationFieldOption>[
    SituationFieldOption(
      value: 'mountain',
      label: '산악',
      searchTerm: 'mountain',
    ),
    SituationFieldOption(value: 'urban', label: '도심', searchTerm: 'urban'),
    SituationFieldOption(value: 'forest', label: '수림', searchTerm: 'forest'),
    SituationFieldOption(
      value: 'open',
      label: '개활지',
      searchTerm: 'open terrain',
    ),
    SituationFieldOption(value: 'desert', label: '사막', searchTerm: 'desert'),
  ],
  'time': <SituationFieldOption>[
    SituationFieldOption(value: 'day', label: '주간', searchTerm: 'day'),
    SituationFieldOption(value: 'night', label: '야간', searchTerm: 'night'),
    SituationFieldOption(value: 'dawn', label: '새벽', searchTerm: 'dawn'),
    SituationFieldOption(
      value: 'limited',
      label: '저시정',
      searchTerm: 'limited visibility',
    ),
  ],
  'enemyThreat': <SituationFieldOption>[
    SituationFieldOption(
      value: 'unknown',
      label: '불명',
      searchTerm: 'unknown threat',
    ),
    SituationFieldOption(value: 'low', label: '낮음', searchTerm: 'low threat'),
    SituationFieldOption(
      value: 'contact',
      label: '접촉 중',
      searchTerm: 'enemy contact',
    ),
    SituationFieldOption(
      value: 'high',
      label: '고위협',
      searchTerm: 'high threat',
    ),
  ],
  'communicationState': <SituationFieldOption>[
    SituationFieldOption(
      value: 'stable',
      label: '정상',
      searchTerm: 'communications',
    ),
    SituationFieldOption(
      value: 'degraded',
      label: '간헐',
      searchTerm: 'degraded communications',
    ),
    SituationFieldOption(
      value: 'lost',
      label: '두절',
      searchTerm: 'lost communications',
    ),
  ],
  'supplyState': <SituationFieldOption>[
    SituationFieldOption(
      value: 'stable',
      label: '충분',
      searchTerm: 'sustainment ready',
    ),
    SituationFieldOption(
      value: 'limited',
      label: '제한',
      searchTerm: 'limited sustainment',
    ),
    SituationFieldOption(value: 'low', label: '부족', searchTerm: 'low supply'),
    SituationFieldOption(
      value: 'critical',
      label: '위기',
      searchTerm: 'critical supply',
    ),
  ],
};

const List<SituationCardSpec> situationCardSpecs = <SituationCardSpec>[
  SituationCardSpec(
    id: 'lost_comm_response',
    label: '통신 두절 대응',
    intent: 'lost_comm_response',
    description: '지휘통신 상실 시 우선 조치 순서를 빠르게 정리합니다.',
    searchSeeds: <String>[
      'communications',
      'command and control',
      'security',
      'operations',
    ],
    immediateActions: <String>[
      '현 위치와 분산 여부를 먼저 확인하고 통신 재개 시도를 짧은 주기로 반복한다.',
      '대체 통신수단과 사전 합의된 신호 절차를 적용한다.',
      '통신 복구 전까지 임무 지속 기준과 중단 기준을 분리해 팀에 다시 전파한다.',
    ],
    cautions: <String>[
      '통신 복구 시도만 반복하다 경계와 이동 통제를 놓치지 않는다.',
      '복구 불가 시 독단적 기동보다 사전 지침과 최소 노출 원칙을 우선한다.',
    ],
    followUpPrompts: <String>[
      '대체 통신수단이 없을 때 집결 기준은 무엇인가?',
      '통신 두절 중 보고 우선순위를 어떻게 줄일까?',
      '소부대 분산 상태에서 재결합 기준을 어떻게 둘까?',
    ],
  ),
  SituationCardSpec(
    id: 'night_movement',
    label: '야간 이동',
    intent: 'night_movement',
    description: '야간 이동 시 통제, 식별, 보안 중심으로 정리합니다.',
    searchSeeds: <String>['movement', 'night', 'control measures', 'security'],
    immediateActions: <String>[
      '이동 개시 전에 기준점, 속도, 간격, 재집결 지점을 다시 확인한다.',
      '식별 신호와 오인사격 방지 절차를 짧게 재점검한다.',
      '선두와 후미의 통제 단위를 지정해 속도 저하 시 즉시 조정한다.',
    ],
    cautions: <String>[
      '야간에는 관측 저하로 간격 붕괴와 방향 상실이 동시에 생기기 쉽다.',
      '조명 사용은 노출과 통제 이익을 같이 따져 최소화한다.',
    ],
    followUpPrompts: <String>[
      '산악 야간 이동에서 재집결 기준을 어떻게 둘까?',
      '야간 이동 중 적 접촉 시 우선 조치는 무엇인가?',
      '저시정에서 선두 통제를 어떻게 단순화할까?',
    ],
  ),
  SituationCardSpec(
    id: 'ambush_response',
    label: '매복 접촉 대응',
    intent: 'ambush_response',
    description: '갑작스러운 적 접촉 시 즉응 조치와 재편성 포인트를 정리합니다.',
    searchSeeds: <String>['enemy contact', 'security', 'operations', 'control'],
    immediateActions: <String>[
      '접촉 방향과 화력 집중 지점을 즉시 공유한다.',
      '은폐와 반응 화력을 동시에 확보하고 팀 분산을 통제한다.',
      '이탈 또는 돌파 기준을 짧은 명령으로 재확인한다.',
    ],
    cautions: <String>[
      '초기 화력 대응 중 지휘통제가 끊기면 소부대가 각개 행동으로 흐르기 쉽다.',
      '부상자 처리와 화력 대응의 우선순위를 현 상황에 맞춰 분리한다.',
    ],
    followUpPrompts: <String>[
      '매복 접촉 후 재편성 순서는 무엇인가?',
      '측방 경계는 누가 맡아야 하나?',
      '후속 보고는 어느 수준까지 축약할까?',
    ],
  ),
  SituationCardSpec(
    id: 'casualty_evacuation',
    label: '부상자 후송',
    intent: 'casualty_evacuation',
    description: '부상자 발생 시 안전 확보와 이동 우선순위를 정리합니다.',
    searchSeeds: <String>['medical', 'movement', 'security', 'sustainment'],
    immediateActions: <String>[
      '현장 안전 확보 뒤 응급 처치와 이동 가능 여부를 먼저 분류한다.',
      '후송 경로와 엄호 인원을 분리해 지정한다.',
      '후송 중에도 임무 지속 최소 전력을 남긴다.',
    ],
    cautions: <String>[
      '후송만 강조하다 경계가 무너지면 추가 피해가 커질 수 있다.',
      '환자 상태와 이동 속도 기준을 섞어 판단하지 않는다.',
    ],
    followUpPrompts: <String>[
      '후송 중 통신 두절이면 보고는 어떻게 축약할까?',
      '야간 후송 경로 선택 기준은 무엇인가?',
      '적 위협이 높을 때 후송 우선순위는 어떻게 바뀌나?',
    ],
  ),
  SituationCardSpec(
    id: 'resupply_delay',
    label: '보급 지연',
    intent: 'resupply_delay',
    description: '보급 부족 시 임무 조정과 우선순위 재설정을 돕습니다.',
    searchSeeds: <String>['sustainment', 'operations', 'priorities', 'control'],
    immediateActions: <String>[
      '현재 보유량과 임무 필수 소모 항목을 즉시 다시 산정한다.',
      '중단 가능한 활동과 계속해야 할 활동을 분리한다.',
      '보급 도착 전까지 대체 자원과 절약 기준을 팀에 다시 전파한다.',
    ],
    cautions: <String>[
      '보급 부족 상태에서 계획을 그대로 유지하면 이동과 경계 모두 흔들린다.',
      '우선순위 변경은 반드시 전체 팀이 같은 기준을 보게 해야 한다.',
    ],
    followUpPrompts: <String>[
      '보급 부족 시 감축 가능한 활동은 무엇인가?',
      '재보급 지연이 길어질 때 경계 체계는 어떻게 줄일까?',
      '보급 부족과 적 위협이 동시에 높을 때 우선순위는 무엇인가?',
    ],
  ),
];
