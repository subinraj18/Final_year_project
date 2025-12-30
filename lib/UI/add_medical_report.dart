import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class AddMedicalReportScreen extends StatefulWidget {
  final String patientId;

  const AddMedicalReportScreen({super.key, required this.patientId});

  @override
  State<AddMedicalReportScreen> createState() => _AddMedicalReportScreenState();
}

class _AddMedicalReportScreenState extends State<AddMedicalReportScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedTestType = 'Blood Pressure';
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;

  // Controllers
  final TextEditingController _val1Controller = TextEditingController(); // e.g., Systolic
  final TextEditingController _val2Controller = TextEditingController(); // e.g., Diastolic
  final TextEditingController _notesController = TextEditingController();

  final List<String> _testTypes = [
    'Blood Pressure',
    'Blood Sugar',
    'Heart Rate',
    'Body Temperature',
    'Cholesterol',
    'Weight'
  ];

  // Helper to get labels based on selection
  String get _label1 {
    switch (_selectedTestType) {
      case 'Blood Pressure': return 'Systolic (Top number)';
      case 'Blood Sugar': return 'Glucose Level (mg/dL)';
      case 'Cholesterol': return 'Total Cholesterol (mg/dL)';
      case 'Weight': return 'Weight (kg)';
      case 'Body Temperature': return 'Temperature (°F)';
      case 'Heart Rate': return 'BPM';
      default: return 'Value';
    }
  }

  String? get _label2 {
    if (_selectedTestType == 'Blood Pressure') return 'Diastolic (Bottom number)';
    return null; // Most tests only need 1 value
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF6366F1)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _saveReport() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      // Create a structured map for the values
      Map<String, dynamic> valuesMap = {
        'value1': double.tryParse(_val1Controller.text) ?? 0.0,
      };
      if (_label2 != null) {
        valuesMap['value2'] = double.tryParse(_val2Controller.text) ?? 0.0;
      }

      await FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medical_reports')
          .add({
        'test_type': _selectedTestType,
        'date': Timestamp.fromDate(_selectedDate),
        'values': valuesMap,
        'notes': _notesController.text.trim(),
        'created_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report Saved! Chart Updated.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: Text('Add Test Result', style: GoogleFonts.poppins(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Test Type Selector
              Text('Select Test Type', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedTestType,
                    isExpanded: true,
                    items: _testTypes.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                    onChanged: (val) => setState(() {
                      _selectedTestType = val!;
                      _val1Controller.clear();
                      _val2Controller.clear();
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 2. Date Picker
              Text('Date of Test', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _selectDate(context),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, color: Color(0xFF6366F1)),
                      const SizedBox(width: 10),
                      Text(DateFormat('MMMM dd, yyyy').format(_selectedDate)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 3. Dynamic Input Fields
              Text('Test Results', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _val1Controller,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _label1,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              if (_label2 != null) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _val2Controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _label2,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
              ],
              const SizedBox(height: 20),

              // 4. Notes
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Doctor\'s Notes / Remarks',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveReport,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white) 
                    : const Text('Save Record', style: TextStyle(fontSize: 16, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}