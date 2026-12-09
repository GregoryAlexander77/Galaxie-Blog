<cfsilent>
<!--- Self-contained live Vanta.js preview - same "own browsing context, own JS" trick preview/maps.cfm uses for
the Azure/Bing Maps SDKs. Needed because a live WebGL/canvas effect can't boot inside the admin's TinyMCE
mini-editor or the post-list/post-detail enclosure preview area: those contexts never load head.cfm/
tailEndScripts.cfm's page-level init script (see that file's own [data-animation-effect] boot code, which this page
duplicates in miniature below), so embedding this page in an <iframe> is the only way to show the real
animation instead of a static placeholder in either spot. 2026-10-01. 2026-10-03: renamed from preview/vanta.cfm/
vantaEffect/.entryVanta/data-vanta-* while still dev-only/unmigrated - the rendering library itself (Vanta.js)
is unchanged, only our own naming wrapping around it. --->
<cfscript>
	param name="URL.postId" default="";
	// Or a Page Collection's hero (2026-12-09: the same columns as a post's, PageCollection.cfc).
	param name="URL.pageCollectionId" default="";
	// noText=1: no heading (the Hero editor draws its own heading layer over this frame).
	param name="URL.noText" default="0";
	animationEffect = "WAVES";
	animationOptionsStruct = structNew();
	overlayText = "";
	overlayTextColor = "##ffffff";
	overlayFont = "";
	overlayFontSize = "";
	// The rest of the Hero text window's choices (11-03, owner: the preview had no shadow): the second line, phone size, shadow and glow.
	heroTextMore = {};
	previewPostId = val(URL.postId);
	previewCollectionId = val(URL.pageCollectionId);
	if (previewPostId gt 0 or previewCollectionId gt 0) {
		editingPost = previewCollectionId gt 0 ? entityLoadByPK("PageCollection", previewCollectionId) : entityLoadByPK("Post", previewPostId);
		if (isObject(editingPost) and len(editingPost.getHeroAnimationEffect())) {
			animationEffect = editingPost.getHeroAnimationEffect();
			if (len(editingPost.getHeroAnimationOptions())) {
				animationOptionsStruct = deserializeJson(editingPost.getHeroAnimationOptions());
			}
			if (len(editingPost.getHeroOverlayText())) {
				overlayText = editingPost.getHeroOverlayText();
			}
			if (len(editingPost.getHeroOverlayTextColor())) {
				overlayTextColor = editingPost.getHeroOverlayTextColor();
			}
			if (len(editingPost.getHeroOverlayFont())) {
				overlayFont = editingPost.getHeroOverlayFont();
			}
			if (len(editingPost.getHeroOverlayFontSize())) {
				overlayFontSize = editingPost.getHeroOverlayFontSize();
			}
			cfloop(list="SubText,FontSizePhone,Shadow,ShadowColor,GlowColor,GlowOpacity,GlowSoftness", index="heroTextKey") {
				heroTextMore["heroOverlay" & heroTextKey] = invoke(editingPost, "getHeroOverlay" & heroTextKey) ?: "";
			}
			if (URL.noText eq 1) {
				overlayText = "";
			}
		}
	}
	// Guard against a stale saved pick from before TOPOLOGY was dropped (see heroAnimationEditor.cfm's header
	// comment) - same fallback that editor already applies.
	if (animationEffect eq "TOPOLOGY") {
		animationEffect = "WAVES";
	}
	// Only Vanta's TRUNK and TOPOLOGY are p5.js effects. CLOUDS is a Three.js effect (vanta.clouds.min.js reads
	// THREE.Color) - loading p5 for it threw "Cannot read properties of undefined (reading 'Color')". Keep in sync with
	// head.cfm's heroAnimationEngine.
	usesP5 = listFindNoCase("TRUNK,TOPOLOGY", animationEffect) gt 0;
	RendererObj = createObject("component", application.rendererComponentPath);
	// The theme's font (2026-11-04, owner: the Edit Post Hero card showed the heading in Times New Roman). With no font of its own
	// from the Hero text window, the heading takes the font of the page it is on, the theme's; this frame loads no theme, so the browser
	// fell back to its default. The post's own theme when it has one, as on the post's page (pageSettings.cfm), else the blog's.
	previewThemeFont = "";
	previewThemeFontType = "sans-serif";
	previewThemeFontCss = "";
	try {
		previewTheme = [];
		if (isDefined("editingPost") and isObject(editingPost) and val(editingPost.getThemeRef() ?: 0) gt 0) {
			previewTheme = application.blog.themes.getTheme(themeId = val(editingPost.getThemeRef()));
		}
		if (not arrayLen(previewTheme)) {
			previewTheme = application.blog.themes.getTheme(themeAlias = trim(application.blog.themes.getSelectedThemeAlias()));
		}
		if (arrayLen(previewTheme)) {
			previewThemeFont = previewTheme[1]["Font"] ?: "";
			previewThemeFontType = len(previewTheme[1]["FontType"] ?: "") ? previewTheme[1]["FontType"] : "sans-serif";
			previewThemeFontCss = RendererObj.getOverlayFontFaceStyle(previewThemeFont);
		}
	} catch (any cfcatch) {
	}
	animationHtml = RendererObj.renderHeroAnimationHtml(postId=previewPostId, animationEffect=animationEffect, animationOptions=animationOptionsStruct, heroOverlayText=overlayText, heroOverlayTextColor=overlayTextColor, heroOverlayFont=overlayFont, heroOverlayFontSize=overlayFontSize, cardMode=false, argumentCollection=heroTextMore);
</cfscript>
</cfsilent>
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no">
<style>
	html, body {
		width: 100%;
		height: 100%;
		padding: 0;
		margin: 0;
		overflow: hidden;
	}
	.entryAnimation {
		width: 100%;
		height: 100%;
		position: relative;
	}
	.galaxieHeroText { width: 90%; }
<cfif len(previewThemeFont)>	body { font-family: <cfoutput>'#replace(replace(previewThemeFont, "'", "", "all"), '"', '', 'all')#', #reReplace(previewThemeFontType, "[^A-Za-z, -]", "", "all")#</cfoutput>; }
</cfif></style>
<cfoutput>#previewThemeFontCss#</cfoutput>
<cfoutput>
<cfif usesP5>
<script src="#application.baseUrl#/assets/libs/p5/p5.min.js"></script>
<cfelse>
<script src="#application.baseUrl#/assets/libs/three/three.min.js"></script>
</cfif>
<script src="#application.baseUrl#/assets/libs/vanta/vanta.#lCase(animationEffect)#.min.js"></script>
</cfoutput>
</head>
<body>
<cfoutput>#animationHtml#</cfoutput>
<script>
(function() {
	var animationEl = document.querySelector('[data-animation-effect]');
	if (!animationEl) { return; }
	var effect = animationEl.getAttribute('data-animation-effect');
	var options = {};
	try { options = JSON.parse(animationEl.getAttribute('data-animation-options') || '{}'); } catch(e) {}
	var vantaOptions = {el: animationEl, mouseControls: false, touchControls: false, gyroControls: false};
	<!--- 2026-10-03: only color values (saved as "#hex" strings) need the hex-to-number conversion - speed and
	the newer per-effect numeric/boolean options are already genuine numbers/booleans from JSON.parse() above,
	so a typeof check tells them apart with no hardcoded key list to keep in sync. --->
	Object.keys(options).forEach(function(key) {
		vantaOptions[key] = (typeof options[key] === 'string') ? parseInt(options[key].replace('#', ''), 16) : options[key];
	});
	<!--- 2026-10-03: BIRDS' colorMode and CLOUDS2's texturePath never go through the saved-options pipeline
	above - see heroAnimationEditor.cfm's applyEffectSpecificVantaOptions() for why. Keep this block in sync
	with that function and tailEndScripts.cfm's own copy if either effect's handling ever changes. --->
	if (effect === 'BIRDS') {
		vantaOptions.colorMode = 'varianceGradient';
	} else if (effect === 'CLOUDS2') {
		vantaOptions.texturePath = '<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/vanta/noise.png';
	}
	// The heading is drawn for a post page about 1100px wide; scale it to this frame, as the Hero editor's text layer does.
	var heroText = document.querySelector('.galaxieHeroText');
	if (heroText) { heroText.style.zoom = Math.max(0.35, Math.min(1, window.innerWidth / 1100)); }
	if (window.VANTA && window.VANTA[effect]) {
		window.VANTA[effect](vantaOptions);
	}
})();
</script>
</body>
</html>
