import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pill_project/UI/DailyMedicationTrackerScreen.dart';
import 'package:pill_project/authentication/getstarted.dart';
import 'package:intl/intl.dart';

const String SERVER_URL = 'http://10.78.197.51:5000';

// ============================================================================
// MAIN SCREEN
// ============================================================================
class PatientDetailsScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const PatientDetailsScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<PatientDetailsScreen> createState() => _PatientDetailsScreenState();
}

class _PatientDetailsScreenState extends State<PatientDetailsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // ----------------------------------------------------------------------------
  // INITIALIZATION
  // ----------------------------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------------------
  // MEDICATION SELECTION DIALOG
  // ----------------------------------------------------------------------------
  Future<void> _showMedicationSelectionDialog(
      List<QueryDocumentSnapshot> medications) async {
    final selected = await showDialog<QueryDocumentSnapshot>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Dialog Header
              Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  color: Color(0xFF6366F1),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.medication,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Select Medication to Scan',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Medications List
              Container(
                constraints: const BoxConstraints(maxHeight: 400),
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: medications.length,
                  itemBuilder: (context, index) {
                    final med = medications[index];
                    final data = med.data() as Map<String, dynamic>;
                    return _buildMedicationSelectCard(med, data);
                  },
                ),
              ),
              // Cancel Button
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: const Color(0xFF6B7280),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: GoogleFonts.inter().fontFamily,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null) {
      _startPillScanning(selected);
    }
  }

  // ----------------------------------------------------------------------------
  // UI BUILDERS
  // ----------------------------------------------------------------------------
  Widget _buildMedicationSelectCard(
      QueryDocumentSnapshot med, Map<String, dynamic> data) {
    return GestureDetector(
      onTap: () => Navigator.pop(context, med),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF6366F1).withOpacity(0.2),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.medication_rounded,
                color: Color(0xFF6366F1),
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['name'] ?? 'Unknown',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1F2937),
                      fontFamily: GoogleFonts.inter().fontFamily,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dosage: ${data['dosage'] ?? 'N/A'}',
                    style: TextStyle(
                      fontSize: 14,
                      color: const Color(0xFF6B7280),
                      fontFamily: GoogleFonts.inter().fontFamily,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFF6366F1),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicationCard(Map<String, dynamic> data, bool isTablet) {
    final schedule = List<String>.from(data['schedule'] ?? []);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Medication Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  color: Color(0xFF6366F1),
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data['name'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1F2937),
                        fontFamily: GoogleFonts.inter().fontFamily,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data['dosage'] ?? 'N/A',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF6B7280),
                        fontFamily: GoogleFonts.inter().fontFamily,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Food Relation
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.restaurant,
                  color: Color(0xFF6366F1),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  data['food_relation'] ?? 'N/A',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1F2937),
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),
              ],
            ),
          ),

          // Schedule
          if (schedule.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Schedule',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: schedule.map((time) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF6366F1).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time,
                        color: Color(0xFF6366F1),
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF6366F1),
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // PILL SCANNING
  // ----------------------------------------------------------------------------
  Future<void> _startPillScanning(QueryDocumentSnapshot medication) async {
    final data = medication.data() as Map<String, dynamic>;
    final medName = data['name'] ?? 'Unknown';
    final dosageStr = data['dosage'] ?? '1 tablet';

    // Extract number from dosage string (e.g., "2 tablets" -> 2)
    final expectedCount = int.tryParse(dosageStr.split(' ').first) ?? 1;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PillScanningDialog(
        medicationName: medName,
        expectedCount: expectedCount,
        patientId: widget.patientId,
        medicationId: medication.id,
      ),
    );
  }

  // ----------------------------------------------------------------------------
  // LOGOUT
  // ----------------------------------------------------------------------------
  Future<void> _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Confirm Logout"),
          content: const Text("Are you sure you want to logout?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 255, 44, 44),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text("Logout"),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const WelcomeScreen()),
          (Route<dynamic> route) => false,
        );
      }
    }
  }

  // ----------------------------------------------------------------------------
  // BUILD UI
  // ----------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Patient Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: isTablet ? 22 : 20,
            fontFamily: GoogleFonts.poppins().fontFamily,
          ),
        ),
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: "Logout",
              onPressed: _handleLogout,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('patients')
              .doc(widget.patientId)
              .collection('medications')
              .orderBy('timestamp', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            // Loading State
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            }

            // Error State
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Error: ${snapshot.error}',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),
              );
            }

            final medications = snapshot.data?.docs ?? [];

            return SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? screenWidth * 0.05 : 24.0,
                  vertical: 20.0,
                ),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: screenHeight * 0.02),

                      // Patient Info Card
                      _buildPatientInfoCard(medications.length, isTablet),

                      const SizedBox(height: 24),

                      // Scan Pills Button
                      if (medications.isNotEmpty)
                        _buildScanPillsButton(medications),

                      const SizedBox(height: 24),

                      // Medications Header
                      Text(
                        'Medications',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontFamily: GoogleFonts.poppins().fontFamily,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Medications List
                      if (medications.isEmpty)
                        _buildEmptyMedicationsState()
                      else
                        ...medications.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return _buildMedicationCard(data, isTablet);
                        }).toList(),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPatientInfoCard(int medicationCount, bool isTablet) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 70,
            width: 70,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.person_rounded,
              size: 40,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.patientName,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    fontFamily: GoogleFonts.poppins().fontFamily,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.medication,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$medicationCount Medications',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanPillsButton(List<QueryDocumentSnapshot> medications) {
    return GestureDetector(
      onTap: () => _showMedicationSelectionDialog(medications),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFF059669)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              'Scan Pills',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyMedicationsState() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.medication_outlined,
            size: 64,
            color: Color(0xFF6B7280),
          ),
          const SizedBox(height: 16),
          Text(
            'No medications added yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF6B7280),
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PILL SCANNING DIALOG
// ============================================================================
class PillScanningDialog extends StatefulWidget {
  final String medicationName;
  final int expectedCount;
  final String patientId;
  final String medicationId;

  const PillScanningDialog({
    super.key,
    required this.medicationName,
    required this.expectedCount,
    required this.patientId,
    required this.medicationId,
  });

  @override
  State<PillScanningDialog> createState() => _PillScanningDialogState();
}

class _PillScanningDialogState extends State<PillScanningDialog> {
  bool _isScanning = false;
  String _message = 'Ready to scan pills';
  int? _detectedCount;
  bool _isSuccess = false;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _startScanning();
  }

  // ----------------------------------------------------------------------------
  // UTILITY: Find Closest Scheduled Time
  // ----------------------------------------------------------------------------
  String _findClosestScheduledTime(
      List<String> scheduleTimes, TimeOfDay currentTime) {
    if (scheduleTimes.isEmpty) return '';

    int currentMinutes = currentTime.hour * 60 + currentTime.minute;
    String closestTime = scheduleTimes[0];
    int minDifference = 24 * 60; // Maximum possible difference in a day

    print('🔍 Finding closest time to ${currentTime.hour}:${currentTime.minute} ($currentMinutes minutes)');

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

        print('   Time: $timeStr -> $hour:$minute ($scheduledMinutes minutes) | Diff: $difference');

        if (difference < minDifference) {
          minDifference = difference;
          closestTime = timeStr;
        }
      } catch (e) {
        print('❌ Error parsing time "$timeStr": $e');
      }
    }

    print('✅ Closest time selected: $closestTime (difference: $minDifference minutes)');
    return closestTime;
  }

  // ----------------------------------------------------------------------------
  // SCANNING LOGIC
  // ----------------------------------------------------------------------------
  Future<void> _startScanning() async {
    setState(() {
      _isScanning = true;
      _message = 'Activating camera and counting pills...';
    });

    try {
      final response = await http.post(
        Uri.parse('$SERVER_URL/count_pills'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data.containsKey('error')) {
          setState(() {
            _isError = true;
            _message = 'Server Error: ${data['error']}';
          });
          return;
        }

        int count = data['pill_count'] ?? 0;
        setState(() {
          _detectedCount = count;
        });

        // Check if count matches expected dosage
        if (count == widget.expectedCount) {
          // SUCCESS - Save to Firestore
          await _saveMedicationLog(count);
          
          setState(() {
            _isSuccess = true;
            _message = '✅ Perfect!\nDetected: $count pills\nMatches required dosage!';
          });
        } else {
          // MISMATCH
          setState(() {
            _isError = true;
            _message =
                '❌ Mismatch!\nDetected: $count pills\nRequired: ${widget.expectedCount} pills\n\nPlease recount and try again.';
          });
        }
      } else {
        setState(() {
          _isError = true;
          _message = 'Server error: Status ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isError = true;
        _message = '❌ Connection Error\n$e\n\nCheck: $SERVER_URL';
      });
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  // ----------------------------------------------------------------------------
  // SAVE MEDICATION LOG
  // ----------------------------------------------------------------------------
  Future<void> _saveMedicationLog(int pillCount) async {
    try {
      // Get medication details
      final medicationDoc = await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medications')
          .doc(widget.medicationId)
          .get();

      if (!medicationDoc.exists) return;

      final medicationData = medicationDoc.data()!;
      final scheduleTimes = List<String>.from(medicationData['schedule'] ?? []);

      // Find closest scheduled time
      final currentTime = TimeOfDay.now();
      final closestTime = _findClosestScheduledTime(scheduleTimes, currentTime);

      // Save to daily_medication_logs
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('daily_medication_logs')
          .add({
        'medication_name': widget.medicationName,
        'medication_id': widget.medicationId,
        'scheduled_time': closestTime,
        'taken_time': DateFormat('h:mm a').format(DateTime.now()),
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'pill_count': pillCount,
        'status': 'taken',
        'timestamp': FieldValue.serverTimestamp(),
      });

      // Update medication document with last_taken info
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medications')
          .doc(widget.medicationId)
          .update({
        'last_taken': true,
        'last_taken_time': FieldValue.serverTimestamp(),
      });

      print('✅ Medication log saved successfully');
    } catch (e) {
      print('❌ Error saving medication log: $e');
    }
  }

  // ----------------------------------------------------------------------------
  // BUILD UI
  // ----------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isSuccess
                    ? const Color(0xFF10B981).withOpacity(0.1)
                    : _isError
                        ? const Color(0xFFEF4444).withOpacity(0.1)
                        : const Color(0xFF6366F1).withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                _isSuccess
                    ? Icons.check_circle_rounded
                    : _isError
                        ? Icons.error_rounded
                        : Icons.camera_alt_rounded,
                color: _isSuccess
                    ? const Color(0xFF10B981)
                    : _isError
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF6366F1),
                size: 48,
              ),
            ),

            const SizedBox(height: 20),

            // Medication Name
            Text(
              widget.medicationName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1F2937),
                fontFamily: GoogleFonts.poppins().fontFamily,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Expected: ${widget.expectedCount} pills',
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF6B7280),
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),

            const SizedBox(height: 24),

            // Loading or Result
            if (_isScanning)
              const CircularProgressIndicator(
                color: Color(0xFF6366F1),
              ),

            if (!_isScanning)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isSuccess
                      ? const Color(0xFF10B981).withOpacity(0.1)
                      : _isError
                          ? const Color(0xFFEF4444).withOpacity(0.1)
                          : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _isSuccess
                        ? const Color(0xFF10B981)
                        : _isError
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF1F2937),
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Close Button
            if (!_isScanning)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isSuccess
                        ? const Color(0xFF10B981)
                        : const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _isSuccess ? 'Done' : 'Close',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: GoogleFonts.inter().fontFamily,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}