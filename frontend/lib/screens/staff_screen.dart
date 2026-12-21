import 'dart:ui';
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/status_banner.dart';
import '../widgets/task_card.dart';

class StaffScreen extends StatefulWidget {
  final AppState appState;

  const StaffScreen({super.key, required this.appState});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen>
    with TickerProviderStateMixin {
  static const Color neon = Color(0xFFB6FF5C);
  static const Color background = Color(0xFF080B09);

  late AnimationController _backgroundController;
  late AnimationController _entranceController;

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
    _backgroundController.dispose();
    _entranceController.dispose();
    super.dispose();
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

  Widget _background() {
    return AnimatedBuilder(
      animation: _backgroundController,
      builder: (context, child) {
        final value = _backgroundController.value;

        return Stack(
          children: [
            Container(color: background),
            Positioned(
              top: -100 + value * 80,
              left: -100 + value * 90,
              child: _glow(300, neon.withOpacity(0.10)),
            ),
            Positioned(
              bottom: -100 + value * 60,
              right: -100 + value * 80,
              child: _glow(350, const Color(0xFF286B49).withOpacity(0.17)),
            ),
            Positioned(
              top: 350,
              right: -100 + value * 30,
              child: _glow(220, neon.withOpacity(0.04)),
            ),
          ],
        );
      },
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

  Widget _header(String name, String email) {
    return Row(
      children: [
        Container(
          height: 55,
          width: 55,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(
              colors: [Color(0xFFD6FF91), Color(0xFF75C934)],
            ),
            boxShadow: [
              BoxShadow(color: neon.withOpacity(0.22), blurRadius: 20),
            ],
          ),
          child: const Icon(
            Icons.person_rounded,
            color: Color(0xFF101A0B),
            size: 30,
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'STAFF WORKSPACE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),

        IconButton(
          onPressed: widget.appState.isLoading
              ? null
              : widget.appState.loadMyTasks,
          tooltip: 'Refresh tasks',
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

  Widget _heading(String title, String subtitle, IconData icon) {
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

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: _glass(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 13),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _statistics(List<dynamic> tasks) {
    final total = tasks.length;

    final todo = tasks.where((task) => task.status == 'todo').length;

    final progress = tasks.where((task) => task.status == 'in_progress').length;

    final completed = tasks.where((task) => task.status == 'done').length;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            children: [
              Row(
                children: [
                  _statCard('Total', '$total', Icons.dashboard_rounded, neon),
                  const SizedBox(width: 10),
                  _statCard(
                    'To Do',
                    '$todo',
                    Icons.pending_actions_rounded,
                    Colors.orangeAccent,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _statCard(
                    'In Progress',
                    '$progress',
                    Icons.timelapse_rounded,
                    Colors.blueAccent,
                  ),
                  const SizedBox(width: 10),
                  _statCard(
                    'Completed',
                    '$completed',
                    Icons.check_circle_outline,
                    Colors.greenAccent,
                  ),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            _statCard('Total', '$total', Icons.dashboard_rounded, neon),
            const SizedBox(width: 9),
            _statCard(
              'To Do',
              '$todo',
              Icons.pending_actions_rounded,
              Colors.orangeAccent,
            ),
            const SizedBox(width: 9),
            _statCard(
              'Active',
              '$progress',
              Icons.timelapse_rounded,
              Colors.blueAccent,
            ),
            const SizedBox(width: 9),
            _statCard(
              'Done',
              '$completed',
              Icons.check_circle_outline,
              Colors.greenAccent,
            ),
          ],
        );
      },
    );
  }

  Widget _accountPanel(
    String email,
    String role,
    int assigned,
    String cacheBackend,
    bool cacheHit,
  ) {
    return _glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(
            'Account Information',
            'Your workspace and backend details',
            Icons.account_circle_outlined,
          ),

          const SizedBox(height: 20),

          _infoRow(Icons.email_outlined, 'Email Address', email),

          const SizedBox(height: 15),

          _infoRow(Icons.badge_outlined, 'Account Role', role.toUpperCase()),

          const SizedBox(height: 15),

          _infoRow(Icons.assignment_outlined, 'Assigned Tasks', '$assigned'),

          const SizedBox(height: 15),

          _infoRow(Icons.storage_rounded, 'Cache Backend', cacheBackend),

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cacheHit
                  ? Colors.greenAccent.withOpacity(0.07)
                  : Colors.blueAccent.withOpacity(0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: cacheHit
                    ? Colors.greenAccent.withOpacity(0.2)
                    : Colors.blueAccent.withOpacity(0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  cacheHit ? Icons.bolt_rounded : Icons.storage_outlined,
                  color: cacheHit ? Colors.greenAccent : Colors.blueAccent,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Cache Performance',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    cacheHit ? 'CACHE HIT' : 'CACHE MISS',
                    key: ValueKey(cacheHit),
                    style: TextStyle(
                      color: cacheHit ? Colors.greenAccent : Colors.blueAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: neon, size: 19),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _testingPanel(AppState state) {
    return _glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            'API Testing',
            'Test backend permissions and caching',
            Icons.terminal_rounded,
          ),

          const SizedBox(height: 18),

          OutlinedButton.icon(
            onPressed: state.isLoading ? null : state.loadMyTasks,
            icon: const Icon(Icons.refresh_rounded, color: neon),
            label: const Text(
              'Fetch Again (Test Cache)',
              style: TextStyle(color: neon),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: neon.withOpacity(0.35)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),

          const SizedBox(height: 12),

          OutlinedButton.icon(
            onPressed: state.isLoading
                ? null
                : state.attemptRestrictedCreateTask,
            icon: const Icon(
              Icons.gpp_bad_outlined,
              color: Colors.orangeAccent,
            ),
            label: const Text(
              'Test Create Task (Expect 403)',
              style: TextStyle(color: Colors.orangeAccent),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: Colors.orangeAccent.withOpacity(0.3)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Restricted endpoint test verifies staff permissions.',
            style: TextStyle(color: Colors.white38, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return _glass(
      padding: const EdgeInsets.symmetric(vertical: 45, horizontal: 20),
      child: const Column(
        children: [
          Icon(Icons.inbox_rounded, size: 55, color: neon),
          SizedBox(height: 15),
          Text(
            'All Clear!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'No tasks are currently assigned to you.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _taskList(List<dynamic> tasks) {
    return Column(
      children: tasks.asMap().entries.map((entry) {
        final task = entry.value;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(task.id),
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 350 + entry.key.clamp(0, 8) * 60),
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
              onStatusChanged: (newStatus) {
                widget.appState.updateTaskStatus(task.id, newStatus);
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
    final myTasks = state.myTasksResponse;
    final tasks = myTasks?.tasks ?? [];

    final email = myTasks?.userEmail ?? user?.email ?? '';
    final role = myTasks?.userRole ?? user?.role ?? 'staff';

    final assigned = myTasks?.totalAssignedTasks ?? 0;
    final cacheBackend = myTasks?.cacheBackend ?? '-';
    final cacheHit = myTasks?.cacheHit == true;

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned.fill(child: _background()),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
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
                        child: _header(user?.fullName ?? 'Staff', email),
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

                            const SizedBox(height: 18),

                            const Text(
                              'My Overview',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),

                            const SizedBox(height: 13),

                            _statistics(tasks),

                            const SizedBox(height: 22),

                            _accountPanel(
                              email,
                              role,
                              assigned,
                              cacheBackend,
                              cacheHit,
                            ),

                            const SizedBox(height: 18),

                            _testingPanel(state),

                            const SizedBox(height: 25),

                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'My Assigned Tasks',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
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

                            const SizedBox(height: 15),

                            if (tasks.isEmpty && !state.isLoading)
                              _emptyState()
                            else
                              _taskList(tasks),

                            const SizedBox(height: 25),

                            const Center(
                              child: Text(
                                'STAFF WORKSPACE • POWERED BY RUST API',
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
