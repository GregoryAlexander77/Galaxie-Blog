/**
 * Puts a plugin into the blog's plugins folder, from a zip file, a folder, or the address of a zip. The zip can have the
 * plugin's files at its top or in one folder. Turn the plugin on in the Plugins window afterwards.
 * .
 * A plugin runs with everything the blog may do, so install only plugins you trust.
 * .
 * {code:bash}
 * galaxie plugin install ~/Downloads/weather.zip
 * galaxie plugin install ../my-plugins/weather
 * galaxie plugin install https://example.com/weather.zip
 * galaxie plugin install weather.zip --force
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @source A zip file, a folder, or an https address of a zip.
	 * @force Replace a plugin that's already there with the same name.
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(required string source, boolean force = false, string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var work = "";
		var from = "";
		var zipFile = "";
		var manifest = {};
		var name = "";
		var target = "";
		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it.");
		}
		work = helper.tempFolder("plugin");
		try {
			if (reFindNoCase("^https://", arguments.source)) {
				zipFile = work & "download.zip";
				print.line("Downloading " & arguments.source & " ...").toConsole();
				helper.download(arguments.source, zipFile);
			} else if (reFindNoCase("^http://", arguments.source)) {
				error("Use an https address: a plugin is code, and plain http can be changed on the way.");
			} else if (directoryExists(resolvePath(arguments.source))) {
				from = helper.normalize(resolvePath(arguments.source));
			} else if (fileExists(resolvePath(arguments.source))) {
				zipFile = resolvePath(arguments.source);
			} else {
				error("There's no file or folder " & arguments.source & ".");
			}

			if (len(zipFile)) {
				if (not helper.zipIsSafe(zipFile)) {
					error("That zip has names that would go outside its folder, so it isn't unpacked.");
				}
				cfzip(action = "unzip", file = zipFile, destination = work & "unzipped", overwrite = true);
				from = pluginFolderIn(work & "unzipped/");
				if (not len(from)) {
					error("That zip has no plugin.json at its top or in its one folder, so it isn't a Galaxie plugin.");
				}
			}
			if (not fileExists(from & "plugin.json")) {
				error("There's no plugin.json in " & from & ", so it isn't a Galaxie plugin.");
			}

			// Its name: plugin.json's name, else its folder's.
			try {
				manifest = deserializeJSON(fileRead(from & "plugin.json", "utf-8"));
			} catch (any readError) {
				error("Its plugin.json can't be read: " & readError.message);
			}
			name = isStruct(manifest) and len(trim(manifest.name ?: "")) ? trim(manifest.name) : listLast(left(from, len(from) - 1), "/");
			if (not helper.isPluginName(name)) {
				error("The plugin's name, " & name & ", has to start with a letter and have only letters, digits, dashes and underscores.");
			}
			if (not fileExists(from & "Plugin.cfc")) {
				error("There's no Plugin.cfc next to its plugin.json.");
			}
			local.info = helper.readManifest(from, name, helper.filesVersion(root).version);

			target = root & "plugins/" & name & "/";
			if (directoryExists(target)) {
				if (not arguments.force) {
					error("There's already a plugin named " & name & ". Add --force to replace it.");
				}
				directoryDelete(target, true);
			}
			directoryCopy(from, target, true);
		} finally {
			if (directoryExists(work)) {
				directoryDelete(work, true);
			}
		}

		print.greenLine("Installed " & local.info.title & (len(local.info.version) ? " " & local.info.version : "") & " in " & target);
		if (len(local.info.problem)) {
			print.yellowLine("But it can't be turned on yet: " & local.info.problem);
		} else {
			print.line("Turn it on in the administrative site, in the Plugins window." & (arguments.force ? " If it was on, sign in and open /?reinit=1 so the blog loads the new files." : ""));
		}
	}

	/**
	 * @hint The folder in an unpacked zip that has plugin.json: its top, or its only folder.
	 */
	private string function pluginFolderIn(required string unzipped) {
		var dirs = [];
		if (fileExists(arguments.unzipped & "plugin.json")) {
			return arguments.unzipped;
		}
		dirs = directoryList(arguments.unzipped, false, "name", "", "name asc", "dir");
		if (arrayLen(dirs) eq 1 and fileExists(arguments.unzipped & dirs[1] & "/plugin.json")) {
			return arguments.unzipped & dirs[1] & "/";
		}
		return "";
	}

}
