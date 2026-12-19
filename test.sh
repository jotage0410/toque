#!/bin/bash
# Runs the unit tests. Same as ./build.sh test; extra arguments go to xcodebuild, for example
#   ./test.sh -only-testing:ToqueTests/PresetDocumentTests
exec "$(dirname "$0")/build.sh" test "$@"
