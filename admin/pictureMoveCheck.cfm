<cfscript>
/*
	Picture move check (2026-12-09). Shows what Blog Updates will do when it moves images/ and enclosures/ into assets/:
	how many files, how much space, files that can't be moved because assets/ already has a different file of that name, and
	how many saved addresses will change. It changes nothing. Signed-in administrators who may change server settings only.
	Open it as /admin/pictureMoveCheck.cfm (with the blog's folder in front, eg. /blog/admin/pictureMoveCheck.cfm).
*/
setting enablecfoutputonly="false" requesttimeout="600";
if (not application.blog.users.isCapabilityAuthorized(session.capabilityList ?: "", "EditServerSetting")) {
	cfheader(statuscode="403");
	writeOutput("Only an administrator who may change server settings can open this page.");
	abort;
}
checker = createObject("component", application.databaseUpdaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath);
checker.clearRunLog();
moves = [];
for (pair in [["images", "assets/images"], ["enclosures", "assets/enclosures"]]) {
	r = checker.moveFolderContents(pair[1], pair[2], true);
	r.from = pair[1];
	r.to = pair[2];
	arrayAppend(moves, r);
}
addressCount = checker.rewriteMediaAddresses(dryRun = true);
</cfscript>
<!doctype html>
<html><head><meta charset="utf-8"><title>Picture move check</title>
<style>body{font-family:Arial,sans-serif;margin:30px;max-width:900px;line-height:1.5}td,th{padding:4px 12px;text-align:left;border-bottom:1px solid #ddd}code{background:#f4f4f4;padding:1px 4px}</style>
</head><body>
<h2>Picture move check</h2>
<p>What Blog Updates will do when it moves <code>images/</code> and <code>enclosures/</code> into <code>assets/</code>. Nothing has been changed.</p>
<table>
<tr><th>Folder</th><th>Files</th><th>Size</th><th>To move</th><th>Already there</th><th>Left behind (different file in assets/)</th></tr>
<cfoutput><cfloop array="#moves#" item="m">
<tr><td>#m.from#/ &rarr; #m.to#/</td><td>#m.files#</td><td>#numberFormat(m.bytes / 1048576, "0.0")# MB</td><td>#m.moved#</td><td>#m.same#</td><td>#arrayLen(m.conflicts)#</td></tr>
</cfloop></cfoutput>
</table>
<cfoutput><cfloop array="#moves#" item="m"><cfif arrayLen(m.conflicts)>
<p><b>#encodeForHTML(m.from)#/</b>: these stay where they are, because <code>#encodeForHTML(m.to)#/</code> already has a different file with the same name. Compare them and move the one you want to keep yourself:</p>
<ul><cfloop array="#m.conflicts#" item="c"><li>#encodeForHTML(c)#</li></cfloop></ul>
</cfif></cfloop>
<p>Saved addresses that will change: <b>#addressCount#</b></p>
<ul><cfloop array="#checker.getRunLog()#" item="line"><li>#encodeForHTML(line)#</li></cfloop></ul>
</cfoutput>
<p>The old addresses keep working once the redirect for your web server is in place (see installer/redirects/ in the blog's folder).</p>
</body></html>
