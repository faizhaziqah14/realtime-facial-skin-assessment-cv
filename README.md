# Real-Time Facial Skin Assessment & Edge Recommendation System

[![Python](https://img.shields.io/badge/Python-3.10+-blue.svg)](https://www.python.org/)
[![TensorFlow Lite](https://img.shields.io/badge/TensorFlow%20Lite-Edge%20AI-FF6F00.svg)](https://www.tensorflow.org/lite)
[![OpenCV](https://img.shields.io/badge/OpenCV-Computer%20Vision-5C3EE8.svg)](https://opencv.org/)
[![Flutter](https://img.shields.io/badge/Flutter-Mobile%20App-02569B.svg)](https://flutter.dev/)
[![Publication](https://img.shields.io/badge/UTM%20Computing%20Proceedings-2026-brightgreen.svg)](docs/ShortPaper_UTM_Computing_Proceedings_2026.pdf)

An offline, privacy-first mobile computer vision system that performs real-time facial skin condition classification, computes pixel-level severity scores, and prescribes scientifically matched skincare routines entirely on-device.

> **Academic Artifacts:** [Read the Full Thesis](docs/PSM2_Thesis_NUR_FAIZ_HAZIQAH.pdf) | [Read the Published Short Paper (UTM Computing Proceedings, Vol. 6, 2026)](docs/PSM2_Short_Paper_NUR_FAIZ_HAZIQAH.pdf) | [Watch Demo Video](https://drive.google.com/file/d/1AdkEuxEE-ZD6P4NaQMc1L9iFq4dVb3tL/view?usp=sharing)

---

## Key Highlights

* **End-to-End Edge CV Pipeline:** Engineered an OpenCV preprocessing pipeline (`RGB → LAB` + `CLAHE` on the Lightness channel) paired with a quantized **EfficientNetB0** backbone deployed via **TensorFlow Lite**.
* **High Diagnostic Precision:** Achieved **90.07% global accuracy**, **0.9700 mAP**, and **0.8971 macro F1-score** across 6 dermatological classes (`Acne`, `Dryness`, `Enlarged Pores`, `Hyperpigmentation`, `Normal`, `Wrinkles`) on an isolated 423-image holdout test set.
* **Ultra-Lightweight Mobile Inference:** Operates at **0.8005 GFLOPs** with a mean single-thread latency of **279.6 ms (3.58 FPS)**, eliminating thermal throttling and Out-Of-Memory (OOM) crashes on mid/budget-tier smartphones.
* **Zero-Cloud Privacy & Deterministic Filtering:** All neural inference and SQLite storage execute locally; a rule-mapped **Content-Based Filtering** engine validates active chemical compounds via strict `AND` gatekeeping.

---

## System Architecture & Engineering Pipeline

### 1. Illumination-Invariant Preprocessing (`ai-pipeline/notebooks/skin_preprocessing_v2.ipynb`)
Raw mobile camera frames suffer from lighting variations and shadows that distort skin chrominance. Before inference:
1. Frames are converted from **RGB to LAB** color space to decouple luminance (`L`) from chromatic channels (`A`, `B`).
2. **Contrast Limited Adaptive Histogram Equalization (CLAHE)** (`clipLimit=2.0`, `tileGridSize=(8,8)`) is applied exclusively to the `L` channel to accentuate micro-textures (pore depth, fine wrinkles) without shifting skin tone.
3. Channels are merged back, converted to RGB, and resized to `224 × 224`.

### 2. Model Training & Edge Quantization
* **Dataset Strategy:** Partitioned into a `70/15/15` train/validation/test split. Mitigated class imbalance via square-root smoothed class weights clamped to `[1.0, 2.5]`.
* **Architecture:** `EfficientNetB0` (ImageNet pretrained) + custom augmentation (`RandomFlip`, `RandomRotation`, `RandomContrast`) + `GlobalAveragePooling2D` + `Dropout(0.3)` + `Dense(6, softmax)`.
* **Two-Phase Transfer Learning:** 15-epoch frozen base warm-up followed by 40-epoch fine-tuning with the top 15 convolutional layers unfrozen, then quantized to `skin_model_6_class.tflite`.

### 3. Real-Time Inference & Custom CV Heuristics (`mobile-app/lib/`)
* **5-Frame Temporal Debouncer:** Prevents UI flickering during live camera scanning by requiring 5 consecutive frame predictions at `≥ 60%` confidence (~1.4s lock-in) before triggering capture.
* **Severity Scoring & Localization:** Downscales captured regions to `256px` and iterates through condition-specific RGB/luminance heuristics to compute a normalized severity score (`1.0 – 10.0`) alongside center-of-mass bounding box alignment.

---

## Quantitative Evaluation & Benchmarks

### Classification Performance (Holdout Test Set, $N = 423$)

| Dermatological Class | Precision | Recall | F1-Score | Support |
| :--- | :---: | :---: | :---: | :---: |
| **Acne** | 0.8824 | 0.9036 | 0.8929 | 83 |
| **Dryness** | 0.8333 | 0.8772 | 0.8547 | 57 |
| **Enlarged Pores** | 0.9101 | 0.9759 | 0.9419 | 83 |
| **Hyperpigmentation** | 0.9706 | 0.7586 | 0.8516 | 87 |
| **Normal** | 0.8519 | 0.9583 | 0.9020 | 24 |
| **Wrinkles** | 0.9149 | 0.9663 | 0.9399 | 89 |
| **Global / Macro Average** | **0.8939** | **0.9067** | **0.8971** | **423** |

* **Overall Accuracy:** `90.07%` | **Mean Average Precision (mAP):** `0.9700`

### Confusion Matrix

![Confusion Matrix](assets/academic_confusion_matrix_v2.png)

### On-Device Hardware & Usability Benchmarks

| Metric | Measured Result | Engineering Significance |
| :--- | :---: | :--- |
| **Model Complexity** | `0.8005 GFLOPs` (`800.5M FLOPs`) | Ultra-low compute footprint for edge CPUs |
| **Mean Inference Latency** | `279.6 ms / frame` | Non-blocking asynchronous Flutter UI execution |
| **Live Stream Throughput** | `3.58 FPS` | Supports 5-frame debounced capture in ~1.4 seconds |
| **System Usability Scale (SUS)** | `78.13 / 100` ($N = 15$) | "Good" to "Excellent" usability tier; 100% user recommendation rate |

---

## Quickstart

### Run the AI Evaluation & FLOPs Profiler
```bash
cd ai-pipeline
pip install -r requirements.txt

# Evaluate the exported TFLite model and calculate FLOPs
python src/evaluate_model_v2.py
python src/calculate_flops_v2.py
```

### Run the Flutter Mobile Application
```bash
cd mobile-app
flutter pub get
flutter run --release
```