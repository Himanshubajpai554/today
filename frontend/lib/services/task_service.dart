import '../models/task.dart';
import '../models/user.dart';
import 'api_client.dart';

class TaskService {
  final ApiClient client;

  const TaskService(this.client);

  Future<List<AppUser>> listUsers(String token) async {
    final data = await client.get('/users', token: token) as List<dynamic>;
    return data
        .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TaskItem>> listAllTasks(String token) async {
    final data = await client.get('/tasks', token: token) as List<dynamic>;
    return data
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TaskItem> createTask({
    required String token,
    required String title,
    required String description,
    required String status,
    required String priority,
    String? assignedToId,
  }) async {
    final body = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'status': status,
      'priority': priority,
    };
    if (assignedToId != null && assignedToId.isNotEmpty) {
      body['assigned_to_id'] = assignedToId;
    }

    final data = await client.post(
      '/tasks',
      token: token,
      body: body,
    ) as Map<String, dynamic>;
    return TaskItem.fromJson(data);
  }

  Future<void> assignTasks({
    required String token,
    required List<String> taskIds,
    required String assignedToId,
  }) async {
    await client.post(
      '/tasks/assign',
      token: token,
      body: {
        'task_ids': taskIds,
        'assigned_to_id': assignedToId,
      },
    );
  }

  Future<TaskItem> updateTaskStatus({
    required String token,
    required String taskId,
    required String status,
  }) async {
    final data = await client.patch(
      '/tasks/$taskId',
      token: token,
      body: {'status': status},
    ) as Map<String, dynamic>;
    return TaskItem.fromJson(data);
  }

  Future<MyTasksResponse> viewMyTasks(String token) async {
    final data =
        await client.get('/tasks/view-my-tasks', token: token) as Map<String, dynamic>;
    return MyTasksResponse.fromJson(data);
  }
}
