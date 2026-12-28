import 'dart:math';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salesforce_exam_trainer/main.dart';

void main() {
  group('CsvExamParser', () {
    test('parses the corrected Agentforce questions file', () {
      final content =
          File('agentforce_specialiste_questions.csv').readAsStringSync();

      final questions = CsvExamParser.parse(content);

      expect(questions, hasLength(148));
      expect(
          questions.every((question) => question.options.length == 3), isTrue);
    });

    test('maps answer C to the third choice in the certification template', () {
      final content =
          File('Modele_saisie_questions_Certification.csv').readAsStringSync();

      final questions = CsvExamParser.parse(content);

      expect(questions, hasLength(1));
      expect(questions.single.correctIndex, 2);
    });

    test('ignores a domain column with a semicolon-delimited CSV', () {
      const csv = '''
Question;Domaine;Reponse A;Reponse B;Reponse C;Reponse D;Bonne reponse
Question de test;Domaine quelconque;A;B;C;D;B
''';

      final questions = CsvExamParser.parse(csv);

      expect(questions, hasLength(1));
      expect(questions.single.correctIndex, 1);
    });

    test('parses a CSV without a domain column', () {
      const csv = '''
Question,Reponse A,Reponse B,Reponse C,Reponse D,Bonne reponse
Question de test,A,B,C,,C
''';

      final questions = CsvExamParser.parse(csv);

      expect(questions, hasLength(1));
      expect(questions.single.options, ['A', 'B', 'C']);
      expect(questions.single.correctIndex, 2);
    });

    test('parses multiple correct answers including answer E', () {
      const csv = '''
Question,Reponse A,Reponse B,Reponse C,Reponse D,Reponse E,Bonne reponse
Question de test,A,B,C,D,E,"A, C, E"
''';

      final questions = CsvExamParser.parse(csv);

      expect(questions.single.options, ['A', 'B', 'C', 'D', 'E']);
      expect(questions.single.correctAnswers, [0, 2, 4]);
    });

    test('a correct-answer cell without commas selects only one answer', () {
      const csv = '''
Question,Reponse A,Reponse B,Reponse C,Bonne reponse
Choose 3 answers,A,B,C,B
''';

      final questions = CsvExamParser.parse(csv);

      expect(questions.single.correctAnswers, [1]);
    });

    test('parses eight answer choices and multiple correct answers', () {
      const csv = '''
Question,Reponse A,Reponse B,Reponse C,Reponse D,Reponse E,Reponse F,Reponse G,Reponse H,Bonne reponse
Question de test,A,B,C,D,E,F,G,H,"B, D, F, H"
''';

      final questions = CsvExamParser.parse(csv);

      expect(
          questions.single.options, ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']);
      expect(questions.single.correctAnswers, [1, 3, 5, 7]);
    });

    test('rejects a missing choice before a later populated choice', () {
      const csv = '''
Question,Domaine,Reponse A,Reponse B,Reponse C,Bonne reponse
Question de test,AI Agents,A,,C,A
''';

      expect(
        () => CsvExamParser.parse(csv),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('dans l’ordre A, B, C, D'),
          ),
        ),
      );
    });

    test('requires question, answer, and correct-answer columns', () {
      const csv = '''
Question,Domaine,Reponse A,Reponse B,Reponse C,Reponse D
Question test,AI Agents,A,B,C,D
''';

      expect(
        () => CsvExamParser.parse(csv),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('Bonne réponse'),
          ),
        ),
      );
    });
  });

  group('createQuestionOrder', () {
    test('keeps the CSV order and takes the first selected questions', () {
      expect(
        createQuestionOrder(
          questionCount: 5,
          selectedCount: 3,
          mode: QuestionOrderMode.csv,
        ),
        [0, 1, 2],
      );
    });

    test('random mode selects a shuffled subset without repeating questions',
        () {
      final order = createQuestionOrder(
        questionCount: 10,
        selectedCount: 5,
        mode: QuestionOrderMode.random,
        random: Random(4),
      );

      expect(order, hasLength(5));
      expect(order.toSet(), hasLength(5));
      expect(order.every((index) => index >= 0 && index < 10), isTrue);
      expect(order, isNot([0, 1, 2, 3, 4]));
    });

    test('selects only available questions when continuing a session', () {
      expect(
        createQuestionOrderFromAvailable(
          availableQuestionIndices: [1, 3, 4],
          selectedCount: 2,
          mode: QuestionOrderMode.csv,
        ),
        [1, 3],
      );
    });
  });
}
