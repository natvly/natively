require 'json'
require 'digest'
require 'fileutils'
root = File.expand_path(__dir__)
bundle = File.expand_path('../..', root)
manifest = JSON.parse(File.read(File.join(bundle, 'candidate-manifest.json')))
paths = %w[
native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift
native/ios/Sources/NativelyIos/NativelyIosHost.swift
native/ios/Tests/NativelyIosTests/NativelyAppBarSearchTests.swift
native/ios/Tests/NativelyIosTests/NavigationPageTests.swift
]
original = manifest.fetch('files')
replacements = {}
paths.each do |path|
  source = File.join(root, 'native', path.delete_prefix('native/ios/'))
  replacements[path] = { 'sha256' => Digest::SHA256.file(source).hexdigest, 'bytes' => File.size(source) }
end
rows = original.map { |row| replacements.key?(row.fetch('path')) ? row.merge(replacements.fetch(row.fetch('path'))) : row }
identity = ->(files) { Digest::SHA256.hexdigest(files.sort_by { |row| row.fetch('path') }.map { |row| "#{row.fetch('mode')}\0#{row.fetch('path')}\0#{row.fetch('sha256')}\n" }.join) }
raise 'original identity mismatch' unless identity.call(original) == manifest.fetch('snapshot_sha256')
snapshot = { 'base' => manifest.fetch('base'), 'parent_snapshot_sha256' => manifest.fetch('snapshot_sha256'),
  'identity_algorithm' => manifest.fetch('identity_algorithm'), 'snapshot_sha256' => identity.call(rows),
  'changed_paths' => paths, 'note' => 'Virtual four-file overlay; sealed candidate remains unchanged. Test application fixture is separate.', 'files' => rows }
File.write(File.join(root, 'correction-candidate-manifest.json'), JSON.pretty_generate(snapshot) + "\n")
lines = File.readlines(File.join(root, 'corrected-simulator-navigation-intent.log'))
start = lines.rindex { |line| line.include?('mount A state=1') }
latest = lines[start..-1]
selections = latest.grep(/ selected /)
raise 'expected exactly eight selections' unless selections.length == 8
selections.each_with_index do |line, index|
  match = line.match(/generation=(\d+) callbackGeneration=(\d+) count=(\d+)/)
  raise "invalid callback #{line}" unless match && match[1] == match[2] && match[3].to_i == index + 1
end
opens = latest.grep(/ observation .* open=true /)
closes = latest.grep(/ observation .* open=false /)
raise 'expected eight open and close observations' unless opens.length == 8 && closes.length == 8
File.write(File.join(root, 'actual-input-compact.log'), latest.join)
summary = { 'provenance' => 'retained-expanded-actual.xcresult and corrected-simulator-navigation-intent.log latest mount only',
 'mount' => latest.first.strip, 'selection_count' => selections.length, 'open_observations' => opens.length,
 'close_observations' => closes.length, 'selection_events' => selections.map(&:strip),
 'snapshot_sha256' => snapshot.fetch('snapshot_sha256'), 'physical_voiceover_retest' => 'See corrected-xs-owner-retest-result.json for subsequent owner report and log limitations' }
File.write(File.join(root, 'actual-input-summary.json'), JSON.pretty_generate(summary) + "\n")
puts JSON.pretty_generate(summary)
