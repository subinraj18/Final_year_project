import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart'; // For Inter font
import 'package:firebase_auth/firebase_auth.dart'; // Direct Firebase Auth import
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:pill_project/UI/DailyMedicationTrackerScreen.dart';
import 'package:pill_project/UI/add_patient.dart';
import 'package:pill_project/UI/patient_details.dart';
import 'package:pill_project/authentication/getstarted.dart';

import 'history.dart'; // To view/manage individual patient

class CaretakerDashboardScreen extends StatefulWidget {
  const CaretakerDashboardScreen({super.key});

  @override
  State<CaretakerDashboardScreen> createState() => _CaretakerDashboardScreenState();
}

class _CaretakerDashboardScreenState extends State<CaretakerDashboardScreen> {
  String? _currentCaretakerId; 
  bool _isLoadingCaretakerId = true; 

  @override
  void initState() {
    super.initState();
    _fetchCaretakerId();
    _setupFcmForCaretaker(); // <-- ADD THIS LINE
  }

  Future<void> _fetchCaretakerId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (userDoc.exists && userDoc.data()!.containsKey('caretaker_id')) {
          setState(() {
            _currentCaretakerId = userDoc.data()!['caretaker_id'];
            _isLoadingCaretakerId = false;
          });
        } else {
          setState(() {
            _currentCaretakerId = 'N/A (ID not found)';
            _isLoadingCaretakerId = false;
          });
        }
      } catch (e) {
        debugPrint('Error fetching caretaker ID: $e');
        setState(() {
          _currentCaretakerId = 'Error loading ID';
          _isLoadingCaretakerId = false;
        });
      }
    } else {
      setState(() {
        _currentCaretakerId = 'Not logged in';
        _isLoadingCaretakerId = false;
      });
    }
  }

  // Function to calculate daily medication count for a patient
  Future<int> _getPatientDailyMedCount(String patientId) async {
    int totalCount = 0;
    try {
      final medicationSnapshot = await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .collection('medications')
          .get();

      for (var doc in medicationSnapshot.docs) {
        final medData = doc.data();
        final schedule = List<String>.from(medData['schedule'] ?? []);
        totalCount += schedule.length;
      }
    } catch (e) {
      debugPrint('Error getting daily med count for $patientId: $e');
    }
    return totalCount;
  }

  @override
  Widget build(BuildContext context) {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    if (currentUser == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const WelcomeScreen()),
              (Route<dynamic> route) => false,
        );
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final caretakerUid = currentUser.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      extendBodyBehindAppBar: true, // Extend background behind AppBar
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
    
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.history_rounded, color: Colors.white),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const HistoryPage()),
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
              horizontal: isTablet ? screenWidth * 0.15 : 24.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: screenHeight * 0.08),

                // Minimal Heading
                Text(
                  'Welcome, ${currentUser.email ?? 'Caretaker'}!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isTablet ? 20 : 24,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),

                const SizedBox(height: 8),

_isLoadingCaretakerId
    ? const Center(child: CircularProgressIndicator(color: Colors.white))
    : Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              'Your Caretaker ID: ${_currentCaretakerId ?? 'N/A'}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isTablet ? 16 : 20,
                color: Colors.white,
                fontFamily: GoogleFonts.inter().fontFamily,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_currentCaretakerId != null) // Show copy button only if ID exists
            IconButton(
              icon: const Icon(Icons.copy, color: Colors.white),
              tooltip: 'Copy to clipboard',
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: _currentCaretakerId!),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Caretaker ID copied to clipboard!'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
                SizedBox(height: screenHeight * 0.06),

                // Patients Title
                Text(
                  'Your Patients:',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),

                const SizedBox(height: 12),

                // Patient List
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('patients')
                      .where('caretaker_uid', isEqualTo: caretakerUid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Colors.white));
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Error: ${snapshot.error}',
                          style: TextStyle(
                            fontSize: isTablet ? 16 : 14,
                            color: Colors.white,
                            fontFamily: GoogleFonts.inter().fontFamily,
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Text(
                          'No patients added yet. Click the "+" button to add one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isTablet ? 16 : 14,
                            color: Colors.white.withOpacity(0.8),
                            fontFamily: GoogleFonts.inter().fontFamily,
                          ),
                        ),
                      );
                    }

                    final patients = snapshot.data!.docs;

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: patients.length,
                      itemBuilder: (context, index) {
                        final patientDoc = patients[index];
                        final patientData = patientDoc.data() as Map<String, dynamic>;
                        final patientId = patientDoc.id;
                        final patientName = patientData['name'] ?? 'Unknown Patient';

                        return GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => PatientDetailScreen(
                                  patientId: patientId,
                                  patientName: patientName,
                                  caretakerUid: caretakerUid,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            height: isTablet ? 100 : 85,
                            margin: const EdgeInsets.symmetric(vertical: 8),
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
                                  // Icon
                                  Container(
                                    height: isTablet ? 55 : 50,
                                    width: isTablet ? 55 : 50,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366F1).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Icon(
                                      Icons.person,
                                      size: 26,
                                      color: Color(0xFF6366F1),
                                    ),
                                  ),

                                  SizedBox(width: isTablet ? 16 : 14),

                                  // Text Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          patientName,
                                          style: TextStyle(
                                            fontSize: isTablet ? 18 : 16,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF1F2937),
                                            fontFamily: GoogleFonts.inter().fontFamily,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        FutureBuilder<int>(
                                          future: _getPatientDailyMedCount(patientId),
                                          builder: (context, countSnapshot) {
                                            if (countSnapshot.connectionState == ConnectionState.waiting) {
                                              return Text(
                                                'Loading daily med count...',
                                                style: TextStyle(
                                                  fontSize: isTablet ? 14 : 13,
                                                  fontWeight: FontWeight.w400,
                                                  color: const Color(0xFF6B7280),
                                                  fontFamily: GoogleFonts.inter().fontFamily,
                                                ),
                                              );
                                            }
                                            if (countSnapshot.hasError) {
                                              return Text(
                                                'Error loading count',
                                                style: TextStyle(
                                                  fontSize: isTablet ? 14 : 13,
                                                  fontWeight: FontWeight.w400,
                                                  color: const Color(0xFF6B7280),
                                                  fontFamily: GoogleFonts.inter().fontFamily,
                                                ),
                                              );
                                            }
                                            final dailyCount = countSnapshot.data ?? 0;
                                            return Text(
                                              'Medications Daily: $dailyCount times',
                                              style: TextStyle(
                                                fontSize: isTablet ? 14 : 13,
                                                fontWeight: FontWeight.w400,
                                                color: const Color(0xFF6B7280),
                                                fontFamily: GoogleFonts.inter().fontFamily,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Arrow Icon
                                  Container(
                                    height: isTablet ? 36 : 32,
                                    width: isTablet ? 36 : 32,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366F1).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: Color(0xFF6366F1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),

                SizedBox(height: screenHeight * 0.04),

                // Action Buttons
                _buildActionButton(
                  context: context,
                  title: 'Add New Patient',
                  icon: Icons.person_add,
                  backgroundColor: const Color(0xFF6366F1),
                  iconColor: Colors.white,
                  textColor: Colors.white,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const AddPatientScreen()),
                    );
                  },
                  isTablet: isTablet,
                  isPrimary: true,
                ),
SizedBox(height: isTablet ? 16 : 12),

// Daily Tracker Button
_buildActionButton(
  context: context,
  title: 'Daily Medication Tracker',
  icon: Icons.calendar_today_rounded,
  backgroundColor: const Color(0xFF10B981), // Green color
  iconColor: Colors.white,
  textColor: Colors.white,
  onTap: () {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const CaretakerDailyTrackerScreen(),
      ),
    );
  },
  isTablet: isTablet,
  isPrimary: true,
),
                SizedBox(height: isTablet ? 16 : 12),

        _buildActionButton(
  context: context,
  title: 'Logout',
  icon: Icons.logout,
  backgroundColor: Colors.white.withOpacity(0.95),
  iconColor: const Color(0xFF6366F1),
  textColor: const Color.fromARGB(255, 0, 0, 0),
  onTap: () async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Confirm Logout"),
          content: const Text("Are you sure you want to logout?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false), // Cancel
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 243, 64, 64), // match theme
              ),
              onPressed: () => Navigator.of(context).pop(true), // Confirm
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
  },
  isTablet: isTablet,
  isPrimary: false,
),


                SizedBox(height: screenHeight * 0.04),

                // Footer
                Text(
                  'Your health, our priority',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isTablet ? 16 : 14,
                    color: Colors.white.withOpacity(0.8),
                    fontFamily: GoogleFonts.inter().fontFamily,
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Color backgroundColor,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
    required bool isTablet,
    required bool isPrimary,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: isTablet ? 100 : 85,
        decoration: BoxDecoration(
          color: backgroundColor,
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
              // Icon Container
              Container(
                height: isTablet ? 55 : 50,
                width: isTablet ? 55 : 50,
                decoration: BoxDecoration(
                  color: isPrimary
                      ? Colors.white.withOpacity(0.2)
                      : const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  size: isTablet ? 28 : 26,
                  color: iconColor,
                ),
              ),

              SizedBox(width: isTablet ? 16 : 14),

              // Text Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: isTablet ? 18 : 16,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                        fontFamily: GoogleFonts.inter().fontFamily,
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow Icon
              Container(
                height: isTablet ? 36 : 32,
                width: isTablet ? 36 : 32,
                decoration: BoxDecoration(
                  color: isPrimary
                      ? Colors.white.withOpacity(0.2)
                      : const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: isTablet ? 18 : 16,
                  color: iconColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _setupFcmForCaretaker() async {
    // 1. Get the Firebase Messaging instance
    final fcm = FirebaseMessaging.instance;

    // 2. Request permission from the user to show notifications
    await fcm.requestPermission();

    // 3. Get the unique FCM token for this device
    final token = await fcm.getToken();

    if (token != null) {
      print("FCM Token: $token"); // For debugging
      // 4. Save the token to the current caretaker's document in Firestore
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({'fcmToken': token}, SetOptions(merge: true)); // Use set with merge to be safe
        print("FCM token saved to Firestore.");
      }
    }

    // 5. (Optional but recommended) Listen for token refreshes and save the new one
    fcm.onTokenRefresh.listen((newToken) async {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({'fcmToken': newToken}, SetOptions(merge: true));
        print("FCM token was refreshed and saved.");
      }
    });
  }
