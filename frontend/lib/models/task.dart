class TaskItem {
  final String id;
  final String title;
  final String description;
  final String status;
  final String priority;
  final String? assignedToId;
  final String? assignedTo;

  const TaskItem({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    this.assignedToId,
    this.assignedTo,
  });

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    return TaskItem(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      status: json['status'] as String,
      priority: json['priority'] as String,
      assignedToId: json['assigned_to_id'] as String?,
      assignedTo: json['assigned_to'] as String?,
    );
  }
}

class MyTasksResponse {
  final String userEmail;
  final String userRole;
  final List<TaskItem> tasks;
  final int totalAssignedTasks;
  final bool cacheHit;
  final String cacheBackend;

  const MyTasksResponse({
    required this.userEmail,
    required this.userRole,
    required this.tasks,
    required this.totalAssignedTasks,
    required this.cacheHit,
    required this.cacheBackend,
  });

  factory MyTasksResponse.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] as Map<String, dynamic>? ?? {};
    final summaryMap = json['summary'] as Map<String, dynamic>? ?? {};
    final cacheMap = json['cache'] as Map<String, dynamic>? ?? {};
    final taskList = (json['tasks'] as List<dynamic>? ?? [])
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();

    return MyTasksResponse(
      userEmail: userMap['email'] as String? ?? '',
      userRole: userMap['role'] as String? ?? 'staff',
      tasks: taskList,
      totalAssignedTasks: summaryMap['total_assigned_tasks'] as int? ?? taskList.length,
      cacheHit: cacheMap['hit'] as bool? ?? false,
      cacheBackend: cacheMap['backend'] as String? ?? 'unknown',
    );
  }
}
