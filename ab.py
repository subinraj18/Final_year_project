import os
import time
import datetime
import cv2
import numpy as np
from flask import Flask, jsonify, request
from ultralytics import YOLO
import tensorflow as tf # Used for TFLite Interpreter

app = Flask(__name__)

# ==========================================
# 1. SETUP & MODEL LOADING
# ==========================================
YOLO_PATH = r"C:\Project\PillMateOG_project\best.pt"
TFLITE_PATH = "model_unquant.tflite"  # <--- NEW FILE
LABELS_PATH = "labels.txt"     

yolo_model = None
interpreter = None
input_details = None
output_details = None
class_names = []

# --- Load YOLO ---
try:
    if os.path.exists(YOLO_PATH):
        yolo_model = YOLO(YOLO_PATH)
        print("✅ YOLO model loaded successfully.")
    else:
        print(f"❌ YOLO file not found at: {YOLO_PATH}")
except Exception as e:
    print(f"❌ Error loading YOLO: {e}")

# --- Load TFLite Classifier ---
try:
    if os.path.exists(TFLITE_PATH):
        # Load the TFLite model and allocate tensors.
        interpreter = tf.lite.Interpreter(model_path=TFLITE_PATH)
        interpreter.allocate_tensors()

        # Get input and output tensors.
        input_details = interpreter.get_input_details()
        output_details = interpreter.get_output_details()

        # Load Labels
        if os.path.exists(LABELS_PATH):
            with open(LABELS_PATH, "r") as f:
                class_names = [line.strip() for line in f.readlines()]
            print("✅ TFLite Classification model loaded successfully.")
        else:
            print(f"❌ Labels file not found at: {LABELS_PATH}")
    else:
        print(f"❌ TFLite file not found at: {TFLITE_PATH}")
except Exception as e:
    print(f"❌ Error loading TFLite model: {e}")


# ==========================================
# 2. HELPER FUNCTION: Classify One Pill
# ==========================================
def identify_pill_crop(crop_img):
    """
    Resizes crop to 224x224, normalizes, and predicts using TFLite.
    """
    if interpreter is None:
        return "Unknown", 0.0

    try:
        # 1. Resize to 224x224 (Standard for Teachable Machine)
        img = cv2.resize(crop_img, (224, 224), interpolation=cv2.INTER_AREA)
        
        # 2. Convert to Float32 and Normalize (0 to 1)
        # Teachable Machine TFLite (Floating Point) expects 0.0 - 1.0
        img_array = np.asarray(img, dtype=np.float32).reshape(1, 224, 224, 3)
        img_array = (img_array / 127.5) - 1

        # 3. Set Input Tensor
        interpreter.set_tensor(input_details[0]['index'], img_array)

        # 4. Run Inference
        interpreter.invoke()

        # 5. Get Output Tensor
        output_data = interpreter.get_tensor(output_details[0]['index'])
        prediction = output_data[0]
        
        # 6. Find Best Match
        index = np.argmax(prediction)
        confidence = float(prediction[index])
        
        # Clean label (removes "0 ", "1 " prefix if present)
        if index < len(class_names):
            raw_label = class_names[index]
            clean_label = raw_label[2:].strip() if len(raw_label) > 2 and raw_label[0].isdigit() else raw_label
            return clean_label, confidence
        else:
            return "Unknown", 0.0
            
    except Exception as e:
        print(f"Classification error: {e}")
        return "Error", 0.0


# ==========================================
# 3. MAIN ROUTE (Unchanged Logic)
# ==========================================
@app.route('/scan_medication', methods=['POST'])
def scan_medication():
    print(f"\n[{datetime.datetime.now()}] /scan_medication called.")
    
    if yolo_model is None:
        return jsonify({"error": "YOLO model not loaded."}), 500

    req_data = request.get_json(silent=True) or {}
    expected_med = req_data.get('expected_medication', '').lower()
    print(f"🎯 Expected Medication: {expected_med if expected_med else 'None specified'}")

    cap = cv2.VideoCapture(1)
    if not cap.isOpened():
        return jsonify({"error": "Failed to access webcam"}), 500

    frame_to_process = None
    start_time = time.time()
    MAX_LIVE_TIME = 5.0 

    try:
        # Phase A: Live View
        print(f"[Live View] Showing feed for {MAX_LIVE_TIME}s...")
        while (time.time() - start_time) < MAX_LIVE_TIME:
            ret, frame = cap.read()
            if not ret: break

            results = yolo_model(frame, verbose=False, conf=0.4)
            annotated_frame = results[0].plot()

            cv2.imshow('Align Pills Now', annotated_frame)
            frame_to_process = frame.copy()

            if cv2.waitKey(1) & 0xFF == ord('q'):
                break

        # Phase B: Capture & Process
        if frame_to_process is None:
            return jsonify({"error": "No frame captured"}), 500
        
        results = yolo_model(frame_to_process, verbose=False, conf=0.4)
        
        detections_list = []
        total_count = 0
        correct_count = 0

        for result in results:
            for box in result.boxes:
                total_count += 1
                
                # Get Coords
                x1, y1, x2, y2 = map(int, box.xyxy[0])
                h, w, _ = frame_to_process.shape
                x1, y1 = max(0, x1), max(0, y1)
                x2, y2 = min(w, x2), min(h, y2)
                
                # Crop & Classify
                pill_crop = frame_to_process[y1:y2, x1:x2]
                detected_name, confidence = identify_pill_crop(pill_crop)
                
                # Check Match
                is_correct = (expected_med in detected_name.lower()) if expected_med else True
                
                if is_correct:
                    correct_count += 1
                
                # Visuals
                color = (0, 255, 0) if is_correct else (0, 0, 255)
                cv2.rectangle(frame_to_process, (x1, y1), (x2, y2), color, 2)
                cv2.putText(frame_to_process, f"{detected_name} ({confidence:.2f})", 
                           (x1, y1-10), cv2.FONT_HERSHEY_SIMPLEX, 0.5, color, 2)

                detections_list.append({
                    "id": total_count,
                    "name": detected_name,
                    "confidence": f"{confidence:.2f}",
                    "match": is_correct
                })

        # Phase C: Show Result
        cv2.imshow('Final Analysis', frame_to_process)
        cv2.waitKey(2000) 
        
        status = "success"
        if total_count == 0:
            status = "failed"
        elif correct_count < total_count:
            status = "warning"

        response = {
            "status": status,
            "total_count": total_count,
            "correct_count": correct_count,
            "details": detections_list
        }
        
        print(f"✅ Result: {response}")
        return jsonify(response)

    except Exception as e:
        print(f"❌ Error during scan: {e}")
        return jsonify({"error": str(e)}), 500

    finally:
        cap.release()
        cv2.destroyAllWindows()


if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=True)