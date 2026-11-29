#!/usr/bin/env bash
# Builds one JAR containing all three Lambda handlers.
# Output: build/event-processor.zip  (a JAR is a zip file; Lambda accepts it as-is)
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
need java "Install JDK 21."
need mvn "Install Apache Maven."

cd "$ROOT/backend"
mvn -q clean package
mkdir -p "$ROOT/build"
cp target/event-processor-1.0.0.jar "$ROOT/build/event-processor.zip"
echo "Built build/event-processor.zip"
