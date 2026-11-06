require 'json'
require 'digest'
root=File.expand_path(__dir__)
lines=File.readlines(File.join(root,'corrected-xs-owner-retest-navigation-intent.log'))
start=lines.rindex { |line| line.include?('mount A state=1') }
latest=lines[start..-1]
File.write(File.join(root,'corrected-xs-owner-retest-compact.log'),latest.join)
record={
  device:'iPhone XS',ios:'18.7.11 (22H384)',build:'supplemental corrected version4',
  source_snapshot:'622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040',
  owner_exact_response:'Everything worked fine',
  owner_report:{actions_avatar_discovery_open_selection:'pass',retained_leading_avatar_open_selection:'pass'},
  log_corroboration:{
    retained_leading_avatar:'open 1793896393.161225; current selection 1793896398.871377 count=1; close 1793896399.42158; later separate open/selection count=2',
    actions_avatar:'open 1793896464.784891; close 1793896467.98681; no action-selection entry in retrieved log',
    current_callbacks:'Two leading selections belong to distinct openings; generation=0 callbackGeneration=0',
    excluded:'Arm/push/pop inputs were outside requested batch and are not new overlap acceptance'
  },
  limitations:['Exact post-selection speech/focus not reported','Action-avatar selection accepted as owner observation; callback delivery not independently corroborated by this log','Original VoiceOver/FKA settings and restoration unconfirmed']
}
File.write(File.join(root,'corrected-xs-owner-retest-result.json'),JSON.pretty_generate(record)+"\n")
report=File.join(root,'README.md')
text=File.read(report)
text=text.sub('Corrected\niPhone VoiceOver retest pending.', 'Corrected\niPhone VoiceOver retest reported passed by the owner.')
text=text.sub('Corrected iPhone VoiceOver retest pending.', 'Corrected iPhone VoiceOver retest reported passed by the owner.')
text=text.sub('Status: corrections and focused simulator input verified in isolation. Corrected\niPhone VoiceOver retest pending.', 'Status: corrections and focused simulator input verified in isolation. Corrected\niPhone VoiceOver retest reported passed by the owner.')
text=text.sub('| Corrected XS VoiceOver input | Pending owner report; app attachment/property snapshots alone are not acceptance |', '| Corrected XS VoiceOver input | Owner reports both corrected sequences pass; log corroborates leading selection and actions opening, but not an actions-selection callback |')
text=text.sub("Hardware keyboard remains outstanding by owner choice. Physical VoiceOver still\nneeds corrected action-avatar discovery/open/select and retained leading-avatar\nopen/select, as well as uncovered body-icon/action-icon, no-selection dismissal,", "Hardware keyboard remains outstanding by owner choice. Corrected action-avatar\ndiscovery/open/select and retained leading-avatar open/select are owner-reported\npasses. Physical VoiceOver still needs uncovered body-icon/action-icon, no-selection dismissal,")
text=text.sub("The owner has been asked for only the\ntwo corrected failure sequences. No acceptance inferred from silence.", "The owner reports both corrected failure sequences worked. Exact focus speech\nwas not supplied. The retrieved log confirms both openings and leading selections;\nit contains no action-avatar selection callback. That part is owner observation,\nnot independently verified single callback delivery.")
text=text.sub("open pending the corrected physical retest and explicit treatment of remaining\naccessibility/keyboard gaps.", "open pending explicit treatment of remaining accessibility/keyboard gaps and\nadoption/revalidation of this supplemental source snapshot.")
text=text.sub("No overlap or Android device sequence\nwas repeated;", "No automated overlap or Android device sequence\nwas repeated; unsolicited owner Arm/push/pop inputs in the latest log are excluded;")
text += <<~TEXT

  ## Corrected physical retest result

  Owner's exact response: “Everything worked fine.” Accept the two requested
  corrected discovery/open/selection sequences as owner-reported passes. Do not
  infer exact speech, decorative traversal or focus restoration from that answer.
  corrected-xs-owner-retest-result.json and corrected-xs-owner-retest-compact.log
  retain provenance and the specific callback-evidence limitation. Both historical
  failures remain preserved. No repeated test is required merely because the owner
  gave a concise response.
TEXT
File.write(report,text.gsub('Corrected\niPhone','Corrected\niPhone'))
parent=File.expand_path('..',root)
File.open(File.join(parent,'owner-observations.md'),'a') do |f|
 f.puts <<~TEXT

  ## Corrected build4 physical retest — owner reports pass

  Owner's exact response to the two focused corrected sequences:
  > Everything worked fine

  Accept actions-avatar discovery/open/selection and retained leading-avatar
  opening/selection as owner-reported passes on the same XS/iOS18.7.11.
  Exact speech/focus and decorative duplicate stops were not reported; do not
  claim them. No unchanged checked/disabled-row sequence was requested again.

  Fresh app-only retrieval:
  retained-correction/corrected-xs-owner-retest-navigation-intent.log.
  Latest mount remains 1793895079.283003. Leading avatar opens at
  1793896393.161225; selection at 1793896398.871377 has matching generation0/
  callbackGeneration0, count1, and closes at 1793896399.42158. A separate later
  opening selects once at 1793896419.753607 (count2), then closes.
  Actions avatar opens at 1793896464.784891 and closes at 1793896467.98681.
  No actions-selection callback appears in this retrieval, so its selection is
  owner-observed rather than independently corroborated callback delivery.
  Do not interpret this evidence gap alone as a new implementation failure.

  Unrequested Arm/push/pop inputs appear between these events. They are excluded
  from this batch and from eligible-overlap acceptance; the five completed
  overlap sequences remain reused. Settings/restoration remain unconfirmed.
 TEXT
end
File.open(File.join(parent,'README.md'),'a') do |f|
 f.puts <<~TEXT

  ## Corrected physical retest — owner-reported pass

  The owner answered “Everything worked fine” for the two corrected failure
  sequences. Actions-avatar discovery/open/select and retained leading-avatar
  open/select are now owner-reported passes. The app log corroborates both
  openings and leading current selections; it does not independently corroborate
  an actions-selection callback. Exact spoken focus remains unrecorded.
  See retained-correction/corrected-xs-owner-retest-result.json and
  owner-observations.md. Other keyboard/VoiceOver gaps and Phase15 remain open.
 TEXT
end
puts JSON.pretty_generate(record)
