<!--- The link emailed to the blog's owner when code uploads in Files are turned up (2026-12-16, models/services/FileManager.cfc
requestRaise). The admin folder already makes the visitor sign in. Opening the link changes nothing: email programs open links
to check them, so the owner presses Confirm, which posts to api/Files.cfc confirmLevel with the CSRF token. --->
<cfsilent>
<cfparam name="url.token" default="">
<cfset fmToken = reReplace(url.token, "[^a-f0-9]", "", "all")>
<cfset fmService = createObject("component", application.modelsComponentPath & ".services.FileManager").init(application.rootDirectoryPath)>
<cfset fmPending = fmService.pendingFor(fmToken)>
<cfset fmIsOwner = fmService.context().owner>
<cfset csrfToken = csrfGenerateToken("admin", false)>
</cfsilent>
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>Confirm code uploads</title>
	<style>
		body { font-family: Arial, Helvetica, sans-serif; max-width: 560px; margin: 10vh auto; padding: 0 20px; color: #222; line-height: 1.5; }
		h1 { font-size: 24px; }
		button { font-size: 16px; padding: 10px 18px; border-radius: 4px; border: 0; background: #c41a10; color: #fff; cursor: pointer; }
		.note { padding: 10px 12px; border-left: 4px solid #c41a10; background: #fbeceb; }
		.ok { border-left-color: #37b400; background: #eef8e8; }
		a { color: #0f3d63; }
	</style>
</head>
<body>
<cfoutput>
	<h1>Confirm code uploads</h1>
	<cfif not fmPending.success>
		<p class="note">#encodeForHtml(fmPending.message)#</p>
	<cfelseif not fmIsOwner>
		<p class="note">Only the blog's owner can confirm this. Sign out, then open the link again signed in as the owner.</p>
	<cfelse>
		<p>Turn code uploads in the File Manager up to <b>#encodeForHtml(fmPending.label)#</b>?</p>
		<cfif fmPending.level eq "everywhere">
			<p>Whole site lets you change any file of the blog with the File Manager. People whose role has Manage Plugins can change plugins, and those with Manage Themes can change styles and scripts in the theme folders. It turns itself off after 60 minutes, and you can turn it off sooner in the File Manager.</p>
		<cfelse>
			<p>You, and people whose role has Manage Plugins, will be able to upload and change files in the plugins folder. The template cache is cleared and the plugins are made again after each upload.</p>
		</cfif>
		<p>If you didn't ask for this, close this page: nothing changes. Then change your password.</p>
		<p><button type="button" id="fmConfirm">Confirm</button></p>
		<p id="fmResult" class="note" style="display:none"></p>
		<script>
			document.getElementById("fmConfirm").addEventListener("click", function () {
				var button = this, result = document.getElementById("fmResult");
				button.disabled = true;
				fetch("#application.baseUrl#/api/Files.cfc?method=confirmLevel", { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/x-www-form-urlencoded" },
					body: new URLSearchParams({ csrfToken: "#csrfToken#", token: "#fmToken#" }) })
					.then(function (r) { return r.json(); })
					.then(function (r) { result.style.display = "block"; result.className = r.success ? "note ok" : "note"; result.textContent = r.message + (r.success ? " You can close this page." : ""); if (!r.success) { button.disabled = false; } })
					.catch(function () { result.style.display = "block"; result.textContent = "The server could not be reached."; button.disabled = false; });
			});
		</script>
	</cfif>
	<p><a href="#application.baseUrl#/admin/">Back to the administration</a></p>
</cfoutput>
</body>
</html>
