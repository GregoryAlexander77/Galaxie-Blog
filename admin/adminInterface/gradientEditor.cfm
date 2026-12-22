<!--- Insert/Edit Gradient popup (window id 77 - see includes/templates/blogJsContent.cfm and
includes/windows/adminInterface.cfm's cfcase value=77). Builds a CSS linear/radial gradient with Grapick
(drag-handle stops/direction) + Pickr (per-stop color, incl. alpha) - assets/libs/grapick and assets/libs/pickr -
plus an optional centered overlay text field, all live-previewed together in one box.

Same Page-Collection-vs-TinyMCE switch as azureMap.cfm/bingMap.cfm (see their own comment) - URL.entityType is set
automatically via window.currentEnclosureEntityType, no otherArgs needed for this window. For a Page Collection's
hero (URL.entityType eq 'pageCollection', URL.optArgs is the pageCollectionId), Submit AJAX-saves directly to
PageCollection.HeroGradient/HeroOverlayText/HeroOverlayTextColor via savePageCollectionHeroGradient and refreshes
the hero preview behind this window, same as the Carousel/Map/Video buttons next to it. Otherwise (opened from
TinyMCE's own Insert > Gradient / toolbar button, URL.optArgs is the postId), Submit sets the active editor's
content to a styled <div>. CORRECTION 2026-09-27 (was wrong here originally): includeGradient is only ever set
true inside enclosureImageEditor.cfm's own toolbarString setup (never in postDetail.cfm's separate main-body
editor - see tinyMce.cfm's cfparam default="false" and how the two calling contexts differ), so this TinyMCE path
is ALWAYS the Post/Page enclosure editor's own mini-TinyMCE instance (#enclosureEditor5544), never a "insert
decorative content into the post body" path. An enclosure is a single-item slot exactly like the image/map/
carousel enclosure types, so this needs setContent() (full replace) same as those, not insertContent() (which
left the enclosure editor's existing placeholder content - e.g. the hardcoded refreshOrm.gif default - sitting
underneath the new gradient, a real bug the user hit live).

Re-opening the editor on a saved gradient (2026-12-22, owner): its colors, type, angle, center, shape and motion are all put back
(parseGradient and restoreSavedGradient below). It used to start over with the two default stops, so Submit replaced the saved colors.
A gradient the controls can't show exactly (a repeating one, one with several layers) is kept as it is, like a pasted one. --->
<!--- 2026-12-09 (owner: every hero editor works like the post's): a Page Collection's gradient is now made exactly as a post's -
the heading in the Hero text window, the save through savePostHeroGradient with pageCollectionId (models/services/Heroes.cfc), and
the preview in the Hero window behind it, which a collection has too now. The collection's own text and color fields that were here
are gone. heroOwner.cfm says whose hero it is. --->
<cfinclude template="heroOwner.cfm">
<cfscript>
	param name="URL.optArgs" default="";
	param name="URL.otherArgs" default="";
	param name="URL.entityType" default="";
	existingGradient = "linear-gradient(90deg, ##4facfe 0%, ##00f2fe 100%)";
	hasSavedGradient = false;
	existingOverlayText = "";
	existingOverlayTextColor = "##ffffff";
	existingOverlayFont = "";
	// 2026-10-03: default matches the fixed size this overlay text already rendered at everywhere before this
	// control existed (Renderer.cfc's own "16" fallback) - except the admin preview box below, which has always
	// shown overlay text at a larger 26px (#gradientOverlayText's own CSS) purely because that preview box is much
	// bigger than the real rendered output. Seeding the slider from the REAL render size (16), not the preview box's
	// own unrelated 26px, so a fresh post's slider position matches what it'll actually look like once saved.
	existingOverlayFontSize = "16";
	if (heroOwner.id gt 0) {
		editingGradientPost = entityLoadByPK(heroOwner.entity, heroOwner.id);
		// 11-02: the post's saved gradient is the starting preview too (it wasn't loaded before), so its motion shows as picked.
		if (isObject(editingGradientPost) and len(editingGradientPost.getHeroGradient() ?: "")) {
			existingGradient = editingGradientPost.getHeroGradient();
			hasSavedGradient = true;
		}
		if (isObject(editingGradientPost)) {
			existingOverlayText = editingGradientPost.getHeroOverlayText() ?: "";
		}
		if (isObject(editingGradientPost) and len(editingGradientPost.getHeroOverlayFont())) {
			existingOverlayFont = editingGradientPost.getHeroOverlayFont();
		}
		if (isObject(editingGradientPost) and len(editingGradientPost.getHeroOverlayFontSize())) {
			existingOverlayFontSize = editingGradientPost.getHeroOverlayFontSize();
		}
	}
	// Theme-scoped font list (only certain fonts are valid per theme) - same application.blog.themes.getThemeFonts()
	// call tinyMce.cfm's own font picker already uses. themeId is already in scope here, set by
	// includes/windows/adminInterface.cfm before dispatching to this window. font.cfm emits the matching
	// @font-face CSS for self-hosted fonts of this theme so the live preview can actually render the choice, not
	// just store a name.
	cfinvoke(component=application.blog.themes, method="getThemeFonts", returnvariable="gradientThemeFonts") {
		cfinvokeargument(name="themeId", value=themeId);
		cfinvokeargument(name="selfHosted", value="1");
		cfinvokeargument(name="includeWebSafeFonts", value="1");
	}
</cfscript>
<cfinclude template="#application.baseUrl#/includes/templates/font.cfm">
<!--- Gradient motion (11-02, owner): saved at the end of the gradient as a comment - see Renderer.cfc getGradientMotion. --->
<cfscript>
	gradientRenderer = createObject("component", application.rendererComponentPath);
	existingMotion = gradientRenderer.getGradientMotion(existingGradient);
	existingGradient = gradientRenderer.getGradientCss(existingGradient);
</cfscript>
<cfoutput>#gradientRenderer.getGradientMotionCss()#</cfoutput>

<cfoutput>
<script>
	<!--- addCss()/getScript() are PRIVATE to galaxieLoader's own closure (see head.cfm, right next to
	fancyBox/plyr/prism) - calling them directly from here as if they were global functions was the actual bug
	behind an earlier "Uncaught ReferenceError: addCss is not defined" - it only ever appeared to work in an
	isolated test harness that happened to define its own same-named stand-in globals, never on a real page. Every
	caller goes through galaxieLoader's own named method instead - see head.cfm's grapickPickr() for the loading
	itself. --->
	var gradientLibsLoaded = false;
	galaxieLoader.grapickPickr(function() {
		gradientLibsLoaded = true;
		<!--- After this window's own script further down (2026-12-22). When the libraries are already there (the window was opened before on
		this page), this runs at once, before that script: the earlier window's functions ran, and then its variables were cleared. --->
		setTimeout(function() { if ($('##gradientPickerContainer').length) { initGradientEditor(); } }, 0);
	});
	<!--- whenReady() (head.cfm) has no failure callback of its own - a blocked/404'd script just leaves its
	"ready" callback never firing, silently. Surfacing that here with a generous timeout instead of leaving the
	Type dropdown as unexplained plain HTML and every stop non-interactive with no indication why - this was
	genuinely hard to diagnose from a bug report alone before this existed. --->
	setTimeout(function() {
		if (!gradientLibsLoaded) {
			$('##gradientPickerContainer').html('<p style="color:##d9534f;">Grapick/Pickr did not finish loading (assets/libs/grapick or assets/libs/pickr) - the gradient stop editor and Type dropdown won\'t work until they do. Check the browser console\'s Network tab for the actual error (404, blocked, etc.).</p>');
		}
	}, 8000);
</script>
</cfoutput>

<style>
	#gradientPreviewWrap {
		position: relative;
		width: 100%;
		height: 220px;
		border: 1px solid #ccc;
		margin-bottom: 12px;
		overflow: hidden;
		box-sizing: border-box;
	}
	#gradientPreviewBg {
		position: absolute;
		top: 0; left: 0; right: 0; bottom: 0;
	}
	<!--- The preview went white when the angle changed with a motion on, but only inside the admin window (11-05, owner). The
	preview is now a layer of its own (isolation), so the moving background can't drop behind the window's own white, and the
	moving background isn't kept on a separate GPU layer (will-change), which some browsers don't repaint when the gradient
	changes mid-animation. --->
	#gradientPreviewWrap { isolation: isolate; }
	#gradientPreviewBg.galaxieGradientMotion { will-change: auto; }
	<!--- The new choices (11-02): the center of a radial or sweep gradient, its shape, and the motion. With a motion picked the
	preview gets the same classes as the post (blogContentCss.cfm), so it moves the way the post will. --->
	#gradientPreviewBg.galaxieGradientMotion { z-index: 0; }
	#gradientPreviewBg.galaxieGradient-drift { top: -30%; left: -30%; right: -30%; bottom: -30%; }
	#gradientOverlayText { z-index: 1; }
	.gradientCenter { display: grid; grid-template-columns: repeat(3, 30px); gap: 4px; }
	.gradientCenter button { width: 30px; height: 30px; min-width: 0; padding: 0; }
	.gradientCenter .fontAwesomeIcon { font-size: .55em; }
	<!--- Ready-made sweeps (2026-12-21): small pictures of the gradients themselves. --->
	.gradientPresets { display: flex; flex-wrap: wrap; gap: 6px; }
	.gradientPresets button { width: 72px; height: 41px; padding: 0; border: 1px solid #999; border-radius: 3px; cursor: pointer; }
	.gradientPresets button:hover, .gradientPresets button:focus { outline: 2px solid #999; outline-offset: 1px; }
	.gradientChoices { display: flex; flex-wrap: wrap; gap: 4px; }
	.gradientChoices .fontAwesomeIcon, .gradientCenter .fontAwesomeIcon { width: 1.25em; text-align: center; }
	<!--- Kendo buttons are flex boxes, which drop the space between the icon and the word. --->
	.gradientChoices .fontAwesomeIcon { margin-right: 4px; }
	<!--- 2026-10-03: kendoTextBox() isn't part of Kendo Core (confirmed - not in the admin bundle,
	kendo.galaxie.admin.min.js, which only Kendo's free/Core widgets ship in), so this stays a plain <input>
	styled with the k-textbox CSS class instead - same bundle-independent, class-only convention
	themeSettings.cfm's own plain text inputs already use (no JS widget call needed to look like Kendo). The
	positioning that makes this double as the live overlay-on-gradient preview stays directly on the input
	itself, same as it was when this was a <textarea>. --->
	#gradientOverlayText {
		position: absolute;
		top: 0; left: 0; right: 0; bottom: 0;
		width: 100%;
		height: 100%;
		border: none;
		background: transparent;
		text-align: center;
		font-size: 26px;
		font-weight: bold;
		padding: 20px;
		box-sizing: border-box;
		outline: none;
		font-family: inherit;
	}
	#gradientPickerContainer {
		height: 40px;
		margin-bottom: 12px;
	}
	<!--- 2026-09-27, superseded the per-handle Pickr approach below (kept as gradientEditor.cfm.bak-per-handle-
	pickr-2026-09-27) - embedding a fresh Pickr instance inside each Grapick handle turned out to be unstable:
	handler.setColor() (called from Pickr's own 'change' event) triggers Grapick to re-render that handle's whole
	DOM, which re-runs the colorEl/setColorPicker setup and creates a SECOND independent Pickr instance on top of
	the first - a real duplicate-button bug the user hit live, not just a cosmetic one. It also meant the popup's
	trigger element kept getting recreated/repositioned, so Pickr's popup had nowhere stable to anchor from.
	Grapick's own per-handle color-picker trigger area is hidden entirely now - color editing happens through the
	one persistent, external "Stop Color" swatch below instead (bound to whichever handle is selected). --->
	#gradientPickerContainer .grp-handler-cp-c {
		display: none !important;
	}
	<!--- Pickr's own CSS hardcodes .pcr-app{z-index:10000}. This admin interface's ambient z-index scale runs well
	above that already (head.cfm sets .tox-tinymce-inline{z-index:30050}, .modal{z-index:30040},
	.modal-backdrop{z-index:30030}), and a real Kendo Window (confirmed live: computed z-index 10003) sits just
	above Pickr's own default too. Without this, Pickr's popup renders correctly (visibility:visible, right
	position) but sits invisibly BEHIND the surrounding Kendo Window - no console error, since nothing failed, it's
	just hidden under something else. --->
	.pcr-app {
		z-index: 30100 !important;
	}
	<!--- The one persistent color-editing trigger - a plain rectangular swatch (not Grapick's own tiny per-handle
	circle) so it's obviously clickable and has a stable position for Pickr's popup to anchor from. --->
	#gradientStopColorSwatch {
		width: 60px;
		height: 26px;
		border: 1px solid #999;
		border-radius: 3px;
		cursor: pointer;
	}
</style>

<table align="left" class="k-content" width="100%" cellpadding="8" cellspacing="0" border="0">
	<tr>
		<td>
			<div id="gradientPreviewWrap">
				<div id="gradientPreviewBg" style="background: <cfoutput>#existingGradient#</cfoutput>;"></div>
				<!--- A post's heading is set in the Hero text window (11-03, owner: it has the shadow and glow); shown here as the post draws it. --->
				<div id="gradientHeroTextPreview" style="position:absolute;inset:0;z-index:1;display:none;align-items:center;justify-content:center;pointer-events:none;overflow:hidden;font-family:Arial, Helvetica, sans-serif;"></div>
			</div>
		</td>
	</tr>
	<tr>
		<td>
			<div id="gradientPickerContainer"></div>
		</td>
	</tr>
	<tr>
		<td>
			<button id="gradientPasteButton" class="k-button normalFontWeight" type="button" onclick="javascript:createAdminInterfaceWindow(78,0);" title="Paste CSS for a gradient made somewhere else">Paste Custom Gradient</button>
			<button id="gradientClearButton" class="k-button normalFontWeight" type="button" onclick="javascript:clearCustomGradient();" title="Clear the pasted gradient and build one here instead">Clear</button>
			<span id="gradientCustomModeNotice" style="display:none; margin-left: 10px; font-style: italic;">Using a pasted gradient - the stop editor above is disabled. Click Clear to build one instead.</span>
		</td>
	</tr>
	<tr>
		<td>
			<!--- The settings, one to a row with alternating shading and dividers (11-04, owner: "this ui is crowded"); the Angle has its own
			row, and Center and Shape too. Rows that only apply to some types or motions are hidden with their dividers by class. --->
			<cfset blockClass = "">
			<cfoutput>
			<table align="left" class="k-content adminBlocks" id="gradientSettings" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
				<colgroup><col style="width: 20%"><col></colgroup>
				<!--- First, at the top (11-05, owner). --->
				<!--- Hero text (11-03, owner): a post's heading is set in the Hero text window, the same one the picture, animation and
				moving hero use (font, size, color, shadow and glow). Saving here leaves the heading as it is. A Page Collection keeps its own
				text and color further down. --->
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr>
					<td class="#blockClass#" align="right">Hero text:</td>
					<td class="#blockClass#">
						<button type="button" class="k-button normalFontWeight" onclick="createAdminInterfaceWindow(109, #heroOwner.id#);" title="The heading and words shown over the hero"><i class="fontAwesomeIcon fas fa-heading" style="margin-right: 4px;"></i> Hero text...</button>
						<span style="margin-left: 8px; display: inline-block; max-width: 60%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; vertical-align: middle;" id="gradientHeroTextSummary" title="#encodeForHtmlAttribute(existingOverlayText)#">#len(existingOverlayText) ? encodeForHtml(existingOverlayText) : "None"#</span>
					</td>
				</tr>
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr>
					<td class="#blockClass#" align="right"><label for="gradientStopColorSwatch">Stop Color:</label></td>
					<td class="#blockClass#">
						<div id="gradientStopColorSwatch"></div>
					</td>
				</tr>
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr>
					<td class="#blockClass#" align="right"><label for="gradientType">Type:</label></td>
					<td class="#blockClass#">
						<select id="gradientType" style="width: 220px;">
							<option value="linear">Linear</option>
							<option value="radial">Radial</option>
							<option value="conic">Sweep</option>
						</select>
					</td>
				</tr>
				<!--- Ready-made sweeps (2026-12-21, owner: a sweep looked bad out of the box). --->
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer gradientPresetRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr class="gradientPresetRow" style="display: none;">
					<td class="#blockClass#" align="right"><label>Presets:</label></td>
					<td class="#blockClass#">
						<div class="gradientPresets" id="gradientPresets" role="group" aria-label="Sweep presets"></div>
						<div class="k-form-hint" style="display: block;">Pick one to start from, then change its colors, angle or center.</div>
					</td>
				</tr>
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer gradientAngleRow"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr class="gradientAngleRow">
					<td class="#blockClass#" align="right"><label for="gradientAngle">Angle:</label></td>
					<td class="#blockClass#">
						<input type="range" id="gradientAngle" min="0" max="360" value="90" style="width: 60%;">
					</td>
				</tr>
				<!--- Where a radial or sweep gradient is centered, and a radial one's shape (11-02). --->
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer gradientCenterRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr class="gradientCenterRow" id="gradientCenterRow" style="display: none;">
					<td class="#blockClass#" align="right"><label>Center:</label></td>
					<td class="#blockClass#">
						<div class="gradientCenter" id="gradientCenter" role="radiogroup" aria-label="Where the gradient is centered"></div>
					</td>
				</tr>
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer gradientShapeRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr class="gradientShapeRow" style="display: none;">
					<td class="#blockClass#" align="right"><label>Shape:</label></td>
					<td class="#blockClass#">
						<div class="gradientChoices" id="gradientShape" role="radiogroup" aria-label="Shape">
							<button type="button" class="k-button normalFontWeight" data-value="ellipse"><i class="fontAwesomeIcon far fa-circle" style="transform: scaleX(1.4);"></i> Ellipse</button>
							<button type="button" class="k-button normalFontWeight" data-value="circle"><i class="fontAwesomeIcon far fa-circle"></i> Circle</button>
						</div>
					</td>
				</tr>
				<!--- Motion (11-02, owner): plain CSS on the post's hero; the cards and the cover stay still. --->
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr>
					<td class="#blockClass#" align="right"><label>Motion:</label></td>
					<td class="#blockClass#">
						<div class="gradientChoices" id="gradientMotion" role="radiogroup" aria-label="Motion">
							<button type="button" class="k-button normalFontWeight" data-value=""><i class="fontAwesomeIcon fas fa-pause"></i> None</button>
							<button type="button" class="k-button normalFontWeight" data-value="drift" title="The colors slowly wander"><i class="fontAwesomeIcon fas fa-wind"></i> Slow drift</button>
							<button type="button" class="k-button normalFontWeight" data-value="shift" title="The colors slowly change"><i class="fontAwesomeIcon fas fa-palette"></i> Color shift</button>
							<button type="button" class="k-button normalFontWeight" data-value="breathe" title="The gradient gently grows and shrinks"><i class="fontAwesomeIcon fas fa-lungs"></i> Breathe</button>
						</div>
						<div class="k-form-hint" style="display: block;">Moves on the post's own page. The cards and the cover stay still, and so does the post for visitors who asked their device for less motion.</div>
					</td>
				</tr>
				<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
				<tr class="blockSpacer gradientSpeedRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
				<tr class="gradientSpeedRow" id="gradientSpeedRow" style="display: none;">
					<td class="#blockClass#" align="right"><label>Speed:</label></td>
					<td class="#blockClass#">
						<div class="gradientChoices" id="gradientSpeed" role="radiogroup" aria-label="Speed">
							<button type="button" class="k-button normalFontWeight" data-value="slow"><i class="fontAwesomeIcon fas fa-feather"></i> Slow</button>
							<button type="button" class="k-button normalFontWeight" data-value=""><i class="fontAwesomeIcon fas fa-gauge"></i> Normal</button>
							<button type="button" class="k-button normalFontWeight" data-value="fast"><i class="fontAwesomeIcon fas fa-bolt"></i> Lively</button>
						</div>
					</td>
				</tr>
				<!--- A divider between the settings and Submit (11-06, owner). --->
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
			</table>
			</cfoutput>
		</td>
	</tr>
	<tr valign="middle" height="30px">
		<!--- Plain (k-content), never the shade of the row above it (11-05, owner). --->
		<td valign="bottom" align="left" class="k-content">
			<!--- Submit only, like the other admin windows (11-04, owner): the window's own close button cancels. --->
			<button id="gradientSubmitButton" class="k-button k-primary" type="button" onclick="javascript:onGradientEditorSubmit();">Submit</button>
		</td>
	</tr>
</table>

<script>
	var gradientPicker = null;
	<!--- Non-null while a pasted gradient (window 78) is active - see applyCustomGradient()/clearCustomGradient()
	below. Submit uses this instead of gradientPicker.getValue() whenever it's set. --->
	var customGradientValue = null;
	<!--- One persistent Pickr instance (created once in initGradientEditor(), never recreated) bound to the "Stop
	Color" swatch, plus whichever Grapick handle is currently selected - see the 'handler:select' listener below.
	Editing a stop's color no longer creates/destroys any Pickr instance, unlike the earlier per-handle approach
	this replaced (see the big comment on #gradientPickerContainer .grp-handler-cp-c in the <style> block above). --->
	var stopColorPickr = null;
	var selectedHandler = null;
	<!--- The gradient saved with this hero, without its motion; empty when it has none (2026-12-22). --->
	var savedGradient = "<cfoutput>#hasSavedGradient ? encodeForJavaScript(existingGradient) : ""#</cfoutput>";
	<!--- gradientCenter is a name from GRADIENT_CENTERS, or a preset's own position outside the picture (2026-12-21). --->
	<!--- The new choices (11-02). Grapick writes "<type>-gradient(<direction>, <stops>)", so the center and shape (radial: "ellipse at
	top left") and the sweep's start angle and center (conic: "from 90deg at 20% 20%") are given to it as the direction. --->
	var gradientCenter = "center", gradientShape = "ellipse";
	var gradientMotion = "<cfoutput>#encodeForJavaScript(existingMotion.motion)#</cfoutput>", gradientSpeed = "<cfoutput>#encodeForJavaScript(existingMotion.speed)#</cfoutput>";
	var GRADIENT_CENTERS = [["top left", "20% 20%"], ["top", "50% 15%"], ["top right", "80% 20%"], ["left", "15% 50%"], ["center", "50% 50%"], ["right", "85% 50%"], ["bottom left", "20% 80%"], ["bottom", "50% 85%"], ["bottom right", "80% 80%"]];
	<!--- Sweep presets (2026-12-21, owner). A plain sweep shows a pinched point in the middle and a hard line where its last color meets its
	first. These have their center just outside the picture, close colors over the part that shows (up to "span", in percent of the turn),
	and the first color again at the end, so there is no line even when the angle is changed. --->
	var SWEEP_PRESETS = [
		{ name: "Dusk", center: "-10% -10%", angle: 90, span: 25, colors: ["#1f2a5c", "#5b3f8c", "#b0588f"] },
		{ name: "Ocean", center: "-10% 110%", angle: 0, span: 25, colors: ["#0b3c5d", "#1c7293", "#3fa7b5"] },
		{ name: "Forest", center: "110% -10%", angle: 180, span: 25, colors: ["#123c33", "#2a6b4f", "#74a66a"] },
		{ name: "Ember", center: "110% 110%", angle: 270, span: 25, colors: ["#5a1a2b", "#a63d40", "#e08e45"] },
		{ name: "Slate", center: "50% -40%", angle: 110, span: 38, colors: ["#1f2933", "#3e4c59", "#7b8794"] },
		{ name: "Rose", center: "-10% 110%", angle: 0, span: 25, colors: ["#7a3b5e", "#c06c84", "#f0a8a0"] },
		{ name: "Sky", center: "110% -10%", angle: 180, span: 25, colors: ["#2b5fa8", "#5b9bd5", "#a9d2f3"] },
		{ name: "Sand", center: "-10% -10%", angle: 90, span: 25, colors: ["#b08968", "#ddb892", "#f3dfc1"] }
	];
	function sweepPresetStops(p) { return [[0, p.colors[0]], [Math.round(p.span / 2), p.colors[1]], [p.span, p.colors[2]], [100, p.colors[0]]]; }
	function sweepPresetCss(p) {
		return 'conic-gradient(from ' + p.angle + 'deg at ' + p.center + ', ' + $.map(sweepPresetStops(p), function (s) { return s[1] + ' ' + s[0] + '%'; }).join(', ') + ')';
	}
	function applySweepPreset(p) {
		if (!gradientPicker) { return; }
		gradientPicker.getHandlers().slice().forEach(function (h) { h.remove(); });
		$.each(sweepPresetStops(p), function (i, s) { gradientPicker.addHandler(s[0], s[1], 1); });
		selectedHandler = gradientPicker.getSelected() || gradientPicker.getHandlers()[gradientPicker.getHandlers().length - 1];
		if (stopColorPickr && selectedHandler) { stopColorPickr.setColor(selectedHandler.getColor()); }
		$('#gradientAngle').val(p.angle);
		gradientCenter = p.center;
		pickChoice('#gradientCenter', gradientCenter);
		applyGradientDirection();
	}
	<!--- Reads a saved gradient back into this window's own settings: { type, angle, center, shape, stops: [[position, color], ...] }.
	Null when they can't show it exactly (repeating, several layers, sizes, corners, stops in pixels): it is then kept as it is. --->
	function splitGradientList(text) {
		var parts = [], depth = 0, part = '';
		$.each(String(text).split(''), function (i, c) {
			if (c === '(') { depth++; } else if (c === ')') { depth--; }
			if (c === ',' && depth === 0) { parts.push($.trim(part)); part = ''; } else { part += c; }
		});
		parts.push($.trim(part));
		return parts;
	}
	function parseGradient(css) {
		css = $.trim(String(css || '').replace(/\s+/g, ' ')).replace(/\s*;$/, '');
		var found = /^(linear|radial|conic)-gradient\((.*)\)$/i.exec(css);
		if (!found || splitGradientList(css).length > 1) { return null; }
		var result = { type: found[1].toLowerCase(), angle: 90, center: 'center', shape: 'ellipse', stops: [] };
		var parts = splitGradientList(found[2]), first = parts[0].toLowerCase(), m, at;
		if (result.type === 'linear') {
			if ((m = /^(\d+)deg$/.exec(first))) { result.angle = Number(m[1]); parts.shift(); }
			else if ((m = /^to (top|right|bottom|left)$/.exec(first))) { result.angle = { top: 0, right: 90, bottom: 180, left: 270 }[m[1]]; parts.shift(); }
			else { result.angle = 180; }
		} else if (result.type === 'radial') {
			if ((m = /^(?:(ellipse|circle)\b ?)?(?:at (.+))?$/.exec(first))) {
				result.shape = m[1] || 'ellipse'; at = m[2]; parts.shift();
				if (at && at !== '50% 50%') { result.center = at; }
			}
		} else {
			result.angle = 0;
			if ((m = /^(?:from (\d+)deg ?)?(?:at (.+))?$/.exec(first))) {
				result.angle = Number(m[1] || 0); at = m[2]; parts.shift();
				if (at && at !== 'center') {
					<!--- The sweep's centers are saved as percentages (gradientDirection); a word here would come out as another place. --->
					if (!/^-?[\d.]+% -?[\d.]+%$/.test(at)) { return null; }
					var named = $.grep(GRADIENT_CENTERS, function (c) { return c[1] === at; })[0];
					result.center = named ? named[0] : at;
				}
			}
		}
		if (result.angle > 360 || parts.length < 2) { return null; }
		for (var i = 0; i < parts.length; i++) {
			m = /^(.+?)(?: (\d*\.?\d+)%)?$/.exec(parts[i]);
			if (!m || !CSS.supports('color', m[1])) { return null; }
			<!--- Without a position the first stop is at the start and the last one at the end; the browser works out one in between. --->
			var position = m[2] !== undefined ? Number(m[2]) : (i === 0 ? 0 : (i === parts.length - 1 ? 100 : NaN));
			if (!(position <= 100) || (i > 0 && position < result.stops[i - 1][0])) { return null; }
			result.stops.push([position, m[1]]);
		}
		return result;
	}
	<!--- Puts the saved gradient's settings back in the controls, once they are all made. --->
	function restoreSavedGradient() {
		if (!savedGradient) { return; }
		var saved = parseGradient(savedGradient);
		if (!saved) { applyCustomGradient(savedGradient); return; }
		gradientPicker.getHandlers().slice().forEach(function (h) { h.remove(); });
		$.each(saved.stops, function (i, s) { gradientPicker.addHandler(s[0], s[1], 1); });
		selectedHandler = gradientPicker.getSelected() || gradientPicker.getHandlers()[gradientPicker.getHandlers().length - 1];
		if (stopColorPickr && selectedHandler) { stopColorPickr.setColor(selectedHandler.getColor()); }
		getGradientTypeWidget().value(saved.type);
		$('#gradientAngle').val(saved.angle);
		gradientCenter = saved.center; gradientShape = saved.shape;
		pickChoice('#gradientCenter', gradientCenter); pickChoice('#gradientShape', gradientShape);
		applyGradientDirection();
	}
	function gradientType() { var w = getGradientTypeWidget(); return w ? w.value() : $('#gradientType').val(); }
	function gradientDirection() {
		var type = gradientType(), angle = $('#gradientAngle').val();
		if (type === 'radial') { return gradientShape + ' at ' + gradientCenter; }
		if (type === 'conic') { var c = $.grep(GRADIENT_CENTERS, function (x) { return x[0] === gradientCenter; })[0]; return 'from ' + angle + 'deg at ' + (c ? c[1] : gradientCenter); }
		return angle + 'deg';
	}
	function applyGradientDirection() {
		var type = gradientType();
		if (gradientPicker) { gradientPicker.setType(type); gradientPicker.setDirection(gradientDirection()); }
		$('.gradientAngleRow').toggle(type !== 'radial');
		stripeGradientRows();
		$('.gradientCenterRow').toggle(type !== 'linear');
		$('.gradientPresetRow').toggle(type === 'conic');
		$('.gradientShapeRow').toggle(type === 'radial');
		refreshGradientPreview();
	}
	<!--- A row of buttons that work as one choice: the picked one is the primary button. --->
	function pickChoice(box, value) {
		$(box).find('button').each(function () { var on = String($(this).data('value')) === String(value); $(this).toggleClass('k-primary', on).attr('aria-checked', on ? 'true' : 'false'); });
	}
	<!--- What is saved: the gradient, then the motion as a comment (Renderer.cfc getGradientMotion reads it back). --->
	function gradientWithMotion(css) {
		css = String(css || '').replace(/\s*\/\*\s*galaxieMotion:[^*]*\*\//gi, '');
		return gradientMotion ? css + ' /* galaxieMotion: ' + gradientMotion + (gradientSpeed ? ' ' + gradientSpeed : '') + ' */' : css;
	}
	function showGradientMotion() {
		var bg = $('#gradientPreviewBg');
		bg.removeClass(function (i, c) { return (c.match(/(^|\s)galaxieGradient\S*/g) || []).join(' '); });
		if (gradientMotion) { bg.addClass('galaxieGradientMotion galaxieGradient-' + gradientMotion + (gradientSpeed ? ' galaxieGradient-' + gradientSpeed : '')); }
		$('.gradientSpeedRow').toggle(!!gradientMotion);
		stripeGradientRows();
	}

	function refreshGradientPreview() {
		var value = customGradientValue || (gradientPicker ? gradientPicker.getValue() : '');
		$('#gradientPreviewBg').css('background', value);
	}

	<!--- initGradientEditor() only runs once Grapick+Pickr have both loaded (see the getScript().done() chain
	below) and only converts #gradientType to a real Kendo widget as its last step - if that never ran (a script
	failed to load, or threw partway through), .data('kendoDropDownList') is undefined. Centralizing the lookup
	here so callers can check once instead of each repeating the same undefined-guard. --->
	function getGradientTypeWidget() {
		return $('#gradientType').data('kendoDropDownList') || null;
	}

	<!--- Called from gradientPasteEditor.cfm (window 78) via window.applyCustomGradient - shares this window's
	global JS scope (iframe: false), same as every createAdminInterfaceWindow popup. Per the "Custom takes over"
	decision: disables the Grapick stop editor and the Type/Angle controls (a pasted gradient already encodes its
	own type/angle/stops) rather than trying to keep both in sync. --->
	function applyCustomGradient(value) {
		customGradientValue = value;
		refreshGradientPreview();
		$('#gradientPickerContainer').css({ opacity: 0.4, 'pointer-events': 'none' });
		var typeWidget = getGradientTypeWidget();
		if (typeWidget) { typeWidget.enable(false); }
		$('#gradientAngle').prop('disabled', true);
		$('.gradientCenterRow, .gradientShapeRow, .gradientPresetRow').hide();
		stripeGradientRows();
		$('#gradientCustomModeNotice').show();
	}
	window.applyCustomGradient = applyCustomGradient;

	<!--- Clears the pasted gradient AND resets Grapick's own stops back to the default two - a plain "go back to
	the stop editor" wouldn't restore anything sensible if the user had already been fiddling with stops before
	pasting, so this is a genuine full reset of both inputs, not just a mode toggle. --->
	function clearCustomGradient() {
		customGradientValue = null;
		$('#gradientPickerContainer').css({ opacity: 1, 'pointer-events': 'auto' });
		var typeWidget = getGradientTypeWidget();
		if (typeWidget) { typeWidget.enable(true); typeWidget.value('linear'); }
		$('#gradientAngle').prop('disabled', false);
		$('#gradientCustomModeNotice').hide();

		if (gradientPicker) {
			gradientPicker.getHandlers().slice().forEach(function(h) { h.remove(); });
			gradientPicker.addHandler(0, '#4facfe', 1);
			gradientPicker.addHandler(100, '#00f2fe', 1);
			gradientPicker.setType('linear');
			gradientPicker.setDirection('90deg');
			<!--- The new handlers need their own selection synced back into the shared swatch, same as
			initGradientEditor() does right after its own addHandler() calls. --->
			selectedHandler = gradientPicker.getSelected() || gradientPicker.getHandlers()[gradientPicker.getHandlers().length - 1];
			if (stopColorPickr && selectedHandler) { stopColorPickr.setColor(selectedHandler.getColor()); }
		}
		$('#gradientAngle').val(90);
		$('.gradientAngleRow').show();
		gradientCenter = 'center'; gradientShape = 'ellipse';
		pickChoice('#gradientCenter', gradientCenter); pickChoice('#gradientShape', gradientShape);
		$('.gradientCenterRow, .gradientShapeRow, .gradientPresetRow').hide();
		stripeGradientRows();
		refreshGradientPreview();
	}

	function initGradientEditor() {
		gradientPicker = new Grapick({
			el: '#gradientPickerContainer',
			direction: 'right'
		});

		gradientPicker.addHandler(0, '#4facfe', 1);
		gradientPicker.addHandler(100, '#00f2fe', 1);

		<!--- One Pickr instance, created once, bound to the stable "Stop Color" swatch - see the big comment on
		#gradientPickerContainer .grp-handler-cp-c in the <style> block above for why this replaced creating a
		fresh Pickr instance inside each Grapick handle (that approach duplicated itself every time a color was
		picked, since setColor() triggers Grapick to re-render the handle, which re-ran the setup code again). --->
		stopColorPickr = Pickr.create({
			el: '#gradientStopColorSwatch',
			theme: 'classic',
			default: '#4facfe',
			comparison: false,
			position: 'bottom-middle',
			components: {
				preview: true,
				opacity: true,
				hue: true,
				interaction: { hex: true, rgba: true, input: true, clear: false, save: true }
			}
		});
		<!--- 'save' gets its own (color, instance) args from Pickr, same shape as 'change' - documented as "also
		fired on clear with null as color", so guard for that even though this config's own clear button is
		disabled. Applying the color again here (not just relying on 'change' having already fired) makes 'save'
		self-sufficient - a user hit a live case where the stop's color wasn't ending up applied, which a missed or
		out-of-order 'change' would explain. The null-check on stopColorPickr itself guards a live
		"Cannot read properties of null (reading 'hide')" crash on this exact line that couldn't be reproduced in
		isolated testing - cheap to guard regardless of the exact trigger. --->
		if (typeof galaxieRaisePickr === 'function') { stopColorPickr.on('show', galaxieRaisePickr); }<!--- A page opened before 12-05 has no galaxieRaisePickr: without the check, this window stopped here and the Type list never became a dropdown. --->
		stopColorPickr.on('change', function(color) {
			if (selectedHandler && color) { selectedHandler.setColor(color.toRGBA().toString()); }
		}).on('save', function(color) {
			if (selectedHandler && color) { selectedHandler.setColor(color.toRGBA().toString()); }
			if (stopColorPickr) { stopColorPickr.hide(); }
		});

		<!--- Grapick auto-selects the last-added handle (confirmed live - the second addHandler() call above ends
		up with the .grp-handler-selected class), so sync the swatch to it now rather than waiting for a first
		click. --->
		selectedHandler = gradientPicker.getSelected() || gradientPicker.getHandlers()[gradientPicker.getHandlers().length - 1];
		if (selectedHandler) { stopColorPickr.setColor(selectedHandler.getColor()); }

		gradientPicker.on('handler:select', function(handler) {
			selectedHandler = handler;
			stopColorPickr.setColor(handler.getColor());
		});

		gradientPicker.on('change', refreshGradientPreview);
		refreshGradientPreview();

		$('#gradientType').kendoDropDownList({
			change: function() { applyGradientDirection(); }
		});

		$('#gradientAngle').on('input', function() { applyGradientDirection(); });

		<!--- The center grid, shape, motion and speed (11-02). --->
		$.each(GRADIENT_CENTERS, function (i, c) {
			$('#gradientCenter').append($('<button type="button" class="k-button" role="radio"></button>').attr({ 'data-value': c[0], title: c[0], 'aria-label': 'Center: ' + c[0] })
				.append('<i class="fontAwesomeIcon fas fa-circle"></i>'));
		});
		$.each(SWEEP_PRESETS, function (i, p) {
			$('#gradientPresets').append($('<button type="button"></button>').attr({ title: p.name, 'aria-label': 'Preset: ' + p.name }).css('background', sweepPresetCss(p))
				.on('click', function () { applySweepPreset(p); }));
		});
		$('#gradientCenter').on('click', 'button', function () { gradientCenter = String($(this).data('value')); pickChoice('#gradientCenter', gradientCenter); applyGradientDirection(); });
		$('#gradientShape').on('click', 'button', function () { gradientShape = String($(this).data('value')); pickChoice('#gradientShape', gradientShape); applyGradientDirection(); });
		$('#gradientMotion').on('click', 'button', function () { gradientMotion = String($(this).data('value')); pickChoice('#gradientMotion', gradientMotion); showGradientMotion(); });
		$('#gradientSpeed').on('click', 'button', function () { gradientSpeed = String($(this).data('value')); pickChoice('#gradientSpeed', gradientSpeed); showGradientMotion(); });
		pickChoice('#gradientCenter', gradientCenter); pickChoice('#gradientShape', gradientShape);
		pickChoice('#gradientMotion', gradientMotion); pickChoice('#gradientSpeed', gradientSpeed);
		showGradientMotion();
		restoreSavedGradient();

		<!--- 2026-10-01: font picker is Post-only (the dropdown isn't rendered at all for a Page Collection -
		see the cfif around it above), so guard its init the same way. Applies the chosen font to the live
		preview textarea immediately, same "always show what you'll actually get" intent as refreshGradientPreview()
		itself - not just a name stored for later. --->
		if ($('#gradientOverlayFont').length) {
			<!--- 2026-10-03: shows each font rendered in its own face while browsing the list - same
			kendo.data.DataSource + template pattern themeSettings.cfm's own bodyFontDropdown already uses (Font/
			FontFace fields, both the same value from getThemeFonts()'s own query). Local inline data (not a
			remote transport) since gradientThemeFonts is already the exact theme-scoped, self-hosted+web-safe
			list this field needs - no reason to re-fetch the full font library bodyFontDropdown pulls from. --->
			var gradientFontDs = new kendo.data.DataSource({
				data: <cfoutput>#serializeJson(gradientThemeFonts)#</cfoutput>
			});
			$('#gradientOverlayFont').kendoDropDownList({
				dataTextField: 'Font',
				dataValueField: 'Font',
				dataSource: gradientFontDs,
				optionLabel: 'Default',
				template: '<label style="font-family:\'#:data.FontFace#\'">#:data.Font#</label>',
				change: function() {
					$('#gradientOverlayText').css('font-family', this.value() ? ('"' + this.value() + '"') : 'inherit');
				}
			}).data('kendoDropDownList').wrapper.css('width', '60%');
			$('#gradientOverlayFont').data('kendoDropDownList').value('<cfoutput>#existingOverlayFont#</cfoutput>');
			$('#gradientOverlayText').css('font-family', $('#gradientOverlayFont').val() ? ('"' + $('#gradientOverlayFont').val() + '"') : 'inherit');

			<!--- 2026-10-03: live-sizes the same preview textarea the font picker above already live-styles -
			same "always show what you'll actually get" intent. --->
			$('#gradientOverlayText').css('font-size', $('#gradientOverlayFontSize').val() + 'px');
			$('#gradientOverlayFontSize').on('input', function() {
				$('#gradientOverlayFontSizeReadout').text(this.value + 'px');
				$('#gradientOverlayText').css('font-size', this.value + 'px');
			});
		}
	}

	<!--- A post's heading over the preview, drawn as the post page draws it (getHeroTextPreview) and scaled to the preview's width;
	redrawn when the Hero text window saves. --->
	function refreshGradientHeroText() {
		var layer = $('#gradientHeroTextPreview');
		if (!layer.length) { return; }
		jQuery.ajax({ type: 'post', url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getHeroTextPreview', dataType: 'json',
			data: { csrfToken: '<cfoutput>#csrfToken#</cfoutput>', <cfoutput>#heroOwnerJsArg#</cfoutput> } })
			.done(function (response) {
				if (typeof response === 'string') { try { response = JSON.parse(response); } catch (e) {} }
				var html = (response && response.html) || '';
				if (!html) { layer.hide().empty(); $('#gradientHeroTextSummary').text('None').attr('title', ''); return; }
				layer.html(html).css('display', 'flex');
				var text = layer.find('.galaxieHeroText');
				var headingText = $.trim(text.clone().children().remove().end().text() || text.text());
				$('#gradientHeroTextSummary').text(headingText).attr('title', headingText);
				text.css({ width: '90%', zoom: Math.max(0.35, Math.min(1, ($('#gradientPreviewWrap').width() || 600) / 1100)) });
			});
	}
	$(function () {
		refreshGradientHeroText();
		$(document).off('galaxieHeroTextSaved.gradientEditor').on('galaxieHeroTextSaved.gradientEditor', refreshGradientHeroText);
	});

	<!--- The settings rows alternate their shading over the rows that show (11-04): Center, Shape and Speed come and go with the type
	and the motion. Each row's divider takes its row's shade. --->
	function stripeGradientRows() {
		var alt = false;
		$("#gradientSettings > tbody > tr").not(".blockSpacer").each(function () {
			if ($(this).css("display") === "none") { return; }
			var cls = alt ? "k-alt" : "k-content";
			$(this).children("td").removeClass("k-alt k-content").addClass(cls);
			$(this).prev("tr.blockSpacer").children("td").removeClass("k-alt k-content").addClass(cls);
			alt = !alt;
		});
	}

	function onGradientEditorSubmit() {
		var gradientCss = customGradientValue || (gradientPicker ? gradientPicker.getValue() : $('#gradientPreviewBg').css('background-image'));
		var gradientPreviewCss = gradientCss;
		gradientCss = gradientWithMotion(gradientCss);
		var overlayText = $('#gradientOverlayText').val() || '';
		<!--- Kendo's ColorPicker keeps its bound <input>'s value attribute in sync (same as carouselItems.cfm's
		identical widget, read there via plain form post) - defensive against either a "#ffffff" or "ffffff"
		return format, since that isn't documented consistently across Kendo versions. --->
		var overlayTextColor = $('#gradientOverlayTextColor').val() || '#ffffff';
		if (overlayTextColor.charAt(0) !== '#') { overlayTextColor = '#' + overlayTextColor; }
		<!--- Post-only field - $('#gradientOverlayFont') simply doesn't exist in the Page Collection branch (see
		the cfif around its row above), so this is just '' there, matching that branch's AJAX payload never
		having sent a font to begin with. --->
		var overlayFont = $('#gradientOverlayFont').val() || '';
		<!--- Same Post-only reasoning as overlayFont above - $('#gradientOverlayFontSize') doesn't exist in the
		Page Collection branch either. --->
		var overlayFontSize = $('#gradientOverlayFontSize').val() || '';

			<!--- Sizing here (width:235px, height:130px, overflow:hidden, padding:10px, font-size:16px) must match
			Renderer.cfc's renderHeroGradientHtml() exactly - this is the client-side preview shown immediately
			after Save (before Submit persists it and a later reload renders the real server HTML). A plain fixed
			width matches renderEnclosureVideoPreview()'s own established 235x130 admin-thumbnail size - a
			max-width:1200px + margin:0 auto responsive/centering version was tried first and confirmed live (via
			the user's own DevTools inspection) to genuinely render as a 1200x130 box, ~150px offset from the left
			margin - too wide for this admin column's real available width, with margin:auto centering it inside
			an oversized parent rather than the visible content area. A small fixed pixel box sidesteps that
			entirely, same as the video preview already does in this exact container. --->
			<!--- 2026-10-01: single quotes, not double - this span sits inside a double-quoted style="..."
			attribute, so a double-quoted font name broke out of it early (same bug/fix as
			Renderer.cfc's renderHeroGradientHtml()). --->
			var overlayFontCss = overlayFont ? ("font-family:'" + overlayFont + "';") : '';
			var overlayFontSizeCss = (overlayFontSize || '16') + 'px';
			<!--- No heading in the editor's content (11-03): the Hero editor draws the post's heading as its own layer. --->
			var overlayHtml = false
				? '<div data-type="gradient" style="width:235px;height:130px;overflow:hidden;background:' + gradientPreviewCss + ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;padding:10px;"><span style="color:' + overlayTextColor + ';font-size:' + overlayFontSizeCss + ';font-weight:bold;text-align:center;' + overlayFontCss + '">' + overlayText + '</span></div>'
				: '<div data-type="gradient" style="width:235px;height:130px;overflow:hidden;background:' + gradientPreviewCss + ';box-sizing:border-box;padding:10px;"></div>';
			<!--- Post has no plain-string hero field the way PageCollection.HeroImageUrl does - EnclosureMedia/Map/
			Carousel/PageCollection's own EntitySave calls are what actually persist THEIR hero types, and until
			today nothing did that for a gradient. Originally this branch only called setContent() (visual only) -
			a real bug the user hit live: the gradient showed in the editor, but clicking the enclosure editor's own
			Submit didn't save it anywhere, since Submit only checks whether the editor is EMPTY (to remove an
			existing enclosure) and never takes arbitrary editor content and persists it - that's specific to each
			enclosure type's own save call, same as this one now is. See Post.cfc's new HeroGradient/HeroOverlayText/
			HeroOverlayTextColor properties and blog.cfc's savePostHeroGradient(). --->
			jQuery.ajax({
				type: 'post',
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=savePostHeroGradient',
				data: {
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					<cfoutput>#heroOwnerJsArg#</cfoutput>,
					heroGradient: gradientCss 
				},
				dataType: "json",
				success: function(response) {
					if (JSON.parse(response.success) == true) {
						<!--- setContent(), not insertContent() - this is always the Post/Page enclosure editor's
						own mini-TinyMCE instance (see the file header comment above), and an enclosure is a
						single-item slot same as the image/map/carousel enclosure types (which all use setContent()
						too, e.g. bingMap.cfm). Using insertContent() here left whatever was already in the editor -
						e.g. the enclosure editor's hardcoded refreshOrm.gif placeholder - sitting underneath the new
						gradient instead of being replaced by it. --->
						tinymce.activeEditor.setContent(overlayHtml);
						<!--- The Image Quality slider / Estimate Image Size button belong to the Uppy upload flow -
						they make no sense once a gradient is what's actually set, so hide their rows in the
						still-open enclosure editor window behind this one. Each is its own <tr> in
						enclosureImageEditor.cfm (no shared wrapper id), so target each by its own element and hide
						the closest row - wrapped defensively like enclosureUppy.cancelAll() above, same shared-scope
						reasoning. This only affects the window instance that's open right now - reopening the
						enclosure editor fresh re-renders these rows visible again, since nothing here changes what
						enclosureImageEditor.cfm itself renders on a fresh load. --->
						try { $('label[for="imageQualitySlider"]').closest('tr').hide(); } catch(e) {}
						try { $('#imageQualitySlider').closest('tr').hide(); } catch(e) {}
						try { $('#imageQualityPreviewButton').closest('tr').hide(); } catch(e) {}
						<cfif heroOwnerIsPost>try { reloadEnclosureThumbnailPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch(e) {}<cfelse>try { reloadPageCollectionHeroPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch(e) {}</cfif>
						try { window.galaxieRefreshHeroEditorPreview(); } catch (e) {}
						$('#gradientEditorWindow').kendoWindow('destroy');
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not save", message: response.errorMessage, icon: "k-ext-warning" }));
					}
				}
			});
	}
</script>
