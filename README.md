# CNN Coprocessor for EEG-Based Real-Time Epilepsy Detection

A high-performance, Verilog-based Convolutional Neural Network (CNN) co-processor tailored for real-time epilepsy detection from electroencephalogram (EEG) signals. This project implements a hardware-software co-design approach, advancing from a baseline Single-Processing Element (PE) FSM architecture into an optimized, highly parallelized 4-PE Single Instruction Multiple Data (SIMD) accelerator.

##  Key Features

*   **Hardware-Software Co-Design:** Built specifically to accelerate 1D/2D CNN inference models developed for biomedical waveform anomaly detection.
*   **Architectural Evolution:**
    *   *Baseline:* Finite State Machine (FSM) controlled single-PE layout minimizing resource footprints.
    *   *Optimized SIMD:* 4-PE parallel architecture driving a customized **128-bit wide datapath** ($4 \times 32$-bit fixed-point/floating-point parallel lanes).
*   **High-Throughput Performance:** Achieved a **3.1× reduction in inference latency** by utilizing layer-level spatial parallelism and optimized data reuse strategies.
*   **Rigorous Verification:** Validated end-to-end hardware correctness by running hardware co-simulations in Xilinx Vivado against a bit-accurate custom Python reference model.

---

##  Architecture Overview

The coprocessor safely decouples execution from memory fetching using an optimized memory interface, global controller, and dedicated parallel compute elements.

```text
                        +----------------------------+
                        |     Global Controller      |
                        |  (FSM / Decoder / Timing)  |
                        +----------------------------+
                                      |
         +----------------------------+----------------------------+
         |                            |                            |
         v                            v                            v
+------------------+         +------------------+         +------------------+
|  Input Feature   |         |  Weight / Bias   |         |  Output Feature  |
|   Map Buffer     |         |     Buffers      |         |    Map Buffer    |
+------------------+         +------------------+         +------------------+
         |                            |                            |
         +------------+---------------+                            |
                      | (128-bit Wide Bus)                         |
                      v                                            |
         +---------------------------------------+                 |
         |         4-PE SIMD Datapath            |                 |
         |  [PE 0]    [PE 1]    [PE 2]    [PE 3] |                 |
         +---------------------------------------+                 |
                      |                                            |
                      +--------------------------------------------+
