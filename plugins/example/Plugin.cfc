/*
	The example plugin (2026-11-23). Copy this folder to start your own: rename the folder, then change plugin.json and this file.
	plugins/README.md explains every part. Galaxie calls:

		onEnable(plugin)                 once, when someone turns the plugin on (set things up here)
		onLoad(plugin)                   each time the blog starts with the plugin on (start listening here)
		onDisable(plugin)                once, when someone turns it off
		api(call)                        its answers at /api/v1/index.cfm/plugins/example/...  (optional)
		adminAction(action, data, plugin) what its settings page (admin.cfm) sends              (optional)

	"plugin" is a PluginContext (models/services/PluginContext.cfc): events, settings and the log, for this plugin only.
*/
component output="false" {

	public void function onEnable(required any plugin) {
		if (not len(arguments.plugin.getSetting("greeting"))) {
			arguments.plugin.setSetting("greeting", "Hello from the example plugin.");
		}
		arguments.plugin.log("Turned on.");
	}

	public void function onLoad(required any plugin) {
		// Every event; a real plugin listens only to the ones it needs, eg. "post.published".
		arguments.plugin.listen("*", "onAnyEvent");
		variables.plugin = arguments.plugin;
	}

	public void function onDisable(required any plugin) {
		arguments.plugin.log("Turned off.");
	}

	/**
	 * @hint Keeps a count and the last ten events in the plugin's settings.
	 */
	public void function onAnyEvent(required struct event) {
		var recent = deserializeJSON(variables.plugin.getSetting("recent", "[]"));
		arrayPrepend(recent, { "name": arguments.event.name, "occurred": arguments.event.occurred });
		if (arrayLen(recent) gt 10) {
			recent = arraySlice(recent, 1, 10);
		}
		variables.plugin.setSetting("recent", serializeJSON(recent));
		variables.plugin.setSetting("count", val(variables.plugin.getSetting("count", "0")) + 1);
	}

	/**
	 * @hint GET /plugins/example/ answers the greeting and the count. Anything else is "not found".
	 */
	public struct function api(required struct call) {
		if (arguments.call.method eq "GET" and arguments.call.path eq "/") {
			return { "status": 200, "body": { "data": {
				"greeting": arguments.call.plugin.getSetting("greeting"),
				"events": javaCast("int", val(arguments.call.plugin.getSetting("count", "0")))
			} } };
		}
		return { "status": 404, "body": { "error": { "code": "not_found", "message": "The example plugin only answers at /plugins/example/." } } };
	}

	/**
	 * @hint What admin.cfm sends: "save" with { greeting }, "reset" to start counting again.
	 */
	public struct function adminAction(required string action, required struct data, required any plugin) {
		switch (arguments.action) {
			case "save":
				arguments.plugin.setSetting("greeting", left(trim(arguments.data.greeting ?: ""), 200));
				return { "success": true, "message": "Saved." };
			case "reset":
				arguments.plugin.setSetting("count", "0");
				arguments.plugin.setSetting("recent", "[]");
				return { "success": true, "message": "The count starts again from zero." };
		}
		return { "success": false, "message": "The example plugin doesn't know " & arguments.action & "." };
	}

}
