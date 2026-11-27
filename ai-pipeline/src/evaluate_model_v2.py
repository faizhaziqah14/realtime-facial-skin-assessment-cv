import os
import cv2
import numpy as np
import tensorflow as tf
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.metrics import classification_report, confusion_matrix, average_precision_score
from sklearn.preprocessing import label_binarize

# --- 1. CONFIGURATION ---
TEST_DIR = "Processed_Dataset/test" # Points directly to your new v2 split test folder
MODEL_PATH = "skin_model_6_class.tflite"
IMG_SIZE = (224, 224)

print(f"Loading preprocessed TFLite model from {MODEL_PATH}...")
interpreter = tf.lite.Interpreter(model_path=MODEL_PATH)
interpreter.allocate_tensors()

input_details = interpreter.get_input_details()
output_details = interpreter.get_output_details()

# --- 2. LAB + CLAHE PIPELINE MATCHING FUNCTION ---
def apply_lab_clahe(image_path, target_size=(224, 224)):
    img = cv2.imread(image_path)
    if img is None:
        return None  
    
    # Switch to LAB, apply CLAHE to Lightness channel, switch back to RGB
    lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB)
    l_channel, a_channel, b_channel = cv2.split(lab)
    
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
    cl_l_channel = clahe.apply(l_channel)
    
    merged_lab = cv2.merge((cl_l_channel, a_channel, b_channel))
    final_rgb = cv2.cvtColor(merged_lab, cv2.COLOR_LAB2RGB)
    final_rgb = cv2.resize(final_rgb, target_size)
    
    return final_rgb.astype(np.float32)

# --- 3. MANUALLY LOAD AND PREPROCESS BLIND TEST SAMPLES ---
print(f"Applying LAB+CLAHE preprocessing pipeline to test folder: {TEST_DIR}...")
class_names = sorted([d for d in os.listdir(TEST_DIR) if os.path.isdir(os.path.join(TEST_DIR, d))])
num_classes = len(class_names)

y_true = []
y_pred = []
y_probs = []

# Loop sequentially through each condition folder (Ensures shuffle=False behavior)
for class_idx, class_name in enumerate(class_names):
    class_path = os.path.join(TEST_DIR, class_name)
    img_names = os.listdir(class_path)
    
    for img_name in img_names:
        img_path = os.path.join(class_path, img_name)
        
        # Transform the test image to match model expectations
        processed_img = apply_lab_clahe(img_path, target_size=IMG_SIZE)
        
        if processed_img is not None:
            # Expand dimensions from (224,224,3) to (1,224,224,3) to mimic a batch size of 1
            input_data = np.expand_dims(processed_img, axis=0)
            
            # Send batch data directly to TFLite tensor architecture
            interpreter.set_tensor(input_details[0]['index'], input_data)
            interpreter.invoke()
            
            # Extract raw output confidence logits
            output_data = interpreter.get_tensor(output_details[0]['index'])[0]
            
            y_probs.append(output_data)
            y_pred.append(np.argmax(output_data))
            y_true.append(class_idx)

y_true = np.array(y_true)
y_pred = np.array(y_pred)
y_probs = np.array(y_probs)

# --- 4. CALCULATE ACCURACY, PRECISION, RECALL, F1 ---
print("\n" + "="*50)
print("💻 VALIDATED CLASSIFICATION REPORT 💻")
print("="*50)
report = classification_report(y_true, y_pred, target_names=class_names, digits=4)
print(report)

# --- 5. CALCULATE mAP (Mean Average Precision) ---
y_true_bin = label_binarize(y_true, classes=range(num_classes))
map_score = average_precision_score(y_true_bin, y_probs, average="macro")

print("="*50)
print(f"OVERALL VALIDATED mAP Score: {map_score:.4f}")
print("="*50)

# --- 6. GENERATE ACCURATE ACADEMIC CONFUSION MATRIX ---
print("\nGenerating final Confusion Matrix graphic...")
cm = confusion_matrix(y_true, y_pred)

plt.figure(figsize=(10, 8))
sns.heatmap(cm, annot=True, fmt='d', cmap='Blues', 
            xticklabels=class_names, yticklabels=class_names)

plt.title('AI Skin Condition Detection v2 - Confusion Matrix', fontsize=14, fontweight='bold')
plt.ylabel('Actual Clinical Condition', fontsize=12)
plt.xlabel('AI Predicted Condition', fontsize=12)
plt.xticks(rotation=45)
plt.tight_layout()

plt.savefig('academic_confusion_matrix_v2.png', dpi=300)
print("✅ Saved 'academic_confusion_matrix_v2.png' directly to your project folder!")