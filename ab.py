from flask import Flask, jsonify
from ultralytics import YOLO
import cv2
import datetime
import time 
import os

app = Flask(__name__)

# === YOLO Setup ===
# IMPORTANT: Update this path to your actual best.pt file location
MODEL_PATH = r"C:\Project\PillMateOG_project\best.pt"
yolo_model = None 

try:
    if os.path.exists(MODEL_PATH):
        yolo_model = YOLO(MODEL_PATH)
        print("✅ YOLO model loaded successfully.")
    else:
        print(f"❌ Model file not found at: {MODEL_PATH}")
except Exception as e:
    print(f"❌ Error loading YOLO model: {e}")


@app.route('/count_pills', methods=['POST'])
def count_pills():
    print(f"\n[{datetime.datetime.now()}] /count_pills called. Activating Live View...")
    
    if yolo_model is None:
        return jsonify({"error": "YOLO model failed to load at server startup. Check MODEL_PATH."}), 500

    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        print("[Camera] Could not open webcam.")
        return jsonify({"error": "Failed to access webcam"}), 500

    frame_to_count = None
    start_time = time.time()
    MAX_LIVE_TIME = 5.0  # Show the live feed for a maximum of 5 seconds

    try:
        # --- Real-Time View Loop (Runs on button click for 5 seconds) ---
        print(f"[Live View] Showing camera feed for {MAX_LIVE_TIME}s. Press 'q' to skip and capture.")
        while (time.time() - start_time) < MAX_LIVE_TIME:
            ret, frame = cap.read()
            if not ret:
                print("[Camera] Failed to read frame.")
                break

            # Run detection on the live frame to show bounding boxes
            results = yolo_model(frame, verbose=False)
            annotated_frame = results[0].plot()

            # Display the annotated frame
            cv2.imshow('Live Pill Detection - Align Pills', annotated_frame)
            frame_to_count = frame.copy() # Store the last good frame

            # Wait 1ms for a key press (or refresh the frame)
            # If 'q' is pressed, break the loop early
            if cv2.waitKey(1) & 0xFF == ord('q'):
                print("[Live View] User pressed 'q'. Capturing now.")
                break

        # --- Capture and Detection ---
        if frame_to_count is None:
             print("[Camera] Could not capture a valid frame during live view.")
             return jsonify({"error": "Failed to capture image during live view"}), 500
        
        # Run final detection on the captured frame
        results = yolo_model(frame_to_count, verbose=False)
        pill_count = len(results[0].boxes)
        
        # Optionally display the final count with bounding box for confirmation
        final_annotated_frame = results[0].plot()
        text = f'COUNT: {pill_count}'
        cv2.putText(final_annotated_frame, text, (10, 40), cv2.FONT_HERSHEY_SIMPLEX, 1.2, (0, 255, 0), 2)
        cv2.imshow('Final Count Result', final_annotated_frame)
        cv2.waitKey(1000) # Show final result for 1 second

        print(f"[YOLO] Detected {pill_count} pills.")
        return jsonify({"pill_count": pill_count})

    except Exception as e:
        print(f"[YOLO ERROR] {e}")
        return jsonify({"error": f"YOLO detection failed: {e}"}), 500

    finally:
        # --- Cleanup ---
        cap.release()
        cv2.destroyAllWindows() # Close all OpenCV windows when done
        print("[Cleanup] Webcam released and windows closed.")

# === Run Server ===
if __name__ == '__main__':
    # ... your server run configuration ...
    app.run(host='0.0.0.0', port=5000, debug=True)