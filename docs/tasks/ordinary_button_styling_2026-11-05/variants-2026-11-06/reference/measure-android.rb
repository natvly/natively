require 'rexml/document'
require 'open3'
require 'json'
rows=[]
%w[light dark large].each do |theme|
 (1..4).each do |profile|
  [["application-#{theme}", 'android-input', "application-#{theme}-p#{profile}-m3.xml"], ["reference-#{theme}", 'android-reference', profile == 1 ? "reference-#{theme}-explicit-next-style.xml" : "reference-#{theme}-p#{profile-1}-explicit-next.xml"]].each do |name,dir,xml|
   doc=REXML::Document.new(File.read("#{dir}/#{xml}"))
   labels=dir=='android-input' ? ['Leading menu','Action ordinary','Action menu','Body ordinary','Body menu'] : ['Body ordinary','Body menu']
   labels.each do |label|
    node=REXML::XPath.match(doc,'//node').find { |n| n.attributes['content-desc']==label }
    raise "missing #{xml} #{label}" unless node
    x,y,r,b=node.attributes['bounds'].scan(/\d+/).map(&:to_i)
    image="#{dir}/#{name}-p#{profile}-m3.png"
    bounds,status=Open3.capture2('./pixels',image,'green',"#{x},#{y},#{r-x},#{b-y}",label)
    raise 'pixels failed' unless status.success?
    rows << { theme: theme, profile: profile, source: dir, label: label, frame: [x,y,r-x,b-y], painted: bounds.strip }
   end
  end
 end
end
File.write('checks/android-painted-bounds.json',JSON.pretty_generate(rows))
