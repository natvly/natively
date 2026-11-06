#!/usr/bin/env ruby
# Independent commit audit. Run at the exported repository root; pass the
# pre-amendment generated Dart file, obtained from the recorded parent commit.
require 'json'
require 'digest'
require 'set'
require 'uri'

def check(condition, message)
  abort message unless condition
end

def declarations(path)
  matches = File.read(path).scan(/static const (\w+) = SFSymbol\._\((.*?)\);/m)
  result = matches.to_h.transform_values { |args| args.gsub(/\s+/, ' ') }
  check(result.length == matches.length, "Duplicate identifier: #{path}")
  result
end

baseline = declarations(ARGV.fetch(0))
current = declarations('packages/natively_widgets/lib/src/sf_symbols.g.dart')
check(baseline.length == 6171, 'Expected 6,171 previous declarations')
check(current.length == 9524, 'Expected 9,524 current declarations')
baseline.each do |identifier, arguments|
  check(current[identifier] == arguments, "Changed previous declaration: #{identifier}")
end
puts 'All 6,171 previous identifiers, names, versions and fixed-direction arguments preserved.'

snapshot = JSON.parse(File.read('tool/icon_catalogues/sf_symbols.json'))
source = snapshot.fetch('sourceData')
inventory = source.fetch('symbols').keys.to_set
candidates = inventory | source.fetch('aliases').keys | source.fetch('legacyAliases').keys
entries = snapshot.fetch('entries')
admitted, excluded = entries.partition { |entry| entry.fetch('excluded').empty? }
check(inventory.length == 9524, 'Public inventory count')
check(entries.map { |entry| entry.fetch('name') }.to_set == candidates, 'Candidate reconciliation')
check(admitted.map { |entry| entry.fetch('name') }.to_set == inventory, 'Public inventory admission')
check(excluded.length == 53, 'Expected 53 legacy-only exclusions')
ledger = File.read('tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md')
excluded.each do |entry|
  name = entry.fetch('name')
  reason = 'legacy-only alias absent from Apple public release inventory; no published iOS introduction'
  check(entry['introducedIn'].nil? && entry['excluded'] == [reason], "Unjustified exclusion: #{name}")
  check(ledger.include?("| `#{name}` | not published | #{reason} |"), "Missing ledger row: #{name}")
end
puts '9,524 public names admitted; all 53 additional candidates individually explained.'

# Hashes identify the reviewed compiled source snapshot. They do not assert a
# new native run or require the binary/download to be retained in the repository.
task = 'docs/tasks/sf_symbols_catalogue_2026-11-04'
manifest = File.join(task, 'evidence/source-manifest.sha256')
File.readlines(manifest, chomp: true).each do |line|
  expected, recorded = line.split(/\s+/, 2)
  basename = File.basename(recorded)
  path = case basename
         when 'NativeProbe.swift', 'Info.plist' then File.join(task, basename)
         else File.join('native/ios/Sources/NativelyIos', basename)
         end
  check(Digest::SHA256.file(path).hexdigest == expected, "Reviewed source snapshot differs: #{path}")
end
puts 'All 17 reviewed native source/configuration hashes match this snapshot.'

# Audit local Markdown destinations and heading fragments in the catalogue
# guides and task reports, including preserved historical investigation files.
docs = Dir.glob("#{task}/*.md") +
       Dir.glob('docs/tasks/checkmark_bubble_2026-11-04/*.md') +
       %w[tool/icon_catalogues/README.md tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md
          docs/adr/0038-adaptive-native-icons.md docs/API_FIDELITY.md
          docs/SUPPORTED_SURFACE.md docs/COMPATIBILITY.md
          docs/PLATFORM_CAPABILITIES.md docs/FFI_ABI.md]
links = 0
docs.each do |path|
  File.read(path).scan(/\[[^\]]*\]\(([^)]+)\)/).flatten.each do |raw|
    target = raw.sub(/\A</, '').sub(/>\z/, '')
    next if target.match?(/\A(?:https?:|mailto:)/)
    file, fragment = target.split('#', 2)
    destination = file.empty? ? path : File.expand_path(URI::DEFAULT_PARSER.unescape(file), File.dirname(path))
    check(File.file?(destination), "Broken link in #{path}: #{target}")
    if fragment && destination.end_with?('.md')
      slugs = File.readlines(destination).map do |line|
        next unless line.match?(/\A\#{1,6} /)
        line.sub(/\A\#+ /, '').strip.downcase.gsub(/[^\p{Alnum}_ -]/, '').tr(' ', '-')
      end.compact
      check(slugs.include?(URI::DEFAULT_PARSER.unescape(fragment)), "Broken heading in #{path}: #{target}")
    end
    links += 1
  end
end
puts "#{links} catalogue/report local documentation links and heading fragments resolve."
