# Task-scoped, read-only verification. Run from the repository root.
require 'digest'
require 'json'
require 'pathname'

root = Pathname.pwd
report = root.join('docs/tasks/app_bar_native_menu_2026-11-03/implementation/commit-review-resolution-2026-11-05')
api = report.parent.parent.join('api-compatibility-review-2026-11-04')
revisions = JSON.parse(report.join('historical-manifest-revisions.json').read)
manifest_path = root.join(revisions.fetch('manifest'))
raise 'Historical manifest changed' unless Digest::SHA256.file(manifest_path).hexdigest == revisions.fetch('original_manifest_sha256')

# Resolve exactly one declared base. Never search ancestors for a convenient hash.
manifest = JSON.parse(manifest_path.read)
base = root.join(revisions.fetch('path_base'))
raise 'Wrong manifest base' unless base == api
changed = []
manifest.fetch('files').each do |entry|
  file = base.join(entry.fetch('path')).cleanpath
  raise "Missing #{file}" unless file.file?
  changed << entry.fetch('path') unless Digest::SHA256.file(file).hexdigest == entry.fetch('sha256')
end
expected_changes = revisions.fetch('subsequent_document_revisions')
raise 'Unexpected historical revisions' unless changed.sort == expected_changes.map { |entry| entry.fetch('path') }.sort
expected_changes.each do |entry|
  raise "Revised document changed again: #{entry['path']}" unless Digest::SHA256.file(base.join(entry.fetch('path'))).hexdigest == entry.fetch('current_sha256')
end
raise 'Wrong parent README resolution' unless base.join('README.md').size == expected_changes.find { |entry| entry['path'] == 'README.md' }.fetch('current_bytes')

# Reconstruct the old files from the repaired links, then compare exact bytes.
links = JSON.parse(report.join('historical-link-repairs.json').read)
raise 'Expected 21 repairs' unless links.fetch('repairs').size == 21
links.fetch('snapshots').each do |snapshot|
  original = root.join(snapshot.fetch('snapshot')).binread
  raise 'Pre-repair snapshot changed' unless Digest::SHA256.hexdigest(original) == snapshot.fetch('sha256')
  reconstructed = root.join(snapshot.fetch('source')).binread
  links.fetch('repairs').select { |repair| repair['file'] == snapshot['source'] }.reverse_each do |repair|
    from = '(' + repair.fetch('after') + ')'
    to = '(' + repair.fetch('before') + ')'
    raise "Repair missing: #{from}" unless reconstructed.include?(from)
    reconstructed = reconstructed.sub(from, to)
  end
  raise 'Historical decision text changed' unless reconstructed == original
end

checked_links = 0
missing_links = []
markdown_files = Dir.glob('docs/tasks/app_bar_native_menu{_2026-11-03,_compose_assessment_2026-11-03}/**/*.md')
markdown_files += %w[docs/PLATFORM_CAPABILITIES.md docs/FFI_ABI.md docs/adr/0047-appbar-application-native-menus.md]
markdown_files.sort.each do |name|
  File.foreach(name).with_index(1) do |line, number|
    line.scan(/\[[^\]\n]*\]\(([^\)\n]+)\)/).each do |match|
      path = match.first.split('#', 2).first
      next if path.empty? || path.match?(/\A[a-z][a-z0-9+.-]*:/i)
      checked_links += 1
      target = Pathname.new(File.dirname(name)).join(path).cleanpath
      missing_links << { 'file' => name, 'line' => number, 'target' => path } unless target.exist?
    end
  end
end
raise "Broken links: #{missing_links.inspect}" unless missing_links.empty?

# A future integration must review this exact concurrent host dependency again if
# its bytes change; these hashes do not grant ownership of the extracted helpers.
dependency = JSON.parse(report.join('android-dependency-inventory.json').read)
host = root.join(dependency.fetch('path'))
raise 'Concurrent Android host snapshot changed' unless Digest::SHA256.file(host).hexdigest == dependency.fetch('current_sha256')
host_lines = host.readlines
dependency.fetch('helpers').each do |helper|
  body = host_lines[(helper.fetch('start_line') - 1)...helper.fetch('end_line')].join
  raise "Extracted helper changed: #{helper['helper']}" unless Digest::SHA256.hexdigest(body) == helper.fetch('body_sha256')
end

# The historical Compose/edit-menu probe is checked above (55 unchanged entries).
# Recheck final retained AND external raw evidence without relabeling it as new input.
acceptance = report.parent.join('remaining-acceptance-2026-11-05')
artifacts = JSON.parse(acceptance.join('artifact-manifest.json').read)
counts = {}
%w[retained external_raw].each do |key|
  rows = artifacts.fetch(key)
  rows.each do |entry|
    path = Pathname.new(entry.fetch('path'))
    path = acceptance.join(path) unless path.absolute?
    raise "Missing evidence: #{path}" unless path.file?
    raise "Changed evidence: #{path}" unless Digest::SHA256.file(path).hexdigest == entry.fetch('sha256')
    raise "Changed evidence size: #{path}" unless path.size == entry.fetch('bytes')
  end
  counts[key] = rows.size
end

result = {
  'historical_manifest_base' => revisions.fetch('path_base'),
  'historical_entries' => manifest.fetch('files').size,
  'explicit_subsequent_document_revisions' => changed,
  'unchanged_probe_entries' => revisions.fetch('unchanged_probe_entries'),
  'historical_link_repairs' => links.fetch('repairs').size,
  'historical_decision_bytes_preserved' => true,
  'relative_links_checked' => checked_links, 'missing_links' => missing_links,
  'concurrent_android_dependency_snapshot_verified' => true,
  'reused_acceptance_evidence_hashes' => counts,
  'runtime_acceptance' => 'NOT established by this verifier; older-iOS direct-opening conflict, actual older-runtime execution, VoiceOver and UIKit hardware-keyboard gates remain open'
}
output = JSON.pretty_generate(result) + "\n"
ARGV.empty? ? puts(output) : File.write(ARGV.fetch(0), output)
