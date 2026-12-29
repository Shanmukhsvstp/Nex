# The Dart plugin calls the C API via FFI and has no Objective-C wrapper code.
Pod::Spec.new do |s|
  s.name = 'onnxruntime_v2'
  s.version = '1.23.0'
  s.summary = 'ONNX Runtime C API for the Nex Dart FFI plugin'
  s.homepage = 'https://github.com/microsoft/onnxruntime'
  s.author = 'Microsoft'
  s.license = { :type => 'MIT', :file => 'LICENSE' }
  s.source = { :path => '.' }
  s.platform = :ios, '15.1'
  s.vendored_frameworks = 'onnxruntime.xcframework'
  s.libraries = 'c++'
  s.weak_frameworks = 'CoreML'
  s.static_framework = true
end
