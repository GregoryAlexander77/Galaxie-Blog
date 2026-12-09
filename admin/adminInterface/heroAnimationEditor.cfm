<!--- Choose Animation popup (window id 79 - see includes/templates/blogJsContent.cfm and
includes/windows/adminInterface.cfm's cfcase value=79). Picks a Vanta.js (vantajs.com) effect + its color/speed
options, with a real live Vanta canvas as the preview (unlike gradientEditor.cfm's CSS-only preview - this is
already a canvas widget, no need to fake it). Same lazy-load-on-demand discipline as the Gradient picker -
Three.js/p5.js and the effect's own file only ever load once this window actually opens, via
galaxieLoader.heroAnimationEngine() (head.cfm).

Supported effects: WAVES, NET, RINGS, CLOUDS, BIRDS, FOG, CLOUDS2, GLOBE. TOPOLOGY was in the original v1 scope
but was dropped 2026-09-30 - VANTA.TOPOLOGY() throws "TypeError: l is not a constructor" on init regardless of
which Three.js revision is vendored (tried r121 and r122, same error both times), and this matches a multi-year
history of version-compatibility bugs specific to this one effect in the vanta.js library's own GitHub issues
(not a general Three.js r125 Geometry-removal problem, which this codebase's r121 build is well under). A real
upstream bug, not something fixable from this codebase - see Image.cfc's generateAnimationDefault() for the
matching effect list. GLOBE shares NET's own point/connection engine (just wrapped around a sphere) and has the
same real-but-visually-imperceptible-without-mouse animation characteristic - not a bug, left in deliberately,
see the ANIMATION_EFFECT_PARAMS comment below and the [[vanta-net-animation-too-subtle]] memory.

Two contexts, both flowing through window.currentEnclosureEntityType same as window 77 does:
- URL.entityType eq 'blogOption': the site-wide default (BlogOption.AnimationEffect/AnimationOptions), opened
  from Blog Options' "Configure Animation Defaults" button - URL.optArgs is the blogOptionId. Submit AJAX-saves
  via ProxyController.cfc's saveBlogOptionAnimation.
- Otherwise (the default/empty entityType, same convention gradientEditor.cfm uses for its own Post/TinyMCE
  branch): a Post's own per-post override, opened from TinyMCE's own toolbar icon or Insert > Choose Animation
  (tinyMce.cfm's includeHeroAnimation, same pattern as carousel/gradient - 2026-10-01: replaced the standalone
  button this used to have, for consistency with every other media type) - URL.optArgs is the postId. Submit
  AJAX-saves via savePostHeroAnimation and sets a live preview into the still-open enclosure editor's TinyMCE
  instance - 2026-10-01: this is a real <iframe src="preview/heroAnimation.cfm?postId=..."> now, not a static
  color-swatch placeholder, since an iframe is its own browsing context and can boot the real Vanta/Three.js
  canvas even inside TinyMCE's constrained mini-editor (same trick azureMap.cfm already used for its own live
  map preview). renderMediaPreview()'s own admin-thumbnail branch (Renderer.cfc, used by
  postDetail.cfm/admin/loadPreview.cfm) embeds the exact same iframe, so the enclosure preview and the TinyMCE
  content both show the real animation, not a placeholder - the live canvas on the post's actual public page is
  still the only context with the whole page's own init script (tailEndScripts.cfm) instead of this standalone
  preview page, but all three now render the real thing. 2026-10-03: renamed from vantaEditor.cfm/vanta*
  element IDs/JS function names while still dev-only/unmigrated - the rendering library itself (Vanta.js) is
  unchanged, only our own naming wrapping around it, so this file's choice is unaffected if that library ever
  changes later (e.g. to three.js directly). --->
<!--- A third context (2026-12-09, one pipeline for every hero): URL.entityType eq 'pageCollection', a Page Collection's own hero,
  the same as a post's (heroOwner.cfm; saved by savePostHeroAnimation with pageCollectionId). --->
<cfscript>
	param name="URL.optArgs" default="";
	param name="URL.entityType" default="";
	isBlogOptionContext = (isDefined("URL.entityType") and URL.entityType eq 'blogOption');
</cfscript>
<cfif not isBlogOptionContext>
	<cfinclude template="heroOwner.cfm">
</cfif>
<cfscript>
	existingEffect = "WAVES";
	existingOptions = {color: "##4facfe", backgroundColor: "##0f2027"};
	existingOverlayText = "";
	existingOverlayTextColor = "##ffffff";
	existingOverlayFont = "";
	// 2026-10-03: same reasoning as gradientEditor.cfm's identical variable - seeded from the real render's own
	// "16" fallback (Renderer.cfc), not this editor's own larger preview-box font size, which has nothing to do with
	// the real rendered size.
	existingOverlayFontSize = "16";
	if (isBlogOptionContext) {
		if (len(application.BlogOptionDbObj.getAnimationEffect())) {
			existingEffect = application.BlogOptionDbObj.getAnimationEffect();
			if (len(application.BlogOptionDbObj.getAnimationOptions())) {
				existingOptions = deserializeJson(application.BlogOptionDbObj.getAnimationOptions());
			}
		}
		// No overlay text/color/font for the BlogOption (site-wide default) context - same scope limit as
		// gradientEditor.cfm's own Page Collection branch, out of scope for now (see the 2026-10-01 plan).
	} else if (heroOwner.id gt 0) {
		editingPost = entityLoadByPK(heroOwner.entity, heroOwner.id);
		if (isObject(editingPost) and len(editingPost.getHeroAnimationEffect())) {
			existingEffect = editingPost.getHeroAnimationEffect();
			if (len(editingPost.getHeroAnimationOptions())) {
				existingOptions = deserializeJson(editingPost.getHeroAnimationOptions());
			}
		}
		// 2026-10-01: overlay text/color/font are shared with Gradient on Post.cfc (see Post.cfc's own comment) -
		// restore whatever's currently saved regardless of which hero type set it last, same as gradientEditor.cfm now
		// does for its own font field.
		if (isObject(editingPost)) {
			if (len(editingPost.getHeroOverlayText())) {
				existingOverlayText = editingPost.getHeroOverlayText();
			}
			if (len(editingPost.getHeroOverlayTextColor())) {
				existingOverlayTextColor = editingPost.getHeroOverlayTextColor();
			}
			if (len(editingPost.getHeroOverlayFont())) {
				existingOverlayFont = editingPost.getHeroOverlayFont();
			}
			if (len(editingPost.getHeroOverlayFontSize())) {
				existingOverlayFontSize = editingPost.getHeroOverlayFontSize();
			}
		}
	}
</cfscript>

<!--- Theme-scoped font list, same application.blog.themes.getThemeFonts() call gradientEditor.cfm and tinyMce.cfm's own
font picker already use. themeId is already in scope here (includes/windows/adminInterface.cfm). font.cfm emits
the matching @font-face CSS so the preview can actually render the choice. Post-only, same as the fields
themselves - no point fetching this for the BlogOption context since those rows won't render. --->
<cfif not isBlogOptionContext>
	<cfscript>
		cfinvoke(component=application.blog.themes, method="getThemeFonts", returnvariable="animationThemeFonts") {
			cfinvokeargument(name="themeId", value=themeId);
			cfinvokeargument(name="selfHosted", value="1");
			cfinvokeargument(name="includeWebSafeFonts", value="1");
		}
	</cfscript>
	<cfinclude template="#application.baseUrl#/includes/templates/font.cfm">
</cfif>
<!--- TOPOLOGY was dropped from the supported effect list (2026-09-30) - it throws a constructor error on init
regardless of Three.js version, a real upstream bug in the vanta.js library itself for this one effect (confirmed
against multiple Three.js revisions; multi-year history of the same class of bug in the library's own GitHub
issues). Guard against a stale saved pick from before it was dropped. --->
<cfscript>
	if (existingEffect eq "TOPOLOGY") {
		existingEffect = "WAVES";
	}
	// 2026-10-01: pre-select the site's own Kendo theme accent color (the k-primary button color) as the
	// starting swatch color instead of a generic hardcoded default, per the user's getPrimaryColorsByTheme()
	// function (see doc/functionToGetKendoThemeProperties and
	// https://www.gregoryalexander.com/blog/2024/1/16/extracting-kendo-theme-color-properties). kendoTheme is
	// already in scope here, set by includes/windows/adminInterface.cfm before dispatching to this window. Still
	// just a seed value for Pickr's setColor() below - fully editable, not locked to the theme. Has a real
	// cfdefaultcase for an unrecognized theme name, so this never comes back empty.
	themeAccentColor = "##" & application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme, setting:'accentColor');
</cfscript>

<cfoutput>
<script>
	<!--- galaxieLoader.heroAnimationEngine() (head.cfm) loads Three.js once (shared by WAVES/NET/RINGS) or p5.js
	once (CLOUDS only), then the specific effect's own small file - same addCss/getScript/whenReady private-closure
	pattern already used for grapickPickr() (see gradientEditor.cfm's identical comment on why callers must go
	through the named method instead of calling addCss/getScript directly). --->
	<!--- 2026-11-09 (owner: "the vanta waves only has a grey color- I can't change it"): the editor starts on the next tick,
	never right here. The second time this window opens, the libraries are already loaded and this callback ran at once,
	before the script further down had run: its "var animationSwatchPickrs = [null, ...]" then threw the new color pickers
	away, so the swatch couldn't be changed and its color never reached the preview or the save. RANDOM had the same
	problem every time. --->
	var animationLibsLoaded = false;
	if ("<cfoutput>#existingEffect#</cfoutput>" === "RANDOM") { animationLibsLoaded = true; setTimeout(initHeroAnimationEditor, 0); } else galaxieLoader.heroAnimationEngine("<cfoutput>#existingEffect#</cfoutput>", function() {
		animationLibsLoaded = true;
		setTimeout(initHeroAnimationEditor, 0);
	});
	setTimeout(function() {
		if (!animationLibsLoaded) {
			$('##animationPreviewWrap').html('<p style="color:##d9534f;padding:20px;">The Vanta.js/Three.js/p5.js library did not finish loading (assets/libs/vanta, assets/libs/three, or assets/libs/p5) - the effect preview won\'t work until it does. Check the browser console\'s Network tab for the actual error (404, blocked, etc.).</p>');
		}
	}, 8000);
</script>
</cfoutput>

<style>
	#animationPreviewWrap {
		position: relative;
		width: 100%;
		height: 260px;
		border: 1px solid #ccc;
		margin-bottom: 12px;
		overflow: hidden;
		box-sizing: border-box;
	}
	<!--- Same reasoning as gradientEditor.cfm's .pcr-app override - Pickr's own popup hardcodes a z-index lower
	than this admin interface's ambient scale (head.cfm's .tox-tinymce-inline/.modal/.modal-backdrop) and a real
	Kendo Window, so without this it renders correctly but sits invisibly behind the surrounding window. --->
	.pcr-app {
		z-index: 30100 !important;
	}
	.animationSwatch {
		width: 60px;
		height: 26px;
		border: 1px solid #999;
		border-radius: 3px;
		cursor: pointer;
		display: inline-block;
	}
</style>

<!--- Fixed layout (11-20): a long hero text summary made the tables wider than the window; now it ends in "...". --->
<table align="left" class="k-content" width="100%" cellpadding="8" cellspacing="0" border="0" style="table-layout: fixed;">
	<tr>
		<td>
			<div id="animationPreviewWrap">
				<!--- 2026-10-01: overlay text preview, positioned over wherever VANTA.{effect}() injects its own
				canvas (see refreshAnimationOverlayPreview() below) - empty/hidden by default, same "always show what
				you'll actually get" intent as refreshAnimationPreview() itself for the effect/colors. --->
				<div id="animationOverlayPreview" style="position:absolute;inset:0;z-index:1;display:none;align-items:center;justify-content:center;pointer-events:none;overflow:hidden;font-family:Arial, Helvetica, sans-serif;"></div>
			</div>
		</td>
	</tr>
	<tr>
		<td>
			<!--- Alternating rows with dividers, like the gradient window (11-05, owner). Which rows show depends on the effect, so the
			shading and the dividers are drawn by stripeAnimationRows() over the rows that show. --->
			<table align="left" class="k-content adminBlocks" id="animationSettings" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed;">
				<!--- First, at the top (11-05, owner). --->
				<!--- Hero text (11-03, owner): the heading over the animation is set in the Hero text window, the same one the picture,
				gradient and moving hero use (font, size, color, shadow and glow), so there is one place for it. The old text, color, font
				and size fields that were here had no shadow. Saving here leaves the heading as it is. --->
				<cfif not isBlogOptionContext>
				<tr>
					<td align="right" style="width: 20%">
						Hero text:
					</td>
					<td colspan="3">
						<button type="button" class="k-button normalFontWeight" onclick="createAdminInterfaceWindow(109, <cfoutput>#heroOwner.id#</cfoutput>);" title="The heading and words shown over the hero"><i class="fontAwesomeIcon fas fa-heading" style="margin-right: 4px;"></i> Hero text...</button>
						<span style="margin-left: 8px; display: inline-block; max-width: 60%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; vertical-align: middle;" id="animationHeroTextSummary" title="<cfoutput>#encodeForHtmlAttribute(existingOverlayText)#</cfoutput>"><cfoutput>#len(existingOverlayText) ? encodeForHtml(existingOverlayText) : "None"#</cfoutput></span>
					</td>
				</tr>
				</cfif>
				<tr>
					<td align="right" style="width: 20%">
						<label for="animationEffect">Effect:</label>
					</td>
					<td colspan="3">
						<select id="animationEffect">
							<option value="BIRDS">Birds</option>
							<option value="CLOUDS">Clouds</option>
							<option value="CLOUDS2">Clouds 2</option>
							<option value="FOG">Fog</option>
							<option value="GLOBE">Globe</option>
							<option value="NET">Net</option>
							<option value="RANDOM">Random (per post)</option>
							<option value="RINGS">Rings</option>
							<option value="WAVES">Waves</option>
						</select>
					</td>
				</tr>
				<tr id="animationSwatchRow1">
					<td align="right" style="width: 20%">
						<label id="animationSwatchLabel1" for="animationSwatch1">Color:</label>
					</td>
					<td colspan="3">
						<div class="animationSwatch" id="animationSwatch1"></div>
					</td>
				</tr>
				<tr id="animationSwatchRow2">
					<td align="right" style="width: 20%">
						<label id="animationSwatchLabel2" for="animationSwatch2">Background:</label>
					</td>
					<td colspan="3">
						<div class="animationSwatch" id="animationSwatch2"></div>
					</td>
				</tr>
				<!--- 2026-10-03: expanded from 3 to 7 swatch slots to fit CLOUDS' real option set (background +
				sky/cloud/cloudShadow/sun/sunGlare/sunlight) - confirmed against both the vendored vanta.clouds.min.js
				source and the live vantajs.com customizer, replacing the old 3-swatch guess (sky/cloud/sun) that
				turned out to be the wrong key names entirely (this build never read them). Same "created once,
				never recreated, just re-colored/re-labeled/shown-or-hidden" approach as before, just more slots. --->
				<cfloop from="3" to="7" index="animationSwatchLoopIndex">
				<tr id="animationSwatchRow<cfoutput>#animationSwatchLoopIndex#</cfoutput>" style="display:none;">
					<td align="right" style="width: 20%">
						<label id="animationSwatchLabel<cfoutput>#animationSwatchLoopIndex#</cfoutput>" for="animationSwatch<cfoutput>#animationSwatchLoopIndex#</cfoutput>">Color:</label>
					</td>
					<td colspan="3">
						<div class="animationSwatch" id="animationSwatch<cfoutput>#animationSwatchLoopIndex#</cfoutput>"></div>
					</td>
				</tr>
				</cfloop>
				<tr>
					<td align="right" style="width: 20%">
						<label for="animationSpeed">Speed:</label>
					</td>
					<td colspan="3">
						<input type="range" id="animationSpeed" min="0.3" max="3" step="0.1" value="1" style="width: 100%;">
					</td>
				</tr>
				<!--- 2026-10-03: generic numeric-slider slots, same "created once, shown/hidden/relabeled per
				effect" approach as the color swatches - WAVES needs 4 (shininess/waveHeight/waveSpeed/zoom), NET
				needs 3 (points/maxDistance/spacing), BIRDS needs 7 (the most of any effect -
				birdSize/wingSpan/speedLimit/separation/alignment/cohesion/quantity), which sets this loop's upper
				bound. Ranges are plain guesses around each effect's own default (the live customizer doesn't expose
				min/max, only a default value), generous enough to give real room to adjust without being unusable. --->
				<cfloop from="1" to="7" index="animationNumLoopIndex">
				<tr id="animationNumRow<cfoutput>#animationNumLoopIndex#</cfoutput>" style="display:none;">
					<td align="right" style="width: 20%">
						<label id="animationNumLabel<cfoutput>#animationNumLoopIndex#</cfoutput>" for="animationNum<cfoutput>#animationNumLoopIndex#</cfoutput>">Value:</label>
					</td>
					<td colspan="3">
						<input type="range" id="animationNum<cfoutput>#animationNumLoopIndex#</cfoutput>" style="width:80%;">
						<span id="animationNumReadout<cfoutput>#animationNumLoopIndex#</cfoutput>" style="display:inline-block;width:50px;text-align:right;"></span>
					</td>
				</tr>
				</cfloop>
				<!--- NET's showDots is the only boolean option any effect here has - a single reusable checkbox
				slot, same shown/hidden-per-effect idiom as everything else above. --->
				<tr id="animationBoolRow1" style="display:none;">
					<td align="right" style="width: 20%">
						<label id="animationBoolLabel1" for="animationBool1">Show Dots:</label>
					</td>
					<td colspan="3">
						<input class="k-checkbox" type="checkbox" id="animationBool1">
					</td>
				</tr>
			</table>
		</td>
	</tr>
	<tr valign="middle" height="30px">
		<!--- Plain (k-content), the same as the gradient window's Submit (11-05, owner). --->
		<td valign="bottom" align="left" class="k-content">
			<!--- Submit only, like the other admin windows (11-04, owner): the window's own close button cancels. --->
			<button id="animationSubmitButton" class="k-button k-primary" type="button" onclick="javascript:onHeroAnimationEditorSubmit();">Submit</button>
		</td>
	</tr>
</table>

<script>
	<!--- 2026-10-03: every list below was verified against BOTH the vendored vanta.*.min.js source (grepped for
	real this.options.X reads, including destructured access the first pass missed) AND the live vantajs.com
	customizer panel, after an earlier guess (CLOUDS: sky/cloud/sun; RINGS: a "color" swatch) turned out wrong on
	both counts - CLOUDS' real option set is completely different (7 colors, not 3, and different names), and
	RINGS has no settable color at all (its own live demo confirms this - it only offers a "Randomize!" button,
	since VANTA.RINGS() procedurally generates its own ring colors internally). TOPOLOGY was dropped 2026-09-30
	(see this file's header comment) - a real upstream vanta.js bug, not something fixable here. BIRDS, FOG,
	CLOUDS2 and GLOBE added 2026-10-03, same verification method. BIRDS also has a "colorMode" option (controls
	how color1/color2 blend) - it's a string enum, not a color, so it isn't listed as a swatch here; it's
	hardcoded to vantajs.com's own default ("varianceGradient") wherever VANTA.BIRDS() is actually called, kept
	out of the saved options JSON entirely so it can't collide with the generic hex-color parsing every render
	call site does on every other saved option. GLOBE shares NET's own point/connection engine (just wrapped
	around a sphere) and has the same real-but-visually-imperceptible-without-mouse animation - see
	[[vanta-net-animation-too-subtle]] memory, left in deliberately per the user, same tradeoff as NET. --->
	var ANIMATION_EFFECT_PARAMS = {
		WAVES:  [{key: "color", label: "Wave Color"}],
		NET:    [{key: "color", label: "Line Color"}, {key: "backgroundColor", label: "Background"}],
		RINGS:  [{key: "backgroundColor", label: "Background"}],
		CLOUDS: [
			{key: "backgroundColor", label: "Background"},
			{key: "skyColor", label: "Sky"},
			{key: "cloudColor", label: "Cloud"},
			{key: "cloudShadowColor", label: "Cloud Shadow"},
			{key: "sunColor", label: "Sun"},
			{key: "sunGlareColor", label: "Sun Glare"},
			{key: "sunlightColor", label: "Sunlight"}
		],
		BIRDS: [
			{key: "color1", label: "Bird Color 1"},
			{key: "color2", label: "Bird Color 2"},
			{key: "backgroundColor", label: "Background"}
		],
		FOG: [
			{key: "baseColor", label: "Base"},
			{key: "highlightColor", label: "Highlight"},
			{key: "lowlightColor", label: "Lowlight"},
			{key: "midtoneColor", label: "Midtone"}
		],
		CLOUDS2: [
			{key: "cloudColor", label: "Cloud"},
			{key: "lightColor", label: "Light"},
			{key: "skyColor", label: "Sky"},
			{key: "backgroundColor", label: "Background"}
		],
		GLOBE: [
			{key: "color", label: "Dot Color"},
			{key: "color2", label: "Line Color"},
			{key: "backgroundColor", label: "Background"}
		]
	};

	<!--- Not a color - WAVES' own backgroundColor swatch was removed (confirmed empirically: the user tested a
	drastically different background color and saw zero change anywhere on the canvas, not even at the edges -
	matches the official customizer, which doesn't expose a background control for WAVES at all). Shininess/
	waveHeight/waveSpeed/zoom ARE real, confirmed-present WAVES options (this.options.shininess etc., all found
	in the vendored source) that simply never had UI built for them before now. Ranges are reasonable guesses
	around each effect's own live-customizer default - that panel doesn't expose min/max, only a starting value. --->
	var ANIMATION_EFFECT_NUMERIC_PARAMS = {
		WAVES: [
			{key: "shininess", label: "Shininess", min: 0, max: 150, step: 1, default: 30},
			{key: "waveHeight", label: "Wave Height", min: 0, max: 50, step: 1, default: 15},
			{key: "waveSpeed", label: "Wave Speed", min: 0, max: 3, step: 0.1, default: 1},
			{key: "zoom", label: "Zoom", min: 0.1, max: 2, step: 0.05, default: 1}
		],
		NET: [
			{key: "points", label: "Points", min: 1, max: 30, step: 1, default: 10},
			{key: "maxDistance", label: "Max Distance", min: 1, max: 50, step: 1, default: 20},
			{key: "spacing", label: "Spacing", min: 1, max: 50, step: 1, default: 15}
		],
		BIRDS: [
			{key: "quantity", label: "Quantity", min: 1, max: 10, step: 1, default: 5},
			{key: "birdSize", label: "Bird Size", min: 0.1, max: 3, step: 0.1, default: 1},
			{key: "wingSpan", label: "Wing Span", min: 5, max: 60, step: 1, default: 30},
			{key: "speedLimit", label: "Speed Limit", min: 1, max: 15, step: 1, default: 5},
			{key: "separation", label: "Separation", min: 1, max: 50, step: 1, default: 20},
			{key: "alignment", label: "Alignment", min: 1, max: 50, step: 1, default: 20},
			{key: "cohesion", label: "Cohesion", min: 1, max: 50, step: 1, default: 20}
		],
		FOG: [
			{key: "blurFactor", label: "Blur Factor", min: 0.1, max: 1, step: 0.05, default: 0.6},
			{key: "zoom", label: "Zoom", min: 0.1, max: 3, step: 0.1, default: 1}
		],
		GLOBE: [
			{key: "points", label: "Points", min: 1, max: 30, step: 1, default: 10},
			{key: "maxDistance", label: "Max Distance", min: 1, max: 50, step: 1, default: 20},
			{key: "spacing", label: "Spacing", min: 1, max: 50, step: 1, default: 15},
			{key: "size", label: "Size", min: 0.1, max: 3, step: 0.1, default: 1}
		]
	};

	<!--- showDots (NET, GLOBE) is the only boolean option across every effect. --->
	var ANIMATION_EFFECT_BOOL_PARAMS = {
		NET: [{key: "showDots", label: "Show Dots", default: true}],
		GLOBE: [{key: "showDots", label: "Show Dots", default: true}]
	};

	<!--- 2026-10-03: real per-effect defaults, read straight off vantajs.com's own demo widgets
	(window.VANTA.current.options there) rather than the site's Kendo theme accent color - the user's
	original instruction to seed from the theme's k-primary color doesn't hold for every effect/swatch, so
	every color param now gets its own correct, effect-specific starting value instead of one color reused
	everywhere. CLOUDS' values here already matched Image.cfc's generateAnimationDefault() palette. RINGS'
	live customizer also exposes a generic "color" in its options object, but that's Vanta's shared base-class
	default, not something RINGS itself reads (confirmed via the vendored source) - omitted here, same as its
	removed swatch. --->
	var ANIMATION_EFFECT_COLOR_DEFAULTS = {
		WAVES:  {color: "#005588"},
		NET:    {color: "#ff3f81", backgroundColor: "#23153c"},
		RINGS:  {backgroundColor: "#202428"},
		CLOUDS: {
			backgroundColor: "#ffffff",
			skyColor: "#68b8d7",
			cloudColor: "#adc1de",
			cloudShadowColor: "#183550",
			sunColor: "#ff9919",
			sunGlareColor: "#ff6633",
			sunlightColor: "#ff9933"
		},
		BIRDS: {color1: "#ff0000", color2: "#00d1ff", backgroundColor: "#07192f"},
		FOG: {
			baseColor: "#ffebeb",
			highlightColor: "#ffc300",
			lowlightColor: "#2d00ff",
			midtoneColor: "#ff1f00"
		},
		CLOUDS2: {cloudColor: "#334d80", lightColor: "#ffffff", skyColor: "#5ca6ca", backgroundColor: "#000000"},
		GLOBE: {color: "#ff3f81", color2: "#ffffff", backgroundColor: "#23153c"}
	};

	var existingOptions = <cfoutput>#serializeJson(existingOptions)#</cfoutput>;
	<!--- Last-resort fallback only - every color param above now has its own real default, so this should
	never actually be reached in practice. --->
	var themeAccentColor = "<cfoutput>#themeAccentColor#</cfoutput>";
	var animationSwatchPickrs = [null, null, null, null, null, null, null];
	var liveAnimationEffect = null;

	function hexToNumber(hex) {
		return parseInt(String(hex).replace("#", ""), 16);
	}

	<!--- Reads whichever color/numeric/boolean rows are currently shown for the selected effect into a plain
	options object (colors as raw "#hex" strings, same as before - refreshAnimationPreview() below is what
	converts them to numbers, since the saved JSON itself should stay human-readable hex), plus the shared speed
	slider every effect has. --->
	function collectAnimationOptions() {
		var effect = $("#animationEffect").val();
		var colorParams = ANIMATION_EFFECT_PARAMS[effect] || [];
		var numericParams = ANIMATION_EFFECT_NUMERIC_PARAMS[effect] || [];
		var boolParams = ANIMATION_EFFECT_BOOL_PARAMS[effect] || [];
		var options = {speed: parseFloat($("#animationSpeed").val())};
		colorParams.forEach(function(p, i) {
			if (animationSwatchPickrs[i]) {
				options[p.key] = animationSwatchPickrs[i].getColor().toHEXA().toString();
			}
		});
		numericParams.forEach(function(p, i) {
			options[p.key] = parseFloat($("#animationNum" + (i + 1)).val());
		});
		boolParams.forEach(function(p, i) {
			options[p.key] = $("#animationBool" + (i + 1)).is(":checked");
		});
		return options;
	}

	<!--- 2026-10-03: two effect-specific options that deliberately never go through the generic
	options-object/saved-JSON pipeline every other option uses, applied directly onto vantaOptions right before
	the VANTA[effect](...) call instead:
	- BIRDS' colorMode controls how color1/color2 blend (a string enum, e.g. "varianceGradient") - not a color
	  itself, not user-editable here, hardcoded to vantajs.com's own default. If this were included in
	  collectAnimationOptions()'s output it would get saved into HeroAnimationOptions JSON and then wrongly
	  run through every render call site's generic typeof-string-means-hex-color parsing, corrupting it.
	- CLOUDS2's texturePath defaults (inside the vendored file itself) to a relative "./gallery/noise.png" that
	  resolves against whatever page happens to be loading it - never a real path on this site. The npm
	  package doesn't even ship that file; it was fetched straight from vantajs.com's own site and vendored
	  here. Always overridden to an absolute, real URL.
	Same two special cases are duplicated in preview/heroAnimation.cfm's and tailEndScripts.cfm's own copies of
	this call - keep all three in sync if either effect's handling ever changes. --->
	function applyEffectSpecificVantaOptions(effect, vantaOptions) {
		if (effect === "BIRDS") {
			vantaOptions.colorMode = "varianceGradient";
		} else if (effect === "CLOUDS2") {
			vantaOptions.texturePath = "<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/vanta/noise.png";
		}
	}

	<!--- Destroys and re-creates the live preview canvas with the current effect + option selections - called on
	effect change, swatch color change, and speed change, same "always show what you'll actually get" intent as
	gradientEditor.cfm's refreshGradientPreview(), just with a real canvas instead of a CSS background. Only
	color values need the hex-to-number conversion - collectAnimationOptions() returns colors as "#hex" strings
	and everything else (speed, the new numeric sliders, showDots) as genuine numbers/booleans, so a plain
	typeof check tells them apart with no effect-specific key list needed - same convention
	tailEndScripts.cfm's and preview/heroAnimation.cfm's own copies of this logic now use too, 2026-10-03. --->
	function refreshAnimationPreview() {
		<!--- Random: the note goes beside the hero text layer (11-06). It used to replace everything in the preview, the hero text layer
		too, so the heading and the Hero text label stopped updating; and the note stayed under the next effect picked. --->
		$("#animationPreviewWrap .animationRandomNote").remove();
		if ($("#animationEffect").val() === "RANDOM") {
			if (liveAnimationEffect) { try { liveAnimationEffect.destroy(); } catch (e) {} liveAnimationEffect = null; }
			$("#animationPreviewWrap").append('<p class="animationRandomNote" style="padding: 20px; position: relative;">A random Vanta effect is picked for each post.</p>');
			return;
		}
		if (!window.VANTA) { return; }
		var effect = $("#animationEffect").val();
		var options = collectAnimationOptions();
		var vantaOptions = {el: "#animationPreviewWrap", mouseControls: false, touchControls: false, gyroControls: false};
		Object.keys(options).forEach(function(key) {
			vantaOptions[key] = (typeof options[key] === "string") ? hexToNumber(options[key]) : options[key];
		});
		applyEffectSpecificVantaOptions(effect, vantaOptions);
		if (liveAnimationEffect) {
			try { liveAnimationEffect.destroy(); } catch(e) {}
		}
		if (window.VANTA[effect]) {
			liveAnimationEffect = VANTA[effect](vantaOptions);
		}
	}

	<!--- The heading over the live canvas, drawn as the post page draws it (getHeroTextPreview, Renderer.cfc getHeroTextHtml), scaled
	to the preview's width the same way the Hero editor's text layer is (the post page draws it for a page about 1100px wide). Redrawn
	when the Hero text window saves. --->
	function refreshAnimationOverlayPreview() {
		var span = $("#animationOverlayPreview");
		jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getHeroTextPreview", dataType: "json",
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", <cfoutput>#heroOwnerJsArg#</cfoutput> } })
			.done(function (response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				var html = (response && response.html) || "";
				if (!html) { span.hide().empty(); $("#animationHeroTextSummary").text("None").attr("title", ""); return; }
				<!--- The label first: the heading only, without its second line. --->
				var heading = $("<div>").html(html).find(".galaxieHeroText");
				var headingText = $.trim(heading.clone().children().remove().end().text() || heading.text());
				$("#animationHeroTextSummary").text(headingText).attr("title", headingText);
				if (!span.length) { return; }
				span.html(html).css("display", "flex");
				var text = span.find(".galaxieHeroText");
				text.css({ width: "90%", zoom: Math.max(0.35, Math.min(1, ($("#animationPreviewWrap").width() || 600) / 1100)) });
			});
	}

	<!--- Shows/hides and relabels the color/numeric/boolean rows for whichever effect is selected, seeding each
	control's value from existingOptions on first load (re-opening this editor on an existing pick) or each
	param's own documented default otherwise - same "controls created once, never recreated, just re-valued/
	re-labeled/shown-or-hidden" approach gradientEditor.cfm settled on for its own single swatch, after finding
	that recreating a Pickr instance on every change was unstable (see that file's own comment on the per-handle
	Pickr approach it replaced), now generalized to numeric sliders and a checkbox too. --->
	<!--- Shades the settings rows that show in turn (k-content, k-alt) with a divider above each in its row's shade, the same look as
	the gradient window (11-05, owner). Run again whenever the effect changes which rows show. --->
	function stripeAnimationRows() {
		var table = $("#animationSettings");
		table.find("> tbody > tr.blockSpacer").remove();
		var alt = false;
		table.find("> tbody > tr").each(function () {
			if ($(this).css("display") === "none") { return; }
			var cls = alt ? "k-alt" : "k-content";
			$(this).children("td").removeClass("k-alt k-content").addClass(cls);
			$('<tr class="blockSpacer"><td colspan="4" class="border ' + cls + '"></td></tr>').insertBefore(this);
			alt = !alt;
		});
		<!--- And one after the last row, between the settings and Submit (11-06, owner). --->
		table.children("tbody").append('<tr class="blockSpacer"><td colspan="4" class="border ' + (alt ? "k-alt" : "k-content") + '"></td></tr>');
	}

	<!--- The color a swatch starts with for the chosen effect: the saved one, else the effect's own default, else the theme's
	accent color. --->
	function animationSwatchSeed(i) {
		var effect = $("#animationEffect").val();
		var colorParams = ANIMATION_EFFECT_PARAMS[effect] || [];
		if (i >= colorParams.length) { return null; }
		var effectDefaults = ANIMATION_EFFECT_COLOR_DEFAULTS[effect] || {};
		return existingOptions[colorParams[i].key] || effectDefaults[colorParams[i].key] || themeAccentColor;
	}

	function applyEffectParams() {
		var effect = $("#animationEffect").val();
		var colorParams = ANIMATION_EFFECT_PARAMS[effect] || [];
		var numericParams = ANIMATION_EFFECT_NUMERIC_PARAMS[effect] || [];
		var boolParams = ANIMATION_EFFECT_BOOL_PARAMS[effect] || [];
		for (var i = 0; i < animationSwatchPickrs.length; i++) {
			var row = $("#animationSwatchRow" + (i + 1));
			if (i < colorParams.length) {
				row.show();
				$("#animationSwatchLabel" + (i + 1)).text(colorParams[i].label + ":");
				if (animationSwatchPickrs[i]) { animationSwatchPickrs[i].setColor(animationSwatchSeed(i)); }
			} else {
				row.hide();
			}
		}
		for (var n = 0; n < 7; n++) {
			var numRow = $("#animationNumRow" + (n + 1));
			if (n < numericParams.length) {
				var p = numericParams[n];
				var seedValue = (typeof existingOptions[p.key] !== "undefined") ? existingOptions[p.key] : p.default;
				numRow.show();
				$("#animationNumLabel" + (n + 1)).text(p.label + ":");
				$("#animationNum" + (n + 1)).attr({min: p.min, max: p.max, step: p.step}).val(seedValue);
				$("#animationNumReadout" + (n + 1)).text(seedValue);
			} else {
				numRow.hide();
			}
		}
		var boolRow = $("#animationBoolRow1");
		if (boolParams.length) {
			var bp = boolParams[0];
			var seedChecked = (typeof existingOptions[bp.key] !== "undefined") ? existingOptions[bp.key] : bp.default;
			boolRow.show();
			$("#animationBoolLabel1").text(bp.label + ":");
			$("#animationBool1").prop("checked", !!seedChecked);
		} else {
			boolRow.hide();
		}
		stripeAnimationRows();
		<!--- Switching the dropdown to an effect that hasn't loaded yet this session (eg. the admin opened this
		editor on a WAVES pick and then tries NET) needs its own engine/effect file fetched before the preview can
		actually render it - the window-open load only ever covers the initial effect. galaxieLoader.heroAnimationEngine()
		is itself a no-op re-fetch for anything already loaded (same whenReady() caching every other lazy-loaded
		library here uses), so calling it again on every switch is cheap. --->
		if (effect === "RANDOM") { refreshAnimationPreview(); return; }
		galaxieLoader.heroAnimationEngine(effect, refreshAnimationPreview);
	}

	function initHeroAnimationEditor() {
		for (var i = 0; i < animationSwatchPickrs.length; i++) {
			(function(index) {
				animationSwatchPickrs[index] = Pickr.create({
					el: "#animationSwatch" + (index + 1),
					theme: "classic",
					default: (index === 0 ? themeAccentColor : "#4facfe"),
					comparison: false,
					position: "bottom-middle",
					components: {
						preview: true,
						opacity: false,
						hue: true,
						interaction: { hex: true, rgba: false, input: true, clear: false, save: true }
					}
				});
				<!--- 2026-11-09: Pickr ignores setColor() until it has finished starting, and then shows its "default", so
				applyEffectParams' seed (the saved color) was lost and the swatch showed the theme's accent color instead
				(gray on some themes). Seed it again once this picker is ready. --->
				animationSwatchPickrs[index].on("init", function(instance) {
					var seed = animationSwatchSeed(index);
					if (seed) { instance.setColor(seed, true); refreshAnimationPreview(); }
				});
				if (typeof galaxieRaisePickr === "function") { animationSwatchPickrs[index].on("show", galaxieRaisePickr); }
				animationSwatchPickrs[index].on("change", refreshAnimationPreview).on("save", function(color, instance) {
					instance.hide();
					refreshAnimationPreview();
				});
			})(i);
		}

		$("#animationEffect").val("<cfoutput>#existingEffect#</cfoutput>").kendoDropDownList({
			change: applyEffectParams
		}).data("kendoDropDownList").wrapper.css("width", "60%");

		$("#animationSpeed").val(existingOptions.speed || 1).on("input", refreshAnimationPreview);

		<!--- 2026-10-03: generic numeric-slider/checkbox bindings - same live-refresh-on-input idiom as the
		Speed slider above, reused for whichever of the 4 numeric slots or 1 boolean slot the current effect is
		using (applyEffectParams() shows/hides/relabels them). The readout span just mirrors the slider's own
		raw value, no unit suffix (unlike Text Size's "px") since these are plain numbers (point counts,
		distances, multipliers) with no single shared unit. --->
		for (var numIndex = 1; numIndex <= 7; numIndex++) {
			(function(n) {
				$("#animationNum" + n).on("input", function() {
					$("#animationNumReadout" + n).text(this.value);
					refreshAnimationPreview();
				});
			})(numIndex);
		}
		$("#animationBool1").on("change", refreshAnimationPreview);

		<!--- The heading preview over the canvas (post only: the Blog Options defaults have no heading). --->
		<cfif not isBlogOptionContext>
		refreshAnimationOverlayPreview();
		$(document).off("galaxieHeroTextSaved.animationEditor").on("galaxieHeroTextSaved.animationEditor", refreshAnimationOverlayPreview);
		</cfif>

		applyEffectParams();
	}

	function onHeroAnimationEditorSubmit() {
		var effect = $("#animationEffect").val();
		var options = collectAnimationOptions();
		var optionsJson = JSON.stringify(options);

		<cfif isBlogOptionContext>
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=saveBlogOptionAnimation",
				data: {
					csrfToken: "<cfoutput>#csrfToken#</cfoutput>",
					blogOptionId: <cfoutput>#URL.optArgs#</cfoutput>,
					animationEffect: effect,
					animationOptions: optionsJson
				},
				dataType: "json",
				success: function(response) {
					if (JSON.parse(response.success) == true) {
						if (liveAnimationEffect) { try { liveAnimationEffect.destroy(); } catch(e) {} }
						$('#heroAnimationEditorWindow').kendoWindow('destroy');
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not save", message: response.errorMessage, icon: "k-ext-warning" }));
					}
				}
			});
		<cfelse>
			<!--- The heading is saved by the Hero text window, not here (11-03). --->

			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=savePostHeroAnimation",
				data: {
					csrfToken: "<cfoutput>#csrfToken#</cfoutput>",
					<cfoutput>#heroOwnerJsArg#</cfoutput>,
					animationEffect: effect,
					animationOptions: optionsJson
				},
				dataType: "json",
				success: function(response) {
					if (JSON.parse(response.success) == true) {
						<!--- 2026-10-01: a live iframe pointing at preview/heroAnimation.cfm, not a static color-swatch placeholder - a
						real iframe is its own browsing context, so it can boot the actual Vanta/Three.js canvas even
						inside TinyMCE's own constrained mini-editor, same trick azureMap.cfm already uses
						(preview/maps.cfm) for its own live map preview. Reads the just-saved postId/effect/options/
						overlay straight back from the DB rather than rebuilding them client-side, so this always
						matches exactly what savePostHeroAnimation just persisted. --->
						<!--- 2026-10-04: bumped from 235x130, same reasoning/kept in sync with
						enclosureImageEditor.cfm's own reopen-fallback copy of this iframe string. --->
						var animationIframeHtml = '<iframe data-type="animation" data-id="<cfoutput>#heroOwner.id#</cfoutput>" src="<cfoutput>#application.baseUrl#</cfoutput>/preview/heroAnimation.cfm?<cfoutput>#heroOwner.idName#=#heroOwner.id#</cfoutput>" width="470" height="260" style="border:0;" scrolling="no"></iframe>';
						try { tinymce.activeEditor.setContent(animationIframeHtml); } catch(e) {}
						try { enclosureUppy.cancelAll(); } catch(e) {}
						<cfif heroOwnerIsPost>try { reloadEnclosureThumbnailPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch(e) {}<cfelse>try { reloadPageCollectionHeroPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch(e) {}</cfif>
						try { window.galaxieRefreshHeroEditorPreview(); } catch (e) {}
						if (liveAnimationEffect) { try { liveAnimationEffect.destroy(); } catch(e) {} }
						$('#heroAnimationEditorWindow').kendoWindow('destroy');
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not save", message: response.errorMessage, icon: "k-ext-warning" }));
					}
				}
			});
		</cfif>
	}
</script>
