class_name WorldGenJob
extends Node
## Runs the world generator on another thread, one request at a time, so the screen stays alive. The generator and its
## rules are only read, and the result is handed over after the thread has ended.

## SimResult as WorldGenerator.generate gives it.
signal finished(result: SimResult)

const NO_TASK := -1

var _task := NO_TASK
var _request: WorldGenRequest
var _result: SimResult


## False (and nothing happens) while another request is running.
func start(generator: WorldGenerator, request: WorldGenRequest) -> bool:
	if is_busy():
		return false
	_request = request
	_task = WorkerThreadPool.add_task(_run.bind(generator, request), false, "world generator")
	return true


func is_busy() -> bool:
	return _task != NO_TASK


func _process(_delta: float) -> void:
	if is_busy() and WorkerThreadPool.is_task_completed(_task):
		var result := _end()
		finished.emit(result)


## Leaving the screen stops the work; the thread must have ended before its data goes away.
func _exit_tree() -> void:
	if is_busy():
		_request.cancel()
		_end()


func _run(generator: WorldGenerator, request: WorldGenRequest) -> void:
	_result = generator.generate(request)


func _end() -> SimResult:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = NO_TASK
	var result := _result
	_result = null
	_request = null
	return result
