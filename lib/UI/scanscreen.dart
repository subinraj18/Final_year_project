import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

// --- CONFIGURATION ---
const String GEMINI_API_KEY = "AIzaSyCJCA133OFPKvNKz81s4j5yzlY5Sk7wH5M"; 
const String MATCHED_MEDICATION_NAME = "Aspirin (Sample)";
const int REQUIRED_DOSAGE = 2; 

// Global variable to store camera descriptions
List<CameraDescription> cameras = [];

class PatientPillCountScreen extends StatefulWidget {
  const PatientPillCountScreen({super.key});

  @override
  State<PatientPillCountScreen> createState() => _PatientPillCountScreenState();
}

class _PatientPillCountScreenState extends State<PatientPillCountScreen> {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  bool _isCountingDown = false;
  String _displayMessage = 'Ready. Tap "Start Scan" to begin.';
  XFile? _capturedImage;
  late final GenerativeModel _model;
  Timer? _scanTimer;
  int _countdown = 3;

  @override
  void initState() {
    super.initState();
    _initGemini();
    _initializeCamera();
  }

  void _initGemini() {
    // We use the flash-latest model as it is fast and free-tier friendly
    _model = GenerativeModel(
      model: 'gemini-flash-latest',
      apiKey: GEMINI_API_KEY,
    );
  }

  Future<void> _initializeCamera() async {
    try {
      if (cameras.isEmpty) {
        cameras = await availableCameras();
      }
      
      if (cameras.isNotEmpty) {
        final backCamera = cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        );

        _cameraController = CameraController(
          backCamera, 
          ResolutionPreset.medium, 
          enableAudio: false,
        );

        await _cameraController!.initialize();
        if (mounted) {
          setState(() => _isCameraInitialized = true);
        }
      } else {
        setState(() => _displayMessage = "No camera found on device.");
      }
    } catch (e) {
      setState(() => _displayMessage = "Camera Error: $e");
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _scanTimer?.cancel();
    super.dispose();
  }

  // --- LOGIC: Start 3 Second Timer & Capture ---
  void _startAutoCapture() {
    setState(() {
      _isCountingDown = true;
      _displayMessage = "Hold steady...";
      _countdown = 3;
      _capturedImage = null; 
    });

    _scanTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_countdown > 1) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
        await _captureAndAnalyze();
      }
    });
  }

  Future<void> _captureAndAnalyze() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      setState(() {
        _isCountingDown = false;
        _isProcessing = true;
        _displayMessage = "Capturing...";
      });

      // 1. Capture the Frame
      final XFile image = await _cameraController!.takePicture();
      
      setState(() {
        _capturedImage = image;
        _displayMessage = "Analyzing...";
      });

      // 2. Send to Gemini
      await _analyzeImage(File(image.path));

    } catch (e) {
      setState(() {
        _isProcessing = false;
        _displayMessage = "Capture Failed: $e";
      });
    }
  }

  Future<void> _analyzeImage(File imageFile) async {
    try {
      final imageBytes = await imageFile.readAsBytes();

      // --- UPDATED PROMPT FOR COLOR/SHAPE OR "Not Detected" ---
      final prompt = TextPart(
        """
        Analyze this image strictly. Return a JSON object with these fields:
        
        1. 'is_pill' (boolean): True if ANY pill/capsule/tablet is visible. False otherwise.
        2. 'count' (integer): The exact number of pills.
        3. 'description' (string): 
           - IF pills are found: Describe ONLY the Color and Shape (e.g., "White Round", "Blue Oval").
           - IF NO pills are found: Return exactly the string "Pill not detected".

        Return ONLY the JSON. No markdown.
        """
      );

      final imagePart = DataPart('image/jpeg', imageBytes);

      final response = await _model.generateContent([
        Content.multi([prompt, imagePart])
      ]);

      if (response.text != null) {
        _processGeminiResponse(response.text!);
      } else {
        throw Exception("Empty response from AI");
      }

    } catch (e) {
      setState(() {
        _isProcessing = false;
        _displayMessage = '❌ Error: ${e.toString()}';
      });
    }
  }

  void _processGeminiResponse(String responseText) {
    try {
      String cleanJson = responseText.replaceAll('```json', '').replaceAll('```', '').trim();
      final data = jsonDecode(cleanJson);
      
      bool isPill = data['is_pill'] ?? false;
      int count = data['count'] ?? 0;
      String description = data['description'] ?? '';

      setState(() {
        _isProcessing = false;
        
        if (!isPill) {
          // STRICT REQUIREMENT: Only show this specific message
          _displayMessage = "Pill not detected";
        } else {
          // Show Color/Shape + Validation Message
          String visualInfo = "Identified: $description"; 
          _displayMessage = "$visualInfo\n${_validateDosage(count)}";
        }
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _displayMessage = '❌ Failed to parse AI response.';
      });
    }
  }

  String _validateDosage(int actualCount) {
    if (actualCount == REQUIRED_DOSAGE) {
      return '🟢 CORRECT DOSAGE: $actualCount pills.';
    } else if (actualCount < REQUIRED_DOSAGE) {
      int diff = REQUIRED_DOSAGE - actualCount;
      return '⚠ UNDERDOSE: Counted $actualCount. Need $diff more.';
    } else {
      int diff = actualCount - REQUIRED_DOSAGE;
      return '❌ OVERDOSE: Counted $actualCount. Remove $diff.';
    }
  }

  // --- UI WIDGETS ---
  Widget _buildCameraPreview() {
    if (!_isCameraInitialized || _cameraController == null) {
      return Container(
        color: Colors.black,
        child: const Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    
    if (_capturedImage != null && !_isProcessing && !_isCountingDown) {
      return Image.file(File(_capturedImage!.path), fit: BoxFit.cover);
    }

    return CameraPreview(_cameraController!);
  }

  Widget _buildStatusContainer(bool isProcessing, String message) {
    Color bgColor = isProcessing ? Colors.orange.shade50 : Colors.white.withOpacity(0.95);
    Color textColor = isProcessing ? Colors.orange.shade800 : Colors.blueGrey.shade700;
    
    // Custom colors for Success/Fail states
    if (message.contains('CORRECT')) {
        bgColor = Colors.green.shade50;
        textColor = Colors.green.shade800;
    } else if (message.contains('OVERDOSE') || message == "Pill not detected") {
        bgColor = Colors.red.shade50;
        textColor = Colors.red.shade800;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4)),
        ],
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: textColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB8B5FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Dosage Validator', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
               Text('Required: $REQUIRED_DOSAGE Pills', textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
               const SizedBox(height: 20),

               // --- CAMERA VIEW ---
               Expanded(
                 child: ClipRRect(
                   borderRadius: BorderRadius.circular(20),
                   child: Stack(
                     alignment: Alignment.center,
                     fit: StackFit.expand,
                     children: [
                       _buildCameraPreview(),
                       
                       if (_isCountingDown)
                         Container(
                           color: Colors.black45,
                           child: Center(
                             child: Text(
                               '$_countdown',
                               style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: Colors.white),
                             ),
                           ),
                         ),
                         
                       if (_isProcessing)
                         Container(
                           color: Colors.black45,
                           child: const Center(child: CircularProgressIndicator(color: Colors.white)),
                         ),
                     ],
                   ),
                 ),
               ),
               
               const SizedBox(height: 20),
               _buildStatusContainer(_isProcessing || _isCountingDown, _displayMessage),
               const SizedBox(height: 20),

               // --- ACTION BUTTON ---
               GestureDetector(
                onTap: (_isProcessing || _isCountingDown) ? null : _startAutoCapture,
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: (_isProcessing || _isCountingDown) ? Colors.grey : const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.videocam, color: Colors.white, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        _isCountingDown ? 'Scanning...' : 'Start Video Scan',
                        style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}