extends Node

const UIStyle = preload("res://ui_style.gd")

# Deployed GCP VM HTTPS endpoint.
# You can also override locally via the CATGAME_API_URL env var or user://backend_config.json.
const DEFAULT_API_BASE_URL: String = "https://catgame.al"
const IDENTITY_PATH: String = "user://backend_identity.json"
const CONFIG_PATH: String = "user://backend_config.json"

signal identity_ready(recovery_code: String)
signal registration_completed(ok: bool)
signal stats_loaded(data: Dictionary)
signal stats_fetch_completed(result: Dictionary)
signal cat_stats_loaded(data: Dictionary)
signal cat_stats_fetch_completed(result: Dictionary)
signal run_started(ok: bool)
signal run_finished(status: String, ok: bool)
signal run_share_ready(share_url: String)
signal profile_synced(ok: bool)

var api_base_url: String = DEFAULT_API_BASE_URL
var enabled: bool = true

var player_id: String = ""
var player_token: String = ""
var recovery_code: String = ""

var active_run_id: String = ""
var active_share_id: String = ""
var last_finished_run_id: String = ""
var last_finished_share_id: String = ""
var _registering: bool = false
var _starting_run: bool = false
var _flushing: bool = false
var _finishing_run: bool = false
var _syncing_profile: bool = false
var _fetching_stats: bool = false
var _fetching_cat_stats: bool = false
var _run_start_ms: int = 0
var _event_seq: int = 0
var _pending_events: Array[Dictionary] = []
var _pending_days: Dictionary = {}
var _pending_finish: Dictionary = {}
var _pending_profile_sync: bool = false
var _pending_wall_color_sync: String = ""
var _beacon_installed: bool = false
var _paste_hook_installed: bool = false
var _web_paste_cb = null
var _pending_paste_callback: Callable = Callable()


func _ready() -> void:
	_load_config()
	_load_identity()
	_install_web_beacon_hook()
	_install_web_paste_hook()
	if is_configured():
		if player_token.is_empty():
			ensure_registered()
		else:
			fetch_player_stats()


func is_configured() -> bool:
	if not enabled:
		return false
	var url = api_base_url.strip_edges()
	if url.is_empty():
		return false
	if url.contains("yourdomain.com"):
		return false
	return true


func get_platform() -> String:
	if OS.has_feature("web"):
		return "web_mobile" if UIStyle.is_mobile_web() else "web_desktop"
	return "desktop"


func get_recovery_code() -> String:
	return recovery_code


func _load_config() -> void:
	api_base_url = DEFAULT_API_BASE_URL
	var env_url = OS.get_environment("CATGAME_API_URL").strip_edges()
	if not env_url.is_empty():
		api_base_url = env_url.trim_suffix("/")
	if FileAccess.file_exists(CONFIG_PATH):
		var f = FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				if parsed.has("api_url") and not str(parsed["api_url"]).strip_edges().is_empty():
					api_base_url = str(parsed["api_url"]).strip_edges().trim_suffix("/")
				if parsed.has("enabled"):
					enabled = bool(parsed["enabled"])


func _load_identity() -> void:
	if not FileAccess.file_exists(IDENTITY_PATH):
		return
	var f = FileAccess.open(IDENTITY_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		player_id = str(parsed.get("player_id", ""))
		player_token = str(parsed.get("token", ""))
		recovery_code = str(parsed.get("recovery_code", ""))


func _save_identity() -> void:
	var f = FileAccess.open(IDENTITY_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"player_id": player_id,
		"token": player_token,
		"recovery_code": recovery_code,
	}, "\t"))
	f.close()


func _install_web_beacon_hook() -> void:
	if _beacon_installed or not OS.has_feature("web"):
		return
	_beacon_installed = true
	var js = """
	(function() {
		if (window.__catgameBeaconInstalled) return;
		window.__catgameBeaconInstalled = true;
		window.__catgameBeaconPayload = null;
		function fireBeacon() {
			var p = window.__catgameBeaconPayload;
			if (!p || !p.url || !p.body) return;
			try {
				if (navigator.sendBeacon) {
					navigator.sendBeacon(p.url, new Blob([p.body], { type: 'text/plain' }));
					window.__catgameBeaconPayload = null;
				}
			} catch (e) {}
		}
		window.addEventListener('pagehide', fireBeacon);
		document.addEventListener('visibilitychange', function() {
			if (document.visibilityState === 'hidden') {
				fireBeacon();
			}
		});
	})();
	"""
	JavaScriptBridge.eval(js)


func _install_web_paste_hook() -> void:
	if _paste_hook_installed or not OS.has_feature("web"):
		return
	_paste_hook_installed = true
	_web_paste_cb = JavaScriptBridge.create_callback(_on_web_paste)
	var win = JavaScriptBridge.get_interface("window")
	if win != null:
		win.__catgameOnPaste = _web_paste_cb
	var queued = JavaScriptBridge.eval(
		"(function(){ if (window.__catgamePasteQueue && window.__catgamePasteQueue.length) { var q = window.__catgamePasteQueue.slice(); window.__catgamePasteQueue.length = 0; return JSON.stringify(q); } return ''; })()"
	)
	if queued is String and not queued.is_empty():
		var parsed = JSON.parse_string(queued)
		if parsed is Array:
			for item in parsed:
				apply_pasted_text(str(item))


func request_web_paste(on_paste: Callable, title: String = "Paste Recovery Code", placeholder: String = "CAT-XXXX-XXXX-XXXX") -> void:
	_pending_paste_callback = on_paste
	if OS.has_feature("web"):
		_install_web_paste_hook()
		JavaScriptBridge.eval(
			"window.__catgameRequestPaste && window.__catgameRequestPaste(%s, %s);" % [
				JSON.stringify(title),
				JSON.stringify(placeholder),
			]
		)
	else:
		apply_pasted_text(DisplayServer.clipboard_get())


func clear_pending_paste() -> void:
	_pending_paste_callback = Callable()


func _on_web_paste(args: Array) -> void:
	if args.is_empty():
		return
	apply_pasted_text(str(args[0]))


func apply_pasted_text(raw_text: String) -> bool:
	if _pending_paste_callback.is_valid():
		var cb: Callable = _pending_paste_callback
		_pending_paste_callback = Callable()
		cb.call(raw_text)
		return true
	var vp = get_viewport()
	if vp == null:
		return false
	var focused = vp.gui_get_focus_owner()
	if focused is LineEdit and focused.editable:
		var clean_line: String = raw_text.replace("\r", "").replace("\n", "").replace("\t", "")
		if focused.name == "LinkCodeEdit":
			focused.text = clean_line.strip_edges()
			focused.caret_column = focused.text.length()
		else:
			if focused.has_selection():
				focused.delete_text(focused.get_selection_from_column(), focused.get_selection_to_column())
			focused.insert_text_at_caret(clean_line)
		return true
	if focused is TextEdit and focused.editable:
		if focused.name == "CatCode":
			focused.text = raw_text.replace("\r", "").replace("\n", "").replace("\t", "").strip_edges()
			focused.text_changed.emit()
		else:
			if focused.has_selection():
				focused.delete_selection()
			focused.insert_text_at_caret(raw_text)
		return true
	return false


func _update_web_beacon_payload() -> void:
	if not OS.has_feature("web") or not _beacon_installed:
		return
	if not is_configured() or active_run_id.is_empty() or player_token.is_empty():
		JavaScriptBridge.eval("window.__catgameBeaconPayload = null;")
		return
	if _pending_events.is_empty() and _pending_days.is_empty():
		JavaScriptBridge.eval("window.__catgameBeaconPayload = null;")
		return
	var body_dict = {
		"token": player_token,
		"events": _pending_events,
		"days": _sorted_pending_days(),
	}
	var payload_obj = {
		"url": "%s/v1/runs/%s/beacon" % [api_base_url.trim_suffix("/"), active_run_id],
		"body": JSON.stringify(body_dict),
	}
	JavaScriptBridge.eval("window.__catgameBeaconPayload = %s;" % JSON.stringify(payload_obj))


func _http_json(method: int, path: String, body = null, include_auth: bool = true) -> Dictionary:
	if not is_configured() or not is_inside_tree():
		return {"ok": false, "status": 0, "data": {}, "error": "Backend not configured"}

	var req = HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)

	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	if include_auth and not player_token.is_empty():
		headers.append("X-Player-Token: " + player_token)

	var url = api_base_url.trim_suffix("/") + path
	var body_str = "" if body == null else JSON.stringify(body)
	var err = req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "data": {}, "error": "Request failed (%d)" % err}

	var result = await req.request_completed
	if is_instance_valid(req):
		req.queue_free()

	var transport_result: int = int(result[0])
	var status_code: int = int(result[1])
	var resp_body: PackedByteArray = result[3]
	var text = resp_body.get_string_from_utf8()
	var parsed = JSON.parse_string(text) if not text.is_empty() else {}
	var data: Dictionary = parsed if (parsed is Dictionary) else {}

	if transport_result != HTTPRequest.RESULT_SUCCESS or status_code < 200 or status_code >= 300:
		var detail = str(data.get("detail", "HTTP %d" % status_code))
		return {"ok": false, "status": status_code, "data": data, "error": detail}
	return {"ok": true, "status": status_code, "data": data, "error": ""}


func ensure_registered() -> void:
	if not is_configured():
		return
	if not player_token.is_empty():
		return
	if _registering:
		await registration_completed
		return
	_registering = true
	var uname = SaveManager.get_username().strip_edges() if has_node("/root/SaveManager") else ""
	var cname = SaveManager.get_catname().strip_edges() if has_node("/root/SaveManager") else ""
	var wcolor = SaveManager.get_wall_color() if (has_node("/root/SaveManager") and SaveManager.has_method("get_wall_color")) else ""
	var res = await _http_json(
		HTTPClient.METHOD_POST,
		"/v1/players/register",
		{
			"display_name": uname,
			"cat_name": cname,
			"wall_color": wcolor,
			"platform": get_platform(),
		},
		false
	)
	_registering = false
	var ok := bool(res["ok"])
	if ok:
		var d: Dictionary = res["data"]
		player_id = str(d.get("player_id", ""))
		player_token = str(d.get("token", ""))
		recovery_code = str(d.get("recovery_code", ""))
		_save_identity()
		emit_signal("identity_ready", recovery_code)
	emit_signal("registration_completed", ok)
	if ok:
		if _pending_profile_sync:
			_pending_profile_sync = false
			sync_profile(SaveManager.get_username(), SaveManager.get_catname())
		if not _pending_wall_color_sync.is_empty():
			var pending_wc := _pending_wall_color_sync
			_pending_wall_color_sync = ""
			sync_wall_color(pending_wc)
		fetch_player_stats()


func fetch_player_stats(replace_empty_names: bool = false) -> Dictionary:
	if not is_configured():
		return {"ok": false, "data": {}, "error": "Backend not configured"}
	if player_token.is_empty():
		await ensure_registered()
	if player_token.is_empty():
		return {"ok": false, "data": {}, "error": "Not registered"}

	while _starting_run:
		await run_started
	while _finishing_run:
		await run_finished

	if _fetching_stats and not replace_empty_names:
		return await stats_fetch_completed

	_fetching_stats = true
	var res = await _http_json(HTTPClient.METHOD_GET, "/v1/players/me/stats", null, true)
	_fetching_stats = false

	var out: Dictionary
	if res["ok"]:
		var d: Dictionary = res["data"]
		if has_node("/root/SaveManager") and SaveManager.has_method("apply_remote_stats"):
			SaveManager.apply_remote_stats(d, replace_empty_names)
		emit_signal("stats_loaded", d)
		out = {"ok": true, "data": d, "error": ""}
	else:
		out = {"ok": false, "data": {}, "error": str(res.get("error", "Could not fetch stats"))}
	emit_signal("stats_fetch_completed", out)
	return out


func fetch_player_cat_stats() -> Dictionary:
	if not is_configured():
		return {"ok": false, "data": {}, "error": "Backend not configured"}
	if player_token.is_empty():
		await ensure_registered()
	if player_token.is_empty():
		return {"ok": false, "data": {}, "error": "Not registered"}

	while _starting_run:
		await run_started
	while _finishing_run:
		await run_finished

	if _fetching_cat_stats:
		return await cat_stats_fetch_completed

	_fetching_cat_stats = true
	var res = await _http_json(HTTPClient.METHOD_GET, "/v1/players/me/cat-stats", null, true)
	_fetching_cat_stats = false

	var out: Dictionary
	if res["ok"]:
		var d: Dictionary = res["data"]
		if has_node("/root/SaveManager") and SaveManager.has_method("apply_remote_cat_stats"):
			SaveManager.apply_remote_cat_stats(d)
		emit_signal("cat_stats_loaded", d)
		out = {"ok": true, "data": d, "error": ""}
	else:
		out = {"ok": false, "data": {}, "error": str(res.get("error", "Could not fetch cat stats"))}
	emit_signal("cat_stats_fetch_completed", out)
	return out


func sync_profile(display_name: String, cat_name: String) -> void:
	if not is_configured():
		return
	if player_token.is_empty():
		_pending_profile_sync = true
		await ensure_registered()
		return
	_syncing_profile = true
	var payload: Dictionary = {
		"display_name": display_name.strip_edges(),
		"cat_name": cat_name.strip_edges(),
	}
	if has_node("/root/SaveManager") and SaveManager.has_method("get_wall_color"):
		payload["wall_color"] = SaveManager.get_wall_color()
	var res = await _http_json(
		HTTPClient.METHOD_PATCH,
		"/v1/players/me",
		payload,
		true
	)
	_syncing_profile = false
	emit_signal("profile_synced", bool(res["ok"]))


func sync_wall_color(wall_color: String) -> void:
	var clean_color := wall_color.strip_edges().to_upper()
	if clean_color.is_empty() or not is_configured():
		return
	if player_token.is_empty():
		_pending_wall_color_sync = clean_color
		await ensure_registered()
		return
	var res = await _http_json(
		HTTPClient.METHOD_PATCH,
		"/v1/players/me",
		{"wall_color": clean_color},
		true
	)
	emit_signal("profile_synced", bool(res["ok"]))


func recover_account(code: String) -> Dictionary:
	if not is_configured():
		return {"ok": false, "error": "Backend URL is not configured yet."}
	var payload: Dictionary = {
		"recovery_code": code.strip_edges(),
		"platform": get_platform(),
	}
	if not player_token.is_empty():
		payload["merge_current_token"] = player_token

	var res = await _http_json(HTTPClient.METHOD_POST, "/v1/players/recover", payload, false)
	if not res["ok"]:
		return {"ok": false, "error": str(res.get("error", "Could not link recovery code."))}

	var d: Dictionary = res["data"]
	player_id = str(d.get("player_id", ""))
	player_token = str(d.get("token", ""))
	recovery_code = str(d.get("recovery_code", ""))
	_save_identity()
	emit_signal("identity_ready", recovery_code)

	var restored_user = str(d.get("display_name", "")).strip_edges()
	var restored_cat = str(d.get("cat_name", "")).strip_edges()
	var restored_wall = str(d.get("wall_color", "")).strip_edges()
	if has_node("/root/SaveManager"):
		SaveManager.save_username(restored_user)
		SaveManager.save_catname(restored_cat)
		if not restored_wall.is_empty() and SaveManager.has_method("set_wall_color"):
			SaveManager.set_wall_color(restored_wall, false)
		if SaveManager.has_method("clear_cat_stats"):
			SaveManager.clear_cat_stats()

	await fetch_player_stats(true)
	fetch_player_cat_stats()

	return {
		"ok": true,
		"player_id": player_id,
		"recovery_code": recovery_code,
		"display_name": restored_user,
		"cat_name": restored_cat,
		"merged_runs": int(d.get("merged_runs", 0)),
	}


func begin_run(scenario_id: int, scenario_code: String, shop_cats: Array[String], is_random: bool = false) -> void:
	active_run_id = ""
	active_share_id = ""
	last_finished_run_id = ""
	last_finished_share_id = ""
	_starting_run = false
	_flushing = false
	_run_start_ms = Time.get_ticks_msec()
	_event_seq = 0
	_pending_events.clear()
	_pending_days.clear()
	_pending_finish.clear()
	_update_web_beacon_payload()

	if not is_configured():
		return
	_start_run_async(scenario_id, scenario_code, shop_cats.duplicate(), is_random)


func _start_run_async(scenario_id: int, scenario_code: String, shop_cats: Array[String], is_random: bool = false) -> void:
	_starting_run = true
	if player_token.is_empty():
		await ensure_registered()
	if player_token.is_empty():
		_starting_run = false
		emit_signal("run_started", false)
		return

	var res = await _http_json(
		HTTPClient.METHOD_POST,
		"/v1/runs",
		{
			"scenario_id": scenario_id,
			"scenario_code": scenario_code,
			"is_random": is_random,
			"shop_cats": shop_cats,
			"platform": get_platform(),
		},
		true
	)
	_starting_run = false
	if not res["ok"]:
		_pending_finish.clear()
		emit_signal("run_started", false)
		return

	active_run_id = str(res["data"].get("run_id", ""))
	active_share_id = str(res["data"].get("share_id", ""))
	_update_web_beacon_payload()

	if not _pending_finish.is_empty():
		var fin = _pending_finish.duplicate(true)
		_pending_finish.clear()
		_finish_run_async(str(fin.get("status", "abandoned")), fin.get("summary", {}))
		emit_signal("run_started", true)
		return

	emit_signal("run_started", true)
	if not _pending_events.is_empty() or not _pending_days.is_empty():
		flush_now()


func log_action(day_num: int, phase: String, action_type: String, payload: Dictionary = {}) -> void:
	_event_seq += 1
	var elapsed = max(0, Time.get_ticks_msec() - _run_start_ms)
	_pending_events.append({
		"seq": _event_seq,
		"day_num": day_num,
		"phase": phase,
		"action_type": action_type,
		"elapsed_ms": elapsed,
		"payload": payload,
	})
	_update_web_beacon_payload()


func record_day_house(day_num: int, summary: Dictionary) -> void:
	var existing: Dictionary = _pending_days.get(day_num, {})
	var merged: Dictionary = {
		"day_num": day_num,
		"starting_pop": int(summary.get("starting_pop", existing.get("starting_pop", 0))),
		"starting_cash": int(summary.get("starting_cash", existing.get("starting_cash", 0))),
		"starting_tower_size": int(summary.get("starting_tower_size", existing.get("starting_tower_size", 5))),
		"starting_deck_size": int(summary.get("starting_deck_size", existing.get("starting_deck_size", 0))),
		"pop_earned": int(summary.get("pop_earned", 0)),
		"cash_earned": int(summary.get("cash_earned", 0)),
		"busted": bool(summary.get("busted", false)),
		"bust_reason": str(summary.get("bust_reason", "")),
		"won": bool(summary.get("won", false)),
		"stars_in_house": int(summary.get("stars_in_house", 0)),
		"cats_admitted": int(summary.get("cats_admitted", 0)),
		"final_noise": int(summary.get("final_noise", 0)),
		"iou_type": str(summary.get("iou_type", "")),
		"iou_penalty": int(summary.get("iou_penalty", 0)),
		"cats_bought": existing.get("cats_bought", []),
		"tower_upgrades": int(existing.get("tower_upgrades", 0)),
		"duration_ms": int(summary.get("duration_ms", existing.get("duration_ms", 0))),
	}
	_pending_days[day_num] = merged
	_update_web_beacon_payload()


func record_day_shop(day_num: int, cats_bought: Array[String], tower_upgrades: int) -> void:
	var existing: Dictionary = _pending_days.get(day_num, {
		"day_num": day_num,
		"starting_pop": 0,
		"starting_cash": 0,
		"starting_tower_size": 5,
		"starting_deck_size": 0,
		"pop_earned": 0,
		"cash_earned": 0,
		"busted": false,
		"bust_reason": "",
		"won": false,
		"stars_in_house": 0,
		"cats_admitted": 0,
		"final_noise": 0,
		"iou_type": "",
		"iou_penalty": 0,
		"duration_ms": 0,
	})
	existing["cats_bought"] = cats_bought.duplicate()
	existing["tower_upgrades"] = max(0, tower_upgrades)
	_pending_days[day_num] = existing
	_update_web_beacon_payload()


func _sorted_pending_days() -> Array[Dictionary]:
	var keys = _pending_days.keys()
	keys.sort()
	var out: Array[Dictionary] = []
	for k in keys:
		out.append(_pending_days[k])
	return out


func flush_now() -> void:
	if not is_configured() or active_run_id.is_empty() or _flushing:
		return
	if _pending_events.is_empty() and _pending_days.is_empty():
		return
	_flush_async()


func _flush_async() -> void:
	_flushing = true
	var run_id = active_run_id
	var events_batch: Array[Dictionary] = _pending_events.duplicate(true)
	var days_batch: Array[Dictionary] = _sorted_pending_days()
	var max_seq_sent: int = int(events_batch[-1]["seq"]) if not events_batch.is_empty() else 0
	var day_keys_sent: Array = _pending_days.keys().duplicate()

	var res = await _http_json(
		HTTPClient.METHOD_POST,
		"/v1/runs/%s/flush" % run_id,
		{
			"events": events_batch,
			"days": days_batch,
		},
		true
	)
	_flushing = false

	if res["ok"] and active_run_id == run_id:
		var remaining: Array[Dictionary] = []
		for ev in _pending_events:
			if int(ev.get("seq", 0)) > max_seq_sent:
				remaining.append(ev)
		_pending_events = remaining
		for dk in day_keys_sent:
			_pending_days.erase(dk)
		_update_web_beacon_payload()


func finish_run(status: String, summary: Dictionary) -> void:
	if not is_configured():
		return
	if active_run_id.is_empty():
		if _starting_run:
			_pending_finish = {"status": status, "summary": summary.duplicate(true)}
		return
	_finish_run_async(status, summary.duplicate(true))


func _finish_run_async(status: String, summary: Dictionary) -> void:
	var run_id = active_run_id
	var share_id = active_share_id
	var events_batch: Array[Dictionary] = _pending_events.duplicate(true)
	var days_batch: Array[Dictionary] = _sorted_pending_days()
	_pending_events.clear()
	_pending_days.clear()
	active_run_id = ""
	active_share_id = ""
	_update_web_beacon_payload()

	var payload: Dictionary = {
		"status": status,
		"days_played": int(summary.get("days_played", 0)),
		"days_failed": int(summary.get("days_failed", 0)),
		"final_tower_size": int(summary.get("final_tower_size", 5)),
		"final_deck": summary.get("final_deck", []),
		"badges_earned": summary.get("badges_earned", []),
		"total_popularity": int(summary.get("total_popularity", 0)),
		"total_cash": int(summary.get("total_cash", 0)),
		"best_pop_day": int(summary.get("best_pop_day", 0)),
		"best_cash_day": int(summary.get("best_cash_day", 0)),
		"time_seconds": int(summary.get("time_seconds", 0)),
		"winning_stars": int(summary.get("winning_stars", 0)),
		"summary_data": summary.get("summary_data", {}),
		"events": events_batch,
		"days": days_batch,
	}
	_finishing_run = true
	var res = await _http_json(HTTPClient.METHOD_POST, "/v1/runs/%s/finish" % run_id, payload, true)
	_finishing_run = false
	var ok := bool(res["ok"])
	if ok:
		var resp_share: String = str(res["data"].get("share_id", "")).strip_edges()
		last_finished_run_id = run_id
		last_finished_share_id = resp_share if not resp_share.is_empty() else share_id
		if not last_finished_share_id.is_empty():
			emit_signal("run_share_ready", get_run_share_url(last_finished_share_id))
	emit_signal("run_finished", status, ok)
	if ok and (status == "won" or status == "lost"):
		fetch_player_stats()


func get_run_share_url(share_key: String) -> String:
	var clean := share_key.strip_edges()
	if clean.is_empty():
		return ""
	return "%s/runs/%s" % [api_base_url.trim_suffix("/"), clean]


func get_ready_share_url() -> String:
	if not is_configured() or _starting_run or _finishing_run:
		return ""
	var existing_key: String = last_finished_share_id
	if existing_key.is_empty():
		existing_key = active_share_id
	if existing_key.is_empty():
		existing_key = last_finished_run_id
	return get_run_share_url(existing_key)


func ensure_run_share_url(stats: RunStats = null, won: bool = true) -> Dictionary:
	if not is_configured():
		return {"ok": false, "url": "", "share_id": "", "error": "Backend is not configured."}
	while _starting_run:
		await run_started
	while _finishing_run:
		await run_finished

	var existing_key: String = last_finished_share_id
	if existing_key.is_empty():
		existing_key = active_share_id
	if existing_key.is_empty():
		existing_key = last_finished_run_id
	if not existing_key.is_empty():
		return {
			"ok": true,
			"url": get_run_share_url(existing_key),
			"share_id": existing_key,
			"error": "",
		}

	if stats == null:
		return {"ok": false, "url": "", "share_id": "", "error": "No run available to share."}

	if player_token.is_empty():
		await ensure_registered()
	if player_token.is_empty():
		return {"ok": false, "url": "", "share_id": "", "error": "Could not connect to server."}

	var start_res = await _http_json(
		HTTPClient.METHOD_POST,
		"/v1/runs",
		{
			"scenario_id": int(stats.scenario),
			"scenario_code": str(stats.scenario_code),
			"is_random": bool(stats.is_random_scenario),
			"shop_cats": stats.shop_cats.duplicate(),
			"platform": get_platform(),
		},
		true
	)
	if not start_res["ok"]:
		return {"ok": false, "url": "", "share_id": "", "error": str(start_res.get("error", "Could not create run link."))}

	var new_run_id: String = str(start_res["data"].get("run_id", ""))
	var new_share_id: String = str(start_res["data"].get("share_id", ""))
	var deck_names: Array[String] = []
	for c in stats.cats:
		if c != null:
			var cname: String = RunStats.get_canonical_cat_name(c)
			if not cname.is_empty():
				deck_names.append(cname)

	var finish_res = await _http_json(
		HTTPClient.METHOD_POST,
		"/v1/runs/%s/finish" % new_run_id,
		{
			"status": "won" if won else "lost",
			"days_played": int(stats.days),
			"days_failed": int(stats.days_failed),
			"final_tower_size": int(stats.cat_tower_size),
			"final_deck": deck_names,
			"badges_earned": stats.get_all_earned_badge_ids(won),
			"total_popularity": int(stats.total_popularity),
			"total_cash": int(stats.total_cash),
			"best_pop_day": int(stats.best_pop_day),
			"best_cash_day": int(stats.best_cash_day),
			"time_seconds": int(stats.time_seconds),
			"winning_stars": int(stats.winning_stars),
			"summary_data": stats.to_backend_summary_dict(won),
			"events": [],
			"days": stats.to_backend_days_array(),
		},
		true
	)
	if finish_res["ok"]:
		var fin_share: String = str(finish_res["data"].get("share_id", "")).strip_edges()
		if not fin_share.is_empty():
			new_share_id = fin_share

	var final_key: String = new_share_id if not new_share_id.is_empty() else new_run_id
	if final_key.is_empty():
		return {"ok": false, "url": "", "share_id": "", "error": "Could not generate share link."}

	last_finished_run_id = new_run_id
	last_finished_share_id = final_key
	var url := get_run_share_url(final_key)
	emit_signal("run_share_ready", url)
	return {"ok": true, "url": url, "share_id": final_key, "error": ""}


func share_or_copy_run_url(url: String, title: String = "CatGame Run Summary", share_text: String = "") -> String:
	var clean_url := url.strip_edges()
	if clean_url.is_empty():
		return ""
	DisplayServer.clipboard_set(clean_url)
	if OS.has_feature("web"):
		var use_native_share := UIStyle.is_mobile_web()
		var js = """
		(function(url, title, text, preferShare) {
			function fallbackCopy(val) {
				try {
					if (navigator.clipboard && navigator.clipboard.writeText) {
						navigator.clipboard.writeText(val).catch(function(){});
						return true;
					}
				} catch (e) {}
				try {
					var ta = document.createElement('textarea');
					ta.value = val;
					ta.style.position = 'fixed';
					ta.style.opacity = '0';
					document.body.appendChild(ta);
					ta.focus();
					ta.select();
					document.execCommand('copy');
					document.body.removeChild(ta);
					return true;
				} catch (e) { return false; }
			}
			if (preferShare && navigator.share) {
				navigator.share({ title: title, text: text, url: url }).catch(function(err) {
					if (!err || err.name !== 'AbortError') fallbackCopy(url);
				});
				return 'shared';
			}
			fallbackCopy(url);
			return 'copied';
		})(%s, %s, %s, %s);
		""" % [
			JSON.stringify(clean_url),
			JSON.stringify(title),
			JSON.stringify(share_text),
			"true" if use_native_share else "false",
		]
		var res = JavaScriptBridge.eval(js)
		if res is String and res == "shared":
			return "shared"
	return "copied"


func _normalize_leaderboard_scores(data: Dictionary) -> Array:
	var raw_scores = data.get("scores", [])
	if not (raw_scores is Array):
		return []
	var out: Array = []
	for item in raw_scores:
		if item is Dictionary:
			out.append({
				"rank": int(item.get("rank", out.size() + 1)),
				"player_name": str(item.get("player_name", "")),
				"score": int(item.get("days_left", item.get("score", 0))),
				"days_left": int(item.get("days_left", item.get("score", 0))),
				"days_played": int(item.get("days_played", 0)),
				"time_seconds": int(item.get("time_seconds", 0)),
				"timestamp": int(item.get("timestamp", 0)),
			})
	return out


func _normalize_leaderboard_streaks(data: Dictionary) -> Array:
	var raw_streaks = data.get("streaks", [])
	if not (raw_streaks is Array):
		return []
	var out: Array = []
	for item in raw_streaks:
		if item is Dictionary:
			out.append({
				"rank": int(item.get("rank", out.size() + 1)),
				"player_name": str(item.get("player_name", "")),
				"best_streak": int(item.get("best_streak", 0)),
				"current_streak": int(item.get("current_streak", 0)),
				"wins": int(item.get("wins", 0)),
				"timestamp": int(item.get("timestamp", 0)),
			})
	return out


func fetch_preset_leaderboard_data(scenario_id: int, limit: int = 50) -> Dictionary:
	if not is_configured():
		return {"scores": [], "streaks": []}
	while _starting_run:
		await run_started
	while _finishing_run:
		await run_finished
	while _syncing_profile:
		await profile_synced
	var res = await _http_json(
		HTTPClient.METHOD_GET,
		"/v1/leaderboards/preset/%d?limit=%d" % [scenario_id, limit],
		null,
		false
	)
	if not res["ok"]:
		return {"scores": [], "streaks": []}
	return {
		"scores": _normalize_leaderboard_scores(res["data"]),
		"streaks": _normalize_leaderboard_streaks(res["data"]),
	}


func fetch_preset_leaderboard(scenario_id: int, limit: int = 50) -> Array:
	var data: Dictionary = await fetch_preset_leaderboard_data(scenario_id, limit)
	return data.get("scores", [])


func fetch_custom_leaderboard_data(scenario_code: String, limit: int = 50) -> Dictionary:
	var trimmed = scenario_code.strip_edges()
	if not is_configured() or trimmed.is_empty():
		return {"scores": [], "streaks": []}
	while _starting_run:
		await run_started
	while _finishing_run:
		await run_finished
	while _syncing_profile:
		await profile_synced
	var res = await _http_json(
		HTTPClient.METHOD_GET,
		"/v1/leaderboards/custom/%s?limit=%d" % [trimmed.uri_encode(), limit],
		null,
		false
	)
	if not res["ok"]:
		return {"scores": [], "streaks": []}
	return {
		"scores": _normalize_leaderboard_scores(res["data"]),
		"streaks": _normalize_leaderboard_streaks(res["data"]),
	}


func fetch_custom_leaderboard(scenario_code: String, limit: int = 50) -> Array:
	var data: Dictionary = await fetch_custom_leaderboard_data(scenario_code, limit)
	return data.get("scores", [])
