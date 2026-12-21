import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../models/auth_models.dart';
import '../models/task.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';

class AppState extends ChangeNotifier {
  final ApiClient apiClient;
  final AuthService authService;
  final TaskService taskService;

  AppState({
    ApiClient? apiClient,
    AuthService? authService,
    TaskService? taskService,
  }) : apiClient = apiClient ?? ApiClient(baseUrl: ApiConfig.defaultBaseUrl),
       authService =
           authService ??
           AuthService(apiClient ?? ApiClient(baseUrl: ApiConfig.defaultBaseUrl)),
       taskService =
           taskService ??
           TaskService(apiClient ?? ApiClient(baseUrl: ApiConfig.defaultBaseUrl));

  factory AppState.create({String? baseUrl}) {
    final client = ApiClient(baseUrl: baseUrl ?? ApiConfig.defaultBaseUrl);
    return AppState(
      apiClient: client,
      authService: AuthService(client),
      taskService: TaskService(client),
    );
  }

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  // Auth & 2FA state
  LoginChallenge? _pendingChallenge;
  String? _pendingEmail;
  DevEmailLog? _latestDevEmail;
  AuthSession? _session;

  // Admin state
  List<AppUser> _users = [];
  List<TaskItem> _allTasks = [];

  // Staff / view-my-tasks state
  MyTasksResponse? _myTasksResponse;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  LoginChallenge? get pendingChallenge => _pendingChallenge;
  String? get pendingEmail => _pendingEmail;
  DevEmailLog? get latestDevEmail => _latestDevEmail;
  AuthSession? get session => _session;
  bool get isAuthenticated => _session != null;
  AppUser? get currentUser => _session?.user;
  List<AppUser> get users => _users;
  List<TaskItem> get allTasks => _allTasks;
  MyTasksResponse? get myTasksResponse => _myTasksResponse;
  String get baseUrl => apiClient.baseUrl;

  void updateBaseUrl(String newUrl) {
    apiClient.baseUrl = newUrl.trim();
    notifyListeners();
  }

  void clearMessages() {
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();
  }

  Future<void> seedDemoUsers() async {
    await _runAction(() async {
      final seeded = await authService.seedUsers();
      _successMessage =
          'Seeded ${seeded.length} users: ${seeded.map((u) => '${u.fullName} (${u.role})').join(', ')}';
    });
  }

  Future<void> startLogin({
    required String email,
    required String password,
  }) async {
    await _runAction(() async {
      final challenge = await authService.login(email: email, password: password);
      _pendingChallenge = challenge;
      _pendingEmail = email.trim();
      _latestDevEmail = null;
      _successMessage =
          '2FA challenge created (${challenge.loginChallengeId.substring(0, 8)}...). Enter the 6-digit verification code.';
    });
  }

  Future<void> fetchLatestDevEmailCode() async {
    await _runAction(() async {
      final log = await authService.fetchLatestDevEmail(email: _pendingEmail);
      _latestDevEmail = log;
      _successMessage =
          'Fetched latest dev email code for ${log.recipientEmail}: ${log.verificationCode}';
    });
  }

  Future<void> verifyTwoFactor(String code) async {
    final challenge = _pendingChallenge;
    if (challenge == null) return;

    await _runAction(() async {
      final authSession = await authService.verifyTwoFactor(
        challengeId: challenge.loginChallengeId,
        code: code,
      );
      _session = authSession;
      _pendingChallenge = null;
      _latestDevEmail = null;
      _successMessage =
          'Authenticated as ${authSession.user.fullName} (${authSession.user.role})';
    });

    if (_session != null) {
      if (_session!.user.isAdmin) {
        await loadAdminDashboard();
      } else {
        await loadMyTasks();
      }
    }
  }

  void cancelTwoFactor() {
    _pendingChallenge = null;
    _pendingEmail = null;
    _latestDevEmail = null;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();
  }

  void logout() {
    _session = null;
    _pendingChallenge = null;
    _pendingEmail = null;
    _latestDevEmail = null;
    _users = [];
    _allTasks = [];
    _myTasksResponse = null;
    _errorMessage = null;
    _successMessage = 'Signed out.';
    notifyListeners();
  }

  Future<void> loadAdminDashboard() async {
    final token = _session?.accessToken;
    if (token == null) return;

    await _runAction(() async {
      final fetchedUsers = await taskService.listUsers(token);
      final fetchedTasks = await taskService.listAllTasks(token);
      _users = fetchedUsers;
      _allTasks = fetchedTasks;
    });
  }

  Future<bool> createTask({
    required String title,
    required String description,
    required String status,
    required String priority,
  }) async {
    final token = _session?.accessToken;
    if (token == null) return false;

    var createdOk = false;
    await _runAction(() async {
      final created = await taskService.createTask(
        token: token,
        title: title,
        description: description,
        status: status,
        priority: priority,
      );
      _allTasks = [..._allTasks, created];
      _successMessage = 'Created task "${created.title}" (${created.priority})';
      createdOk = true;
    });
    return createdOk;
  }

  Future<bool> assignTasksToUser({
    required List<String> taskIds,
    required String targetUserId,
  }) async {
    final token = _session?.accessToken;
    if (token == null) return false;

    var assignedOk = false;
    await _runAction(() async {
      await taskService.assignTasks(
        token: token,
        taskIds: taskIds,
        assignedToId: targetUserId,
      );
      _allTasks = await taskService.listAllTasks(token);
      _successMessage = 'Assigned ${taskIds.length} task(s) successfully.';
      assignedOk = true;
    });
    return assignedOk;
  }

  Future<void> loadMyTasks() async {
    final token = _session?.accessToken;
    if (token == null) return;

    await _runAction(() async {
      final res = await taskService.viewMyTasks(token);
      _myTasksResponse = res;
      _successMessage =
          'Loaded ${res.totalAssignedTasks} assigned task(s) • cache.hit = ${res.cacheHit} (${res.cacheBackend})';
    });
  }

  Future<void> updateTaskStatus(String taskId, String status) async {
    final token = _session?.accessToken;
    if (token == null) return;

    await _runAction(() async {
      await taskService.updateTaskStatus(
        token: token,
        taskId: taskId,
        status: status,
      );
      if (_session?.user.isAdmin == true) {
        _allTasks = await taskService.listAllTasks(token);
      } else {
        _myTasksResponse = await taskService.viewMyTasks(token);
      }
      _successMessage = 'Updated task status to "$status" (cache invalidated).';
    });
  }

  Future<void> attemptRestrictedCreateTask() async {
    final token = _session?.accessToken;
    if (token == null) return;

    await _runAction(() async {
      await taskService.createTask(
        token: token,
        title: 'Unauthorized Staff Task',
        description: 'Testing RBAC enforcement',
        status: 'todo',
        priority: 'high',
      );
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
    } on ApiException catch (e) {
      if (e.isForbidden) {
        _errorMessage =
            '403 Forbidden: ${e.message} (${currentUser?.email ?? 'Current user'} does not have admin permission to create tasks.)';
      } else {
        _errorMessage = e.message;
      }
      _successMessage = null;
    } catch (e) {
      _errorMessage = 'Network or unexpected error: $e';
      _successMessage = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
