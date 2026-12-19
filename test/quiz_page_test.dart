import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salesforce_exam_trainer/main.dart';

void main() {
  test('session persists validated question indices and reads legacy data', () {
    final session = ExamSession(
      examId: 'exam-1',
      questionCount: 1,
      questionOrder: [2],
      batchNumber: 3,
      optionOrders: {
        '2': [0, 1],
      },
      answers: {},
      validatedQuestionIndices: {0, 1},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );

    final restored = ExamSession.fromJson(session.toJson());
    final legacyData = Map<String, dynamic>.from(session.toJson())
      ..remove('validatedQuestionIndices');
    legacyData.remove('batchNumber');

    expect(restored.validatedQuestionIndices, {0, 1});
    expect(restored.batchNumber, 3);
    expect(
      ExamSession.fromJson(legacyData).validatedQuestionIndices,
      isEmpty,
    );
    expect(ExamSession.fromJson(legacyData).batchNumber, 1);
  });

  test('normalizing legacy shuffled options preserves the selected answer', () {
    final exam = Exam(
      id: 'exam-1',
      name: 'Examen de test',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question ?',
          options: ['A', 'B', 'C'],
          correctIndex: 2,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.random,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [2, 0, 1],
      },
      answers: {'0': 0},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );

    normalizeSessionOptionsToCsvOrder(session, exam);

    expect(session.optionOrders['0'], [0, 1, 2]);
    expect(session.answers['0'], 2);
  });

  group('createOptionOrder', () {
    test('shuffles options away from their CSV order', () {
      final order = createOptionOrder(optionCount: 4, random: Random(4));

      expect(order.toSet(), {0, 1, 2, 3});
      expect(order, isNot([0, 1, 2, 3]));
    });

    test('always changes from the previous order, including two choices', () {
      final previousOrder = [0, 1];
      final order = createOptionOrder(
        optionCount: 2,
        previousOrder: previousOrder,
        random: Random(4),
      );

      expect(order.toSet(), {0, 1});
      expect(order, isNot(previousOrder));
    });
  });

  testWidgets('confirmed cancellation returns to choices without saving',
      (tester) async {
    var saveCalls = 0;
    QuizResultAction? routeResult;
    final exam = Exam(
      id: 'exam-1',
      name: 'Examen de test',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question ?',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                routeResult =
                    await Navigator.of(context).push<QuizResultAction>(
                  MaterialPageRoute(
                    builder: (_) => QuizPage(
                      exam: exam,
                      session: session,
                      onChanged: (_) async => saveCalls++,
                      onCompleted: (session, score, correct, total) async {},
                    ),
                  ),
                );
              },
              child: const Text('Ouvrir le test'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir le test'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Annuler le test'));
    await tester.pumpAndSettle();

    expect(find.text('Annuler ce test ?'), findsOneWidget);
    await tester.tap(find.text('Annuler et recommencer'));
    await tester.pumpAndSettle();

    expect(routeResult, QuizResultAction.cancel);
    expect(saveCalls, 0);
  });

  testWidgets('retries the entire question set until it reaches 100 percent',
      (tester) async {
    final completedScores = <int>[];
    final savedAnswerSnapshots = <Map<String, int>>[];
    final exam = Exam(
      id: 'exam-1',
      name: 'Examen de test',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Première question',
          options: ['A', 'B'],
          correctIndex: 1,
          explanation: '',
        ),
        Question(
          question: 'Deuxième question',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 2,
      questionOrder: [0, 1],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );
    final initialOptionOrders = {
      for (final entry in session.optionOrders.entries)
        entry.key: List<int>.from(entry.value),
    };

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(
          exam: exam,
          session: session,
          onChanged: (updated) async {
            savedAnswerSnapshots.add(Map.from(updated.answers));
          },
          onCompleted: (_, score, __, ___) async {
            completedScores.add(score);
          },
        ),
      ),
    );

    Future<void> tapAnswer(int questionIndex, int originalOptionIndex) async {
      final displayedIndex = session.optionOrders[questionIndex.toString()]!
          .indexOf(originalOptionIndex);
      await tester.tap(find.byType(ListTile).at(displayedIndex));
      await tester.pumpAndSettle();
    }

    await tapAnswer(0, 0);
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    await tapAnswer(1, 0);
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();

    expect(find.text('Série non validée'), findsOneWidget);
    expect(find.text('Toute la série sera rejouée jusqu’à obtenir 100 %.'),
        findsOneWidget);
    expect(completedScores, [50]);

    await tester.tap(find.text('Rejouer les 2 questions'));
    await tester.pumpAndSettle();
    expect(find.text('Première question'), findsOneWidget);
    expect(find.text('Question 1 / 2'), findsOneWidget);
    expect(session.answers, isEmpty);
    expect(savedAnswerSnapshots.last, isEmpty);
    for (final questionIndex in session.questionOrder) {
      final key = questionIndex.toString();
      expect(session.optionOrders[key], isNot(initialOptionOrders[key]));
    }

    await tapAnswer(0, 1);
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    await tapAnswer(1, 0);
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();

    expect(find.text('Examen entièrement validé !'), findsOneWidget);
    expect(completedScores, [50, 100]);
    expect(session.answers, {
      '0': session.optionOrders['0']!.indexOf(1),
      '1': session.optionOrders['1']!.indexOf(0),
    });

    final completedOptionOrders = {
      for (final entry in session.optionOrders.entries)
        entry.key: List<int>.from(entry.value),
    };
    await tester.tap(find.text('Rejouer cette série'));
    await tester.pumpAndSettle();
    expect(find.text('Première question'), findsOneWidget);
    expect(session.questionOrder, [0, 1]);
    expect(session.answers, isEmpty);
    for (final questionIndex in session.questionOrder) {
      final key = questionIndex.toString();
      expect(session.optionOrders[key], isNot(completedOptionOrders[key]));
    }
  });

  testWidgets('continues with the next unvalidated CSV questions',
      (tester) async {
    final exam = Exam(
      id: 'exam-1',
      name: 'Examen de test',
      fileName: 'examen.csv',
      questions: List.generate(
        4,
        (index) => Question(
          question: 'Question ${index + 1}',
          options: const ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ),
    );
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 2,
      questionOrder: [0, 1],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(
          exam: exam,
          session: session,
          onChanged: (_) async {},
          onCompleted: (_, __, ___, ____) async {},
        ),
      ),
    );

    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choix A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();
    expect(find.text('Série validée !'), findsOneWidget);

    await tester.tap(find.text('Passer à la série suivante (2 questions)'));
    await tester.pumpAndSettle();

    expect(find.text('Question 3'), findsOneWidget);
    expect(find.text('Question 1 / 2'), findsOneWidget);
    expect(session.questionOrder, [2, 3]);
    expect(session.batchNumber, 2);
    expect(session.validatedQuestionIndices, {0, 1});
    expect(session.answers, isEmpty);

    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Question 4'), findsOneWidget);
    await tester.tap(find.text('Choix A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();

    expect(find.text('Examen entièrement validé !'), findsOneWidget);
    expect(session.validatedQuestionIndices, {0, 1, 2, 3});
    expect(find.text('Terminer l’examen'), findsOneWidget);
  });

  testWidgets('history shows the distinct series name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryPage(
          history: [
            {
              'examName': 'Agentforce Specialist',
              'seriesName': createExamSeriesName(
                examName: 'Agentforce Specialist',
                questionCount: 10,
                seriesNumber: 1,
              ),
              'date': '2025-01-01T10:00:00.000',
              'correct': 10,
              'total': 10,
              'score': 100,
              'passed': true,
            },
          ],
        ),
      ),
    );

    expect(
      find.text('Agentforce_Specialist_10_questions_series_1'),
      findsOneWidget,
    );
  });

  testWidgets('deletes a saved test without deleting its exam', (tester) async {
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [
          Exam(
            id: 'exam-1',
            name: 'Examen de test',
            fileName: 'examen.csv',
            questions: const [
              Question(
                question: 'Question ?',
                options: ['A', 'B'],
                correctIndex: 0,
                explanation: '',
              ),
            ],
          ).toJson(),
        ],
        'sessions': {
          'exam-1': ExamSession(
            examId: 'exam-1',
            questionCount: 1,
            questionOrder: [0],
            optionOrders: {
              '0': [0, 1]
            },
            answers: {'0': 1},
            currentPosition: 0,
            startedAt: DateTime(2025),
          ).toJson(),
        },
        'history': [],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    expect(find.text('1 questions • Session en cours'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Examen de test'),
        matching: find.byType(PopupMenuButton<String>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer le test sauvegardé'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();

    expect(find.text('Examen de test'), findsOneWidget);
    expect(find.text('1 questions • Session en cours'), findsNothing);
    final preferences = await SharedPreferences.getInstance();
    final storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    expect(storedData['sessions'], isEmpty);
    expect(storedData['exams'], hasLength(1));
  });
}
