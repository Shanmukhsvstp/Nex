#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../ios/Runtime/ios"
archive=onnxruntime.1.23.0.nupkg
digest=cadbf21358de4b6002eddce08329465071271d52bb1483779f6f09670af281fc
if [[ ! -f "$archive" ]]; then
  curl --fail --location --retry 2 --proto '=https' --proto-redir '=https' \
    'https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/1.23.0/microsoft.ml.onnxruntime.1.23.0.nupkg' -o "$archive.part"
  echo "$digest  $archive.part" | shasum -a 256 -c -
  mv "$archive.part" "$archive"
fi
echo "$digest  $archive" | shasum -a 256 -c -
unzip -p "$archive" LICENSE > LICENSE
unzip -p "$archive" runtimes/ios/native/onnxruntime.xcframework.zip > runtime.zip
unzip -oq runtime.zip
