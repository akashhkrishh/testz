import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:swtch_app_curosr/models/question_model.dart';

class QuestionService {
  Future<List<Question>> loadQuestions() async {
    final String jsonString = await rootBundle.loadString('assets/questions.json');
    final List<dynamic> jsonResponse = json.decode(jsonString);
    return jsonResponse.map((q) => Question.fromJson(q)).toList();
  }

  List<String> getCategories(List<Question> questions) {
    return questions.map((q) => q.category).toSet().toList();
  }
}
