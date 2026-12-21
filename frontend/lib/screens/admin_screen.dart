import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/user.dart';
import '../state/app_state.dart';
import '../widgets/status_banner.dart';
import '../widgets/task_card.dart';

class AdminScreen extends StatefulWidget {
  final AppState appState;

  const AdminScreen({super.key, required this.appState});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with TickerProviderStateMixin {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _priority = 'medium';
  String _status = 'todo';

  final Set<String> _selectedTaskIds = {};

  late AnimationController _backgroundController;
  late AnimationController _entranceController;

  static const Color neon = Color(0xFFB6FF5C);
  static const Color background = Color(0xFF080B09);

  @override
  void initState() {
    super.initState();

    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _backgroundController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  AppUser? get _jamesBondUser {
    for (final user in widget.appState.users) {
      if (user.email.toLowerCase() == 'jamesbond@example.com' ||
          user.role == 'staff') {
        return user;
      }
    }
    return null;
  }

  Future<void> _handleCreateTask() async {
    final title = _titleController.text.trim();

    if (title.isEmpty) {
      return;
    }

    final ok = await widget.appState.createTask(
      title: title,
      description: _descriptionController.text,
      status: _status,
      priority: _priority,
    );

    if (!mounted) return;

    if (ok) {
      setState(() {
        _titleController.clear();
        _descriptionController.clear();
      });
    }
  }

  Future<void> _handleAssignSelected() async {
    final target = _jamesBondUser;

    if (target == null || _selectedTaskIds.isEmpty) return;

    final ok = await widget.appState.assignTasksToUser(
      taskIds: _selectedTaskIds.toList(),
      targetUserId: target.id,
    );

    if (!mounted) return;

    if (ok) {
      setState(() {
        _selectedTaskIds.clear();
      });
    }
  }

  Widget _background() {
    return AnimatedBuilder(
      animation: _backgroundController,
      builder: (context, child) {
        final value = _backgroundController.value;

        return Stack(
          children: [
            Container(color: background),
            Positioned(
              top: -100 + value * 70,
              left: -100 + value * 100,
              child: _glow(300, neon.withOpacity(0.10)),
            ),
            Positioned(
              bottom: -120 + value * 60,
              right: -100 + value * 80,
              child: _glow(350, const Color(0xFF286B49).withOpacity(0.18)),
            ),
            Positioned(
              top: 300,
              right: -100 + value * 30,
              child: _glow(220, neon.withOpacity(0.04)),
            ),
          ],
        );
      },
    );
  }

  Widget _glow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 30)],
      ),
    );
  }

  Widget _glass({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(18),
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xFF141B16).withOpacity(0.85),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withOpacity(0.09)),
            boxShadow: [
              BoxShadow(color: neon.withOpacity(0.035), blurRadius: 25),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: neon, size: 19),
      filled: true,
      fillColor: Colors.white.withOpacity(0.035),
      labelStyle: const TextStyle(color: Colors.white54),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.09)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: neon, width: 1.4),
      ),
    );
  }

  Widget _header(AppUser? user) {
    return Row(
      children: [
        Container(
          height: 54,
          width: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(
              colors: [Color(0xFFD6FF91), Color(0xFF75C934)],
            ),
            boxShadow: [
              BoxShadow(color: neon.withOpacity(0.2), blurRadius: 20),
            ],
          ),
          child: const Icon(
            Icons.admin_panel_settings_rounded,
            color: Color(0xFF101A0B),
            size: 29,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ADMIN CONSOLE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                'Welcome, ${user?.fullName ?? "Admin"}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: widget.appState.isLoading
              ? null
              : widget.appState.loadAdminDashboard,
          tooltip: 'Refresh dashboard',
          icon: const Icon(Icons.refresh_rounded, color: neon),
        ),
        IconButton(
          onPressed: widget.appState.logout,
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout_rounded, color: Colors.white70),
        ),
      ],
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: _glass(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 14),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _statistics(List<dynamic> tasks) {
    final completed = tasks.where((t) => t.status == 'done').length;
    final inProgress = tasks.where((t) => t.status == 'in_progress').length;
    final pending = tasks.where((t) => t.status == 'todo').length;

    return Row(
      children: [
        _statCard(
          'Total Tasks',
          '${tasks.length}',
          Icons.dashboard_rounded,
          neon,
        ),
        const SizedBox(width: 10),
        _statCard(
          'In Progress',
          '$inProgress',
          Icons.timelapse_rounded,
          Colors.orangeAccent,
        ),
        const SizedBox(width: 10),
        _statCard(
          'Completed',
          '$completed',
          Icons.check_circle_outline_rounded,
          Colors.greenAccent,
        ),
      ],
    );
  }

  Widget _sectionHeading(String title, String subtitle, IconData icon) {
    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: neon.withOpacity(0.09),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: neon),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _createTaskForm(AppState state) {
    return _glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            'Create New Task',
            'Add and configure a new task',
            Icons.add_task_rounded,
          ),
          const SizedBox(height: 22),

          TextField(
            controller: _titleController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Task Title', Icons.title_rounded),
          ),

          const SizedBox(height: 13),

          TextField(
            controller: _descriptionController,
            maxLines: 3,
            minLines: 2,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration(
              'Description',
              Icons.description_outlined,
            ),
          ),

          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;

              final priority = _selector('Priority', _priority, {
                'high': 'High',
                'medium': 'Medium',
                'low': 'Low',
              }, (v) => setState(() => _priority = v));

              final status = _selector('Status', _status, {
                'todo': 'To Do',
                'in_progress': 'In Progress',
                'done': 'Done',
              }, (v) => setState(() => _status = v));

              if (compact) {
                return Column(
                  children: [priority, const SizedBox(height: 12), status],
                );
              }

              return Row(
                children: [
                  Expanded(child: priority),
                  const SizedBox(width: 12),
                  Expanded(child: status),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 53,
            child: FilledButton.icon(
              onPressed: state.isLoading ? null : _handleCreateTask,
              icon: const Icon(Icons.add_circle_outline, color: Colors.black),
              label: const Text(
                'Create Task',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: neon,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selector(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      dropdownColor: const Color(0xFF18221B),
      style: const TextStyle(color: Colors.white),
      decoration: _inputDecoration(label, Icons.tune_rounded),
      items: options.entries.map((entry) {
        return DropdownMenuItem(value: entry.key, child: Text(entry.value));
      }).toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  Widget _assignmentPanel(AppUser? bond, AppState state) {
    final count = _selectedTaskIds.length;

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: _glass(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.assignment_ind_rounded, color: neon, size: 23),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Bulk Assignment',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '$count selected',
                  style: const TextStyle(color: neon, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              bond == null
                  ? 'No staff user found.'
                  : 'Assign selected tasks to ${bond.fullName}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (count > 0) ...[
              const SizedBox(height: 15),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: state.isLoading || bond == null
                      ? null
                      : _handleAssignSelected,
                  icon: const Icon(Icons.send_rounded, color: Colors.black),
                  label: const Text(
                    'Assign Selected Tasks',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: neon,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _taskList(List<dynamic> tasks, AppState state) {
    if (tasks.isEmpty && !state.isLoading) {
      return _glass(
        padding: const EdgeInsets.symmetric(vertical: 45, horizontal: 20),
        child: const Column(
          children: [
            Icon(Icons.inbox_rounded, color: neon, size: 50),
            SizedBox(height: 15),
            Text(
              'No Tasks Yet',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            SizedBox(height: 7),
            Text(
              'Create your first task to get started.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: tasks.asMap().entries.map((entry) {
        final task = entry.value;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(task.id),
            tween: Tween(begin: 0.0, end: 1.0),
            duration: Duration(
              milliseconds: 350 + (entry.key.clamp(0, 8) * 60),
            ),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: TaskCard(
              task: task,
              selected: _selectedTaskIds.contains(task.id),
              onSelectedChanged: (checked) {
                setState(() {
                  if (checked == true) {
                    _selectedTaskIds.add(task.id);
                  } else {
                    _selectedTaskIds.remove(task.id);
                  }
                });
              },
              onStatusChanged: (newStatus) {
                state.updateTaskStatus(task.id, newStatus);
              },
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final user = state.currentUser;
    final tasks = state.allTasks;
    final bond = _jamesBondUser;

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned.fill(child: _background()),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: AnimatedBuilder(
                  animation: _entranceController,
                  builder: (context, child) {
                    final progress = Curves.easeOutCubic.transform(
                      _entranceController.value,
                    );

                    return Opacity(
                      opacity: progress,
                      child: Transform.translate(
                        offset: Offset(0, 25 * (1 - progress)),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                        child: _header(user),
                      ),

                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
                          children: [
                            StatusBanner(
                              errorMessage: state.errorMessage,
                              successMessage: state.successMessage,
                              onDismiss: state.clearMessages,
                            ),

                            if (state.isLoading) ...[
                              const SizedBox(height: 12),
                              const LinearProgressIndicator(
                                color: neon,
                                backgroundColor: Colors.white12,
                              ),
                            ],

                            const SizedBox(height: 16),

                            const Text(
                              'Overview',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),

                            const SizedBox(height: 13),

                            _statistics(tasks),

                            const SizedBox(height: 24),

                            _createTaskForm(state),

                            const SizedBox(height: 24),

                            _assignmentPanel(bond, state),

                            const SizedBox(height: 24),

                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'All Tasks',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: neon.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: neon.withOpacity(0.2),
                                    ),
                                  ),
                                  child: Text(
                                    '${tasks.length} TASKS',
                                    style: const TextStyle(
                                      color: neon,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            _taskList(tasks, state),

                            const SizedBox(height: 20),

                            const Center(
                              child: Text(
                                'ADMIN CONTROL CENTER • POWERED BY RUST API',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white24,
                                  fontSize: 9,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
