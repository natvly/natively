#!/usr/bin/env ruby
require 'digest'
require 'json'
require 'uri'

task_root = __dir__
manifest = JSON.parse(File.read(File.join(task_root, 'manifest.json')))

manifest.fetch('retained_files').each do |entry|
  path = File.join(task_root, entry.fetch('path'))
  raise "Missing retained file: #{path}" unless File.file?(path)
  raise "Changed retained file: #{path}" unless Digest::SHA256.file(path).hexdigest == entry.fetch('sha256')
end

links = 0
File.read(File.join(task_root, 'README.md')).scan(/\]\(([^)]+)\)/).flatten.each do |target|
  next if target.match?(/\Ahttps?:/)

  path = URI::DEFAULT_PARSER.unescape(target.split('#', 2).first)
  raise "Missing link: #{target}" unless File.exist?(File.expand_path(path, task_root))
  links += 1
end

whitespace_files = Dir.glob(File.join(task_root, '**', '*')).select do |path|
  File.file?(path) && File.extname(path) != '.png'
end
whitespace_files.each do |path|
  File.readlines(path).each_with_index do |line, index|
    raise "Trailing whitespace: #{path}:#{index + 1}" if line.match?(/[ \t]+\r?\n\z/)
  end
end

external_count = 0
if ARGV.include?('--external')
  external = JSON.parse(File.read(File.join(task_root, 'external-artifacts.json')))
  external.fetch('raw_files').each do |entry|
    path = entry.fetch('path')
    raise "Missing external artifact: #{path}" unless File.file?(path)
    raise "Changed external artifact: #{path}" unless Digest::SHA256.file(path).hexdigest == entry.fetch('sha256')
    external_count += 1
  end
end

puts JSON.pretty_generate({
  retained_files_verified: manifest.fetch('retained_files').size,
  relative_links_verified: links,
  text_files_checked_for_whitespace: whitespace_files.size,
  external_files_verified: external_count,
  runtime_acceptance: 'Not established. Independent iOS26.4 negative candidate evidence only.'
})
