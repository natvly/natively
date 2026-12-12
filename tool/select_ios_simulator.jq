["iPhone 17 Pro", "iPhone 17", "iPhone 16 Pro", "iPhone 16"] as $preferred
| [.devices | to_entries[]
   | select(.key | contains(".iOS-"))
   | (.key | split(".iOS-")[1] | capture("^(?<os>[0-9]+(-[0-9]+)*)").os | split("-") | map(tonumber)) as $version
   | .value[]
   | select(.isAvailable and (.name | startswith("iPhone")))
   | .name as $name
   | {version: $version, rank: ($preferred | index($name) // 99), udid}]
| group_by(.version) | last
| if . then min_by(.rank).udid else error("No available iPhone simulator found.") end
