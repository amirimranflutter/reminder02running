import 'package:flutter/material.dart';
import 'package:reminder_02/reminder01/service.dart';
import 'add_edit.dart';
import 'model.dart';
import 'database_helper.dart';

class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  List<Reminder> _allReminders = [];
  List<Reminder> _filteredReminders = [];
  List<Reminder> _upcomingReminders = [];
  List<Reminder> _overdueReminders = [];
  List<Reminder> _todayReminders = [];

  String _selectedFilter = 'All';
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  late TabController _tabController;

  final List<String> _filterOptions = ['All', 'Today', 'Upcoming', 'Overdue', 'Completed'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initializeApp();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    await NotificationService.initialize();
    await _loadReminders();
  }

  Future<void> _loadReminders() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final allReminders = await DatabaseHelper.instance.getAllReminders();
      final upcomingReminders = await DatabaseHelper.instance.getUpcomingReminders();
      final overdueReminders = await DatabaseHelper.instance.getOverdueReminders();
      final todayReminders = await DatabaseHelper.instance.getTodayReminders();

      setState(() {
        _allReminders = allReminders;
        _upcomingReminders = upcomingReminders;
        _overdueReminders = overdueReminders;
        _todayReminders = todayReminders;
        _applyFilter();
        _isLoading = false;
      });

      // Reschedule notifications for active reminders
      await NotificationService.rescheduleAllActiveReminders(_upcomingReminders);
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Error loading reminders: ${e.toString()}', isError: true);
    }
  }

  void _applyFilter() {
    List<Reminder> filtered;

    switch (_selectedFilter) {
      case 'Today':
        filtered = _todayReminders;
        break;
      case 'Upcoming':
        filtered = _upcomingReminders;
        break;
      case 'Overdue':
        filtered = _overdueReminders;
        break;
      case 'Completed':
        filtered = _allReminders.where((r) => r.isCompleted).toList();
        break;
      default:
        filtered = _allReminders;
    }

    // Apply search filter
    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      filtered = filtered.where((reminder) {
        return reminder.title.toLowerCase().contains(searchTerm) ||
            (reminder.description?.toLowerCase().contains(searchTerm) ?? false);
      }).toList();
    }

    setState(() {
      _filteredReminders = filtered;
    });
  }

  Future<void> _navigateToAddEdit({Reminder? reminder}) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AddEditReminderScreen(
          reminder: reminder,
          isEditing: reminder != null,
        ),
      ),
    );

    if (result == true) {
      await _loadReminders();
    }
  }

  Future<void> _deleteReminder(Reminder reminder) async {
    final confirmed = await _showConfirmationDialog(
      'Delete Reminder',
      'Are you sure you want to delete "${reminder.title}"?',
    );

    if (confirmed) {
      try {
        await DatabaseHelper.instance.deleteReminder(reminder.id!);
        await NotificationService.cancelNotification(reminder.id!);
        await _loadReminders();
        _showSnackBar('Reminder deleted successfully');
      } catch (e) {
        _showSnackBar('Error deleting reminder: ${e.toString()}', isError: true);
      }
    }
  }

  Future<void> _toggleReminderComplete(Reminder reminder) async {
    try {
      if (!reminder.isCompleted) {
        await DatabaseHelper.instance.markAsCompleted(reminder.id!);
        await NotificationService.cancelNotification(reminder.id!);
        _showSnackBar('Reminder marked as completed! 🎉');
      } else {
        // Unmark as completed - update with isCompleted = false
        final updatedReminder = reminder.copyWith(
          isCompleted: false,
          completedAt: null,
        );
        await DatabaseHelper.instance.updateReminder(updatedReminder);
        if (updatedReminder.scheduledTime.isAfter(DateTime.now())) {
          await NotificationService.scheduleReminderNotification(updatedReminder);
        }
        _showSnackBar('Reminder unmarked as completed');
      }
      await _loadReminders();
    } catch (e) {
      _showSnackBar('Error updating reminder: ${e.toString()}', isError: true);
    }
  }

  Future<void> _toggleReminderActive(Reminder reminder) async {
    try {
      await DatabaseHelper.instance.toggleActive(reminder.id!, !reminder.isActive);

      if (!reminder.isActive) {
        // Was inactive, now active - schedule notification if future
        if (reminder.scheduledTime.isAfter(DateTime.now())) {
          await NotificationService.scheduleReminderNotification(reminder);
        }
      } else {
        // Was active, now inactive - cancel notification
        await NotificationService.cancelNotification(reminder.id!);
      }

      await _loadReminders();
      _showSnackBar(reminder.isActive ? 'Reminder deactivated' : 'Reminder activated');
    } catch (e) {
      _showSnackBar('Error toggling reminder: ${e.toString()}', isError: true);
    }
  }

  Future<bool> _showConfirmationDialog(String title, String content) async {
    return await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text(title, style: TextStyle(color: Colors.white)),
          content: Text(content, style: TextStyle(color: Colors.grey[300])),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    ) ?? false;
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 50,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filterOptions.length,
        itemBuilder: (context, index) {
          final filter = _filterOptions[index];
          final isSelected = _selectedFilter == filter;

          return Padding(
            padding: EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(filter),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedFilter = filter;
                  _applyFilter();
                });
              },
              backgroundColor: Colors.grey[800],
              selectedColor: Colors.teal.withOpacity(0.3),
              labelStyle: TextStyle(
                color: isSelected ? Colors.teal : Colors.white,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              side: BorderSide(
                color: isSelected ? Colors.teal : Colors.grey[600]!,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: EdgeInsets.all(16),
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'Search reminders...',
          hintStyle: TextStyle(color: Colors.grey[400]),
          prefixIcon: Icon(Icons.search, color: Colors.teal),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
            icon: Icon(Icons.clear, color: Colors.grey),
            onPressed: () {
              _searchController.clear();
              _applyFilter();
            },
          )
              : null,
          filled: true,
          fillColor: Colors.grey[800],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.teal, width: 2),
          ),
        ),
        onChanged: (value) {
          _applyFilter();
        },
      ),
    );
  }

  Widget _buildReminderCard(Reminder reminder) {
    final isOverdue = reminder.isOverdue;
    final isCompleted = reminder.isCompleted;
    final priorityColor = reminder.priority == 1 ? Colors.red :
    reminder.priority == 2 ? Colors.orange : Colors.green;

    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: isCompleted ? Colors.grey[800] : Colors.grey[900],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isOverdue && !isCompleted ? Colors.red.withOpacity(0.5) :
          priorityColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _navigateToAddEdit(reminder: reminder),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Priority indicator
                  Container(
                    width: 4,
                    height: 40,
                    decoration: BoxDecoration(
                      color: priorityColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(width: 12),

                  // Content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                reminder.title,
                                style: TextStyle(
                                  color: isCompleted ? Colors.grey[400] : Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                                ),
                              ),
                            ),
                            if (reminder.category != null)
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  reminder.category!,
                                  style: TextStyle(
                                    color: Colors.teal,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        if (reminder.description != null && reminder.description!.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              reminder.description!,
                              style: TextStyle(
                                color: isCompleted ? Colors.grey[500] : Colors.grey[300],
                                fontSize: 14,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                        SizedBox(height: 8),

                        Row(
                          children: [
                            Icon(
                              Icons.schedule,
                              color: isOverdue && !isCompleted ? Colors.red : Colors.teal,
                              size: 16,
                            ),
                            SizedBox(width: 4),
                            Text(
                              '${reminder.scheduledTime.day}/${reminder.scheduledTime.month}/${reminder.scheduledTime.year} '
                                  'at ${reminder.scheduledTime.hour.toString().padLeft(2, '0')}:'
                                  '${reminder.scheduledTime.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                color: isOverdue && !isCompleted ? Colors.red : Colors.grey[400],
                                fontSize: 12,
                              ),
                            ),
                            Spacer(),
                            Text(
                              reminder.priorityText,
                              style: TextStyle(
                                color: priorityColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Action buttons
                  Column(
                    children: [
                      // Complete/Uncomplete button
                      IconButton(
                        onPressed: () => _toggleReminderComplete(reminder),
                        icon: Icon(
                          isCompleted ? Icons.check_circle : Icons.check_circle_outline,
                          color: isCompleted ? Colors.green : Colors.grey[400],
                          size: 28,
                        ),
                      ),

                      // More options
                      PopupMenuButton<String>(
                        icon: Icon(Icons.more_vert, color: Colors.grey[400]),
                        color: Colors.grey[800],
                        onSelected: (value) {
                          switch (value) {
                            case 'edit':
                              _navigateToAddEdit(reminder: reminder);
                              break;
                            case 'toggle_active':
                              _toggleReminderActive(reminder);
                              break;
                            case 'delete':
                              _deleteReminder(reminder);
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text('Edit', style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'toggle_active',
                            child: Row(
                              children: [
                                Icon(
                                  reminder.isActive ? Icons.pause : Icons.play_arrow,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  reminder.isActive ? 'Deactivate' : 'Activate',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red, size: 20),
                                SizedBox(width: 8),
                                Text('Delete', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCards() {
    return FutureBuilder<Map<String, int>>(
      future: DatabaseHelper.instance.getRemindersCount(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return SizedBox.shrink();
        }

        final stats = snapshot.data!;

        return Container(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 16),
            children: [
              _buildStatCard('Total', stats['total']!, Icons.list_alt, Colors.blue),
              _buildStatCard('Active', stats['active']!, Icons.notifications_active, Colors.green),
              _buildStatCard('Completed', stats['completed']!, Icons.check_circle, Colors.teal),
              _buildStatCard('Overdue', stats['overdue']!, Icons.warning, Colors.red),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String label, int count, IconData icon, Color color) {
    return Container(
      width: 100,
      margin: EdgeInsets.only(right: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: Icon(icon, color: color, size: 24)),
          SizedBox(height: 8),
          Expanded(
            child: Text(
              count.toString(),
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    String message;
    IconData icon;

    switch (_selectedFilter) {
      case 'Today':
        message = 'No reminders for today';
        icon = Icons.today;
        break;
      case 'Upcoming':
        message = 'No upcoming reminders';
        icon = Icons.schedule;
        break;
      case 'Overdue':
        message = 'No overdue reminders';
        icon = Icons.warning;
        break;
      case 'Completed':
        message = 'No completed reminders';
        icon = Icons.check_circle;
        break;
      default:
        message = 'No reminders yet';
        icon = Icons.notifications_none;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: Colors.grey[600],
          ),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_selectedFilter == 'All')
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Tap the + button to create your first reminder',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      appBar: AppBar(
        title: Text(
          'My Reminders',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.teal,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadReminders,
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: Colors.white),
            color: Colors.grey[800],
            onSelected: (value) async {
              switch (value) {
                case 'test_notification':
                  await NotificationService.scheduleTestNotification();
                  _showSnackBar('Test notification scheduled for 10 seconds');
                  break;
                case 'clear_completed':
                  final confirmed = await _showConfirmationDialog(
                    'Clear Completed',
                    'Are you sure you want to delete all completed reminders?',
                  );
                  if (confirmed) {
                    await DatabaseHelper.instance.deleteCompletedReminders();
                    await _loadReminders();
                    _showSnackBar('Completed reminders cleared');
                  }
                  break;
                case 'permissions':
                  await NotificationService.openNotificationSettings();
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'test_notification',
                child: Row(
                  children: [
                    Icon(Icons.notifications, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text('Test Notification', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear_completed',
                child: Row(
                  children: [
                    Icon(Icons.clear_all, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text('Clear Completed', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'permissions',
                child: Row(
                  children: [
                    Icon(Icons.settings, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text('Notification Settings', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? Center(
        child: CircularProgressIndicator(
          color: Colors.teal,
        ),
      )
          : RefreshIndicator(
        color: Colors.teal,
        backgroundColor: Colors.grey[800],
        onRefresh: _loadReminders,
        child: Column(
          children: [
            SizedBox(height: 16),
            _buildStatsCards(),
            SizedBox(height: 16),
            _buildSearchBar(),
            _buildFilterChips(),
            SizedBox(height: 8),
            Expanded(
              child: _filteredReminders.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                itemCount: _filteredReminders.length,
                itemBuilder: (context, index) {
                  return _buildReminderCard(_filteredReminders[index]);
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _navigateToAddEdit(),
        backgroundColor: Colors.teal,
        child: Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}