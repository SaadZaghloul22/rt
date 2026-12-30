# The speech engine calls its Java classes by name from native code.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
