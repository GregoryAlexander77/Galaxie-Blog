/**
 * Updates the Galaxie Blog in this folder to the newest version on GitHub, the way UPGRADING.md says: every file is copied
 * over the old one, except your own settings file, .env, robots.txt, server.json and .cfconfig.json, which are kept. Your posts,
 * pictures and plugins stay. A zip of the old files is saved first, next to the blog's folder.
 * .
 * Afterwards restart the server, sign in to the administrative site and press Update the database.
 * .
 * {code:bash}
 * galaxie update --check
 * galaxie update
 * galaxie update version=5.07
 * galaxie update from=D:/Downloads/Galaxie-Blog-5.08.zip
 * galaxie update --dryRun
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	// Your own copies are kept: never copied over when they're already there.
	variables.keep = "config/galaxie.ini.cfm,org/camden/blog/blog.ini.cfm,.env,robots.txt,server.json,.cfconfig.json";
	// Never copied from a release (Git's own files, and caches).
	variables.skip = "^(\.git/|\.github/|cache/)";

	/**
	 * @check Only say whether a newer version is out.
	 * @version The version to update to (the newest when left out). It can't be older than the blog's.
	 * @from A Galaxie zip you downloaded yourself, instead of asking GitHub.
	 * @dryRun Show what would be copied, and copy nothing.
	 * @noBackup Don't save a zip of the old files first.
	 * @force Update a Git checkout too, or to the same version again.
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(boolean check = false, string version = "", string from = "", boolean dryRun = false, boolean noBackup = false, boolean force = false, string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var current = {};
		var target = {};
		var work = "";
		var zipFile = "";
		var source = "";
		var newVersion = {};
		var counts = { copied: 0, added: 0, kept: 0 };
		var backupFile = "";

		if (not len(root)) {
			error("There's no Galaxie Blog in this folder or above it.");
		}
		current = helper.filesVersion(root);

		// What to update to.
		if (not len(arguments.from)) {
			try {
				target = helper.release(arguments.version);
			} catch (any releaseError) {
				error(releaseError.message);
			}
			local.compared = helper.compareVersions(current.version, target.version);
			if (local.compared lt 0) {
				print.boldGreenLine(target.version & " is out (" & target.published & "): " & target.title);
				print.line("This blog is " & current.version & ". What's new: " & target.pageUrl);
				if (arguments.check) {
					print.line("Run galaxie update to update it.");
					return;
				}
			} else {
				print.line("This blog is " & current.version & (local.compared eq 0 ? ", the newest version." : ", newer than " & target.version & " on GitHub."));
				if (arguments.check or local.compared gt 0 or not arguments.force) {
					return;
				}
			}
		} else if (arguments.check) {
			error("--check asks GitHub; leave out from=.");
		}

		if (helper.isGitCheckout(root) and not arguments.force) {
			error("This folder is a Git checkout: update it with git pull. (--force updates it anyway.)");
		}

		work = helper.tempFolder("update");
		try {
			// The new files.
			if (len(arguments.from)) {
				zipFile = resolvePath(arguments.from);
				if (not fileExists(zipFile)) {
					error("There's no file " & arguments.from & ".");
				}
			} else {
				zipFile = work & "galaxie.zip";
				print.line("Downloading Galaxie Blog " & target.version & " from GitHub (it's big: give it a minute) ...").toConsole();
				helper.download(target.zipUrl, zipFile);
			}
			if (not helper.zipIsSafe(zipFile)) {
				error("That zip has names that would go outside its folder, so it isn't unpacked.");
			}
			print.line("Unpacking ...").toConsole();
			cfzip(action = "unzip", file = zipFile, destination = work & "unzipped", overwrite = true);
			source = blogFolderIn(work & "unzipped/");
			if (not len(source)) {
				error("That zip has no Galaxie Blog in it (no Application.cfc with the blog's version file).");
			}
			newVersion = helper.filesVersion(source);
			if (helper.compareVersions(newVersion.version, current.version) lt 0 and not arguments.force) {
				error("The zip has " & newVersion.version & ", older than this blog's " & current.version & ". Going back needs the database from before, too: restore your backup instead.");
			}
			if (helper.compareVersions(newVersion.version, current.version) eq 0 and not arguments.force) {
				error("The zip has " & newVersion.version & ", the version this blog already has. --force copies it again.");
			}

			// A copy of the old files first.
			if (not arguments.dryRun and not arguments.noBackup) {
				backupFile = oldFilesBackup(root, current.version);
			}

			counts = copyFiles(source, root, arguments.dryRun);
		} finally {
			if (directoryExists(work)) {
				directoryDelete(work, true);
			}
		}

		if (arguments.dryRun) {
			print.line().boldLine("Nothing was copied (--dryRun).");
			print.line("It would copy " & counts.copied & " files over older ones, add " & counts.added & " new ones, and keep your own " & counts.kept & ".");
			return;
		}
		print.line();
		print.greenLine("Galaxie Blog " & current.version & " -> " & newVersion.version & ": " & counts.copied & " files replaced, " & counts.added & " added, your own " & counts.kept & " kept.");
		if (len(backupFile)) {
			print.line("The old files are in " & backupFile);
		}
		print.line().boldLine("Next:");
		print.line("1. Restart the blog: box server restart (or restart ColdFusion or Lucee). After a restart there's no ?reinit=1 to do.");
		print.line("2. Open the home page, then sign in to /admin/: when the database needs it, you're taken to Update the database. Press it.");
		print.line("3. Read UPGRADING.md for anything this version asks of you.");
	}

	/**
	 * @hint The folder in an unpacked zip that is the blog: its top, or its only folder (GitHub's zips have one).
	 */
	private string function blogFolderIn(required string unzipped) {
		var dirs = [];
		if (helper.isBlogFolder(arguments.unzipped)) {
			return arguments.unzipped;
		}
		dirs = directoryList(arguments.unzipped, false, "name", "", "name asc", "dir");
		if (arrayLen(dirs) eq 1 and helper.isBlogFolder(arguments.unzipped & dirs[1] & "/")) {
			return arguments.unzipped & dirs[1] & "/";
		}
		return "";
	}

	/**
	 * @hint Copies every file of the release over the blog, except the ones in variables.keep that the blog already has. { copied, added, kept }.
	 */
	private struct function copyFiles(required string source, required string root, required boolean dryRun) {
		var counts = { copied: 0, added: 0, kept: 0 };
		var files = directoryList(arguments.source, true, "path", "", "", "file");
		var path = "";
		var rel = "";
		var dest = "";
		for (path in files) {
			path = replace(path, "\", "/", "all");
			rel = mid(path, len(arguments.source) + 1, len(path));
			if (reFindNoCase(variables.skip, rel)) {
				continue;
			}
			dest = arguments.root & rel;
			if (listFindNoCase(variables.keep, rel) and fileExists(dest)) {
				counts.kept++;
				if (arguments.dryRun) {
					print.line("keep  " & rel);
				}
				continue;
			}
			if (fileExists(dest)) {
				counts.copied++;
			} else {
				counts.added++;
				if (arguments.dryRun) {
					print.line("add   " & rel);
				}
			}
			if (not arguments.dryRun) {
				if (not directoryExists(getDirectoryFromPath(dest))) {
					directoryCreate(getDirectoryFromPath(dest), true, true);
				}
				fileCopy(path, dest);
			}
		}
		return counts;
	}

	/**
	 * @hint Zips the blog's files, without the enclosures folder (your pictures aren't changed) and the cache, next to the blog's folder.
	 */
	private string function oldFilesBackup(required string root, required string version) {
		var folder = helper.normalize(getDirectoryFromPath(left(arguments.root, len(arguments.root) - 1))) & listLast(left(arguments.root, len(arguments.root) - 1), "/") & "-backups/";
		var zipFile = folder & "galaxie-files-" & arguments.version & "-" & helper.stamp() & ".zip";
		if (not directoryExists(folder)) {
			directoryCreate(folder, true, true);
		}
		print.line("Saving the old files in " & zipFile & " ...").toConsole();
		var rootPath = arguments.root;
		cfzip(action = "zip", file = zipFile, overwrite = true) {
			cfzipparam(source = rootPath, recurse = true, filter = function (path) {
				var rel = replace(replace(arguments.path, "\", "/", "all"), rootPath, "");
				return not reFindNoCase("^/?(assets/enclosures|enclosures|cache|\.git)(/|$)", rel);
			});
		}
		return zipFile;
	}

}
