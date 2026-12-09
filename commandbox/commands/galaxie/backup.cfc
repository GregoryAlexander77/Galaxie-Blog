/**
 * Makes one zip with a copy of the blog:
 * .
 * - content.zip: every post, page, picture and comment, as a Galaxie Blog package. Import and Export brings it back, on this
 *   blog or another one. It needs an API token with the Backup part (Integrations window), in token= or GALAXIE_TOKEN in .env.
 * - files/: the blog's settings file, .env, plugins, robots.txt and the enclosures folder (every picture and file uploaded),
 *   when the blog's folder is on this computer.
 * .
 * Settings, themes and users are only in the database: back up the database too (for example with mysqldump).
 * The zip holds the settings file and .env, which have passwords: keep it somewhere safe.
 * .
 * {code:bash}
 * galaxie backup
 * galaxie backup to=D:/backups
 * galaxie backup --noFiles url=https://example.com
 * galaxie backup --noPictures
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @to The folder for the zip. The folder next to the blog's, named <blog folder>-backups, when left out.
	 * @url The blog's address, eg. https://example.com/blog.
	 * @token An API token with the Backup part.
	 * @noFiles Only the content, not the blog's files.
	 * @noPictures Leave the enclosures folder out of files/ (content.zip still has the pictures the posts use).
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(string to = "", string url = "", string token = "", boolean noFiles = false, boolean noPictures = false, string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var address = helper.blogUrl(root, arguments.url);
		var apiToken = helper.apiToken(root, arguments.token);
		var work = "";
		var zipFile = "";
		var answer = {};
		var hasContent = false;
		var hasFiles = false;
		var part = "";
		var settingsFile = "";

		if (not len(root) and not len(address)) {
			error("There's no Galaxie Blog in this folder or above it. To back up another blog's content, give url= and token=.");
		}
		if (not len(arguments.to)) {
			if (not len(root)) {
				error("Where to? Give to= and a folder.");
			}
			arguments.to = helper.normalize(getDirectoryFromPath(left(root, len(root) - 1))) & listLast(left(root, len(root) - 1), "/") & "-backups";
		}
		arguments.to = helper.normalize(resolvePath(arguments.to));
		if (not directoryExists(arguments.to)) {
			directoryCreate(arguments.to, true, true);
		}
		if (len(root) and find(root, arguments.to) eq 1) {
			error("Keep the backup out of the blog's folder, or the web could reach it: give to= and a folder outside it.");
		}

		work = helper.tempFolder("backup");
		try {
			// The content, through the API.
			if (not len(address)) {
				print.yellowLine("No content: the blog isn't running here. Start it (box server start), or give url=.");
			} else if (not len(apiToken)) {
				print.yellowLine("No content: that needs an API token with the Backup part. Make one in the Integrations window, then put GALAXIE_TOKEN= and the token in .env or give token=.");
			} else {
				print.line("Asking " & address & " for its content (a big blog takes a minute) ...").toConsole();
				answer = helper.apiGet(address, "/backup", apiToken, work & "content.zip");
				if (fileExists(work & "content.zip")) {
					hasContent = true;
					print.line("Content: " & helper.sizeText(getFileInfo(work & "content.zip").size)).toConsole();
				} else if (answer.status eq 0) {
					print.redLine("No content: " & answer.error);
				} else {
					print.redLine("No content: " & (len(answer.error) ? answer.error : "the blog answered " & answer.status & "."));
				}
			}

			// The blog's own files.
			if (len(root) and not arguments.noFiles) {
				directoryCreate(work & "files", true, true);
				settingsFile = helper.settingsFile(root);
				for (part in [settingsFile, root & ".env", root & "robots.txt"]) {
					if (len(part) and fileExists(part)) {
						local.rel = replace(part, root, "");
						local.dest = work & "files/" & local.rel;
						if (not directoryExists(getDirectoryFromPath(local.dest))) {
							directoryCreate(getDirectoryFromPath(local.dest), true, true);
						}
						fileCopy(part, local.dest);
					}
				}
				if (directoryExists(root & "plugins")) {
					directoryCopy(root & "plugins", work & "files/plugins", true);
				}
				if (not arguments.noPictures and directoryExists(root & "assets/enclosures")) {
					print.line("Copying the enclosures folder ...").toConsole();
					directoryCopy(root & "assets/enclosures", work & "files/assets/enclosures", true);
				}
				hasFiles = true;
			}

			if (not hasContent and not hasFiles) {
				error("Nothing to back up.");
			}
			fileWrite(work & "README.txt", readme(hasContent, hasFiles, len(root) ? helper.filesVersion(root).version : "", address), "utf-8");
			zipFile = arguments.to & "galaxie-backup-" & helper.stamp() & ".zip";
			cfzip(action = "zip", file = zipFile, source = work, recurse = true, overwrite = true);
		} finally {
			if (directoryExists(work)) {
				directoryDelete(work, true);
			}
		}

		print.greenLine("Saved " & zipFile & " (" & helper.sizeText(getFileInfo(zipFile).size) & ")");
		if (hasFiles) {
			print.line("It holds the settings file and .env, which have passwords: keep it somewhere safe.");
		}
		print.line("Settings, themes and users are only in the database: back up the database too.");
	}

	private string function readme(required boolean hasContent, required boolean hasFiles, required string version, required string address) {
		var nl = chr(13) & chr(10);
		var text = "Galaxie Blog backup, " & dateTimeFormat(now(), "yyyy-mm-dd HH:nn") & (len(arguments.version) ? ", version " & arguments.version : "") & (len(arguments.address) ? ", " & arguments.address : "") & nl & nl;
		if (arguments.hasContent) {
			text &= "content.zip: every post, page, picture and comment. To bring it back, open the administrative site, Import and Export, and import the Galaxie Blog package content.zip." & nl & nl;
		}
		if (arguments.hasFiles) {
			text &= "files/: the blog's settings file, .env, plugins, robots.txt and the enclosures folder. To bring them back, copy them into the blog's folder." & nl & nl;
			text &= "The settings file and .env have passwords: keep this zip somewhere safe." & nl & nl;
		}
		text &= "Settings, themes and users are only in the database: back up the database itself as well." & nl;
		return text;
	}

}
