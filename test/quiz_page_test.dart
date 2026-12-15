import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salesforce_exam_trainer/main.dart';

void main() {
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

  testWidgets('confirmed cancellation returns to choices without saving',
      (tester) async {
    var saveCalls = 0;
    bool? routeResult;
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
                routeResult = await Navigator.of(context).push<bool>(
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

    expect(routeResult, isTrue);
    expect(saveCalls, 0);
  });
}
