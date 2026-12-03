enum NotificationCategory {
  all,
  leave,
  leaveCancellation,
  attendance,
  regularisation,
  task,
  chat,
  conflict,
  payroll,
  birthday,
  system,
}

class NotificationItem {
  final String id;
  final String title;
  final String message;
  final NotificationCategory category;
  final DateTime timestamp;
  final bool isRead;
  final String routeTarget;
  final String? staffName;
  final String? staffId;
  final String? source;
  final Map<String, dynamic>? metadata;

  const NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    required this.routeTarget,
    this.staffName,
    this.staffId,
    this.source,
    this.metadata,
  });

  NotificationItem copyWith({
    String? id,
    String? title,
    String? message,
    NotificationCategory? category,
    DateTime? timestamp,
    bool? isRead,
    String? routeTarget,
    String? staffName,
    String? staffId,
    String? source,
    Map<String, dynamic>? metadata,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      category: category ?? this.category,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      routeTarget: routeTarget ?? this.routeTarget,
      staffName: staffName ?? this.staffName,
      staffId: staffId ?? this.staffId,
      source: source ?? this.source,
      metadata: metadata ?? this.metadata,
    );
  }
}
