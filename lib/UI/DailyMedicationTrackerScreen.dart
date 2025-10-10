import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ============================================================================
// CARETAKER DAILY TRACKER SCREEN
// Automatically marks checkboxes when pills are scanned with correct dosage
// ============================================================================

class CaretakerDailyTrackerScreen extends StatefulWidget {
  const CaretakerDailyTrackerScreen({super.key});

  @override
  State<CaretakerDailyTrackerScreen> createState() =>
      _CaretakerDailyTrackerScreenState();
}

class _CaretakerDailyTrackerScreenState
    extends State<CaretakerDailyTrackerScreen> {
  DateTime _selectedDate = DateTime.now();
  final PageController _pageController = PageController(initialPage: 500);
  int _currentPage = 500;

  // ----------------------------------------------------------------------------
  // INITIALIZATION & DISPOSAL
  // ----------------------------------------------------------------------------
  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------------------
  // UTILITY FUNCTIONS
  // ----------------------------------------------------------------------------
  String _getDateKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  DateTime _getDateFromPage(int page) {
    final offset = page - 500;
    return DateTime.now().add(Duration(days: offset));
  }

  Color _getCompletionColor(int completed, int total) {
    if (completed == 0) return Colors.red.shade400;
    if (completed < total) return Colors.orange.shade400;
    return Colors.green.shade400;
  }

  // ----------------------------------------------------------------------------
  // AUTO-CREATE LOG IF LAST_TAKEN IS TRUE
  // ----------------------------------------------------------------------------
  Future<void> _autoCreateLogIfNeeded(
    String patientId,
    String medicationId,
    String medicationName,
    String dateKey,
    List<String> schedule,
    dynamic lastTakenTime,
  ) async {
    try {
      // Parse the last_taken_time
      DateTime takenDateTime;
      if (lastTakenTime is Timestamp) {
        takenDateTime = lastTakenTime.toDate();
      } else if (lastTakenTime is String) {
        // Try to parse string format
        try {
          takenDateTime = DateFormat('MMMM d, yyyy at h:mm:ss a').parse(lastTakenTime);
        } catch (e) {
          print('Error parsing date string: $e');
          return;
        }
      } else {
        return;
      }

      // Check if the taken time is for today's date
      final takenDateKey = _getDateKey(takenDateTime);
      if (takenDateKey != dateKey) {
        return; // Not for today, skip
      }

      // Find the closest scheduled time
      final takenTime = TimeOfDay.fromDateTime(takenDateTime);
      final closestScheduledTime = _findClosestScheduledTime(schedule, takenTime);

      if (closestScheduledTime.isEmpty) {
        return;
      }

      // Check if log entry already exists
      final existingLogs = await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('daily_medication_logs')
          .where('medication_id', isEqualTo: medicationId)
          .where('date', isEqualTo: dateKey)
          .where('scheduled_time', isEqualTo: closestScheduledTime)
          .get();

      if (existingLogs.docs.isNotEmpty) {
        return; // Log already exists
      }

      // Create new log entry
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('daily_medication_logs')
          .add({
        'medication_id': medicationId,
        'medication_name': medicationName,
        'scheduled_time': closestScheduledTime,
        'taken_time': DateFormat('h:mm a').format(takenDateTime),
        'date': dateKey,
        'status': 'taken',
        'timestamp': FieldValue.serverTimestamp(),
        'auto_created': true, // Mark as auto-created
      });

      print('✅ Auto-created log for $medicationName at $closestScheduledTime');
    } catch (e) {
      print('❌ Error auto-creating log: $e');
    }
  }

  // ----------------------------------------------------------------------------
  // FIND CLOSEST SCHEDULED TIME
  // ----------------------------------------------------------------------------
  String _findClosestScheduledTime(List<String> scheduleTimes, TimeOfDay currentTime) {
    if (scheduleTimes.isEmpty) return '';

    int currentMinutes = currentTime.hour * 60 + currentTime.minute;
    String closestTime = scheduleTimes[0];
    int minDifference = 24 * 60; // Maximum possible difference in a day

    for (String timeStr in scheduleTimes) {
      try {
        // Parse time string - handle both "9:00 AM" and "09:00 AM" formats
        timeStr = timeStr.trim();

        // Split by colon
        int colonIndex = timeStr.indexOf(':');
        if (colonIndex == -1) continue;

        String hourStr = timeStr.substring(0, colonIndex).trim();
        String rest = timeStr.substring(colonIndex + 1).trim();

        int hour = int.parse(hourStr);
        int minute = 0;

        // Extract minute and AM/PM
        bool isPM = rest.toUpperCase().contains('PM');
        bool isAM = rest.toUpperCase().contains('AM');

        if (isPM || isAM) {
          // Extract just the minute part (first 2 characters)
          String minuteStr = rest.replaceAll(RegExp(r'[^0-9]'), '').trim();
          if (minuteStr.length >= 2) {
            minute = int.parse(minuteStr.substring(0, 2));
          }

          // Convert to 24-hour format
          if (isPM && hour != 12) {
            hour += 12;
          } else if (isAM && hour == 12) {
            hour = 0;
          }
        } else {
          // No AM/PM, just extract minute
          minute = int.parse(rest.split(' ')[0]);
        }

        int scheduledMinutes = hour * 60 + minute;
        int difference = (scheduledMinutes - currentMinutes).abs();

        if (difference < minDifference) {
          minDifference = difference;
          closestTime = timeStr;
        }
      } catch (e) {
        print('❌ Error parsing time "$timeStr": $e');
      }
    }

    return closestTime;
  }

  // ----------------------------------------------------------------------------
  // BUILD MAIN UI
  // ----------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please login')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(isTablet),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),

            // Date Navigation
            _buildDateNavigator(screenWidth, isTablet),

            const SizedBox(height: 20),

            // Patient List with PageView
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (page) {
                  setState(() {
                    _currentPage = page;
                    _selectedDate = _getDateFromPage(page);
                  });
                },
                itemBuilder: (context, pageIndex) {
                  final date = _getDateFromPage(pageIndex);
                  return _buildPatientsList(
                    user.uid,
                    date,
                    isTablet,
                    screenWidth,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // APP BAR
  // ----------------------------------------------------------------------------
  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return AppBar(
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
      title: Text(
        'Daily Medication Tracker',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: isTablet ? 20 : 18,
          fontFamily: GoogleFonts.inter().fontFamily,
        ),
      ),
      centerTitle: true,
    );
  }

  // ----------------------------------------------------------------------------
  // DATE NAVIGATOR
  // ----------------------------------------------------------------------------
  Widget _buildDateNavigator(double screenWidth, bool isTablet) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? screenWidth * 0.1 : 24,
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: () {
              _pageController.previousPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          ),
          Expanded(
            child: Text(
              DateFormat('EEEE, MMM d, yyyy').format(_selectedDate),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: () {
              _pageController.nextPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // PATIENTS LIST
  // ----------------------------------------------------------------------------
  Widget _buildPatientsList(
    String caretakerUid,
    DateTime date,
    bool isTablet,
    double screenWidth,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .where('caretaker_uid', isEqualTo: caretakerUid)
          .snapshots(),
      builder: (context, patientsSnapshot) {
        // Loading State
        if (patientsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF6366F1)),
          );
        }

        // Error State
        if (patientsSnapshot.hasError) {
          return Center(
            child: Text(
              'Error loading patients',
              style: TextStyle(
                color: Colors.white,
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          );
        }

        final patients = patientsSnapshot.data?.docs ?? [];

        // Empty State
        if (patients.isEmpty) {
          return _buildEmptyPatientsState(screenWidth, isTablet);
        }

        // Patients List
        return ListView.builder(
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? screenWidth * 0.1 : 24,
            vertical: 8,
          ),
          itemCount: patients.length,
          itemBuilder: (context, index) {
            final patientDoc = patients[index];
            final patientData = patientDoc.data() as Map<String, dynamic>;
            final patientId = patientDoc.id;
            final patientName = patientData['name'] ?? 'Unknown Patient';

            return _buildPatientCard(
              patientId,
              patientName,
              date,
              isTablet,
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------------------------------
  // EMPTY STATE
  // ----------------------------------------------------------------------------
  Widget _buildEmptyPatientsState(double screenWidth, bool isTablet) {
    return Center(
      child: Container(
        margin: EdgeInsets.symmetric(
          horizontal: isTablet ? screenWidth * 0.1 : 24,
        ),
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_outline,
              size: 64,
              color: Color(0xFF6B7280),
            ),
            const SizedBox(height: 16),
            Text(
              'No patients found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // PATIENT CARD
  // ----------------------------------------------------------------------------
  Widget _buildPatientCard(
    String patientId,
    String patientName,
    DateTime date,
    bool isTablet,
  ) {
    final dateKey = _getDateKey(date);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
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
      child: Column(
        children: [
          // Patient Header
          _buildPatientHeader(patientId, patientName, dateKey),

          // Medications List
          _buildMedicationsList(patientId, dateKey, isTablet),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // PATIENT HEADER
  // ----------------------------------------------------------------------------
  Widget _buildPatientHeader(
    String patientId,
    String patientName,
    String dateKey,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.person,
              size: 26,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              patientName,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          ),
          _buildPatientDailySummary(patientId, dateKey),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // PATIENT DAILY SUMMARY (Completed/Total)
  // ----------------------------------------------------------------------------
  Widget _buildPatientDailySummary(String patientId, String dateKey) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medications')
          .snapshots(),
      builder: (context, medicationSnapshot) {
        if (!medicationSnapshot.hasData) {
          return const SizedBox.shrink();
        }

        final medications = medicationSnapshot.data!.docs;

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('patients')
              .doc(patientId)
              .collection('daily_medication_logs')
              .where('date', isEqualTo: dateKey)
              .snapshots(),
          builder: (context, logsSnapshot) {
            int totalDoses = 0;
            int completedDoses = 0;

            // Calculate total doses
            for (var med in medications) {
              final medData = med.data() as Map<String, dynamic>;
              final schedule = List<String>.from(medData['schedule'] ?? []);
              totalDoses += schedule.length;
            }

            // Calculate completed doses from logs
            if (logsSnapshot.hasData) {
              completedDoses = logsSnapshot.data!.docs.length;
            }

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    completedDoses == totalDoses
                        ? Icons.check_circle
                        : Icons.schedule,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$completedDoses/$totalDoses',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFamily: GoogleFonts.inter().fontFamily,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------------------------------
  // MEDICATIONS LIST
  // ----------------------------------------------------------------------------
  Widget _buildMedicationsList(
    String patientId,
    String dateKey,
    bool isTablet,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medications')
          .snapshots(),
      builder: (context, medicationSnapshot) {
        // Loading
        if (medicationSnapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF6366F1)),
            ),
          );
        }

        final medications = medicationSnapshot.data?.docs ?? [];

        // Empty
        if (medications.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'No medications',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF6B7280),
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          );
        }

        // Medications
        return Column(
          children: medications.map((medDoc) {
            final medData = medDoc.data() as Map<String, dynamic>;
            return _buildMedicationItem(
              patientId,
              medDoc.id,
              medData,
              dateKey,
              isTablet,
            );
          }).toList(),
        );
      },
    );
  }

  // ----------------------------------------------------------------------------
  // MEDICATION ITEM
  // ----------------------------------------------------------------------------
  Widget _buildMedicationItem(
    String patientId,
    String medicationId,
    Map<String, dynamic> medData,
    String dateKey,
    bool isTablet,
  ) {
    final schedule = List<String>.from(medData['schedule'] ?? []);
    final medName = medData['name'] ?? 'Unknown';
    final dosage = medData['dosage'] ?? 'N/A';
    
    // Check if medication was taken (last_taken = true)
    final lastTaken = medData['last_taken'] ?? false;
    final lastTakenTime = medData['last_taken_time'];

    // Auto-create log entry if last_taken is true
    if (lastTaken && lastTakenTime != null) {
      _autoCreateLogIfNeeded(
        patientId,
        medicationId,
        medName,
        dateKey,
        schedule,
        lastTakenTime,
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('daily_medication_logs')
          .where('medication_id', isEqualTo: medicationId)
          .where('date', isEqualTo: dateKey)
          .snapshots(),
      builder: (context, logsSnapshot) {
        // Get taken times from logs
        Set<String> takenTimes = {};
        if (logsSnapshot.hasData) {
          for (var doc in logsSnapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final scheduledTime = data['scheduled_time'] as String?;
            if (scheduledTime != null) {
              takenTimes.add(scheduledTime);
            }
          }
        }

        final completedCount = takenTimes.length;
        final totalCount = schedule.length;

        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE5E7EB),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Medication Header
              _buildMedicationHeader(
                medName,
                dosage,
                completedCount,
                totalCount,
              ),

              const SizedBox(height: 12),

              // Schedule Times with Checkboxes
              ..._buildScheduleItems(
                patientId,
                medicationId,
                dateKey,
                schedule,
                takenTimes,
              ),

              // Food Relation
              const SizedBox(height: 8),
              _buildFoodRelation(medData),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------------------------
  // MEDICATION HEADER
  // ----------------------------------------------------------------------------
  Widget _buildMedicationHeader(
    String medName,
    String dosage,
    int completedCount,
    int totalCount,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.medication_rounded,
            color: Color(0xFF6366F1),
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                medName,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F2937),
                  fontFamily: GoogleFonts.inter().fontFamily,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dosage,
                style: TextStyle(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                  fontFamily: GoogleFonts.inter().fontFamily,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _getCompletionColor(completedCount, totalCount)
                .withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _getCompletionColor(completedCount, totalCount)
                  .withOpacity(0.3),
            ),
          ),
          child: Text(
            '$completedCount/$totalCount',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _getCompletionColor(completedCount, totalCount),
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------------------------
  // SCHEDULE ITEMS (Checkboxes)
  // ----------------------------------------------------------------------------
  List<Widget> _buildScheduleItems(
    String patientId,
    String medicationId,
    String dateKey,
    List<String> schedule,
    Set<String> takenTimes,
  ) {
    return schedule.map((time) {
      final isTaken = takenTimes.contains(time);

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isTaken ? Colors.green.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isTaken ? Colors.green.shade200 : const Color(0xFFE5E7EB),
          ),
        ),
        child: Row(
          children: [
            // Checkbox
            GestureDetector(
              onTap: () => _toggleMedication(
                patientId,
                medicationId,
                dateKey,
                time,
                isTaken,
                takenTimes,
              ),
              child: Container(
                height: 22,
                width: 22,
                decoration: BoxDecoration(
                  color: isTaken ? Colors.green.shade400 : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isTaken
                        ? Colors.green.shade400
                        : const Color(0xFFD1D5DB),
                    width: 2,
                  ),
                ),
                child: isTaken
                    ? const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 14,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            // Time Icon
            Icon(
              Icons.access_time,
              color: isTaken ? Colors.green.shade600 : const Color(0xFF6366F1),
              size: 16,
            ),
            const SizedBox(width: 6),
            // Time Text
            Text(
              time,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isTaken ? Colors.green.shade700 : const Color(0xFF1F2937),
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
            const Spacer(),
            // Status Badge
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: isTaken ? Colors.green.shade400 : Colors.orange.shade400,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isTaken ? 'Taken' : 'Pending',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontFamily: GoogleFonts.inter().fontFamily,
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  // ----------------------------------------------------------------------------
  // FOOD RELATION
  // ----------------------------------------------------------------------------
  Widget _buildFoodRelation(Map<String, dynamic> medData) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.restaurant,
            color: Color(0xFF6366F1),
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            medData['food_relation'] ?? 'N/A',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1F2937),
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // TOGGLE MEDICATION (Manual Checkbox)
  // ----------------------------------------------------------------------------
  Future<void> _toggleMedication(
    String patientId,
    String medicationId,
    String dateKey,
    String time,
    bool currentlyTaken,
    Set<String> takenTimes,
  ) async {
    try {
      if (currentlyTaken) {
        // REMOVE: Find and delete the log entry
        final logsQuery = await FirebaseFirestore.instance
            .collection('patients')
            .doc(patientId)
            .collection('daily_medication_logs')
            .where('medication_id', isEqualTo: medicationId)
            .where('date', isEqualTo: dateKey)
            .where('scheduled_time', isEqualTo: time)
            .get();

        for (var doc in logsQuery.docs) {
          await doc.reference.delete();
        }

        if (mounted) {
          _showSnackBar('Medication marked as not taken', Colors.orange.shade600);
        }
      } else {
        // ADD: Create a new log entry
        await FirebaseFirestore.instance
            .collection('patients')
            .doc(patientId)
            .collection('daily_medication_logs')
            .add({
          'medication_id': medicationId,
          'scheduled_time': time,
          'taken_time': DateFormat('h:mm a').format(DateTime.now()),
          'date': dateKey,
          'status': 'taken',
          'timestamp': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          _showSnackBar('Medication marked as taken ✓', Colors.green.shade600);
        }
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error: $e', Colors.red.shade600);
      }
    }
  }

  // ----------------------------------------------------------------------------
  // TOGGLE MEDICATION (Manual Checkbox)
  // ----------------------------------------------------------------------------

  // ----------------------------------------------------------------------------
  // SHOW SNACKBAR
  // ----------------------------------------------------------------------------
  void _showSnackBar(String message, Color backgroundColor) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}