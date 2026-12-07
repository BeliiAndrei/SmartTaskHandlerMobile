import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/admin_task.dart';
import 'api_config.dart';
import 'api_message.dart';
import 'token_store.dart';

class AdminTasksApiException implements Exception {
  const AdminTasksApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AdminTasksApi {
  AdminTasksApi(this.baseUrl, this.tokens, {http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final TokenStore tokens;
  final http.Client _client;

  Future<AdminTaskPage> fetchPage({
    required int page,
    required int limit,
    String search = '',
    String? status,
  }) async {
    final token = await tokens.read();
    if (token == null) throw const AdminTasksApiException('Войдите в аккаунт');
    final uri = Uri.parse('$baseUrl/admin/tasks').replace(
      queryParameters: {
        'page': '$page',
        'limit': '$limit',
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null) 'status': status,
      },
    );
    try {
      final response = await _client
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(apiTimeout);
      if (response.statusCode != 200) {
        throw AdminTasksApiException(apiMessage(response));
      }
      return AdminTaskPage.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } on SocketException {
      throw const AdminTasksApiException('Нет сети — повторите попытку');
    } on http.ClientException {
      throw const AdminTasksApiException('Нет сети — повторите попытку');
    } on TimeoutException {
      throw const AdminTasksApiException('Сервер не отвечает');
    } on FormatException {
      throw const AdminTasksApiException('Ответ сервера имеет неверный формат');
    } on TypeError {
      throw const AdminTasksApiException('Ответ сервера имеет неверный формат');
    }
  }
}
