# Final QA report — WheatGuard

Executed on 28 November 2026 (Asia/Karachi), Pixel 7 Android emulator. This report separates execution checks from model accuracy.

## Build and automation

- Flutter Doctor: passed; Flutter 3.47.7, Dart 3.13.5, SDK 36 and Java 21 available.
- Dependency resolution: passed; lockfile included.
- Static analysis: passed, no issues (`analyze.log`).
- Unit/widget suite: **14 passed** (`unit-widget-tests.log`).
- Android integration suite: **passed**, run with emulator Wi-Fi and mobile data disabled (`integration-final.log`).
- Final normal-entry debug APK: built, installed and launched (`build.log`).
- Whole-project formatting: passed using Windows extended-length path syntax. Plain `dart format .` encountered Windows path-length limits inside generated Gradle output; no Dart source error remained (`format.log`).

## Executed functionality

| Scenario | Result / evidence |
|---|---|
| Startup / native branded splash / login / home | Passed on emulator; screenshots captured |
| Demo button and credentials | Passed on emulator |
| Registration via actual form; confirm-password mismatch | Passed Android integration test |
| Login form, incorrect password, password visibility | Passed Android integration test |
| Logout, duplicate account, session restoration | Passed Android integration test; demo session also persisted through force-stop/relaunch of the final APK |
| Gallery picker, actual wheat selection, preview before analysis | Passed native UI test |
| Camera launch, shutter, capture confirmation, returned preview | Passed native UI test using emulator camera scene |
| Non-wheat camera capture rejection | Passed; validator wheat score 18.4% |
| Invalid encoded file | Passed; readable error rather than inference |
| Repeated inference on same input | Passed; output repeatability asserted |
| Raw model confidence vs app confidence | Passed; maximum softmax output compared within 1e-6 for every accepted fixture |
| Offline operation | Passed Android integration suite with both network transports disabled |
| Severity on real leaf section | Passed; 7,632 / 27,430 pixels = 27.8235508567%, Moderate |
| Background rejection | Passed; ambiguous field photos produce warnings rather than invented severity |
| Early / Moderate / Severe / zero boundaries | Passed synthetic pixel tests and configurable stage-boundary tests |
| Healthy vs discolored conflict | Passed synthetic tests; healthy prediction cannot force a zero estimate |
| Highlighting | Real overlay decoded, ratio checked, and visually inspected; background dimmed and suspected discoloration pink |
| Low confidence UI | Passed widget test with an explicitly synthetic test result; no low-confidence real inference occurred in this sample set |
| Poor light, uniform/blur-like, tiny image, loose-smut severity exclusion | Passed automated tests |
| Picker cancellation / denied-permission error recovery | Passed mocked platform widget test; this is not proof of an actual OS permission-denial dialog |
| Small portrait / landscape / enlarged text | Passed widget layout tests; Pixel 7 screens visually inspected |

## Real-image findings

All 13 original test images decoded after transfer was repaired. Previous transfer streamed only 12,285 bytes of an 851,038-byte image. The corrected script uses ADB push, copies into the app directory, then reads back and verifies every byte.

On the eight single-label Zenodo photos, **7/8 predicted labels matched**. This small convenience sample is not an accuracy benchmark, and overlap with model training data is unknown.

- BrownRust1018: Brown Rust, 64.8871%.
- BrownRust1055: Brown Rust, 84.4862%.
- Healthy0: Healthy, 97.7472%.
- Healthy1019: Healthy, 91.9054%.
- Septoria1011: Septoria, 71.3580%.
- Septoria1033: Septoria, 93.7421%.
- YellowRust1003: Yellow Rust, 69.0473%.
- **YellowRust1010: incorrectly predicted Healthy, 76.6157%.**

Additional WFD examples: four were accepted and classified Brown Rust (79.7–99.1% confidence). The photographed leaf section on neutral paper was classified Brown Rust at **86.0520%**, with **27.8236%** estimated affected area. The multi-leaf laboratory montage `WFD_leaf_rust.jpg` was **incorrectly rejected** by the wheat validator (0.8922% wheat score). WFD allows multiple labels, so gallery membership is not an exclusive class ground truth.

See `model_results.json` for exact outputs and `segmentation_results.json` for direct severity-module checks. Dataset attribution is in `samples/README.md`.

## Scope and cleanup

Only local authentication, image acquisition/inference and severity remain. There were no backend, weather, advisory, treatment or cloud modules in the supplied project. Every retained runtime dependency is used: tflite_flutter, image_picker, image, sqflite, path, shared_preferences and crypto. No network client dependency was added.

Removed the obsolete Android patch helper, temporary migration scripts, auto-analysis on selection, speculative softmax fallback and generated counter test. Updated TFLite binding from 0.11.0 to 0.12.1 for the current Android toolchain. Both original trained model files and labels were preserved. Test photos and development inspection packages are not bundled in the APK.

## Limitations and unverified cases

- The two observed model failures above remain; changing their output to match labels would falsify inference. No retraining was attempted without training data.
- No independent expert lesion masks were supplied. The color estimate, provisional 25%/50% boundaries and overlay are not scientifically validated severity measurements.
- The successful real-photo estimate covers only the visible leaf section. Field images, shadows, similar background colors and aging tissue may be rejected or missegmented.
- No actual loose-smut spike fixture was available; only its deliberate severity exclusion was tested.
- Real healthy photos classified correctly, but segmentation was unsafe, so zero severity was withheld. Actual zero computation was verified on a controlled synthetic leaf.
- Camera verification used the emulator's synthetic camera scene, not a physical phone camera or field-captured wheat.
- Actual Android permission-denial, process-death recovery and storage-failure retry were not forced; their recovery paths are implemented, with mocked denial/cancellation coverage.
- The APK is a debug assessment build, not a signed store release. Accounts are local demo authentication, not a production identity system.


## Final native-gallery check

The final app's actual Gallery pipeline also analyzed the neutral-background leaf section successfully: Brown Rust **87.0%**, affected visible area **27.5%** (7,677 / 27,908 pixels). These differ slightly from the unmodified fixture's integration-test values because the picker returns a resized/recompressed image (quality 95). Both paths use actual inference and independently counted pixels. `leaf-section-result.png` and `severity.png` show this final native flow.

Emulator networking was restored after offline testing. The regular app, not the integration-test runner, is installed for manual inspection.

Final native healthy-photo check: Healthy1019 selected through Gallery was classified as likely healthy at 91.9%; severity was withheld because multiple leaves could not be isolated. The app is left running, signed in as Demo Farmer.
