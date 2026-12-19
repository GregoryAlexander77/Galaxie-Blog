<!--- Hero Cover Image editor (window id 80 - see includes/windows/adminInterface.cfm's cfcase value=80 and
includes/templates/blogJsContent.cfm's Id==80 branch). A static uploaded photo for a post whose hero is
Gradient/animation/the auto-generated fallback art (no real Image/Video/Map/Carousel enclosure) - used on cards/
listings and to drive the social-media share images (og:image/twitter:image), but never shown on the post's own
single permalink page, where the real Gradient/animation keeps rendering live regardless (see Post.cfc's own comment
on HeroCoverImageUrl). 2026-10-01.

Mirrors videoImageEditor.cfm's structure (its own small scratch TinyMCE instance whose images_upload_url has
mediaProcessType=heroCoverImage&postId=... baked in, so the upload itself - via either TinyMCE's own plain
dialog or the Uppy bridge, window 81 - is the save; no separate submit step) - but unlike that file, includes
the #imageQualitySlider Kendo Slider UI (same markup/init as enclosureImageEditor.cfm's own), since there's no
reason a Hero Cover Image upload shouldn't get the same per-upload quality control every other enclosure image
upload already has. The slider itself moved to the top of the Upload Image window, window 81 (11-05, owner). --->

<!--- A post's cover, or a Page Collection's (2026-12-09, heroOwner.cfm): the same window, upload and remove for both. --->
<cfinclude template="heroOwner.cfm">
<!--- Instantiate the Render.cfc. This will be used to build the HTML for the image if HeroCoverImageUrl is present. --->
<cfscript>
	RendererObj = createObject("component", application.rendererComponentPath);
	// The post's or the collection's row (Heroes.cfc getHeroRows: getPostByPostId, or the collection's with the same columns).
	getPost = heroRows;
	if (len(getPost[1]["HeroCoverImageUrl"])) {
		mediaUrl = getPost[1]["HeroCoverImageUrl"];
	} else {
		mediaUrl = "";
	}
	// Render the image HTML string
	mediaHtml = RendererObj.renderEnclosureImage(mediaUrl);
	// A still of the hero as the cover (2026-11-16, owner): for a scene, a moving hero, a gradient or an animation, the hero as scene
	// data, so a small live preview can show it and assets/js/galaxieHeroStill.js can make the picture from it. A scene is read as it is;
	// a gradient or an animation is turned into a one-section scene the way the post page does it (Renderer.getPostHeroSceneJson).
	coverStillJson = "";
	try {
		coverHero = application.blog.getHeroes().getAdminHero(getPost[1]);
		if (listFind("scene,movingHero", coverHero.kind) and len(coverHero.sceneAlias)) {
			coverStillJson = application.blog.getScenes().getSceneJson(coverHero.sceneAlias, false);
		} else if (listFind("gradient,animation", coverHero.kind)) {
			coverStillJson = RendererObj.getPostHeroSceneJson(getPost, 1, coverHero.kind, "held");
		}
		if (not isJSON(coverStillJson)) {
			coverStillJson = "";
		}
	} catch (any cfcatch) {
		coverStillJson = "";
	}
</cfscript>

<style>
	.mce-ico.mce-i-fa {
		display: inline-block;
		font: normal normal normal 14px/1 FontAwesome;
		font-size: inherit;
		text-rendering: auto;
		-webkit-font-smoothing: antialiased;
		-moz-osx-font-smoothing: grayscale;
	}
</style>

<script>
	function onHeroCoverImageSubmit(){
		<!--- The picture deleted from the editor removes the cover, after asking (11-05, owner: deleting it in the preview did nothing). --->
		var coverEditor = window.tinymce && tinymce.get($("#heroCoverImageWindow textarea").first().attr("id"));
		if (<cfoutput>#len(mediaUrl) ? "true" : "false"#</cfoutput> && coverEditor && !$(coverEditor.getBody()).find("img").length && !onHeroCoverImageSubmit.removing) {
			galaxieConfirm("Remove the cover?", "Cards and sharing will use the hero picture if the <cfoutput>#heroOwner.noun#</cfoutput> has one, or your theme's logo.", function () {
				onHeroCoverImageSubmit.removing = true;
				jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=removeHeroCoverImage", dataType: "json",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", <cfoutput>#heroOwnerJsArg#</cfoutput> } })
					.always(function () { onHeroCoverImageSubmit(); onHeroCoverImageSubmit.removing = false; });
			});
			return;
		}
		<!--- Refresh the media preview: the Edit Post window's, or the Page Collection window's. --->
		<cfif heroOwnerIsPost>try { reloadEnclosureThumbnailPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch (e) {}<cfelse>try { reloadPageCollectionHeroPreview(<cfoutput>#heroOwner.id#</cfoutput>); } catch (e) {}</cfif>
		<!--- And the Hero window's preview, when this was opened from it (11-04: the new cover didn't show there). --->
		if (typeof window.galaxieRefreshHeroEditorPreview === "function") { window.galaxieRefreshHeroEditorPreview(); }
		<!--- And anything else showing the cover, such as the Moving hero wizard's cover step (11-04). --->
		$(document).trigger("galaxieHeroCoverSaved");
		<!--- Use a quick set timeout in order for the data to load. --->
		setTimeout(function() {
			<!--- Close this window --->
			jQuery('#heroCoverImageWindow').kendoWindow('destroy');
		}, 500);
	}
	<!--- Remove cover (2026-11-08, owner): deleting the picture in the preview was the only way, and nobody would guess that. Asks first; on
	success, onHeroCoverImageSubmit refreshes what shows the cover and closes this window. --->
	function onHeroCoverImageRemove(){
		galaxieConfirm("Remove the cover?", "Cards and sharing will use the hero picture if the <cfoutput>#heroOwner.noun#</cfoutput> has one, or your theme's logo.", function () {
			jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=removeHeroCoverImage", dataType: "json",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", <cfoutput>#heroOwnerJsArg#</cfoutput> } })
				.done(function (response) {
					if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
					if (!(response && response.success)) {
						kendo.ui.ExtAlertDialog.show({ title: "The cover stays", message: (response && response.errorMessage) || "It could not be removed. Please try again.", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
						return;
					}
					onHeroCoverImageSubmit.removing = true;
					onHeroCoverImageSubmit();
					onHeroCoverImageSubmit.removing = false;
				})
				.fail(function (jqXHR) {
					if (jqXHR.status === 403) { createLoginWindow(); return; }
					kendo.ui.ExtAlertDialog.show({ title: "The cover stays", message: "It could not be removed. Please try again.", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
				});
		});
	}
</script>

<!--- ********************************** Hero Cover Image Editor ******************************** --->
<cfsilent>
<cfscript>
	selectorId = "heroCoverImageEditor";
	if (session.isMobile) {
		editorHeight = "325";
	} else {
		editorHeight = "650";
	}
	// This string is used by the tiny mce editor to handle image uploads
	imageHandlerUrl = application.baseUrl & "/api/Media.cfc?method=uploadImage&mediaProcessType=heroCoverImage&mediaType=image" & heroOwnerUrlArg & "&selectorId=" & selectorId & "&csrfToken=" & csrfToken;
	contentVar = mediaHtml;
	imageMediaIdField = "imageMediaId";
	imageClass = "entryImage";
	// Edit picture pops up over the picture when it is clicked (11-05, owner: no ribbon button; the hint below says so).
	toolbarString = "undo redo | image";
	// No TinyMCE picture tools here (11-05, owner): rotating the preview uploaded a picture of it as the hero, and it took the
	// moving hero off the post. The previews here aren't the real files (a scene's still, a cover drawn as a background), so the tools
	// are off, and Edit picture on the ribbon opens the real picture in the Upload Image window's editor instead.
	pluginList = "'advlist autolink lists hr link image charmap print preview anchor', 'searchreplace visualblocks code codesample fullscreen', 'insertdatetime media table paste wordcount iconfonts textpattern toc emoticons nonbreaking'";
	includeEditPicture = true;
	editPictureTarget = "cover";
	includeGallery = false;
</cfscript>
</cfsilent>
<!--- Include the tinymce js template --->
<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">

<form id="heroCoverImageForm" action="#" method="post" data-role="validator">
<!--- Pass the csrfToken --->
<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
<table align="center" class="k-content tableBorder" width="100%" cellpadding="2" cellspacing="0" border="0">
  <cfsilent>
		<!---The first content class in the table should be empty. --->
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
  </cfsilent>
  <tr height="2px">
	  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
  </tr>
  <!-- Description -->
  <tr valign="middle">
	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 12px;">
		<!--- The rules as they are since the hero pipeline (11-06, owner; Hero.cfc). --->
		<span>The picture for this post's cards and for sharing on Facebook, X, Pinterest and Google. It never shows on the post's own page.</span>
		<ul style="margin: 6px 0 0 18px; padding: 0;">
			<li>A gradient, animation, moving hero or scene: the cover is the picture on cards and when shared.</li>
			<li>A video, map or carousel: cards show the video, map or carousel itself, and the cover is the picture when shared.</li>
			<li>A picture: the hero picture is used everywhere, so the cover isn't needed.</li>
		</ul>
		<div class="k-form-hint">Click the picture to crop, rotate or flip it.</div>
	</td>
  </tr>
  <!--- A still of the hero (2026-11-16, owner): a button under the text, no preview, between dividers. --->
  <cfif len(coverStillJson)>
  <cfsilent>
  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
  </cfsilent>
  <tr height="2px">
	  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
  </tr>
  <tr valign="middle">
	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 10px 12px;">
		<div>
			<button id="hcStillButton" class="k-button normalFontWeight" type="button" title="Make the cover from a frame of the hero"><i class="fontAwesomeIcon fas fa-camera-retro" style="margin-right: 6px;"></i>Use a still of the hero</button>
			<span class="k-form-hint" id="hcStillStatus" style="margin-left: 8px;"></span>
		</div>
		<!--- A progress bar while the still is made (2026-12-19, owner): a plain bar in the theme's highlight color, as in Import (Kendo's
		progress bar isn't in the libraries the admin loads). --->
		<div id="hcStillProgress" style="display: none; margin-top: 8px; width: 95%; max-width: 420px; height: 14px; border: 1px solid rgba(128,128,128,.5); border-radius: 7px; overflow: hidden;" role="progressbar" aria-label="Making the picture" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div id="hcStillProgressBar" class="k-state-selected" style="width: 0; height: 100%; transition: width .25s ease-out;"></div></div>
		<!--- The hero's words on the still (2026-11-18, owner): off by default, since Facebook, X and the cards show the title too. --->
		<div style="margin-top: 8px;">
			<input class="k-checkbox" type="checkbox" id="hcStillWords"><label class="k-checkbox-label" for="hcStillWords">Put the hero's words on the picture</label>
		</div>
		<div class="k-form-hint" id="hcStillHint">Makes the cover from the hero and shows it below. Facebook, X and the post cards show the title next to the cover, so leave the words off unless you want them twice. On phones, where the post shows this picture instead of its animation, a picture with words shows them instead of the hero text.</div>
	</td>
  </tr>
  </cfif>
  <cfsilent>
  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
  </cfsilent>
  <tr height="2px">
	  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
  </tr>
  <!-- Form content -->
  <tr valign="middle" height="30px">
	<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">Cover Image</td>
	<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
		<!--- TinyMce container --->
		<div style="position: relative;">
			<textarea id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>"></textarea>
		</div>
	</td>
  </tr>
  <cfsilent>
  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
  </cfsilent>
  <tr height="2px">
	  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
  </tr>
  <!-- Form content -->
  <tr valign="middle" height="30px">
	<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">&nbsp;</td>
	<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
		<button id="heroCoverImageSubmit" name="heroCoverImageSubmit" class="k-button k-primary" type="button" style="box-sizing: border-box; width: 165px; max-width: 100%; margin: 0 6px 6px 0;" onClick="onHeroCoverImageSubmit();">Submit</button>
		<cfif len(mediaUrl)><button id="heroCoverImageRemove" name="heroCoverImageRemove" class="k-button normalFontWeight" type="button" style="box-sizing: border-box; min-width: 165px; white-space: nowrap; margin: 0 6px 6px 0;" onClick="onHeroCoverImageRemove();"><i class="fontAwesomeIcon fas fa-trash-can" style="margin-right: 6px;"></i>Remove cover</button></cfif>
	</td>
  </tr>
</table>
</form>

<cfif len(coverStillJson)>
<script src="<cfoutput>#application.baseUrl#/assets/js/galaxieHeroStill.js?v=#dateTimeFormat(getFileInfo(expandPath(application.baseUrl & '/assets/js/galaxieHeroStill.js')).lastModified, 'yyyymmddHHnnss')#</cfoutput>"></script>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var POST_ID = <cfoutput>#heroOwner.id#</cfoutput>;
	<!--- Whose cover (2026-12-09): postId=... or pageCollectionId=... for the upload and the preview. --->
	var OWNER_ARG = "<cfoutput>#heroOwner.idName#=#heroOwner.id#</cfoutput>";
	var OWNER_TYPE = "<cfoutput>#heroOwnerIsPost ? '' : heroOwner.type#</cfoutput>";
	var POST_TITLE = "<cfoutput>#encodeForJavaScript(getPost[1]["Title"] ?: "")#</cfoutput>";
	var HERO_KINDS = { layeredHero: 1, photoHero: 1, vantaHero: 1, gradientHero: 1, videoHero: 1 };
	var scene = <cfoutput>#replace(replace(coverStillJson, "</", "<\/", "all"), "<!--", "<\!--", "all")#</cfoutput>;
	var hero = scene && scene.sections && scene.sections[0] && HERO_KINDS[scene.sections[0].kind] ? scene.sections[0] : null;
	var LIVE = hero && (hero.kind === "vantaHero" || hero.kind === "videoHero");
	function withBase(v) { return String(v || "").split("{baseUrl}").join(BASE); }
	if (!hero) { $("#hcStillButton").prop("disabled", true); $("#hcStillHint").text("This hero can't be made into a still. Upload a picture instead."); return; }
	if (LIVE) { $("#hcStillHint").text("Makes the cover from the hero a few seconds into its motion and shows it below. Press it again for a different moment. Facebook, X and the post cards show the title next to the cover, so leave the words off unless you want them twice. On phones, where the post shows this picture instead of its animation, a picture with words shows them instead of the hero text."); }

	<!--- An animation or a video has to play to be copied: it plays out of sight, in the Scene editor's preview page, sized like a
	wide screen, and the still is taken once it has been moving for a moment. Pictures and colors need none of this. --->
	function liveFrame() {
		return new Promise(function (resolve, reject) {
			var frame = $('<iframe title="" aria-hidden="true" tabindex="-1"></iframe>')
				.css({ position: "absolute", left: "-10000px", top: "0", width: "1280px", height: "720px", border: "0" })
				.attr("src", BASE + "/admin/scenePreview.cfm").appendTo("body");
			var tries = 0;
			frame.on("load", function () {
				var w = this.contentWindow;
				try { w.document.documentElement.style.overflow = "hidden"; } catch (e) {}
				w.postMessage({ type: "galaxieScenePreview", json: JSON.stringify($.extend({}, scene, { sections: [hero] })), fontCss: "" }, window.location.origin);
				var timer = setInterval(function () {
					tries++;
					var doc = w.document, playing = false;
					$(doc).find("*").each(function () { if (this._vanta && this._vanta.renderer) { playing = true; return false; } });
					if (!playing) { $(doc).find("video").each(function () { if (this.readyState >= 2) { playing = true; return false; } }); }
					if (playing) { clearInterval(timer); setTimeout(function () { resolve(frame); }, 1500); }
					else if (tries > 40) { clearInterval(timer); frame.remove(); reject(new Error("The hero didn't start playing.")); }
				}, 250);
			});
		});
	}

	<!--- The progress bar (2026-12-19): each step has its share of the bar. A step that can't say how far along it is (the hero
	starting to play, the picture being drawn) creeps toward the end of its share; the upload moves with the bytes sent. --->
	var progress = (function () {
		var at = 0, timer = null;
		function show(pct) {
			at = Math.max(at, Math.min(100, pct));
			$("#hcStillProgressBar").css("width", at + "%");
			$("#hcStillProgress").attr("aria-valuenow", Math.round(at));
		}
		function stop() { if (timer) { clearInterval(timer); timer = null; } }
		return {
			start: function () { stop(); at = 0; $("#hcStillProgressBar").css("width", 0); $("#hcStillProgress").show(); show(3); },
			step: function (from, to) {
				stop(); show(from);
				timer = setInterval(function () { show(at + (to - at) * 0.06); }, 200);
			},
			to: function (pct) { stop(); show(pct); },
			done: function () { stop(); show(100); setTimeout(function () { $("#hcStillProgress").hide(); }, 700); },
			fail: function () { stop(); $("#hcStillProgress").hide(); }
		};
	})();

	$("#hcStillButton").on("click", function () {
		var button = $(this).prop("disabled", true);
		var frame = null;
		$("#hcStillStatus").text(LIVE ? "Starting the hero..." : "Making the picture...");
		progress.start();
		if (LIVE) { progress.step(3, 45); }
		(LIVE ? liveFrame() : Promise.resolve(null)).then(function (f) {
			frame = f;
			$("#hcStillStatus").text("Making the picture...");
			progress.step(LIVE ? 45 : 5, 60);
			return galaxieHeroStill.make(hero, { resolve: withBase, frame: f ? f[0] : null, words: $("#hcStillWords").is(":checked"), title: POST_TITLE });
		}).then(function (blob) {
			if (frame) { frame.remove(); frame = null; }
			$("#hcStillStatus").text("Saving the cover...");
			progress.to(60);
			return galaxieHeroStill.saveAsCover({ base: BASE, csrf: CSRF, postId: POST_ID, ownerArg: OWNER_ARG, blob: blob, name: scene.name || "hero", onProgress: function (share) { progress.to(60 + share * 30); } });
		}).then(function () {
			progress.step(90, 99);
			return jQuery.getJSON(BASE + "/admin/loadPreview.cfm", { previewId: 4, optArgs: POST_ID, entityType: OWNER_TYPE });
		}).then(function (r) {
			progress.done();
			<!--- The new cover in the picture box, so it can be seen (and cropped) before Submit closes the window. --->
			var url = (r && r.coverUrl) || "";
			var editor = window.tinymce && tinymce.get($("#heroCoverImageWindow textarea").first().attr("id"));
			if (url && editor) { editor.setContent('<img src="' + $("<div/>").text(url).html() + '?v=' + Date.now() + '" class="entryImage" alt="">'); }
			$("#hcStillStatus").text("Cover saved. Press Submit when you're done.");
			try { if (OWNER_TYPE) { reloadPageCollectionHeroPreview(POST_ID); } else { reloadEnclosureThumbnailPreview(POST_ID); } } catch (e) {}
			if (typeof window.galaxieRefreshHeroEditorPreview === "function") { window.galaxieRefreshHeroEditorPreview(); }
			$(document).trigger("galaxieHeroCoverSaved");
			button.prop("disabled", false);
		}, function (err) {
			if (frame) { frame.remove(); }
			progress.fail();
			button.prop("disabled", false);
			if (err && err.status === 403) { createLoginWindow(); return; }
			$("#hcStillStatus").text("");
			kendo.ui.ExtAlertDialog.show({ title: "The still wasn't made", message: $("<div/>").text((err && err.message && !err.status ? err.message : "The picture could not be saved as the cover.") + " You can upload a picture instead.").html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
		});
	});
})();
</script>
</cfif>
