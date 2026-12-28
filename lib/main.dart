import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_download_stub.dart'
    if (dart.library.js_interop) 'backup_download_web.dart' as backup_download;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExamTrainerApp());
}

const _salesforceBlue = Color(0xFF0176D3);
const _salesforceSkyBlue = Color(0xFF00A1E0);
const _salesforceNavy = Color(0xFF032D60);
const _salesforcePaleBlue = Color(0xFFEAF5FE);
const _salesforceBorder = Color(0xFFD8E6F0);
const _mascotAsset = 'assets/agentforce_mascot.png';
const _realExamPassingScore = 90;

class ExamTrainerApp extends StatelessWidget {
  const ExamTrainerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        ColorScheme.fromSeed(seedColor: _salesforceBlue).copyWith(
      primary: _salesforceBlue,
      onPrimary: Colors.white,
      primaryContainer: _salesforcePaleBlue,
      onPrimaryContainer: _salesforceNavy,
      secondary: _salesforceSkyBlue,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: _salesforceNavy,
      outline: const Color(0xFF9ABDD4),
      outlineVariant: _salesforceBorder,
    );

    return MaterialApp(
      title: 'Salesforce Exam Trainer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F8FB),
        textTheme: ThemeData.light().textTheme.apply(
              bodyColor: _salesforceNavy,
              displayColor: _salesforceNavy,
            ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: _salesforceNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: _salesforceNavy,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shadowColor: const Color.fromRGBO(3, 45, 96, 0.08),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _salesforceBorder),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _salesforceBlue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _salesforcePaleBlue,
            disabledForegroundColor: const Color.fromRGBO(3, 45, 96, 0.55),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _salesforceBlue),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: _salesforceBlue),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: _salesforceBlue,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _salesforceBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _salesforceBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _salesforceBlue, width: 1.5),
          ),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: _salesforceBlue,
          linearTrackColor: _salesforcePaleBlue,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: _salesforceNavy,
          contentTextStyle: const TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: const HomePage(),
    );
  }
}

enum QuestionOrderMode { csv, random }

enum ExamMode { training, real }

class RealExamSettings {
  final int durationMinutes;
  final int questionCount;

  const RealExamSettings({
    required this.durationMinutes,
    required this.questionCount,
  });
}

List<int> createQuestionOrder({
  required int questionCount,
  required int selectedCount,
  required QuestionOrderMode mode,
  Random? random,
}) =>
    createQuestionOrderFromAvailable(
      availableQuestionIndices: List<int>.generate(questionCount, (i) => i),
      selectedCount: selectedCount,
      mode: mode,
      random: random,
    );

List<int> createQuestionOrderFromAvailable({
  required List<int> availableQuestionIndices,
  required int selectedCount,
  required QuestionOrderMode mode,
  Random? random,
}) {
  final order = List<int>.from(availableQuestionIndices);
  if (mode == QuestionOrderMode.random) {
    order.shuffle(random ?? Random.secure());
  }
  return order.take(selectedCount).toList();
}

List<int> createOptionOrder({
  required int optionCount,
  List<int>? previousOrder,
  Random? random,
}) {
  final referenceOrder =
      previousOrder ?? List<int>.generate(optionCount, (index) => index);
  final order = List<int>.from(referenceOrder);
  order.shuffle(random ?? Random.secure());
  if (listEquals(order, referenceOrder)) {
    order.add(order.removeAt(0));
  }
  return order;
}

enum QuizResultAction { retry, continueExam, returnToExams, cancel }

enum CompletedSessionChoice { retry, continueExam }

String createExamSeriesName({
  required String examName,
  required int questionCount,
  required int seriesNumber,
}) {
  final normalizedName = examName.trim().replaceAll(RegExp(r'\s+'), '_');
  return '${normalizedName}_${questionCount}_questions_series_$seriesNumber';
}

class Question {
  final String question;
  final List<String> options;
  final int correctIndex;
  final List<int>? correctIndices;
  final String explanation;

  const Question({
    required this.question,
    required this.options,
    required this.correctIndex,
    this.correctIndices,
    required this.explanation,
  });

  List<int> get correctAnswers {
    final indices = correctIndices;
    if (indices == null || indices.isEmpty) return [correctIndex];
    return indices;
  }

  bool get allowsMultipleAnswers => correctAnswers.length > 1;

  Map<String, dynamic> toJson() => {
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'correctIndices': correctAnswers,
        'explanation': explanation,
      };

  factory Question.fromJson(Map<String, dynamic> json) {
    final legacyCorrectIndex = json['correctIndex'] as int;
    final rawCorrectIndices = json['correctIndices'];
    final correctIndices = rawCorrectIndices is List
        ? rawCorrectIndices
            .whereType<int>()
            .where((index) => index >= 0)
            .toSet()
            .toList()
        : <int>[];
    return Question(
      question: json['question'] as String,
      options: List<String>.from(json['options'] as List),
      correctIndex: legacyCorrectIndex,
      correctIndices: correctIndices.isEmpty ? null : correctIndices,
      explanation: (json['explanation'] ?? '') as String,
    );
  }
}

class Exam {
  final String id;
  final String name;
  final String fileName;
  final List<Question> questions;

  const Exam({
    required this.id,
    required this.name,
    required this.fileName,
    required this.questions,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fileName': fileName,
        'questions': questions.map((q) => q.toJson()).toList(),
      };

  factory Exam.fromJson(Map<String, dynamic> json) => Exam(
        id: json['id'] as String,
        name: json['name'] as String,
        fileName: json['fileName'] as String,
        questions: (json['questions'] as List)
            .map((q) => Question.fromJson(Map<String, dynamic>.from(q)))
            .toList(),
      );
}

class ExamSession {
  final String examId;
  final ExamMode mode;
  final int? durationMinutes;
  final QuestionOrderMode orderMode;
  int questionCount;
  List<int> questionOrder;
  int batchNumber;
  bool batchCompleted;
  final Map<String, List<int>> optionOrders;
  final Map<String, dynamic> answers;
  final Set<int> validatedQuestionIndices;
  int currentPosition;
  final DateTime startedAt;

  ExamSession({
    required this.examId,
    this.mode = ExamMode.training,
    this.durationMinutes,
    this.orderMode = QuestionOrderMode.random,
    required this.questionCount,
    required this.questionOrder,
    this.batchNumber = 1,
    this.batchCompleted = false,
    required this.optionOrders,
    required this.answers,
    Set<int>? validatedQuestionIndices,
    required this.currentPosition,
    required this.startedAt,
  }) : validatedQuestionIndices = validatedQuestionIndices ?? <int>{};

  Map<String, dynamic> toJson() => {
        'examId': examId,
        'mode': mode.name,
        'durationMinutes': durationMinutes,
        'orderMode': orderMode.name,
        'questionCount': questionCount,
        'questionOrder': questionOrder,
        'batchNumber': batchNumber,
        'batchCompleted': batchCompleted,
        'optionOrders': optionOrders,
        'answers': answers,
        'validatedQuestionIndices': validatedQuestionIndices.toList(),
        'currentPosition': currentPosition,
        'startedAt': startedAt.toIso8601String(),
      };

  factory ExamSession.fromJson(Map<String, dynamic> json) => ExamSession(
        examId: json['examId'] as String,
        mode: ExamMode.values.firstWhere(
          (mode) => mode.name == json['mode'],
          orElse: () => ExamMode.training,
        ),
        durationMinutes: json['durationMinutes'] as int?,
        orderMode: QuestionOrderMode.values.firstWhere(
          (mode) => mode.name == json['orderMode'],
          orElse: () => QuestionOrderMode.random,
        ),
        questionCount: json['questionCount'] as int,
        questionOrder: List<int>.from(json['questionOrder'] as List),
        batchNumber: json['batchNumber'] as int? ?? 1,
        batchCompleted: json['batchCompleted'] as bool? ?? false,
        optionOrders: (json['optionOrders'] as Map).map(
          (key, value) =>
              MapEntry(key.toString(), List<int>.from(value as List)),
        ),
        answers: (json['answers'] as Map).map(
          (key, value) {
            if (value is int) return MapEntry(key.toString(), value);
            if (value is List) {
              return MapEntry(
                key.toString(),
                value.whereType<int>().toSet().toList(),
              );
            }
            return MapEntry(key.toString(), value);
          },
        ),
        validatedQuestionIndices: Set<int>.from(
          json['validatedQuestionIndices'] as List? ?? const [],
        ),
        currentPosition: json['currentPosition'] as int,
        startedAt: DateTime.parse(json['startedAt'] as String),
      );
}

Set<int> selectedDisplayedIndices(dynamic answer) {
  if (answer is int) return {answer};
  if (answer is List) return answer.whereType<int>().toSet();
  return <int>{};
}

Set<int> selectedOriginalIndices(
  ExamSession session,
  int questionIndex,
  dynamic answer,
) {
  final order = session.optionOrders[questionIndex.toString()];
  if (order == null) return <int>{};
  return selectedDisplayedIndices(answer)
      .where((displayedIndex) =>
          displayedIndex >= 0 && displayedIndex < order.length)
      .map((displayedIndex) => order[displayedIndex])
      .toSet();
}

void normalizeSessionOptionsToCsvOrder(ExamSession session, Exam exam) {
  for (final questionIndex in session.questionOrder) {
    final questionKey = questionIndex.toString();
    final previousOrder = session.optionOrders[questionKey]!;
    final selected = session.answers[questionKey];
    if (selected is int) {
      session.answers[questionKey] = previousOrder[selected];
    } else if (selected is List) {
      session.answers[questionKey] = selected
          .whereType<int>()
          .map((displayedIndex) => previousOrder[displayedIndex])
          .toSet()
          .toList();
    }
    session.optionOrders[questionKey] = List<int>.generate(
      exam.questions[questionIndex].options.length,
      (index) => index,
    );
  }
}

void randomizeSessionOptions(
  ExamSession session,
  Exam exam, {
  required Random random,
  Map<String, List<int>> previousOrders = const {},
}) {
  for (final questionIndex in session.questionOrder) {
    final questionKey = questionIndex.toString();
    final currentOrder = session.optionOrders[questionKey]!;
    final selected = session.answers[questionKey];
    final selectedOriginalIndices = selected is int
        ? <int>{currentOrder[selected]}
        : selected is List
            ? selected
                .whereType<int>()
                .map((displayedIndex) => currentOrder[displayedIndex])
                .toSet()
            : <int>{};
    final order = createOptionOrder(
      optionCount: exam.questions[questionIndex].options.length,
      previousOrder: previousOrders[questionKey] ?? currentOrder,
      random: random,
    );
    session.optionOrders[questionKey] = order;
    if (selectedOriginalIndices.isNotEmpty) {
      final selectedDisplayedIndices =
          selectedOriginalIndices.map(order.indexOf).toSet().toList();
      session.answers[questionKey] = selected is int
          ? selectedDisplayedIndices.single
          : selectedDisplayedIndices;
    }
  }
}

bool advanceSessionToNextBatch(
  ExamSession session,
  Exam exam, {
  int? selectedCount,
  Random? random,
}) {
  final remainingQuestionIndices = List<int>.generate(
    exam.questions.length,
    (index) => index,
  )
      .where((index) => !session.validatedQuestionIndices.contains(index))
      .toList();
  if (remainingQuestionIndices.isEmpty) return false;

  final requestedCount = selectedCount ?? session.questionCount;
  if (requestedCount <= 0) return false;
  final randomSource = random ?? Random.secure();
  final nextOrder = createQuestionOrderFromAvailable(
    availableQuestionIndices: remainingQuestionIndices,
    selectedCount: min(requestedCount, remainingQuestionIndices.length),
    mode: session.orderMode,
    random: randomSource,
  );
  session.batchNumber++;
  session
    ..questionOrder = nextOrder
    ..questionCount = nextOrder.length
    ..batchCompleted = false
    ..answers.clear()
    ..currentPosition = 0
    ..optionOrders.clear();
  for (final questionIndex in nextOrder) {
    session.optionOrders[questionIndex.toString()] = List<int>.generate(
      exam.questions[questionIndex].options.length,
      (index) => index,
    );
  }
  randomizeSessionOptions(session, exam, random: randomSource);
  return true;
}

class LocalRepository {
  Future<Map<String, dynamic>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('salesforce_exam_trainer.data');
    if (encoded == null || encoded.isEmpty) {
      return {'exams': [], 'sessions': {}, 'history': []};
    }
    try {
      return Map<String, dynamic>.from(jsonDecode(encoded));
    } catch (_) {
      return {'exams': [], 'sessions': {}, 'history': []};
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'salesforce_exam_trainer.data',
      jsonEncode(data),
    );
  }

  Future<String> saveCsv(String name, List<int> bytes) async {
    return name;
  }
}

class ExamTrainerBackup {
  ExamTrainerBackup._();

  static const _format = 'salesforce_exam_trainer_backup';
  static const _version = 1;

  static String encode(Map<String, dynamic> data) => jsonEncode({
        'format': _format,
        'version': _version,
        'data': data,
      });

  static Map<String, dynamic> decode(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map ||
        decoded['format'] != _format ||
        decoded['version'] != _version ||
        decoded['data'] is! Map) {
      throw const FormatException(
        'Fichier de sauvegarde invalide ou version non prise en charge.',
      );
    }

    final data = Map<String, dynamic>.from(decoded['data'] as Map);
    final exams = data['exams'];
    final sessions = data['sessions'];
    final history = data['history'];
    if (exams is! List || sessions is! Map || history is! List) {
      throw const FormatException(
        'La sauvegarde est incomplète ou endommagée.',
      );
    }

    final examById = <String, Exam>{};
    for (final value in exams) {
      if (value is! Map) {
        throw const FormatException('Un examen de la sauvegarde est invalide.');
      }
      final exam = Exam.fromJson(Map<String, dynamic>.from(value));
      if (!examById.containsKey(exam.id)) {
        examById[exam.id] = exam;
      } else {
        throw const FormatException(
          'La sauvegarde contient des examens en double.',
        );
      }
      if (exam.questions.any(
        (question) =>
            question.options.length < 2 ||
            question.options.length > 8 ||
            question.correctAnswers
                .any((index) => index < 0 || index >= question.options.length),
      )) {
        throw const FormatException(
          'Une question de la sauvegarde est invalide.',
        );
      }
    }

    for (final entry in sessions.entries) {
      if (entry.value is! Map) {
        throw const FormatException(
          'Une progression de la sauvegarde est invalide.',
        );
      }
      final session =
          ExamSession.fromJson(Map<String, dynamic>.from(entry.value as Map));
      final exam = examById[session.examId];
      if (exam == null ||
          session.questionCount <= 0 ||
          session.questionCount != session.questionOrder.length ||
          (session.mode == ExamMode.real &&
              (session.durationMinutes == null ||
                  session.durationMinutes! <= 0)) ||
          session.batchNumber <= 0 ||
          session.questionOrder.toSet().length != session.questionCount ||
          session.currentPosition < 0 ||
          session.currentPosition >= session.questionCount ||
          session.questionOrder.any(
            (index) => index < 0 || index >= exam.questions.length,
          ) ||
          session.validatedQuestionIndices.any(
            (index) => index < 0 || index >= exam.questions.length,
          ) ||
          session.optionOrders.length != session.questionCount ||
          session.answers.entries.any((answer) {
            final questionIndex = int.tryParse(answer.key);
            if (questionIndex == null ||
                !session.questionOrder.contains(questionIndex)) {
              return true;
            }
            final optionCount = exam.questions[questionIndex].options.length;
            if (answer.value is int) {
              final value = answer.value as int;
              return value < 0 || value >= optionCount;
            }
            if (answer.value is List) {
              final values = answer.value as List;
              return values.isEmpty ||
                  values.whereType<int>().length != values.length ||
                  values.any((value) => value < 0 || value >= optionCount);
            }
            return true;
          })) {
        throw const FormatException(
          'Une progression de la sauvegarde est invalide.',
        );
      }
      for (final questionIndex in session.questionOrder) {
        final order = session.optionOrders[questionIndex.toString()];
        final optionCount = exam.questions[questionIndex].options.length;
        if (order == null ||
            order.length != optionCount ||
            order.toSet().length != optionCount ||
            !order.toSet().containsAll(List.generate(optionCount, (i) => i))) {
          throw const FormatException(
            'Une progression de la sauvegarde est invalide.',
          );
        }
      }
    }

    for (final value in history) {
      if (value is! Map) {
        throw const FormatException(
          'L’historique de la sauvegarde est invalide.',
        );
      }
      final result = Map<String, dynamic>.from(value);
      if (result['examName'] is! String ||
          (result['seriesName'] != null && result['seriesName'] is! String) ||
          result['date'] is! String ||
          DateTime.tryParse(result['date'] as String) == null ||
          result['score'] is! int ||
          result['correct'] is! int ||
          result['total'] is! int ||
          result['passed'] is! bool ||
          (result['questions'] != null &&
              (result['questions'] is! List ||
                  (result['questions'] as List).any((question) {
                    if (question is! Map ||
                        question['question'] is! String ||
                        question['options'] is! List ||
                        question['correctIndex'] is! int ||
                        (question['explanation'] != null &&
                            question['explanation'] is! String)) {
                      return true;
                    }
                    final options = question['options'] as List;
                    final correctIndex = question['correctIndex'] as int;
                    return options.length < 2 ||
                        options.length > 8 ||
                        options.any((option) => option is! String) ||
                        correctIndex < 0 ||
                        correctIndex >= options.length;
                  })))) {
        throw const FormatException(
          'L’historique de la sauvegarde est invalide.',
        );
      }
    }
    return data;
  }
}

class CsvExamParser {
  static String _key(String value) => value
      .replaceAll('\uFEFF', '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_\-]+'), '')
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('à', 'a');

  static List<Question> parse(String content) {
    final firstLine = content
        .replaceFirst('\uFEFF', '')
        .split(RegExp(r'\r?\n'))
        .firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
    final delimiter =
        firstLine.split(';').length > firstLine.split(',').length ? ';' : ',';
    final eol = content.contains('\r\n') ? '\r\n' : '\n';
    final rows = CsvToListConverter(
      shouldParseNumbers: false,
      allowInvalid: false,
      fieldDelimiter: delimiter,
      eol: eol,
    ).convert(content);

    if (rows.length < 2) {
      throw const FormatException(
          'Le fichier CSV ne contient aucune question.');
    }

    final headers = rows.first.map((e) => _key(e.toString())).toList();
    int findHeader(List<String> aliases) =>
        headers.indexWhere((h) => aliases.contains(h));

    final qCol = findHeader(['question']);
    final aCol = findHeader(['reponsea', 'answerA'.toLowerCase()]);
    final bCol = findHeader(['reponseb', 'answerb']);
    final cCol = findHeader(['reponsec', 'answerc']);
    final dCol = findHeader(['reponsed', 'answerd']);
    final eCol = findHeader(['reponsee', 'answere']);
    final fCol = findHeader(['reponsef', 'answerf']);
    final gCol = findHeader(['reponseg', 'answerg']);
    final hCol = findHeader(['reponseh', 'answerh']);
    final correctCol =
        findHeader(['bonnereponse', 'correctanswer', 'reponsecorrecte']);
    final explanationCol = findHeader(['explication', 'explanation']);
    if ([qCol, aCol, bCol, cCol, correctCol].any((i) => i < 0)) {
      throw const FormatException(
        'Colonnes obligatoires : Question, Réponse A, Réponse B, Réponse C et Bonne réponse. Réponse D à Réponse H et Explication sont facultatives.',
      );
    }

    final result = <Question>[];
    for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      String cell(int index) =>
          index < row.length ? row[index].toString().trim() : '';
      final question = cell(qCol);
      if (question.isEmpty) continue;

      final options = [
        cell(aCol),
        cell(bCol),
        cell(cCol),
        if (dCol >= 0) cell(dCol),
        if (eCol >= 0) cell(eCol),
        if (fCol >= 0) cell(fCol),
        if (gCol >= 0) cell(gCol),
        if (hCol >= 0) cell(hCol),
      ];
      final firstEmptyOption = options.indexWhere((option) => option.isEmpty);
      if (firstEmptyOption >= 0 &&
          options.skip(firstEmptyOption).any((option) => option.isNotEmpty)) {
        throw FormatException(
          'Les réponses doivent être renseignées dans l’ordre A, B, C, D, E, F, G, H à la ligne ${rowIndex + 1}.',
        );
      }
      if (firstEmptyOption >= 0) {
        options.removeRange(firstEmptyOption, options.length);
      }
      if (options.length < 2) {
        throw FormatException(
          'Au moins deux réponses sont requises à la ligne ${rowIndex + 1}.',
        );
      }

      final correct = cell(correctCol).trim().toUpperCase();
      final correctLetters = correct.split(',').map((letter) => letter.trim());
      final correctTokens = correctLetters.toList();
      final validCorrectTokens = correctTokens.isNotEmpty &&
          correctTokens.every((letter) => RegExp(r'^[A-H]$').hasMatch(letter));
      final correctIndices = <int>[];
      if (validCorrectTokens) {
        correctIndices.addAll(
          correctTokens.map((letter) => letter.codeUnitAt(0) - 65).toSet(),
        );
        correctIndices.sort();
      }
      if (correctIndices.isEmpty ||
          correctIndices.length != correctTokens.length ||
          correctIndices.any((index) => index >= options.length)) {
        throw FormatException(
          'Bonne réponse invalide à la ligne ${rowIndex + 1} : elle doit correspondre à une ou plusieurs réponses renseignées (A à ${String.fromCharCode(64 + options.length)}).',
        );
      }

      result.add(Question(
        question: question,
        options: options,
        correctIndex: correctIndices.first,
        correctIndices: correctIndices.length == 1 ? null : correctIndices,
        explanation: explanationCol >= 0 ? cell(explanationCol) : '',
      ));
    }

    if (result.isEmpty) {
      throw const FormatException('Aucune question exploitable trouvée.');
    }
    return result;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repository = LocalRepository();
  Map<String, dynamic> _data = {'exams': [], 'sessions': {}, 'history': []};

  List<Exam> get _exams => (_data['exams'] as List)
      .map((e) => Exam.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  Map<String, dynamic> get _sessions =>
      Map<String, dynamic>.from(_data['sessions'] as Map);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await _repository.load();
    if (!mounted) return;
    setState(() {
      _data = data;
    });
  }

  Future<void> _persist() => _repository.save(_data);

  Future<void> _importCsv() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null)
        throw Exception('Impossible de lire le fichier sélectionné.');

      // UTF-8 is the expected CSV encoding. UTF-8 BOM is handled by the parser.
      final content = utf8.decode(bytes, allowMalformed: true);
      final questions = CsvExamParser.parse(content);
      final name = file.name
          .replaceFirst(RegExp(r'\.csv$', caseSensitive: false), '')
          .trim();

      final duplicate =
          _exams.any((e) => e.name.toLowerCase() == name.toLowerCase());
      if (duplicate) {
        throw Exception(
            'Un examen nommé "$name" existe déjà. Renomme le fichier avant de l’importer.');
      }

      await _repository.saveCsv(name, bytes);
      final exam = Exam(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        fileName: file.name,
        questions: questions,
      );
      _data['exams'] = [...(_data['exams'] as List), exam.toJson()];
      await _persist();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Examen "$name" importé : ${questions.length} questions.')),
      );
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import impossible : $e')),
      );
    }
  }

  Future<void> _exportBackup() async {
    try {
      final content = ExamTrainerBackup.encode(_data);
      if (kIsWeb) {
        await backup_download.downloadBackup(
          content,
          'salesforce_exam_trainer_backup.json',
        );
      } else {
        final bytes = Uint8List.fromList(utf8.encode(content));
        final path = await FilePicker.platform.saveFile(
          fileName: 'salesforce_exam_trainer_backup.json',
          type: FileType.custom,
          allowedExtensions: ['json'],
          bytes: bytes,
        );
        if (path == null || !mounted) return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? 'Sauvegarde téléchargée.'
                : 'Sauvegarde créée. Transfère ce fichier sur ton nouveau téléphone.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export impossible : $e')),
      );
    }
  }

  Future<void> _restoreBackup() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.single.bytes;
      if (bytes == null) {
        throw const FormatException(
          'Impossible de lire le fichier sélectionné.',
        );
      }
      final backup = ExamTrainerBackup.decode(utf8.decode(bytes));
      if (!mounted) return;

      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restaurer cette sauvegarde ?'),
          content: Text(
            'La sauvegarde contient ${(backup['exams'] as List).length} examen(s). '
            'Elle remplacera les examens, progressions et résultats enregistrés sur ce téléphone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restaurer'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      await _repository.save(backup);
      if (!mounted) return;
      setState(() => _data = backup);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sauvegarde restaurée.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restauration impossible : $e')),
      );
    }
  }

  Future<void> _startOrResume(Exam exam) async {
    final mode = await showDialog<ExamMode>(
      context: context,
      builder: (context) => const _ExamModeDialog(),
    );
    if (mode == null || !mounted) return;

    final sessions = _sessions;
    final sessionKey = mode == ExamMode.real ? '${exam.id}::real' : exam.id;
    dynamic savedSession = sessions[sessionKey];
    if (savedSession == null && mode == ExamMode.training) {
      for (final entry in sessions.entries) {
        if (entry.key.startsWith('${exam.id}::')) {
          final candidate = ExamSession.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (candidate.mode == ExamMode.training) {
            savedSession = entry.value;
            break;
          }
        }
      }
    }

    ExamSession? session;
    if (savedSession != null) {
      final restoredSession = ExamSession.fromJson(
        Map<String, dynamic>.from(savedSession as Map),
      );
      session = restoredSession;
      if (mode == ExamMode.training) {
        final previousOptionOrders = {
          for (final entry in restoredSession.optionOrders.entries)
            entry.key: List<int>.from(entry.value),
        };
        normalizeSessionOptionsToCsvOrder(restoredSession, exam);
        final currentBatchHasAnswers = restoredSession.questionOrder.every(
          (questionIndex) =>
              restoredSession.answers.containsKey(questionIndex.toString()),
        );
        final currentBatchPassed = restoredSession.batchCompleted &&
            currentBatchHasAnswers &&
            restoredSession.questionOrder.every((questionIndex) {
              final questionKey = questionIndex.toString();
              final selected = selectedOriginalIndices(
                restoredSession,
                questionIndex,
                restoredSession.answers[questionKey],
              );
              final correct = exam.questions[questionIndex].correctAnswers;
              return selected.length == correct.length &&
                  selected.containsAll(correct);
            });
        if (restoredSession.batchCompleted &&
            currentBatchPassed &&
            restoredSession.validatedQuestionIndices.length <
                exam.questions.length) {
          final choice = await showDialog<CompletedSessionChoice>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Série réussie !'),
              content: const Text(
                'Veux-tu recommencer cette série ou continuer avec les questions suivantes ?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    CompletedSessionChoice.retry,
                  ),
                  child: const Text('Recommencer cette série'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    CompletedSessionChoice.continueExam,
                  ),
                  child: const Text('Continuer'),
                ),
              ],
            ),
          );
          if (choice == null || !mounted) return;
          if (choice == CompletedSessionChoice.continueExam) {
            final remainingQuestionCount = exam.questions.length -
                restoredSession.validatedQuestionIndices.length;
            final selectedCount = await showDialog<int>(
              context: context,
              builder: (context) => _QuestionCountDialog(
                max: remainingQuestionCount,
                title: 'Choisir le nombre de questions pour la série suivante',
              ),
            );
            if (selectedCount == null || !mounted) return;
            advanceSessionToNextBatch(
              restoredSession,
              exam,
              selectedCount: selectedCount,
            );
          } else {
            restoredSession
              ..batchCompleted = false
              ..answers.clear()
              ..currentPosition = 0;
            randomizeSessionOptions(
              restoredSession,
              exam,
              random: Random.secure(),
              previousOrders: previousOptionOrders,
            );
          }
        } else if (restoredSession.batchCompleted) {
          restoredSession
            ..batchCompleted = false
            ..answers.clear()
            ..currentPosition = 0;
          randomizeSessionOptions(
            restoredSession,
            exam,
            random: Random.secure(),
            previousOrders: previousOptionOrders,
          );
        } else {
          randomizeSessionOptions(
            restoredSession,
            exam,
            random: Random.secure(),
            previousOrders: previousOptionOrders,
          );
        }
      }
      final normalizedSessions = Map<String, dynamic>.from(sessions);
      if (mode == ExamMode.training) {
        normalizedSessions.removeWhere(
          (key, _) =>
              key.startsWith('${exam.id}::') && key != '${exam.id}::real',
        );
      }
      normalizedSessions[sessionKey] = restoredSession.toJson();
      _data['sessions'] = normalizedSessions;
      await _persist();
    } else {
      late final QuestionOrderMode orderMode;
      late final int count;
      int? durationMinutes;
      if (mode == ExamMode.real) {
        final settings = await showDialog<RealExamSettings>(
          context: context,
          builder: (context) =>
              _RealExamSetupDialog(maxQuestions: exam.questions.length),
        );
        if (settings == null || !mounted) return;
        orderMode = QuestionOrderMode.random;
        count = settings.questionCount;
        durationMinutes = settings.durationMinutes;
      } else {
        final selectedOrderMode = await showDialog<QuestionOrderMode>(
          context: context,
          builder: (context) => const _QuestionOrderDialog(),
        );
        if (selectedOrderMode == null || !mounted) return;
        orderMode = selectedOrderMode;

        final selectedCount = await showDialog<int>(
          context: context,
          builder: (context) =>
              _QuestionCountDialog(max: exam.questions.length),
        );
        if (selectedCount == null || !mounted) return;
        count = selectedCount;
      }
      final random = Random.secure();
      final selected = createQuestionOrder(
        questionCount: exam.questions.length,
        selectedCount: count,
        mode: orderMode,
        random: random,
      );
      final optionOrders = <String, List<int>>{};
      for (final questionIndex in selected) {
        optionOrders[questionIndex.toString()] = List<int>.generate(
          exam.questions[questionIndex].options.length,
          (index) => index,
        );
      }
      session = ExamSession(
        examId: exam.id,
        mode: mode,
        durationMinutes: durationMinutes,
        orderMode: orderMode,
        questionCount: count,
        questionOrder: selected,
        optionOrders: optionOrders,
        answers: {},
        currentPosition: 0,
        startedAt: DateTime.now(),
      );
      randomizeSessionOptions(session, exam, random: random);
      _data['sessions'] = {...sessions, sessionKey: session.toJson()};
      await _persist();
    }

    if (!mounted) return;
    final result =
        await Navigator.of(context).push<QuizResultAction>(MaterialPageRoute(
      builder: (_) => QuizPage(
        exam: exam,
        session: session!,
        onChanged: (updated) async {
          _data['sessions'] = {..._sessions, sessionKey: updated.toJson()};
          await _persist();
        },
        onCompleted: (updated, score, correct, total) async {
          final history = List<dynamic>.from(_data['history'] as List);
          history.add({
            'examId': exam.id,
            'examName': exam.name,
            'mode': updated.mode.name,
            'questions': updated.questionOrder
                .map((questionIndex) => exam.questions[questionIndex].toJson())
                .toList(),
            'seriesName': updated.mode == ExamMode.real
                ? '${exam.name} • Examen blanc'
                : createExamSeriesName(
                    examName: exam.name,
                    questionCount: total,
                    seriesNumber: updated.batchNumber,
                  ),
            'date': DateTime.now().toIso8601String(),
            'score': score,
            'correct': correct,
            'total': total,
            'passed': updated.mode == ExamMode.real
                ? score >= _realExamPassingScore
                : score == 100,
          });
          _data['history'] = history;
          final nextSessions = _sessions;
          if (updated.mode == ExamMode.real) {
            nextSessions.remove(sessionKey);
          } else if (score == 100 &&
              updated.validatedQuestionIndices.length ==
                  exam.questions.length) {
            nextSessions
              ..remove(sessionKey)
              ..remove(exam.id);
          } else {
            nextSessions[sessionKey] = updated.toJson();
          }
          _data['sessions'] = nextSessions;
          await _persist();
          if (mounted) setState(() {});
        },
      ),
    ));
    if (result == QuizResultAction.cancel) {
      final nextSessions = Map<String, dynamic>.from(_sessions);
      if (mode == ExamMode.real) {
        nextSessions.remove(sessionKey);
      } else {
        nextSessions.removeWhere(
          (key, _) =>
              key == exam.id ||
              (key.startsWith('${exam.id}::') && key != '${exam.id}::real'),
        );
      }
      _data['sessions'] = nextSessions;
      await _persist();
      if (!mounted) return;
      setState(() {});
      return;
    }
    if (mounted) setState(() {});
  }

  Future<void> _replayHistoryResult(
    Map<String, dynamic> result,
    List<Question> questions,
  ) async {
    if (questions.isEmpty) return;
    final exam = Exam(
      id: 'history-${DateTime.now().microsecondsSinceEpoch}',
      name: result['examName'] as String,
      fileName: '',
      questions: questions,
    );
    final questionOrder =
        List<int>.generate(questions.length, (index) => index);
    final session = ExamSession(
      examId: exam.id,
      orderMode: QuestionOrderMode.csv,
      questionCount: questions.length,
      questionOrder: questionOrder,
      batchNumber: 1,
      optionOrders: {
        for (final questionIndex in questionOrder)
          questionIndex.toString(): List<int>.generate(
              questions[questionIndex].options.length, (i) => i),
      },
      answers: {},
      currentPosition: 0,
      startedAt: DateTime.now(),
    );
    randomizeSessionOptions(session, exam, random: Random.secure());
    await Navigator.of(context).push<QuizResultAction>(MaterialPageRoute(
      builder: (_) => QuizPage(
        exam: exam,
        session: session,
        historyReplay: true,
        onChanged: (_) async {},
        onCompleted: (_, __, ___, ____) async {},
      ),
    ));
  }

  Future<void> _saveHistory(List<dynamic> history) async {
    final updatedData = Map<String, dynamic>.from(_data)..['history'] = history;
    await _repository.save(updatedData);
    if (!mounted) return;
    setState(() => _data = updatedData);
  }

  Future<void> _deleteExam(Exam exam) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cet examen ?'),
        content:
            Text('« ${exam.name} » et ses données locales seront supprimés.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirm != true) return;
    _data['exams'] =
        _exams.where((e) => e.id != exam.id).map((e) => e.toJson()).toList();
    final sessions = _sessions
      ..removeWhere(
          (key, _) => key == exam.id || key.startsWith('${exam.id}::'));
    _data['sessions'] = sessions;
    await _persist();
    if (mounted) setState(() {});
  }

  Future<void> _deleteSavedSession(Exam exam) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer les progressions sauvegardées ?'),
        content: Text(
          'Les progressions et réponses d’entraînement et d’examen blanc de « ${exam.name} » seront supprimées. L’examen restera dans ta bibliothèque.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final sessions = _sessions
      ..removeWhere(
        (key, _) => key == exam.id || key.startsWith('${exam.id}::'),
      );
    _data['sessions'] = sessions;
    await _persist();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final exams = _exams;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_rounded, color: _salesforceSkyBlue),
            SizedBox(width: 8),
            Text('Salesforce Exam Trainer'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Historique',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => HistoryPage(
                        history: List<dynamic>.from(_data['history'] as List),
                        exams: _exams,
                        onHistoryChanged: _saveHistory,
                        onReplay: _replayHistoryResult,
                      )),
            ),
            icon: const Icon(Icons.bar_chart),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sauvegarde',
            icon: const Icon(Icons.save_alt),
            onSelected: (value) {
              if (value == 'export') _exportBackup();
              if (value == 'restore') _restoreBackup();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'export',
                child: Text('Exporter une sauvegarde'),
              ),
              PopupMenuItem(
                value: 'restore',
                child: Text('Restaurer une sauvegarde'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _importCsv,
        icon: const Icon(Icons.file_upload_outlined),
        label: const Text('Importer un CSV'),
      ),
      body: exams.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                const _WelcomeBanner(),
                const SizedBox(height: 16),
                Text('Mes examens',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('${exams.length} examen(s) importé(s)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        )),
                const SizedBox(height: 16),
                ...exams.map((exam) {
                  final hasSession = _sessions.keys.any(
                    (key) => key == exam.id || key.startsWith('${exam.id}::'),
                  );
                  return Card(
                    color: hasSession ? const Color(0xFFE8F5E9) : null,
                    shape: hasSession
                        ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.green.shade300),
                          )
                        : null,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: hasSession
                            ? Colors.green.shade100
                            : _salesforcePaleBlue,
                        foregroundColor: hasSession
                            ? Colors.green.shade800
                            : _salesforceBlue,
                        child: const Icon(Icons.quiz_outlined),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              exam.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color:
                                    hasSession ? Colors.green.shade800 : null,
                              ),
                            ),
                          ),
                          if (hasSession) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.shade100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Examen en cours',
                                style: TextStyle(
                                  color: Colors.green.shade800,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text('${exam.questions.length} questions'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'delete') _deleteExam(exam);
                          if (value == 'delete_session') {
                            _deleteSavedSession(exam);
                          }
                        },
                        itemBuilder: (_) => [
                          if (hasSession)
                            const PopupMenuItem(
                              value: 'delete_session',
                              child: Text(
                                  'Supprimer les progressions sauvegardées'),
                            ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Supprimer l’examen'),
                          ),
                        ],
                      ),
                      onTap: () => _startOrResume(exam),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('home-welcome'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: const _MascotSpeechBubble(
                    message: 'Prépare ta certification à ton rythme.',
                    color: _salesforceBlue,
                    bubbleKey: Key('home-welcome-bubble'),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const _MascotSpeechDots(color: _salesforceBlue),
              const SizedBox(width: 4),
              SizedBox(
                width: 80,
                height: 80,
                child: Image.asset(
                  _mascotAsset,
                  fit: BoxFit.contain,
                  semanticLabel: 'Mascotte Agentforce',
                ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _MascotGreeting(),
              const SizedBox(height: 16),
              Text('Ta bibliothèque est vide',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                  'Importe un fichier CSV pour créer ton premier examen blanc.',
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _MascotGreeting extends StatelessWidget {
  final String message;

  const _MascotGreeting({this.message = 'Hello !'});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 120,
        height: 112,
        child: Stack(
          children: [
            Positioned(
              right: 0,
              bottom: 0,
              width: 100,
              height: 92,
              child: Image.asset(
                _mascotAsset,
                fit: BoxFit.contain,
                semanticLabel: 'Mascotte Agentforce',
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: _salesforceBlue, width: 1.5),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26032D60),
                      blurRadius: 3,
                      offset: Offset(1, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: Text(
                    message,
                    style: TextStyle(
                      color: _salesforceNavy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _MascotSpeechBubble extends StatelessWidget {
  final String message;
  final Color color;
  final Key? bubbleKey;
  final Key? messageKey;

  const _MascotSpeechBubble({
    required this.message,
    required this.color,
    this.bubbleKey,
    this.messageKey,
  });

  @override
  Widget build(BuildContext context) => Container(
        key: bubbleKey,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26032D60),
              blurRadius: 3,
              offset: Offset(1, 2),
            ),
          ],
        ),
        child: Text(
          message,
          key: messageKey,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      );
}

class _MascotSpeechDots extends StatelessWidget {
  final Color color;

  const _MascotSpeechDots({required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 29,
        height: 38,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 17,
              child: _MascotSpeechDot(
                size: 10,
                color: color,
              ),
            ),
            Positioned(
              left: 12,
              top: 8,
              child: _MascotSpeechDot(
                size: 7,
                color: color,
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: _MascotSpeechDot(
                size: 5,
                color: color,
              ),
            ),
          ],
        ),
      );
}

class _MascotSpeechDot extends StatelessWidget {
  final double size;
  final Color color;

  const _MascotSpeechDot({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.2),
        ),
      );
}

class _ExamModeDialog extends StatelessWidget {
  const _ExamModeDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Choisir un mode'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Comment veux-tu préparer cet examen ?'),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.pop(context, ExamMode.training),
              icon: const Icon(Icons.school_outlined),
              label: const Text('Entraînement'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, ExamMode.real),
              icon: const Icon(Icons.timer_outlined),
              label: const Text('Examen blanc chronométré'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
      );
}

class _RealExamSetupDialog extends StatefulWidget {
  final int maxQuestions;

  const _RealExamSetupDialog({required this.maxQuestions});

  @override
  State<_RealExamSetupDialog> createState() => _RealExamSetupDialogState();
}

class _RealExamSetupDialogState extends State<_RealExamSetupDialog> {
  late final TextEditingController _durationController;
  late final TextEditingController _questionCountController;
  String? _durationError;
  String? _questionCountError;

  @override
  void initState() {
    super.initState();
    _durationController = TextEditingController(text: '60');
    _questionCountController = TextEditingController(
      text: min(10, widget.maxQuestions).toString(),
    );
  }

  @override
  void dispose() {
    _durationController.dispose();
    _questionCountController.dispose();
    super.dispose();
  }

  void _start() {
    final durationMinutes = int.tryParse(_durationController.text.trim());
    final questionCount = int.tryParse(_questionCountController.text.trim());
    setState(() {
      _durationError = durationMinutes == null ||
              durationMinutes < 1 ||
              durationMinutes > 1440
          ? 'Saisis une durée de 1 à 1 440 minutes.'
          : null;
      _questionCountError = questionCount == null ||
              questionCount < 1 ||
              questionCount > widget.maxQuestions
          ? 'Choisis de 1 à ${widget.maxQuestions} questions.'
          : null;
    });
    if (_durationError != null || _questionCountError != null) return;
    Navigator.pop(
      context,
      RealExamSettings(
        durationMinutes: durationMinutes!,
        questionCount: questionCount!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Configurer l’examen blanc'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Durée (minutes)',
                errorText: _durationError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _questionCountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Nombre de questions (max. ${widget.maxQuestions})',
                errorText: _questionCountError,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: _start,
            child: const Text('Commencer'),
          ),
        ],
      );
}

class _QuestionCountDialog extends StatefulWidget {
  final int max;
  final String title;
  const _QuestionCountDialog({
    required this.max,
    this.title = 'Préparer mon examen',
  });

  @override
  State<_QuestionCountDialog> createState() => _QuestionCountDialogState();
}

class _QuestionOrderDialog extends StatelessWidget {
  const _QuestionOrderDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ordre des questions'),
        content: const Text('Comment veux-tu parcourir les questions ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, QuestionOrderMode.csv),
            child: const Text('Ordre du CSV'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, QuestionOrderMode.random),
            child: const Text('Aléatoire'),
          ),
        ],
      );
}

class _QuestionCountDialogState extends State<_QuestionCountDialog> {
  late int count;

  @override
  void initState() {
    super.initState();
    final availableCounts = ([3, 5, 10, 20, 30, 50, widget.max]
        .toSet()
        .where((value) => value <= widget.max && value > 0)
        .toList()
      ..sort());
    count = availableCounts.contains(10) ? 10 : availableCounts.last;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nombre de questions (maximum ${widget.max})'),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: count,
              items: ([3, 5, 10, 20, 30, 50, widget.max]
                      .toSet()
                      .where((v) => v <= widget.max && v > 0)
                      .toList()
                    ..sort())
                  .map((value) => DropdownMenuItem<int>(
                        value: value,
                        child: Text(value.toString()),
                      ))
                  .toList(),
              onChanged: (value) => setState(() => count = value ?? count),
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, count),
              child: const Text('Commencer')),
        ],
      );
}

class QuizPage extends StatefulWidget {
  final Exam exam;
  final ExamSession session;
  final bool historyReplay;
  final Future<void> Function(ExamSession) onChanged;
  final Future<void> Function(ExamSession, int, int, int) onCompleted;

  const QuizPage({
    super.key,
    required this.exam,
    required this.session,
    this.historyReplay = false,
    required this.onChanged,
    required this.onCompleted,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late ExamSession session;
  bool _saving = false;
  bool _finishing = false;
  int? _nextBatchQuestionCount;
  Timer? _countdownTimer;
  late final DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    session = widget.session;
    _deadline = session.mode == ExamMode.real
        ? session.startedAt.add(
            Duration(minutes: session.durationMinutes ?? 60),
          )
        : null;
    if (_deadline != null) {
      _countdownTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _updateCountdown(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateCountdown();
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  int get _questionIndex => session.questionOrder[session.currentPosition];
  Question get _question => widget.exam.questions[_questionIndex];
  List<int> get _optionOrder =>
      session.optionOrders[_questionIndex.toString()]!;
  int get _remainingSeconds => max(
        0,
        (_deadline!.difference(DateTime.now()).inMilliseconds + 999) ~/ 1000,
      );

  String get _formattedRemaining {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _updateCountdown() {
    if (!mounted || _deadline == null || _finishing) return;
    if (_remainingSeconds == 0) {
      _countdownTimer?.cancel();
      _finish(timeExpired: true);
    } else {
      setState(() {});
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.onChanged(session);
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _select(int displayedIndex) async {
    final question = widget.exam.questions[_questionIndex];
    final key = _questionIndex.toString();
    if (question.correctAnswers.length > 1) {
      final selected = selectedDisplayedIndices(session.answers[key]);
      if (selected.contains(displayedIndex)) {
        selected.remove(displayedIndex);
      } else {
        selected.add(displayedIndex);
      }
      if (selected.isEmpty) {
        session.answers.remove(key);
      } else {
        session.answers[key] = selected.toList()..sort();
      }
    } else {
      session.answers[key] = displayedIndex;
    }
    await _save();
  }

  Future<void> _cancel() async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            widget.historyReplay ? 'Quitter le rejeu ?' : 'Quitter l’examen ?'),
        content: Text(
          widget.historyReplay
              ? 'Le rejeu sera fermé sans modifier l’examen ni sa progression.'
              : 'La progression et les réponses du mode choisi seront supprimées. Tu repartiras de zéro dans ce mode la prochaine fois.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(widget.historyReplay
                ? 'Continuer le rejeu'
                : 'Continuer le test'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              widget.historyReplay
                  ? 'Quitter le rejeu'
                  : 'Quitter et supprimer la progression',
            ),
          ),
        ],
      ),
    );
    if (shouldDiscard != true || !mounted) return;
    Navigator.of(context).pop(QuizResultAction.cancel);
  }

  Future<void> _finish({bool timeExpired = false}) async {
    if (_finishing) return;
    _finishing = true;
    if (session.mode == ExamMode.real && !timeExpired) {
      final unanswered = session.questionOrder
          .where((index) => !session.answers.containsKey(index.toString()))
          .length;
      final shouldSubmit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Terminer l’examen blanc ?'),
          content: Text(
            unanswered == 0
                ? 'Veux-tu soumettre tes réponses maintenant ?'
                : 'Il reste $unanswered question(s) sans réponse. Les soumettre quand même ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continuer'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Soumettre'),
            ),
          ],
        ),
      );
      if (shouldSubmit != true || !mounted) {
        _finishing = false;
        if (_remainingSeconds == 0) _finish(timeExpired: true);
        return;
      }
    }
    _countdownTimer?.cancel();
    var correct = 0;
    for (final entry in session.answers.entries) {
      final originalQuestionIndex = int.parse(entry.key);
      final question = widget.exam.questions[originalQuestionIndex];
      final selected =
          selectedOriginalIndices(session, originalQuestionIndex, entry.value);
      if (selected.length == question.correctAnswers.length &&
          selected.containsAll(question.correctAnswers)) {
        correct++;
      }
    }
    final total = session.questionCount;
    final score = ((correct / total) * 100).round();
    if (!widget.historyReplay &&
        session.mode == ExamMode.training &&
        score == 100) {
      session.validatedQuestionIndices.addAll(session.questionOrder);
    }
    session.batchCompleted = true;
    await widget.onCompleted(session, score, correct, total);
    if (!mounted) return;
    _nextBatchQuestionCount = null;
    final action =
        await Navigator.of(context).push<QuizResultAction>(MaterialPageRoute(
      builder: (_) => ResultPage(
        exam: widget.exam,
        session: session,
        score: score,
        correct: correct,
        remainingQuestionCount: widget.exam.questions.length -
            session.validatedQuestionIndices.length,
        timeExpired: timeExpired,
        historyReplay: widget.historyReplay,
        onContinue: _chooseNextBatchQuestionCount,
      ),
    ));
    if (!mounted) return;
    if (session.mode == ExamMode.real) {
      Navigator.of(context).pop(QuizResultAction.returnToExams);
      return;
    }
    _finishing = false;
    if (widget.historyReplay) {
      if (action == QuizResultAction.retry) {
        session
          ..answers.clear()
          ..currentPosition = 0
          ..batchCompleted = false;
        randomizeSessionOptions(session, widget.exam, random: Random.secure());
        await _save();
      } else if (action == QuizResultAction.returnToExams) {
        Navigator.of(context).pop(QuizResultAction.returnToExams);
      }
      return;
    }
    if (action == QuizResultAction.retry) {
      session.answers.clear();
      session.currentPosition = 0;
      session.batchCompleted = false;
      randomizeSessionOptions(
        session,
        widget.exam,
        random: Random.secure(),
      );
      await _save();
    } else if (action == QuizResultAction.continueExam) {
      final selectedCount = _nextBatchQuestionCount;
      if (selectedCount == null ||
          !advanceSessionToNextBatch(
            session,
            widget.exam,
            selectedCount: selectedCount,
          )) {
        return;
      }
      await _save();
    } else if (action == QuizResultAction.returnToExams) {
      if (score < 100) {
        session
          ..batchCompleted = false
          ..answers.clear()
          ..currentPosition = 0;
        randomizeSessionOptions(
          session,
          widget.exam,
          random: Random.secure(),
        );
        await _save();
      }
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  Future<void> _next() async {
    if (session.currentPosition == session.questionCount - 1) {
      if (session.mode == ExamMode.training &&
          session.answers.containsKey(_questionIndex.toString())) {
        await _finish();
      }
    } else {
      if (session.mode == ExamMode.training &&
          !session.answers.containsKey(_questionIndex.toString())) {
        return;
      }
      session.currentPosition++;
      await _save();
    }
  }

  Future<void> _previous() async {
    if (session.currentPosition == 0) return;
    session.currentPosition--;
    await _save();
  }

  Future<void> _openQuestionNavigator() async {
    final selectedPosition = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aller à une question'),
        content: SizedBox(
          width: 320,
          height: 330,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(session.questionCount, (position) {
                final questionIndex = session.questionOrder[position];
                final answered =
                    session.answers.containsKey(questionIndex.toString());
                final current = position == session.currentPosition;
                return SizedBox(
                  width: 48,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: current
                          ? _salesforceBlue
                          : answered
                              ? Colors.green.shade100
                              : Colors.grey.shade200,
                      foregroundColor: current
                          ? Colors.white
                          : answered
                              ? Colors.green.shade900
                              : _salesforceNavy,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => Navigator.pop(context, position),
                    child: Text('${position + 1}'),
                  ),
                );
              }),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
    if (selectedPosition == null || !mounted) return;
    session.currentPosition = selectedPosition;
    await _save();
  }

  Future<void> _chooseNextBatchQuestionCount() async {
    final remainingQuestionCount =
        widget.exam.questions.length - session.validatedQuestionIndices.length;
    if (remainingQuestionCount <= 0) return;
    final selectedCount = await showDialog<int>(
      context: context,
      builder: (context) => _QuestionCountDialog(
        max: remainingQuestionCount,
        title: 'Choisir le nombre de questions pour la série suivante',
      ),
    );
    if (selectedCount == null || !mounted) return;
    _nextBatchQuestionCount = selectedCount;
    Navigator.of(context).pop(QuizResultAction.continueExam);
  }

  @override
  Widget build(BuildContext context) {
    final answer = session.answers[_questionIndex.toString()];
    final selectedDisplayed = selectedDisplayedIndices(answer);
    final multipleAnswers = _question.correctAnswers.length > 1;
    final progress = (session.currentPosition + 1) / session.questionCount;
    final realExam = session.mode == ExamMode.real;
    final answeredCount = session.questionOrder
        .where((index) => session.answers.containsKey(index.toString()))
        .length;
    final allQuestionsAnswered = answeredCount == session.questionCount;
    final timerColor = realExam && _remainingSeconds <= 60
        ? Colors.red.shade700
        : Colors.green.shade700;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.exam.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              widget.historyReplay
                  ? 'Rejeu depuis l’historique'
                  : realExam
                      ? 'Examen blanc chronométré'
                      : session.orderMode == QuestionOrderMode.csv
                          ? 'Ordre du fichier CSV'
                          : 'Ordre aléatoire',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Annuler le test',
            onPressed: _saving ? null : _cancel,
            icon: const Icon(Icons.close),
          ),
          IconButton(
            tooltip: widget.historyReplay
                ? 'Quitter le rejeu'
                : 'Enregistrer et quitter',
            onPressed: () async {
              await _save();
              if (mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (!widget.historyReplay && session.currentPosition == 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Flexible(
                    fit: FlexFit.loose,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: const _MascotSpeechBubble(
                        message: 'Bonne révision !',
                        color: _salesforceBlue,
                        bubbleKey: Key('quiz-welcome-bubble'),
                        messageKey: Key('quiz-welcome-message'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const _MascotSpeechDots(color: _salesforceBlue),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: Image.asset(
                      _mascotAsset,
                      fit: BoxFit.contain,
                      semanticLabel: 'Mascotte Agentforce',
                    ),
                  ),
                ],
              ),
            ),
          if (realExam) ...[
            Card(
              color: _remainingSeconds <= 60
                  ? const Color(0xFFFFF1F0)
                  : const Color(0xFFEAF7EE),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.timer_rounded, color: timerColor, size: 32),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Temps restant',
                          style: TextStyle(
                            color: timerColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _formattedRemaining,
                          key: const Key('exam-countdown'),
                          style: TextStyle(
                            color: timerColor,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                  'Question ${session.currentPosition + 1} / ${session.questionCount}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(realExam
                  ? '$answeredCount / ${session.questionCount} répondues'
                  : '${(progress * 100).round()} %'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              borderRadius: BorderRadius.circular(10)),
          if (realExam) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _openQuestionNavigator,
              icon: const Icon(Icons.grid_view_rounded),
              label: Text(
                'Naviguer entre les questions ($answeredCount/${session.questionCount})',
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(_question.question,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          if (multipleAnswers) ...[
            const Text(
              'Sélectionne toutes les bonnes réponses.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
          ],
          ...List.generate(_question.options.length, (displayedIndex) {
            final originalIndex = _optionOrder[displayedIndex];
            final letter = String.fromCharCode(65 + originalIndex);
            final isSelected = selectedDisplayed.contains(displayedIndex);
            return Card(
              color: isSelected
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              child: multipleAnswers
                  ? CheckboxListTile(
                      value: isSelected,
                      controlAffinity: ListTileControlAffinity.leading,
                      secondary: CircleAvatar(
                        radius: 16,
                        child: Text(letter),
                      ),
                      title: Text(_question.options[originalIndex]),
                      onChanged: (_) => _select(displayedIndex),
                    )
                  : ListTile(
                      leading: CircleAvatar(radius: 16, child: Text(letter)),
                      title: Text(_question.options[originalIndex]),
                      trailing:
                          isSelected ? const Icon(Icons.check_circle) : null,
                      onTap: () => _select(displayedIndex),
                    ),
            );
          }),
          const SizedBox(height: 18),
          if (realExam) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: session.currentPosition == 0 || _saving
                        ? null
                        : _previous,
                    child: const Text('Précédente'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        session.currentPosition == session.questionCount - 1 ||
                                _saving
                            ? null
                            : _next,
                    child: const Text('Suivante'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!allQuestionsAnswered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Réponds aux ${session.questionCount - answeredCount} question(s) restantes pour soumettre.',
                  textAlign: TextAlign.center,
                ),
              ),
            FilledButton(
              onPressed:
                  _saving || !allQuestionsAnswered ? null : () => _finish(),
              child: const Text('Soumettre l’examen'),
            ),
          ] else
            FilledButton(
              onPressed: selectedDisplayed.isEmpty || _saving ? null : _next,
              child: Text(multipleAnswers
                  ? 'Valider les réponses'
                  : session.currentPosition == session.questionCount - 1
                      ? 'Terminer le test'
                      : 'Question suivante'),
            ),
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Center(child: Text('Sauvegarde…')),
            ),
          const SizedBox(height: 10),
          Text(
            widget.historyReplay
                ? 'Rejeu indépendant : ta progression habituelle est conservée.'
                : 'Ta progression est enregistrée automatiquement sur cet appareil.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class ResultPage extends StatelessWidget {
  final Exam exam;
  final ExamSession session;
  final int score;
  final int correct;
  final int remainingQuestionCount;
  final bool timeExpired;
  final bool historyReplay;
  final Future<void> Function() onContinue;

  const ResultPage({
    super.key,
    required this.exam,
    required this.session,
    required this.score,
    required this.correct,
    required this.remainingQuestionCount,
    required this.onContinue,
    this.timeExpired = false,
    this.historyReplay = false,
  });

  @override
  Widget build(BuildContext context) {
    final realExam = session.mode == ExamMode.real;
    final passed = realExam ? score >= _realExamPassingScore : score == 100;
    final unansweredCount = session.questionOrder
        .where((index) => !session.answers.containsKey(index.toString()))
        .length;
    final title = historyReplay
        ? passed
            ? 'Rejeu réussi !'
            : 'Rejeu terminé'
        : realExam
            ? timeExpired
                ? passed
                    ? 'Temps écoulé — examen validé !'
                    : 'Temps écoulé — examen non validé'
                : passed
                    ? 'Examen blanc validé !'
                    : 'Examen blanc non validé'
            : passed
                ? remainingQuestionCount > 0
                    ? 'Série validée !'
                    : 'Examen entièrement validé !'
                : 'Série non validée';
    final feedbackMessage = historyReplay
        ? passed
            ? 'Bravo ! Rejeu terminé.'
            : 'Allez, courage, tu y es presque !'
        : realExam
            ? passed
                ? 'Bravo ! Examen blanc validé !'
                : 'Allez, courage, tu y es presque !'
            : passed
                ? remainingQuestionCount > 0
                    ? remainingQuestionCount == 1
                        ? 'Bravo ! Plus qu’une question et tu seras prêt à '
                            'tenter l’examen blanc !'
                        : 'Bravo ! Plus que $remainingQuestionCount questions '
                            'et tu seras prêt à tenter l’examen blanc !'
                    : 'Félicitations ! Tu es prêt pour l’examen blanc !'
                : 'Allez, courage, tu y es presque !';
    return Scaffold(
      appBar: AppBar(title: const Text('Résultat du test')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Icon(passed ? Icons.verified : Icons.refresh,
                  size: 72, color: passed ? Colors.green : Colors.orange),
              const SizedBox(height: 12),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    fit: FlexFit.loose,
                    child: Transform.translate(
                      offset: const Offset(0, -8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: _MascotSpeechBubble(
                          message: feedbackMessage,
                          color: passed
                              ? Colors.green.shade700
                              : Colors.orange.shade800,
                          bubbleKey: const Key('result-encouragement-bubble'),
                          messageKey: const Key('result-encouragement'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _MascotSpeechDots(
                    color:
                        passed ? Colors.green.shade700 : Colors.orange.shade800,
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    key: const Key('result-mascot'),
                    width: 120,
                    height: 112,
                    child: Image.asset(
                      _mascotAsset,
                      fit: BoxFit.contain,
                      semanticLabel: 'Mascotte Agentforce',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Text('$score %',
                          style: Theme.of(context)
                              .textTheme
                              .displayMedium
                              ?.copyWith(
                                color: _salesforceBlue,
                                fontWeight: FontWeight.bold,
                              )),
                      Text(
                          '$correct bonne(s) réponse(s) sur ${session.questionCount}'),
                      const SizedBox(height: 10),
                      Text(
                          historyReplay
                              ? 'Ce rejeu n’a pas modifié ta progression.'
                              : realExam
                                  ? [
                                      if (timeExpired) 'Temps écoulé.',
                                      if (unansweredCount > 0)
                                        'Tu n’as pas répondu à toutes les questions.',
                                      'Ton taux de réussite est de $score %. Un taux d’au moins $_realExamPassingScore % est requis pour valider l’examen.',
                                    ].join(' ')
                                  : passed
                                      ? remainingQuestionCount > 0
                                          ? '$remainingQuestionCount question(s) du fichier restent à valider.'
                                          : 'Toutes les questions du fichier sont validées.'
                                      : 'Toute la série sera rejouée jusqu’à obtenir 100 %.',
                          textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (historyReplay) ...[
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pop(QuizResultAction.retry),
                  child: const Text('Rejouer'),
                ),
                const SizedBox(height: 8),
              ] else if (!realExam && !passed) ...[
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pop(QuizResultAction.retry),
                  child: Text('Rejouer les ${session.questionCount} questions'),
                ),
                const SizedBox(height: 16),
              ] else if (!realExam) ...[
                FilledButton(
                  onPressed: remainingQuestionCount > 0
                      ? () => onContinue()
                      : () => Navigator.of(context)
                          .pop(QuizResultAction.returnToExams),
                  child: Text(remainingQuestionCount > 0
                      ? 'Choisir le nombre de questions pour la série suivante'
                      : 'Terminer l’examen'),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(QuizResultAction.retry),
                  child: const Text('Rejouer cette série'),
                ),
                const SizedBox(height: 8),
              ],
              const Text('Correction détaillée',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              ...session.questionOrder.asMap().entries.map((entry) {
                final qIndex = entry.value;
                final q = exam.questions[qIndex];
                final answer = session.answers[qIndex.toString()];
                final selectedOriginal =
                    selectedOriginalIndices(session, qIndex, answer);
                final isCorrect =
                    selectedOriginal.length == q.correctAnswers.length &&
                        selectedOriginal.containsAll(q.correctAnswers);
                final selectedIndices = selectedOriginal.toList()..sort();
                final selectedText = selectedIndices.isEmpty
                    ? 'sans réponse'
                    : selectedIndices
                        .map((index) => q.options[index])
                        .join(', ');
                final correctText = q.correctAnswers.toList()..sort();
                final correctAnswerText =
                    correctText.map((index) => q.options[index]).join(', ');
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                                selectedOriginal.isEmpty
                                    ? Icons.help_outline
                                    : isCorrect
                                        ? Icons.check_circle
                                        : Icons.cancel,
                                color: selectedOriginal.isEmpty
                                    ? Colors.grey
                                    : isCorrect
                                        ? Colors.green
                                        : Colors.red),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text('Question ${entry.key + 1}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(q.question),
                        const SizedBox(height: 8),
                        Text(
                          'Ta réponse : $selectedText',
                        ),
                        Text('Bonne réponse : $correctAnswerText',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        if (q.explanation.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Text('Explication',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(q.explanation),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(QuizResultAction.returnToExams),
                child: Text(
                  historyReplay
                      ? 'Retour à l’historique'
                      : realExam
                          ? 'Terminer'
                          : 'Retour à mes examens',
                ),
              ),
            ],
          ),
          if (!historyReplay)
            Positioned.fill(
              child: IgnorePointer(
                child: _SeriesCelebration(
                  key: Key('series-celebration'),
                  greeting: passed ? 'Bravo !' : 'Allez courage !',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeriesCelebration extends StatefulWidget {
  final String greeting;

  const _SeriesCelebration({
    super.key,
    required this.greeting,
  });

  @override
  State<_SeriesCelebration> createState() => _SeriesCelebrationState();
}

class _SeriesCelebrationState extends State<_SeriesCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final center = (screenWidth - 120) / 2;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final progress = _controller.value;
              final double left;
              if (progress < 0.28) {
                final segment = progress / 0.28;
                left = -120 + (center + 120) * segment;
              } else if (progress < 0.72) {
                left = center;
              } else {
                final segment = (progress - 0.72) / 0.28;
                left = center + (screenWidth + 120 - center) * segment;
              }
              final waving = progress >= 0.28 && progress < 0.72;
              final walking = !waving;
              return Stack(
                children: [
                  if (waving)
                    Positioned(
                      left: center - 15,
                      bottom: 120,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(
                            color: _salesforceBlue,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            widget.greeting,
                            style: const TextStyle(
                              color: _salesforceNavy,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: left,
                    bottom: 10 + (walking ? sin(progress * 50) * 2 : 0),
                    width: 120,
                    height: 112,
                    child: Image.asset(
                      _mascotAsset,
                      fit: BoxFit.contain,
                      semanticLabel: 'Mascotte Agentforce',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
}

class HistoryPage extends StatefulWidget {
  final List<dynamic> history;
  final List<Exam> exams;
  final Future<void> Function(List<dynamic> history) onHistoryChanged;
  final Future<void> Function(
    Map<String, dynamic> result,
    List<Question> questions,
  ) onReplay;

  const HistoryPage({
    super.key,
    required this.history,
    required this.exams,
    required this.onHistoryChanged,
    required this.onReplay,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late List<dynamic> _history;

  @override
  void initState() {
    super.initState();
    _history = List<dynamic>.from(widget.history);
  }

  Future<bool> _confirmDeletion({
    required String title,
    required String message,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer'),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _deleteResult(int displayedIndex) async {
    final item =
        Map<String, dynamic>.from(_history.reversed.toList()[displayedIndex]);
    final seriesName =
        item['seriesName'] as String? ?? item['examName'] as String;
    final confirmed = await _confirmDeletion(
      title: 'Supprimer ce résultat ?',
      message: 'Le résultat « $seriesName » sera supprimé définitivement.',
    );
    if (!confirmed || !mounted) return;

    final updatedHistory = List<dynamic>.from(_history)
      ..removeAt(_history.length - 1 - displayedIndex);
    await _persistHistory(updatedHistory);
  }

  Future<void> _deleteAllResults() async {
    final confirmed = await _confirmDeletion(
      title: 'Effacer tout l’historique ?',
      message:
          'Les ${_history.length} résultats seront supprimés définitivement.',
    );
    if (!confirmed || !mounted) return;
    await _persistHistory([]);
  }

  Future<void> _persistHistory(List<dynamic> updatedHistory) async {
    try {
      await widget.onHistoryChanged(updatedHistory);
      if (!mounted) return;
      setState(() => _history = updatedHistory);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Historique mis à jour.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Suppression impossible : $error')),
      );
    }
  }

  List<Question> _questionsForResult(Map<String, dynamic> result) {
    final snapshots = result['questions'];
    if (snapshots is List && snapshots.isNotEmpty) {
      return snapshots
          .map((question) =>
              Question.fromJson(Map<String, dynamic>.from(question as Map)))
          .toList();
    }
    final examId = result['examId'];
    if (examId is! String) return [];
    Exam? exam;
    for (final candidate in widget.exams) {
      if (candidate.id == examId) {
        exam = candidate;
        break;
      }
    }
    final total = result['total'];
    if (exam == null || total is! int || total <= 0) return [];

    final name = result['seriesName'] as String? ?? '';
    final seriesNumber = int.tryParse(
        RegExp(r'_series_(\d+)$').firstMatch(name)?.group(1) ?? '');
    final proposedStart = seriesNumber == null || seriesNumber < 1
        ? 0
        : (seriesNumber - 1) * total;
    final start =
        proposedStart + total <= exam.questions.length ? proposedStart : 0;
    return exam.questions.skip(start).take(total).toList();
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _history.reversed.toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique des résultats'),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              tooltip: 'Effacer tout l’historique',
              onPressed: _deleteAllResults,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: sorted.isEmpty
          ? const Center(child: Text('Aucun test terminé pour le moment.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                final item = Map<String, dynamic>.from(sorted[index] as Map);
                final questions = _questionsForResult(item);
                final passed = item['passed'] == true;
                final date = DateTime.parse(item['date'] as String).toLocal();
                return Card(
                  child: ListTile(
                    leading: Icon(
                        passed
                            ? Icons.verified
                            : Icons.assignment_late_outlined,
                        color: passed ? Colors.green : Colors.orange),
                    title: Text(
                      item['seriesName'] as String? ??
                          item['examName'] as String,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => HistoryResultPage(
                          result: item,
                          questions: questions,
                          questionsAreExact: item['questions'] is List &&
                              (item['questions'] as List).isNotEmpty,
                          onReplay: widget.onReplay,
                        ),
                      ),
                    ),
                    subtitle: Text(
                        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} • ${item['correct']}/${item['total']} bonnes réponses${item['mode'] == 'real' ? ' • Examen blanc' : ''}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${item['score']} %',
                            style: const TextStyle(
                              color: _salesforceBlue,
                              fontWeight: FontWeight.bold,
                            )),
                        IconButton(
                          tooltip: 'Supprimer ce résultat',
                          onPressed: () => _deleteResult(index),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class HistoryResultPage extends StatelessWidget {
  final Map<String, dynamic> result;
  final List<Question> questions;
  final bool questionsAreExact;
  final Future<void> Function(
    Map<String, dynamic> result,
    List<Question> questions,
  ) onReplay;

  const HistoryResultPage({
    super.key,
    required this.result,
    required this.questions,
    required this.questionsAreExact,
    required this.onReplay,
  });

  @override
  Widget build(BuildContext context) {
    final seriesName =
        result['seriesName'] as String? ?? result['examName'] as String;
    return Scaffold(
      appBar: AppBar(title: const Text('Détail du résultat')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            seriesName,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text('${result['correct']}/${result['total']} bonnes réponses • '
              '${result['score']} %'),
          const SizedBox(height: 16),
          if (questions.isNotEmpty && !questionsAreExact) ...[
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'La liste exacte des questions n’était pas conservée pour ce '
                  'résultat. Les questions affichées viennent de l’examen '
                  'actuellement disponible.',
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (questions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Les questions de ce résultat ne sont pas disponibles. '
                  'Les nouveaux résultats pourront être rejoués depuis cette page.',
                ),
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: () => onReplay(result, questions),
              icon: const Icon(Icons.replay),
              label: const Text('Rejouer toute la série'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ou rejouer une question',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 8),
            ...questions.asMap().entries.map((entry) => Card(
                  child: ListTile(
                    title: Text('Question ${entry.key + 1}'),
                    subtitle: Text(entry.value.question),
                    trailing: IconButton(
                      tooltip: 'Rejouer la question ${entry.key + 1}',
                      onPressed: () => onReplay(result, [entry.value]),
                      icon: const Icon(Icons.replay),
                    ),
                    onTap: () => onReplay(result, [entry.value]),
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
