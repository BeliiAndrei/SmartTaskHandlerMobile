class AdminTask {
  const AdminTask({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.status,
    required this.sourceLocationName,
    required this.destinationLocationName,
    required this.dueAt,
    required this.createdAt,
    required this.ownerId,
    required this.ownerName,
    required this.ownerEmail,
  });

  final int id;
  final String title;
  final String description;
  final String priority;
  final String status;
  final String sourceLocationName;
  final String destinationLocationName;
  final DateTime dueAt;
  final DateTime createdAt;
  final int ownerId;
  final String ownerName;
  final String ownerEmail;

  factory AdminTask.fromJson(Map<String, dynamic> json) => AdminTask(
    id: json['id'] as int,
    title: json['title'] as String,
    description: json['description'] as String,
    priority: json['priority'] as String,
    status: json['status'] as String,
    sourceLocationName: json['sourceLocationName'] as String,
    destinationLocationName: json['destinationLocationName'] as String,
    dueAt: DateTime.parse(json['dueAt'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
    ownerId: json['ownerId'] as int,
    ownerName: json['ownerName'] as String,
    ownerEmail: json['ownerEmail'] as String,
  );
}

class AdminTaskPage {
  const AdminTaskPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<AdminTask> items;
  final int page;
  final int limit;
  final int total;

  int get pageCount => total == 0 ? 1 : (total + limit - 1) ~/ limit;

  factory AdminTaskPage.fromJson(Map<String, dynamic> json) => AdminTaskPage(
    items: (json['items'] as List<dynamic>)
        .map((row) => AdminTask.fromJson(row as Map<String, dynamic>))
        .toList(growable: false),
    page: json['page'] as int,
    limit: json['limit'] as int,
    total: json['total'] as int,
  );
}
