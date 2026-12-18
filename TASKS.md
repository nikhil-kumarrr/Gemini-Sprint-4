# FraudShield AI — Implementation Tasks

**Project:** FraudShield AI (*Detect Smarter. Explain Better. Transact Safer.*)  
**Target:** Google Gemini Idea Sprints — Finance Finals  
**Developer:** Nikhil Kumar (MCA, IIT Patna · Data Science Trainer)  
**Stitch Reference:** `https://stitch.google.com/projects/7433062092014219325` (ID: `7433062092014219325`)  
**ML Reference:** `https://github.com/nikhil-kumarrr/Credit-Card-Fraud-Detection` (`ml-reference/`)

---

## Phase Checklist

- [x] **Phase 1: Stitch Design Extraction & GitHub Audit**
  - [x] Clone & audit `nikhil-kumarrr/Credit-Card-Fraud-Detection` into `ml-reference/`
  - [x] Run existing `ml-reference` tests: 27/27 pytest passed (95% coverage) & ruff clean
  - [x] Inspect `FraudShield_AI_Gemini_Idea_Sprints.pdf` for brand & architecture context
  - [ ] Retrieve Google Stitch project `7433062092014219325` (Stitch MCP not configured & URL requires login; awaiting user export into `design-reference/` if exact Stitch layout parity is needed)

- [x] **Phase 2: Development Environment & Project Setup**
  - [x] Installed Flutter 3.50.3 + Dart 3.14.3 (`C:\dev\flutter`), Python 3.11.9 venv (`C:\dev\venvs\fraudshield-backend`)
  - [x] Created `setup.ps1`, `start_backend.ps1`, `start_frontend.ps1`, `start_emulators.ps1`, `run_android.ps1`, `test_all.ps1`, `build_apk.ps1`, `start_all.ps1`
  - [x] Created `backend/.env.example`, `backend/.env`, `README.md`

- [x] **Phase 3: FastAPI Backend & ML Integration**
  - [x] Preserved `ml-reference/` untouched; wrapped `FraudPredictor` + ULB 284,807-row dataset
  - [x] Implemented holdout threshold evaluation (`backend/app/threshold_eval.py`)
  - [x] Implemented `/health`, `/ready`, `/api/v1/model/info`, `/api/v1/transactions/*`, `/api/v1/scans/*`, `/api/v1/assistant/chat`, `/api/v1/history*`, `/api/v1/analytics`, `/api/v1/reports/{id}`, `/api/v1/profile`, `/api/v1/account`
  - [x] Backend verification: `ruff check` clean, `pytest -v` 11/11 passed

- [x] **Phase 4: Firebase Authentication & Firestore Database**
  - [x] Created `firebase/firestore.rules`, `firebase/firestore.indexes.json`, `firebase/firebase.json`
  - [x] Implemented Firebase Admin token verification + per-user data isolation + local JSON store fallback

- [x] **Phase 5–8: Flutter UI, Gemini Integration, QR, PDF & Android Share**
  - [x] Implemented Splash, Onboarding, Auth, Home Dashboard, Scanner Hub (Message, Screenshot, QR, UPI, URL), Explainable AI Result (`Scam Evidence Breakdown`, `Show me a safer way to verify`, `What changed?`), FraudShield Assistant, ML Transaction Lab, History, Analytics, Scam Simulator, Settings
  - [x] Configured Android `com.nikhilkumar.fraudshieldai` manifest permissions & `MainActivity.kt` Share Intent (`ACTION_SEND` text + image)
  - [x] Frontend verification: `flutter analyze` 0 issues found, `flutter test` 5/5 passed

- [x] **Phase 9: Localhost Execution & Smoke Verification**
  - [x] FastAPI running on `http://localhost:8000` (`/docs` live, `/ready` `ml_model_loaded: true`)
  - [x] Flutter Web running on `http://localhost:3000` (HTTP 200 on both `localhost:3000` and `127.0.0.1:3000`)
  - [x] Live API smoke test verified (`MSG_RISK=HIGH`, `ML_PROB=0.9973`)

- [ ] **Phase 10–12: Android APK, Cloud Run & Final QA**
  - [x] Created `deploy/Dockerfile`, `deploy/deploy_cloudrun.ps1`, Android `build.gradle.kts` & `AndroidManifest.xml`
  - [ ] Install Android SDK (`commandlinetools` / Android Studio) to compile `flutter build apk --debug` / `--release`
  - [ ] Add live `GEMINI_API_KEY` to `backend\.env` and Firebase client keys (`--dart-define=FIREBASE_API_KEY=...`) when ready
  - [ ] Deploy to Google Cloud Run (requires `gcloud` CLI & authorization)
