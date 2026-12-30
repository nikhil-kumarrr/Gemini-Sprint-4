# FraudShield AI

**Detect Smarter. Explain Better. Transact Safer.**   
Developed by **Nikhil Kumar** (MCA, IIT Patna · Data Science Trainer) for **Google Gemini Idea Sprints — Finance Finals**.
  
## Architecture

- **Frontend (`frontend/`)**: Flutter (Web + Android, `com.nikhilkumar.fraudshieldai`) with Material 3, Riverpod, GoRouter, Dio, `mobile_scanner` QR decoding, `fl_chart`, `pdf`/`printing`, `share_plus`, `flutter_tts`, `local_auth`, and native Android `ACTION_SEND` Share Intent handling (`MainActivity.kt`).
- **Backend (`backend/`)**: FastAPI REST API (`/api/v1/*`) with Pydantic v2 schemas, rate limiting, sensitive-data redaction, ReportLab PDF generation, Google Gen AI SDK (`google-genai`, `gemini-4-hydrogen`), Firebase Admin SDK / Firestore persistence + isolated local dev fallback, and automated `pytest` + `ruff` checks.
- **Preserved ML Engine (`ml-reference/`)**: Intact integration of [nikhil-kumarrr/Credit-Card-Fraud-Detection](https://github.com/nikhil-kumarrr/Credit-Card-Fraud-Detection) (`FraudPredictor`, ULB 284,807-row dataset, `V1-V28` + `Time` + `Amount`), plus an independent holdout threshold evaluation module (`backend/app/threshold_eval.py`).
- **Firebase (`firebase/`)**: Firestore security rules (`firestore.rules`), composite indexes (`firestore.indexes.json`), and local emulator config (`firebase.json`).
- **Deployment (`deploy/`)**: Cloud Run `Dockerfile` and `deploy_cloudrun.ps1`. 
 
## Localhost Quick Start (Windows PowerShell)

1. Run setup once:
   ```powershell
   .\setup.ps1
   ```
2. Optional: Add your `GEMINI_API_KEY` to `backend\.env`. (Without a key, all workflows operate with clearly labelled `Local Rule-Based Analysis` / `Offline Demonstration` fallbacks and `Live ML Prediction`.)
3. Start Backend (`http://localhost:8000`, Swagger `http://localhost:8000/docs`) & Frontend (`http://localhost:3000`):
   ```powershell
   .\start_all.ps1
   ```
4. Run all automated test suites:
   ```powershell
   .\test_all.ps1
   ```

## Advisory Notice

FraudShield AI is **advisory only**. It never transfers money, executes payments, blocks bank accounts, or accesses private banking systems. The ULB ML model scores only dataset-compatible `V1-V28` PCA transaction rows and never fabricates PCA features from Indian UPI requests.
