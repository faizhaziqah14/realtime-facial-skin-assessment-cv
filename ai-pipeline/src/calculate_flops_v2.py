import tensorflow as tf
from tensorflow.python.framework.convert_to_constants import convert_variables_to_constants_v2_as_graph

# 1. Configuration
IMG_SIZE = 224
NUM_CLASSES = 6

print("Building V2 Inference model architecture to calculate FLOPs...")

# NOTE: Data Augmentation layers are omitted here because they are 
# completely bypassed during real-world smartphone deployment inference.
base_model = tf.keras.applications.EfficientNetB0(
    input_shape=(IMG_SIZE, IMG_SIZE, 3),
    include_top=False,
    weights=None # Architecture only, no weights needed for geometry profiling
)

model = tf.keras.Sequential([
    base_model,
    tf.keras.layers.GlobalAveragePooling2D(),
    tf.keras.layers.Dropout(0.3),
    tf.keras.layers.Dense(NUM_CLASSES, activation='softmax')
])

# 3. The FLOPs Calculation Function (Pure Inference Method)
def get_flops(model):
    concrete = tf.function(lambda inputs: model(inputs, training=False))
    concrete_func = concrete.get_concrete_function(
        [tf.TensorSpec([1, IMG_SIZE, IMG_SIZE, 3], tf.float32)])
    
    frozen_func, graph_def = convert_variables_to_constants_v2_as_graph(concrete_func)
    
    # Run the TensorFlow Profiler
    with tf.Graph().as_default() as graph:
        tf.import_graph_def(graph_def, name='')
        run_meta = tf.compat.v1.RunMetadata()
        opts = tf.compat.v1.profiler.ProfileOptionBuilder.float_operation()
        
        # Suppress massive console layer dumps
        opts['output'] = 'none' 
        
        flops = tf.compat.v1.profiler.profile(graph=graph, run_meta=run_meta, cmd="op", options=opts)
        return flops.total_float_ops

print("\nRunning TensorFlow Profiler on V2 Inference Graph...")
total_flops = get_flops(model)

# 4. Convert FLOPs to GFLOPs (Divide by 1 Billion)
gflops = total_flops / 1e9

print("\n" + "="*50)
print("💻 V2 ACADEMIC HARDWARE METRICS 💻")
print("="*50)
print(f"Total FLOPs:  {total_flops:,}")
print(f"Total GFLOPs: {gflops:.4f} GFLOPs")
print("="*50)