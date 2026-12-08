Pod::Spec.new do |s|
  s.name = 'stackshift_support_calls'
  s.version = '0.1.0'
  s.summary = 'Flutter bridge for Stackshift Support in-app calls.'
  s.homepage = 'https://stackshift.cloud'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.author = 'Stackshift Cloud Limited'
  s.source = { :path => '.' }
  s.source_files = 'Classes/**/*.swift'
  s.platform = :ios, '16.0'
  s.swift_version = '5.9'
  s.dependency 'Flutter'
  s.dependency 'StackshiftSupportCalls', '~> 0.1.0'
end
