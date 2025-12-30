const {onDocumentUpdated, onDocumentCreated} =
  require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {setGlobalOptions} = require("firebase-functions/v2");
const {log, error} = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();

// Set the region for all functions to match your Firestore database
setGlobalOptions({region: "asia-south1"});

/**
 * A helper function to get the caretaker's FCM token from a patient ID.
 * @param {string} patientId The ID of the patient document.
 * @return {Promise<{token: string|null, uid: string|null}>} The caretaker's
 * FCM token and UID or null.
 */
async function getCaretakerInfo(patientId) {
  const patientDoc = await admin.firestore()
      .collection("patients").doc(patientId).get();
  if (!patientDoc.exists) {
    error(`Patient document not found: ${patientId}`);
    return {token: null, uid: null};
  }

  const patientData = patientDoc.data();
  const caretakerUid = patientData.caretaker_uid;
  if (!caretakerUid) {
    error(`No caretaker_uid found for patient: ${patientId}`);
    return {token: null, uid: null};
  }

  const caretakerDoc = await admin.firestore()
      .collection("users").doc(caretakerUid).get();
  if (!caretakerDoc.exists) {
    error(`Caretaker document not found: ${caretakerUid}`);
    return {token: null, uid: null};
  }

  const caretakerToken = caretakerDoc.data().fcmToken;
  if (!caretakerToken) {
    log(`Caretaker ${caretakerUid} does not have an FCM token.`);
    return {token: null, uid: caretakerUid};
  }

  return {token: caretakerToken, uid: caretakerUid};
}

/**
 * 1. SUCCESS: Triggers when a dose is successfully confirmed.
 */
exports.sendDoseConfirmation = onDocumentUpdated(
    "patients/{patientId}/medications/{medicationId}",
    async (event) => {
      try {
        const beforeData = event.data.before.data();
        const afterData = event.data.after.data();

        const lastTakenChanged = beforeData.last_taken === false &&
                                 afterData.last_taken === true;

        if (lastTakenChanged) {
          const medicationId = event.params.medicationId;
          log(`Dose confirmed for medication: ${medicationId}`);

          const {token: caretakerToken, uid: caretakerUid} =
            await getCaretakerInfo(event.params.patientId);

          if (caretakerToken) {
            const patientDoc = await event.data.after.ref.parent.parent.get();
            const patientName = patientDoc.data().name;

            const message = {
              notification: {
                title: "Dose Confirmation ✅",
                body: `${patientName} has just taken their dose of ` +
                      `${afterData.name}.`,
              },
              data: {
                type: "dose_confirmation",
                patientId: event.params.patientId,
                medicationId: medicationId,
                patientName: patientName,
                medicationName: afterData.name,
                timestamp: new Date().toISOString(),
              },
              token: caretakerToken,
              android: {
                priority: "high",
                notification: {
                  sound: "default",
                  channelId: "medication_reminders",
                  clickAction: "FLUTTER_NOTIFICATION_CLICK",
                },
              },
              apns: {
                payload: {
                  aps: {
                    sound: "default",
                    badge: 1,
                  },
                },
              },
            };

            log(`Sending dose confirmation to caretaker: ${caretakerUid}`);
            return admin.messaging().send(message);
          }
        }
        return null;
      } catch (err) {
        error("Error in sendDoseConfirmation:", err);
        throw err;
      }
    },
);

/**
 * 2. MISMATCH: Triggers when an incorrect dosage scan is recorded.
 */
exports.sendMismatchAlert = onDocumentCreated(
    "patients/{patientId}/scan_history/{scanId}",
    async (event) => {
      try {
        const scanData = event.data.data();

        if (scanData.status !== "mismatch") {
          return null;
        }

        log(`Mismatch detected for patient: ${event.params.patientId}`);
        const {token: caretakerToken, uid: caretakerUid} =
          await getCaretakerInfo(event.params.patientId);

        if (caretakerToken) {
          const patientDoc = await event.data.ref.parent.parent.get();
          const patientName = patientDoc.data().name;

          const message = {
            notification: {
              title: "Dosage Mismatch Alert 🟡",
              body:
                `${patientName} tried to take ${scanData.medicationName}. ` +
                `Expected ${scanData.expectedCount}, but ` +
                `${scanData.detectedCount} were detected.`,
            },
            data: {
              type: "mismatch_alert",
              patientId: event.params.patientId,
              scanId: event.params.scanId,
              patientName: patientName,
              medicationName: scanData.medicationName,
              expectedCount: String(scanData.expectedCount),
              detectedCount: String(scanData.detectedCount),
              timestamp: new Date().toISOString(),
            },
            token: caretakerToken,
            android: {
              priority: "high",
              notification: {
                sound: "default",
                channelId: "medication_reminders",
              },
            },
            apns: {
              payload: {
                aps: {
                  sound: "default",
                  badge: 1,
                },
              },
            },
          };

          log(`Sending mismatch alert to caretaker: ${caretakerUid}`);
          return admin.messaging().send(message);
        }
        return null;
      } catch (err) {
        error("Error in sendMismatchAlert:", err);
        throw err;
      }
    },
);

/**
 * 3. MISSED DOSE: Runs every 30 mins to check for missed doses.
 */
exports.checkMissedDoses = onSchedule("every 30 minutes", async (event) => {
  try {
    log("Running check for missed medication doses...");
    const db = admin.firestore();
    const now = new Date();
    const thirtyMinutesAgo = new Date(now.getTime() - 30 * 60000);

    const patientsSnapshot = await db.collection("patients").get();
    const notificationsToSend = [];

    for (const patientDoc of patientsSnapshot.docs) {
      const patientData = patientDoc.data();
      const medsSnapshot = await patientDoc.ref
          .collection("medications").get();

      for (const medDoc of medsSnapshot.docs) {
        const medData = medDoc.data();
        const lastTakenTime = medData.last_taken_time ?
          medData.last_taken_time.toDate() : new Date(0);

        for (const scheduleTime of medData.schedule) {
          const timeParts = scheduleTime.split(":");
          const hour = Number(timeParts[0]);
          const minute = Number(timeParts[1]);

          const scheduledToday = new Date(
              now.getFullYear(),
              now.getMonth(),
              now.getDate(),
              hour,
              minute,
          );

          const isInWindow = scheduledToday > thirtyMinutesAgo &&
                             scheduledToday <= now;
          const wasMissed = lastTakenTime < scheduledToday;

          if (isInWindow && wasMissed) {
            const logMsg = `Missed: P:${patientData.name}, ` +
                          `M:${medData.name}`;
            log(logMsg);

            const {token} = await getCaretakerInfo(patientDoc.id);
            if (token) {
              const message = {
                notification: {
                  title: "Missed Dose Alert 🔴",
                  body:
                    `${patientData.name} may have missed their ` +
                    `${scheduleTime} dose of ${medData.name}.`,
                },
                data: {
                  type: "missed_dose",
                  patientId: patientDoc.id,
                  medicationId: medDoc.id,
                  patientName: patientData.name,
                  medicationName: medData.name,
                  scheduledTime: scheduleTime,
                  timestamp: new Date().toISOString(),
                },
                token: token,
                android: {
                  priority: "high",
                  notification: {
                    sound: "default",
                    channelId: "medication_reminders",
                  },
                },
                apns: {
                  payload: {
                    aps: {
                      sound: "default",
                      badge: 1,
                    },
                  },
                },
              };
              notificationsToSend.push(admin.messaging().send(message));
            }
          }
        }
      }
    }

    if (notificationsToSend.length > 0) {
      log(`Sending ${notificationsToSend.length} missed dose alerts`);
    }

    return Promise.all(notificationsToSend);
  } catch (err) {
    error("Error in checkMissedDoses:", err);
    throw err;
  }
});
/**
 * 4. TWILIO CALL: Runs EVERY MINUTE to check for doses due RIGHT NOW.
 * reads Name, Dosage, AND Food Instructions (Before/After Food).
 */
exports.checkMedicationsAndCall = onSchedule({
  schedule: "every 1 minutes",
  timeZone: "Asia/Kolkata",
}, async (event) => {
  // 1. Get current time in '10:15 AM' format to match your Flutter app's format
  const now = moment().tz("Asia/Kolkata");
  const currentTimeString = now.format("h:mm A");

  log(`Checking for Twilio calls at: ${currentTimeString}`);

  try {
    // 2. Query all medications scheduled for this exact time
    const querySnapshot = await admin.firestore()
        .collectionGroup("medications")
        .where("schedule", "array-contains", currentTimeString)
        .get();

    if (querySnapshot.empty) {
      return null;
    }

    // 3. Loop through matching medications
    const promises = querySnapshot.docs.map(async (medDoc) => {
      const medData = medDoc.data();
      
      // Extract data matching your 'add_medication.dart' structure
      const medName = medData.name || "your medication";
      const dosage = medData.dosage || "the prescribed dose";
      const foodInstruction = medData.food_relation || ""; // e.g. "After Food"

      // Get Parent Patient Document
      const patientDocRef = medDoc.ref.parent.parent;
      if (!patientDocRef) return;

      const patientSnap = await patientDocRef.get();
      const patientData = patientSnap.data();

      const patientName = patientData.name || "Patient";
      let patientPhone = patientData.phone;

      if (!patientPhone) {
        log(`No phone found for ${patientName}, skipping call.`);
        return;
      }

      // Format number (Add +91 if missing, as per your previous logic)
      if (!patientPhone.startsWith("+")) {
        patientPhone = "+91" + patientPhone;
      }

      // 4. Trigger Twilio Call with FULL Audio Details
      // The message constructs a sentence like:
      // "Please take 1 tablet of Dolo 650 After Food."
      log(`Calling ${patientName} for ${medName} (${dosage}, ${foodInstruction})`);
      
// 4. Trigger Twilio Call with Human-Like English Voice
      return client.calls.create({
        twiml: `<Response>
                  <Say voice="Polly.Raveena" language="en-IN">
                    Hello ${patientName}.
                    It is time to take your medication.
                    Please take ${dosage} of ${medName}.
                    ${foodInstruction}.
                    I repeat.
                    Please take ${dosage} of ${medName} now.
                    Thank you.
                  </Say>
                </Response>`,
        to: patientPhone,
        from: twilioNumber,
      });
    });

    await Promise.all(promises);
    return null;
  } catch (err) {
    error("Error in checkMedicationsAndCall:", err);
    return null;
  }
});
const { GoogleGenerativeAI } = require("@google/generative-ai");

// Initialize Gemini (Replace with your actual API Key)
const genAI = new GoogleGenerativeAI("AIzaSyA_uhyssZuyJ_NXFtTQJ8SzUPvu0xa-nSc");

/**
 * 5. GEMINI HEALTH ANALYSIS: 
 * Triggers when a new medical report is added.
 * Reads the report -> Sends to Gemini -> Updates Patient Profile.
 */
exports.analyzeHealthReport = onDocumentCreated(
  "patients/{patientId}/medical_reports/{reportId}",
  async (event) => {
    try {
      const newReport = event.data.data();
      const patientId = event.params.patientId;
      const db = admin.firestore();

      log(`Analyzing new health report for patient: ${patientId}`);

      // 1. Fetch Patient Info (Age, Weight, etc.)
      const patientDoc = await db.collection("patients").doc(patientId).get();
      const pData = patientDoc.data();
      
      // 2. Prepare Prompt for Gemini
      const prompt = `
        You are a helpful medical assistant AI. Analyze the following patient data:
        
        Patient Profile:
        - Age: ${pData.age}
        - Gender: ${pData.gender || 'Not specified'}
        - Weight: ${pData.weight} kg
        
        New Test Result (${newReport.type}):
        "${newReport.values}"
        
        Task:
        1. Is this result normal, high, or low?
        2. Give 1 sentence of simple advice.
        3. Keep the total response under 40 words.
        4. Do NOT provide medical diagnosis, only general health context.
      `;

      // 3. Call Gemini
      const model = genAI.getGenerativeModel({ model: "gemini-pro" });
      const result = await model.generateContent(prompt);
      const response = await result.response;
      const summary = response.text();

      log(`Gemini Analysis: ${summary}`);

      // 4. Update the Patient Document with the new Summary
      await db.collection("patients").doc(patientId).update({
        health_summary: summary,         // This is what the Flutter app displays
        last_analysis_date: new Date()
      });

      return null;

    } catch (err) {
      error("Error in analyzeHealthReport:", err);
      return null;
    }
  }
);