BUILD_MODE=${1:-watch}

if [[ "$BUILD_MODE" == "env" ]]; then
  dart run build_runner build --build-filter="lib/generated/core/env.g.dart"
else
  dart run build_runner $BUILD_MODE
fi