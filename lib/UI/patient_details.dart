import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart'; // For Inter and Poppins fonts
import 'package:pill_project/UI/add_medification.dart';


import 'history.dart';
import 'notifications.dart'; // AddMedicationScreen (using your filename 'add_medification')

// New page placeholder - replace with your actual page
class NewPage extends StatelessWidget {
  final String patientId;
  final String patientName;

  const NewPage({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('New Page for $patientName'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('This is a new page for $patientName'),
            Text('Patient ID: $patientId'),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}

// Edit Medication Screen
class EditMedicationScreen extends StatefulWidget {
  final String patientId;
  final String medicationId;
  final Map<String, dynamic> medicationData;

  const EditMedicationScreen({
    super.key,
    required this.patientId,
    required this.medicationId,
    required this.medicationData,
  });

  @override
  State<EditMedicationScreen> createState() => _EditMedicationScreenState();
}

class _EditMedicationScreenState extends State<EditMedicationScreen> {
  late TextEditingController _nameController;
  late TextEditingController _dosageController;
  late List<String> _schedule;
  late String _foodRelation;

  final List<String> _foodRelationOptions = [
    'Before meals',
    'After meals',
    'With meals',
    'Empty stomach',
    'Not specified'
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.medicationData['name'] ?? '');
    _dosageController = TextEditingController(text: widget.medicationData['dosage'] ?? '');
    _schedule = List<String>.from(widget.medicationData['schedule'] ?? []);
    _foodRelation = widget.medicationData['food_relation'] ?? 'Not specified';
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
            'Edit Medication',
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
              icon: const Icon(Icons.save_rounded, color: Colors.white),
              onPressed: _saveMedication,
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
                  'Update medication details',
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
                  child: TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Medication Name',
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
                    ),
                    style: TextStyle(
                      fontFamily: GoogleFonts.inter().fontFamily,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                ),
                SizedBox(height: screenHeight * 0.02),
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
                  child: TextField(
                    controller: _dosageController,
                    decoration: InputDecoration(
                      labelText: 'Dosage',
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
                    ),
                    style: TextStyle(
                      fontFamily: GoogleFonts.inter().fontFamily,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                ),
                SizedBox(height: screenHeight * 0.02),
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
                  child: DropdownButtonFormField<String>(
                    value: _foodRelation,
                    decoration: InputDecoration(
                      labelText: 'Food Relation',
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
                    ),
                    items: _foodRelationOptions.map((String option) {
                      return DropdownMenuItem<String>(
                        value: option,
                        child: Text(
                          option,
                          style: TextStyle(
                            fontFamily: GoogleFonts.inter().fontFamily,
                            color: const Color(0xFF1F2937),
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _foodRelation = newValue;
                        });
                      }
                    },
                  ),
                ),
                SizedBox(height: screenHeight * 0.02),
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
                        'Schedule: ${_schedule.join(', ')}',
                        style: TextStyle(
                          fontSize: isTablet ? 16 : 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1F2937),
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Note: To modify schedule, please delete and recreate the medication.',
                        style: TextStyle(
                          fontSize: isTablet ? 14 : 12,
                          color: const Color(0xFF6B7280),
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: screenHeight * 0.1), // Space for FABs
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _saveMedication() async {
    if (_nameController.text.trim().isEmpty || _dosageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please fill in all required fields',
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medications')
          .doc(widget.medicationId)
          .update({
        'name': _nameController.text.trim(),
        'dosage': _dosageController.text.trim(),
        'food_relation': _foodRelation,
        'updated_at': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Medication updated successfully!',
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
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error updating medication: $e',
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    super.dispose();
  }
}

class PatientDetailScreen extends StatelessWidget {
  final String patientId;
  final String patientName;
  final String caretakerUid; // Passed for Firebase rules if needed

  const PatientDetailScreen({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.caretakerUid,
  });

  // Helper function to show a confirmation dialog for deletion
  Future<bool> _confirmDelete(BuildContext context, String medName) async {
    return await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Delete Medication',
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1F2937),
            ),
          ),
          content: Text(
            'Are you sure you want to delete "$medName"? This action cannot be undone.',
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
              color: const Color(0xFF6B7280),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFF3F4F6),
                foregroundColor: const Color(0xFF6B7280),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Cancel',
                style: TextStyle(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Delete',
                style: TextStyle(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    ) ?? false; // Default to false if dialog dismissed
  }

  // Helper function to handle deletion logic
  Future<void> _deleteMedication(BuildContext context, String medicationId, String medName) async {
    bool confirm = await _confirmDelete(context, medName);
    if (!confirm) return;

    try {
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medications')
          .doc(medicationId)
          .delete();

      final historyRef = FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medication_history');

      final querySnapshot = await historyRef
          .where('medicationId', isEqualTo: medicationId)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      for (var doc in querySnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Medication "$medName" and its history deleted!',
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
    } catch (e) {
      print('Error deleting medication or history: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to delete medication: $e',
            style: TextStyle(
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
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
            '$patientName\'s Medications',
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
              icon: const Icon(Icons.notifications_rounded, color: Colors.white),
              tooltip: 'View Notifications',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificationScreen(),
                  ),
                );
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
              children: [
                Text(
                  'Manage medications for $patientName',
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
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('patients')
                      .doc(patientId)
                      .collection('medications')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Error: ${snapshot.error}',
                            style: TextStyle(
                              color: const Color(0xFFEF4444),
                              fontFamily: GoogleFonts.inter().fontFamily,
                            ),
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Container(
                          padding: const EdgeInsets.all(30),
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
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.medication_rounded,
                                size: 60,
                                color: const Color(0xFF6366F1).withOpacity(0.3),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No medications added',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1F2937),
                                  fontFamily: GoogleFonts.inter().fontFamily,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Click the + button to add the first medication for this patient.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: const Color(0xFF6B7280),
                                  fontFamily: GoogleFonts.inter().fontFamily,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final medications = snapshot.data!.docs;

                    return Column(
                      children: medications.asMap().entries.map((entry) {
                        final index = entry.key;
                        final medDoc = entry.value;
                        final medData = medDoc.data() as Map<String, dynamic>;
                        final medicationId = medDoc.id;

                        final medName = medData['name'] ?? 'Unknown Medication';
                        final dosage = medData['dosage'] ?? 'N/A';
                        final schedule = List<String>.from(medData['schedule'] ?? []);
                        final foodRelation = medData['food_relation'] ?? 'Not specified';
                        final lastTakenTimestamp = medData['last_taken_timestamp'] as Timestamp?;
                        final lastTaken = medData['last_taken'] as bool? ?? false;

                        String lastTakenString = 'Never';
                        if (lastTakenTimestamp != null) {
                          lastTakenString = DateFormat('MMM d, hh:mm a').format(lastTakenTimestamp.toDate());
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: lastTaken
                                ? const Color(0xFF10B981)
                                : Colors.white.withOpacity(0.95),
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
                                  height: isTablet ? 55 : 50,
                                  width: isTablet ? 55 : 50,
                                  decoration: BoxDecoration(
                                    color: lastTaken
                                        ? Colors.white.withOpacity(0.2)
                                        : const Color(0xFF6366F1).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    lastTaken ? Icons.check_circle_rounded : Icons.medication_rounded,
                                    size: isTablet ? 28 : 26,
                                    color: lastTaken ? Colors.white : const Color(0xFF6366F1),
                                  ),
                                ),
                                SizedBox(width: isTablet ? 16 : 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$medName - $dosage',
                                        style: TextStyle(
                                          fontSize: isTablet ? 18 : 16,
                                          fontWeight: FontWeight.w600,
                                          color: lastTaken ? Colors.white : const Color(0xFF1F2937),
                                          fontFamily: GoogleFonts.inter().fontFamily,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Schedule: ${schedule.join(', ')}',
                                        style: TextStyle(
                                          fontSize: isTablet ? 14 : 13,
                                          fontWeight: FontWeight.w400,
                                          color: lastTaken
                                              ? Colors.white.withOpacity(0.9)
                                              : const Color(0xFF6B7280),
                                          fontFamily: GoogleFonts.inter().fontFamily,
                                        ),
                                      ),
                                      Text(
                                        'Timing: $foodRelation',
                                        style: TextStyle(
                                          fontSize: isTablet ? 14 : 13,
                                          fontWeight: FontWeight.w400,
                                          color: lastTaken
                                              ? Colors.white.withOpacity(0.9)
                                              : const Color(0xFF6B7280),
                                          fontFamily: GoogleFonts.inter().fontFamily,
                                        ),
                                      ),
                                      Text(
                                        'Last Taken: $lastTakenString',
                                        style: TextStyle(
                                          fontSize: isTablet ? 14 : 13,
                                          fontWeight: FontWeight.w400,
                                          color: lastTaken
                                              ? Colors.white.withOpacity(0.9)
                                              : const Color(0xFF6B7280),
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
                                    color: lastTaken
                                        ? Colors.white.withOpacity(0.2)
                                        : const Color(0xFF6366F1).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: PopupMenuButton<String>(
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (context) => EditMedicationScreen(
                                              patientId: patientId,
                                              medicationId: medicationId,
                                              medicationData: medData,
                                            ),
                                          ),
                                        );
                                      } else if (value == 'delete') {
                                        await _deleteMedication(context, medicationId, medName);
                                      } else if (value == 'mark_taken') {
                                        try {
                                          await FirebaseFirestore.instance
                                              .collection('patients')
                                              .doc(patientId)
                                              .collection('medications')
                                              .doc(medicationId)
                                              .update({
                                            'last_taken': !lastTaken,
                                            'last_taken_timestamp': lastTaken ? null : FieldValue.serverTimestamp(),
                                          });

                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                lastTaken
                                                    ? 'Medication marked as not taken'
                                                    : 'Medication marked as taken',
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
                                        } catch (e) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Error updating status: $e',
                                                style: TextStyle(
                                                  fontFamily: GoogleFonts.inter().fontFamily,
                                                ),
                                              ),
                                              backgroundColor: const Color(0xFFEF4444),
                                              behavior: SnackBarBehavior.floating,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                      PopupMenuItem<String>(
                                        value: 'mark_taken',
                                        child: Row(
                                          children: [
                                            Icon(
                                              lastTaken ? Icons.close : Icons.check,
                                              size: 20,
                                              color: lastTaken ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              lastTaken ? 'Mark as Not Taken' : 'Mark as Taken',
                                              style: TextStyle(
                                                fontFamily: GoogleFonts.inter().fontFamily,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem<String>(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.edit_rounded, color: Color(0xFF6366F1)),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Edit',
                                              style: TextStyle(
                                                fontFamily: GoogleFonts.inter().fontFamily,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem<String>(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.delete_rounded, color: Color(0xFFEF4444)),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Delete',
                                              style: TextStyle(
                                                fontFamily: GoogleFonts.inter().fontFamily,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    icon: Icon(
                                      Icons.more_vert_rounded,
                                      size: isTablet ? 18 : 16,
                                      color: lastTaken ? Colors.white : const Color(0xFF6366F1),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                SizedBox(height: screenHeight * 0.1), // Extra space for FABs
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: Stack(
        children: [
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              heroTag: "add_medication",
              backgroundColor: const Color(0xFF6366F1),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => AddMedicationScreen(
                      patientId: patientId,
                      patientName: patientName,
                    ),
                  ),
                );
              },
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),

        ],
      ),
    );
  }
}