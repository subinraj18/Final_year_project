import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pill_project/authentication/getstarted.dart';
import 'package:intl/intl.dart';

// Update this to your server IP
const String SERVER_URL = 'http://192.168.1.5:5000'; 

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
  // NEW: GENERAL SCANNING (No manual selection)
  // ----------------------------------------------------------------------------
  void _startGeneralScanning() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => SmartPillScanningDialog(
        patientId: widget.patientId,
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
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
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
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('patients')
              .doc(widget.patientId)
              .collection('medications')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: Colors.white));
            }
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }

            final medications = snapshot.data?.docs ?? [];

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? screenWidth * 0.05 : 24.0,
                vertical: 20.0,
              ),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPatientInfoCard(medications.length),
                    const SizedBox(height: 24),

                    // NEW: Smart Scan Button (Replaces Medication Select)
                    _buildScanPillsButton(),

                    const SizedBox(height: 24),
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
                    if (medications.isEmpty)
                      _buildEmptyMedicationsState()
                    else
                      ...medications.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return _buildMedicationCard(data);
                      }).toList(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPatientInfoCard(int medicationCount) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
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
          const Icon(Icons.person_rounded, size: 40, color: Colors.white),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.patientName,
                  style: GoogleFonts.poppins(
                      fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text(
                  '$medicationCount Active Medications',
                  style: GoogleFonts.inter(
                      fontSize: 14, color: Colors.white.withOpacity(0.9)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanPillsButton() {
    return GestureDetector(
      onTap: _startGeneralScanning, // Calls the new smart scan
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFF059669)],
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
            const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 28),
            const SizedBox(width: 16),
            Text(
              'Scan to Verify Dose',
              style: GoogleFonts.inter(
                  fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicationCard(Map<String, dynamic> data) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.medication, color: Color(0xFF6366F1)),
        ),
        title: Text(data['name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dosage: ${data['dosage']}'),
            if (data['schedule'] != null)
              Text('Schedule: ${(data['schedule'] as List).join(", ")}'),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyMedicationsState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: const Center(child: Text("No medications found.")),
    );
  }
}
// ============================================================================
// NEW: SMART PILL SCANNING DIALOG (Auto-Verify & Notify Caretaker)
// ============================================================================
class SmartPillScanningDialog extends StatefulWidget {
  final String patientId;

  const SmartPillScanningDialog({super.key, required this.patientId});

  @override
  State<SmartPillScanningDialog> createState() => _SmartPillScanningDialogState();
}

class _SmartPillScanningDialogState extends State<SmartPillScanningDialog> {
  bool _isScanning = true;
  String _statusMessage = 'Initializing Hardware...';
  
  // Results
  String? _identifiedName;
  int? _detectedCount;
  
  // Verification States
  bool _isMedFoundInDB = false;
  bool _isTimeValid = false;
  bool _isDosageCorrect = false;
  String? _scheduleError;

  @override
  void initState() {
    super.initState();
    _performSmartScan();
  }

  Future<void> _performSmartScan() async {
    try {
      setState(() => _statusMessage = 'Scanning pills...');
      
      // 1. SCAN HARDWARE
      final response = await http.post(
        Uri.parse('$SERVER_URL/scan_medication'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'expected_medication': ''}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw Exception('Hardware Error: ${response.statusCode}');
      }

      final data = json.decode(response.body);
      final details = data['details'] as List;

      if (details.isEmpty) {
        setState(() {
          _isScanning = false;
          _statusMessage = '❌ No pills detected in the box.';
        });
        return;
      }

      // Assume the most common pill found is the intended one
      final String detectedName = details[0]['name'];
      final int count = data['total_count'];

      setState(() {
        _identifiedName = detectedName;
        _detectedCount = count;
        _statusMessage = 'Identified: $detectedName ($count)\nVerifying Schedule...';
      });

      // 2. VERIFY WITH FIRESTORE
      await _verifyPillContext(detectedName, count);

    } catch (e) {
      setState(() {
        _isScanning = false;
        _statusMessage = '❌ Error: $e';
      });
    }
  }

  Future<void> _verifyPillContext(String pillName, int count) async {
    try {
      // Get all meds for this patient
      final snapshot = await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medications')
          .get();

      QueryDocumentSnapshot? matchedMed;

      // Fuzzy Search for Medication Name
      for (var doc in snapshot.docs) {
        final dbName = (doc['name'] as String).toLowerCase();
        if (dbName.contains(pillName.toLowerCase()) || pillName.toLowerCase().contains(dbName)) {
          matchedMed = doc;
          break;
        }
      }

      if (matchedMed == null) {
        setState(() {
          _isScanning = false;
          _isMedFoundInDB = false;
          _statusMessage = '⚠ Warning: "$pillName" is not in your prescription list.';
        });
        return;
      }

      _isMedFoundInDB = true;
      final medData = matchedMed.data() as Map<String, dynamic>;
      
      // Check Dosage
      final dosageStr = medData['dosage'].toString();
      final requiredCount = int.tryParse(dosageStr.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
      _isDosageCorrect = (count == requiredCount);

      // Check Schedule (Time Window: +/- 30 mins)
      final scheduleList = List<String>.from(medData['schedule'] ?? []);
      
      // --- FIX: Get the ACTUAL matched time string (e.g. "8:00 AM") ---
      final matchedTimeStr = _getMatchedScheduleTime(scheduleList);
      _isTimeValid = matchedTimeStr != null;

      // Final Status Logic
      setState(() => _isScanning = false);

      if (_isTimeValid && _isDosageCorrect) {
        _statusMessage = '✅ Verified! Taking $pillName...';
        
        // --- FIX: Pass the matched time to the DB update function ---
        await _markMedicationAsTaken(matchedMed, count, matchedTimeStr!);
        
        setState(() => _statusMessage = '✅ Success! Caretaker Notified.');

      } else if (!_isTimeValid) {
        _statusMessage = '⛔ STOP: $pillName is not scheduled for now.\n$_scheduleError';
      } else if (!_isDosageCorrect) {
        _statusMessage = '⚠ Wrong Dosage: Detected $count, but you need $requiredCount.';
      }

    } catch (e) {
      setState(() {
        _isScanning = false;
        _statusMessage = 'Database Error: $e';
      });
    }
  }

  // --- UPDATED: Save scheduled_time to DB ---
  Future<void> _markMedicationAsTaken(QueryDocumentSnapshot medDoc, int count, String scheduledTime) async {
    try {
      // 1. Update Medication Status (Triggers Notification)
      await medDoc.reference.update({
        'last_taken': true,
        'last_taken_timestamp': FieldValue.serverTimestamp(),
      });

      // 2. Add to Daily Logs (Triggers Tracker Checkbox)
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('daily_medication_logs')
          .add({
        'medication_name': medDoc['name'],
        'medication_id': medDoc.id,
        'pill_count': count,
        'scheduled_time': scheduledTime, // <--- CRITICAL FIX: Saves "8:00 AM"
        'status': 'taken_verified',
        'timestamp': FieldValue.serverTimestamp(),
        'taken_time': DateFormat('h:mm a').format(DateTime.now()),
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      });
      
      print("✅ Database updated with scheduled_time: $scheduledTime");

    } catch (e) {
      print("Error updating DB: $e");
    }
  }

  // --- UPDATED: Returns the time string instead of just bool ---
  String? _getMatchedScheduleTime(List<String> scheduleTimes) {
    if (scheduleTimes.isEmpty) {
      _scheduleError = "No schedule set.";
      return null;
    }

    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;

    for (String timeStr in scheduleTimes) {
      final parsedTime = _parseTime(timeStr);
      if (parsedTime == null) continue;

      final scheduledMinutes = parsedTime.hour * 60 + parsedTime.minute;
      final diff = (scheduledMinutes - nowMinutes).abs();

      // +/- 30 Minutes Window
      if (diff <= 30) {
        return timeStr; // Return the exact string from the array
      }
    }

    _scheduleError = "Next dose: ${scheduleTimes.join(", ")}";
    return null;
  }

  TimeOfDay? _parseTime(String s) {
    try {
      s = s.trim().toUpperCase();
      final isPm = s.contains('PM');
      final clean = s.replaceAll(RegExp(r'[^0-9:]'), '');
      final parts = clean.split(':');
      int h = int.parse(parts[0]);
      int m = int.parse(parts[1]);

      if (isPm && h != 12) h += 12;
      if (!isPm && h == 12 && s.contains('AM')) h = 0;

      return TimeOfDay(hour: h, minute: m);
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isScanning ? Icons.camera_alt : (_isTimeValid && _isDosageCorrect ? Icons.check_circle : Icons.warning_amber_rounded),
              size: 50,
              color: _isScanning ? Colors.blue : (_isTimeValid && _isDosageCorrect ? Colors.green : Colors.orange),
            ),
            const SizedBox(height: 20),
            
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            
            const SizedBox(height: 20),

            if (!_isScanning && _identifiedName != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                child: Column(
                  children: [
                    _buildCheckRow("Medication: $_identifiedName", _isMedFoundInDB),
                    _buildCheckRow("Dosage Count: $_detectedCount", _isDosageCorrect),
                    _buildCheckRow("Time Schedule", _isTimeValid),
                  ],
                ),
              ),

            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close"),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildCheckRow(String label, bool isValid) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(isValid ? Icons.check : Icons.close, color: isValid ? Colors.green : Colors.red, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}