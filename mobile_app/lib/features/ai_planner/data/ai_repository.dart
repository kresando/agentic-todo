import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/constants/env_constants.dart';
import 'package:mobile_app/features/auth/data/auth_repository.dart';

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final user = ref.watch(authRepositoryProvider).currentUser;
  return AiRepository(
      Dio(BaseOptions(baseUrl: EnvConstants.backendUrl)), user?.id ?? '');
});

class AiResponse {
  final String answer;
  final List<dynamic> suggestedTasks;
  final List<dynamic> taskActions;  // Actions yang sudah dieksekusi

  AiResponse({
    required this.answer,
    required this.suggestedTasks,
    this.taskActions = const [],
  });

  factory AiResponse.fromJson(Map<String, dynamic> json) {
    return AiResponse(
      answer: json['answer'] ?? '',
      suggestedTasks: json['suggested_tasks'] ?? [],
      taskActions: json['task_actions'] ?? [],
    );
  }
}

class AiRepository {
  final Dio _dio;
  final String _userId;

  AiRepository(this._dio, this._userId);

  Future<AiResponse> sendMessage(String message) async {
    if (kDebugMode) {
      debugPrint('🚀 [AI Repo] Sending message to: ${EnvConstants.backendUrl}');
      debugPrint('📝 [AI Repo] Payload: $message');
    }

    try {
      final response = await _dio.post(
        '/api/v1/agent/chat',
        data: {
          "query": message,
          "user_id": _userId,
        },
      );

      if (kDebugMode) {
        debugPrint('✅ [AI Repo] Response Code: ${response.statusCode}');
        debugPrint('📦 [AI Repo] Response Data: ${response.data}');
      }

      if (response.statusCode == 200) {
        return AiResponse.fromJson(response.data);
      } else {
        throw Exception('Failed to get AI response: ${response.statusCode}');
      }
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('❌ [AI Repo] Dio Error: ${e.message}');
        debugPrint('❌ [AI Repo] Error Type: ${e.type}');
        if (e.response != null) {
          debugPrint('❌ [AI Repo] Server Error Data: ${e.response?.data}');
        }
      }
      throw Exception('Connection Error: ${e.message}');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ [AI Repo] Unknown Error: $e');
      }
      throw Exception('AI Error: $e');
    }
  }
}
