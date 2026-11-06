require 'json'
require 'open3'
rows = []
[['application', 'variants-final-images', 'checks/ios-final-input.log', %w[light dark light-large]],
 ['reference', 'variants-images', 'checks/ios-input.log', %w[light dark]]].each do |source, dir, log, themes|
  attachments = JSON.parse(File.read("#{dir}/manifest.json")).flat_map { |entry| entry['attachments'] || [] }
  text = File.read(log)
  themes.each do |theme|
    (1..4).each do |profile|
      name = "#{source}-#{theme}-p#{profile}-m3"
      section = text.split("VARIANT AX #{name}:", 2)[1]&.split("\nVARIANT AX ", 2)&.first
      raise "missing AX #{name}" unless section
      item = attachments.find { |entry| entry['suggestedHumanReadableName'].start_with?(name + '_0_') }
      raise "missing image #{name}" unless item
      labels = source == 'application' ? ['Leading menu', 'Action ordinary', 'Action menu', 'Body ordinary', 'Body menu'] : ['Body ordinary', 'Body menu']
      labels.each do |label|
        line = section.lines.find { |s| s.include?("label: '#{label}'") }
        raise "missing #{name} #{label}" unless line
        points = line.match(/\{\{([\d.]+), ([\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}/).captures.map(&:to_f)
        frame = points.map { |n| (n * 3).round }
        result, status = Open3.capture2('./pixels', "#{dir}/#{item['exportedFileName']}", 'green', frame.join(','), label)
        raise 'pixels failed' unless status.success?
        rows << {source: source, theme: theme, profile: profile, image: item['exportedFileName'], label: label, nativeFramePoints: points, scannedFramePixels: frame, painted: result.strip}
      end
    end
  end
end
File.write('checks/ios-painted-bounds.json', JSON.pretty_generate(rows) + "\n")
puts "Measured #{rows.length} explicit-outline regions from actual screenshots"
