extends Node
##Headless flow test for death, respawn, checkpoints and game over.
##  godot --headless --fixed-fps 60 --path . res://Game/tools/FlowTest.tscn
##Exits 0 on success, 1 on failure.

var main: Node
var player: MoonCastPlayer2D
var manager: GameManager
var _t: float = 0.0
var _stage: int = 0
var _stage_t: float = 0.0
var _checkpoint_pos: Vector2 = Vector2.ZERO
var _ok: bool = true


func _ready() -> void:
	main = $Main
	await get_tree().process_frame
	manager = main.manager
	player = manager.player
	print("[FLOW] checkpoints spawned=", manager.checkpoints_spawned)


func _fail(message: String) -> void:
	_ok = false
	print("[FLOW] FAIL: ", message)


func _next_stage() -> void:
	_stage += 1
	_stage_t = _t


func _physics_process(delta: float) -> void:
	if player == null or manager == null:
		return
	_t += delta

	match _stage:
		0: #wait one second for the level to settle, then use a checkpoint
			if _t - _stage_t > 1.0:
				var checkpoint: Node2D = null
				for node in manager.level.find_children("*", "", true, false):
					if node.get_script() != null and node.get_script().resource_path.ends_with("checkpoint.gd"):
						checkpoint = node as Node2D
						break
				if checkpoint == null:
					_fail("no checkpoint node in level")
				else:
					player.global_position = checkpoint.global_position
					_checkpoint_pos = checkpoint.global_position + checkpoint.spawn_offset
					print("[FLOW] touched checkpoint at ", checkpoint.global_position)
				_next_stage()
		1: #verify the checkpoint moved the respawn point
			if _t - _stage_t > 0.5:
				if manager.checkpoint.distance_to(_checkpoint_pos) < 2.0:
					print("[FLOW] checkpoint set OK -> ", manager.checkpoint)
				else:
					_fail("checkpoint not set: %s vs %s" % [manager.checkpoint, _checkpoint_pos])
				manager.lives = 2
				player.global_position.y = manager.death_y + 100.0
				print("[FLOW] dropped into the pit with lives=2")
				_next_stage()
		2: #death -> respawn at the checkpoint
			if _t - _stage_t > 3.0:
				if manager.dead:
					_fail("still dead after respawn timer")
				elif manager.game_over:
					_fail("game over with lives left")
				elif player.global_position.distance_to(manager.checkpoint) > 80.0:
					_fail("respawned away from checkpoint: %s" % player.global_position)
				else:
					print("[FLOW] respawn OK at ", player.global_position, " lives=", manager.lives)
				manager.lives = 1
				player.global_position.y = manager.death_y + 100.0
				print("[FLOW] dropped into the pit with lives=1")
				_next_stage()
		3: #last life -> game over state, no scene reload
			if _t - _stage_t > 3.0:
				if manager.game_over and manager.lives == 0:
					print("[FLOW] game over OK")
					print("[FLOW] PASS" if _ok else "[FLOW] FAIL")
					get_tree().quit(0 if _ok else 1)
				else:
					_fail("game over flag not set (game_over=%s lives=%d)" % [
						str(manager.game_over), manager.lives])
					get_tree().quit(1)
