import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admin_tasks_api.dart';
import '../models/admin_task.dart';

final adminTasksApiProvider = Provider<AdminTasksApi>(
  (ref) => throw StateError('AdminTasksApi must be provided at the app root'),
);

typedef AdminTaskQuery = ({int page, int limit, String search, String? status});

final adminTasksProvider = FutureProvider.autoDispose
    .family<AdminTaskPage, AdminTaskQuery>(
      (ref, query) => ref
          .watch(adminTasksApiProvider)
          .fetchPage(
            page: query.page,
            limit: query.limit,
            search: query.search,
            status: query.status,
          ),
    );
