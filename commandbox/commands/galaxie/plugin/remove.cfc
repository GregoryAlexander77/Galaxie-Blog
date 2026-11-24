/**
 * Deletes a plugin's folder. Turn the plugin off in the Plugins window first, so it can tidy up after itself.
 * .
 * {code:bash}
 * galaxie plugin remove weather
 * galaxie plugin remove weather --force
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @name The plugin's folder name.
	 * @force Don't ask first.
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(required string name, boolean force = false, string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var target = "";
		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it.");
		}
		if (not helper.isPluginName(arguments.name)) {
			error("That isn't a plugin name.");
		}
		target = root & "plugins/" & arguments.name & "/";
		if (not fileExists(target & "plugin.json")) {
			error("There's no plugin named " & arguments.name & " in " & root & "plugins/.");
		}
		if (not arguments.force and not confirm("Delete " & target & " and everything in it? Turn it off in the Plugins window first. [y/n]")) {
			print.line("Nothing was deleted.");
			return;
		}
		directoryDelete(target, true);
		print.greenLine("Deleted " & target);
		print.line("Its settings stay in the blog's database, so putting it back later keeps them.");
	}

}
