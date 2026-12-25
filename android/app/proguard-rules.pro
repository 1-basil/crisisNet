# flutter_local_notifications stores its data with Gson, which reads generic
# type information that R8 would otherwise remove.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
