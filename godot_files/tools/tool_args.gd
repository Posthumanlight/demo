extends RefCounted
## Command-line arguments of the tools: everything after `--`, as `--key=value` or `--flag`.


## Key -> its text, or true for a flag.
static func parse() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		var body := arg.trim_prefix("--")
		out[body.get_slice("=", 0)] = body.substr(body.find("=") + 1) if body.contains("=") else true
	return out
