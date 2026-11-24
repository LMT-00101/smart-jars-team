# Smart Jars release (R8). Keep this list minimal; each rule says why it is here.

# google_mlkit_text_recognition references the optional Chinese / Devanagari / Japanese / Korean recognizers.
# The app only uses the Latin recognizer (it reads Vietnamese) and does not ship those models, so the
# classes are missing on purpose.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
