# SQLCipher native Android classes (needed when R8 shrinking is enabled).
-keep class net.sqlcipher.** { *; }
# Do not keep analytics packages: this file is for compatibility only.
