import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';

// --- CONFIGURATION ---
// IMPORTANT: Add YOUR LAPTOP'S CURRENT IP (e.g., 192.168.1.10) to this list.
// The app will try these IPs in order until one connects.
const List<String> SERVER_HOST_OPTIONS = [
  '10.0.2.2',          // Default Android Emulator loopback
  '192.168.1.10',      // <<== REPLACE with your laptop's main IP (e.g., 192.168.1.X)
  '192.168.43.1',      // Common Android Hotspot gateway/server IP
  '192.168.49.1',      // Another common Android/iOS Hotspot gateway IP
  '192.168.0.10',      // Common LAN IP option 
];
const int SERVER_PORT = 5000;
// --- SIMULATED DATA ---
const String MATCHED_MEDICATION_NAME = "Aspirin (Sample)";
const int REQUIRED_DOSAGE = 2; 
// ---------------------

class PatientPillCountScreen extends StatefulWidget {
  const PatientPillCountScreen({super.key});

  @override
  State<PatientPillCountScreen> createState() => _PatientPillCountScreenState();
}

class _PatientPillCountScreenState extends State<PatientPillCountScreen> {
  bool _isProcessing = false;
  String _displayMessage = 'Ready to scan. Required dose: $REQUIRED_DOSAGE pills.';
  String _currentWorkingUrl = ''; // Stores the successful URL for reuse
  int? _pillCount;

  @override
  void initState() {
    super.initState();
    _currentWorkingUrl = _getInitialUrl();
  }

  // Use the last known good URL or start with the first option
  String _getInitialUrl() {
    return 'http://${SERVER_HOST_OPTIONS.first}:$SERVER_PORT';
  }

  // --- Pill Counting Logic (Runs YOLO on the server) ---
  Future<void> _performPillCount() async {
    setState(() {
      _isProcessing = true;
      _displayMessage = 'Attempting connection...';
      _pillCount = null;
    });

    String? successfulUrl;
    
    // 1. Try the last known working URL first (if available)
    if (_currentWorkingUrl.isNotEmpty) {
      if (await _tryConnectAndCount(_currentWorkingUrl)) {
        successfulUrl = _currentWorkingUrl;
      }
    }

    // 2. If the current URL failed (or was empty), cycle through host options
    if (successfulUrl == null) {
      for (final host in SERVER_HOST_OPTIONS) {
        final url = 'http://$host:$SERVER_PORT';
        setState(() {
          _displayMessage = 'Trying $host...';
        });
        if (await _tryConnectAndCount(url)) {
          successfulUrl = url;
          break;
        }
      }
    }

    // 3. Process the result based on the successful connection
    if (successfulUrl != null) {
      // If successful, update the working URL and validate dosage
      _currentWorkingUrl = successfulUrl;
      final result = await _fetchCountAndValidate(successfulUrl);
      setState(() {
        _displayMessage = result;
      });
    } else {
      // If all attempts failed
      setState(() {
        _displayMessage = '❌ Connection Failed. Cannot reach server on any known IP. Check firewall/hotspot.';
      });
    }

    setState(() {
      _isProcessing = false;
    });
  }

  // Helper to attempt connection without validation logic
  Future<bool> _tryConnectAndCount(String url) async {
    try {
      final response = await http.post(
        Uri.parse('$url/count_pills'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 3)); // Short timeout to quickly cycle IPs

      // If the server responds, even with an error code (404/500), the connection is good.
      return response.statusCode != 0; 
    } catch (_) {
      // Connection failed (timeout, refused, etc.)
      return false;
    }
  }

  // Helper to fetch count and perform final validation
  Future<String> _fetchCountAndValidate(String url) async {
    try {
      final response = await http.post(
        Uri.parse('$url/count_pills'),
        headers: {'Content-Type': 'application/json'},
      );

      final data = json.decode(response.body);
      
      if (response.statusCode != 200 || data.containsKey('error')) {
        return 'Server Error: ${data['error'] ?? 'HTTP ${response.statusCode}'}';
      }
      
      int count = data['pill_count'] ?? 0;
      _pillCount = count;
      return _validateDosage(count);
      
    } catch (e) {
      return '❌ Connection lost: Try re-scanning.';
    }
  }

  // --- Dosage Validation Function (The Cross-Check Logic) ---
  String _validateDosage(int actualCount) {
    if (actualCount == REQUIRED_DOSAGE) {
      return '🟢 SUCCESS: Counted $actualCount pills. Dosage is CORRECT.';
    } else if (actualCount < REQUIRED_DOSAGE) {
      int difference = REQUIRED_DOSAGE - actualCount;
      return '⚠ UNDERDOSE: Counted $actualCount pills. Need $difference more.';
    } else {
      int difference = actualCount - REQUIRED_DOSAGE;
      return '❌ OVERDOSE ALERT: Counted $actualCount pills. You have $difference too many.';
    }
  }

  // --- UI and Build Method (Modified to use the dynamic URL) ---
  Widget _buildStatusContainer(bool isProcessing, String message) {
    // ... (unchanged styling logic based on message content) ...
    Color bgColor = isProcessing ? Colors.orange.shade50 : Colors.white.withOpacity(0.95);
    Color textColor = isProcessing ? Colors.orange.shade800 : Colors.blueGrey.shade700;
    
    if (message.contains('🟢')) {
        bgColor = Colors.green.shade50;
        textColor = Colors.green.shade800;
    } else if (message.contains('❌') || message.contains('Error')) {
        bgColor = Colors.red.shade50;
        textColor = Colors.red.shade800;
    } else if (message.contains('⚠')) {
        bgColor = Colors.yellow.shade50;
        textColor = Colors.orange.shade800;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          if (_currentWorkingUrl.isNotEmpty) 
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                'Connected via: $_currentWorkingUrl',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: textColor.withOpacity(0.6),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ... (rest of the build method is similar, calling _buildStatusContainer) ...
    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Dosage Validator: ${MATCHED_MEDICATION_NAME}',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Required Dosage: ${REQUIRED_DOSAGE} Pills',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),

              _buildStatusContainer(_isProcessing, _displayMessage),
              
              const SizedBox(height: 50),

              // --- PILL COUNT BUTTON ---
              GestureDetector(
                onTap: _isProcessing ? null : _performPillCount,
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: _isProcessing 
                      ? const Color(0xFF6366F1).withOpacity(0.7) 
                      : const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_isProcessing)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      else
                        const Icon(Icons.camera_alt, color: Colors.white, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        _isProcessing ? 'Counting...' : 'Scan & Validate Dosage',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
