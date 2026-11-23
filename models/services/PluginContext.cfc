/*
	PluginContext (2026-11-23): what a plugin gets in onLoad(plugin), onEnable(plugin) and onDisable(plugin), and what its admin.cfm
	finds as the variable "plugin". Everything a plugin should need from Galaxie goes through here, so the inside of the blog can
	change without breaking plugins. See plugins/README.md.

		plugin.getName()                            the plugin's folder name
		plugin.listen("post.published", "onPost")   calls the plugin's own function onPost(event) when it happens ("*" = every event)
		plugin.getSetting("apiKey", "")             a setting of this plugin, or the default
		plugin.setSetting("apiKey", "abc")          saves one (up to 4,000 characters)
		plugin.log("Sent the post to Mastodon")     a line in the galaxiePlugins log, with the plugin's name
		plugin.getBlog()                            { name, url, version }
		plugin.getAssetUrl("logo.png")              the web address of plugins/<name>/assets/logo.png
*/
component displayName="PluginContext" output="false" hint="What a plugin gets from Galaxie (2026-11-23): events, settings, its log and a few facts about the blog." {

	public any function init(required string name, required any hooks, required any plugins) output="false" {
		variables.name = arguments.name;
		variables.hooks = arguments.hooks;
		variables.plugins = arguments.plugins;
		return this;
	}

	public string function getName() output="false" {
		return variables.name;
	}

	/**
	 * @hint Calls the plugin's function (by name) with the event { name, data, occurred } each time the event happens. "*" gets every event.
	 */
	public void function listen(required string eventName, required string functionName) output="false" {
		var pluginName = variables.name;
		var method = arguments.functionName;
		// A closure that finds the plugin when the event happens, so the listener never runs an instance that was turned off.
		variables.hooks.listen(arguments.eventName, function (event) {
			if (structKeyExists(application, "galaxiePlugins") and structKeyExists(application.galaxiePlugins, pluginName)) {
				invoke(application.galaxiePlugins[pluginName].instance, method, { event: arguments.event });
			}
		});
	}

	public string function getSetting(required string settingName, string defaultValue = "") output="false" {
		return variables.plugins.getSetting(variables.name, arguments.settingName, arguments.defaultValue);
	}

	public void function setSetting(required string settingName, required string value) output="false" {
		variables.plugins.setSetting(variables.name, arguments.settingName, arguments.value);
	}

	public void function log(required string text, string type = "information") output="false" {
		cflog(file="galaxiePlugins", type=arguments.type, text="#variables.name#: #left(arguments.text, 1000)#");
	}

	public struct function getBlog() output="false" {
		return { "name": toString(application.BlogDbObj.getBlogTitle()), "url": toString(application.blogHostUrl ?: ""), "version": toString(application.blog.getVersion()) };
	}

	public string function getAssetUrl(required string fileName) output="false" {
		return (application.baseUrl ?: "") & "/plugins/" & variables.name & "/assets/" & arguments.fileName;
	}

}
