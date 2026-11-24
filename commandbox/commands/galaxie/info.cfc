/**
 * Shows the Galaxie Blog in this folder: its version, whether it's installed and running, its plugins, and whether a newer
 * version is out.
 * .
 * {code:bash}
 * galaxie info
 * galaxie info --noCheck
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @directory The blog's folder (this folder when left out).
	 * @noCheck Don't ask GitHub for the newest version.
	 */
	function run(string directory = "", boolean noCheck = false) {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var version = {};
		var blogServer = {};
		var plugins = [];
		var newest = {};
		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it. Run this in the folder with Galaxie's Application.cfc.");
		}
		version = helper.filesVersion(root);
		print.boldLine("Galaxie Blog " & (len(version.name) ? version.name : version.version));
		print.line("Folder:     " & root);
		print.line("Installed:  " & (helper.isInstalled(root) ? "yes" : "not yet (the installer starts when the blog first opens)"));

		blogServer = helper.serverOf(root);
		if (blogServer.running) {
			print.line("Server:     running at " & blogServer.url);
		} else if (blogServer.found) {
			print.line("Server:     stopped (box server start)");
		} else {
			print.line("Server:     not started with CommandBox here (box server start)");
		}

		plugins = helper.plugins(root);
		print.line("Plugins:    " & (arrayLen(plugins) ? arrayLen(plugins) & " (" & arrayToList(plugins.map((p) => p.name), ", ") & ")" : "none") & ". Turn them on in the Plugins window.");
		if (helper.isGitCheckout(root)) {
			print.line("Git:        this folder is a Git checkout (update it with git pull, not galaxie update)");
		}

		if (not arguments.noCheck) {
			try {
				newest = helper.release();
				if (helper.compareVersions(version.version, newest.version) lt 0) {
					print.boldGreenLine("Newer:      " & newest.version & " is out (" & newest.published & "). Run galaxie update.");
				} else {
					print.line("Newest:     " & newest.version & ", so this blog is up to date.");
				}
			} catch (any checkError) {
				print.yellowLine("Newest:     couldn't ask GitHub (" & checkError.message & ")");
			}
		}
	}

}
