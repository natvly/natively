#!/usr/bin/env ruby
require 'json'
require 'digest'
require 'uri'

root = __dir__
manifest = JSON.parse(File.read(File.join(root, 'manifest.json')))
manifest.fetch('files').each do |entry|
  path = File.join(root, entry.fetch('path'))
  raise "Missing retained file: #{path}" unless File.file?(path)
  raise "Changed retained file: #{path}" unless Digest::SHA256.file(path).hexdigest == entry.fetch('sha256')
end

links = File.read(File.join(root, 'README.md')).scan(/\]\(([^)]+)\)/).flatten
links.reject { |target| target.start_with?('https:') }.each do |target|
  path = URI::DEFAULT_PARSER.unescape(target.split('#', 2).first)
  raise "Missing local link: #{target}" unless File.exist?(File.expand_path(path, root))
end

Dir.glob(File.join(root, '**', '*')).select { |path| File.file?(path) }.each do |path|
  File.readlines(path).each_with_index do |line, index|
    raise "Trailing whitespace: #{path}:#{index + 1}" if line.match?(/[\t ]+\r?\n\z/)
  end
end

build = JSON.parse(File.read(File.join(root, 'build-summary.json')))
build.fetch('source_hashes').each do |name, sha|
  raise "Source differs from compiled fixture: #{name}" unless Digest::SHA256.file(File.join(root, 'probe', name)).hexdigest == sha
end

if ARGV.include?('--external')
  external = build.fetch('external_build_log')
  raise 'External build log changed' unless Digest::SHA256.file(external.fetch('path')).hexdigest == external.fetch('sha256')
  raise 'Build marker missing' unless File.read(external.fetch('path')).include?('** TEST BUILD SUCCEEDED **')
end

puts JSON.pretty_generate({
  retained_files_verified: manifest.fetch('files').size,
  relative_links_verified: links.count { |target| !target.start_with?('https:') },
  compiled_source_hashes_verified: build.fetch('source_hashes').size,
  runtime_test_execution: false,
  older_ios_acceptance: 'Unverified; no eligible authorized runtime exists.'
})
