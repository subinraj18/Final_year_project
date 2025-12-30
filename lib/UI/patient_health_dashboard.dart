import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'add_medical_report.dart';

class HealthDashboardScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const HealthDashboardScreen({super.key, required this.patientId, required this.patientName});

  @override
  State<HealthDashboardScreen> createState() => _HealthDashboardScreenState();
}

class _HealthDashboardScreenState extends State<HealthDashboardScreen> {
  String _selectedChartType = 'Blood Pressure';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('${widget.patientName}\'s Health', style: GoogleFonts.poppins(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle, color: Color(0xFF6366F1), size: 30),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AddMedicalReportScreen(patientId: widget.patientId)),
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Chart Type Selector
            Container(
              height: 50,
              margin: const EdgeInsets.symmetric(vertical: 16),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: ['Blood Pressure', 'Blood Sugar', 'Weight', 'Heart Rate'].map((type) {
                  final isSelected = _selectedChartType == type;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedChartType = type),
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF6366F1) : Colors.white,
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: isSelected ? Colors.transparent : Colors.grey.shade300),
                      ),
                      child: Center(
                        child: Text(
                          type,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            // 2. Chart Area (With Error Handling)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(20),
              height: 300,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 10)],
              ),
              child: _buildChartStream(),
            ),

            const SizedBox(height: 24),

            // 3. History List Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Detailed History', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 10),
            
            // 4. History List
            _buildHistoryList(),
          ],
        ),
      ),
    );
  }

  Widget _buildChartStream() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medical_reports')
          .where('test_type', isEqualTo: _selectedChartType)
          .orderBy('date', descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // *** THIS IS WHERE YOU SEE THE LINK TO FIX THE INDEX ***
          return Center(child: Text("⚠️ Error: ${snapshot.error}", textAlign: TextAlign.center, style: TextStyle(color: Colors.red)));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(child: Text('No $_selectedChartType data yet.', style: GoogleFonts.inter(color: Colors.grey)));
        }

        List<FlSpot> spots1 = [];
        List<FlSpot> spots2 = [];

        for (int i = 0; i < docs.length; i++) {
          final data = docs[i].data() as Map<String, dynamic>;
          if (data['values'] != null) {
            final val1 = (data['values']['value1'] as num?)?.toDouble() ?? 0.0;
            spots1.add(FlSpot(i.toDouble(), val1));

            if (data['values']['value2'] != null) {
              final val2 = (data['values']['value2'] as num).toDouble();
              spots2.add(FlSpot(i.toDouble(), val2));
            }
          }
        }

        return LineChart(
          LineChartData(
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            titlesData: const FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
              bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: spots1,
                isCurved: true,
                color: const Color(0xFF6366F1),
                barWidth: 3,
                dotData: const FlDotData(show: true),
              ),
              if (spots2.isNotEmpty)
                LineChartBarData(
                  spots: spots2,
                  isCurved: true,
                  color: Colors.redAccent,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistoryList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(widget.patientId)
          .collection('medical_reports')
          .where('test_type', isEqualTo: _selectedChartType)
          .orderBy('date', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final data = snapshot.data!.docs[index].data() as Map<String, dynamic>;
            final date = (data['date'] as Timestamp).toDate();
            final val1 = data['values']['value1'];
            final val2 = data['values']['value2'];

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.analytics, color: Color(0xFF6366F1)),
                ),
                title: Text(DateFormat('MMM dd, yyyy').format(date), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(data['notes'] ?? 'No notes'),
                trailing: Text(
                  val2 != null ? '$val1 / $val2' : '$val1',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                ),
              ),
            );
          },
        );
      },
    );
  }
}