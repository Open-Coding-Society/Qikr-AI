extends RefCounted
## Stands in for the API sync that comes later. Like a real one it answers
## after a wait, as an HTTP request would.

var url := ""
var host: Node = null
var online := true
var received: Array = []


func setup(config: Dictionary, service: Node) -> void:
	url = config.get("backend_url", "")
	host = service


func push_result(result: Dictionary) -> bool:
	await Engine.get_main_loop().process_frame
	if not online:
		return false
	received.append(result)
	return true
