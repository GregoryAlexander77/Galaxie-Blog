/**
 * Starts a new plugin: copies the example plugin to plugins/<name> and gives it the new name. plugins/README.md explains
 * every part.
 * .
 * {code:bash}
 * galaxie plugin create weather
 * galaxie plugin create name=weather title="Weather in the sidebar"
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @name The folder name: letters, digits, dashes and underscores, starting with a letter.
	 * @title What the Plugins window calls it.
	 * @author Who wrote it.
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(required string name, string title = "", string author = "", string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var example = "";
		var target = "";
		var manifest = {};
		var path = "";
		var text = "";
		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it.");
		}
		if (not helper.isPluginName(arguments.name)) {
			error("A plugin's name has to start with a letter and have only letters, digits, dashes and underscores (at most 50).");
		}
		example = root & "plugins/example/";
		target = root & "plugins/" & arguments.name & "/";
		if (not fileExists(example & "Plugin.cfc")) {
			error("The example plugin isn't in " & example & ", so there's nothing to copy.");
		}
		if (directoryExists(target)) {
			error("There's already a plugin folder named " & arguments.name & ".");
		}
		if (not len(arguments.title)) {
			arguments.title = uCase(left(arguments.name, 1)) & mid(arguments.name, 2, 50);
		}
		directoryCopy(example, target, true);

		manifest = deserializeJSON(fileRead(target & "plugin.json", "utf-8"));
		manifest["name"] = arguments.name;
		manifest["title"] = arguments.title;
		manifest["version"] = "0.1";
		manifest["author"] = len(arguments.author) ? arguments.author : "";
		manifest["description"] = "";
		manifest["homepage"] = "";
		fileWrite(target & "plugin.json", jsonText(manifest), "utf-8");

		// The example's own name in its code and comments becomes the new one (its address, its admin page's calls).
		for (path in ["Plugin.cfc", "admin.cfm"]) {
			if (fileExists(target & path)) {
				text = fileRead(target & path, "utf-8");
				text = replace(text, "/plugins/example/", "/plugins/" & arguments.name & "/", "all");
				text = replace(text, 'name: "example"', 'name: "' & arguments.name & '"', "all");
				text = replace(text, "The example plugin", "The " & arguments.title & " plugin", "all");
				text = replace(text, "the example plugin", "the " & arguments.title & " plugin", "all");
				fileWrite(target & path, text, "utf-8");
			}
		}

		print.greenLine("Made " & target);
		print.line("Next: change Plugin.cfc (it still does what the example does), then turn it on in the Plugins window.");
		print.line("plugins/README.md explains the events, settings and the rest.");
	}

	private string function jsonText(required struct manifest) {
		var key = "";
		var parts = [];
		for (key in ["name", "title", "version", "author", "description", "homepage", "requires"]) {
			if (structKeyExists(arguments.manifest, key)) {
				arrayAppend(parts, chr(9) & serializeJSON(key) & ": " & serializeJSON(toString(arguments.manifest[key])));
			}
		}
		return "{" & chr(10) & arrayToList(parts, "," & chr(10)) & chr(10) & "}" & chr(10);
	}

}
