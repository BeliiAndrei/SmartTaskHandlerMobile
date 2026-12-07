import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admin_tasks_api.dart';
import '../models/admin_task.dart';
import '../state/admin_tasks_providers.dart';

class AdminTasksPage extends ConsumerStatefulWidget {
  const AdminTasksPage({super.key});

  @override
  ConsumerState<AdminTasksPage> createState() => _AdminTasksPageState();
}

class _AdminTasksPageState extends ConsumerState<AdminTasksPage> {
  static const _pageSize = 50;
  final _searchController = TextEditingController();
  int _page = 1;
  String _search = '';
  String? _status;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = (
      page: _page,
      limit: _pageSize,
      search: _search,
      status: _status,
    );
    final result = ref.watch(adminTasksProvider(query));
    return Scaffold(
      appBar: AppBar(title: const Text('Все задачи')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Поиск по задаче или пользователю',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Найти',
                      onPressed: _applySearch,
                      icon: const Icon(Icons.arrow_forward),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _applySearch(),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'Статус',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Все статусы'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'new',
                      child: Text('Новая'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'in_progress',
                      child: Text('В работе'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'paused',
                      child: Text('Приостановлена'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'completed',
                      child: Text('Выполнена'),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _status = value;
                    _page = 1;
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: result.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => _LoadError(
                message: error is AdminTasksApiException
                    ? error.message
                    : 'Не удалось загрузить задачи',
                onRetry: () => ref.invalidate(adminTasksProvider(query)),
              ),
              data: (page) => RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(adminTasksProvider(query));
                  await ref.read(adminTasksProvider(query).future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Text('Всего задач: ${page.total}'),
                    ),
                    if (page.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: Text('Задач не найдено')),
                      )
                    else
                      ...page.items.map((task) => _AdminTaskCard(task: task)),
                    if (page.pageCount > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Предыдущая страница',
                            onPressed: _page > 1
                                ? () => setState(() => _page--)
                                : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text('${page.page} из ${page.pageCount}'),
                          IconButton(
                            tooltip: 'Следующая страница',
                            onPressed: _page < page.pageCount
                                ? () => setState(() => _page++)
                                : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _applySearch() => setState(() {
    _search = _searchController.text.trim();
    _page = 1;
  });
}

class _AdminTaskCard extends StatelessWidget {
  const _AdminTaskCard({required this.task});
  final AdminTask task;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    child: ExpansionTile(
      leading: CircleAvatar(child: Text('#${task.id}')),
      title: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${task.ownerName} · ${_status(task.status)} · ${_priority(task.priority)}',
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        _DetailLine(label: 'Пользователь', value: task.ownerName),
        _DetailLine(label: 'Email', value: task.ownerEmail),
        _DetailLine(label: 'Описание', value: task.description),
        _DetailLine(
          label: 'Маршрут',
          value: '${task.sourceLocationName} → ${task.destinationLocationName}',
        ),
        _DetailLine(label: 'Статус', value: _status(task.status)),
        _DetailLine(label: 'Приоритет', value: _priority(task.priority)),
        _DetailLine(label: 'Срок', value: _dateTime(task.dueAt)),
        _DetailLine(label: 'Создана', value: _dateTime(task.createdAt)),
      ],
    ),
  );

  static String _status(String value) => switch (value) {
    'new' => 'Новая',
    'in_progress' => 'В работе',
    'paused' => 'Приостановлена',
    'completed' => 'Выполнена',
    _ => value,
  };

  static String _priority(String value) => switch (value) {
    'low' => 'Низкий приоритет',
    'medium' => 'Средний приоритет',
    'high' => 'Высокий приоритет',
    _ => value,
  };

  static String _dateTime(DateTime value) {
    final local = value.toLocal();
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: Theme.of(context).textTheme.labelMedium),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    ),
  );
}
