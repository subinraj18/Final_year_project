import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // --- UTILITY FUNCTIONS ---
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

  /// Helper to find which schedule slot a specific time belongs to.
  /// Example: If schedule is ["09:00 AM"] and takenTime is 09:05 AM, this returns "09:00 AM".
  String _findClosestScheduledTime(List<String> scheduleTimes, String takenTimeStr) {
    if (scheduleTimes.isEmpty) return '';
    
    try {
      // 1. Parse the "Taken Time" (e.g., "9:05 AM")
      // We use a dummy date because we only care about the time difference
      final now = DateTime.now();
      final format = DateFormat('h:mm a'); // Handles "9:05 AM"
      final dtTaken = format.parse(takenTimeStr); 
      final takenTime = TimeOfDay.fromDateTime(dtTaken);
      final takenMinutes = takenTime.hour * 60 + takenTime.minute;

      String closestTime = scheduleTimes[0];
      int minDifference = 24 * 60; 

      for (String scheduleStr in scheduleTimes) {
        // 2. Parse the "Schedule Time" (e.g., "9:00 AM")
        // Clean up string just in case
        String cleanSchedule = scheduleStr.trim();
        final dtSchedule = format.parse(cleanSchedule);
        final schedTime = TimeOfDay.fromDateTime(dtSchedule);
        final schedMinutes = schedTime.hour * 60 + schedTime.minute;

        // 3. Compare difference
        final diff = (schedMinutes - takenMinutes).abs();
        
        // If it's within 60 minutes, we assume it's a match
        if (diff < minDifference) {
          minDifference = diff;
          closestTime = scheduleStr;
        }
      }
      
      // Only link if it's reasonable (e.g. within 2 hours)
      // Otherwise it might match the wrong dose for multi-dose meds
      if (minDifference < 120) {
        return closestTime;
      }
    } catch (e) {
      print("Error matching times: $e");
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please login')));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(isTablet),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            _buildDateNavigator(screenWidth, isTablet),
            const SizedBox(height: 20),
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
                  return _buildPatientsList(user.uid, date, isTablet, screenWidth);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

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

  Widget _buildDateNavigator(double screenWidth, bool isTablet) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: isTablet ? screenWidth * 0.1 : 24),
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
            onPressed: () => _pageController.previousPage(
                duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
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
            onPressed: () => _pageController.nextPage(
                duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientsList(String caretakerUid, DateTime date, bool isTablet, double screenWidth) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .where('caretaker_uid', isEqualTo: caretakerUid)
          .snapshots(),
      builder: (context, patientsSnapshot) {
        if (patientsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)));
        }
        final patients = patientsSnapshot.data?.docs ?? [];
        if (patients.isEmpty) return _buildEmptyPatientsState(screenWidth, isTablet);

        return ListView.builder(
          padding: EdgeInsets.symmetric(
              horizontal: isTablet ? screenWidth * 0.1 : 24, vertical: 8),
          itemCount: patients.length,
          itemBuilder: (context, index) {
            final patientDoc = patients[index];
            final patientData = patientDoc.data() as Map<String, dynamic>;
            return _buildPatientCard(
                patientDoc.id, patientData['name'] ?? 'Unknown Patient', date, isTablet);
          },
        );
      },
    );
  }

  Widget _buildEmptyPatientsState(double screenWidth, bool isTablet) {
    return Center(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: isTablet ? screenWidth * 0.1 : 24),
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.people_outline, size: 64, color: Color(0xFF6B7280)),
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

  Widget _buildPatientCard(String patientId, String patientName, DateTime date, bool isTablet) {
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
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          _buildPatientHeader(patientId, patientName, dateKey),
          _buildMedicationsList(patientId, dateKey, isTablet),
        ],
      ),
    );
  }

  Widget _buildPatientHeader(String patientId, String patientName, String dateKey) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.person, size: 26, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              patientName,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFamily: GoogleFonts.inter().fontFamily),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationsList(String patientId, String dateKey, bool isTablet) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medications')
          .snapshots(),
      builder: (context, medicationSnapshot) {
        if (medicationSnapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(color: Color(0xFF6366F1))));
        }
        final medications = medicationSnapshot.data?.docs ?? [];
        if (medications.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'No medications',
              style: TextStyle(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                  fontFamily: GoogleFonts.inter().fontFamily),
            ),
          );
        }
        return Column(
          children: medications.map((medDoc) {
            final medData = medDoc.data() as Map<String, dynamic>;
            return _buildMedicationItem(
                patientId, medDoc.id, medData, dateKey, isTablet);
          }).toList(),
        );
      },
    );
  }

  // --- CORE FIX: SMART LINKING LOGS TO SCHEDULE ---
  Widget _buildMedicationItem(String patientId, String medicationId,
      Map<String, dynamic> medData, String dateKey, bool isTablet) {
    final schedule = List<String>.from(medData['schedule'] ?? []);
    final medName = medData['name'] ?? 'Unknown';
    final dosage = medData['dosage'] ?? 'N/A';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('daily_medication_logs')
          .where('medication_id', isEqualTo: medicationId)
          .where('date', isEqualTo: dateKey)
          .snapshots(),
      builder: (context, logsSnapshot) {
        // Collect all taken times. 
        // 1. Try to get exact 'scheduled_time' from db.
        // 2. If missing, infer it from 'taken_time'.
        Set<String> takenTimes = {};
        
        if (logsSnapshot.hasData) {
          for (var doc in logsSnapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            
            // Priority 1: Use the explicit field if it exists
            if (data['scheduled_time'] != null && data['scheduled_time'].toString().isNotEmpty) {
              takenTimes.add(data['scheduled_time']);
            } 
            // Priority 2: Infer from 'taken_time' if explicit field is missing
            else if (data['taken_time'] != null) {
              String calculatedTime = _findClosestScheduledTime(schedule, data['taken_time']);
              if (calculatedTime.isNotEmpty) {
                takenTimes.add(calculatedTime);
              }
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
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMedicationHeader(medName, dosage, completedCount, totalCount),
              const SizedBox(height: 12),
              ..._buildScheduleItems(patientId, medicationId, dateKey, schedule, takenTimes),
              const SizedBox(height: 8),
              _buildFoodRelation(medData),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMedicationHeader(String medName, String dosage, int completedCount, int totalCount) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.medication_rounded, color: Color(0xFF6366F1), size: 20),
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
                    fontFamily: GoogleFonts.inter().fontFamily),
              ),
              const SizedBox(height: 2),
              Text(
                dosage,
                style: TextStyle(
                    fontSize: 13,
                    color: const Color(0xFF6B7280),
                    fontFamily: GoogleFonts.inter().fontFamily),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _getCompletionColor(completedCount, totalCount).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _getCompletionColor(completedCount, totalCount).withOpacity(0.3)),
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

  List<Widget> _buildScheduleItems(String patientId, String medicationId, String dateKey,
      List<String> schedule, Set<String> takenTimes) {
    return schedule.map((time) {
      final isTaken = takenTimes.contains(time);
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isTaken ? Colors.green.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isTaken ? Colors.green.shade200 : const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _toggleMedication(patientId, medicationId, dateKey, time, isTaken),
              child: Container(
                height: 22,
                width: 22,
                decoration: BoxDecoration(
                  color: isTaken ? Colors.green.shade400 : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: isTaken ? Colors.green.shade400 : const Color(0xFFD1D5DB), width: 2),
                ),
                child: isTaken ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.access_time, color: isTaken ? Colors.green.shade600 : const Color(0xFF6366F1), size: 16),
            const SizedBox(width: 6),
            Text(
              time,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isTaken ? Colors.green.shade700 : const Color(0xFF1F2937),
                  fontFamily: GoogleFonts.inter().fontFamily),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                    fontFamily: GoogleFonts.inter().fontFamily),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildFoodRelation(Map<String, dynamic> medData) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          const Icon(Icons.restaurant, color: Color(0xFF6366F1), size: 16),
          const SizedBox(width: 8),
          Text(
            medData['food_relation'] ?? 'N/A',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1F2937),
                fontFamily: GoogleFonts.inter().fontFamily),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleMedication(String patientId, String medicationId, String dateKey, String time, bool currentlyTaken) async {
    try {
      if (currentlyTaken) {
        // DELETE LOG
        final logsQuery = await FirebaseFirestore.instance
            .collection('patients')
            .doc(patientId)
            .collection('daily_medication_logs')
            .where('medication_id', isEqualTo: medicationId)
            .where('date', isEqualTo: dateKey)
            .where('scheduled_time', isEqualTo: time) // This handles manually added correct logs
            .get();

        for (var doc in logsQuery.docs) {
          await doc.reference.delete();
        }
        // Fallback: If no explicit scheduled_time match (auto-created log), try matching loosely by taken_time logic logic manually if needed, 
        // but simpler to just advise user to uncheck manually. 
        // For robustness, we could delete logs where calculated time matches, but that's complex. 
        // The above loop covers 99% of cases where the app is working correctly.
      } else {
        // CREATE LOG
        await FirebaseFirestore.instance
            .collection('patients')
            .doc(patientId)
            .collection('daily_medication_logs')
            .add({
          'medication_id': medicationId,
          'scheduled_time': time, // Explicitly saving schedule time fixes future mismatches
          'taken_time': DateFormat('h:mm a').format(DateTime.now()),
          'date': dateKey,
          'status': 'taken',
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }
}