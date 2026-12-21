import 'package:flutter/material.dart';
import '../models/task.dart';

class TaskCard extends StatelessWidget {
  final TaskItem task;
  final bool? selected;
  final ValueChanged<bool?>? onSelectedChanged;
  final ValueChanged<String>? onStatusChanged;

  const TaskCard({
    super.key,
    required this.task,
    this.selected,
    this.onSelectedChanged,
    this.onStatusChanged,
  });

  static const Color _neon = Color(0xFFB6FF5C);
  static const Color _cardSurface = Color(0xFF141B16);

  Color _priorityAccent(String priority) {
    switch (priority) {
      case 'high':
        return const Color(0xFFFF6B6B);
      case 'medium':
        return const Color(0xFFFFB84D);
      default:
        return const Color(0xFF5CE1E6);
    }
  }

  Color _statusAccent(String status) {
    switch (status) {
      case 'done':
        return _neon;
      case 'in_progress':
        return const Color(0xFFFFD166);
      default:
        return const Color(0xFF8FA396);
    }
  }

  Widget _badge({
    required String label,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = selected ?? false;
    final priorityColor = _priorityAccent(task.priority);
    final statusColor = _statusAccent(task.status);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: (isSelected ? const Color(0xFF1A261E) : _cardSurface)
              .withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? _neon.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.09),
            width: isSelected ? 1.4 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (isSelected ? _neon : Colors.black)
                  .withValues(alpha: isSelected ? 0.08 : 0.25),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: priorityColor),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onSelectedChanged != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Checkbox(
                        value: isSelected,
                        onChanged: onSelectedChanged,
                        activeColor: _neon,
                        checkColor: const Color(0xFF080B09),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                task.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _badge(
                                  label: 'priority: ${task.priority}',
                                  accent: priorityColor,
                                ),
                                _badge(
                                  label: 'status: ${task.status}',
                                  accent: statusColor,
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (task.description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            task.description,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.70),
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.07),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    task.assignedTo != null
                                        ? Icons.person_outline_rounded
                                        : Icons.person_off_outlined,
                                    size: 16,
                                    color: task.assignedTo != null
                                        ? _neon
                                        : Colors.white38,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      task.assignedTo != null
                                          ? 'Assigned to: ${task.assignedTo}'
                                          : 'Unassigned',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: task.assignedTo != null
                                            ? _neon.withValues(alpha: 0.92)
                                            : Colors.white54,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (onStatusChanged != null) ...[
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: task.status,
                                    isDense: true,
                                    dropdownColor: const Color(0xFF18221B),
                                    iconEnabledColor: _neon,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'todo',
                                        child: Text('todo'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'in_progress',
                                        child: Text('in_progress'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'done',
                                        child: Text('done'),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null && val != task.status) {
                                        onStatusChanged!(val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
