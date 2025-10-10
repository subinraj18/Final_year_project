from flask import Flask, request, jsonify
from google.cloud import vision
from google.oauth2 import service_account
from ultralytics import YOLO
import base64
import requests
import json
import re
import os
import cv2
import datetime
import time  # <- Added for delay

app = Flask(__name__)

# === Credentials & API Setup ===
key_path = "C:/Users/cg63k/OneDrive/Desktop/vision and gemini/hackathon-464213-c806b54f1d0e.json"
credentials = service_account.Credentials.from_service_account_file(key_path)
client = vision.ImageAnnotatorClient(credentials=credentials)
GEMINI_API_KEY = 'AIzaSyDcdL45puShBS-nI8nIUUjvmClKS-b950o'

# === YOLO Setup ===
yolo_model = YOLO("C:/Users/cg63k/OneDrive/Desktop/vision and gemini/best.pt")

# === Gemini API Call ===
def call_gemini_api(base64_image):
    print(f"[{datetime.datetime.now()}] Sending image to Gemini API...")
    gemini_url = 'https://generativelanguage.googleapis.com/v1/models/gemini-1.5-flash:generateContent'
    headers = {'Content-Type': 'application/json'}
    payload = {
        "contents": [{
            "parts": [
                {"text": "From this medicine label image, extract only the common names or generic names (e.g. brand name and active ingredient). Return ONLY a valid JSON array of strings, with no extra text or explanation. Example output: [\"Dolo-650\", \"Paracetamol\"]. Do not add * or - or markdown symbols. The output must be a valid JSON array."},
                {"inline_data": {
                    "mime_type": "image/jpeg",
                    "data": base64_image
                }}
            ]
        }]
    }

    try:
        response = requests.post(f"{gemini_url}?key={GEMINI_API_KEY}", json=payload, headers=headers)
        print(f"[Gemini] Status: {response.status_code}")
        return response.json()
    except Exception as e:
        print("[Gemini] ERROR:", e)
        return {"error": str(e)}

def extract_json_list(gemini_response):
    try:
        raw_text = gemini_response['candidates'][0]['content']['parts'][0]['text']
        clean_text = re.sub(r"```json|```", "", raw_text).strip()
        print(f"[Gemini Raw Output] {clean_text}")
        return json.loads(clean_text), None
    except Exception as e:
        print("[Gemini Parsing] ERROR:", e)
        return [], f"Gemini parsing failed: {e}"

# === Endpoint: Medicine Label Detection ===
@app.route('/check_medicine', methods=['POST'])
def check_medicine():
    print(f"\n[{datetime.datetime.now()}] /check_medicine called")

    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        print("[Camera] Could not open webcam.")
        return jsonify({"error": "Failed to access webcam"}), 500

    print("[Camera] Waiting 3 seconds before capture...")
    time.sleep(3)

    ret, frame = cap.read()
    cap.release()

    if not ret:
        print("[Camera] Failed to capture frame.")
        return jsonify({"error": "Failed to capture image"}), 500

    temp_path = "temp_medicine.jpg"
    cv2.imwrite(temp_path, frame)

    with open(temp_path, "rb") as img_file:
        content = img_file.read()
        base64_image = base64.b64encode(content).decode('utf-8')
    os.remove(temp_path)

    print("[Vision] Sending image to Google Cloud Vision API...")
    image = vision.Image(content=content)
    response = client.text_detection(image=image)
    texts = response.text_annotations

    result = {
        "label_detected": False,
        "ocr_text": "",
        "word_count": 0,
        "gemini_common_names": []
    }

    if texts:
        full_text = texts[0].description
        word_count = len(full_text.split())
        result.update({
            "label_detected": True,
            "ocr_text": full_text,
            "word_count": word_count
        })
        print(f"[Vision OCR] Detected Text: {full_text}")
        print(f"[Vision OCR] Word Count: {word_count}")

        if word_count > 10:
            gemini_response = call_gemini_api(base64_image)
            if "error" in gemini_response:
                result["error"] = gemini_response["error"]
            else:
                names, err = extract_json_list(gemini_response)
                if err:
                    result["error"] = err
                else:
                    result["gemini_common_names"] = names
                    print(f"[Gemini Names] {names}")
        else:
            result["error"] = "Too little text for Gemini analysis"
    else:
        result["error"] = "No text found in image"

    print(f"[check_medicine] Final Result: {result}")
    return jsonify(result)

# === Endpoint: Pill Count Detection ===
@app.route('/count_pills', methods=['POST'])
def count_pills():
    print(f"\n[{datetime.datetime.now()}] /count_pills called")

    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        print("[Camera] Could not open webcam for YOLO.")
        return jsonify({"error": "Failed to access webcam"}), 500

    print("[Camera] Waiting 3 seconds before YOLO capture...")
    time.sleep(3)

    ret, frame = cap.read()
    cap.release()

    if not ret:
        print("[YOLO] Failed to capture image.")
        return jsonify({"error": "Failed to capture image"}), 500

    try:
        results = yolo_model(frame)
        pill_count = len(results[0].boxes)
        print(f"[YOLO] Detected {pill_count} pills.")
        return jsonify({"pill_count": pill_count})
    except Exception as e:
        print("[YOLO ERROR]", e)
        return jsonify({"error": f"YOLO detection failed: {e}"}), 500

# === Run Server ===
if __name__ == '__main__':
    print("[Server] Flask app starting on http://0.0.0.0:5000")
    app.run(debug=True, host='0.0.0.0', port=5000)
