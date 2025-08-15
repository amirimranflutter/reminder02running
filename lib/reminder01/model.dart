class Reminder {
  final int? id;
  final String title;
  final String? description;
  final DateTime scheduledTime;
  final bool isActive;
  final bool isCompleted;
  final String? category;
  final int priority; // 1 = High, 2 = Medium, 3 = Low
  final DateTime createdAt;
  final DateTime? completedAt;

  Reminder({
    this.id,
    required this.title,
    this.description,
    required this.scheduledTime,
    this.isActive = true,
    this.isCompleted = false,
    this.category,
    this.priority = 2, // Default to medium priority
    DateTime? createdAt,
    this.completedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  // Create from database map
  factory Reminder.fromMap(Map<String, dynamic> map) => Reminder(
    id: map['id'] as int?,
    title: map['title'] as String,
    description: map['description'] as String?,
    scheduledTime: DateTime.fromMillisecondsSinceEpoch(map['scheduledTime'] as int),
    isActive: (map['isActive'] as int) == 1,
    isCompleted: (map['isCompleted'] as int) == 1,
    category: map['category'] as String?,
    priority: map['priority'] as int? ?? 2,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
    completedAt: map['completedAt'] != null
        ? DateTime.fromMillisecondsSinceEpoch(map['completedAt'] as int)
        : null,
  );

  // Convert to database map
  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'description': description,
    'scheduledTime': scheduledTime.millisecondsSinceEpoch,
    'isActive': isActive ? 1 : 0,
    'isCompleted': isCompleted ? 1 : 0,
    'category': category,
    'priority': priority,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'completedAt': completedAt?.millisecondsSinceEpoch,
  };

  // Copy with modifications
  Reminder copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? scheduledTime,
    bool? isActive,
    bool? isCompleted,
    String? category,
    int? priority,
    DateTime? createdAt,
    DateTime? completedAt,
  }) => Reminder(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    scheduledTime: scheduledTime ?? this.scheduledTime,
    isActive: isActive ?? this.isActive,
    isCompleted: isCompleted ?? this.isCompleted,
    category: category ?? this.category,
    priority: priority ?? this.priority,
    createdAt: createdAt ?? this.createdAt,
    completedAt: completedAt ?? this.completedAt,
  );

  // Helper methods
  bool get isOverdue => !isCompleted && scheduledTime.isBefore(DateTime.now());
  bool get isUpcoming => !isCompleted && scheduledTime.isAfter(DateTime.now());
  bool get isDueToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final reminderDay = DateTime(scheduledTime.year, scheduledTime.month, scheduledTime.day);
    return reminderDay.isAtSameMomentAs(today);
  }

  String get priorityText {
    switch (priority) {
      case 1: return 'High';
      case 2: return 'Medium';
      case 3: return 'Low';
      default: return 'Medium';
    }
  }

  @override
  String toString() {
    return 'Reminder{id: $id, title: $title, scheduledTime: $scheduledTime, isActive: $isActive}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Reminder && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}