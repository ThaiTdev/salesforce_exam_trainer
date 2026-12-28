import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salesforce_exam_trainer/main.dart';

Future<void> chooseTrainingMode(WidgetTester tester) async {
  await tester.tap(find.text('Entraînement'));
  await tester.pumpAndSettle();
}

void main() {
  test('session persists validated question indices and reads legacy data', () {
    final session = ExamSession(
      examId: 'exam-1',
      questionCount: 1,
      questionOrder: [2],
      batchNumber: 3,
      batchCompleted: true,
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
    legacyData.remove('batchCompleted');

    expect(restored.validatedQuestionIndices, {0, 1});
    expect(restored.batchNumber, 3);
    expect(restored.batchCompleted, isTrue);
    expect(
      ExamSession.fromJson(legacyData).validatedQuestionIndices,
      isEmpty,
    );
    expect(ExamSession.fromJson(legacyData).batchNumber, 1);
    expect(ExamSession.fromJson(legacyData).batchCompleted, isFalse);
  });

  test('real exam settings persist with the session', () {
    final session = ExamSession(
      examId: 'exam-1',
      mode: ExamMode.real,
      durationMinutes: 45,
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

    final restored = ExamSession.fromJson(session.toJson());

    expect(restored.mode, ExamMode.real);
    expect(restored.durationMinutes, 45);
    expect(
        ExamSession.fromJson({
          ...session.toJson(),
          'mode': null,
          'durationMinutes': null,
        }).mode,
        ExamMode.training);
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

  testWidgets(
      'multiple-answer questions allow selecting CSV choices after shuffle',
      (tester) async {
    final question = CsvExamParser.parse('''
Question,Reponse A,Reponse B,Reponse C,Reponse D,Reponse E,Reponse F,Reponse G,Reponse H,Bonne reponse
"Which three Salesforce resources can be accessed? Choose 3 answers",Static resources,All external libraries,SVG resources,Third-party web components,Content asset files,Other F,Other G,Other H,"A, C, E"
''').single;
    final exam = Exam(
      id: 'exam-multiple',
      name: 'Examen multiple',
      fileName: 'multiple.csv',
      questions: [question],
    );
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [2, 0, 4, 1, 7, 5, 6, 3],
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

    final checkboxTiles =
        tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile));
    expect(question.options, hasLength(8));
    expect(
      checkboxTiles
          .map((tile) => (tile.secondary as CircleAvatar).child as Text)
          .map((label) => label.data)
          .take(3)
          .toList(),
      ['C', 'A', 'E'],
    );

    await tester.tap(find.byType(CheckboxListTile).at(1));
    await tester.tap(find.byType(CheckboxListTile).at(0));
    await tester.tap(find.byType(CheckboxListTile).at(2));
    await tester.pumpAndSettle();

    expect(exam.questions.single.correctAnswers, [0, 2, 4]);
    expect(
      selectedOriginalIndices(session, 0, session.answers['0']),
      {0, 2, 4},
    );
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Valider les réponses'), findsOneWidget);
  });

  testWidgets('single-answer questions remain single-select', (tester) async {
    final exam = Exam(
      id: 'exam-single',
      name: 'Examen simple',
      fileName: 'simple.csv',
      questions: const [
        Question(
          question: 'Choisis une réponse',
          options: ['A', 'B', 'C'],
          correctIndex: 1,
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
        '0': [2, 0, 1],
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

    expect(find.byType(CheckboxListTile), findsNothing);
    final answerTiles = find.byType(ListTile);
    await tester.tap(answerTiles.at(0));
    await tester.pumpAndSettle();
    await tester.tap(answerTiles.at(1));
    await tester.pumpAndSettle();

    expect(session.answers['0'], 1);
    expect(find.text('Question suivante'), findsNothing);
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

    expect(find.text('Quitter l’examen ?'), findsOneWidget);
    await tester.tap(find.text('Quitter et supprimer la progression'));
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
    expect(find.byKey(const Key('series-celebration')), findsOneWidget);
    expect(
      find.textContaining('Allez, courage, tu y es presque !'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Toute la série sera rejouée jusqu’à obtenir 100 %.'),
      findsOneWidget,
    );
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
        5,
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

    expect(find.text('Bonne révision !'), findsOneWidget);
    expect(find.byKey(const Key('quiz-welcome-bubble')), findsOneWidget);

    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Bonne révision !'), findsNothing);
    await tester.tap(find.text('Choix A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();
    expect(find.text('Série validée !'), findsOneWidget);
    expect(
      find.text(
        'Bravo ! Plus que 3 questions et tu seras prêt à tenter l’examen blanc !',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('series-celebration')), findsOneWidget);
    expect(
        find.byKey(const Key('result-encouragement-bubble')), findsOneWidget);
    expect(
      tester
          .getRect(find.byKey(const Key('result-encouragement-bubble')))
          .right,
      lessThan(tester.getRect(find.byKey(const Key('result-mascot'))).left),
    );
    expect(
      tester
          .getRect(find.byKey(const Key('result-encouragement-bubble')))
          .width,
      lessThanOrEqualTo(300),
    );
    expect(
      tester
          .getRect(find.byKey(const Key('result-encouragement-bubble')))
          .center
          .dy,
      lessThan(
        tester.getRect(find.byKey(const Key('result-mascot'))).center.dy,
      ),
    );

    await tester.tap(
      find.text('Choisir le nombre de questions pour la série suivante').first,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Choisir le nombre de questions pour la série suivante').last,
      findsOneWidget,
    );
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();

    expect(find.text('Question 3'), findsOneWidget);
    expect(find.text('Question 1 / 3'), findsOneWidget);
    expect(session.questionOrder, [2, 3, 4]);
    expect(session.questionCount, 3);
    expect(session.batchNumber, 2);
    expect(session.validatedQuestionIndices, {0, 1});
    expect(session.answers, isEmpty);

    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Question 4'), findsOneWidget);
    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Question 5'), findsOneWidget);
    await tester.tap(find.text('Choix A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();

    expect(find.text('Examen entièrement validé !'), findsOneWidget);
    expect(
      find.text('Félicitations ! Tu es prêt pour l’examen blanc !'),
      findsOneWidget,
    );
    expect(session.validatedQuestionIndices, {0, 1, 2, 3, 4});
    expect(find.text('Terminer l’examen'), findsOneWidget);
  });

  testWidgets('returning after a successful test opens the next series',
      (tester) async {
    final exam = Exam(
      id: 'exam-1',
      name: 'Examen de reprise',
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
    final inProgressSession = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 2,
      questionOrder: [0, 1],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
      },
      answers: {'0': 0, '1': 0},
      currentPosition: 1,
      startedAt: DateTime(2025),
    );
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': {exam.id: inProgressSession.toJson()},
        'history': [],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Examen de reprise'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);

    expect(find.text('Question 2'), findsOneWidget);
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();
    expect(find.text('Série validée !'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Retour à mes examens'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Retour à mes examens'));
    await tester.pumpAndSettle();

    expect(find.text('Examen de reprise'), findsOneWidget);
    await tester.tap(find.text('Examen de reprise'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    expect(find.text('Série réussie !'), findsOneWidget);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir le nombre de questions pour la série suivante'),
        findsOneWidget);
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();
    expect(find.text('Question 3'), findsOneWidget);
    expect(find.text('Question 1 / 2'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    final storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    final savedSession = ExamSession.fromJson(
      Map<String, dynamic>.from(
        (storedData['sessions'] as Map)[exam.id] as Map,
      ),
    );
    expect(savedSession.batchNumber, 2);
    expect(savedSession.questionOrder, [2, 3]);
    expect(savedSession.answers, isEmpty);
  });

  testWidgets('restarts a failed test from its first question when reopened',
      (tester) async {
    final exam = Exam(
      id: 'exam-failed',
      name: 'Test en échec',
      fileName: 'examen.csv',
      questions: List.generate(
        2,
        (index) => Question(
          question: 'Question ${index + 1}',
          options: const ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ),
    );
    final inProgressSession = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: 2,
      questionOrder: [0, 1],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
      },
      answers: {'0': 0, '1': 1},
      currentPosition: 1,
      startedAt: DateTime(2025),
    );
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': {exam.id: inProgressSession.toJson()},
        'history': [],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test en échec'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();
    expect(find.text('Série non validée'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Retour à mes examens'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Retour à mes examens'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Test en échec'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    expect(find.text('Question 1'), findsOneWidget);
    expect(find.text('Question 1 / 2'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    final storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    final savedSession = ExamSession.fromJson(
      Map<String, dynamic>.from(
        (storedData['sessions'] as Map)[exam.id] as Map,
      ),
    );
    expect(savedSession.currentPosition, 0);
    expect(savedSession.answers, isEmpty);
    expect(savedSession.batchCompleted, isFalse);
  });

  testWidgets('history shows the distinct series name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryPage(
          exams: const [],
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
          onHistoryChanged: (_) async {},
          onReplay: (_, __) async {},
        ),
      ),
    );

    expect(
      find.text('Agentforce_Specialist_10_questions_series_1'),
      findsOneWidget,
    );
  });

  testWidgets('home welcomes the user with the mascot in both library states',
      (tester) async {
    final exam = Exam(
      id: 'welcome-exam',
      name: 'Examen de bienvenue',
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
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': {},
        'history': [],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-welcome')), findsOneWidget);
    expect(find.text('Prépare ta certification à ton rythme.'), findsOneWidget);
    expect(find.byKey(const Key('home-welcome-bubble')), findsOneWidget);
    expect(find.text('Hello !'), findsNothing);

    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'salesforce_exam_trainer.data',
      jsonEncode({'exams': [], 'sessions': {}, 'history': []}),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-welcome')), findsNothing);
    expect(find.text('Hello !'), findsOneWidget);
  });

  testWidgets(
      'history result offers replay for the full series or one question',
      (tester) async {
    final replayCounts = <int>[];
    final historyResult = {
      'examName': 'Examen sauvegardé',
      'seriesName': 'Série sauvegardée',
      'date': '2025-01-01T10:00:00.000',
      'correct': 1,
      'total': 2,
      'score': 50,
      'passed': false,
      'questions': [
        {
          'question': 'Première question conservée',
          'options': ['A', 'B'],
          'correctIndex': 0,
          'explanation': '',
        },
        {
          'question': 'Deuxième question conservée',
          'options': ['A', 'B'],
          'correctIndex': 1,
          'explanation': '',
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryPage(
          exams: const [],
          history: [historyResult],
          onHistoryChanged: (_) async {},
          onReplay: (_, questions) async => replayCounts.add(questions.length),
        ),
      ),
    );

    await tester.tap(find.text('Série sauvegardée'));
    await tester.pumpAndSettle();
    expect(find.text('Rejouer toute la série'), findsOneWidget);
    expect(find.text('Première question conservée'), findsOneWidget);

    await tester.tap(find.text('Rejouer toute la série'));
    await tester.pumpAndSettle();
    expect(replayCounts, [2]);

    await tester.tap(find.byTooltip('Rejouer la question 2'));
    await tester.pumpAndSettle();
    expect(replayCounts, [2, 1]);
  });

  testWidgets('history replay leaves the normal validated-question state alone',
      (tester) async {
    final exam = Exam(
      id: 'replay-exam',
      name: 'Examen rejoué',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question rejouée',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime(2025),
    );
    QuizResultAction? routeResult;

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
                      historyReplay: true,
                      onChanged: (_) async {},
                      onCompleted: (_, __, ___, ____) async {},
                    ),
                  ),
                );
              },
              child: const Text('Ouvrir le rejeu'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir le rejeu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminer le test'));
    await tester.pumpAndSettle();

    expect(find.text('Rejeu réussi !'), findsOneWidget);
    expect(find.byKey(const Key('series-celebration')), findsNothing);
    expect(session.validatedQuestionIndices, isEmpty);
    await tester.scrollUntilVisible(
      find.text('Retour à l’historique'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Retour à l’historique'));
    await tester.pumpAndSettle();
    expect(routeResult, QuizResultAction.returnToExams);
    expect(session.validatedQuestionIndices, isEmpty);
  });

  testWidgets('legacy history replays available exam questions with a notice',
      (tester) async {
    final exam = Exam(
      id: 'legacy-exam',
      name: 'Examen ancien',
      fileName: 'examen.csv',
      questions: List.generate(
        3,
        (index) => Question(
          question: 'Question ancienne ${index + 1}',
          options: const ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
      ),
    );
    List<Question>? replayedQuestions;
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryPage(
          exams: [exam],
          history: [
            {
              'examId': exam.id,
              'examName': exam.name,
              'seriesName': createExamSeriesName(
                examName: exam.name,
                questionCount: 1,
                seriesNumber: 2,
              ),
              'date': '2025-01-01T10:00:00.000',
              'correct': 1,
              'total': 1,
              'score': 100,
              'passed': true,
            },
          ],
          onHistoryChanged: (_) async {},
          onReplay: (_, questions) async => replayedQuestions = questions,
        ),
      ),
    );

    await tester.tap(find.text('Examen_ancien_1_questions_series_2'));
    await tester.pumpAndSettle();

    expect(find.text('Question ancienne 2'), findsOneWidget);
    expect(
      find.textContaining(
          'La liste exacte des questions n’était pas conservée'),
      findsOneWidget,
    );
    await tester.tap(find.text('Rejouer toute la série'));
    expect(replayedQuestions?.single.question, 'Question ancienne 2');
  });

  testWidgets('deletes one history result or clears the entire history',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [],
        'sessions': {},
        'history': [
          {
            'examName': 'Examen A',
            'seriesName': 'Série A',
            'date': '2025-01-01T10:00:00.000',
            'correct': 1,
            'total': 1,
            'score': 100,
            'passed': true,
          },
          {
            'examName': 'Examen B',
            'seriesName': 'Série B',
            'date': '2025-01-02T10:00:00.000',
            'correct': 0,
            'total': 1,
            'score': 0,
            'passed': false,
          },
        ],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Historique'));
    await tester.pumpAndSettle();

    expect(find.text('Série B'), findsOneWidget);
    expect(find.text('Série A'), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer ce résultat').first);
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ce résultat ?'), findsOneWidget);
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();

    expect(find.text('Série B'), findsNothing);
    expect(find.text('Série A'), findsOneWidget);
    var preferences = await SharedPreferences.getInstance();
    var storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    expect(storedData['history'], hasLength(1));
    expect(storedData['history'][0]['seriesName'], 'Série A');

    await tester.tap(find.byTooltip('Effacer tout l’historique'));
    await tester.pumpAndSettle();
    expect(find.text('Effacer tout l’historique ?'), findsOneWidget);
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();

    expect(find.text('Aucun test terminé pour le moment.'), findsOneWidget);
    preferences = await SharedPreferences.getInstance();
    storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    expect(storedData['history'], isEmpty);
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

    expect(find.text('1 questions'), findsOneWidget);
    final activeStatus = tester.widget<Text>(find.text('Examen en cours'));
    expect(activeStatus.style?.color, Colors.green.shade800);
    final activeExamTitle =
        tester.widget<Text>(find.text('Examen de test').first);
    expect(activeExamTitle.style?.color, Colors.green.shade800);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Examen de test'),
        matching: find.byType(PopupMenuButton<String>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer les progressions sauvegardées'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();

    expect(find.text('Examen de test'), findsOneWidget);
    expect(find.text('Examen en cours'), findsNothing);
    final preferences = await SharedPreferences.getInstance();
    final storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    expect(storedData['sessions'], isEmpty);
    expect(storedData['exams'], hasLength(1));
  });

  testWidgets('confirming the close button discards and restarts the exam',
      (tester) async {
    final exam = Exam(
      id: 'exam-cancel',
      name: 'Examen à abandonner',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question 1',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
        Question(
          question: 'Question 2',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      questionCount: 2,
      questionOrder: [0, 1],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
      },
      answers: {'0': 1},
      currentPosition: 1,
      startedAt: DateTime(2025),
    );
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': {exam.id: session.toJson()},
        'history': [],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    expect(find.text('Examen en cours'), findsOneWidget);
    await tester.tap(find.text('Examen à abandonner'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    await tester.tap(find.byTooltip('Annuler le test'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter l’examen ?'), findsOneWidget);
    await tester.tap(find.text('Quitter et supprimer la progression'));
    await tester.pumpAndSettle();

    expect(find.text('Examen à abandonner'), findsOneWidget);
    expect(find.text('Examen en cours'), findsNothing);
    var preferences = await SharedPreferences.getInstance();
    var storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    expect(storedData['sessions'], isEmpty);

    await tester.tap(find.text('Examen à abandonner'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    expect(find.text('Ordre des questions'), findsOneWidget);
    await tester.tap(find.text('Ordre du CSV'));
    await tester.pumpAndSettle();
    expect(find.text('Préparer mon examen'), findsOneWidget);
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();

    expect(find.text('Question 1 / 2'), findsOneWidget);
    final question = tester.widget<Text>(find.text('Question 1').first);
    expect(question.data, 'Question 1');
    preferences = await SharedPreferences.getInstance();
    storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    final restartedSession = ExamSession.fromJson(
      Map<String, dynamic>.from(
        (storedData['sessions'] as Map)[exam.id] as Map,
      ),
    );
    expect(restartedSession.batchNumber, 1);
    expect(restartedSession.questionOrder, [0, 1]);
    expect(restartedSession.answers, isEmpty);
    expect(restartedSession.currentPosition, 0);
  });

  testWidgets('offers 3 and 5 question exam lengths', (tester) async {
    final exam = Exam(
      id: 'exam-short',
      name: 'Examen court',
      fileName: 'examen_court.csv',
      questions: [
        for (var i = 0; i < 5; i++)
          Question(
            question: 'Question ${i + 1}',
            options: const ['Choix A', 'Choix B'],
            correctIndex: 0,
            explanation: '',
          ),
      ],
    );
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': <String, dynamic>{},
        'history': <dynamic>[],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Examen court'));
    await tester.pumpAndSettle();
    await chooseTrainingMode(tester);
    await tester.tap(find.text('Ordre du CSV'));
    await tester.pumpAndSettle();

    expect(find.text('Préparer mon examen'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();

    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsWidgets);
  });

  testWidgets('real exam lets the user skip and return to questions',
      (tester) async {
    var completedScore = -1;
    final exam = Exam(
      id: 'real-exam',
      name: 'Examen blanc',
      fileName: 'examen.csv',
      questions: List.generate(
        3,
        (index) => Question(
          question: 'Question réelle ${index + 1}',
          options: const ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ),
    );
    final session = ExamSession(
      examId: exam.id,
      mode: ExamMode.real,
      durationMinutes: 30,
      questionCount: 3,
      questionOrder: [0, 1, 2],
      optionOrders: {
        '0': [0, 1],
        '1': [0, 1],
        '2': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(
          exam: exam,
          session: session,
          onChanged: (_) async {},
          onCompleted: (_, score, __, ___) async {
            completedScore = score;
          },
        ),
      ),
    );

    expect(find.text('Question réelle 1'), findsOneWidget);
    final countdown = tester.widget<Text>(
      find.byKey(const Key('exam-countdown')),
    );
    expect(countdown.style?.color, Colors.green.shade700);
    expect(countdown.style?.fontSize, 32);
    await tester.tap(find.text('Suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Question réelle 2'), findsOneWidget);

    await tester.tap(find.textContaining('Naviguer entre les questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '3'));
    await tester.pumpAndSettle();
    expect(find.text('Question réelle 3'), findsOneWidget);
    await tester.tap(find.text('Choix A'));
    await tester.pumpAndSettle();

    final submitButton = find.widgetWithText(
      FilledButton,
      'Soumettre l’examen',
    );
    expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

    await tester.tap(find.textContaining('Naviguer entre les questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choix A'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Naviguer entre les questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choix A'));
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(submitButton).onPressed, isNotNull);
    await tester.tap(find.text('Soumettre l’examen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soumettre'));
    await tester.pumpAndSettle();

    expect(completedScore, 100);
    expect(find.text('Examen blanc validé !'), findsOneWidget);
    expect(find.text('Ta réponse : sans réponse'), findsNothing);
  });

  testWidgets('real exam setup saves the chosen duration and question count',
      (tester) async {
    final exam = Exam(
      id: 'setup-exam',
      name: 'Examen à configurer',
      fileName: 'examen.csv',
      questions: List.generate(
        3,
        (index) => Question(
          question: 'Question ${index + 1}',
          options: const ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ),
    );
    SharedPreferences.setMockInitialValues({
      'salesforce_exam_trainer.data': jsonEncode({
        'exams': [exam.toJson()],
        'sessions': <String, dynamic>{},
        'history': <dynamic>[],
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Examen à configurer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Examen blanc chronométré'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '25');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final storedData = jsonDecode(
      preferences.getString('salesforce_exam_trainer.data')!,
    ) as Map<String, dynamic>;
    final session = ExamSession.fromJson(
      Map<String, dynamic>.from(
        (storedData['sessions'] as Map)['${exam.id}::real'] as Map,
      ),
    );
    expect(session.mode, ExamMode.real);
    expect(session.durationMinutes, 25);
    expect(session.questionCount, 2);
    expect(find.text('Question 1 / 2'), findsOneWidget);
  });

  testWidgets('real exam submits automatically when its time expires',
      (tester) async {
    var completedScore = -1;
    final exam = Exam(
      id: 'expired-exam',
      name: 'Examen expiré',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question chronométrée',
          options: ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      mode: ExamMode.real,
      durationMinutes: 1,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt:
          DateTime.now().subtract(const Duration(minutes: 1, seconds: 1)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(
          exam: exam,
          session: session,
          onChanged: (_) async {},
          onCompleted: (_, score, __, ___) async {
            completedScore = score;
          },
        ),
      ),
    );
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await tester.pumpAndSettle();

    expect(completedScore, 0);
    expect(find.text('Temps écoulé — examen non validé'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ta réponse : sans réponse'),
      300,
    );
    expect(find.text('Ta réponse : sans réponse'), findsOneWidget);
    expect(
      find.textContaining('Tu n’as pas répondu à toutes les questions.'),
      findsOneWidget,
    );
    expect(find.textContaining('90 % est requis'), findsOneWidget);
  });

  testWidgets('real exam timer turns red during its final minute',
      (tester) async {
    final exam = Exam(
      id: 'warning-exam',
      name: 'Examen presque terminé',
      fileName: 'examen.csv',
      questions: const [
        Question(
          question: 'Question chronométrée',
          options: ['Choix A', 'Choix B'],
          correctIndex: 0,
          explanation: '',
        ),
      ],
    );
    final session = ExamSession(
      examId: exam.id,
      mode: ExamMode.real,
      durationMinutes: 30,
      questionCount: 1,
      questionOrder: [0],
      optionOrders: {
        '0': [0, 1],
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime.now().subtract(
        const Duration(minutes: 29, seconds: 10),
      ),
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

    final timer = tester.widget<Text>(
      find.byKey(const Key('exam-countdown')),
    );
    expect(timer.style?.color, Colors.red.shade700);
    expect(timer.style?.fontWeight, FontWeight.bold);
  });

  testWidgets('real exam requires at least 90 percent to pass', (tester) async {
    final exam = Exam(
      id: 'threshold-exam',
      name: 'Examen seuil',
      fileName: 'examen.csv',
      questions: List.generate(
        10,
        (index) => Question(
          question: 'Question ${index + 1}',
          options: const ['Choix A', 'Choix B'],
          correctIndex: index == 9 ? 1 : 0,
          explanation: '',
        ),
      ),
    );
    final session = ExamSession(
      examId: exam.id,
      mode: ExamMode.real,
      durationMinutes: 30,
      questionCount: 10,
      questionOrder: List.generate(10, (index) => index),
      optionOrders: {
        for (var index = 0; index < 10; index++) '$index': [0, 1],
      },
      answers: {
        for (var index = 0; index < 10; index++) '$index': 0,
      },
      currentPosition: 0,
      startedAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ResultPage(
          exam: exam,
          session: session,
          score: 89,
          correct: 9,
          remainingQuestionCount: 10,
          onContinue: () async {},
        ),
      ),
    );
    expect(find.text('Examen blanc non validé'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: ResultPage(
          exam: exam,
          session: session,
          score: 90,
          correct: 9,
          remainingQuestionCount: 10,
          onContinue: () async {},
        ),
      ),
    );
    expect(find.text('Examen blanc validé !'), findsOneWidget);
  });
}
