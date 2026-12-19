<cfscript>
	// Compiles every CFML file of the blog on Lucee without running it (.github/workflows/release.yml, 2026-12-19). A syntax error
	// fails the check. What only goes wrong when the code runs (an application variable that isn't set) is not this check's business.
	setting requestTimeout = 900 showdebugoutput = false;
	root = expandPath("/");
	failures = [];
	count = 0;
	files = directoryList(root, true, "path", function (p) { return reFindNoCase("\.(cfc|cfm)$", p) and not reFindNoCase("[\\/](\.git|\.github|zzci)[\\/]", p); });
	for (f in files) {
		count++;
		rel = replace(mid(f, len(root) + 1, len(f)), "\", "/", "all");
		try {
			if (right(f, 4) eq ".cfc") {
				getComponentMetadata(reReplace(reReplace(rel, "\.cfc$", ""), "/", ".", "all"));
			} else {
				getPageContext().compile("/" & rel);
			}
		} catch (any e) {
			if (e.type eq "template" or findNoCase("syntax", e.message) or findNoCase("invalid construct", e.message)) {
				arrayAppend(failures, { "file": rel, "line": e.tagContext[1].line ?: "", "message": e.message });
			}
		}
	}
	writeOutput(serializeJSON({ "files": count, "failures": failures }));
</cfscript>
