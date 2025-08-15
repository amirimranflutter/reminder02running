import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'model.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;

  // Initialize notification service
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Initialize timezone
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Karachi')); // Set your timezone

      // Android initialization settings
      const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS initialization settings
      const DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      // Combined initialization settings
      const InitializationSettings initializationSettings =
      InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsIOS,
      );

      // Initialize the plugin
      await _flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Create notification channels
      await _createNotificationChannels();

      // Request permissions
      await _requestPermissions();

      _isInitialized = true;
      print('✅ Notification service initialized successfully');
    } catch (e) {
      print('❌ Error initializing notification service: $e');
      throw Exception('Failed to initialize notification service: $e');
    }
  }

  // Handle notification taps
  static void _onNotificationTapped(NotificationResponse response) {
    print('📱 Notification tapped: ${response.payload}');
    // Handle notification tap - you can navigate to specific screens here
  }

  // Create notification channels for Android
  static Future<void> _createNotificationChannels() async {
    if (!Platform.isAndroid) return;

    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
    _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation == null) return;

    // High priority channel for reminders
    const AndroidNotificationChannel reminderChannel = AndroidNotificationChannel(
      'reminder_channel_high',
      'Reminder Notifications',
      description: 'High priority notifications for reminders',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
      sound: RawResourceAndroidNotificationSound('reminder_sound'),
    );

    // Medium priority channel
    const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
      'reminder_channel_medium',
      'General Notifications',
      description: 'Medium priority notifications',
      importance: Importance.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('reminder_sound'),
    );

    await androidImplementation.createNotificationChannel(reminderChannel);
    await androidImplementation.createNotificationChannel(generalChannel);

    print('✅ Notification channels created');
  }

  // Request necessary permissions
  static Future<void> _requestPermissions() async {
    try {
      // Request notification permissions
      if (await Permission.notification.isDenied) {
        final status = await Permission.notification.request();
        if (status.isDenied) {
          print('⚠️ Notification permission denied');
        }
      }

      // Request exact alarm permission for Android 12+
      await _requestExactAlarmPermission();

    } catch (e) {
      print('❌ Error requesting permissions: $e');
    }
  }

  // Request exact alarm permission (Android 12+)
  static Future<void> _requestExactAlarmPermission() async {
    if (!Platform.isAndroid) return;

    try {
      if (await Permission.scheduleExactAlarm.isDenied) {
        // First try to request permission programmatically
        final status = await Permission.scheduleExactAlarm.request();

        if (status.isDenied) {
          // If denied, open system settings
          const intent = AndroidIntent(
            action: 'android.settings.REQUEST_SCHEDULE_EXACT_ALARM',
            flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
          );
          await intent.launch();
        }
      }
    } catch (e) {
      print('❌ Error requesting exact alarm permission: $e');
    }
  }

  // Schedule a notification for a reminder
  static Future<bool> scheduleReminderNotification(Reminder reminder) async {
    if (!_isInitialized) {
      await initialize();
    }

    try {
      // Validate reminder time
      if (reminder.scheduledTime.isBefore(DateTime.now())) {
        print('⚠️ Cannot schedule notification for past time');
        return false;
      }

      if (!reminder.isActive) {
        print('⚠️ Cannot schedule notification for inactive reminder');
        return false;
      }

      // Determine notification channel and priority based on reminder priority
      String channelId;
      NotificationDetails notificationDetails;

      if (reminder.priority == 1) { // High priority
        channelId = 'reminder_channel_high';
        notificationDetails = const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminder_channel_high',
            'Reminder Notifications',
            channelDescription: 'High priority notifications for reminders',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            color: Colors.red,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        );
      } else {
        channelId = 'reminder_channel_medium';
        notificationDetails = const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminder_channel_medium',
            'General Notifications',
            channelDescription: 'Medium priority notifications',
            importance: Importance.high,
            priority: Priority.defaultPriority,
            playSound: true,
            color: Colors.blue,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        );
      }

      // Convert to timezone-aware datetime
      final scheduledDate = tz.TZDateTime.from(reminder.scheduledTime, tz.local);

      // Schedule the notification
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        reminder.id ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
        reminder.title,
        reminder.description ?? 'Reminder Alert',
        scheduledDate,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        // uiLocalNotificationDateInterpretation:
        // UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'reminder_${reminder.id}',
      );

      print('✅ Notification scheduled for: ${reminder.title} at ${reminder.scheduledTime}');
      return true;
    } catch (e) {
      print('❌ Error scheduling notification: $e');
      return false;
    }
  }

  // Cancel a specific notification
  static Future<void> cancelNotification(int notificationId) async {
    try {
      await _flutterLocalNotificationsPlugin.cancel(notificationId);
      print('✅ Notification cancelled: $notificationId');
    } catch (e) {
      print('❌ Error cancelling notification: $e');
    }
  }

  // Cancel all notifications
  static Future<void> cancelAllNotifications() async {
    try {
      await _flutterLocalNotificationsPlugin.cancelAll();
      print('✅ All notifications cancelled');
    } catch (e) {
      print('❌ Error cancelling all notifications: $e');
    }
  }

  // Get pending notifications
  static Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    try {
      final pending = await _flutterLocalNotificationsPlugin.pendingNotificationRequests();
      print('📋 Pending notifications: ${pending.length}');
      return pending;
    } catch (e) {
      print('❌ Error getting pending notifications: $e');
      return [];
    }
  }

  // Show immediate notification (for testing)
  static Future<void> showImmediateNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    try {
      const NotificationDetails notificationDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          'reminder_channel_high',
          'Reminder Notifications',
          channelDescription: 'High priority notifications for reminders',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          sound: RawResourceAndroidNotificationSound('reminder_sound'),

        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _flutterLocalNotificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        notificationDetails,
        payload: payload,
      );

      print('✅ Immediate notification shown: $title');
    } catch (e) {
      print('❌ Error showing immediate notification: $e');
    }
  }

  // Reschedule all active reminders (useful after app restart)
  static Future<void> rescheduleAllActiveReminders(List<Reminder> reminders) async {
    try {
      // Cancel all existing notifications first
      await cancelAllNotifications();

      int scheduledCount = 0;
      for (final reminder in reminders) {
        if (reminder.isActive &&
            !reminder.isCompleted &&
            reminder.scheduledTime.isAfter(DateTime.now())) {
          final success = await scheduleReminderNotification(reminder);
          if (success) scheduledCount++;
        }
      }

      print('✅ Rescheduled $scheduledCount notifications');
    } catch (e) {
      print('❌ Error rescheduling notifications: $e');
    }
  }

  // Check if notifications are enabled
  static Future<bool> areNotificationsEnabled() async {
    try {
      final status = await Permission.notification.status;
      return status.isGranted;
    } catch (e) {
      print('❌ Error checking notification permission: $e');
      return false;
    }
  }

  // Open notification settings
  static Future<void> openNotificationSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      print('❌ Error opening notification settings: $e');
    }
  }

  // Test notification with sound
  static Future<void> testNotificationWithSound() async {
    await showImmediateNotification(
      title: '🔔 Test Notification',
      body: 'This is a test notification with sound!',
      payload: 'test_notification',
    );
  }

  // Schedule a notification for testing (10 seconds from now)
  static Future<void> scheduleTestNotification() async {
    final testReminder = Reminder(
      id: 999999,
      title: '🧪 Test Reminder',
      description: 'This is a test reminder scheduled for 10 seconds',
      scheduledTime: DateTime.now().add(const Duration(seconds: 10)),
      priority: 1,
    );

    await scheduleReminderNotification(testReminder);
  }
}