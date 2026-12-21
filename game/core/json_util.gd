class_name JsonUtil
## Quiet JSON parsing for untrusted or possibly-empty input (network bodies, tickets, save files).
## JSON.parse_string() prints an engine error for every malformed input, which lets a remote peer
## flood the logs; this returns null instead and leaves the decision to the caller.

static func parse(text: String) -> Variant:
	if text.is_empty():
		return null
	var j := JSON.new()
	if j.parse(text) != OK:
		return null
	return j.data
