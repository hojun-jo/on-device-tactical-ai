import 'package:flutter_test/flutter_test.dart';
import 'package:on_device_tactical_ai/data/app_data.dart';
import 'package:on_device_tactical_ai/domain/app_models.dart';
import 'package:on_device_tactical_ai/domain/use_cases.dart';

void main() {
  group('NormalizedQueryBuilder', () {
    test('adds English search terms for Korean tactical prompt', () {
      const builder = NormalizedQueryBuilder();

      final query = builder.build(
        queryMode: QueryMode.situationCard,
        freeText: '야간 산악 이동 중 통신 두절',
        cardType: 'lost_comm_response',
        situationFields: const <String, String>{
          'terrain': 'mountain',
          'time': 'night',
          'enemyThreat': 'unknown',
          'communicationState': 'lost',
          'supplyState': 'limited',
        },
      );

      expect(query.searchText, contains('communications'));
      expect(query.searchText, contains('night'));
      expect(query.searchText, contains('mountain'));
    });
  });

  group('LocalRetrievalService', () {
    test('ranks matching doctrine chunk first', () {
      final service = LocalRetrievalService();
      final hits = service.search(
        searchText: 'communications command and control night movement',
        chunks: const <StoredChunk>[
          StoredChunk(
            id: '1',
            docId: 'doc-a',
            title: 'Command and control doctrine',
            sourcePdf: 'a.pdf',
            pageStart: 1,
            pageEnd: 2,
            text:
                'Communications and command and control are central to night movement.',
          ),
          StoredChunk(
            id: '2',
            docId: 'doc-b',
            title: 'Medical doctrine',
            sourcePdf: 'b.pdf',
            pageStart: 3,
            pageEnd: 4,
            text: 'Casualty evacuation and treatment principles.',
          ),
        ],
      );

      expect(hits, isNotEmpty);
      expect(hits.first.id, '1');
    });
  });

  group('GemmaAnswerParser', () {
    test('parses structured JSON into fixed answer sections', () {
      const query = NormalizedQuery(
        intent: 'lost_comm_response',
        queryMode: QueryMode.situationCard,
        cardType: 'lost_comm_response',
        freeText: '',
        situationFields: <String, String>{
          'terrain': 'mountain',
          'time': 'night',
          'enemyThreat': 'unknown',
          'communicationState': 'lost',
          'supplyState': 'limited',
        },
        displayText: '통신 두절 대응',
        searchText: 'communications mountain night',
      );

      final answer = GemmaAnswerParser.parse(
        rawResponse:
            '{"coreJudgment":"통신 두절 상태에서는 대체 통신과 재집결 기준을 먼저 고정해야 합니다.","immediateActions":["대체 통신수단을 적용한다.","재집결 기준을 다시 전파한다."],"grounds":["[1] Army doctrine p.1-2: control principles"],"cautions":["야간에는 통제 손실이 커질 수 있다."],"followUpQuestions":["재집결 시간 기준은 무엇인가?"]}',
        query: query,
        retrievalHits: const <RetrievalHit>[
          RetrievalHit(
            id: '1',
            docId: 'doc-a',
            title: 'Army doctrine',
            sourcePdf: 'a.pdf',
            pageStart: 1,
            pageEnd: 2,
            text:
                'Doctrine establishes the language of the profession and clarifies control.',
            score: 5,
          ),
        ],
      );

      expect(answer.coreJudgment, isNotEmpty);
      expect(answer.immediateActions, hasLength(2));
      expect(answer.grounds.first, contains('Army doctrine'));
      expect(answer.cautions.first, contains('야간'));
    });
  });
}
