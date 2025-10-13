# Build script for optimized APK size
# Run this script to build the most size-efficient APK

# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Build optimized release APK with tree shaking and obfuscation
flutter build apk --release --obfuscate --split-debug-info=build/debug-info --tree-shake-icons

# Alternative: Build App Bundle (recommended for Play Store - even smaller)
# flutter build appbundle --release --obfuscate --split-debug-info=build/debug-info --tree-shake-icons