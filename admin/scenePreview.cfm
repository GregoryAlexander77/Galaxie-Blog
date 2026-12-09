<!--- Scene preview (2026-10-19, Galaxie 5): the live preview inside the Scene editor (window 107, sceneDetail.cfm), shown in an
iframe. It has no scene of its own: the editor posts the scene to it (window.postMessage, same site only) on every change, and
it rebuilds the scene with assets/js/galaxieScene.js, keeping the scroll position. The editor narrows the iframe for the phone
view, so the engine's phone settings apply as they would on a phone. In the admin folder, so only a logged-in user can open it. --->
<cfscript>
	cfsetting(showdebugoutput="false");
	cfcontent(type="text/html; charset=utf-8");
</cfscript>
<cfoutput><!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Scene preview</title>
<style>
	html, body { margin: 0; padding: 0; background: ##222; color: ##fff; font-family: Arial, Helvetica, sans-serif; }
	##scenePreviewEmpty { padding: 40px 20px; text-align: center; color: ##bbb; }
	<!--- Something below the scene to scroll into, as the post's own text would be. --->
	##scenePreviewAfter { padding: 40px 20px 60vh; color: ##ccc; text-align: center; font-size: 14px; }
</style>
<!--- The theme's fonts (2026-10-21, owner): the preview shows the scene in the header and body fonts of the theme the blog uses,
as the site does (blogContentCss.cfm sets the same two variables there). --->
<cftry>
	<cfset previewTheme = application.blog.themes.getTheme(themeAlias = application.blog.themes.getSelectedThemeAlias())>
	<cfif arrayLen(previewTheme)>
		<cfscript>
			previewRenderer = createObject("component", application.rendererComponentPath);
			// Large headings in the theme's Text font, the text in its Menu font (owner, 2026-10-21).
			previewBodyFont = trim(previewTheme[1]["MenuFont"] ?: "");
			previewHeaderFont = trim(previewTheme[1]["Font"] ?: "");
		</cfscript>
		#previewRenderer.getOverlayFontFaceStyle(previewBodyFont)##previewHeaderFont neq previewBodyFont ? previewRenderer.getOverlayFontFaceStyle(previewHeaderFont) : ""#
		<style>:root {
			<cfif len(previewBodyFont)>--galaxieSceneTextFont: '#previewBodyFont#'<cfif len(trim(previewTheme[1]["MenuFontType"] ?: ""))>, #previewTheme[1]["MenuFontType"]#</cfif>;</cfif>
			<cfif len(previewHeaderFont)>--galaxieSceneHeadingFont: '#previewHeaderFont#'<cfif len(trim(previewTheme[1]["FontType"] ?: ""))>, #previewTheme[1]["FontType"]#</cfif>;</cfif>
		}</style>
	</cfif>
	<cfcatch type="any"></cfcatch>
</cftry>
</head>
<body>
<style id="scenePreviewFonts"></style>
<div id="scenePreviewEmpty">Loading the preview...</div>
<div id="scenePreviewHost"></div>
<div id="scenePreviewAfter">The post's own text starts here.</div>
<!--- With the engine's last-changed time on the address, so a changed engine is never an old cached copy (Scenes.cfc getEngineUrl). --->
#application.blog.getScenes().getEngineConfigScript()#
<script src="#application.blog.getScenes().getEngineUrl()#"></script>
<script>
(function () {
	var baseUrl = "#jsStringFormat(application.baseUrl)#";
	var current = null;
	var waiting = null;
	var ready = false;
	var shown = null;
	var settleY = 0;
	<!--- The layer builder's "hold the scroll" (2026-10-19): { section, progress } keeps the scene at one point of a section's scroll -
	progress 0 to 1 through a pinned hero's pin, or through the section itself - so a depth can be changed and watched in place. --->
	var hold = null;

	function applyHold() {
		if (!hold || !shown) { return; }
		var section = (shown.sections || [])[hold.section];
		var root = section && section._root;
		if (!root) { return; }
		var start = root.getBoundingClientRect().top + window.scrollY, length = root.offsetHeight;
		window.ScrollTrigger.getAll().forEach(function (st) {
			if (st.trigger === root && st.pin) { start = st.start; length = st.end - st.start; }
		});
		window.scrollTo(0, start + Math.max(0, Math.min(1, hold.progress)) * length);
		window.ScrollTrigger.update();
	}

	function show(data) {
		shown = data;
		var host = document.getElementById("scenePreviewHost");
		var y = window.scrollY;
		settleY = y;
		if (current) { try { current.destroy(); } catch (e) {} current = null; }
		host.innerHTML = "";
		document.getElementById("scenePreviewEmpty").style.display = (data.sections && data.sections.length) ? "none" : "block";
		document.getElementById("scenePreviewEmpty").textContent = "Add a section to see the scene.";
		var container = document.createElement("div");
		host.appendChild(container);
		data.settings = data.settings || {};
		data.settings.baseUrl = baseUrl;
		document.body.style.background = data.pageColour || "##222";
		<!--- The plugins this scene's effects need are loaded first (GalaxieScene.ready); then it is built. --->
		GalaxieScene.ready(function () {
			if (shown !== data) { return; }   <!--- a newer scene arrived meanwhile --->
			try {
				current = GalaxieScene.build(container, data);
			} catch (e) {
				host.innerHTML = '<div style="padding:20px;color:##f99">The preview could not be built: ' + String(e.message).replace(/</g, "&lt;") + '</div>';
				return;
			}
			settle();
		}, data);
		return;
	}

	function settle() {
		var y = settleY;
		<!--- Back to where the user was (or to the held point), after the layout settles. --->
		window.scrollTo(0, y);
		applyHold();
		setTimeout(function () { window.ScrollTrigger.refresh(); window.scrollTo(0, y); applyHold(); }, 50);
	}

	window.addEventListener("message", function (event) {
		if (event.origin !== window.location.origin || !event.data) { return; }
		if (event.data.type === "galaxieScenePreviewHold") { hold = event.data.hold || null; applyHold(); return; }
		if (event.data.type !== "galaxieScenePreview") { return; }
		if (event.data.hold !== undefined) { hold = event.data.hold || null; }
		<!--- {baseUrl} stands for the blog's address in saved scenes; the scene is sent as JSON text so it is copied exactly. --->
		var data;
		try { data = JSON.parse(String(event.data.json).split("{baseUrl}").join(baseUrl)); } catch (e) { return; }
		<!--- The @font-face rules for the blog fonts the scene uses, from the editor. --->
		document.getElementById("scenePreviewFonts").textContent = String(event.data.fontCss || "").replace(/<\//g, "");
		if (ready) { show(data); } else { waiting = data; }
	});

	GalaxieScene.ready(function () {
		ready = true;
		<!--- Full-size preview in its own tab (the editor's Preview button, 2026-10-20): the scene comes from this browser's storage. --->
		if (/[?&]full=1\b/.test(window.location.search)) {
			try {
				var stored = JSON.parse(localStorage.getItem("galaxieSceneFullPreview") || "null");
				if (stored) {
					document.getElementById("scenePreviewFonts").textContent = String(stored.fontCss || "").replace(/<\//g, "");
					waiting = JSON.parse(String(stored.json).split("{baseUrl}").join(baseUrl));
				}
			} catch (e) {}
			if (!waiting) { document.getElementById("scenePreviewEmpty").textContent = "Open the preview with the Preview button in the scene editor."; }
		}
		if (waiting) { show(waiting); waiting = null; }
		if (window.parent && window.parent !== window) { window.parent.postMessage({ type: "galaxieScenePreviewReady" }, window.location.origin); }
	});
})();
</script>
</body>
</html></cfoutput>
