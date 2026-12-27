import 'package:flutter_test/flutter_test.dart';
import 'package:salesforce_exam_trainer/main.dart';

void main() {
  group('ExamTrainerBackup', () {
    final data = <String, dynamic>{
      'exams': [
        {
          'id': 'exam-1',
          'name': 'Examen de test',
          'fileName': 'examen.csv',
          'questions': [
            {
              'question': 'Question ?',
              'options': ['A', 'B', 'C', 'D'],
              'correctIndex': 1,
              'explanation': 'Explication',
              'domain': 'AI Agents',
            },
          ],
        },
      ],
      'sessions': {
        'exam-1::__all_domains__': {
          'examId': 'exam-1',
          'domain': '__all_domains__',
          'questionCount': 1,
          'questionOrder': [0],
          'optionOrders': {
            '0': [0, 1, 2, 3],
          },
          'answers': {'0': 1},
          'currentPosition': 0,
          'startedAt': '2025-01-01T10:00:00.000',
        },
      },
      'history': [
        {
          'examId': 'exam-1',
          'examName': 'Examen de test',
          'domain': 'Tous les domaines',
          'date': '2025-01-01T10:00:00.000',
          'score': 100,
          'correct': 1,
          'total': 1,
          'passed': true,
        },
      ],
    };

    test('restores exams, in-progress sessions, and history', () {
      final decoded = ExamTrainerBackup.decode(ExamTrainerBackup.encode(data));

      expect(decoded, equals(data));
    });

    test('restores a three-choice in-progress session', () {
      final threeChoiceData = Map<String, dynamic>.from(data);
      final exam = Map<String, dynamic>.from(
        (data['exams'] as List).single as Map,
      );
      final question = Map<String, dynamic>.from(
        (exam['questions'] as List).single as Map,
      )
        ..['options'] = ['A', 'B', 'C']
        ..['correctIndex'] = 2;
      exam['questions'] = [question];
      threeChoiceData['exams'] = [exam];

      final session = Map<String, dynamic>.from(
        ((data['sessions'] as Map).values.single as Map),
      )..['optionOrders'] = {
          '0': [0, 1, 2],
        };
      threeChoiceData['sessions'] = {'exam-1::__all_domains__': session};

      final decoded =
          ExamTrainerBackup.decode(ExamTrainerBackup.encode(threeChoiceData));

      expect(decoded, equals(threeChoiceData));
    });

    test('rejects backups with an unsupported version', () {
      const backup = '''
        {"format":"salesforce_exam_trainer_backup","version":2,"data":{}}
      ''';

      expect(
        () => ExamTrainerBackup.decode(backup),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects progress that refers to an unknown exam', () {
      final invalidData = Map<String, dynamic>.from(data)
        ..['sessions'] = {
          'missing-exam': {
            'examId': 'missing-exam',
            'domain': '__all_domains__',
            'questionCount': 1,
            'questionOrder': [0],
            'optionOrders': {
              '0': [0, 1, 2, 3],
            },
            'answers': {'0': 1},
            'currentPosition': 0,
            'startedAt': '2025-01-01T10:00:00.000',
          },
        };
      final backup = ExamTrainerBackup.encode(invalidData);

      expect(
        () => ExamTrainerBackup.decode(backup),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('progression'),
          ),
        ),
      );
    });

    test('rejects malformed result history', () {
      final invalidData = Map<String, dynamic>.from(data)
        ..['history'] = [
          {
            'examName': 'Examen de test',
            'date': 'not-a-date',
            'score': 100,
            'correct': 1,
            'total': 1,
            'passed': true,
          },
        ];

      expect(
        () => ExamTrainerBackup.decode(ExamTrainerBackup.encode(invalidData)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('historique'),
          ),
        ),
      );
    });

    test('rejects malformed saved questions in result history', () {
      final invalidData = Map<String, dynamic>.from(data)
        ..['history'] = [
          {
            'examName': 'Examen de test',
            'date': '2025-01-01T10:00:00.000',
            'score': 100,
            'correct': 1,
            'total': 1,
            'passed': true,
            'questions': [
              {
                'question': 'Question ?',
                'options': ['A', 'B'],
                'correctIndex': 5,
              },
            ],
          },
        ];

      expect(
        () => ExamTrainerBackup.decode(ExamTrainerBackup.encode(invalidData)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
