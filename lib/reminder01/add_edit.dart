import 'package:flutter/material.dart';
import 'package:reminder_02/reminder01/service.dart';
import 'model.dart';
import 'database_helper.dart';

class AddEditReminderScreen extends StatefulWidget {
  final Reminder? reminder;
  final bool isEditing;

  const AddEditReminderScreen({
    Key? key,
    this.reminder,
    this.isEditing = false,
  }) : super(key: key);

  @override
  State<AddEditReminderScreen> createState() => _AddEditReminderScreenState();
}

class _AddEditReminderScreenState extends State<AddEditReminderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  DateTime _selectedDateTime = DateTime.now().add(Duration(minutes: 10));
  int _selectedPriority = 2; // Medium priority
  String? _selectedCategory;
  bool _isLoading = false;

  final List<String> _categories = [
    'Work',
    'Personal',
    'Health',
    'Shopping',
    'Meeting',
    'Call',
    'Other',
  ];

  final List<Map<String, dynamic>> _priorities = [
    {
      'value': 1,
      'label': 'High',
      'color': Colors.red,
      'icon': Icons.priority_high
    },
    {
      'value': 2,
      'label': 'Medium',
      'color': Colors.orange,
      'icon': Icons.remove
    },
    {
      'value': 3,
      'label': 'Low',
      'color': Colors.green,
      'icon': Icons.low_priority
    },
  ];

  @override
  void initState() {
    super.initState();
    _initializeFields();
  }

  void _initializeFields() {
    if (widget.reminder != null) {
      _titleController.text = widget.reminder!.title;
      _descriptionController.text = widget.reminder!.description ?? '';
      _selectedDateTime = widget.reminder!.scheduledTime;
      _selectedPriority = widget.reminder!.priority;
      _selectedCategory = widget.reminder!.category;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectDateTime() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime.isAfter(DateTime.now())
          ? _selectedDateTime
          : DateTime.now().add(Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.teal,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: Colors.teal,
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: Colors.black,
              ),
            ),
            child: child!,
          );
        },
      );

      if (pickedTime != null) {
        final newDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );

        if (newDateTime.isAfter(DateTime.now())) {
          setState(() {
            _selectedDateTime = newDateTime;
          });
        } else {
          _showSnackBar('Please select a future date and time', isError: true);
        }
      }
    }
  }

  Future<void> _saveReminder() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedDateTime.isBefore(DateTime.now())) {
      _showSnackBar('Please select a future date and time', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final reminder = Reminder(
        id: widget.reminder?.id,
        title: _titleController.text.trim(),
        description: _descriptionController.text
            .trim()
            .isEmpty
            ? null
            : _descriptionController.text.trim(),
        scheduledTime: _selectedDateTime,
        priority: _selectedPriority,
        category: _selectedCategory,
        isActive: true,
        createdAt: widget.reminder?.createdAt ?? DateTime.now(),
      );

      if (widget.isEditing && widget.reminder != null) {
        // Update existing reminder
        await DatabaseHelper.instance.updateReminder(reminder);

        // Cancel old notification and schedule new one
        if (reminder.id != null) {
          await NotificationService.cancelNotification(reminder.id!);
        }
        await NotificationService.scheduleReminderNotification(reminder);

        _showSnackBar('Reminder updated successfully! 🎉');
      } else {
        // Create new reminder
        final id = await DatabaseHelper.instance.insertReminder(reminder);
        final newReminder = reminder.copyWith(id: id);

        // Schedule notification
        await NotificationService.scheduleReminderNotification(newReminder);

        _showSnackBar('Reminder created successfully! 🎉');
      }

      Navigator.of(context).pop(true); // Return true to indicate success
    } catch (e) {
      _showSnackBar('Error saving reminder: ${e.toString()}', isError: true);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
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

  Widget _buildPrioritySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Priority',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 8),
        Row(
          children: _priorities.map((priority) {
            final isSelected = _selectedPriority == priority['value'];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedPriority = priority['value'];
                    });
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? priority['color'] : Colors.grey[800],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? priority['color'] : Colors
                            .grey[700]!,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          priority['icon'],
                          color: isSelected ? Colors.white : Colors.grey[400],
                          size: 24,
                        ),
                        SizedBox(height: 4),
                        Text(
                          priority['label'],
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey[400],
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildCategorySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Category (Optional)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.grey[800],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.teal, width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              hint: Text(
                'Select Category',
                style: TextStyle(color: Colors.grey[400]),
              ),
              dropdownColor: Colors.grey[800],
              style: TextStyle(color: Colors.white, fontSize: 16),
              onChanged: (String? newValue) {
                setState(() {
                  _selectedCategory = newValue;
                });
              },
              items: [
                DropdownMenuItem<String>(
                  value: null,
                  child: Text(
                      'None', style: TextStyle(color: Colors.grey[400])),
                ),
                ..._categories.map<DropdownMenuItem<String>>((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit Reminder' : 'Add New Reminder',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.teal,
        iconTheme: IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Field
                Text(
                  'Title',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 8),
                TextFormField(
                  controller: _titleController,
                  style: TextStyle(color: Colors.white, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Enter reminder title',
                    hintStyle: TextStyle(color: Colors.grey[400]),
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
                    prefixIcon: Icon(Icons.title, color: Colors.teal),
                  ),
                  validator: (value) {
                    if (value == null || value
                        .trim()
                        .isEmpty) {
                      return 'Please enter a title';
                    }
                    if (value
                        .trim()
                        .length < 3) {
                      return 'Title must be at least 3 characters';
                    }
                    return null;
                  },
                ),

                SizedBox(height: 20),

                // Description Field
                Text(
                  'Description (Optional)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  style: TextStyle(color: Colors.white, fontSize: 16),
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Enter description (optional)',
                    hintStyle: TextStyle(color: Colors.grey[400]),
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
                    prefixIcon: Icon(Icons.description, color: Colors.teal),
                  ),
                ),

                SizedBox(height: 20),

                // Date Time Selector
                Text(
                  'Scheduled Time',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 8),
                GestureDetector(
                  onTap: _selectDateTime,
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[800],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.teal, width: 1),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.schedule, color: Colors.teal),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Date: ${_selectedDateTime
                                    .day}/${_selectedDateTime
                                    .month}/${_selectedDateTime.year}',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 16),
                              ),
                              Text(
                                'Time: ${_selectedDateTime.hour.toString()
                                    .padLeft(2, '0')}:${_selectedDateTime.minute
                                    .toString().padLeft(2, '0')}',
                                style: TextStyle(
                                    color: Colors.grey[300], fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, color: Colors.teal,
                            size: 16),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 20),

                // Priority Selector
                _buildPrioritySelector(),

                SizedBox(height: 20),

                // Category Selector
                _buildCategorySelector(),

                SizedBox(height: 40),

                // Save Button
                Container(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveReminder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 8,
                    ),
                    child: _isLoading
                        ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text('Saving...', style: TextStyle(fontSize: 16)),
                      ],
                    )
                        : Text(
                      widget.isEditing ? 'Update Reminder' : 'Create Reminder',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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