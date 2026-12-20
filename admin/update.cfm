<cfsilent>
<!---
	update.cfm

	A stand-alone page that brings the database up to the version of the files that were uploaded. It does not use the rest of the administrative site (no Kendo, no jQuery, none of the admin windows), so it still works when the database is too old for the administrative site or the public site to run, which is the case right after files were uploaded over a very old version of the blog. Application.cfc sends the administrator here in that situation (see databaseUpdateGate). The same update is available inside the administrative site in the Blog Updates window.

	Note: the logon is handled by Application.cfc (adminRequestStart) before this page is run, so only a logged in user can see this page. The update itself is run by ProxyController.cfc (runDatabaseUpdate), which checks the CSRF token and the EditServerSetting capability.
--->

<!--- The blog folder, taken from the URL of this page (for example /blog/admin/update.cfm gives /blog). This does not depend on any application variable, as the application may not have been initialized yet. --->
<!--- A blog at the web root gives an empty string. Lucee throws for left(x, 0), so that case is tested first (2026-10-23: the update failed on galaxieblog.org, a root install). --->
<cfscript>
	blogBaseUrl = len(cgi.script_name) gt len("/admin/update.cfm") ? left(cgi.script_name, len(cgi.script_name) - len("/admin/update.cfm")) : "";
	blogIsRunning = isDefined("application.blog") and isDefined("application.rootDirectoryPath") and isDefined("application.blogIniPath");
	status = {};
	errorMessage = "";
	if (blogIsRunning) {
		try {
			// The application may have been running when the files were uploaded, so create the updater if it is not there yet.
			if (not isDefined("application.databaseUpdater")) {
				if (len(application.baseProxyUrl) gt 0) {
					updaterComponentPath = application.baseComponentPath & ".models.DatabaseUpdater";
				} else {
					updaterComponentPath = "models.DatabaseUpdater";
				}
				application.databaseUpdater = createObject("component", updaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath);
			}
			status = application.databaseUpdater.getStatus();
			csrfToken = csrfGenerateToken("admin", false);
		} catch (any cfcatch) {
			blogIsRunning = false;
			errorMessage = cfcatch.message;
		}
	}
</cfscript>
</cfsilent><!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>Update the database</title>
	<style>
		body { font-family: Arial, Helvetica, sans-serif; max-width: 760px; margin: 40px auto; padding: 0 20px; color: #333; line-height: 1.45; }
		/* Drawn like the admin site's callouts (5.3 beta 2): a faint wash and a strong left stripe. */
		.box { padding: 10px 16px; border-radius: 4px; margin: 16px 0; border-style: solid; border-width: 1px 1px 1px 5px; }
		.box > :first-child { margin-top: 0; } .box > :last-child { margin-bottom: 0; }
		.warning { background: #fff8e1; border-color: #f0b400; }
		.success { background: #edf7ed; border-color: #37b400; }
		.error { background: #fdecea; border-color: #f31700; }
		button { font-size: 16px; padding: 8px 18px; cursor: pointer; }
		li { margin: 3px 0; }
		/* The progress bar (2026-12-20, owner). */
		#updateProgressBox { margin: 12px 0 4px 0; height: 14px; border: 1px solid rgba(128,128,128,.5); border-radius: 7px; overflow: hidden; }
		#updateProgress { width: 0; height: 100%; background: #f0b400; transition: width .4s ease-out; }
		#updateProgressLabel { font-size: 14px; } #updateProgressDetail { font-size: 13px; color: #666; overflow-wrap: anywhere; }
	</style>
</head>
<body>
<cfoutput>
	<img src="#encodeForHTMLAttribute(blogBaseUrl)#/installer/images/docking.jpg" alt="" width="375" height="300" style="display:block;max-width:100%;height:auto;margin:0 0 20px 0;border-radius:6px;">
	<h1>Update the database</h1>

	<cfif not blogIsRunning>
		<div class="box warning">
			<p>The blog has not finished starting yet.<cfif len(errorMessage)> (#encodeForHTML(errorMessage)#)</cfif></p>
			<p>Please open the <a href="#encodeForHTMLAttribute(blogBaseUrl)#/">home page</a> once (it will show a page that says the site is being updated, and that is expected), then reload this page.</p>
		</div>
	<cfelseif not status.updateNeeded>
		<div class="box success">
			<p>The database is up to date (version #encodeForHTML(status.databaseVersion)#).</p>
		</div>
		<p><a href="#encodeForHTMLAttribute(blogBaseUrl)#/admin/">Go to the administrative site</a></p>
	<cfelse>
		<div id="updateIntro">
		<div class="box warning">
			<p><b>Galaxie Blog needs to finish updating.</b></p>
			<p>The files that you uploaded are version #encodeForHTML(status.codeVersion)#, but the blog's database tables are still at version #encodeForHTML(status.databaseVersion)#. Press the button below to bring them up to date.</p>
		</div>
		<cfif arrayLen(status.pending)>
			<p>These updates will be run, in order:</p>
			<ul>
			<cfloop array="#status.pending#" index="pendingUpdate">
				<li><b>#encodeForHTML(pendingUpdate.version)#</b>: #encodeForHTML(pendingUpdate.description)#</li>
			</cfloop>
			</ul>
		<cfelse>
			<p>There are no data changes in this update. The database only needs to be marked with the new version.</p>
		</cfif>
		<div class="box warning"><p>Make a backup of your database first. Your posts, settings and users are not changed by the update, and it is safe to run more than once.</p></div>
		<p><button type="button" id="runUpdateButton">Update Galaxie Blog's database</button></p>
		</div>
		<div id="updateProgressArea" style="display: none;">
			<div id="updateProgressBox" role="progressbar" aria-label="Updating the database" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div id="updateProgress"></div></div>
			<div id="updateProgressLabel">Updating the database. Please wait, this can take a few minutes on an older blog.</div>
			<div id="updateProgressDetail"></div>
		</div>
		<div id="updateResult"></div>

		<script>
			document.getElementById("runUpdateButton").addEventListener("click", function () {
				if (!confirm("Update the blog's tables to version #encodeForJavaScript(status.codeVersion)#? Your posts, comments and users are kept. Please make a backup of your database first. Click OK to update, or Cancel to stop.")) { return; }
				var button = this;
				var result = document.getElementById("updateResult");
				button.disabled = true;
				result.textContent = "";

				<!--- The progress bar (2026-12-20, owner): the update is one request, so the page asks the server how far it is every second
				and moves the bar, creeping a little toward the end of the running update between answers. --->
				var area = document.getElementById("updateProgressArea");
				var bar = document.getElementById("updateProgress");
				var shown = 1, reported = 1, next = 5, polling = true;
				area.style.display = "";
				function setBar(percent) {
					shown = Math.max(shown, Math.min(percent, 100));
					bar.style.width = shown + "%";
					document.getElementById("updateProgressBox").setAttribute("aria-valuenow", Math.round(shown));
				}
				var creep = setInterval(function () { setBar(shown + Math.max(0, (Math.max(next - 1, reported) - shown) * 0.04)); }, 500);
				function poll() {
					if (!polling) { return; }
					fetch("#encodeForJavaScript(blogBaseUrl)#/api/Settings.cfc?method=databaseUpdateProgress", {
						method: "POST",
						credentials: "same-origin",
						headers: { "Content-Type": "application/x-www-form-urlencoded" },
						body: "csrfToken=" + encodeURIComponent("#encodeForJavaScript(csrfToken)#")
					}).then(function (r) { return r.json(); }).then(function (p) {
						if (polling && p && p.running) {
							reported = p.percent; next = p.next; setBar(p.percent);
							if (p.label) { document.getElementById("updateProgressLabel").textContent = p.label; }
							document.getElementById("updateProgressDetail").textContent = p.detail || "";
						}
					}).catch(function () {}).then(function () { if (polling) { setTimeout(poll, 1000); } });
				}
				setTimeout(poll, 700);
				function stopProgress(done) {
					polling = false;
					clearInterval(creep);
					if (done) { setBar(100); setTimeout(function () { area.style.display = "none"; }, 600); } else { area.style.display = "none"; }
				}

				function show(kind, text, log) {
					stopProgress(kind === "success");
					result.textContent = "";
					var box = document.createElement("div");
					box.className = "box " + kind;
					box.textContent = text;
					result.appendChild(box);
					if (log && log.length) {
						var list = document.createElement("ul");
						log.forEach(function (line) {
							var item = document.createElement("li");
							item.textContent = line;
							list.appendChild(item);
						});
						result.appendChild(list);
					}
				}

				fetch("#encodeForJavaScript(blogBaseUrl)#/api/Settings.cfc?method=runDatabaseUpdate", {
					method: "POST",
					credentials: "same-origin",
					headers: { "Content-Type": "application/x-www-form-urlencoded" },
					body: "csrfToken=" + encodeURIComponent("#encodeForJavaScript(csrfToken)#")
				}).then(function (response) {
					return response.json();
				}).then(function (data) {
					if (typeof data !== "object" || data === null) {
						button.disabled = false;
						show("error", "The update could not be run. Please reload the page and try again.");
						return;
					}
					if (data.success) {
						document.getElementById("updateIntro").style.display = "none";
						<!--- Only the lines that need the owner's attention, like blogUpdate.cfm (2026-12-03) --->
						show("success", data.message, (data.log || []).filter(function (line) {
							return !/^Running the /.test(line) && /^Subscribers who haven't|could ?n[o']t|wasn't|not added|skipped|by hand/i.test(line);
						}));
						var link = document.createElement("p");
						var anchor = document.createElement("a");
						anchor.href = "#encodeForJavaScript(blogBaseUrl)#/admin/";
						anchor.textContent = "Go to the administrative site";
						link.appendChild(anchor);
						result.appendChild(link);
					} else {
						button.disabled = false;
						show("error", data.message, data.log);
					}
				}).catch(function () {
					button.disabled = false;
					show("error", "The update could not be run. Please make sure that you are still logged in and try again.");
				});
			});
		</script>
	</cfif>
</cfoutput>
</body>
</html>
