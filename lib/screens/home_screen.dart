import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../repositories/task_repository.dart';
import '../services/session_service.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onToggleTheme;

  const HomeScreen({super.key, this.onToggleTheme});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _session = SessionService();
  final _tasksRepo = TaskRepository();

  int? _userId;
  bool _isLoading = true;
  String? _errorMessage;
  List<TaskModel> _tasks = [];

  // Search and filter state
  String _searchQuery = "";
  int? _priorityFilter; // null = all, 0 = normal, 1 = medium, 2 = high
  bool? _completionFilter; // null = all, true = done, false = not done

  @override
  void initState() {
    super.initState();
    _initializeSession();
  }

  Future<void> _initializeSession() async {
    try {
      final uid = await _session.getUserId();
      if (!mounted) return;

      if (uid == null) {
        _navigateToLogin();
        return;
      }

      _userId = uid;
      await _loadTasks();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = "Failed to load session";
      });
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _loadTasks() async {
    if (_userId == null) return;

    setState(() => _isLoading = true);

    try {
      final rows = await _tasksRepo.getTasks(
        userId: _userId!,
        searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
        priorityFilter: _priorityFilter,
        isDoneFilter: _completionFilter,
      );
      if (!mounted) return;

      setState(() {
        _tasks = rows;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = "Could not refresh tasks";
      });
    }
  }

  // -----------------------------
  // Task add/edit sheet
  // -----------------------------

  Future<void> _showTaskSheet({TaskModel? existingTask}) async {
    if (_userId == null) return;

    final draft = await showModalBottomSheet<_TaskDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TaskEditorSheet(existingTask: existingTask),
    );

    // Cancelled
    if (draft == null) return;

    try {
      if (existingTask != null) {
        await _tasksRepo.updateTask(
          taskId: existingTask.id!,
          title: draft.title,
          priority: draft.priority,
          description: draft.description,
          dueDate: draft.dueDate,
          category: draft.category,
          subtasks: draft.subtasks,
        );
      } else {
        await _tasksRepo.addTask(
          userId: _userId!,
          title: draft.title,
          priority: draft.priority,
          description: draft.description,
          dueDate: draft.dueDate,
          category: draft.category,
          subtasks: draft.subtasks,
        );
      }

      if (!mounted) return;
      await _loadTasks();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to save task: $e")));
    }
  }

  // -----------------------------
  // Delete helpers
  // -----------------------------

  Future<bool> _confirmDeleteDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Task?"),
        content: const Text("This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    return confirmed == true;
  }

  Future<void> _deleteTaskFromDb(TaskModel task) async {
    await _tasksRepo.deleteTask(taskId: task.id!);
  }

  // -----------------------------
  // Search and Filter handlers
  // -----------------------------

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query);
    _loadTasks();
  }

  void _onPriorityFilterChanged(int? priority) {
    setState(() => _priorityFilter = priority);
    _loadTasks();
  }

  void _onCompletionFilterChanged(bool? completion) {
    setState(() => _completionFilter = completion);
    _loadTasks();
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = "";
      _priorityFilter = null;
      _completionFilter = null;
    });
    _loadTasks();
  }

  // -----------------------------
  // UI
  // -----------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "My Tasks",
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        foregroundColor: theme.colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: "Toggle Theme",
            onPressed: widget.onToggleTheme,
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          IconButton(
            tooltip: "Refresh",
            onPressed: _loadTasks,
            icon: Icon(
              Icons.refresh,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          IconButton(
            tooltip: "Logout",
            onPressed: () async {
              await _session.clear();
              if (!mounted) return;
              _navigateToLogin();
            },
            icon: Icon(Icons.logout, color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTaskSheet(),
        label: const Text(
          "Add Task",
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        icon: const Icon(Icons.add),
        elevation: 4,
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final theme = Theme.of(context);
    return Column(
      children: [
        // Search and Filter Section
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant.withOpacity(0.3),
                width: 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search Bar
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                    0.3,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.outline.withOpacity(0.2),
                  ),
                ),
                child: TextField(
                  onChanged: _onSearchChanged,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    hintText: "Search tasks...",
                    hintStyle: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(
                        0.7,
                      ),
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    // Priority Filters
                    _buildFilterChip(
                      label: "All Priorities",
                      selected: _priorityFilter == null,
                      onSelected: (_) => _onPriorityFilterChanged(null),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: "Normal",
                      selected: _priorityFilter == 0,
                      onSelected: (selected) =>
                          _onPriorityFilterChanged(selected ? 0 : null),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: "Medium",
                      selected: _priorityFilter == 1,
                      onSelected: (selected) =>
                          _onPriorityFilterChanged(selected ? 1 : null),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: "High",
                      selected: _priorityFilter == 2,
                      onSelected: (selected) =>
                          _onPriorityFilterChanged(selected ? 2 : null),
                    ),
                    const SizedBox(width: 16),
                    // Completion Filters
                    _buildFilterChip(
                      label: "All Tasks",
                      selected: _completionFilter == null,
                      onSelected: (_) => _onCompletionFilterChanged(null),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: "Pending",
                      selected: _completionFilter == false,
                      onSelected: (selected) =>
                          _onCompletionFilterChanged(selected ? false : null),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: "Completed",
                      selected: _completionFilter == true,
                      onSelected: (selected) =>
                          _onCompletionFilterChanged(selected ? true : null),
                    ),
                    const SizedBox(width: 16),
                    // Clear Filters
                    if (_searchQuery.isNotEmpty ||
                        _priorityFilter != null ||
                        _completionFilter != null)
                      ActionChip(
                        label: const Text("Clear Filters"),
                        onPressed: _clearFilters,
                        avatar: const Icon(Icons.clear),
                        backgroundColor: theme.colorScheme.errorContainer,
                        labelStyle: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Task List
        Expanded(child: _buildTaskList()),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    final theme = Theme.of(context);
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withOpacity(
        0.3,
      ),
      selectedColor: theme.colorScheme.primaryContainer,
      checkmarkColor: theme.colorScheme.onPrimaryContainer,
      side: BorderSide(
        color: selected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.outline.withOpacity(0.2),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _buildTaskList() {
    if (_isLoading && _tasks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _tasks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_errorMessage!),
            TextButton(onPressed: _loadTasks, child: const Text("Retry")),
          ],
        ),
      );
    }

    if (_tasks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.assignment_turned_in_outlined,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              _hasActiveFilters
                  ? "No tasks match your filters"
                  : "All caught up!",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              _hasActiveFilters
                  ? "Try adjusting your search or filters"
                  : "Tap 'Add Task' to start tracking.",
            ),
            if (_hasActiveFilters)
              TextButton(
                onPressed: _clearFilters,
                child: const Text("Clear Filters"),
              ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTasks,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: _tasks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, index) {
          final task = _tasks[index];

          return _TaskCard(
            task: task,
            onToggle: () async {
              await _tasksRepo.toggleDone(
                taskId: task.id!,
                isDone: !task.isDone,
              );
              await _loadTasks();
            },
            onEdit: () => _showTaskSheet(existingTask: task),

            // Dismissible delete flow
            onConfirmDelete: _confirmDeleteDialog,
            onDismissedDelete: () async {
              // REQUIRED: remove from list immediately once dismissed
              final removedTask = task;
              final removedIndex = index;

              setState(() {
                _tasks.removeAt(removedIndex);
              });

              try {
                await _deleteTaskFromDb(removedTask);
              } catch (e) {
                if (!mounted) return;
                // restore on failure
                setState(() {
                  _tasks.insert(removedIndex, removedTask);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Failed to delete task: $e")),
                );
              }
            },
          );
        },
      ),
    );
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _priorityFilter != null ||
      _completionFilter != null;
}

// ----------------------------------------------------
// Task card with safe Dismissible implementation
// ----------------------------------------------------

class _TaskCard extends StatelessWidget {
  final TaskModel task;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  final Future<bool> Function() onConfirmDelete;
  final Future<void> Function() onDismissedDelete;

  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onConfirmDelete,
    required this.onDismissedDelete,
  });

  String _formatDueDate(String dueDateString) {
    try {
      final dueDate = DateTime.parse(dueDateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueDateOnly = DateTime(dueDate.year, dueDate.month, dueDate.day);

      final difference = dueDateOnly.difference(today).inDays;

      if (difference == 0) {
        return 'Today';
      } else if (difference == 1) {
        return 'Tomorrow';
      } else if (difference == -1) {
        return 'Yesterday';
      } else if (difference > 0 && difference <= 7) {
        return '${dueDateOnly.toLocal().toString().split(' ')[0]} (${difference}d)';
      } else {
        return dueDateOnly.toLocal().toString().split(' ')[0];
      }
    } catch (e) {
      return dueDateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dismissible(
      key: ValueKey(task.id), // stable key
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
          size: 28,
        ),
      ),

      // Ask first. If false -> cancel swipe and keep widget.
      confirmDismiss: (_) => onConfirmDelete(),

      // If dismissed, remove from list immediately (handled by parent),
      // then do DB delete in parent.
      onDismissed: (_) => onDismissedDelete(),

      child: Card(
        margin: EdgeInsets.zero,
        elevation: 2,
        shadowColor: theme.shadowColor.withOpacity(0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: task.isDone
                ? theme.colorScheme.outlineVariant.withOpacity(0.3)
                : theme.colorScheme.outlineVariant.withOpacity(0.5),
            width: 1,
          ),
        ),
        color: task.isDone
            ? theme.colorScheme.surfaceContainerHighest.withOpacity(0.3)
            : theme.colorScheme.surface,
        child: InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row with checkbox, title, and priority
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Transform.scale(
                      scale: 1.1,
                      child: Checkbox(
                        value: task.isDone,
                        onChanged: (_) => onToggle(),
                        shape: const CircleBorder(),
                        activeColor: theme.colorScheme.primary,
                        checkColor: theme.colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: task.isDone
                                  ? theme.colorScheme.onSurfaceVariant
                                        .withOpacity(0.6)
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _PriorityBadge(priority: task.priority),
                        ],
                      ),
                    ),
                  ],
                ),

                // Description
                if (task.description != null &&
                    task.description!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withOpacity(0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      task.description!,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: task.isDone
                            ? theme.colorScheme.onSurfaceVariant.withOpacity(
                                0.6,
                              )
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],

                // Category and Due Date row
                if (task.category != null || task.dueDate != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (task.category != null &&
                          task.category!.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer
                                .withOpacity(0.8),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.category_outlined,
                                size: 14,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                task.category!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (task.dueDate != null) const SizedBox(width: 8),
                      ],
                      if (task.dueDate != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer
                                .withOpacity(0.8),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: theme.colorScheme.onSecondaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _formatDueDate(task.dueDate!),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],

                // Subtasks
                if (task.subtasks.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiaryContainer.withOpacity(
                        0.3,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.checklist_outlined,
                              size: 16,
                              color: theme.colorScheme.onTertiaryContainer,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Subtasks (${task.subtasks.length})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...task.subtasks
                            .take(3)
                            .map(
                              (subtask) => Padding(
                                padding: const EdgeInsets.only(
                                  left: 22,
                                  bottom: 4,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '•',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: task.isDone
                                            ? theme.colorScheme.onSurfaceVariant
                                                  .withOpacity(0.6)
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        subtask,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.3,
                                          color: task.isDone
                                              ? theme
                                                    .colorScheme
                                                    .onSurfaceVariant
                                                    .withOpacity(0.6)
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        if (task.subtasks.length > 3)
                          Padding(
                            padding: const EdgeInsets.only(left: 22, top: 4),
                            child: Text(
                              '...and ${task.subtasks.length - 3} more',
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: theme.colorScheme.onSurfaceVariant
                                    .withOpacity(0.7),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                // Tap to edit hint
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 12,
                        color: theme.colorScheme.onSurfaceVariant.withOpacity(
                          0.6,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Tap to edit',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurfaceVariant.withOpacity(
                            0.6,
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
    );
  }
}

// ----------------------------------------------------
// Priority badge
// ----------------------------------------------------

class _PriorityBadge extends StatelessWidget {
  final int priority;
  const _PriorityBadge({required this.priority});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;

    final config = switch (priority) {
      2 => (label: "High", bg: c.errorContainer, fg: c.onErrorContainer),
      1 => (
        label: "Medium",
        bg: c.secondaryContainer,
        fg: c.onSecondaryContainer,
      ),
      _ => (label: "Normal", bg: c.surfaceVariant, fg: c.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: config.bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        config.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: config.fg,
        ),
      ),
    );
  }
}

// ----------------------------------------------------
// Bottom sheet implementation (controller lifecycle safe)
// ----------------------------------------------------

class _TaskDraft {
  final String title;
  final String? description;
  final int priority;
  final String? dueDate;
  final String? category;
  final List<String> subtasks;

  const _TaskDraft({
    required this.title,
    this.description,
    required this.priority,
    this.dueDate,
    this.category,
    this.subtasks = const [],
  });
}

class _TaskEditorSheet extends StatefulWidget {
  final TaskModel? existingTask;
  const _TaskEditorSheet({this.existingTask});

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late int _priority;
  late String? _dueDate;
  late List<String> _subtasks;

  bool get _isEditing => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.existingTask?.title ?? "",
    );
    _descriptionController = TextEditingController(
      text: widget.existingTask?.description ?? "",
    );
    _categoryController = TextEditingController(
      text: widget.existingTask?.category ?? "",
    );
    _priority = widget.existingTask?.priority ?? 0;
    _dueDate = widget.existingTask?.dueDate;
    _subtasks = List.from(widget.existingTask?.subtasks ?? []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  _isEditing ? Icons.edit_outlined : Icons.add_task_outlined,
                  size: 28,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  _isEditing ? "Edit Task" : "New Task",
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Title Field
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                  0.3,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.outline.withOpacity(0.2),
                ),
              ),
              child: TextField(
                controller: _titleController,
                autofocus: true,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  labelText: "What needs to be done?",
                  labelStyle: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
                  prefixIcon: Icon(
                    Icons.title,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Description Field
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                  0.3,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.outline.withOpacity(0.2),
                ),
              ),
              child: TextField(
                controller: _descriptionController,
                maxLines: 4,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: theme.colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  labelText: "Description (optional)",
                  labelStyle: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  hintText: "Add more details about this task...",
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
                  alignLabelWithHint: true,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Category and Due Date Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outline.withOpacity(0.2),
                      ),
                    ),
                    child: TextField(
                      controller: _categoryController,
                      style: TextStyle(
                        fontSize: 15,
                        color: theme.colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        labelText: "Category",
                        labelStyle: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                        hintText: "e.g., Work, Personal",
                        hintStyle: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant.withOpacity(
                            0.6,
                          ),
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(16),
                        prefixIcon: Icon(
                          Icons.category_outlined,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dueDate != null
                            ? DateTime.parse(_dueDate!)
                            : DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _dueDate = picked.toIso8601String());
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withOpacity(0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.outline.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Due Date",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _dueDate != null
                                      ? DateTime.parse(
                                          _dueDate!,
                                        ).toLocal().toString().split(' ')[0]
                                      : "Select date",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: _dueDate != null
                                        ? theme.colorScheme.onSurface
                                        : theme.colorScheme.onSurfaceVariant
                                              .withOpacity(0.6),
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
              ],
            ),

            const SizedBox(height: 24),

            // Priority Section
            Text(
              "Priority",
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                  0.3,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    label: Text("Normal"),
                    icon: Icon(Icons.flag_outlined),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text("Medium"),
                    icon: Icon(Icons.flag),
                  ),
                  ButtonSegment(
                    value: 2,
                    label: Text("High"),
                    icon: Icon(Icons.flag_circle),
                  ),
                ],
                selected: {_priority},
                onSelectionChanged: (val) =>
                    setState(() => _priority = val.first),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return theme.colorScheme.primaryContainer;
                    }
                    return Colors.transparent;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return theme.colorScheme.onPrimaryContainer;
                    }
                    return theme.colorScheme.onSurfaceVariant;
                  }),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Subtasks section
            Row(
              children: [
                Icon(
                  Icons.checklist_outlined,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(
                  "Subtasks",
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                IconButton.filledTonal(
                  onPressed: () => _addSubtask(),
                  icon: const Icon(Icons.add),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_subtasks.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                    0.2,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.outline.withOpacity(0.1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline,
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(
                        0.6,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Break down your task into smaller, manageable steps",
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant.withOpacity(
                            0.8,
                          ),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._subtasks.asMap().entries.map((entry) {
                final index = entry.key;
                final subtask = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withOpacity(0.3),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: theme.colorScheme.outline.withOpacity(0.2),
                            ),
                          ),
                          child: TextField(
                            controller: TextEditingController(text: subtask),
                            onChanged: (value) => _subtasks[index] = value,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText: "Subtask ${index + 1}",
                              hintStyle: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant
                                    .withOpacity(0.6),
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _subtasks.removeAt(index)),
                        icon: Icon(
                          Icons.remove_circle_outline,
                          color: theme.colorScheme.error,
                        ),
                        tooltip: "Remove subtask",
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 32),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, null),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: theme.colorScheme.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      "Cancel",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      final title = _titleController.text.trim();
                      if (title.isEmpty) return;

                      Navigator.pop(
                        context,
                        _TaskDraft(
                          title: title,
                          description:
                              _descriptionController.text.trim().isEmpty
                              ? null
                              : _descriptionController.text.trim(),
                          priority: _priority,
                          dueDate: _dueDate,
                          category: _categoryController.text.trim().isEmpty
                              ? null
                              : _categoryController.text.trim(),
                          subtasks: _subtasks
                              .where((s) => s.trim().isNotEmpty)
                              .toList(),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isEditing ? "Save Changes" : "Create Task",
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _addSubtask() {
    setState(() => _subtasks.add(""));
  }
}
