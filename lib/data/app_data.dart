import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_litertlm/flutter_gemma_litertlm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_models.dart';

class StoredChunk {
  const StoredChunk({
    required this.id,
    required this.docId,
    required this.title,
    required this.sourcePdf,
    required this.pageStart,
    required this.pageEnd,
    required this.text,
  });

  final String id;
  final String docId;
  final String title;
  final String sourcePdf;
  final int pageStart;
  final int pageEnd;
  final String text;
}

class BundledCorpusStoreService {
  Future<BundledCorpusSummary>? _summaryLoader;
  Future<List<StoredChunk>>? _chunkLoader;

  Future<BundledCorpusSummary> loadSummary() {
    return _summaryLoader ??= _readSummary();
  }

  Future<List<StoredChunk>> loadChunks() {
    return _chunkLoader ??= _readChunks();
  }

  Future<BundledCorpusSummary> _readSummary() async {
    final raw = await rootBundle.loadString('assets/knowledge/manifest.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final documents = (json['documents'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(
          (doc) => CorpusDocumentSummary(
            docId: doc['doc_id'] as String,
            title: doc['title'] as String,
            sourcePdf: doc['source_pdf'] as String,
            pageCount: doc['page_count'] as int,
            paragraphCount: doc['paragraph_count'] as int,
            chunkCount: doc['chunk_count'] as int,
          ),
        )
        .toList(growable: false);

    return BundledCorpusSummary(
      packId: json['pack_id'] as String,
      generatedAt: DateTime.parse(json['generated_at'] as String),
      documents: documents,
      chunkCount: json['chunk_count'] as int,
    );
  }

  Future<List<StoredChunk>> _readChunks() async {
    final raw = await rootBundle.loadString('assets/knowledge/chunks.jsonl');
    return const LineSplitter()
        .convert(raw)
        .where((line) => line.trim().isNotEmpty)
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .map(
          (json) => StoredChunk(
            id: json['id'] as String,
            docId: json['doc_id'] as String,
            title: json['title'] as String,
            sourcePdf: json['source_pdf'] as String,
            pageStart: json['page_start'] as int,
            pageEnd: json['page_end'] as int,
            text: json['text'] as String,
          ),
        )
        .toList(growable: false);
  }
}

class LocalRetrievalService {
  List<RetrievalHit> search({
    required String searchText,
    required List<StoredChunk> chunks,
    int topK = 4,
  }) {
    final queryTokens = _tokenize(searchText);
    if (queryTokens.isEmpty) {
      return const <RetrievalHit>[];
    }

    final scoredHits = <RetrievalHit>[];
    for (final chunk in chunks) {
      final score = _scoreChunk(queryTokens, chunk);
      if (score <= 0) {
        continue;
      }
      scoredHits.add(
        RetrievalHit(
          id: chunk.id,
          docId: chunk.docId,
          title: chunk.title,
          sourcePdf: chunk.sourcePdf,
          pageStart: chunk.pageStart,
          pageEnd: chunk.pageEnd,
          text: chunk.text,
          score: score,
        ),
      );
    }

    scoredHits.sort((left, right) => right.score.compareTo(left.score));
    return scoredHits.take(topK).toList(growable: false);
  }

  double _scoreChunk(Set<String> queryTokens, StoredChunk chunk) {
    final haystack = '${chunk.title} ${chunk.text}'.toLowerCase();
    var score = 0.0;

    for (final token in queryTokens) {
      final occurrences = _countOccurrences(haystack, token);
      if (occurrences == 0) {
        continue;
      }

      final isExactTerm =
          RegExp(r'[\d-]').hasMatch(token) || token.length >= 10;
      final baseWeight = isExactTerm ? 2.2 : 1.0;
      final titleBonus = chunk.title.toLowerCase().contains(token) ? 1.4 : 0.0;
      score += occurrences * baseWeight + titleBonus;
    }

    return score;
  }

  int _countOccurrences(String haystack, String needle) {
    return RegExp(RegExp.escape(needle)).allMatches(haystack).length;
  }

  Set<String> _tokenize(String value) {
    return value
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9-]+'))
        .where((token) => token.length >= 3)
        .toSet();
  }
}

class GemmaInferenceService {
  Future<InferenceRuntimeSummary>? _runtimeLoader;
  InferenceModel? _activeModel;

  Future<InferenceRuntimeSummary> ensureReady() {
    return _runtimeLoader ??= _loadRuntime();
  }

  Future<InferenceGeneration> generate({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  }) async {
    await ensureReady();
    final model = _activeModel!;
    final session = await model.createSession(
      temperature: 0.2,
      randomSeed: 7,
      topK: 24,
      topP: 0.92,
      systemInstruction: _systemInstruction,
      enableThinking: false,
    );

    try {
      await session.addQueryChunk(
        Message.text(
          text: _GemmaPromptBuilder.build(
            query: query,
            retrievalHits: retrievalHits,
          ),
          isUser: true,
        ),
      );
      final rawResponse = await session.getResponse();
      final metrics = session.getSessionMetrics();
      return InferenceGeneration(
        answer: GemmaAnswerParser.parse(
          rawResponse: rawResponse,
          query: query,
          retrievalHits: retrievalHits,
        ),
        tokenCount: metrics.outputTokens > 0
            ? metrics.outputTokens
            : _estimateTokenCount(rawResponse),
      );
    } finally {
      await session.close();
    }
  }

  Future<InferenceRuntimeSummary> _loadRuntime() async {
    try {
      FlutterGemma.logLevel = GemmaLogLevel.none;
      await FlutterGemma.initialize(
        webStorageMode: WebStorageMode.streaming,
        inferenceEngines: const [LiteRtLmEngine()],
      );
      await FlutterGemma.installModel(
        modelType: ModelType.gemma4,
        fileType: ModelFileType.litertlm,
      ).fromAsset('models/gemma-4-E2B-it.litertlm').install();

      final model = await FlutterGemma.getActiveModel(maxTokens: 1024);
      _activeModel = model;
      return InferenceRuntimeSummary(
        modelId: 'gemma-4-E2B-it',
        backendLabel: model.activeBackend?.name ?? 'auto',
        statusLabel: 'ready',
      );
    } catch (_) {
      _runtimeLoader = null;
      rethrow;
    }
  }

  static const String _systemInstruction =
      'You are an offline tactical assistant. '
      'Use only the provided references when claiming doctrine or procedure. '
      'If the references are weak or empty, say that clearly first. '
      'Answer in Korean and return strict JSON only with the requested schema.';

  int _estimateTokenCount(String rawResponse) {
    return rawResponse
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .length;
  }
}

class _GemmaPromptBuilder {
  static String build({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  }) {
    final references = retrievalHits.isEmpty
        ? '근거 없음'
        : retrievalHits
              .take(4)
              .toList(growable: false)
              .asMap()
              .entries
              .map((entry) {
                final index = entry.key + 1;
                final hit = entry.value;
                return '[$index] ${hit.title} p.${hit.pageStart}-${hit.pageEnd}\n'
                    '${_normalizeSnippet(hit.text)}';
              })
              .join('\n\n');

    final situationText = query.situationFields.entries
        .map(
          (entry) =>
              '${situationFieldLabels[entry.key] ?? entry.key}: ${entry.value}',
        )
        .join(', ');

    return '''
질의 모드: ${query.queryMode.name}
의도: ${query.intent}
카드 타입: ${query.cardType ?? 'none'}
사용자 질문: ${query.freeText.isEmpty ? query.displayText : query.freeText}
상황 필드: ${situationText.isEmpty ? 'none' : situationText}

참고 근거:
$references

반드시 아래 JSON 하나만 출력하세요. 마크다운, 코드펜스, 설명 문장은 금지합니다.
{
  "coreJudgment": "한 문장",
  "immediateActions": ["2~4개"],
  "grounds": ["1~3개, 근거 요약 또는 검색 실패 명시"],
  "cautions": ["1~3개"],
  "followUpQuestions": ["0~3개"]
}

규칙:
- 한국어로만 작성
- 근거가 없으면 coreJudgment 시작을 "검색 결과를 찾지 못했습니다."로 시작
- grounds는 제공된 참고 근거 안에서만 작성
- 답변은 짧고 절차형으로 유지
''';
  }

  static String _normalizeSnippet(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 480) {
      return normalized;
    }
    return '${normalized.substring(0, 477)}...';
  }
}

class GemmaAnswerParser {
  static TacticalAnswer parse({
    required String rawResponse,
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  }) {
    final decoded = _decodeJson(rawResponse);
    if (decoded != null) {
      return TacticalAnswer(
        coreJudgment: _nonEmptyString(
          decoded['coreJudgment'],
          fallback: retrievalHits.isEmpty
              ? '검색 결과를 찾지 못했습니다. 현재 번들 코퍼스 범위에서는 직접 근거를 찾지 못했습니다.'
              : '근거 기반으로 즉시 조치와 주의사항을 우선 정리해야 합니다.',
        ),
        immediateActions: _stringList(
          decoded['immediateActions'],
          fallback: _fallbackActions(query),
          minLength: 2,
        ),
        grounds: _stringList(
          decoded['grounds'],
          fallback: _fallbackGrounds(retrievalHits),
          minLength: 1,
        ),
        cautions: _stringList(
          decoded['cautions'],
          fallback: _fallbackCautions(query),
          minLength: 1,
        ),
        followUpQuestions: _stringList(
          decoded['followUpQuestions'],
          fallback: _fallbackFollowUps(query),
        ),
      );
    }

    final normalized = rawResponse.replaceAll(RegExp(r'\s+'), ' ').trim();
    return TacticalAnswer(
      coreJudgment: normalized.isEmpty
          ? '모델 응답이 비어 있어 근거 조각만 우선 확인해야 합니다.'
          : normalized,
      immediateActions: _fallbackActions(query),
      grounds: _fallbackGrounds(retrievalHits),
      cautions: _fallbackCautions(query),
      followUpQuestions: _fallbackFollowUps(query),
    );
  }

  static Map<String, dynamic>? _decodeJson(String rawResponse) {
    final cleaned = rawResponse
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start < 0 || end <= start) {
      return null;
    }
    try {
      return jsonDecode(cleaned.substring(start, end + 1))
          as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String _nonEmptyString(Object? value, {required String fallback}) {
    final text = (value as String?)?.trim();
    return text == null || text.isEmpty ? fallback : text;
  }

  static List<String> _stringList(
    Object? value, {
    required List<String> fallback,
    int minLength = 0,
  }) {
    final parsed = (value as List<dynamic>?)
        ?.map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    if (parsed == null || parsed.length < minLength) {
      return fallback;
    }
    return parsed;
  }

  static List<String> _fallbackActions(NormalizedQuery query) {
    final card = _findCard(query.cardType);
    final items = <String>[
      ...?card?.immediateActions.take(3),
      if (query.situationFields['communicationState'] == 'lost')
        '대체 통신과 재집결 기준을 가장 짧은 문장으로 다시 맞춘다.',
      if (query.situationFields['enemyThreat'] == 'high' ||
          query.situationFields['enemyThreat'] == 'contact')
        '노출을 줄이는 방향으로 경계와 엄호 우선순위를 다시 정한다.',
    ];
    return items.take(4).toList(growable: false);
  }

  static List<String> _fallbackGrounds(List<RetrievalHit> retrievalHits) {
    if (retrievalHits.isEmpty) {
      return const <String>[
        '검색 결과를 찾지 못했습니다. 문서번호나 장비명 같은 exact term을 넣어 다시 질의해야 합니다.',
      ];
    }
    return retrievalHits
        .take(3)
        .map(
          (hit) =>
              '${hit.title} p.${hit.pageStart}-${hit.pageEnd}: ${_compact(hit.text)}',
        )
        .toList(growable: false);
  }

  static List<String> _fallbackCautions(NormalizedQuery query) {
    final card = _findCard(query.cardType);
    final items = <String>[
      ...?card?.cautions.take(2),
      if (query.situationFields['time'] == 'night' ||
          query.situationFields['time'] == 'limited')
        '저시정 상태에서는 속도보다 통제 유지가 먼저입니다.',
      if (query.situationFields['terrain'] == 'mountain')
        '산악 지형에서는 재집결과 후송 지연을 더 보수적으로 봐야 합니다.',
    ];
    return items.take(3).toList(growable: false);
  }

  static List<String> _fallbackFollowUps(NormalizedQuery query) {
    final card = _findCard(query.cardType);
    return card?.followUpPrompts.take(3).toList(growable: false) ??
        const <String>[];
  }

  static SituationCardSpec? _findCard(String? cardType) {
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

  static String _compact(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 140) {
      return normalized;
    }
    return '${normalized.substring(0, 137)}...';
  }
}

class PreferenceStoreService {
  PreferenceStoreService(this._preferences);

  static const _auditEntriesKey = 'audit_entries';
  static const _auditModeKey = 'audit_mode';
  static const _retentionDays = 7;
  static const _maxEntries = 50;

  final SharedPreferences _preferences;

  Future<List<AuditEntry>> loadEntries() async {
    final rawEntries =
        _preferences.getStringList(_auditEntriesKey) ?? const <String>[];
    final now = DateTime.now();
    final retained = rawEntries
        .map((raw) => _decodeEntry(raw))
        .whereType<AuditEntry>()
        .where(
          (entry) => now.difference(entry.createdAt).inDays < _retentionDays,
        )
        .toList(growable: false);
    await _persistEntries(retained);
    return retained;
  }

  Future<void> saveEntry(AuditEntry entry) async {
    final entries = await loadEntries();
    final updated = <AuditEntry>[
      entry,
      ...entries,
    ].take(_maxEntries).toList(growable: false);
    await _persistEntries(updated);
  }

  Future<AuditMode> loadAuditMode() async {
    return switch (_preferences.getString(_auditModeKey)) {
      'sensitive' => AuditMode.sensitive,
      _ => AuditMode.standard,
    };
  }

  Future<void> saveAuditMode(AuditMode mode) {
    return _preferences.setString(_auditModeKey, mode.name);
  }

  AuditEntry? _decodeEntry(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return AuditEntry(
        createdAt: DateTime.parse(json['createdAt'] as String),
        intent: json['intent'] as String,
        queryMode: QueryMode.values.byName(json['queryMode'] as String),
        cardType: json['cardType'] as String?,
        resultType: json['resultType'] as String,
        latencyMs: json['latencyMs'] as int,
        tokenCount: json['tokenCount'] as int,
        hasCitation: json['hasCitation'] as bool,
        summaryText: json['summaryText'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistEntries(List<AuditEntry> entries) {
    final payload = entries
        .map(
          (entry) => jsonEncode(<String, Object?>{
            'createdAt': entry.createdAt.toIso8601String(),
            'intent': entry.intent,
            'queryMode': entry.queryMode.name,
            'cardType': entry.cardType,
            'resultType': entry.resultType,
            'latencyMs': entry.latencyMs,
            'tokenCount': entry.tokenCount,
            'hasCitation': entry.hasCitation,
            'summaryText': entry.summaryText,
          }),
        )
        .toList(growable: false);
    return _preferences.setStringList(_auditEntriesKey, payload);
  }
}

class AssetKnowledgeCorpusRepository implements KnowledgeCorpusRepository {
  const AssetKnowledgeCorpusRepository({
    required BundledCorpusStoreService corpusStoreService,
  }) : _corpusStoreService = corpusStoreService;

  final BundledCorpusStoreService _corpusStoreService;

  @override
  Future<BundledCorpusSummary> getBundledCorpusSummary() {
    return _corpusStoreService.loadSummary();
  }
}

class LocalRetrievalRepository implements RetrievalRepository {
  const LocalRetrievalRepository({
    required BundledCorpusStoreService corpusStoreService,
    required LocalRetrievalService retrievalService,
  }) : _corpusStoreService = corpusStoreService,
       _retrievalService = retrievalService;

  final BundledCorpusStoreService _corpusStoreService;
  final LocalRetrievalService _retrievalService;

  @override
  Future<List<RetrievalHit>> search(
    NormalizedQuery query, {
    int topK = 4,
  }) async {
    final chunks = await _corpusStoreService.loadChunks();
    return _retrievalService.search(
      searchText: query.searchText,
      chunks: chunks,
      topK: topK,
    );
  }
}

class GemmaInferenceRepository implements InferenceRepository {
  const GemmaInferenceRepository({
    required GemmaInferenceService inferenceService,
  }) : _inferenceService = inferenceService;

  final GemmaInferenceService _inferenceService;

  @override
  Future<InferenceRuntimeSummary> prepare() {
    return _inferenceService.ensureReady();
  }

  @override
  Future<InferenceGeneration> generateAnswer({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  }) async {
    return _inferenceService.generate(
      query: query,
      retrievalHits: retrievalHits,
    );
  }
}

class PreferenceAuditRepository implements AuditRepository {
  const PreferenceAuditRepository({
    required PreferenceStoreService preferenceStoreService,
  }) : _preferenceStoreService = preferenceStoreService;

  final PreferenceStoreService _preferenceStoreService;

  @override
  Future<void> appendEntry(AuditEntry entry) {
    return _preferenceStoreService.saveEntry(entry);
  }

  @override
  Future<List<AuditEntry>> getRecentEntries({int limit = 20}) async {
    final entries = await _preferenceStoreService.loadEntries();
    return entries.take(limit).toList(growable: false);
  }

  @override
  Future<AuditSummary> getSummary() async {
    final entries = await _preferenceStoreService.loadEntries();
    final averageLatency = entries.isEmpty
        ? 0
        : entries.fold<int>(0, (sum, entry) => sum + entry.latencyMs) ~/
              entries.length;
    return AuditSummary(
      auditMode: AuditMode.standard,
      recentQueryCount: entries.length,
      averageLatencyMs: averageLatency,
      lastRunAt: entries.isEmpty ? null : entries.first.createdAt,
    );
  }
}

class PreferenceSettingsRepository implements SettingsRepository {
  const PreferenceSettingsRepository({
    required PreferenceStoreService preferenceStoreService,
  }) : _preferenceStoreService = preferenceStoreService;

  final PreferenceStoreService _preferenceStoreService;

  @override
  Future<AuditMode> getAuditMode() {
    return _preferenceStoreService.loadAuditMode();
  }

  @override
  Future<void> setAuditMode(AuditMode mode) {
    return _preferenceStoreService.saveAuditMode(mode);
  }
}
