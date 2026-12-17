/*
	Build stamps (2026-12-17, owner: "We should have beta version names shown somewhere, at least for admins, so we can easily determine
	where we are").

	Every deploy package adds one small file to config/builds: <build>-<package>.ini.cfm, eg. 20261217d-build-stamp-20261217.ini.cfm.
	A package never changes the stamps already there, so the folder is the site's history: one file per package applied, and the
	newest build is where the site is now. The first stamped package also brought stamps for the packages before it ("seeded").
	config/Application.cfc answers 404 to every request in config, so visitors never see them; the admin home's last line and
	Blog Updates show them to those who may change the blog's settings (EditServerSetting).
	The check scripts (check-update.ps1 on Windows, each package's bash script on Linux) read the same files, to say which package the
	server is at and which one is missing before a package that needs it.

	A stamp holds key=value lines (other lines are ignored):
		build=20261217d                 the code level: the day, and a letter for each package built that day
		package=build-stamp-20261217    the package's folder name
		version=5.2                     the blog's version (as Galaxie.cfc says)
		label=Build stamp for admins    what it brought, in a few words
		commit=0123abcd                 the git commit it was built from
		requires=20261217c              the build the package goes on
		includes=a, b, c                packages it holds (eg. a catch-up package), shown under it
		seeded=yes                      written by a later package for one applied before stamps existed
*/
component output="false" hint="The site's build stamps: config/builds/*.ini.cfm, one per deploy package applied." {

	public any function init() output="false" {
		variables.folder = application.rootDirectoryPath & "config/builds/";
		return this;
	}

	/* Every stamp, oldest first (by build, then by file name). An unreadable file is skipped. */
	public array function getAll() output="false" {
		var stamps = [];
		var files = "";
		var stamp = {};
		var line = "";
		if (not directoryExists(variables.folder)) {
			return stamps;
		}
		files = directoryList(variables.folder, false, "name", "*.ini.cfm", "name asc");
		for (var fileName in files) {
			try {
				stamp = { "build": "", "package": "", "version": "", "label": "", "commit": "", "requires": "", "includes": "", "seeded": false, "file": fileName };
				for (line in listToArray(fileRead(variables.folder & fileName, "utf-8"), chr(10))) {
					line = trim(line);
					if (reFind("^[a-z]+=", line)) {
						var key = listFirst(line, "=");
						var value = trim(mid(line, len(key) + 2, len(line)));
						if (key eq "seeded") {
							stamp.seeded = (value eq "yes");
						} else if (structKeyExists(stamp, key)) {
							stamp[key] = value;
						}
					}
				}
				if (len(stamp.build) and len(stamp.package)) {
					arrayAppend(stamps, stamp);
				}
			} catch (any e) {
				// a stamp that can't be read is left out; the rest still show
			}
		}
		arraySort(stamps, function(a, b) {
			return compare(a.build & " " & a.file, b.build & " " & b.file);
		});
		return stamps;
	}

	/* The newest stamp, or an empty struct when the site has none yet (a package from before 2026-12-17). */
	public struct function getCurrent() output="false" {
		var stamps = getAll();
		return arrayLen(stamps) ? stamps[arrayLen(stamps)] : {};
	}

	/* One line for the admin: "5.2 build 20261217d (build-stamp-20261217)", or "" when there are no stamps. */
	public string function getLine() output="false" {
		var current = getCurrent();
		if (structIsEmpty(current)) {
			return "";
		}
		return trim((len(current.version) ? current.version & " " : "") & "build " & current.build & " (" & current.package & ")");
	}
}
