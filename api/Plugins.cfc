/*
	Plugins (2026-11-23): what the Plugins window (window 134) calls. Seeing the list needs a signed-in user who may change server
	settings (EditServerSetting) and the window's token; turning a plugin on or off, and the option that lets administrators do it,
	need the blog's owner (or an administrator, when the owner allows it). The work is in models/services/Plugins.cfc.
*/
component displayName="Plugins" extends="ApiBase" output="false" hint="Plugins (2026-11-23): what the Plugins window calls. Called by the browser." {

	private boolean function allowed(required string csrfToken) output="false" {
		secureFunction("EditServerSetting");
		return len(arguments.csrfToken) and verifyCsrfToken(arguments.csrfToken);
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function refused() output="false" {
		return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
	}

	private string function notTheOwner() output="false" {
		return answer({ "success": false, "message": "Only the blog's owner can turn plugins on and off, unless the owner lets administrators do it." });
	}

	remote string function getPlugins(string csrfToken = "") returnformat="plain" output="false" hint="Every plugin in the plugins folder, whether it is on, and whether this user may turn them on and off." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({
			"success": true,
			"plugins": application.blog.plugins.getPlugins(),
			"canManage": javaCast("boolean", application.blog.plugins.canManage()),
			"isOwner": javaCast("boolean", application.blog.plugins.isOwner()),
			"administratorsMayManage": javaCast("boolean", application.blog.plugins.administratorsMayManage())
		});
	}

	remote string function enablePlugin(string csrfToken = "", string name = "") returnformat="plain" output="false" hint="Turns a plugin on." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not application.blog.plugins.canManage()) {
			return notTheOwner();
		}
		return answer(application.blog.plugins.enable(arguments.name, session.userName ?: ""));
	}

	remote string function disablePlugin(string csrfToken = "", string name = "") returnformat="plain" output="false" hint="Turns a plugin off. Its settings are kept." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not application.blog.plugins.canManage()) {
			return notTheOwner();
		}
		if (not application.blog.plugins.isPluginName(arguments.name)) {
			return answer({ "success": false, "message": "There's no plugin by that name." });
		}
		return answer(application.blog.plugins.disable(arguments.name, session.userName ?: ""));
	}

	remote string function pluginAction(string csrfToken = "", string name = "", string action = "", string data = "{}") returnformat="plain" output="false" hint="What a plugin's settings page sends: calls the plugin's adminAction(action, data, plugin) and answers with what it returns (a struct)." {
		var instance = "";
		var input = {};
		var result = {};
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not application.blog.plugins.canManage()) {
			return notTheOwner();
		}
		instance = application.blog.plugins.getLoaded(arguments.name);
		if (not isObject(instance) or not structKeyExists(instance, "adminAction") or not reFind("^[A-Za-z][A-Za-z0-9_]{0,49}$", arguments.action)) {
			return answer({ "success": false, "message": "The plugin isn't on, or it doesn't take that." });
		}
		try {
			input = isJSON(arguments.data) ? deserializeJSON(arguments.data) : {};
			result = instance.adminAction(arguments.action, isStruct(input) ? input : {}, application.blog.plugins.getContext(arguments.name));
		} catch (any pluginError) {
			cflog(file="galaxiePlugins", type="error", text="#arguments.name# adminAction #arguments.action#: #pluginError.message#");
			return answer({ "success": false, "message": "The plugin had a problem: " & pluginError.message });
		}
		return answer(isNull(result) or not isStruct(result) ? { "success": true } : result);
	}

	remote string function setAdministratorsMayManage(string csrfToken = "", boolean allow = false) returnformat="plain" output="false" hint="The owner's option: may administrators turn plugins on and off too?" {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not application.blog.plugins.isOwner()) {
			return answer({ "success": false, "message": "Only the blog's owner can change this." });
		}
		application.blog.plugins.setAdministratorsMayManage(arguments.allow);
		return answer({ "success": true });
	}

}
