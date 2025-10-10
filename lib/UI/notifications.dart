import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'package:torch_light/torch_light.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:google_fonts/google_fonts.dart'; // Added for typography
import 'dart:async';
import 'dart:convert'; // Import for JSON encoding/decoding

// Define ScheduledNotification class here, so it's accessible to both files
class ScheduledNotification {
  final int id;
  final String title;
  final String body;
  final DateTime scheduledTime;

  ScheduledNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledTime,
  });
}

// TOP-LEVEL OR STATIC FUNCTIONS FOR BACKGROUND EXECUTION
// These functions must not depend on any Flutter UI context or StatefulWidget instance.
// They run in a separate isolate.

// Use a global/static AudioPlayer if you want to control it from background.
// Be careful with resource management.
// A better approach for continuous background audio might be a dedicated Android Foreground Service.
final AudioPlayer _backgroundAudioPlayer = AudioPlayer();
Timer? _backgroundFlashTimer;
Timer? _backgroundAlarmTimer;
Timer? _backgroundVibrationTimer;
bool _isBackgroundFlashing = false;
bool _isBackgroundAlarmPlaying = false;
bool _isBackgroundVibrating = false;

@pragma('vm:entry-point')
void _startBackgroundFlashlight() async {
  if (_backgroundFlashTimer != null && _backgroundFlashTimer!.isActive) {
    return; // Already flashing
  }
  _isBackgroundFlashing = true;
  try {
    if (await TorchLight.isTorchAvailable()) {
      _backgroundFlashTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) async {
        if (!_isBackgroundFlashing) {
          timer.cancel();
          await TorchLight.disableTorch();
          return;
        }
        try {
          if (timer.tick % 2 == 0) {
            await TorchLight.enableTorch();
          } else {
            await TorchLight.disableTorch();
          }
        } catch (e) {
          print('Background Flashlight error: $e');
          _isBackgroundFlashing = false;
          timer.cancel();
          await TorchLight.disableTorch();
        }
      });
    }
  } catch (e) {
    print('Background Flashlight initialization error: $e');
  }
}

@pragma('vm:entry-point')
void _startBackgroundAlarmSound() async {
  if (_backgroundAlarmTimer != null && _backgroundAlarmTimer!.isActive) {
    return; // Already playing
  }
  _isBackgroundAlarmPlaying = true;
  try {
    _backgroundAlarmTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      if (!_isBackgroundAlarmPlaying) {
        timer.cancel();
        await _backgroundAudioPlayer.stop();
        return;
      }
      try {
        await _backgroundAudioPlayer.setVolume(1.0);
        await _backgroundAudioPlayer.stop(); // Stop before playing again
        await _backgroundAudioPlayer.play(AssetSource('sounds/emg.mp3'));
      } catch (e) {
        print('Background Audio error: $e');
      }
    });
  } catch (e) {
    print('Background Alarm sound initialization error: $e');
  }
}

@pragma('vm:entry-point')
void _startBackgroundContinuousVibration() async {
  if (_backgroundVibrationTimer != null && _backgroundVibrationTimer!.isActive) {
    return; // Already vibrating
  }
  _isBackgroundVibrating = true;
  try {
    if (await Vibration.hasVibrator() ?? false) {
      _backgroundVibrationTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
        if (!_isBackgroundVibrating) {
          timer.cancel();
          await Vibration.cancel();
          return;
        }
        try {
          if (await Vibration.hasCustomVibrationsSupport() ?? false) {
            const vibrationPattern = [0, 500, 200, 500, 200, 500];
            await Vibration.vibrate(pattern: vibrationPattern);
          } else {
            await Vibration.vibrate(duration: 1000);
          }
        } catch (e) {
          print('Background Vibration error: $e');
        }
      });

      // Initial vibration to start immediately
      try {
        if (await Vibration.hasCustomVibrationsSupport() ?? false) {
          const vibrationPattern = [0, 500, 200, 500, 200, 500];
          await Vibration.vibrate(pattern: vibrationPattern);
        } else {
          await Vibration.vibrate(duration: 1000);
        }
      } catch (e) {
        print('Background Initial vibration error: $e');
      }
    }
  } catch (e) {
    print('Background Vibration initialization error: $e');
  }
}

@pragma('vm:entry-point')
Future<void> _stopBackgroundEmergencyAlert() async {
  _isBackgroundFlashing = false;
  _backgroundFlashTimer?.cancel();
  try {
    await TorchLight.disableTorch();
  } catch (e) {
    print('Error stopping background flashlight: $e');
  }

  _isBackgroundAlarmPlaying = false;
  _backgroundAlarmTimer?.cancel();
  try {
    await _backgroundAudioPlayer.stop();
  } catch (e) {
    print('Error stopping background audio: $e');
  }

  _isBackgroundVibrating = false;
  _backgroundVibrationTimer?.cancel();
  try {
    await Vibration.cancel();
  } catch (e) {
    print('Error stopping background vibration: $e');
  }
  print('Emergency alert stopped in background.');
}

@pragma('vm:entry-point')
void _onNotificationTappedBackground(NotificationResponse notificationResponse) async {
  print('Notification tapped (Background): ${notificationResponse.payload}');

  tz.initializeTimeZones();

  if (notificationResponse.payload == 'emergency_alert') {
    _startBackgroundFlashlight();
    _startBackgroundAlarmSound();
    _startBackgroundContinuousVibration();
  } else if (notificationResponse.payload != null) {
    try {
      final Map<String, dynamic> payloadData = jsonDecode(notificationResponse.payload!);
      if (payloadData['type'] == 'medication_alert') {
        String? notificationTitle = payloadData['title'];
        print('Background medication alert tapped for: $notificationTitle');
      }
    } catch (e) {
      print('Error parsing notification payload (Background): $e');
    }
  }
}

class NotificationScreen extends StatefulWidget {
  final List<ScheduledNotification> initialScheduledNotifications;

  const NotificationScreen({
    super.key,
    this.initialScheduledNotifications = const [],
  });

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> with WidgetsBindingObserver {
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  List<ScheduledNotification> scheduledNotifications = [];
  DateTime selectedDateTime = DateTime.now().add(const Duration(minutes: 1));
  bool _notificationsEnabled = false;
  bool _isAppInForeground = true;

  Timer? _flashTimer;
  Timer? _alarmTimer;
  Timer? _vibrationTimer;
  AudioPlayer? _audioPlayer;
  bool _isFlashing = false;
  bool _isAlarmPlaying = false;
  bool _isVibrating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduledNotifications.addAll(widget.initialScheduledNotifications);
    _initializeNotifications();
    tz.initializeTimeZones();
    _audioPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _stopEmergencyAlert();
    _audioPlayer?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _isAppInForeground = state == AppLifecycleState.resumed;
    });
    print('App lifecycle state changed to: $state, _isAppInForeground: $_isAppInForeground');

    if (state == AppLifecycleState.resumed) {
      if ((_backgroundFlashTimer?.isActive ?? false) ||
          (_backgroundAlarmTimer?.isActive ?? false) ||
          (_backgroundVibrationTimer?.isActive ?? false)) {
        if (mounted) {
          _showStopAlertDialog();
          _stopBackgroundEmergencyAlert();
        }
      }
    }
  }

  Future<void> _initializeNotifications() async {
    await _requestNotificationPermissions();

    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
    InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    final bool? initialized = await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
      onDidReceiveBackgroundNotificationResponse: _onNotificationTappedBackground,
    );

    print('Notification initialization result: $initialized');

    if (Theme.of(context).platform == TargetPlatform.iOS) {
      final bool? result = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      print('iOS permission result: $result');
    }

    await _checkNotificationPermissions();
  }

  Future<void> _requestNotificationPermissions() async {
    final PermissionStatus status = await Permission.notification.request();
    print('Notification permission status: $status');

    if (status.isDenied) {
      if (mounted) {
        _showSnackBar('Notification permission denied. Please enable in settings.');
      }
    }
  }

  Future<void> _checkNotificationPermissions() async {
    final PermissionStatus status = await Permission.notification.status;
    setState(() {
      _notificationsEnabled = status.isGranted;
    });
    print('Current notification permission: $status');
  }

  void _onNotificationTapped(NotificationResponse notificationResponse) async {
    print('Notification tapped (Foreground): ${notificationResponse.payload}');

    if (notificationResponse.payload == 'emergency_alert') {
      await _stopBackgroundEmergencyAlert();
      await _startEmergencyAlert();
      if (mounted && _isAppInForeground) {
        _showStopAlertDialog();
      }
    } else if (notificationResponse.payload != null) {
      try {
        final Map<String, dynamic> payloadData = jsonDecode(notificationResponse.payload!);
        if (payloadData['type'] == 'medication_alert') {
          String? notificationTitle = payloadData['title'];
          if (mounted && _isAppInForeground) {
            _showSnackBar('Medication reminder tapped: ${notificationTitle ?? 'N/A'}');
          }
        }
      } catch (e) {
        print('Error parsing notification payload (Foreground): $e');
        if (mounted && _isAppInForeground) {
          _showSnackBar('Error handling notification: Invalid payload format.');
        }
      }
    }
  }

  Future<void> _startEmergencyAlert() async {
    print('Starting foreground emergency alert!');
    await _startFlashlight();
    await _startAlarmSound();
    await _startContinuousVibration();
  }

  Future<void> _startFlashlight() async {
    try {
      if (await TorchLight.isTorchAvailable()) {
        _isFlashing = true;
        _flashTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) async {
          if (!_isFlashing) {
            timer.cancel();
            await TorchLight.disableTorch();
            return;
          }

          try {
            if (timer.tick % 2 == 0) {
              await TorchLight.enableTorch();
            } else {
              await TorchLight.disableTorch();
            }
          } catch (e) {
            print('Foreground Flashlight error: $e');
            _isFlashing = false;
            timer.cancel();
            await TorchLight.disableTorch();
          }
        });
      }
    } catch (e) {
      print('Foreground Flashlight initialization error: $e');
    }
  }

  Future<void> _startAlarmSound() async {
    try {
      _isAlarmPlaying = true;
      _alarmTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) async {
        if (!_isAlarmPlaying) {
          timer.cancel();
          await _audioPlayer?.stop();
          return;
        }

        try {
          await _audioPlayer?.setVolume(1.0);
          await _audioPlayer?.stop();
          await _audioPlayer?.play(AssetSource('sounds/emg.mp3'));
        } catch (e) {
          print('Foreground Audio error: $e');
        }
      });
    } catch (e) {
      print('Foreground Alarm sound error: $e');
    }
  }

  Future<void> _startContinuousVibration() async {
    try {
      if (await Vibration.hasVibrator() ?? false) {
        _isVibrating = true;
        _vibrationTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
          if (!_isVibrating) {
            timer.cancel();
            await Vibration.cancel();
            return;
          }

          try {
            if (await Vibration.hasCustomVibrationsSupport() ?? false) {
              const vibrationPattern = [0, 500, 200, 500, 200, 500];
              await Vibration.vibrate(pattern: vibrationPattern);
            } else {
              await Vibration.vibrate(duration: 1000);
            }
          } catch (e) {
            print('Foreground Vibration error: $e');
          }
        });

        try {
          if (await Vibration.hasCustomVibrationsSupport() ?? false) {
            const vibrationPattern = [0, 500, 200, 500, 200, 500];
            await Vibration.vibrate(pattern: vibrationPattern);
          } else {
            await Vibration.vibrate(duration: 1000);
          }
        } catch (e) {
          print('Foreground Initial vibration error: $e');
        }
      }
    } catch (e) {
      print('Foreground Vibration initialization error: $e');
    }
  }

  Future<void> _stopEmergencyAlert() async {
    print('Stopping foreground emergency alert');
    _isFlashing = false;
    _flashTimer?.cancel();
    try {
      await TorchLight.disableTorch();
    } catch (e) {
      print('Error stopping flashlight: $e');
    }

    _isAlarmPlaying = false;
    _alarmTimer?.cancel();
    try {
      await _audioPlayer?.stop();
    } catch (e) {
      print('Error stopping audio: $e');
    }

    _isVibrating = false;
    _vibrationTimer?.cancel();
    try {
      await Vibration.cancel();
    } catch (e) {
      print('Error stopping vibration: $e');
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _showStopAlertDialog() {
    if (!mounted || !_isAppInForeground) {
      print('Attempted to show AlertDialog when app is not in foreground or widget not mounted.');
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_rounded, color: Color(0xFFEF4444), size: 30),
              const SizedBox(width: 10),
              Text(
                'EMERGENCY ALERT',
                style: TextStyle(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1F2937),
                ),
              ),
            ],
          ),
          content: Text(
            'EMERGENCY ALERT ACTIVATED!\n\nFlashlight is flashing, alarm is sounding, and device is vibrating continuously.\n\nThis will continue until you take action.',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: GoogleFonts.inter().fontFamily,
              color: const Color(0xFF6B7280),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _stopEmergencyAlert();
                _stopBackgroundEmergencyAlert();
                Navigator.of(context).pop();
                if (mounted) {
                  _showSnackBar('Alert snoozed for 5 minutes');
                }
                Future.delayed(const Duration(minutes: 5), () {
                  if (mounted && _isAppInForeground) {
                    _startEmergencyAlert();
                    _showStopAlertDialog();
                  } else {
                    _startBackgroundFlashlight();
                    _startBackgroundAlarmSound();
                    _startBackgroundContinuousVibration();
                  }
                });
              },
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFF3F4F6),
                foregroundColor: const Color(0xFF6B7280),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: Text(
                'Snooze 5 Min',
                style: TextStyle(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                _stopEmergencyAlert();
                _stopBackgroundEmergencyAlert();
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: Text(
                'Stop Alert',
                style: TextStyle(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _scheduleNotification() async {
    if (_titleController.text.isEmpty) {
      if (mounted) {
        _showSnackBar('Please enter a notification title');
      }
      return;
    }

    if (!_notificationsEnabled) {
      if (mounted) {
        _showSnackBar('Notifications are not enabled. Please enable in settings.');
      }
      await _requestNotificationPermissions();
      return;
    }

    if (selectedDateTime.isBefore(DateTime.now())) {
      if (mounted) {
        _showSnackBar('Please select a future date and time');
      }
      return;
    }

    final int id = DateTime.now().millisecondsSinceEpoch.remainder(100000);

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
    AndroidNotificationDetails(
      'scheduled_notifications',
      'Scheduled Notifications',
      channelDescription: 'Channel for scheduled notifications',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
      playSound: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.reminder,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
    DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    try {
      final tz.TZDateTime scheduledDate = tz.TZDateTime.from(selectedDateTime, tz.local);
      print('Scheduling notification for: $scheduledDate');
      print('Current time: ${tz.TZDateTime.now(tz.local)}');

      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        _titleController.text,
        _bodyController.text.isEmpty ? 'Scheduled notification' : _bodyController.text,
        scheduledDate,
        platformChannelSpecifics,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'emergency_alert',
      );

      if (mounted) {
        setState(() {
          scheduledNotifications.add(ScheduledNotification(
            id: id,
            title: _titleController.text,
            body: _bodyController.text.isEmpty ? 'Scheduled notification' : _bodyController.text,
            scheduledTime: selectedDateTime,
          ));
        });

        _titleController.clear();
        _bodyController.clear();
        selectedDateTime = DateTime.now().add(const Duration(minutes: 1));

        _showSnackBar('Notification scheduled successfully!');

        await _showTestNotification();
      }
    } catch (e) {
      print('Error scheduling notification: $e');
      if (mounted) {
        _showSnackBar('Error scheduling notification: $e');
      }
    }
  }

  Future<void> _showTestNotification() async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
    AndroidNotificationDetails(
      'test_notifications',
      'Test Notifications',
      channelDescription: 'Channel for test notifications',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await flutterLocalNotificationsPlugin.show(
      999,
      'Test Notification',
      'This is a test to verify notifications are working',
      platformChannelSpecifics,
    );
  }

  Future<void> _cancelNotification(int id) async {
    await flutterLocalNotificationsPlugin.cancel(id);
    if (mounted) {
      setState(() {
        scheduledNotifications.removeWhere((notification) => notification.id == id);
      });
      _showSnackBar('Notification cancelled');
    }
  }

  Future<void> _selectDateTime() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (pickedDate != null) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(selectedDateTime),
      );

      if (pickedTime != null) {
        if (mounted) {
          setState(() {
            selectedDateTime = DateTime(
              pickedDate.year,
              pickedDate.month,
              pickedDate.day,
              pickedTime.hour,
              pickedTime.minute,
            );
          });
        }
      }
    }
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} at ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isTablet = screenWidth > 600;

    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        centerTitle: true,
        title: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          child: Text(
            'Notifications',
            style: TextStyle(
              fontSize: isTablet ? 22 : 20,
              fontWeight: FontWeight.w700,
              fontFamily: GoogleFonts.poppins().fontFamily,
              color: Colors.white,
            ),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: Icon(
                _notificationsEnabled ? Icons.notifications_rounded : Icons.notifications_off_rounded,
                color: _notificationsEnabled ? Colors.white : const Color(0xFFEF4444),
              ),
              onPressed: () {
                if (!_notificationsEnabled) {
                  _requestNotificationPermissions();
                } else {
                  _showSnackBar('Notifications are enabled');
                }
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isTablet ? screenWidth * 0.05 : 24.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Manage your notifications',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: GoogleFonts.inter().fontFamily,
                    shadows: [
                      Shadow(
                        blurRadius: 4,
                        color: Colors.black.withOpacity(0.3),
                        offset: const Offset(2, 2),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: screenHeight * 0.03),
                if (!_notificationsEnabled)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(isTablet ? 20 : 16),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_rounded, color: Color(0xFFF59E0B), size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Notifications are disabled. Enable them for scheduled notifications to work.',
                            style: TextStyle(
                              fontSize: isTablet ? 16 : 14,
                              color: const Color(0xFF1F2937),
                              fontFamily: GoogleFonts.inter().fontFamily,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _requestNotificationPermissions,
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Enable',
                            style: TextStyle(
                              fontFamily: GoogleFonts.inter().fontFamily,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!_notificationsEnabled) SizedBox(height: screenHeight * 0.02),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.all(isTablet ? 20 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Schedule New Notification',
                        style: TextStyle(
                          fontSize: isTablet ? 18 : 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1F2937),
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      TextField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'Notification Title',
                          labelStyle: TextStyle(
                            fontFamily: GoogleFonts.inter().fontFamily,
                            color: const Color(0xFF6B7280),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF3F4F6),
                          prefixIcon: const Icon(Icons.title, color: Color(0xFF6366F1)),
                        ),
                        style: TextStyle(
                          fontFamily: GoogleFonts.inter().fontFamily,
                          color: const Color(0xFF1F2937),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      TextField(
                        controller: _bodyController,
                        decoration: InputDecoration(
                          labelText: 'Notification Body (Optional)',
                          labelStyle: TextStyle(
                            fontFamily: GoogleFonts.inter().fontFamily,
                            color: const Color(0xFF6B7280),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF3F4F6),
                          prefixIcon: const Icon(Icons.message, color: Color(0xFF6366F1)),
                        ),
                        style: TextStyle(
                          fontFamily: GoogleFonts.inter().fontFamily,
                          color: const Color(0xFF1F2937),
                        ),
                        maxLines: 2,
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      Row(
                        children: [
                          const Icon(Icons.schedule_rounded, color: Color(0xFF6366F1)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Scheduled for: ${_formatDateTime(selectedDateTime)}',
                              style: TextStyle(
                                fontSize: isTablet ? 16 : 14,
                                color: const Color(0xFF1F2937),
                                fontFamily: GoogleFonts.inter().fontFamily,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _selectDateTime,
                            style: TextButton.styleFrom(
                              backgroundColor: const Color(0xFF6366F1),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Change',
                              style: TextStyle(
                                fontFamily: GoogleFonts.inter().fontFamily,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _scheduleNotification,
                          icon: const Icon(Icons.schedule_send_rounded, color: Colors.white),
                          label: Text(
                            'Schedule Notification',
                            style: TextStyle(
                              fontFamily: GoogleFonts.inter().fontFamily,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: isTablet ? 16 : 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: screenHeight * 0.03),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          if (mounted) {
                            await _stopBackgroundEmergencyAlert();
                          }
                          await _startEmergencyAlert();
                          if (mounted && _isAppInForeground) {
                            _showStopAlertDialog();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: isTablet ? 16 : 14,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.warning_rounded, color: Colors.white),
                              const SizedBox(width: 8),
                              Text(
                                'Test Alert',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontFamily: GoogleFonts.inter().fontFamily,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _showTestNotification,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: isTablet ? 16 : 14,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.bug_report_rounded, color: Colors.white),
                              const SizedBox(width: 1),
                              Text(
                                'Test Notification',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: GoogleFonts.inter().fontFamily,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: screenHeight * 0.03),
                Text(
                  'Scheduled Notifications',
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: GoogleFonts.inter().fontFamily,
                    shadows: [
                      Shadow(
                        blurRadius: 4,
                        color: Colors.black.withOpacity(0.3),
                        offset: const Offset(2, 2),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: screenHeight * 0.02),
                scheduledNotifications.isEmpty
                    ? Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.all(isTablet ? 30 : 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 60,
                        color: const Color(0xFF6366F1).withOpacity(0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No scheduled notifications',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1F2937),
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ],
                  ),
                )
                    : Column(
                  children: scheduledNotifications.asMap().entries.map((entry) {
                    final index = entry.key;
                    final notification = entry.value;
                    final isOverdue = notification.scheduledTime.isBefore(DateTime.now());

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(isTablet ? 20 : 16),
                        child: Row(
                          children: [
                            Container(
                              height: isTablet ? 50 : 45,
                              width: isTablet ? 50 : 45,
                              decoration: BoxDecoration(
                                color: isOverdue
                                    ? const Color(0xFFF59E0B).withOpacity(0.1)
                                    : const Color(0xFF6366F1).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                isOverdue ? Icons.schedule_outlined : Icons.schedule_rounded,
                                size: isTablet ? 26 : 24,
                                color: isOverdue ? const Color(0xFFF59E0B) : const Color(0xFF6366F1),
                              ),
                            ),
                            SizedBox(width: isTablet ? 16 : 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    notification.title,
                                    style: TextStyle(
                                      fontSize: isTablet ? 18 : 16,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1F2937),
                                      fontFamily: GoogleFonts.inter().fontFamily,
                                    ),
                                  ),
                                  if (notification.body.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      notification.body,
                                      style: TextStyle(
                                        fontSize: isTablet ? 14 : 13,
                                        color: const Color(0xFF6B7280),
                                        fontFamily: GoogleFonts.inter().fontFamily,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatDateTime(notification.scheduledTime),
                                    style: TextStyle(
                                      fontSize: isTablet ? 14 : 13,
                                      fontWeight: FontWeight.w500,
                                      color: isOverdue ? const Color(0xFFF59E0B) : const Color(0xFF6366F1),
                                      fontFamily: GoogleFonts.inter().fontFamily,
                                    ),
                                  ),
                                  if (isOverdue)
                                    Text(
                                      'Overdue',
                                      style: TextStyle(
                                        fontSize: isTablet ? 14 : 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFF59E0B),
                                        fontFamily: GoogleFonts.inter().fontFamily,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              height: isTablet ? 36 : 32,
                              width: isTablet ? 36 : 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFF6366F1).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.delete_rounded,
                                  size: 20,
                                  color: Color(0xFFEF4444),
                                ),
                                onPressed: () => _cancelNotification(notification.id),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: screenHeight * 0.1), // Space for FABs
              ],
            ),
          ),
        ),
      ),
    );
  }
}