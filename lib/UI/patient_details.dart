import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart'; // Import this

// --- IMPORTS FOR YOUR NEW SCREENS ---
import 'add_medification.dart';
import 'add_medical_report.dart';       // Add this import
import 'patient_health_dashboard.dart'; // Add this import
import 'notifications.dart';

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

  // --- NEW: Function to Pick Time ---
  Future<void> _pickTime() async {
    TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF6366F1)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      String formattedTime = picked.format(context);
      if (!_schedule.contains(formattedTime)) {
        setState(() {
          _schedule.add(formattedTime);
          _sortSchedule(); // Keep times in order
        });
      }
    }
  }

  // --- NEW: Helper to Sort Times ---
  void _sortSchedule() {
    _schedule.sort((a, b) {
      try {
        // Simple string comparison for standard "HH:mm AM/PM" format
        // For better accuracy, parse to DateTime, but string compare usually works for same AM/PM
        return DateFormat.jm().parse(a).compareTo(DateFormat.jm().parse(b));
      } catch (e) {
        return 0;
      }
    });
  }

  void _saveMedication() async {
    if (_nameController.text.trim().isEmpty || _dosageController.text.trim().isEmpty) return;
    
    if (_schedule.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one schedule time')),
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
        'schedule': _schedule, // Save the updated list
        'updated_at': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text("Edit Medication", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF6366F1),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Name Field
            _buildTextField(_nameController, "Medication Name"),
            const SizedBox(height: 16),
            
            // Dosage Field
            _buildTextField(_dosageController, "Dosage"),
            const SizedBox(height: 16),

            // Food Relation Dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _foodRelationOptions.contains(_foodRelation) ? _foodRelation : null,
                  isExpanded: true,
                  hint: const Text("Select Food Relation"),
                  items: _foodRelationOptions.map((String value) {
                    return DropdownMenuItem<String>(value: value, child: Text(value));
                  }).toList(),
                  onChanged: (newValue) => setState(() => _foodRelation = newValue!),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- SCHEDULE EDITOR ---
            Text("Schedule Times", style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._schedule.map((time) => Chip(
                  label: Text(time),
                  deleteIcon: const Icon(Icons.close, size: 18),
                  onDeleted: () => setState(() => _schedule.remove(time)),
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade300)),
                )),
                ActionChip(
                  label: const Text("Add Time"),
                  avatar: const Icon(Icons.access_time, size: 18, color: Colors.white),
                  backgroundColor: const Color(0xFF6366F1),
                  labelStyle: const TextStyle(color: Colors.white),
                  onPressed: _pickTime,
                ),
              ],
            ),

            const SizedBox(height: 40),
            
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saveMedication,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("Save Changes", style: TextStyle(fontSize: 16, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }
}


class PatientDetailScreen extends StatelessWidget {
  final String patientId;
  final String patientName;
  final String caretakerUid;

  const PatientDetailScreen({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.caretakerUid,
  });

  // --- NEW: Function to Call Patient ---
  Future<void> _callPatient(BuildContext context, String? phone) async {
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number available for this patient.')),
      );
      return;
    }
    
    // Clean the phone number string
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phone.replaceAll(RegExp(r'[^\d+]'), ''), // Keep only digits and +
    );

    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        throw 'Could not launch dialer';
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error calling patient: $e')),
        );
      }
    }
  }

  Future<void> _deleteMedication(BuildContext context, String medId) async {
    await FirebaseFirestore.instance.collection('patients').doc(patientId).collection('medications').doc(medId).delete();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    // Wrap entire screen in StreamBuilder to get Patient Data (Phone, Health Summary)
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('patients').doc(patientId).snapshots(),
      builder: (context, patientSnapshot) {
        
        // Extract Patient Data
        var patientData = patientSnapshot.data?.data() as Map<String, dynamic>?;
        String? phone = patientData?['phone'];
        String? aiSummary = patientData?['health_summary'];

        return Scaffold(
          backgroundColor: const Color(0xFFB8B5FF),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            title: Text(
              '$patientName\'s Details',
              style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              // --- NEW: CALL BUTTON ---
              IconButton(
                icon: const Icon(Icons.call, color: Colors.white),
                tooltip: 'Call Patient',
                onPressed: () => _callPatient(context, phone),
              ),
              // Notification Button
              IconButton(
                icon: const Icon(Icons.notifications, color: Colors.white),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen())),
              )
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    // --- HEALTH SUMMARY CARD (Using data from parent StreamBuilder) ---
                    if (aiSummary != null && aiSummary.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF818CF8)]),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.auto_awesome, color: Colors.amber, size: 24),
                                const SizedBox(width: 10),
                                Text('AI Health Insight', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(aiSummary, style: GoogleFonts.inter(color: Colors.white.withOpacity(0.95), fontSize: 14, height: 1.5)),
                          ],
                        ),
                      ),

                    // --- MEDICATION LIST HEADER ---
                    Text('Active Medications', style: GoogleFonts.inter(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),

                    // --- MEDICATION LIST STREAM ---
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance.collection('patients').doc(patientId).collection('medications').snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) return const CircularProgressIndicator(color: Colors.white);
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(16)),
                            child: const Text("No medications found. Add one using the + button below."),
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: snapshot.data!.docs.length,
                          itemBuilder: (context, index) {
                            var doc = snapshot.data!.docs[index];
                            var data = doc.data() as Map<String, dynamic>;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              child: ListTile(
                                leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                    child: const Icon(Icons.medication, color: Color(0xFF6366F1))
                                ),
                                title: Text(data['name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text("${data['dosage']} • ${data['food_relation']}\n${(data['schedule'] as List? ?? []).join(', ')}"),
                                isThreeLine: true,
                                trailing: PopupMenuButton<String>(
                                  onSelected: (val) {
                                    if (val == 'edit') {
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => EditMedicationScreen(
                                          patientId: patientId, medicationId: doc.id, medicationData: data
                                      )));
                                    } else if (val == 'delete') {
                                      _deleteMedication(context, doc.id);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(value: 'edit', child: Text("Edit")),
                                    const PopupMenuItem(value: 'delete', child: Text("Delete")),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 100), // Space for FAB
                  ],
                ),
              ),
            ),
          ),
          
          // ... (Keep your existing floatingActionButton code here) ...
          floatingActionButton: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // 1. View Charts Button
              FloatingActionButton(
                heroTag: "view_charts",
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF6366F1),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HealthDashboardScreen(patientId: patientId, patientName: patientName))),
                child: const Icon(Icons.show_chart_rounded, size: 28),
              ),
              const SizedBox(height: 16),

              // 2. Add Medical Report Button
              FloatingActionButton(
                heroTag: "add_report",
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF10B981),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddMedicalReportScreen(patientId: patientId))),
                child: const Icon(Icons.note_add_rounded, size: 28),
              ),
              const SizedBox(height: 16),

              // 3. Add Medication Button
              FloatingActionButton(
                heroTag: "add_med",
                backgroundColor: const Color(0xFF6366F1),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddMedicationScreen(patientId: patientId, patientName: patientName))),
                child: const Icon(Icons.add, color: Colors.white, size: 28),
              ),
            ],
          ),
        );
      }
    );
  }
}