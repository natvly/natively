require 'json'
require 'digest'
require 'open3'
root = File.expand_path(__dir__)
bundle = File.expand_path('../..', root)
readme = File.join(root, 'README.md')
text = File.read(readme).sub('D9BFE4E1-20A3-4690-B16B-4072032E4964.png: use manifest for actual initial filename.', 'D9BFE4E1-20A3-4690-B16B-198841814A08.png: initial icon/actions-avatar idle.')
File.write(readme,text)
manifest = JSON.parse(File.read(File.join(bundle, 'candidate-manifest.json')))
errors = manifest.fetch('files').filter_map do |row|
  path = File.join(bundle, 'candidate', row.fetch('path'))
  actual = File.symlink?(path) ? Digest::SHA256.hexdigest(File.readlink(path)) : Digest::SHA256.file(path).hexdigest
  row.fetch('path') unless actual == row.fetch('sha256')
end
raise "sealed candidate modified #{errors}" unless errors.empty?
output,status = Open3.capture2('git','apply','--check','--whitespace=error-all',File.join(root,'supplemental-correction.patch'),chdir:File.join(bundle,'candidate'))
raise output unless status.success?
File.write(File.join(root,'sealed-candidate-reverification.json'), JSON.pretty_generate({verified_files:manifest.fetch('files').length,snapshot_sha256:manifest.fetch('snapshot_sha256'),hash_mismatches:errors,patch_check:true})+"\n")
rows = %w[
README.md supplemental-correction.patch correction-candidate-manifest.json
corrected-xs-owner-retest-result.json corrected-xs-owner-retest-compact.log
corrected-xs-body-disabled-result.json corrected-xs-body-disabled-compact.log
corrected-xs-submenu-return-result.json
corrected-xs-body-avatar-traversal-result.json
corrected-xs-action-confirmed-result.json corrected-xs-action-confirmed-compact.log
../current-voiceover-matrix.md
corrected-xs-action-replacement-result.json corrected-xs-action-replacement-compact.log
corrected-xs-check-both-directions-result.json
corrected-xs-dismiss-reopen-result.json corrected-xs-dismiss-reopen-compact.log
record-owner-retest.rb ../owner-observations.md ../README.md
corrected-source-verification.json actual-input-summary.json actual-input-compact.log
focused-restored-final.log search-before-corrected.log retained-before-identical-test.log
corrected-application-build-final.log corrected-iphone-build.log corrected-format.log
corrected-analyze.log corrected-pub-get.log retained-expanded-actual.log
sealed-input-checksums.txt sealed-candidate-reverification.json
finalize-report.rb seal-report.rb driver/ControlTests.swift application-corrected/lib/manual_acceptance.dart
application-corrected/ios/Runner/SceneDelegate.swift visuals-expanded/manifest.json
visuals-expanded/D9BFE4E1-20A3-4690-B16B-198841814A08.png
visuals-expanded/E0B0CD18-4D6A-42CA-8CEF-445FE56D931B.png
visuals-expanded/AA1C1564-14B9-4294-AA74-7B5073600301.png
visuals-expanded/ECDB35A1-9D5C-4FF0-A347-BFDEDF8759D0.png
]
File.write(File.join(root,'compact-evidence-checksums.txt'),rows.map { |path| "#{Digest::SHA256.file(File.join(root,path)).hexdigest}  #{path}\n" }.join)
puts "Verified #{manifest.fetch('files').length} sealed files unchanged; supplemental patch checks clean; #{rows.length} compact evidence hashes."
