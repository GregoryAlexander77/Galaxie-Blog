/**
 * Lists the plugins in the blog's plugins folder, with what's wrong with any that can't be turned on. Whether a plugin is on
 * is kept in the blog's database: the Plugins window shows that and turns them on and off.
 * .
 * {code:bash}
 * galaxie plugin list
 * {code}
 */
component aliases="galaxie plugins" {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var plugin = {};
		var list = [];
		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it.");
		}
		list = helper.plugins(root);
		if (not arrayLen(list)) {
			print.line("There are no plugins in " & root & "plugins/. galaxie plugin create and a name starts one.");
			return;
		}
		for (plugin in list) {
			print.boldText(plugin.name).text("  " & plugin.title & (len(plugin.version) ? " " & plugin.version : "")).line();
			if (len(plugin.description)) {
				print.line("    " & plugin.description);
			}
			if (len(plugin.problem)) {
				print.redLine("    Can't be turned on: " & plugin.problem);
			}
		}
		print.line().line("Turn plugins on and off in the administrative site, in the Plugins window.");
	}

}
