/*
	Plugins (2026-11-23): what the Plugins window (window 134) calls. Seeing the list needs a signed-in user who may change server
	settings (EditServerSetting) or the Manage plugins capability, and the window's token; turning a plugin on or off needs the blog's
	owner or a role with the Manage plugins capability (2026-12-10, given in Roles). The work is in models/services/Plugins.cfc.
*/
component displayName="Plugins" extends="ApiBase" output="false" hint="Plugins (2026-11-23): what the Plugins window calls. Called by the browser." {

	private boolean function allowed(required string csrfToken) output="false" {
		secureFunction("EditServerSetting,ManagePlugins");
		return len(arguments.csrfToken) and verifyCsrfToken(arguments.csrfToken);
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function refused() output="false" {
		return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
	}

	private string function notTheOwner() output="false" {
		return answer({ "success": false, "message": "Only the blog's owner, and people whose role has the Manage plugins capability, can turn plugins on and off. Roles shows which roles have it." });
	}

	remote string function getPlugins(string csrfToken = "") returnformat="plain" output="false" hint="Every plugin in the plugins folder, whether it is on, and whether this user may turn them on and off." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({
			"success": true,
			"plugins": application.blog.plugins.getPlugins(),
			"canManage": javaCast("boolean", application.blog.plugins.canManage()),
			"isOwner": javaCast("boolean", application.blog.plugins.isOwner())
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
			cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.name# adminAction #arguments.action#: #pluginError.message#");
			return answer({ "success": false, "message": "The plugin had a problem: " & pluginError.message });
		}
		return answer(isNull(result) or not isStruct(result) ? { "success": true } : result);
	}

	remote string function postEditorAction(string csrfToken = "", string name = "", string action = "", string data = "{}") returnformat="plain" output="false" hint="What a plugin's section in the post editor (postEditor.cfm, 2026-12-13) sends: calls the plugin's postEditorAction(action, data, plugin). Anyone who may edit or release posts may send it." {
		var instance = "";
		var input = {};
		var result = {};
		secureFunction("EditPost,ReleasePost");
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return refused();
		}
		instance = application.blog.plugins.getLoaded(arguments.name);
		if (not isObject(instance) or not structKeyExists(instance, "postEditorAction") or not reFind("^[A-Za-z][A-Za-z0-9_]{0,49}$", arguments.action)) {
			return answer({ "success": false, "message": "The plugin isn't on, or it doesn't take that." });
		}
		try {
			input = isJSON(arguments.data) ? deserializeJSON(arguments.data) : {};
			result = instance.postEditorAction(arguments.action, isStruct(input) ? input : {}, application.blog.plugins.getContext(arguments.name));
		} catch (any pluginError) {
			cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.name# postEditorAction #arguments.action#: #pluginError.message#");
			return answer({ "success": false, "message": "The plugin had a problem: " & pluginError.message });
		}
		return answer(isNull(result) or not isStruct(result) ? { "success": true } : result);
	}

}
