# WheatGuard

An Android Flutter app with two offline modules:
1. Camera/gallery acquisition, wheat validation and neural disease classification.
2. Conservative HSV leaf segmentation and estimated lesion-area severity.

## Run

Tested toolchain: Flutter 3.47.7 / Dart 3.13.5, Android SDK 36, Java 21, Pixel 7 emulator. Android platform files are included; do not run the old platform patch script.

```powershell
flutter pub get
flutter emulators --launch Pixel_7
flutter run -d emulator-5554
```

Build: `flutter build apk --debug`. Output: `build/app/outputs/flutter-apk/app-debug.apk`.

## Local accounts

Use **Try demo account**, or log in with `demo@wheatguard.com` / `Demo@123`.
Registration, salted password hashes, sessions and logout are local to the device. No Firebase or backend is required. This is a local demo account system, not a production identity service. Uninstalling or clearing application data removes registered accounts.

## Scan

Choose Camera or Gallery, review the image, then tap **Analyze wheat**. Use a focused image of one complete leaf against a neutral background in even daylight. Camera uses Android's camera intent; gallery uses the system picker. The app does not request broad photo/storage permissions or directly open camera hardware. Cancellation leaves the prior selection available. Android process-death recovery uses `retrieveLostData`.

The five supplied labels are Healthy, Brown Rust, Yellow Rust, Loose Smut and Septoria. Predictions under 60% are marked uncertain and severity is withheld. Confidence is the classifier's actual softmax output, not a calibrated probability of a correct diagnosis. The validator uses the existing 0.5 wheat threshold; it cannot guarantee rejection of every unrelated object.

## Models

Both original model files are preserved. `artifacts/model_audit.json` records SHA-256 checksums and inspected FlatBuffer tensors.

| Model | Architecture | Input | Output |
|---|---|---|---|
| wheat_blocker_mobilenetv2_float16.tflite | MobileNetV2 | float32 [1,224,224,3], RGB /255; embedded x*2-1 | sigmoid [1,1] |
| wheat_disease_float16_VALID.tflite | EfficientNetV2-B0 | float32 [1,224,224,3], RGB 0–255; embedded scaling and normalization | softmax [1,5] |

The disease model satisfies the EfficientNet architecture requirement. Float16 describes stored weights, not input tensors. Output order follows the supplied labels.txt; the training/export code was not provided. The TFLite binding was updated to 0.12.1 for Android SDK compatibility. Gradle aligns its Kotlin target with Java 11 and permits the runtime libraries' shared namespace.

## Severity scope

Severity = suspected lesion pixels / segmented leaf pixels × 100. HSV masks identify green/yellow/brown leaf candidates and disease-dependent discoloration; the largest connected component is retained. Pink indicates suspected lesions, dimmed areas are excluded background. Segmentation and quality checks reject unsuitable lighting, insufficient detail, fragmented masks and ambiguous cropped/full-frame candidates. Clearly isolated sections on neutral backgrounds can be measured, with an explicit visible-section notice; their percentage does not describe the entire leaf. Loose-smut spikes are explicitly unsupported for leaf-area severity.

Healthy: exactly 0%; Early: (0,25]; Moderate: (25,50]; Severe: (50,100]. Configure these provisional, unvalidated boundaries through `SeverityThresholds` in `lib/services/severity_service.dart`. A healthy class cannot override detected discoloration to manufacture 0%. A diseased class with no detectable lesion colors also withholds severity.

Color masks are heuristics, not a trained segmentation model. Similar-colored backgrounds, aging tissue and shadows can still cause mistakes. This estimate is not a confirmed agricultural diagnosis. No treatment or advisory module is included.

## Verification

```powershell
flutter doctor
flutter pub get
dart format .
flutter analyze
flutter test
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
python tools/device_fixtures.py
flutter test integration_test/app_test.dart -d emulator-5554 --reporter expanded
python tools/collect_screenshots.py
```

Prefer `dart format lib test integration_test` for routine formatting. On Windows, generated Gradle paths can exceed the legacy path limit. Whole-project formatting passed using the extended-length absolute path prefix. Real-photo fixtures live under `artifacts/samples` with source attribution and are excluded from the application bundle. See `artifacts/QA_REPORT.md` for executed results, failures and unverified cases.

## Cleanup

The supplied app had no cloud, weather, treatment, advisory or history modules to remove. Existing local authentication dependencies remain in use. Removed automatic analysis on selection, speculative softmax fallback and the obsolete Android patch helper. Replaced the generated counter test with actual widget and severity tests. Development-only model inspection packages are not Flutter dependencies or application assets.
