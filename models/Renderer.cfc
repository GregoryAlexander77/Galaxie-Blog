// 2026-11-21: converted from tags to script (no change in what it does).
component displayname="Renderer" hint="Functions to render client side code." name="Renderer" {
	
	// Instantiate the StringUtils cfc. We are going to remove the post data using the removeTag and getTextFromBody methods. This may fail when initally installing the blog with Lucee
	try {
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
	} catch (any cfcatch) {}

	// Instantiate Image.cfc - used by getHeroFallbackHtml() for generateHeroArt(). Same guarded pattern as StringUtilsObj above, for the same install-time reason.
	try {
		ImageObj = createObject("component", application.imageComponentPath);
	} catch (any cfcatch) {}
		
	// //************************************************************************************************
		// Helper functions
	// //**************************************************************************************************
		
	public string function getIframeDimensions(
		boolean renderThumbnail="false",
		boolean renderMediumCard="false"
	) output="false" hint="Determines the size of the iframe when rendering maps and carousels" {
			
		/*To get the dimensions, use something like this:
		&lt;cfset iframeDimensions = this.getIframeDimensions(true,true)>
		&lt;cfset height = getIframeDimensions.height>
		*/
	
		// Set the default iframe dimensions
		if (arguments.renderThumbnail) {
			if (arguments.renderMediumCard) {
				width = "615";
				height = "380"; // Corresponds to the k-card-media css declaration
			} else {
				width = "235";
				height = "130";
			}
		} else {
			width = "750";
			height = "432";
		}
				
		dimensions = {width=width,height=height};
			
		return dimensions;
			
	}
		
	// //************************************************************************************************
		// Composite post injection functions
	// //**************************************************************************************************

	public string function getTextShadowCss(
		required string kind,
		string colour=""
	) output="false" hint="The CSS text-shadow for a shadow setting (5.0): soft, strong or glow in a color (##rrggbb; black when empty), 'none', or an empty string when no shadow is set (the caller keeps its own default). The same shadows as the scene engine (galaxieScene.js SHADOWS)." {
		var hex = reFind("^##[0-9A-Fa-f]{6}$", trim(arguments.colour)) ? mid(trim(arguments.colour), 2, 6) : "000000";
		var rgb = inputBaseN(left(hex, 2), 16) & "," & inputBaseN(mid(hex, 3, 2), 16) & "," & inputBaseN(right(hex, 2), 16);
		switch (arguments.kind) {
			case "none": return "none";
			case "soft": return "0 2px 6px rgba(" & rgb & ",0.65)";
			case "strong": return "0 3px 12px rgba(" & rgb & ",0.85), 0 0 2px rgba(" & rgb & ",0.9)";
			case "glow": return "0 0 10px rgba(" & rgb & ",0.9), 0 0 26px rgba(" & rgb & ",0.7)";
		}
		return "";
	}

	public string function getGlowCss(
		required string colour,
		string opacity="",
		string softness=""
	) output="false" hint="The CSS text-shadow for a glow (5.0): a halo in a color (##rrggbb), at an opacity (10-100 percent, 80 when empty) that spreads as far as its softness (4-60 px, 24 when empty). Empty when there is no color. galaxieScene.js and the Hero text window's preview draw the same glow." {
		var hex = "";
		var rgb = "";
		var alpha = (val(arguments.opacity) ? min(max(val(arguments.opacity), 10), 100) : 80) / 100;
		var spread = val(arguments.softness) ? min(max(val(arguments.softness), 4), 60) : 24;
		if (not reFind("^##[0-9A-Fa-f]{6}$", trim(arguments.colour))) {
			return "";
		}
		hex = mid(trim(arguments.colour), 2, 6);
		rgb = inputBaseN(left(hex, 2), 16) & "," & inputBaseN(mid(hex, 3, 2), 16) & "," & inputBaseN(right(hex, 2), 16);
		// A tight bright core and a wider, fainter halo.
		return "0 0 " & max(2, round(spread / 2.5)) & "px rgba(" & rgb & "," & alpha & "), 0 0 " & spread & "px rgba(" & rgb & "," & round(alpha * 70) / 100 & ")";
	}

	public string function getHeroTextHtml(
		required string text,
		string subText="",
		string color="",
		string font="",
		string size="",
		string sizePhone="",
		string shadow="",
		string shadowColor="",
		string glowColor="" hint="Empty for no glow.",
		string glowOpacity="",
		string glowSoftness="",
		boolean positioned="false"
	) output="false" hint="The text over a post's image, gradient or animated hero (5.0, from the Hero text window): the heading and a second line in its color and font, the heading's size with a smaller one for phones, and a shadow or glow. Empty when there is no text. Positioned puts it in the middle of a relative box (images and animations); otherwise it sits in the gradient's own centred box. With no new settings it looks the same as before 5.0: bold, 16px unless sized, white, no shadow." {
		var headingSize = val(arguments.size) ? val(arguments.size) : 16;
		// Phones: the size set for them, or the heading scaled down (never below 16px, nor above the heading).
		var phoneSize = val(arguments.sizePhone) ? val(arguments.sizePhone) : min(headingSize, max(16, round(headingSize * 0.7)));
		var shadowCss = getTextShadowCss(arguments.shadow, arguments.shadowColor);
		var glowCss = getGlowCss(arguments.glowColor, arguments.glowOpacity, arguments.glowSoftness);
		var style = "";
		var html = "";
		if (not len(trim(arguments.text)) and not len(trim(arguments.subText))) {
			return "";
		}
		// The shadow and the glow together, when both are set.
		if (len(glowCss)) {
			shadowCss = (len(shadowCss) and shadowCss neq "none" ? shadowCss & ", " : "") & glowCss;
		}
		// The font name goes in single quotes: the style attribute itself is double-quoted (see renderHeroGradientHtml).
		style = "--gh-size:" & headingSize & "px;--gh-size-phone:" & phoneSize & "px;color:" & (reFind("^##[0-9A-Fa-f]{3,8}$", arguments.color) ? arguments.color : "##ffffff")
			& ";font-weight:bold;text-align:center;line-height:1.15;" & (len(arguments.font) ? "font-family:'" & replace(replace(arguments.font, "'", "", "all"), '"', '', 'all') & "';" : "")
			& (len(shadowCss) ? "text-shadow:" & shadowCss & ";" : "");
		if (arguments.positioned) {
			style = "position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);z-index:1;width:90%;" & style;
		}
		html = getOverlayFontFaceStyle(arguments.font)
			& '<style>.galaxieHeroText{font-size:var(--gh-size)}@media (max-width:600px){.galaxieHeroText{font-size:var(--gh-size-phone)}}.galaxieHeroSub{display:block;font-size:.5em;font-weight:normal;margin-top:.4em}</style>'
			& '<span class="galaxieHeroText" style="' & style & '">' & encodeForHtml(arguments.text)
			& (len(trim(arguments.subText)) ? '<span class="galaxieHeroSub">' & encodeForHtml(arguments.subText) & '</span>' : '') & '</span>';
		return html;
	}

	public string function renderScene(
		required string sceneName,
		string postId="0"
	) output="false" hint="A Galaxie 5 scene (assets/js/galaxieScene.js) as HTML: an empty container plus the script that builds it. The scene comes from the Scene tables (Scenes.cfc, phase 3), or else from includes/postContent/scenes/{name}.json. Returns an empty string when the name is not a plain name or the file is missing or not valid JSON, so a bad directive never breaks a post." {
		var name = trim(arguments.sceneName);
		var filePath = "";
		var sceneJson = "";
		var fontCss = "";
		var hostStyle = "";
		var parsed = "";
		var html = "";
		var containerId = "galaxieScene" & reReplace(arguments.postId, "[^0-9]", "", "all");
		// Only a plain name, and only files in the scenes folder: the directive can never read anything else.
		if (not reFind("^[A-Za-z0-9_-]{1,80}$", name)) {
			return "";
		}
		/* The database first; a scene that is only a file (a ready-made scene not imported yet) still works. If the tables
		can't be read, the file is used, so a database problem never takes the hero away. */
		try {
			sceneJson = application.blog.getScenes().getSceneJson(name);
		} catch (any cfcatch) { sceneJson = ""; }
		/* An inactive scene shows nothing (2026-10-19, hardening) - not the ready-made file of the same name, which it may have
		been made from. */
		if (not len(sceneJson) and application.blog.getScenes().aliasExists(name)) {
			return "";
		}
		if (not len(sceneJson)) {
			filePath = expandPath(application.baseUrl & "/includes/postContent/scenes/" & name & ".json");
			if (not fileExists(filePath)) {
				return "";
			}
			sceneJson = fileRead(filePath, "utf-8");
		}
		return renderSceneJson(sceneJson, arguments.postId);
	}

	public string function renderSceneJson(
		required string json hint="The scene data.",
		string postId="0"
	) output="false" hint="A scene from its data (a JSON string) as HTML: an empty container plus the script that builds it. Used by renderScene (a named scene) and by post heroes drawn in a scene style (getPostHeroSceneJson). Returns an empty string when the data is not valid JSON." {
		var sceneJson = arguments.json;
		var fontCss = "";
		var hostStyle = "";
		var parsed = "";
		var html = "";
		var containerId = "galaxieScene" & reReplace(arguments.postId, "[^0-9]", "", "all");
		// {baseUrl} stands for the blog's base URL, so a scene works in a /blog folder or in the root.
		sceneJson = replace(sceneJson, "{baseUrl}", application.baseUrl, "all");
		/* Must be valid JSON. It is written out as it is (serializeJSON would upper-case the keys on Adobe ColdFusion), with
		"</" escaped so nothing in it can end the script tag. */
		if (not isJSON(sceneJson)) {
			return "";
		}
		/* The scene's space is reserved before the script builds it (2026-10-19, hardening): an empty container that grows to a
		few thousand pixels pushed the post's text down as it loaded (Lighthouse layout shift 0.53). A hero takes a full screen,
		anything else half a screen, in the scene's page color, so there is no flash or jump. */
		parsed = deserializeJSON(sceneJson);
		if (isStruct(parsed) and isArray(parsed.sections ?: "") and arrayLen(parsed.sections) and isStruct(parsed.sections[1])) {
			hostStyle = "min-height:" & (listFindNoCase("layeredHero,photoHero,vantaHero,gradientHero,videoHero,slideshow", parsed.sections[1].kind ?: "") ? "100vh" : "50vh") & ";";
			// A hero with a height of its own (the Tall band post hero style, 75vh).
			if (reFind("^[0-9]{1,3}vh$", parsed.sections[1].height ?: "")) {
				hostStyle = "min-height:" & parsed.sections[1].height & ";";
			}
		}
		if (isStruct(parsed) and reFind("^##[0-9A-Fa-f]{3,8}$", parsed.pageColour ?: "")) {
			hostStyle = hostStyle & "background-color:" & parsed.pageColour & ";";
		}
		// Nothing in the scene can end the script ("</") or start an HTML comment inside it ("<!--").
		sceneJson = replace(replace(sceneJson, "</", "<\/", "all"), "<!--", "<\!--", "all");
		// The blog fonts the scene's headings and text use.
		try {
			fontCss = application.blog.getScenes().getFontFaceCss(sceneJson);
		} catch (any cfcatch) { fontCss = ""; }
		// The fonts of the scene's own theme (2026-10-21, owner), on this scene only.
		try {
			local.sceneThemeFonts = application.blog.getScenes().getFontThemeStyle(sceneJson, "##" & containerId);
		} catch (any cfcatch) { local.sceneThemeFonts = ""; }
		savecontent variable="html" {
			if (len(fontCss)) {
				writeOutput('<style>' & fontCss & '</style>');
			}
			writeOutput(local.sceneThemeFonts & application.blog.getScenes().getEngineConfigScript() & '<div class="galaxieSceneHost" id="' & containerId & '"');
			if (len(hostStyle)) {
				writeOutput(' style="' & hostStyle & '"');
			}
			writeOutput('></div>
<script>
(function () {
	var data = ' & sceneJson & ';
	data.settings = data.settings || {};
	data.settings.baseUrl = data.settings.baseUrl || "' & application.baseUrl & '";
	');
			/* Full width (2026-10-19, owner): the scene reaches the edges of the blog's content area (##blogContent, which hides
	anything wider), past the post's own padding - edge to edge on a phone, and up to the sidebar on a desktop theme that has one.
	In a post on a desktop it stays inside the post's box instead (2026-10-22, owner). */
			writeOutput('
	var host = document.getElementById("' & containerId & '");
	function fit() {
		var area = host.closest("##blogContent") || document.body;
		host.style.width = ""; host.style.marginLeft = "";
		');
			/* In a post (2026-10-22, owner): inside the post's own box, lined up with its title - on a phone too (2026-10-31, owner:
		edge to edge ran over the post's border, the orange one of a promoted post). */
			writeOutput('
		if (host.closest(".blogPost")) { return; }
		var a = area.getBoundingClientRect(), border = parseFloat(getComputedStyle(area).borderLeftWidth) || 0;
		host.style.width = area.clientWidth + "px";
		host.style.marginLeft = (a.left + border - host.getBoundingClientRect().left) + "px";
	}
	fit();
	');
			// Measured again whenever the content area changes size: the theme's styles settling, a window resize, a phone turning.
			writeOutput('
	var resizeTimer, lastWidth = 0;
	function refit() {
		clearTimeout(resizeTimer);
		resizeTimer = setTimeout(function () {
			var area = host.closest("##blogContent") || document.body;
			if (area.clientWidth === lastWidth) { return; }
			lastWidth = area.clientWidth;
			fit();
			if (window.ScrollTrigger) { window.ScrollTrigger.refresh(); }
		}, 100);
	}
	if (window.ResizeObserver) { new ResizeObserver(refit).observe(host.closest("##blogContent") || document.body); }
	window.addEventListener("resize", refit);
	window.addEventListener("load", refit);
	');
			// pageColour "auto" (post heroes, 2026-10-19): the color behind the post, so the hero fades into the theme's own page.
			writeOutput('
	function pageColourOf(node) {
		for (var n = node.parentElement; n; n = n.parentElement) {
			var m = /rgba?\(([0-9]+),\s*([0-9]+),\s*([0-9]+)(?:,\s*([0-9.]+))?\)/.exec(getComputedStyle(n).backgroundColor);
			if (m && (m[4] === undefined || +m[4] > 0.5)) {
				return "##" + [m[1], m[2], m[3]].map(function (x) { return ("0" + (+x).toString(16)).slice(-2); }).join("");
			}
		}
		return "##ffffff";
	}
	function go() { if (data.pageColour === "auto") { data.pageColour = pageColourOf(host); } GalaxieScene.ready(function () { GalaxieScene.build(host, data); }, data); }
	if (window.GalaxieScene) { go(); return; }
	var s = document.createElement("script");
	s.src = "' & application.blog.getScenes().getEngineUrl() & '";
	s.onload = go;
	document.head.appendChild(s);
})();
</script>');
		}
		return html;
	}

	public string function getPostHeroStyle(
		string postHeroStyle="" hint="The post's own HeroStyle; empty for the blog's."
	) output="false" hint="How a post's image, gradient or animated hero is shown on its own page (5.0): the post's own choice (Hero text window), or else the blog's (Blog Options, Post Hero Style). classic (inside the post, as in 4.8), held (full screen, held while the text rises and fades), band (a tall band, three quarters of the screen, that scrolls away), magazine (full screen, a large heading low on the left) or parallax (a tall band whose picture moves slower than the page, 2026-11-04). An older 'scene' setting means held." {
		var heroStyle = lCase(trim(arguments.postHeroStyle));
		if (not listFind("classic,held,band,magazine,parallax", heroStyle)) {
			heroStyle = lCase(trim(application.BlogOptionDbObj.getPostHeroStyle() ?: ""));
			// Site Wizard's preview (2026-10-20): a signed-in owner's ?previewHeroStyle= shows the blog's style before it is saved.
			if (isDefined("url.previewHeroStyle") and isSimpleValue(url.previewHeroStyle) and listFind("classic,held,band,magazine,parallax", url.previewHeroStyle) and application.Udf.isLoggedIn()) {
				heroStyle = url.previewHeroStyle;
			}
		}
		if (heroStyle eq "scene") { heroStyle = "held"; }
		return listFind("held,band,magazine,parallax", heroStyle) ? heroStyle : "classic";
	}

	public string function getPostHeroSceneJson(
		required any getPost,
		required numeric currentRow,
		required string heroKind hint="image, gradient or animation",
		required string heroStyle hint="held, band or magazine"
	) output="false" hint="A post's image, gradient or animated hero as scene data (a JSON string) for the scene engine, in one of the scene styles (held, band or magazine - see getPostHeroStyle), with the hero text from the Hero text window. Written as text so the keys keep their case on Adobe ColdFusion. The hero fades into the color behind the post (pageColour auto)." {
		var row = arguments.getPost[arguments.currentRow];
		var parts = [];
		var size = val(row["HeroOverlayFontSize"] ?: "");
		var phone = val(row["HeroOverlayFontSizePhone"] ?: "");
		var scale = arguments.heroStyle eq "magazine" ? 1.6 : 1.4;
		var font = "";
		var options = trim(row["HeroAnimationOptions"] ?: "");
		var glowOpacity = 0;
		if (arguments.heroKind eq "image") {
			arrayAppend(parts, '"kind":"photoHero","image":' & jsonText(row["MediaUrl"] ?: "") & ',"zoom":1.12');
		} else if (arguments.heroKind eq "gradient") {
			arrayAppend(parts, '"kind":"gradientHero","gradient":' & jsonText(getGradientCss(row["HeroGradient"] ?: "")));
			/* Its motion (11-06, owner: a moving gradient stood still in a scene style). galaxieScene.js puts the gradient on a moving
			layer; the CSS comes with the scene (renderEnclosure below). */
			var gradientMotion = getGradientMotion(row["HeroGradient"] ?: "");
			if (len(gradientMotion.motion)) {
				arrayAppend(parts, '"motion":' & jsonText(gradientMotion.motion) & (len(gradientMotion.speed) ? ',"motionSpeed":' & jsonText(gradientMotion.speed) : ''));
			}
		} else {
			arrayAppend(parts, '"kind":"vantaHero","effect":' & jsonText(row["HeroAnimationEffect"] ?: "WAVES")
				& (len(options) and left(options, 1) eq "{" and isJSON(options) ? ',"options":' & options : ''));
		}
		// The hero text. The heading is a second-level heading: the post's title is the page's main one.
		arrayAppend(parts, '"headingTag":"h2"');
		// How the heading moves (5.03, 11-06, owner; Hero style window): as the Moving hero wizard stores it (Scenes.cfc).
		var textMotion = row["HeroTextMotion"] ?: "";
		if (listFind("slideIn,slideInStay,slideInOut,still", textMotion)) {
			arrayAppend(parts, '"textMotion":"' & textMotion & '"');
		} else if (listFind("words,letters", textMotion)) {
			arrayAppend(parts, '"headingEffect":"' & textMotion & '"');
		}
		if (len(row["HeroOverlayText"] ?: "")) { arrayAppend(parts, '"heading":' & jsonText(row["HeroOverlayText"])); }
		if (len(row["HeroOverlaySubText"] ?: "")) { arrayAppend(parts, '"html":' & jsonText("<p>" & encodeForHtml(row["HeroOverlaySubText"]) & "</p>")); }
		if (reFind("^##[0-9A-Fa-f]{3,8}$", row["HeroOverlayTextColor"] ?: "")) { arrayAppend(parts, '"textColour":' & jsonText(row["HeroOverlayTextColor"])); }
		if (len(row["HeroOverlayFont"] ?: "")) {
			// "Name", sans-serif - the form getFontFaceCss looks for, so the font's file is loaded with the scene.
			font = '"' & replace(replace(row["HeroOverlayFont"], '"', '', 'all'), "\", "", "all") & '", sans-serif';
			arrayAppend(parts, '"headingFont":' & jsonText(font) & ',"textFont":' & jsonText(font));
		}
		/* Sizes: the Hero text window's sizes are for the classic hero, so a full-screen hero's heading is larger. Phones get the
		phone size as it is, or the heading scaled down as on the classic hero. The second line is half the heading. */
		if (size) {
			phone = phone ? phone : min(size, max(16, round(size * 0.7)));
			arrayAppend(parts, '"headingSize":"' & round(size * scale) & 'px","headingSizePhone":"' & phone & 'px","textSize":"' & round(size * scale / 2) & 'px","textSizePhone":"' & max(14, round(phone / 2)) & 'px"');
		} else if (phone) {
			arrayAppend(parts, '"headingSizePhone":"' & phone & 'px"');
		}
		if (listFind("none,soft,strong,glow", row["HeroOverlayShadow"] ?: "")) { arrayAppend(parts, '"shadow":"' & row["HeroOverlayShadow"] & '"'); }
		if (reFind("^##[0-9A-Fa-f]{6}$", row["HeroOverlayShadowColor"] ?: "")) { arrayAppend(parts, '"shadowColour":"' & row["HeroOverlayShadowColor"] & '"'); }
		if (reFind("^##[0-9A-Fa-f]{6}$", row["HeroOverlayGlowColor"] ?: "")) {
			glowOpacity = val(row["HeroOverlayGlowOpacity"] ?: "") ? min(max(val(row["HeroOverlayGlowOpacity"]), 10), 100) : 80;
			arrayAppend(parts, '"glow":{"colour":"' & row["HeroOverlayGlowColor"] & '","opacity":' & glowOpacity / 100
				& ',"softness":' & (val(row["HeroOverlayGlowSoftness"] ?: "") ? min(max(val(row["HeroOverlayGlowSoftness"]), 4), 60) : 24) & '}');
		}
		// The style.
		switch (arguments.heroStyle) {
			case "band": arrayAppend(parts, '"align":"center","height":"75vh","pin":false'); break;
			case "magazine": arrayAppend(parts, '"textPosition":"bottom","pinLength":"130%"'); break;
			/* Parallax (2026-11-04, owner's pick B): a tall band whose picture moves at half the page's speed while it scrolls away.
			Not an animation (the birds, waves...): it moves on its own already, so it scrolls away as a tall band does. */
			case "parallax": arrayAppend(parts, '"align":"center","height":"75vh","pin":false,"drift":' & (arguments.heroKind eq "animation" ? '0' : '0.5')); break;
			default: arrayAppend(parts, '"align":"center","pinLength":"160%"');
		}
		return '{"pageColour":"auto","settings":{"fadeHeight":"30vh"},"sections":[{' & arrayToList(parts, ",") & '}]}';
	}

	private string function jsonText(
		required string value
	) output="false" hint="A string as a JSON string, quotes and all." {
		return '"' & replace(replace(replace(replace(replace(replace(arguments.value, "\", "\\", "all"), '"', '\"', "all"), chr(13), "\r", "all"), chr(10), "\n", "all"), chr(9), "\t", "all"), "/", "\/", "all") & '"';
	}

	public string function renderPost(
		string kendoTheme="",
		any getPost="",
		string currentRow="1" hint="If there is more than one row, we may be in blog mode (or category, tag, etc), if there is only one post, we are most likely reading a single post.",
		boolean isSinglePostPage="false" hint="Pass getPageMode() eq 'post' from the caller (blogContentHtml.cfm) - true only for a post's own permalink/page view. Threaded through to renderEnclosure() to gate the live hero animation per-post override to that context alone."
	) output="false" hint="Renders html for a post. This will also render the directives from the post header, the enclosure images and media, and the post." {

		// Extract the needed data from the query. These variables are from the post header and not the actual post body
		postHeader = getPost[currentRow]["PostHeader"];
		css = getPost[currentRow]["CSS"];
		javaScript = getPost[currentRow]["JavaScript"];
		body = getPost[currentRow]["Body"];
			
		/* Notes: 
			ColdFish (a CF code syntax library) is no longer included. We are using PrismJs instead
			The more functionality is in the blogContentHtml.cfm template. The MoreBody is now stored in the database making it easier to identify the more blocks.
		*/
			
		// Inspect the post header for reserved xmlKeywords. Here we are looking for cfincludes and video directives.
		if (len(postHeader)) {
			
			// Set vars
			scriptDirective=false;
			videoDirective=false;
			
			// First things first... I need to allow users to include script tags in the blog entry. My current provider, Hostek, has 'enable global script protection' turned on creating an invalidTag response when submitting code that includes scripts. The following code injects the script tags if the user manually entered in the folllowing tag: <attachScript> </attachScript>. You can also use <attachScript type="deferjs"> to defer the script.
			// Sanitize the 'attach' strings.
			postHeader = StringUtilsObj.sanitizeStrForDb(postHeader);
			// Determine if there are scripts to render
			if (findNoCase("<script",postHeader) and findNoCase("</script>",postHeader)) {
				scriptDirective = true;
			}	

			// Now inspect they xml keywords for directives.
			xmlKeywords = application.blog.posts.inspectPostContentForXmlKeywords(postHeader);
			// &lt;cfoutput>xmlKeywords: #xmlKeywords#&lt;/cfoutput>
				
			// Cfinclude. This takes precedent above the enclosure and post. If an include was made, no other post content will be displayed
			if (findNoCase("cfincludeTemplate", xmlKeywords) gt 0) {
				// Inject the include. Note: there is no enclosure or body here.
				cfincludePath = application.blog.posts.getXmlKeywordValue(postHeader, 'cfincludeTemplate');
				post = injectCfinclude(cfincludePath);

			/* A Galaxie 5 scene (2026-10-19): the scene is the post's hero, the post's own text follows. Only on the post's own
			page - a listing shows the post's normal picture, so a listing can never mix GSAP 3 with the 2019 templates' TweenMax 2. */
			} else if (findNoCase("galaxieScene", xmlKeywords) gt 0 and arguments.isSinglePostPage) {
				post = renderScene(application.blog.posts.getXmlKeywordValue(postHeader, 'galaxieScene'), getPost[currentRow]["PostId"])
					& renderCssAndScript(css, javaScript) & renderBody(body);

			} else { // &lt;cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>
				
				/* Handle video directives. */				
				// Determine if there are video related directives
				if (findNoCase("youTubeUrl", xmlKeywords) gt 0) { 
					youTubeUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'youTubeUrl');
					videoDirective = true;
				}
				if (findNoCase("vimeoVideoId", xmlKeywords) gt 0) { 
					vimeoVideoId = application.blog.posts.getXmlKeywordValue(postHeader, 'vimeoVideoId');
					videoDirective = true;
				}
				if (findNoCase("videoType", xmlKeywords) gt 0) { 
					videoType = application.blog.posts.getXmlKeywordValue(postHeader, 'videoType');
					videoDirective = true;
				}
				if (findNoCase("videoPosterImageUrl", xmlKeywords) gt 0) { 
					videoPosterImageUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoPosterImageUrl');
					videoDirective = true;
				}	
				if (findNoCase("smallVideoSourceUrl", xmlKeywords) gt 0) { 
					smallVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'smallVideoSourceUrl');
					videoDirective = true;
				}
				if (findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0) { 
					mediumVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'mediumVideoSourceUrl');
					videoDirective = true;
				}
				if (findNoCase("largeVideoSourceUrl", xmlKeywords) gt 0) { 
					largeVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'largeVideoSourceUrl');
					videoDirective = true;
				}
				if (findNoCase("videoCaptionsUrl", xmlKeywords) gt 0) { 
					videoCaptionsUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCaptionsUrl');
					videoDirective = true;
				}
				if (findNoCase("videoCrossOrigin", xmlKeywords) gt 0) { 
					videoCrossOrigin = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCrossOrigin');
					videoDirective = true;
				}
					
				if (videoDirective) {
					/* //**************************************************************************************
					Video and Audio Content
					//*****************************************************************************************/
					param name="videoEnclosure" default="" type="string";
					param name="videoType" default="" type="string";
					param name="videoPosterImageUrl" default="" type="string";
					param name="smallVideoSourceUrl" default="" type="string";
					param name="mediumVideoSourceUrl" default="" type="string";
					param name="largeVideoSourceUrl" default="" type="string";
					param name="videoCaptionsUrl" default="" type="string";
					// Display the video
						
					// You Tube videos
					if (findNoCase("youTubeUrl", xmlKeywords) gt 0) {
						savecontent variable="videoEnclosure" {
							writeOutput('
						
						<script type="' & application.blog.getScriptTypeString() & '">
							// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
							(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
							const mediaplayer' & currentRow & 'Options = {
							  autoplay: false,
							  playsinline: true,
							  clickToPlay: false,
							  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
							  debug: true,
							  loop: { active: true }
							}

							const mediaplayer' & currentRow & ' = new Plyr(''' & chr(35) & 'mediaplayer' & currentRow & ''', mediaplayer' & currentRow & 'Options);
							});
						</script>
						<div class="k-content wide">
							<br/>
							<div id="mediaplayer' & currentRow & '" data-plyr-embed-id="' & youTubeUrl & '" data-plyr-provider="youtube" class="mediaPlayer lazy"></div>
						</div>
						
						');
						}
					} // &lt;cfif findNoCase("youTubeUrl", xmlKeywords) gt 0>

					// Vimeo videos
					if (findNoCase("vimeoVideoId", xmlKeywords) gt 0) {
						savecontent variable="videoEnclosure" {
							writeOutput('
						
						<script type="' & application.blog.getScriptTypeString() & '">
							// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
							(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
							const mediaplayer' & currentRow & 'Options = {
							  autoplay: false,
							  playsinline: true,
							  clickToPlay: false,
							   controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
							  debug: true,
							  loop: { active: true }
							}

							const mediaplayer' & currentRow & ' = new Plyr(''' & chr(35) & 'mediaplayer' & currentRow & ''', mediaplayer' & currentRow & 'Options);
							});
						</script>
						<div class="k-content wide">
							<br/>
							<div id="mediaplayer' & currentRow & '" data-plyr-provider="vimeo" data-plyr-embed-id="' & vimeoVideoId & '" class="mediaPlayer lazy"></div>
						</div>
						
						');
						}
						
					} // &lt;cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0>
						
					// Local videos
					if (findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0) {
						
						savecontent variable="videoEnclosure" {
							writeOutput('
						
						<div id="mediaplayer' & currentRow & '" class="mediaPlayer">
							<video
								controls
								playsinline
							');
							if (len(videoPosterImageUrl)) {
								writeOutput('
								poster="' & videoPosterImageUrl & '"
							');
							}
							writeOutput('
								id="player' & currentRow & '"
								class="lazy">
								<!-- Sources -->
							');
							if (len(smallVideoSourceUrl)) {
								writeOutput('
								<source
									src="' & smallVideoSourceUrl & '"
									type="video/mp4"
									size="576"
								/>');
							}
							writeOutput('
							');
							if (len(mediumVideoSourceUrl)) {
								writeOutput('
								<source
									src="' & mediumVideoSourceUrl & '"
									type="video/mp4"
									size="720"
								/>');
							}
							writeOutput('
							');
							if (len(largeVideoSourceUrl)) {
								writeOutput('
								<source
									src="' & largeVideoSourceUrl & '"
									type="video/mp4"
									size="1080"
								/>');
							}
							writeOutput('
							');
							if (len(videoCaptionsUrl)) {
								writeOutput('
								<!-- Caption files -->
								<track
									kind="captions"
									label="English"
									srclang="en"
									src="' & videoCaptionsUrl & '"
									default
								/>');
							}
							writeOutput('
							</video>
						</div>
						
						');
						}
					}

					if (scriptDirective) {
						// Render the script, video enclosure and the body
						post = postHeader & videoEnclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body);
					} else {
						// Render the video enclosure and body
						post = videoEnclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body);
					}
						
				} else { // &lt;cfif videoDirective>
					
					// This is the standard pathway if there are no cfincludes, scripts or video directives.
					// Render the enclosure. We need to pass in the kendoTheme, getPost query and the current row. This will render all of the enclosure types- images, video's and maps.
					enclosure = renderEnclosure(arguments.kendoTheme,arguments.getPost,arguments.currentRow,arguments.isSinglePostPage);
					if (scriptDirective) {
						// Render the postHeader, enclosure and body
						if (len(enclosure)) {
							post = postHeader & enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body);
						} else {
							post = postHeader & enclosure & renderCssAndScript(css, javaScript) & renderBody(body);
						}
					} else {
						// Render the enclosure and body
						if (len(enclosure)) {
							post = enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body);
						} else {
							post = enclosure & renderCssAndScript(css, javaScript) & renderBody(body);
						}
					}
						
				} // &lt;cfif videoDirective>
				
			} // &lt;cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>
		
		} else { // &lt;cfif len(postHeader)>
			
			// This is the standard pathway if there are no cfinclude or video directives.
			// Render the enclosure. We need to pass in the kendoTheme, getPost query and the current row. This will render all of the enclosure types- images, video's and maps.
			enclosure = renderEnclosure(arguments.kendoTheme,arguments.getPost,arguments.currentRow,arguments.isSinglePostPage);
			// Render the body
			if (len(enclosure)) {
				post = enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body);
			} else {
				post = enclosure & renderCssAndScript(css, javaScript) & renderBody(body);
			}
		} // &lt;cfif len(postHeader)>

		// Scenes placed in the text (Insert, Scene; 11-07, owner).
		if (findNoCase("galaxieScene", post)) {
			post = renderInlineScenes(post, getPost[currentRow]["PostId"], arguments.isSinglePostPage);
		}
		// Return the entire post
		return post;
	}

	public string function renderInlineScenes(
		required string html,
		required string postId,
		boolean isSinglePostPage="false"
	) output="false" hint="Swaps each scene placed in a post's text (Insert, Scene: <div class='galaxieScene' data-scene='alias'>[Scene: Name]</div>, 11-07, owner) for the scene itself on the post's own page. Elsewhere (the blog roll and other listings) it is left out, as a scene at the top of a post is: a listing shows the post's picture and text only. A moving hero (post-hero-{postId}) belongs to its own post and is never drawn here." {
		var result = arguments.html;
		var match = "";
		var tag = "";
		var alias = "";
		var replacement = "";
		var position = 1;
		var n = 0;
		while (true) {
			// Our own markup; the class may sit anywhere among the attributes ("galaxieScene" alone, not galaxieSceneHost).
			match = reFindNoCase('<div[^>]*class="[^"]*\bgalaxieScene\b[^"]*"[^>]*>.*?</div>', result, position, true);
			if (not match.pos[1]) { break; }
			tag = mid(result, match.pos[1], match.len[1]);
			alias = reReplaceNoCase(tag, '^.*?data-scene="([A-Za-z0-9_-]{1,80})".*$', "\1");
			replacement = "";
			if (arguments.isSinglePostPage and alias neq tag and not reFindNoCase("^(post|collection)-hero-[0-9]+$", alias)) {
				n = n + 1;
				// Its own container id per scene, so two scenes in one post don't share one.
				replacement = renderScene(alias, reReplace(arguments.postId, "[^0-9]", "", "all") & "00" & n);
			}
			result = (match.pos[1] gt 1 ? left(result, match.pos[1] - 1) : "") & replacement & mid(result, match.pos[1] + match.len[1], len(result));
			position = match.pos[1] + len(replacement);
			if (position gt len(result)) { break; }
		}
		return result;
	}
			
	public string function renderCssAndScript(
		any css="" hint="The CSS for a post. Stored in the Post.CSS column",
		any javaScript="" hint="The CSS for a post. Stored in the Post.CSS column"
	) output="false" hint="Renders any css and or scripts that are attached to a given post" {
			
		param name="thisCssAndScript" default="";
		param name="thisCss" default="";
		param name="thisScript" default="";	
			
		// Set the style along with the opening and closing tags
		if (len(arguments.css)) {
			thisCss = '<style>' & arguments.css & '</style>';
			// Set the value of the var that will be returned.
			thisCssAndScript = thisCss;
		}
			
		// Do the same for javascript
		if (len(arguments.javaScript)) {
			// Determine the script type (either javascript or deferjs)
			if (application.deferScriptsAndCss) {
				// Defers the loading of the script and css using the deferjs library.
				scriptTypeString = "deferjs";
			} else {
				scriptTypeString = "text/javascript";
			}
			openingScript = '<script type="' & scriptTypeString & '">';
			script = arguments.javaScript;
			closingScript = '</script>';
			thisScript = openingScript & script & closingScript;
			// Set the value of the var that will be returned.
			thisCssAndScript = thisCssAndScript & thisScript;
		}
			
		return thisCssAndScript;
		
	}
			
	// Members-only posts (2026-11-19, owner, step 1). A visitor who can't read a post (Members.cfc canReadPost) gets the teaser and the
	// members card instead of its text. The rest of the text never goes to the browser: the server leaves it out.
	// "Show only to" blocks (2026-11-19, owner, members-only step 6): <div class="galaxieShowTo" data-show="members|guests|groups:,1,4,">.
	// The server takes out the blocks a visitor isn't meant to see before the page is built, so they never reach the browser.
	public boolean function hasShowTo(
		required string html
	) output="false" {
		return findNoCase("galaxieShowTo", arguments.html) gt 0;
	}

	public string function filterShowTo(
		required string html,
		required struct access hint="Members.cfc searchAccess() or publicAccess()."
	) output="false" hint="The html without the 'Show only to' blocks this visitor can't see (Members.cfc canSeeShowTo). The blocks they can see stay, so a theme can style them. On any trouble every such block goes, never the other way." {
		var doc = "";
		var blocks = "";
		var n = 0;
		if (not hasShowTo(arguments.html)) { return arguments.html; }
		try {
			doc = createObject("java", "org.jsoup.Jsoup").parseBodyFragment(arguments.html);
			doc.outputSettings().prettyPrint(false);
			blocks = doc.select(".galaxieShowTo");
			for (n = blocks.size() - 1; n >= 0; n--) {
				if (not (structKeyExists(application, "members") and application.members.canSeeShowTo(blocks.get(n).attr("data-show"), arguments.access))) {
					blocks.get(n).remove();
				}
			}
			return reReplaceNoCase(doc.body().html(), "<" & "/cf[a-z]+>", "", "all");
		} catch (any cfcatch) {
			return reReplaceNoCase(arguments.html, "<(div|span)[^>]*galaxieShowTo[^>]*>.*?</\1>", "", "all");
		}
	}

	public string function showToKey(
		required string html,
		required struct access
	) output="false" hint="Which of a post's 'Show only to' blocks this visitor sees, as a short part of its cache name (eg. +show10), so each mix of audiences is cached on its own. Empty when the post has none." {
		var shows = [];
		var bits = "";
		var s = "";
		if (not hasShowTo(arguments.html)) { return ""; }
		for (s in reMatchNoCase('data-show="[^"]*"', arguments.html)) {
			s = reReplaceNoCase(s, '^data-show="|"$', "", "all");
			if (not arrayFind(shows, s)) { arrayAppend(shows, s); }
		}
		arraySort(shows, "text");
		for (s in shows) {
			bits &= (structKeyExists(application, "members") and application.members.canSeeShowTo(s, arguments.access)) ? "1" : "0";
		}
		return "+show" & bits;
	}

	public string function getTeaserHtml(
		required string body,
		string moreBody=""
	) output="false" hint="The part of a members-only post that everyone can read: the text before its more break, or, with no break, up to the end of its second paragraph. Whole elements only, so no tag is left open. A post written as one wrapped block falls back to the first 400 characters of its text." {
		var doc = "";
		var children = "";
		var child = "";
		var kept = 0;
		var paragraphs = 0;
		var n = 0;
		var text = "";
		if (len(trim(arguments.moreBody))) {
			return arguments.body;
		}
		try {
			doc = createObject("java", "org.jsoup.Jsoup").parseBodyFragment(arguments.body);
			doc.outputSettings().prettyPrint(false);
			children = doc.body().children();
			for (n = 0; n <= children.size() - 1; n++) {
				child = children.get(n);
				if (paragraphs gte 2) {
					break;
				}
				kept = n + 1;
				paragraphs = paragraphs + (child.tagName() eq "p" ? 1 : child.select("p").size());
			}
			// One big block holding the whole post: cutting after it would give everything away.
			if (paragraphs gt 4 or (kept eq 1 and children.size() eq 1 and child.select("p").size() gt 2)) {
				text = trim(doc.body().text());
				return "<p>" & encodeForHtml(len(text) gt 400 ? left(text, 400) & "..." : text) & "</p>";
			}
			for (n = children.size() - 1; n >= kept; n--) {
				children.get(n).remove();
			}
			// jsoup closes ColdFusion tags written in code samples (eg. a &lt;/cfset> after &lt;cfset ...>): take those out again.
			return reReplaceNoCase(doc.body().html(), "<" & "/cf[a-z]+>", "", "all");
		} catch (any cfcatch) {
			// Anything unexpected: the plain words only, never the whole post.
			text = trim(reReplace(arguments.body, "<[^>]*>", " ", "all"));
			text = trim(reReplace(text, "\s+", " ", "all"));
			return "<p>" & encodeForHtml(len(text) gt 400 ? left(text, 400) & "..." : text) & "</p>";
		}
	}

	public string function renderMembersOnlyCard(
		boolean isPage="false",
		string readAccess="members" hint="The post's ReadAccess: members, or groups:,1,4, (step 3).",
		numeric postId="0" hint="For Ask for access.",
		boolean signedIn="false" hint="A signed-in member who isn't in the post's groups: Ask for access instead of Sign in. Cached as its own copy (+teaserMember)."
	) output="false" hint="The card under a members-only post's teaser (Kendo k-card, so every theme styles it), with Sign in to keep reading. The page reloads once the visitor has signed in (members.js triggers galaxieMemberChanged). Inside the cached teaser page, so nothing in it is about the visitor." {
		var noun = arguments.isPage ? "page" : "post";
		var forGroupCount = 1;
		var canSignIn = structKeyExists(application, "members") and application.members.isEnabled();
		var groupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(arguments.readAccess) : "";
		var groupNames = len(groupIds) ? application.memberGroups.getGroupNames(groupIds) : "";
		var forWhom = len(groupNames) ? groupNames : application.blog.t("members.membersWord");
		forGroupCount = len(groupIds) ? listLen(groupIds) : 1;
		var html = "";
		savecontent variable="html" {
			writeOutput('
<style>
	.galaxieTeaser { -webkit-mask-image: linear-gradient(to bottom, ##000 calc(100% - 140px), transparent); mask-image: linear-gradient(to bottom, ##000 calc(100% - 140px), transparent); }
	.galaxieMembersOnly { margin: 8px 0 24px; text-align: center; }
	.galaxieMembersOnly .k-card-body { padding: 24px 20px; }
	.galaxieMembersOnly .galaxieMembersOnlyLock { font-size: 1.6em; opacity: .7; }
	.galaxieMembersOnly h3 { margin: .4em 0 .3em; font-size: 1.25em; }
	.galaxieMembersOnly p { margin: 0 0 1em; }
</style>
<div class="k-card galaxieMembersOnly">
	<div class="k-card-body">
		<i class="fa-solid fa-lock galaxieMembersOnlyLock" aria-hidden="true"></i>
		<h3>' & encodeForHtml(application.blog.t(arguments.isPage ? "members.restOfPage" : "members.restOfPost", {who: forWhom})) & '</h3>
		');
			if (arguments.signedIn and len(groupIds)) {
				writeOutput('
		<p class="galaxieMembersOnlyText">' & encodeForHtml(application.blog.t("members.notInGroup", {count: forGroupCount})) & '</p>
		<button type="button" class="k-button k-primary galaxieMembersOnlyAsk" data-post="' & int(arguments.postId) & '">' & encodeForHtml(application.blog.t("members.askAccess")) & '</button>
		');
			} else if (canSignIn) {
				writeOutput('
		<p>' & encodeForHtml(application.blog.t("members.signInHow")) & '</p>
		<button type="button" class="k-button k-primary galaxieMembersOnlySignIn">' & encodeForHtml(application.blog.t("members.signInToRead")) & '</button>
		');
			} else {
				writeOutput('
		<p>' & encodeForHtml(application.blog.t("members.signInUnavailable")) & '</p>
		');
			}
			writeOutput('
	</div>
</div>
');
			if (canSignIn) {
				writeOutput('
<script>
	(function () {
		$(document).on("click", ".galaxieMembersOnlySignIn", function () {
			galaxieLoader.members(function () { galaxieMembers.openSignIn("Sign in to read the rest of this ' & noun & '."); });
		});
		');
				// Signed in (an emailed link, or the window): show the whole #noun#. Google, Microsoft and the others come back to the page signed in.
				writeOutput('
		$(document).on("galaxieMemberChanged", function (e, state) { if (state && state.signedIn) { window.location.reload(); } });
		');
				// Their work account's groups are checked again after some hours (2026-12-17, Members.cfc signInAgain): signing in with it may be all they need.
				if (arguments.signedIn and len(groupIds)) {
					writeOutput('
		galaxieLoader.members(function () {
			galaxieMembers.whenKnown(function (state) {
				var again = state.signInAgain;
				if (!again || !again.url) { return; }
				var page = window.location.href.split("##")[0];
				if (again.path) { page = page.replace(/^https?:\/\/[^\/]+/, ""); }
				$(".galaxieMembersOnlyText").text("It has been a while since " + again.label + " confirmed your groups. Sign in with it again to open this.");
				$(".galaxieMembersOnlyAsk").replaceWith($("<a class=\"k-button k-primary\"></a>").attr("href", again.url + encodeURIComponent(page)).text("Sign in with " + again.label));
			});
		});
		');
				}
				// Ask for access (step 3): tells the site's admins, who can add them in Member Groups.
				writeOutput('
		$(document).on("click", ".galaxieMembersOnlyAsk", function () {
			var button = $(this).prop("disabled", true);
			var card = button.closest(".galaxieMembersOnly");
			galaxieLoader.members(function () {
				galaxieMembers.whenKnown(function (state) {
					$.ajax({ type: "post", url: "' & application.apiUrl & '/Members.cfc?method=requestPostAccess", data: { postId: button.data("post"), csrf: state.csrf || "" }, dataType: "json" })
						.done(function (r) {
							card.find(".galaxieMembersOnlyText").text(r && r.success ? "Your request was sent. You''ll be able to read it once you''re added." : ((r && r.message) || "Your request couldn''t be sent. Please try again later."));
							if (r && r.success) { button.remove(); } else { button.prop("disabled", false); }
						})
						.fail(function () { card.find(".galaxieMembersOnlyText").text("Your request couldn''t be sent. Please try again later."); button.prop("disabled", false); });
				});
			});
		});
	})();
</script>
');
			}
			writeOutput('
');
		}
		return html;
	}

	public string function renderBody(
		required any body hint="This takes the body column from the post and injects textblocks if they exist. Note: this does not handle more tag logic. That is done in the blogContentHtml template."
	) output="false" hint="Renders the the body of the post" {
		
		// Inject text blocks (note: this has not been tested)
		body = injectTextBlocks(arguments.body);
			
		return body;
		
	}
		
	public string function renderEnclosure(
		required any kendoTheme hint="Pass in the kendo theme",
		required any getPost hint="Pass in the getPost HQL query",
		any currentRow="1" hint="What row of the query to you want extracted? This is needed as the blog may have many rows. Specify 1 if there is only 1 row, otherwise, put in the current row that you want inspected. The default value is 1.",
		boolean isSinglePostPage="false" hint="Passed from renderPost(), ultimately from blogContentHtml.cfm's getPageMode() eq 'post' check (a CFC can't see that page-scoped UDF directly). True only for a post's own permalink/page view, never the blog roll/category/postedBy/month listings that also render full posts through this same function. Gates the live hero animation per-post override below.",
		boolean useBlogFallback="true" hint="False for a Page Collection's hero (2026-12-09, renderPageCollectionHero): no event tile, booking check or blog-wide no-picture fallback, which belong to posts."
	) output="false" hint="Renders the enclosure for the top of the post. This is designed to render all of the media types" {

		// Preset the vars
		enclosureHtml='';
		mediaId = '';
		mediaUrl = '';
		mediaPath = '';
		mediaType = '';
		mimeType = '';
		// Optional video stuff
		providerVideoId = '';
		mediaVideoCoverUrl = '';
		mediaVideoVttFileUrl = '';
		// Maps
		enclosureMapId = '';
		// Carousel
		enclosureCarouselId = '';
	
		// There are two references to the media, a path and a URL. The previous versions of BlogCfc did not use the URL so we need to check if the mediaUrl is present and extract it from the path if it does not exist.
		mediaId = getPost[currentRow]["MediaId"];
		mediaUrl = getPost[currentRow]["MediaUrl"];
		mediaPath = getPost[currentRow]["MediaPath"];
		mediaType = getPost[currentRow]["MediaType"];
		// Note: for external links, the mime type will not be available (YouTube and other media sources don't  always have a easilly read extension)
		mimeType = getPost[currentRow]["MimeType"];
		if (not len(mediaUrl)) {
			// We are only getting the path and not the entire URL
			mediaUrl = application.blog.media.getEnclosureUrlFromMediaPath(mediaPath, true);
		}
		// Optional video stuff
		providerVideoId = getPost[currentRow]["ProviderVideoId"];
		mediaVideoCoverUrl = getPost[currentRow]["MediaVideoCoverUrl"];
		mediaVideoVttFileUrl = getPost[currentRow]["MediaVideoVttFileUrl"];
		// Maps
		enclosureMapId = getPost[currentRow]["EnclosureMapId"];
		// Used to determine if there are multiple maps
		enclosureMapCount = getPost[currentRow]["EnclosureMapCount"];
		enclosureMapIdList = getPost[currentRow]["EnclosureMapIdList"];
		// Carousel
		enclosureCarouselId = getPost[currentRow]["enclosureCarouselId"];

		// *********************    Handle the map  *********************
				
		// Extract the map id
		if (len(enclosureMapId)) {
			
			// Get the map data
			getMap = application.blog.media.getMapByMapId(enclosureMapId);
				
			// If there are multiple maps when looking at the blog on a mobile device, render the maps in an iframe.
			if (session.isMobile and currentRow gt 1) {
				// Render the map inside an iframe if this is a mobile device. Mobile can't handle multiple maps renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar)
				enclosureHtml = renderMapPreview(enclosureMapId, false);
			} else {
				// Render the map using the bing maps api
				enclosureHtml = this.renderMap(
					kendoTheme=arguments.kendoTheme,
					getMap=getMap,
					enclosureMapIdList=enclosureMapIdList,
					currentRow=arguments.currentRow
				);
			}
			local.heroKind = "map";
		}
						
		// *********************    Handle the carousel  *********************
		if (len(enclosureCarouselId)) {	
			// Render the carousel using the renderCarousel method: renderCarousel(carouselId,renderCard)
			enclosureHtml = this.renderCarousel(enclosureCarouselId,0);
			local.heroKind = "carousel";
		}
						
		// *********************    Handle the enclosure  *********************
						
		if (len(mediaUrl)) {
			// We don't  always have a mime type. External links for example don't  always have a readable extension
			if (mediaType eq 'Image') {
				// Render the image
				enclosureHtml = this.renderEnclosureImage(
					mediaUrl=mediaUrl,
					mediaId=mediaId,
					useFadeClass="true",
					eager=arguments.isSinglePostPage
				);
				local.heroKind = "image";
				/* Hero text over the picture (5.0, the Hero text window), on the post's own page only: on the cards and in the
				listings the post's title is already beside the picture. */
				if (arguments.isSinglePostPage and len(getPost[arguments.currentRow]["HeroOverlayText"] ?: "")) {
					enclosureHtml = '<div style="position:relative;">' & enclosureHtml & getHeroTextHtml(text = getPost[arguments.currentRow]["HeroOverlayText"],
						subText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", color = getPost[arguments.currentRow]["HeroOverlayTextColor"] ?: "",
						font = getPost[arguments.currentRow]["HeroOverlayFont"] ?: "", size = getPost[arguments.currentRow]["HeroOverlayFontSize"] ?: "",
						sizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "", shadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
						shadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "", glowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
						glowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "", glowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
						positioned = true) & '</div>';
				}
				
			// The media type string for video is Video - Large, Video - YouTube URL, etc. All of the video types start with 'Video'
			} else if (left(mediaType, 5) eq 'Video') {
				// Render the video
				enclosureHtml = this.renderEnclosureVideo(
					getPost=getPost,
					currentRow=arguments.currentRow
				);
				local.heroKind = "video";
			}
		}
		// &lt;cfdump var="#mediaHtml#" label="mediaHtml">

		// *********************    Handle the Hero Gradient  *********************
		/* Only when nothing above already produced something (Map/Carousel/Image/Video all take priority, same
		as PageCollection's own hero render chain and renderMediaPreview() above) - see gradientEditor.cfm/
		Post.cfc's HeroGradient. Checked before getHeroFallbackHtml() below, since that's the "no enclosure of any
		kind" fallback tier (auto-generated art etc.) - an explicit Gradient the user picked is a real enclosure,
		not a fallback. */
		if (not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroGradient"])) {
			enclosureHtml = this.renderHeroGradientHtml(heroGradient=getPost[arguments.currentRow]["HeroGradient"], heroOverlayText=getPost[arguments.currentRow]["HeroOverlayText"], heroOverlayTextColor=getPost[arguments.currentRow]["HeroOverlayTextColor"], heroOverlayFont=getPost[arguments.currentRow]["HeroOverlayFont"], heroOverlayFontSize=getPost[arguments.currentRow]["HeroOverlayFontSize"], fullSize=true,
				heroOverlaySubText=getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", heroOverlayFontSizePhone=getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "",
				heroOverlayShadow=getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "", heroOverlayShadowColor=getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor=getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "", heroOverlayGlowOpacity=getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "",
				heroOverlayGlowSoftness=getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "", allowMotion=arguments.isSinglePostPage);
			local.heroKind = "gradient";
		}

		/* Explicit per-post animation pick (see Post.cfc's HeroAnimationEffect) - same priority tier as
		HeroGradient above (an explicit override is a real enclosure, not a fallback), but only rendered live on
		the post's own single-post page. Every other context (blog roll/category/archive listings also rendered
		through this same function, or mobile) falls through to the normal chain below instead -
		getHeroFallbackHtml()'s own 'animation' branch (BlogOption.AnimationEffect / Image.cfc's
		generateAnimationDefault) has the exact same gating for the case where no per-post override was ever
		picked. Validated against the current supported effect list, same reasoning as getHeroFallbackHtml()'s
		own guard - a stale per-post pick from a since-dropped effect falls through to the normal chain
		(ultimately the deterministic default) instead of rendering something known-broken (eg. TOPOLOGY, see
		heroAnimationEditor.cfm's header comment). 2026-10-03: renamed from HeroVantaEffect/HeroVantaOptions/
		renderHeroVantaHtml/vantaEffect/vantaOptions while still dev-only/unmigrated - these are Vanta's own
		effect names (WAVES/NET/RINGS/CLOUDS), out of scope for this rename. */
		if (not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroAnimationEffect"])
				and listFindNoCase("WAVES,NET,RINGS,CLOUDS,BIRDS,FOG,CLOUDS2,GLOBE", getPost[arguments.currentRow]["HeroAnimationEffect"])
				and arguments.isSinglePostPage and not session.isMobile) {
			enclosureHtml = this.renderHeroAnimationHtml(
				postId = getPost[arguments.currentRow]["PostId"],
				animationEffect = getPost[arguments.currentRow]["HeroAnimationEffect"],
				animationOptions = (len(getPost[arguments.currentRow]["HeroAnimationOptions"]) ? deserializeJson(getPost[arguments.currentRow]["HeroAnimationOptions"]) : structNew()),
				heroOverlayText = getPost[arguments.currentRow]["HeroOverlayText"],
				heroOverlayTextColor = getPost[arguments.currentRow]["HeroOverlayTextColor"],
				heroOverlayFont = getPost[arguments.currentRow]["HeroOverlayFont"],
				heroOverlayFontSize = getPost[arguments.currentRow]["HeroOverlayFontSize"],
				heroOverlaySubText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "",
				heroOverlayFontSizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "",
				heroOverlayShadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
				heroOverlayShadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
				heroOverlayGlowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "",
				heroOverlayGlowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
				cardMode = false);
			local.heroKind = "animation";
		}

		/* The post's own animation can't play here (phones, and the blog roll listings): its cover picture stands in when it has one,
		the same picture the cards use, instead of the no-picture fallback (11-03, owner). */
		if (not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroAnimationEffect"]) and len(getPost[arguments.currentRow]["HeroCoverImageUrl"] ?: "")) {
			enclosureHtml = this.renderEnclosureImage(mediaUrl = getPost[arguments.currentRow]["HeroCoverImageUrl"], mediaId = "", useFadeClass = true, eager = arguments.isSinglePostPage);
			/* A still of the hero made with its words on it (galaxieHeroStill.js names it ...-cover-words-...): the words are already in
			the picture, so the hero text isn't put over it again (2026-12-07, owner: on phones the title showed twice, slightly apart).
			The picture's alt text says them instead. */
			if (arguments.isSinglePostPage and reFindNoCase("-cover-words-[a-z0-9]+\.", getPost[arguments.currentRow]["HeroCoverImageUrl"])) {
				enclosureHtml = replace(enclosureHtml, 'alt=""', 'alt="' & encodeForHtmlAttribute(getPost[arguments.currentRow]["HeroOverlayText"] ?: "") & '"', "one");
			} else if (arguments.isSinglePostPage and len(getPost[arguments.currentRow]["HeroOverlayText"] ?: "")) {
				enclosureHtml = '<div style="position:relative;">' & enclosureHtml & getHeroTextHtml(text = getPost[arguments.currentRow]["HeroOverlayText"],
					subText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", color = getPost[arguments.currentRow]["HeroOverlayTextColor"] ?: "",
					font = getPost[arguments.currentRow]["HeroOverlayFont"] ?: "", size = getPost[arguments.currentRow]["HeroOverlayFontSize"] ?: "",
					sizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "", shadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
					shadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "", glowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
					glowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "", glowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
					positioned = true) & '</div>';
			}
			local.heroKind = "cover";
		}

		/* The post had no map, carousel, or enclosure at all. NoImageFallbackMode='none' (suppressImage=true) means
		no image area at all, by design. Every other mode should show something, matching the card views
		(renderKendoCardGrid.cfm/popularPosts.cfm) - including 'generic', which falls through to renderEnclosureImage's
		own empty-mediaUrl default (noImage.jpg), the same default those card views already show for 'generic'. */
		/* Post hero styles (5.0): on the post's own page, its own image, gradient or animated hero is drawn by the scene engine
		when the post (Hero text window) or the blog (Blog Options) picks a scene style - full width, fading into the post. Carousels,
		maps and videos stay as they are. If the scene can't be made, the classic hero above stays. */
		if (arguments.isSinglePostPage and listFind("image,gradient,animation", local.heroKind ?: "")) {
			local.heroStyle = getPostHeroStyle(getPost[arguments.currentRow]["HeroStyle"] ?: "");
			if (local.heroStyle neq "classic") {
				try {
					local.sceneHero = renderSceneJson(getPostHeroSceneJson(getPost, arguments.currentRow, local.heroKind, local.heroStyle), getPost[arguments.currentRow]["PostId"]);
					if (len(local.sceneHero)) {
						// A moving gradient's CSS: the classic box above already took the once-per-request copy, and it is replaced here.
						if (local.heroKind eq "gradient" and len(getGradientMotion(getPost[arguments.currentRow]["HeroGradient"] ?: "").motion)) {
							local.sceneHero = getGradientMotionCss() & local.sceneHero;
						}
						enclosureHtml = local.sceneHero;
						local.heroKind = "scene";
					}
				} catch (any cfcatch) {}
			}
		}

		/* An event with no picture of its own (2026-10-17, owner): on its own page, the large calendar tile (design A, the same
		calendar page as on the cards) instead of the no-picture choice. The event card follows below it. */
		if (not len(enclosureHtml) and not arguments.useBlogFallback) {
			local.heroKind = "none";
		}
		if (not len(enclosureHtml) and arguments.useBlogFallback and arguments.isSinglePostPage and structKeyExists(application, "events")) {
			try {
				local.heroEvent = application.events.getEvent(getPost[arguments.currentRow]["PostId"]);
				if (not structIsEmpty(local.heroEvent)) {
					enclosureHtml = application.events.renderDateTileHtml(ev = local.heroEvent, large = true);
					local.heroKind = "tile";
				}
			} catch (any cfcatch) {}
		}
		/* A booking or shop page with no picture of its own (2026-10-21, owner): no picture area at all on its own page, instead
		of the no-picture stand-in, so the page's text and its booking form or products start at the top. A picture the owner adds
		still shows. */
		if (not len(enclosureHtml) and arguments.useBlogFallback and arguments.isSinglePostPage and isBoolean(getPost[arguments.currentRow]["IsPage"] ?: "") and getPost[arguments.currentRow]["IsPage"]) {
			try {
				local.servicePageId = getPost[arguments.currentRow]["PostId"];
				if ((structKeyExists(application, "bookings") and len(application.bookings.getPageOffer(local.servicePageId)))
					or (structKeyExists(application, "shop") and len(application.shop.getPageOffer(local.servicePageId)))) {
					local.heroKind = "none";
				}
			} catch (any cfcatch) {}
		}
		if (not len(enclosureHtml) and (local.heroKind ?: "") neq "none") {
			heroFallback = this.getHeroFallbackHtml(postId=getPost[arguments.currentRow]["PostId"], cardMode=false, isSinglePostPage=arguments.isSinglePostPage);
			if (heroFallback.isHtml) {
				enclosureHtml = heroFallback.content;
				local.heroKind = find("entryAnimation", heroFallback.content) ? "animation" : (find("galaxieMovingPicture", heroFallback.content) ? "fallback" : "carousel");
			} else if (heroFallback.suppressImage) {
				// 'none' - leave enclosureHtml empty, no image area at all.
				local.heroKind = "none";
			} else {
				local.heroKind = "fallback";
				enclosureHtml = this.renderEnclosureImage(
					mediaUrl=heroFallback.content,
					mediaId="",
					useFadeClass="true",
					eager=arguments.isSinglePostPage
				);
			}
		}

		// What the hero is (2026-10-16): an event post's card goes just below a hero (Events.cfc renderCard).
		if (arguments.isSinglePostPage and arguments.useBlogFallback) {
			request.galaxieHeroKind = local.heroKind ?: "none";
		}

		return enclosureHtml;

	}

	public string function renderMediaPreview(
		required string kendoTheme hint="Pass in the Kendo Theme",
		required any getPost hint="Pass in the getPost HQL query",
		required boolean renderThumbnail hint="You can render a preview for the tinymce editor or a thumbnail",
		boolean showSidebar="false" hint="When the sidebar is shown, the popular posts cards need a separate class than the rest of the cards.",
		boolean includeCover="true" hint="False for the Edit Post window's Hero side (11-02, heroCoverBlock.cfm): the cover has its own side there."
	) output="false" hint="Renders the media thumbnail for the admin edit post editor page" {
		// Debugging: &lt;cfdump var="#getPost#">
			
		param name="thumbnailHtml" default="";
	
		// *********************     Handle media thumbnail      *********************
		// Every column is read with ?: "" (2026-11-19): a post read with HQL "new Map" leaves out the columns that are null, so a post with no carousel had no EnclosureCarouselId key at all and the page errored.
		// There are two references to the media, a path and a URL. The previous versions of BlogCfc did not use the URL so we need to check if the mediaUrl is present and extract it from the path if it does not exist.
		mediaId = (getPost[1]["MediaId"] ?: "");
		mediaUrl = (getPost[1]["MediaUrl"] ?: "");
		thumbnailUrl = (getPost[1]["MediaThumbnailUrl"] ?: "");
		mediaPath = (getPost[1]["MediaPath"] ?: "");
		mediaType = (getPost[1]["MediaType"] ?: "");
		// Note: for external links, the mime type will not be available (YouTube and other media sources don't always have a easilly read extension)
		mimeType = (getPost[1]["MimeType"] ?: "");
		if (not len(mediaUrl)) {
			// We are only getting the path and not the entire URL
			mediaUrl = application.blog.media.getEnclosureUrlFromMediaPath(mediaPath, true);
		}
		// Optional video stuff
		providerVideoId = (getPost[1]["ProviderVideoId"] ?: "");
		mediaVideoCoverUrl = (getPost[1]["MediaVideoCoverUrl"] ?: "");
		mediaVideoVttFileUrl = (getPost[1]["MediaVideoVttFileUrl"] ?: "");
		// Maps
		enclosureMapId = (getPost[1]["EnclosureMapId"] ?: "");
		// Carousel
		enclosureCarouselId = (getPost[1]["EnclosureCarouselId"] ?: "");

		if (len(mediaUrl)) {
			// We don't  always have a mime type. External links for example don't  always have a readable extension
			if (mediaType eq 'Image' and arguments.renderThumbnail) {
				// Determine if the image is self hosted or from an external source.
				if (len(thumbnailUrl)) {
					thumnailSource = thumbnailUrl;
				} else {
					thumnailSource = mediaUrl;
				}
				// Render the image HTML string
				thumbnailHtml = '<a class="glightbox" aria-label="Thumnail Image Url" onClick="javascript:createAdminInterfaceWindow(13,' & URL.optArgs & ')"><img id="thumbnailImage" data-src="' & thumnailSource & '" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="' & thumnailSource & '"></a>';
			// The media type string for video is Video - Large, Video - YouTube URL, etc. All of the video types start with 'Video'
			} else if (left(mediaType, 5) eq 'Video') {
				// Note: this will return an iframe.
				thumbnailHtml = this.renderEnclosureVideoPreview(
					postId=getPost[1]['PostId'],
					mediaId=mediaId,
					mediaUrl=mediaUrl,
					providerVideoId=providerVideoId,
					posterUrl=mediaVideoCoverUrl,
					videoCaptionsUrl=mediaVideoVttFileUrl,
					renderThumbnail=arguments.renderThumbnail,
					showSidebar=arguments.showSidebar
				);
			}
		} // &lt;cfif len(mediaUrl)>
		// &lt;cfdump var="#mediaHtml#" label="mediaHtml">

		// *********************    Handle the map  *********************
		// Extract the map id
		if (len(enclosureMapId)) {
			// Render the map. This returns a iframe. When renderMediumCard is true, a large map will be rendered. renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar).
			thumbnailHtml = renderMapPreview(enclosureMapId, arguments.renderThumbnail, false, false, false);
		}
		
		// ******************    Handle the carousel  ******************
		if (len(enclosureCarouselId)) {
			// Get the HTML for this carousel. renderCarouselPreview(carouselId, interface)
			/* heroBox (11-06, owner): Edit Post's 16:9 hero box stretches this iframe, and the carousel fills it (it stayed
			235x150 inside it). This function is only used by heroCoverBlock.cfm. */
			thumbnailHtml = this.renderCarouselPreview(enclosureCarouselId,'heroBox');
		}

		// ******************    Handle the Hero Gradient  ******************
		/* Only when nothing else above already produced something (Image/Video/Map/Carousel all take priority,
		same as PageCollection's own hero render chain) - see gradientEditor.cfm/Post.cfc's HeroGradient. */
		if (thumbnailHtml eq '' and len((getPost[1]["HeroGradient"] ?: ""))) {
			// With the whole heading (11-03, owner: the previews had no shadow), the same choices the post page uses.
			thumbnailHtml = this.renderHeroGradientHtml(heroGradient = (getPost[1]["HeroGradient"] ?: ""), heroOverlayText = (getPost[1]["HeroOverlayText"] ?: ""), heroOverlayTextColor = (getPost[1]["HeroOverlayTextColor"] ?: ""),
				heroOverlayFont = (getPost[1]["HeroOverlayFont"] ?: ""), heroOverlayFontSize = (getPost[1]["HeroOverlayFontSize"] ?: ""), heroOverlaySubText = getPost[1]["HeroOverlaySubText"] ?: "",
				heroOverlayFontSizePhone = getPost[1]["HeroOverlayFontSizePhone"] ?: "", heroOverlayShadow = getPost[1]["HeroOverlayShadow"] ?: "", heroOverlayShadowColor = getPost[1]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor = getPost[1]["HeroOverlayGlowColor"] ?: "", heroOverlayGlowOpacity = getPost[1]["HeroOverlayGlowOpacity"] ?: "", heroOverlayGlowSoftness = getPost[1]["HeroOverlayGlowSoftness"] ?: "");
		}

		// ******************    Handle the Hero Animation  ******************
		/* 2026-10-01: mirrors the Gradient branch above - only when nothing else already produced something, and
		only when an animation effect has actually been picked (mutually exclusive with HeroGradient on Post.cfc
		- see that file's own comment). A live WebGL canvas can't boot inside this admin preview area the same
		way it does on a post's real public page (head.cfm/tailEndScripts.cfm's page-level init script never runs
		here), so this embeds a small self-contained iframe pointing at preview/heroAnimation.cfm instead - the
		same "own browsing context, own JS" trick renderMapPreview() above already uses for the Azure/Bing Maps
		SDKs. Fixed pixel size (not a responsive 100%) for the same reason renderHeroGradientHtml()'s own
		cardMode=false case is - this sits in postDetail.cfm's <td>, which does not reliably bound a
		percentage-sized child. 2026-10-03: renamed from preview/vanta.cfm while still dev-only/unmigrated. */
		if (thumbnailHtml eq '' and len((getPost[1]["HeroAnimationEffect"] ?: ""))) {
			thumbnailHtml = '<iframe data-type="animation" data-id="' & (getPost[1]["PostId"] ?: "") & '" src="' & application.baseUrl & '/preview/heroAnimation.cfm?postId=' & (getPost[1]["PostId"] ?: "") & '" width="235" height="130" style="border:0;" scrolling="no"></iframe>';
		}

		// ******************    Handle the Hero Cover Image  ******************
		/* 2026-10-01: a static uploaded photo for a post with no real Image/Video/Map/Carousel - takes priority
		over Gradient/the live animation's own card-thumbnail fallback (same "nothing else matched yet" gate), since it's a
		deliberate real-photo override for exactly the posts that would otherwise show a CSS gradient here. See
		Post.cfc's own comment on HeroCoverImageUrl.
		11-02 (owner: the Edit Post window showed only the cover of a post whose hero is an animation): this is the admin's preview of
		the post's hero (postDetail.cfm, loadPreview.cfm only - no card uses it), so the gradient or animation above comes first and the
		cover shows only when there is no other hero. The cover has its own window, and the cards and sharing still use it. */
		if (arguments.includeCover and thumbnailHtml eq '' and len((getPost[1]["HeroCoverImageUrl"] ?: ""))) {
			thumbnailHtml = this.renderEnclosureImage(mediaUrl=(getPost[1]["HeroCoverImageUrl"] ?: ""));
		}

		// Insert an circular image with a line to indicate that the media does not exist for this post.
		if (renderThumbnail and thumbnailHtml eq '') {
			thumbnailHtml = '<a class="glightbox" aria-label="Thumnail Image Url" onClick="javascript:createAdminInterfaceWindow(13,' & URL.optArgs & ')"><img id="thumbnailImage" data-src="#application.baseUrl#/images/icons/noMedia.png" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="#application.baseUrl#/images/icons/noMedia.png"></a>';
		}
			
		return thumbnailHtml;
			
	}
	
	public string function renderThumnail(
		required string url
	) output="false" hint="Renders a thumbnail" {
	
		thumbNailHtml = '<a class="glightbox" aria-label="Image URL" href="<' & 'cfoutput>#arguments.url#<' & '/cfoutput>"><img data-src="<' & 'cfoutput>#arguments.url#<' & '/cfoutput>" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="<' & 'cfoutput>#arguments.url#<' & '/cfoutput>"></a>';
		
		return thumbNailHtml;
				
	}
			
	// //************************************************************************************************
		// Independent functions
	// //**************************************************************************************************
			
	public string function injectCfinclude(
		required string cfincludeTemplatePath="" hint="template path to include"
	) output="false" hint="Note: this function takes precendent over all other post content functions" {

		// Include the specified template.
		savecontent variable="cfinclude" {
			writeOutput('
			');
			try {
				writeOutput('
				');
				include arguments.cfincludeTemplatePath;
				writeOutput('
				');
				// The text after the catch, before the end of the try: written only when the include worked.
				writeOutput('
			');
			} catch (any cfcatch) {
				writeOutput('
					Error with cfinclude: ' & cfcatch.message & '<br/>' & cfcatch.detail & '
				');
			}
			writeOutput('
		');
		}			
			
		return cfinclude;
			
	}
			
	public string function injectTextBlocks(
		required string body hint="Pass in the post body."
	) output="false" hint="Allows for textblocks in the post body" {
			
		// Preset stuff
		var counter = "";
		var codeblock = "";
		var codeportion = "";
		var result = "";
		var newbody = "";
			
		// Regex to determine if a text block is in post
		tbRegex = "<textblock[[:space:]]+label[[:space:]]*=[[:space:]]*""(.*?)"">";
		if (reFindNoCase(tbRegex,arguments.body)) {
			counter = reFindNoCase(tbRegex,arguments.body);
			while (counter gte 1) {
				textblock = reFindNoCase(tbRegex,arguments.body,1,1);
				if (arrayLen(textblock.pos) is 2) {
					textblockTag = mid(arguments.body, textblock.pos[1], textblock.len[1]);
					textblockLabel = mid(arguments.body, textblock.pos[2], textblock.len[2]);
					newContent = variables.textblock.getTextBlockContent(textblockLabel);
					newBody = replaceNoCase(arguments.body, textblockTag, newContent);
				}
				counter = reFindNoCase(tbRegex,arguments.string, counter);
			}
		} else {
			newBody = arguments.body;
		}
			
		return newBody;
			
	}
	
	public string function renderImage(
		required string imageUrl,
		string mediaId hint="Only pass this when a mediaId exists. This will often be null for generic images as it is not stored into the media table, such as a map location cursor.",
		boolean useFadeClass="false" hint="The front blog page uses a fade class to fade the images in when the image is in the viewport. This should not be used if you're trying to use the image in the tinymce editor."
	) output="false" hint="Renders an image. This is used on all images, not just an enclosure image." {
			
		param name="imageHtmlStr" default="";
		
		// Now that we have the proper path, build the HTML string
		if (len(arguments.imageUrl) and listFindNoCase("gif,jpg,png,webp", listLast(arguments.imageUrl, "."))) {
			// Wrap the image with the entryImage class. I am also lazy loading this now and constraining the image with .css. Note: I am decoding the image URL as it won't work with the lazy loading approach if it is encoded.
			if (useFadeClass) {
				if (len(arguments.mediaId)) {
					imageHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-id=""#arguments.mediaId#"" data-src=""#arguments.imageUrl#"" alt=""""></div>";
				} else {
					imageHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-src=""#arguments.imageUrl#"" alt=""""></div>";
				}
			} else {
				imageHtmlStr = "<div class=""entryImage""><img src=""#arguments.imageUrl#"" alt=""""></div>";
			}
		}
			
		return imageHtmlStr;
				
	}
	
	public string function renderEnclosureImage(
		required string mediaUrl,
		string mediaId="",
		boolean useFadeClass="false" hint="The front blog page uses a fade class to fade the images in when the image is in the viewport. This should not be used if you're trying to use the image in the tinymce editor.",
		boolean eager="false" hint="The picture at the top of the post's own page: loaded right away, first, with its size, instead of after the page has loaded."
	) output="false" hint="Renders the enclosure image at the top of a post" {

		param name="mediaHtmlStr" default="";
		var size = {};
		var responsive = {};
		var sizesAttr = "";
		var imgTag = "";

		// Now that we have the proper path, build the HTML string
		if (len(arguments.mediaUrl)) {
			/* The top of the post's own page (2026-11-24, Lighthouse): the lazy loader only starts once the whole page has loaded, so this
			picture, the largest thing on the page, showed last and pushed the text down when it came. Now the browser fetches it first,
			and its width and height keep its space while it loads. */
			if (arguments.eager) {
				size = getLocalImageSize(arguments.mediaUrl);
				/* Smaller copies for phones (2026-12-07, PageSpeed Insights): the browser picks the one that fits from srcset and sizes, and a
				WebP one where it reads WebP. sizes is how wide the picture is on the page, measured in Docker: 329 of 412 pixels on a phone
				(80%), 930 of 1350 on a computer (69%). */
				responsive = { srcset: "", webp: false };
				if (len(size.width) and structKeyExists(variables, "ImageObj")) {
					responsive = ImageObj.getResponsiveImage(arguments.mediaUrl, size.width);
				}
				sizesAttr = "(max-width: 980px) 80vw, 70vw";
				imgTag = "<img data-type=""image"" data-id=""#arguments.mediaId#"" src=""#arguments.mediaUrl#""" & (len(responsive.srcset) and not responsive.webp ? " srcset=""#responsive.srcset#"" sizes=""#sizesAttr#""" : "") & (len(size.width) ? " width=""#size.width#"" height=""#size.height#""" : "") & " fetchpriority=""high"" alt="""">";
				if (len(responsive.srcset) and responsive.webp) {
					mediaHtmlStr = "<div class=""entryImage""><picture><source type=""image/webp"" srcset=""#responsive.srcset#"" sizes=""#sizesAttr#"">#imgTag#</picture></div>";
				} else {
					mediaHtmlStr = "<div class=""entryImage"">#imgTag#</div>";
				}
			// Wrap the image with the entryImage class. I am also lazy loading this now and constraining the image with .css. Note: I am decoding the image URL as it won't work with the lazy loading approach if it is encoded.
			} else if (useFadeClass) {
				mediaHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-id=""#arguments.mediaId#"" data-src=""#arguments.mediaUrl#"" alt=""""></div>";
			} else {
				mediaHtmlStr = "<div class=""entryImage""><img data-type=""image"" data-id=""#arguments.mediaId#"" src=""#arguments.mediaUrl#"" alt=""""></div>";
			}
		} else {
			// Render with the noImage.jpg
			mediaHtmlStr = "<div class=""entryImage""><img data-type=""image"" src=""#application.baseUrl#/images/thumbnails/noImage.jpg"" alt=""""></div>";
		}
			
		return mediaHtmlStr;

	}

	/**
	 * @hint A picture's width and height, read from the start of its file: { width, height }, both "" when it isn't one of the blog's
	 * own files or isn't a JPEG, PNG, GIF or WebP. Kept in the application scope, so each file is read once.
	 */
	public struct function getLocalImageSize(required string imageUrl) output="false" {
		var result = { width: "", height: "" };
		var path = trim(arguments.imageUrl);
		var file = "";
		var handle = "";
		var bytes = "";
		var buf = "";
		var count = 0;
		var i = 0;
		var marker = 0;
		var chunk = "";
		if (not structKeyExists(application, "galaxieImageSizes") or structCount(application.galaxieImageSizes) gt 5000) {
			application.galaxieImageSizes = {};
		}
		// This blog's own address in front: only the path is wanted.
		path = reReplaceNoCase(path, "^https?://" & replace(cgi.server_name, ".", "\.", "all") & "(:[0-9]+)?", "");
		path = listFirst(path, "?##");
		if (left(path, 1) neq "/" or find("..", path) or not listFindNoCase("jpg,jpeg,png,gif,webp", listLast(path, "."))) {
			return result;
		}
		if (structKeyExists(application.galaxieImageSizes, path)) {
			return duplicate(application.galaxieImageSizes[path]);
		}
		try {
			file = expandPath(path);
			if (fileExists(file)) {
				// The size is near the start: 256 KB is enough, even for a JPEG with a large camera header.
				handle = fileOpen(file, "readBinary");
				try {
					bytes = fileRead(handle, 262144);
				} finally {
					fileClose(handle);
				}
				buf = createObject("java", "java.nio.ByteBuffer").wrap(bytes);
				count = buf.limit();
				if (count gt 24 and byteAt(buf, 0) eq 137 and byteAt(buf, 1) eq 80 and byteAt(buf, 2) eq 78 and byteAt(buf, 3) eq 71) {
					// PNG
					result.width = byteAt(buf, 16) * 16777216 + byteAt(buf, 17) * 65536 + byteAt(buf, 18) * 256 + byteAt(buf, 19);
					result.height = byteAt(buf, 20) * 16777216 + byteAt(buf, 21) * 65536 + byteAt(buf, 22) * 256 + byteAt(buf, 23);
				} else if (count gt 10 and byteAt(buf, 0) eq 71 and byteAt(buf, 1) eq 73 and byteAt(buf, 2) eq 70) {
					// GIF
					result.width = byteAt(buf, 6) + byteAt(buf, 7) * 256;
					result.height = byteAt(buf, 8) + byteAt(buf, 9) * 256;
				} else if (count gt 30 and byteAt(buf, 0) eq 82 and byteAt(buf, 1) eq 73 and byteAt(buf, 8) eq 87 and byteAt(buf, 9) eq 69) {
					// WebP: RIFF....WEBP, then a VP8, VP8L or VP8X chunk.
					chunk = chr(byteAt(buf, 12)) & chr(byteAt(buf, 13)) & chr(byteAt(buf, 14)) & chr(byteAt(buf, 15));
					if (chunk eq "VP8 ") {
						result.width = bitAnd(byteAt(buf, 26) + byteAt(buf, 27) * 256, 16383);
						result.height = bitAnd(byteAt(buf, 28) + byteAt(buf, 29) * 256, 16383);
					} else if (chunk eq "VP8L") {
						result.width = 1 + bitAnd(byteAt(buf, 22), 63) * 256 + byteAt(buf, 21);
						result.height = 1 + bitAnd(byteAt(buf, 24), 15) * 1024 + byteAt(buf, 23) * 4 + int(bitAnd(byteAt(buf, 22), 192) / 64);
					} else if (chunk eq "VP8X") {
						result.width = 1 + byteAt(buf, 24) + byteAt(buf, 25) * 256 + byteAt(buf, 26) * 65536;
						result.height = 1 + byteAt(buf, 27) + byteAt(buf, 28) * 256 + byteAt(buf, 29) * 65536;
					}
				} else if (count gt 4 and byteAt(buf, 0) eq 255 and byteAt(buf, 1) eq 216) {
					// JPEG: walk the markers to the frame header (C0 to CF, but not C4, C8 or CC).
					i = 2;
					while (i + 9 lt count) {
						if (byteAt(buf, i) neq 255) {
							break;
						}
						marker = byteAt(buf, i + 1);
						if (marker gte 192 and marker lte 207 and marker neq 196 and marker neq 200 and marker neq 204) {
							result.height = byteAt(buf, i + 5) * 256 + byteAt(buf, i + 6);
							result.width = byteAt(buf, i + 7) * 256 + byteAt(buf, i + 8);
							break;
						}
						i = i + 2 + byteAt(buf, i + 2) * 256 + byteAt(buf, i + 3);
					}
				}
				if (not (isNumeric(result.width) and isNumeric(result.height) and result.width gt 0 and result.height gt 0)) {
					result = { width: "", height: "" };
				}
			}
		} catch (any readError) {
			result = { width: "", height: "" };
		}
		application.galaxieImageSizes[path] = duplicate(result);
		return result;
	}

	private numeric function byteAt(required any buf, required numeric index) output="false" {
		return bitAnd(arguments.buf.get(javaCast("int", arguments.index)), 255);
	}

	public string function renderHeroEditorFallback(
		required array getPost
	) output="false" hint="The Hero editor's preview for a post with no picture, video, carousel or map: the hero (renderHeroEditorFallbackHero), with the cover beside it when the post has one (11-05, owner: after adding a cover only the animation showed), or the cover alone when there is no other hero." {
		var post = arguments.getPost[1];
		var cover = post["HeroCoverImageUrl"] ?: "";
		var heroHtml = renderHeroEditorFallbackHero(arguments.getPost);
		if (not len(cover)) {
			return heroHtml;
		}
		// The cover alone when there is no other hero (11-02): it has its own window, and cards and sharing use it.
		if (not len(heroHtml)) {
			return renderEnclosureImage(mediaUrl = cover);
		}
		/* Side by side, the same size, like the Hero and Cover pair on Edit Post (11-02). The cover is a background, not an img, so
		the editor never takes it for a new hero picture. */
		return '<div data-type="heroAndCover" style="display: flex; flex-wrap: wrap; gap: 16px; align-items: flex-start;">'
			& '<div><p style="margin: 0 0 4px;">Hero</p>' & heroHtml & '</div>'
			& '<div><p style="margin: 0 0 4px;">Cover (cards and sharing)</p><div data-type="coverPreview" style="width: 470px; max-width: 100%; height: 264px; background: url(&quot;' & encodeForHtmlAttribute(cover) & '&quot;) center / cover no-repeat;"></div></div>'
			& '</div>';
	}

	private string function renderHeroEditorFallbackHero(
		required array getPost
	) output="false" hint="The Hero editor's preview for a post with no picture, video, carousel or map (11-04, owner: a cover uploaded on a post with a scene showed nothing, and neither did the scene): the scene the post shows (moving hero or full scene) as a still, else its gradient, else its animation, else its cover. Used by enclosureImageEditor.cfm when it opens and by admin/loadPreview.cfm (previewId=3) when it redraws after a save." {
		var post = arguments.getPost[1];
		// A post's, or a Page Collection's (2026-12-09: its row carries OwnerType and OwnerId, Heroes.cfc getHeroRows).
		var heroOwner = application.blog.heroes.getOwner(post["OwnerType"] ?: "post", post["OwnerId"] ?: post["PostId"]);
		var still = application.blog.heroes.getOwnerSceneStill(heroOwner);
		var hero = "";
		var heading = "";
		// The scene comes first: on the post it takes the place of the gradient or animation.
		if (still.sceneId gt 0) {
			if (len(still.art)) {
				/* A moving hero's heading on it (11-04), placed and colored as the wizard set it, at the preview's size (the post page
				draws it about 1100px wide; this box is 470px). */
				if (still.isMovingHero) {
					hero = application.blog.heroes.getOwnerHeroParallax(heroOwner);
					if (len(hero.heading)) {
						heading = '<div style="position: absolute; left: 7%; right: 7%; ' & (hero.textPosition eq "bottom" ? "bottom: 10%;" : "top: 50%; transform: translateY(-50%);")
							& ' text-align: ' & hero.align & '; color: ' & (len(hero.color) ? hero.color : "##ffffff") & '; text-shadow: 0 1px 4px rgba(0,0,0,.7);'
							& (len(hero.font) ? ' font-family: &quot;' & encodeForHtmlAttribute(hero.font) & '&quot;, sans-serif;' : '')
							& ' font-size: ' & max(14, round((hero.fontSize ? hero.fontSize : 56) * 0.43)) & 'px; font-weight: bold; line-height: 1.1;">' & encodeForHtml(hero.heading) & '</div>';
					}
				}
				// Its layers stacked in one box, the same size as the animation preview below.
				return '<div data-type="movingHero" data-id="' & still.sceneId & '" style="position: relative; width: 470px; max-width: 100%; height: 264px; overflow: hidden;">'
					& reReplace(still.art, "<img ", '<img style="position: absolute; top: 0; left: 0; width: 100%; height: 100%; object-fit: cover;" ', "all") & heading & '</div>';
			}
			return '<div data-type="movingHero" data-id="' & still.sceneId & '" style="width: 470px; max-width: 100%; height: 264px; display: flex; align-items: center; justify-content: center; background: ##2b3540; color: ##ffffff;">'
				& encodeForHtml((still.isMovingHero ? "Moving hero: " : "Scene: ") & reReplace(still.name, "\s*\(.*\)$", "")) & '</div>';
		}
		if (len(post["HeroGradient"] ?: "")) {
			return renderHeroGradientHtml(post["HeroGradient"], post["HeroOverlayText"], post["HeroOverlayTextColor"], post["HeroOverlayFont"], post["HeroOverlayFontSize"]);
		}
		if (len(post["HeroAnimationEffect"] ?: "")) {
			// Keep the size in sync with heroAnimationEditor.cfm's own submit-handler iframe.
			return '<iframe data-type="animation" data-id="' & heroOwner.id & '" src="' & application.baseUrl & '/preview/heroAnimation.cfm?' & heroOwner.idName & '=' & heroOwner.id & '" width="470" height="260" style="border:0;" scrolling="no"></iframe>';
		}
		return "";
	}

	public string function getOverlayFontFaceStyle(
		required string fontName
	) output="false" hint="Returns a style tag with the @font-face rule for one hero overlay font, or an empty string for a web-safe font or a font with no file. 2026-10-09: the hero editors offer every self-hosted font, but a page only loads the fonts its theme uses (includes/templates/font.cfm), so most overlay picks rendered in the default font and looked like they had reverted. Carrying the rule with the hero's own HTML covers the post page, the cached homepage card and the editor's preview iframe alike." {
		var fontRows = "";
		var fontExtension = "";
		if (not len(arguments.fontName)) {
			return "";
		}
		fontRows = application.blog.themes.getFont(font=arguments.fontName);
		if (not isArray(fontRows) or not arrayLen(fontRows) or not len(fontRows[1]["FileName"])) {
			return "";
		}
		fontExtension = application.serverSupportsWoff2 ? "woff2" : "woff";
		return '<style>@font-face { font-family: "' & arguments.fontName & '"; src: url(' & application.baseUrl & '/assets/fonts/' & fontRows[1]["FileName"] & '.' & fontExtension & ') format("' & fontExtension & '"); font-display: swap; }</style>';
	}

	public string function renderCardByline(
		required struct post hint="A row from blog.cfc getPost: FullName, DisplayName, DatePosted, IsPage."
	) output="false" hint="The author and published date under a post card's title (2026-11-01, owner), the same on the card grid (renderKendoCardGrid.cfm), the home page cards (cardGridSection.cfm) and the Popular strip (popularPosts.cfm). Pages show no date, as on their own page. Empty when there is neither." {
		var fullName = arguments.post["FullName"] ?: "";
		var shownName = len(arguments.post["DisplayName"] ?: "") ? arguments.post["DisplayName"] : fullName;
		var posted = arguments.post["DatePosted"] ?: "";
		var isPage = isBoolean(arguments.post["IsPage"] ?: false) and (arguments.post["IsPage"] ?: false);
		var parts = [];
		// The author's picture in a small circle before "by" (2026-11-04, owner): only when the author has one; computers only (blogContentCss.cfm .authorPicture).
		var picture = trim(arguments.post["ProfilePicture"] ?: "");
		// A page has no byline at all (2026-11-07, owner): no author and no date, as on the page itself (blogContentHtml.cfm).
		if (isPage) { return ""; }
		if (len(fullName)) {
			/* With the author's picture, no "by" on computers (11-06, owner): the picture says who it is. Phones hide the picture, so
			they keep "by" (blogContentCss.cfm .authorBy). */
			/* A little bigger on the cards (11-07, owner: like Quora's), and a link: the blog owner's picture opens the Bio window
			(About, Bio; the same as the ?aboutMe URL argument), another author's goes to their posts, as their name does. */
			if (len(picture)) {
				if (not structKeyExists(request, "galaxieBlogOwnerName")) {
					try {
						local.owner = application.blog.users.getBlogOwner();
						request.galaxieBlogOwnerName = arrayLen(local.owner) ? (local.owner[1]["FullName"] ?: "") : "";
					} catch (any cfcatch) { request.galaxieBlogOwnerName = ""; }
				}
				local.pictureHref = len(request.galaxieBlogOwnerName) and fullName eq request.galaxieBlogOwnerName ? "javascript:createAboutWindow(2);" : application.blog.makeUserLink(fullName);
				local.pictureHtml = '<a href="' & encodeForHtmlAttribute(local.pictureHref) & '" class="authorPictureLink" title="' & encodeForHtmlAttribute(application.blog.t("author.about", {name: shownName})) & '"><img src="' & encodeForHtmlAttribute(picture) & '" alt="' & encodeForHtmlAttribute(shownName) & '" class="authorPicture authorPictureCard" width="32" height="32" loading="lazy"></a>';
			}
			arrayAppend(parts, '<a href="' & encodeForHtmlAttribute(application.blog.makeUserLink(fullName)) & '" class="k-content">' & encodeForHtml(shownName) & '</a>');
		}
		if (not isPage and isDate(posted)) {
			arrayAppend(parts, '<time datetime="' & dateFormat(posted, "yyyy-mm-dd") & '">' & application.blog.formatPageDate(posted, "long") & '</time>');
		}
		if (not arrayLen(parts)) { return ""; }
		/* With the picture (11-07, owner: "I would rather control the wrap"): the name and the date stacked beside it, two lines that
		fit the 32px picture, instead of one line that wrapped wherever the card ran out of room. Phones hide the picture, so there it is
		one line again: "by Name · date" (blogContentCss.cfm .cardBylineWithPicture). */
		if (len(fullName) and len(picture)) {
			return '<p class="cardByline cardBylineWithPicture" style="margin: 0 0 8px; font-size: 13px; opacity: .8;">' & local.pictureHtml
				& '<span class="cardBylineText"><span class="cardBylineName"><span class="authorBy">' & encodeForHtml(application.blog.t("cards.by")) & ' </span>' & parts[1] & '</span>'
				& (arrayLen(parts) gt 1 ? '<span class="cardBylineDot"> &middot; </span>' & parts[2] : '') & '</span></p>';
		}
		return '<p class="cardByline" style="margin: 0 0 8px; font-size: 13px; opacity: .8;">' & (len(fullName) ? encodeForHtml(application.blog.t("cards.by")) & ' ' : '') & arrayToList(parts, " &middot; ") & '</p>';
	}

	public string function renderCardFooter(
		required string bylineHtml
	) output="false" hint="The bottom of a post card (2026-11-19, owner, like the Ortus blog): a short line, then the author's picture with the name and the date under it. Takes renderCardByline's html; empty (a page, or no author and no date) gives nothing, and the card keeps its button." {
		if (not len(trim(arguments.bylineHtml))) { return ""; }
		return '<div class="cardFooter"><hr class="k-card-separator cardFooterLine" />' & arguments.bylineHtml & '</div>';
	}

	public string function cardClickAttributes(
		required string url
	) output="false" hint="The whole card opens the post (2026-11-19, owner): the attributes for a .k-card. A click on a link, a button, a video, a map or a carousel's controls inside the card still does its own thing." {
		if (not len(arguments.url)) { return ""; }
		return ' data-href="' & encodeForHtmlAttribute(arguments.url) & '" onclick="if (!event.target.closest(''a, button, input, select, textarea, label, iframe, video, .k-button, .swiper-button-next, .swiper-button-prev, .swiper-pagination'')) { window.location.href = this.getAttribute(''data-href''); }"';
	}

	public struct function renderCardMedia(
		required struct post hint="One row of a post listing (getPost): the media, map, carousel, gradient, cover and header columns.",
		boolean renderMediumCard="false",
		boolean showSidebar="false",
		boolean fullPicture="false" hint="true: the full picture rather than the thumbnail when there is no card-sized copy (the wider cards beside a sidebar).",
		struct cardEvent={} hint="The post's event (Events.cfc getCardEvents): with no picture of its own, the card shows the event's date tile.",
		string defaultImage="" hint="The picture when the no-picture setting gives none."
	) output="false" hint="What goes at the top of a post's card (2026-11-06, the hero pipeline): the same answer on the card grid (renderKendoCardGrid.cfm), the Popular strip (popularPosts.cfm) and the home page's All Blogs cards (curatedHomepageContentHtml.cfm). Which picture comes from Hero.cfc getHero; this only draws it. Returns { html (a video, map, carousel, gradient, event date tile or pool carousel, ready to insert), imageUrl (a picture for an img tag), suppressImage (NoImageFallbackMode 'none'), eventTile, hero }. Exactly one of html / imageUrl / suppressImage is set." {
		var p = arguments.post;
		var value = function (key) { return structKeyExists(p, key) and not isNull(p[key]) ? trim(toString(p[key])) : ""; };
		var hero = application.blog.getHeroes().getHero(p);
		var result = { "html": "", "imageUrl": "", "suppressImage": false, "eventTile": false, "hero": hero };
		var keywords = {};
		var videoUrl = "";
		var provider = "";
		var providerVideoId = "";
		var fallback = {};

		// A video, map or carousel card shows the media itself (Hero.cfc rule 5).
		if (hero.cardShowsMedia and hero.mediaKind eq "video" and hero.headerVideo) {
			// A video typed into the post's header (older posts): the smallest file, else YouTube, else Vimeo.
			keywords = application.blog.posts.getXmlKeywordStruct(value("PostHeader"));
			if (len(keywords.smallVideoSourceUrl)) { videoUrl = keywords.smallVideoSourceUrl;
			} else if (len(keywords.mediumVideoSourceUrl)) { videoUrl = keywords.mediumVideoSourceUrl;
			} else if (len(keywords.largeVideoSourceUrl)) { videoUrl = keywords.largeVideoSourceUrl;
			} else if (len(keywords.youTubeUrl)) { provider = "YouTube"; videoUrl = keywords.youTubeUrl;
			} else if (len(keywords.vimeoVideoId)) { provider = "Vimeo"; providerVideoId = keywords.vimeoVideoId;
			}
			if (len(videoUrl) or len(providerVideoId)) {
				result.html = renderEnclosureVideoPreview(postId = value("PostId"), mediaUrl = videoUrl, mediaId = "", provider = provider,
					providerVideoId = providerVideoId, posterUrl = keywords.videoPosterImageUrl, videoCaptionsUrl = keywords.videoCaptionsUrl,
					renderThumbnail = true, renderKCardMediaClass = true, renderMediumCard = arguments.renderMediumCard, showSidebar = arguments.showSidebar);
			}
		} else if (hero.cardShowsMedia and hero.mediaKind eq "video") {
			result.html = renderEnclosureVideoPreview(postId = value("PostId"), mediaUrl = hero.mediaUrl, mediaId = value("MediaId"), provider = "",
				providerVideoId = value("ProviderVideoId"), posterUrl = hero.videoCoverUrl, videoCaptionsUrl = value("MediaVideoVttFileUrl"),
				renderThumbnail = true, renderKCardMediaClass = true, renderMediumCard = arguments.renderMediumCard, showSidebar = arguments.showSidebar);
		} else if (hero.cardShowsMedia and hero.mediaKind eq "map") {
			result.html = renderMapPreview(value("EnclosureMapId"), true, true, arguments.renderMediumCard, arguments.showSidebar);
		} else if (hero.cardShowsMedia and hero.mediaKind eq "carousel") {
			result.html = renderCarousel(value("EnclosureCarouselId"), true);
		}
		if (len(result.html)) { return result; }

		/* A picture: the header's share picture, the hero picture or the cover (Hero.cfc). The card-sized copy when there is one
		(Image.cfc getCardImageUrl, 2026-10-31); a picture typed into the header can be on another site, so it is used as it is. */
		if (len(hero.cardPicture)) {
			result.imageUrl = (arguments.fullPicture and hero.cardPictureSource eq "heroPicture") ? hero.heroPictureUrl : hero.cardPicture;
			if (hero.cardPictureSource neq "header") {
				if (not structKeyExists(request, "galaxieImageObj")) { request.galaxieImageObj = createObject("component", application.imageComponentPath); }
				result.imageUrl = request.galaxieImageObj.getCardImageUrl(result.imageUrl);
			}
			return result;
		}

		// No picture. The gradient the author picked.
		if (hero.mediaKind eq "gradient") {
			result.html = renderHeroGradientHtml(heroGradient = value("HeroGradient"), heroOverlayText = value("HeroOverlayText"), heroOverlayTextColor = value("HeroOverlayTextColor"),
				heroOverlayFont = value("HeroOverlayFont"), heroOverlayFontSize = value("HeroOverlayFontSize"), cardMode = true);
			return result;
		}
		// An event: its date tile (2026-10-16).
		if (not structIsEmpty(arguments.cardEvent) and structKeyExists(application, "events")) {
			result.html = application.events.renderDateTileHtml(arguments.cardEvent);
			result.eventTile = true;
			return result;
		}
		// The no-picture setting (BlogOption NoImageFallbackMode).
		fallback = getHeroFallbackHtml(postId = val(value("PostId")), cardMode = true);
		if (fallback.isHtml) {
			result.html = fallback.content;
		} else if (fallback.suppressImage) {
			result.suppressImage = true;
		} else if (len(fallback.content)) {
			result.imageUrl = fallback.content;
		} else {
			result.imageUrl = arguments.defaultImage;
		}
		return result;
	}

	public string function renderHeroGradientHtml(
		required string heroGradient,
		string heroOverlayText="",
		string heroOverlayTextColor="",
		string heroOverlayFont="" hint="A font NAME matching a Font.FontName value (see application.blog.themes.getThemeFonts()), not a file path - 2026-10-01. Empty is fine and falls through to whatever font-family the surrounding CSS already specifies, same as every post before this existed.",
		string heroOverlayFontSize="" hint="Pixel size, digits only (eg. '26') - 2026-10-03. Empty keeps the original fixed 16px every post before this existed already rendered at, so no pre-existing post changes size just from this argument existing.",
		string heroOverlaySubText="" hint="5.0: the second line under the heading.",
		string heroOverlayFontSizePhone="" hint="5.0: the heading size on phones, digits only; empty scales the heading down.",
		string heroOverlayShadow="" hint="5.0: none, soft, strong or glow; empty for no shadow, as before.",
		string heroOverlayShadowColor="",
		string heroOverlayGlowColor="" hint="5.0: the glow's color; empty for none.",
		string heroOverlayGlowOpacity="",
		string heroOverlayGlowSoftness="",
		boolean cardMode="false" hint="Pass true from the three public card-grid templates, whose own .k-card container already bounds width reliably (unlike postDetail.cfm's admin <td>) - sizes to match those cards' real image class (width:100%, height:150px, padding-bottom:5px, no internal padding) instead of the admin thumbnail's fixed 235x130.",
		boolean allowMotion="true" hint="11-02: false keeps a moving gradient still (the blog roll and listings); it moves on the post's own page, like the animations.",
		boolean fullSize="false" hint="2026-10-09: the hero on the post's own page. Until this existed the post page used the 235x130 admin-thumbnail box below, so a gradient hero never got bigger than a thumbnail. Full width, in the same 1200x630 shape as the generated hero art, capped at the animated hero's 564px height."
	) output="false" hint="Renders a Post/PageCollection's explicitly-picked HeroGradient as ready-to-insert HTML - single
			point of truth used by renderMediaPreview()/renderEnclosure() below AND the three card-view templates
			(renderKendoCardGrid.cfm/popularPosts.cfm/curatedHomepageContentHtml.cfm), which previously each built
			their own copy of this HTML inline. Two genuinely different contexts need two genuinely different
			sizing strategies, not one box forced to fit both: the admin post-detail thumbnail (postDetail.cfm)
			sits in a <td> that does NOT reliably bound its content (a responsive width:100%/max-width/margin:auto
			attempt measurably rendered as a literal 1200x130 box, ~150px offset from the left margin, per the
			user's own live DevTools inspection) - renderEnclosureVideoPreview()'s own established admin-thumbnail
			video size (235x130, the renderThumbnail=true/non-medium-card case) sidesteps that by hardcoding a
			plain pixel size with no centering at all, so cardMode=false matches that exactly. The public card
			grids are the opposite: their .k-card/.k-card-deck containers already reliably bound their own width
			(confirmed live - the real fallback <img> in each of the three templates use the width:100%/height:150px/
			object-fit:cover/.k-card-image, .k-card-scroll-image, or .k-card-media CSS classes, relying on the
			card to do the constraining), so cardMode=true fills 100% of that already-bound card instead of
			hardcoding 235px, and matches those same images' height:150px/padding-bottom:5px/no internal padding -
			the earlier flat 235x130-everywhere version was visibly a 'little bit off' next to real image cards
			for exactly this reason (20px short, missing the bottom gap before the card title, unwanted inner
			padding real images don't have)." {

		var html = '';
		/* Gradient motion (11-02, owner): saved at the end of the gradient as a CSS comment (see getGradientMotion). The cards stay
		still; the post's own hero and the admin previews move. With motion, the gradient is drawn on a layer behind the text (z-index
		-1 inside the box's own stacking context), so the color shift and the breathing don't touch the text; blogContentCss.cfm has
		the keyframes, and visitors who asked their device for less motion get it still. */
		var motion = getGradientMotion(arguments.heroGradient);
		var motionLayer = "";
		arguments.heroGradient = getGradientCss(arguments.heroGradient);
		if (len(motion.motion) and arguments.allowMotion and not arguments.cardMode) {
			if (not structKeyExists(request, "galaxieGradientMotionCss")) {
				request.galaxieGradientMotionCss = true;
				motionLayer = getGradientMotionCss();
			}
			motionLayer = motionLayer & '<div class="galaxieGradientMotion galaxieGradient-' & motion.motion & (len(motion.speed) ? ' galaxieGradient-' & motion.speed : '') & '" style="background:' & arguments.heroGradient & ';" aria-hidden="true"></div>';
		}
		if (arguments.fullSize) {
			html = '<div style="width:100%;aspect-ratio:1200/630;max-height:564px;overflow:hidden;background:' & (len(motionLayer) ? 'none;position:relative;isolation:isolate' : arguments.heroGradient) & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;padding:10px;">' & motionLayer;
		} else if (arguments.cardMode) {
			/* Same box as the card images (.k-card-image / .k-card-scroll-image in blogContentCss.cfm): 3:2, at most
			210px tall (2026-10-09 - was a fixed 150px, so gradient cards sat shorter than the picture cards beside
			them). The 5px gap below is a margin, not padding, so the gradient doesn't paint into it. */
			html = '<div style="width:100%;aspect-ratio:3/2;max-height:210px;overflow:hidden;background:' & arguments.heroGradient & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;margin-bottom:5px;">';
		} else {
			html = '<div data-type="gradient" style="width:235px;height:130px;overflow:hidden;background:' & (len(motionLayer) ? 'none;position:relative;isolation:isolate' : arguments.heroGradient) & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;padding:10px;">' & motionLayer;
		}
		if (len(arguments.heroOverlayText)) {
			/* 2026-10-01: font-family value uses single quotes, not double - this whole <span> is itself
			inside a double-quoted style="..." attribute, so a double-quoted font name broke out of that
			attribute early (confirmed live: the browser silently truncated the style and turned the rest of the
			font name into bogus extra HTML attributes on the span). Single quotes are valid CSS and don't
			conflict with the outer double-quoted attribute. 5.0: built by getHeroTextHtml, with the second line,
			the shadow and the phone size. */
			html = html & getHeroTextHtml(text = arguments.heroOverlayText, subText = arguments.heroOverlaySubText, color = arguments.heroOverlayTextColor,
				font = arguments.heroOverlayFont, size = arguments.heroOverlayFontSize, sizePhone = arguments.heroOverlayFontSizePhone,
				shadow = arguments.heroOverlayShadow, shadowColor = arguments.heroOverlayShadowColor,
				glowColor = arguments.heroOverlayGlowColor, glowOpacity = arguments.heroOverlayGlowOpacity, glowSoftness = arguments.heroOverlayGlowSoftness);
		}
		html = html & '</div>';
		return html;
	}

	// Gradient motion (11-02): the gradient editor adds " /* galaxieMotion: drift slow */" to the end of the gradient. A CSS comment,
	// so every place that only paints the gradient (cards, the scene engine, the Hero text window) keeps working without knowing
	// about it, and no database change was needed. Motions: drift, shift, breathe; speeds: slow, fast (empty is normal).
	public struct function getGradientMotion(
		required string heroGradient
	) output="false" hint="The motion saved with a gradient: { motion, speed }, both empty when it has none." {
		var found = reFindNoCase("/\*\s*galaxieMotion:\s*(drift|shift|breathe)(\s+(slow|fast))?\s*\*/", arguments.heroGradient, 1, true);
		var result = { "motion": "", "speed": "" };
		if (found.pos[1] gt 0) {
			result.motion = lCase(mid(arguments.heroGradient, found.pos[2], found.len[2]));
			if (arrayLen(found.pos) gte 4 and found.pos[4] gt 0) {
				result.speed = lCase(mid(arguments.heroGradient, found.pos[4], found.len[4]));
			}
		}
		return result;
	}

	// The motion CSS, written by the renderer with the first moving gradient of a request (not in blogContentCss.cfm, so an update
	// doesn't depend on that shared file - 11-02). The gradient on its own layer behind the text, larger than the box so drifting never
	// shows an edge. Plain CSS, nothing to download; still for visitors who asked their device for less motion. The drift starts where
	// the gradient is drawn still, centered (11-06, owner: it jumped when the page loaded, starting 12% off to one side).
	public string function getGradientMotionCss() output="false" hint="The style block for moving gradients (the gradient editor's preview uses it too)." {
		return '<style>.galaxieGradientMotion { position: absolute; inset: -30%; z-index: -1; will-change: transform; } .galaxieGradient-drift { animation: galaxieGradientDrift 16s ease-in-out infinite alternate; } .galaxieGradient-shift { inset: 0; animation: galaxieGradientShift 20s linear infinite; } .galaxieGradient-breathe { inset: 0; animation: galaxieGradientBreathe 6s ease-in-out infinite alternate; } .galaxieGradient-drift.galaxieGradient-slow { animation-duration: 28s; } .galaxieGradient-drift.galaxieGradient-fast { animation-duration: 8s; } .galaxieGradient-shift.galaxieGradient-slow { animation-duration: 36s; } .galaxieGradient-shift.galaxieGradient-fast { animation-duration: 9s; } .galaxieGradient-breathe.galaxieGradient-slow { animation-duration: 10s; } .galaxieGradient-breathe.galaxieGradient-fast { animation-duration: 3s; } @keyframes galaxieGradientDrift { 0% { transform: translate(0, 0) rotate(0deg); } 35% { transform: translate(-12%, -8%) rotate(-1deg); } 70% { transform: translate(10%, 6%) rotate(4deg); } 100% { transform: translate(-6%, 10%) rotate(-3deg); } } @keyframes galaxieGradientShift { from { filter: hue-rotate(0deg); } to { filter: hue-rotate(360deg); } } @keyframes galaxieGradientBreathe { from { transform: scale(1); filter: brightness(.92); } to { transform: scale(1.12); filter: brightness(1.08); } } @media (prefers-reduced-motion: reduce) { .galaxieGradientMotion { animation: none !important; } }</style>';
	}

	public string function renderMovingPictureHtml(
		required string pictureUrl,
		required string motion,
		string speed=""
	) output="false" hint="A picture (the generated hero art) on a moving layer, in the hero's own box: the post's own page only." {
		var html = '<div class="entryImage galaxieMovingPicture" style="position:relative;overflow:hidden;isolation:isolate;width:100%;aspect-ratio:1200/630;max-height:564px;">';
		if (not structKeyExists(request, "galaxieGradientMotionCss")) {
			request.galaxieGradientMotionCss = true;
			html = html & getGradientMotionCss();
		}
		var background = "url(" & chr(39) & encodeForCss(arguments.pictureUrl) & chr(39) & ") center / cover no-repeat";
		return html & '<div class="galaxieGradientMotion galaxieGradient-' & arguments.motion & (listFind("slow,fast", arguments.speed) ? ' galaxieGradient-' & arguments.speed : '')
			& '" style="background:' & background & ';" aria-hidden="true"></div></div>';
	}

	public string function getGradientCss(
		required string heroGradient
	) output="false" hint="The gradient without its motion comment." {
		return trim(reReplaceNoCase(arguments.heroGradient, "\s*/\*\s*galaxieMotion:[^*]*\*/", "", "all"));
	}

	public string function renderPageCollectionHero(
		required numeric pageCollectionId,
		boolean cardMode="false" hint="True for the collection cards, false for the full-width hero at the top of the collection's own page.",
		boolean showSidebar="false" hint="Only used in card mode - picks the card size of the map/video thumbnails, same as the post cards."
	) output="false" hint="Renders a Page Collection's hero for the public pages (the collection's own page and the collection cards). On the collection's own page (2026-12-09) it is drawn the way a post's is: its moving hero or scene, else renderEnclosure() with the collection's hero row (picture with hero text, video, carousel, map, gradient, animation, cover, and the hero style), without the post-only event, booking and blog fallback. On a card: carousel, map, video or gradient, else its cover when the hero is a scene or an animation. Returns an empty string when the hero is a plain picture on a card (the card template draws HeroImageUrl itself) or there is no hero at all." {
		var heroData = application.blog.pageCollections.getPageCollectionByPageCollectionId(arguments.pageCollectionId);
		var heroRow = {};
		var heroHtml = "";
		var key = "";
		if (not arrayLen(heroData)) {
			return "";
		}
		/* A plain, case-insensitive struct copy of the HQL row (a java.util.HashMap is case-sensitive, and renderEnclosure reads
		enclosureCarouselId in lower case), with the keys a collection's row doesn't carry. */
		for (key in heroData[1]) {
			heroRow[key] = heroData[1][key] ?: "";
		}
		for (key in ["MediaId","MediaUrl","MediaPath","MediaType","MimeType","ProviderVideoId","MediaVideoCoverUrl","MediaVideoVttFileUrl","EnclosureMapId","EnclosureMapCount","EnclosureMapIdList","EnclosureCarouselId","HeroGradient","HeroOverlayText","HeroOverlayTextColor","HeroOverlayFont","HeroOverlayFontSize","HeroAnimationEffect","HeroAnimationOptions","HeroCoverImageUrl","HeroStyle","HeroScene"]) {
			if (not structKeyExists(heroRow, key)) {
				heroRow[key] = "";
			}
		}
		// renderEnclosure names an animation's element and seeds its stand-in picture with the row's PostId, which a collection's row hasn't:
		// the collection's id (found in the hero-editors test, 2026-12-09: an animation threw 'The POSTID argument ... is not of type numeric').
		heroRow["PostId"] = arguments.pageCollectionId;
		if (len(heroRow.EnclosureMapId) and not len(heroRow.EnclosureMapIdList)) {
			heroRow.EnclosureMapIdList = heroRow.EnclosureMapId;
			heroRow.EnclosureMapCount = 1;
		}

		if (not arguments.cardMode) {
			// Its moving hero or scene first, as on a post's page (the <galaxieScene> directive there).
			if (len(heroRow.HeroScene)) {
				heroHtml = this.renderScene(heroRow.HeroScene, arguments.pageCollectionId);
				if (len(heroHtml)) {
					return heroHtml;
				}
			}
			return this.renderEnclosure(kendoTheme = application.blog.themes.getSelectedKendoTheme(), getPost = [heroRow], currentRow = 1, isSinglePostPage = true, useBlogFallback = false);
		}

		// Card mode
		if (len(heroRow.EnclosureCarouselId)) {
			heroHtml = this.renderCarousel(heroRow.EnclosureCarouselId, true);
		} else if (len(heroRow.EnclosureMapId)) {
			// renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar) - same call as popularPosts.cfm's map cards.
			heroHtml = this.renderMapPreview(heroRow.EnclosureMapId, true, true, false, arguments.showSidebar);
		} else if (left(heroRow.MediaType, 5) eq 'Video' and len(heroRow.MediaUrl)) {
			heroHtml = this.renderEnclosureVideoPreview(postId="", pageCollectionId=arguments.pageCollectionId, mediaUrl=heroRow.MediaUrl, mediaId=heroRow.MediaId, providerVideoId=heroRow.ProviderVideoId, posterUrl=heroRow.MediaVideoCoverUrl, videoCaptionsUrl=heroRow.MediaVideoVttFileUrl, renderThumbnail=true, renderKCardMediaClass=true, showSidebar=arguments.showSidebar);
		} else if (len(heroRow.MediaUrl)) {
			// A plain picture: the card template draws it (HeroImageUrl, kept in step by Media.cfc).
			heroHtml = "";
		} else if (len(heroRow.HeroGradient)) {
			heroHtml = this.renderHeroGradientHtml(heroGradient=heroRow.HeroGradient, heroOverlayText=heroRow.HeroOverlayText, heroOverlayTextColor=heroRow.HeroOverlayTextColor, cardMode=true);
		} else if (len(heroRow.HeroCoverImageUrl)) {
			// A moving hero, scene or animation can't play on a card: its cover stands in, as on a post's card.
			heroHtml = '<a href="' & encodeForHtmlAttribute(application.blog.makeCollectionLink(arguments.pageCollectionId)) & '"><div class="img-hover-zoom img-hover-brightzoom"><img class="k-card-image" data-type="image" src="' & encodeForHtmlAttribute(heroRow.HeroCoverImageUrl) & '" alt=""></div></a>';
		}
		return heroHtml;
	}

	public string function renderHeroAnimationHtml(
		required numeric postId,
		required string animationEffect,
		struct animationOptions=structNew(),
		string heroOverlayText="",
		string heroOverlayTextColor="",
		string heroOverlayFont="",
		string heroOverlayFontSize="" hint="Pixel size, digits only - 2026-10-03, same empty-keeps-the-original-16px convention as renderHeroGradientHtml()'s own argument.",
		string heroOverlaySubText="" hint="5.0: the second line under the heading.",
		string heroOverlayFontSizePhone="" hint="5.0: the heading size on phones, digits only; empty scales the heading down.",
		string heroOverlayShadow="" hint="5.0: none, soft, strong or glow; empty for no shadow, as before.",
		string heroOverlayShadowColor="",
		string heroOverlayGlowColor="" hint="5.0: the glow's color; empty for none.",
		string heroOverlayGlowOpacity="",
		string heroOverlayGlowSoftness="",
		boolean cardMode="false"
	) output="false" hint="Renders a Post's explicitly-picked (or postId-seeded default) animation effect as a placeholder
			div for the page-level init script (galaxieLoader.heroAnimationEngine(), see head.cfm) to turn into a
			live canvas - no inline <script> here, since this only ever needs to exist once per page (single
			post, desktop, never a card/grid context - see renderEnclosure()/getHeroFallbackHtml()'s
			isSinglePostPage gating). Fails closed to the same generated CSS/SVG art 'generated' mode uses if ever
			called with cardMode=true (a call-site mistake, since nothing should ever pass that) - defense in
			depth against a future caller forgetting to gate, rather than trusting every call site forever.
			2026-10-01: optional overlay text/color/font renders as a sibling <span> inside the same wrapper div,
			absolutely positioned and centered with a z-index above wherever VANTA.{effect}() later injects its
			own canvas (that canvas doesn't exist yet when this HTML renders - it's created afterward by the
			page-level init script; VANTA is the actual Vanta.js library's own global namespace, out of scope for
			this rename) - mirrors renderHeroGradientHtml()'s span styling for visual consistency between the two
			hero types. .entryAnimation needs position:relative for this to center correctly (see
			blogContentCss.cfm). 2026-10-03: renamed from renderHeroVantaHtml/vantaEffect/vantaOptions/
			.entryVanta while still dev-only/unmigrated." {

		var overlaySpan = '';

		if (arguments.cardMode) {
			return '<div class="entryImage"><img data-type="image" src="' & ImageObj.generateHeroArt(arguments.postId) & '" alt=""></div>';
		}

		if (len(arguments.heroOverlayText)) {
			/* 2026-10-01: single quotes around the font name, same fix/reasoning as renderHeroGradientHtml()'s
			identical span - see that function's own comment. 5.0: built by getHeroTextHtml. */
			overlaySpan = getHeroTextHtml(text = arguments.heroOverlayText, subText = arguments.heroOverlaySubText, color = arguments.heroOverlayTextColor,
				font = arguments.heroOverlayFont, size = arguments.heroOverlayFontSize, sizePhone = arguments.heroOverlayFontSizePhone,
				shadow = arguments.heroOverlayShadow, shadowColor = arguments.heroOverlayShadowColor,
				glowColor = arguments.heroOverlayGlowColor, glowOpacity = arguments.heroOverlayGlowOpacity, glowSoftness = arguments.heroOverlayGlowSoftness, positioned = true);
		}

		return '<div class="entryAnimation" id="animation-' & arguments.postId & '" data-animation-effect="' & arguments.animationEffect & '" data-animation-options="' & encodeForHtmlAttribute(serializeJson(arguments.animationOptions)) & '">' & overlaySpan & '</div>';
	}

	public struct function getHeroFallbackHtml(
		required numeric postId,
		boolean cardMode="false" hint="Pass true from card/grid contexts (renderKendoCardGrid.cfm, popularPosts.cfm) so 'pool' mode renders a small card-sized carousel via renderCarousel's own card flag, same as a post's own enclosure carousel already does in those templates.",
		boolean allowHtml="true" hint="Pass false from a caller whose markup only has room for a plain image URL (eg. cardGridSection.cfm's {imageUrl} struct shape, used by the homepage's All Blogs/Featured Pages/Collections sections) - 'pool' mode is skipped entirely and falls straight to 'generated' instead of ever returning isHtml=true, since there's nowhere for a rendered carousel widget to go in that markup.",
		boolean isSinglePostPage="false" hint="Pass true only from renderEnclosure() when its own isSinglePostPage argument is true (getPageMode() eq 'post', checked by the caller since a CFC can't see that page-scoped UDF directly) - gates 'animation' mode's live default (BlogOption.AnimationEffect) to a post's own single-post page, same reasoning as the cardMode/allowHtml gates. Card/grid callers never pass this - default false is correct for them."
	) output="false" hint="Central dispatcher for what fills the hero/thumbnail area when a post has no enclosure image, reading BlogOption.NoImageFallbackMode. Returns a struct {isHtml, content, suppressImage} rather than a plain string, because the modes are genuinely different shapes: 'generic' and 'generated' are just an image URL (content), 'pool' is either a plain image URL (HeroPoolDisplayMode='single') or a whole rendered carousel widget (isHtml=true, content is ready-to-insert HTML, HeroPoolDisplayMode='carousel'), and 'none' means the caller should render no image element at all (suppressImage=true) - distinct from 'generic' also returning empty content, where the caller is expected to fall back to its own existing noImage.jpg-style literal instead. A caller that only ever wants a URL for its own <img> tag checks isHtml first, then suppressImage, before falling back to its own default on plain empty content." {

		var fallbackMode = application.BlogOptionDbObj.getNoImageFallbackMode();
		var animationDefault = "";
		var animationSiteEffect = application.BlogOptionDbObj.getAnimationEffect();
		var animationSiteOptions = application.BlogOptionDbObj.getAnimationOptions();
		var poolCarouselId = "";
		var getPoolItems = "";
		var poolDisplayMode = "";
		var selectedIndex = 1;
		var imageCount = 1;
		var startIndex = 0;
		var i = 0;
		var selectedItemIds = "";
		var carouselHtml = "";

		if (fallbackMode eq "none") {
			return {isHtml: false, content: "", suppressImage: true};
		}

		if (fallbackMode eq "pool") {
			poolCarouselId = application.blog.media.getHeroImagePoolCarouselId();
			if (len(poolCarouselId)) {
				getPoolItems = application.blog.media.getCarousel(poolCarouselId);
			}
			if (len(poolCarouselId) and arrayLen(getPoolItems)) {
				poolDisplayMode = application.BlogOptionDbObj.getHeroPoolDisplayMode();
				if (poolDisplayMode eq "single") {
					/* One deterministically-picked image, no carousel/Swiper machinery at all - just a plain URL,
					so unlike 'carousel' below this works regardless of allowHtml (there's no widget to skip). */
					selectedIndex = (arguments.postId mod arrayLen(getPoolItems)) + 1;
					return {isHtml: false, content: getPoolItems[selectedIndex]["MediaUrl"], suppressImage: false};
				} else if (arguments.allowHtml) {
					// Deterministic pick off arguments.postId - never random - so the same post always shows the same images and reloading the page doesn't visibly shuffle them. Walks forward from a postId-seeded start index, wrapping around, so it still works when the pool has fewer images than HeroCarouselImageCount asks for.
					imageCount = min(application.BlogOptionDbObj.getHeroCarouselImageCount(), arrayLen(getPoolItems));
					startIndex = arguments.postId mod arrayLen(getPoolItems);
					for (i = 1; i <= imageCount; i++) {
						selectedItemIds = listAppend(selectedItemIds, getPoolItems[((startIndex + i - 1) mod arrayLen(getPoolItems)) + 1]["CarouselItemId"]);
					}
					carouselHtml = this.renderCarousel(carouselId=poolCarouselId, card=arguments.cardMode, itemIdList=selectedItemIds);
					return {isHtml: true, content: carouselHtml, suppressImage: false};
				}
			}
			// No pool created yet, it has no items, or 'carousel' mode with a caller that can't render a widget (allowHtml=false) - fall through to 'generated' rather than silently showing nothing. This must run regardless of allowHtml, unlike the carousel attempt above.
			fallbackMode = "generated";
		}

		if (fallbackMode eq "animation") {
			/* A live WebGL/canvas render loop is too expensive to ever show more than one at a time, so this
			only ever renders live on a post's own single-post page - every other context (card/grid, mobile, a
			caller that can't render a widget) falls through to 'generated' instead, same idiom the empty-pool
			case above uses. 2026-10-03: renamed from 'vanta' while still dev-only/unmigrated. */
			if (arguments.cardMode or session.isMobile or not arguments.allowHtml or not arguments.isSinglePostPage) {
				fallbackMode = "generated";
			} else {
				/* Site-wide admin-picked default (BlogOption.AnimationEffect) if one's been configured, else
				fall back to a deterministic postId-seeded pick (Image.cfc's generateAnimationDefault) - same
				two-tier "explicit choice, else deterministic" relationship 'pool'/'generated' already have with
				each other, just within this one mode instead of across two modes. Validated against the current
				supported list (not just "non-blank") so a stale saved pick from a since-dropped effect (eg.
				TOPOLOGY, see heroAnimationEditor.cfm's header comment) falls back to the deterministic pick
				instead of trying to render something known-broken. */
				if (len(animationSiteEffect) and listFindNoCase("WAVES,NET,RINGS,CLOUDS,BIRDS,FOG,CLOUDS2,GLOBE", animationSiteEffect)) {
					animationDefault = {effect: animationSiteEffect, options: (len(animationSiteOptions) ? deserializeJson(animationSiteOptions) : structNew())};
				} else {
					animationDefault = ImageObj.generateAnimationDefault(arguments.postId);
				}
				return {isHtml: true, content: this.renderHeroAnimationHtml(postId=arguments.postId, animationEffect=animationDefault.effect, animationOptions=animationDefault.options, cardMode=arguments.cardMode), suppressImage: false};
			}
		}

		if (fallbackMode eq "generated") {
			/* Motion (11-03, owner): Blog Options can make the generated picture move on the post's own page, the same motions as a
			gradient hero (getGradientMotionCss). The cards and listings keep the still picture. */
			var artMotion = structKeyExists(application, "events") ? application.events.getSetting(0, "fallbackArtMotion", "") : "";
			var artSpeed = structKeyExists(application, "events") ? application.events.getSetting(0, "fallbackArtSpeed", "") : "";
			if (listFind("drift,shift,breathe", artMotion) and arguments.isSinglePostPage and arguments.allowHtml and not arguments.cardMode) {
				return {isHtml: true, content: renderMovingPictureHtml(ImageObj.generateHeroArt(arguments.postId), artMotion, artSpeed), suppressImage: false};
			}
			return {isHtml: false, content: ImageObj.generateHeroArt(arguments.postId), suppressImage: false};
		}

		// 'generic' - each call site keeps its own existing noImage.jpg literal (or, for the single-post hero, its existing empty-means-nothing behavior).
		return {isHtml: false, content: "", suppressImage: false};

	}
					
	public string function renderImageGalleryPreview(
		required string galleryId,
		required numeric numImages,
		boolean darkTheme="false"
	) output="false" hint="Renders a gallery preview within an iframe. This is used in the tinymce editor." {
			
		param name="width" default="750";
			
		// Set the height based upon the number of images.
		baseHeight = 150;
		if (numImages lte 3) {
			height = baseHeight;
		} else if (numImages gt 3 and numImages lte 6) {
			height = (baseHeight * 2);
		} else if (numImages gt 6 and numImages lte 9) {
			height = (baseHeight * 3);
		} else if (numImages gt 9 and numImages lte 12) {
			height = (baseHeight * 4);
		}
			
		// Create a custom tag and iframe
		galleryHtmlStr = '<div data-type="gallery" data-id="' & arguments.galleryId & '" onDblClick="createAdminInterfaceWindow(14,' & galleryId & ')">';
		galleryHtmlStr = galleryHtmlStr & '<iframe title="gallery" data-type="gallery" data-id="#arguments.galleryId#" src="#application.baseUrl#/preview/gallery.cfm?galleryId=' & arguments.galleryId & '&darkTheme=' & arguments.darkTheme;
		galleryHtmlStr = galleryHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe></div';
			
		return galleryHtmlStr;
	
	}
			
	public string function renderEnclosureVideo(
		required any getPost,
		any currentRow="1" hint="What row of the query to you want extracted? This is needed as the blog may have many rows. Specify 1 if there is only 1 row, otherwise, put in the current row that you want inspected. The default value is 1."
	) output="false" hint="Renders the enclosure video at the top of a post" {
			
		// Preset and populate the data
		// Set everything to null
		mediaId = '';
		mediaUrl = '';
		mediaPath = '';
		mediaType = '';
		// Optional video stuff
		providerVideoId = '';
		mediaVideoCoverUrl = '';
		mediaVideoVttFileUrl = '';
			
		// Populate the vars from the db
		mediaId = getPost[currentRow]["MediaId"];
		mediaUrl = getPost[currentRow]["MediaUrl"];
		mediaPath = getPost[currentRow]["MediaPath"];
		if (not len(mediaUrl)) {
			// We are only getting the path and not the entire URL
			mediaUrl = application.blog.media.getEnclosureUrlFromMediaPath(mediaPath, true);
		}
		mediaType = getPost[currentRow]["MediaType"];
		// Optional video stuff
		providerVideoId = getPost[currentRow]["ProviderVideoId"];
		mediaVideoCoverUrl = getPost[currentRow]["MediaVideoCoverUrl"];
		mediaVideoVttFileUrl = getPost[currentRow]["MediaVideoVttFileUrl"];
			
		// Debugging: &lt;cfoutput>currentRow: #currentRow# mediaId: #mediaId# mediaUrl: #mediaUrl#&lt;/cfoutput>
		if (mediaType eq 'Video - Vimeo URL') {
			
			savecontent variable="videoHtml" {
				writeOutput('
				
				<script type="' & application.blog.getScriptTypeString() & '">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer' & mediaId & 'Options = {
					  // Autoplay when in post mode. don''t  autoplay in blog mode.
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					   controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer' & mediaId & ' = new Plyr(''' & chr(35) & 'mediaplayer' & mediaId & ''', mediaplayer' & mediaId & 'Options);
					});
				</script>
				<div class="k-content wide">
					<br/>
					<div id="mediaplayer' & mediaId & '" data-plyr-provider="vimeo" data-plyr-embed-id="' & providerVideoId & '" class="mediaPlayer lazy"></div>
				</div>
				
			');
			}
			
		} else if (mediaType eq 'Video - YouTube URL') {
			
			savecontent variable="videoHtml" {
				writeOutput('
				
				<script type="' & application.blog.getScriptTypeString() & '">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer' & mediaId & 'Options = {
					  // Autoplay when in post mode. don''t  autoplay in blog mode.
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer' & mediaId & ' = new Plyr(''' & chr(35) & 'mediaplayer' & mediaId & ''', mediaplayer' & mediaId & 'Options);
					});
				</script>
				<div class="k-content wide">
					<br/>
					<div id="mediaplayer' & mediaId & '" data-plyr-embed-id="' & providerVideoId & '" data-plyr-provider="youtube" class="mediaPlayer lazy"></div>
				</div>
				
			');
			}
			
		} else {
			
			savecontent variable="videoHtml" {
				writeOutput('
				
				<script type="' & application.blog.getScriptTypeString() & '">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer' & mediaId & 'Options = {
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer' & mediaId & ' = new Plyr(''' & chr(35) & 'mediaplayer' & mediaId & ''', mediaplayer' & mediaId & 'Options);
					});
				</script>
				<div id="mediaPlayer' & mediaId & '" class="mediaPlayer">
					<video
						controls
						crossorigin
						playsinline
						');
				if (mediaVideoCoverUrl neq '') {
					writeOutput('poster="' & mediaVideoCoverUrl & '"');
				}
				writeOutput('
						id="mediaPlayer' & mediaId & '"
						preload="metadata"
						class="lazy">
						<!-- Video files -->
						<source
							src="' & mediaUrl & '"
							type="video/mp4"
							/>
						');
				if (mediaVideoVttFileUrl neq "") {
					writeOutput('
						<!-- Caption files -->
						<track
							kind="captions"
							label="English"
							srclang="en"
							src="' & mediaVideoVttFileUrl & '"
							default
						/>
						');
				}
				writeOutput('
						<!-- Fallback for browsers that don''t  support the <video> element -->
						<a href="' & mediaUrl & '" download>Download</a>
					</video>
				</div>
				
			');
			}
			
		}
			
		return videoHtml;
	}
					
	public string function renderEnclosureVideoPreview(
		required string postId hint="Pass '' when this is a Page Collection's hero instead - pageCollectionId is used in that case.",
		string pageCollectionId="" hint="Set only when this video is a Page Collection's hero enclosure instead of a Post's - see galaxiePlayer.cfm, which needs one or the other to authorize the request.",
		required string mediaUrl,
		// Optional args
		string mediaId,
		string provider="",
		string providerVideoId="",
		string posterUrl="",
		string videoCaptionsUrl="",
		boolean renderThumbnail="false",
		boolean renderKCardMediaClass="false",
		boolean renderMediumCard="false",
		boolean showSidebar="false" hint="determines the class of the thumbnail presentation"
	) output="false" hint="Renders the enclosure video at the top of a post, or (via pageCollectionId) a Page Collection's hero." {
		
			
		// Set a shorter kCard var for the URL. We don't want to pass in renderKCardMediaClass in the URL
		if (arguments.renderKCardMediaClass) {
			kcard = true;
		} else {
			kcard = false;
		}
			
		// Set the default iframe dimensions
		if (arguments.renderThumbnail) {
			if (arguments.renderMediumCard) {
				width = "615";
				height = "380"; // Corresponds to the k-card-media css declaration
			} else {
				width = "235";
				height = "130";
			}
		} else {
			width = "750";
			height = "432";
		}
				
		// When the sidebar is shown, we want to use the k-card-scroll-image for the popular posts at the top of the page. Otherwise, use the k-card-media class since all of the card sizes will be the same for both popular and the main posts.
		if (arguments.renderMediumCard) { /* Changed from  &lt;cfif arguments.showSidebar and not arguments.renderMediumCard> */ 
			kCardVideoClass = "k-card-media";
		} else {
			kCardVideoClass = "k-card-scroll-image";
		}
			
		// Note: we will not have an extension that we can read on an external URL
		if (len(arguments.pageCollectionId)) {
			playerIdParam = 'pageCollectionId=' & arguments.pageCollectionId;
			dataId = arguments.pageCollectionId;
		} else {
			playerIdParam = 'postId=' & arguments.postId;
			dataId = arguments.postId;
		}
		mediaHtmlStr = '<iframe title="media player" data-type="video" data-id="#dataId#" src="#application.baseUrl#/galaxiePlayer.cfm?' & playerIdParam & '&videoUrl=' & arguments.mediaUrl & '&thumbnail=' & renderThumbnail & '&kcard=' & kcard;
		if (len(arguments.provider) and len(arguments.providerVideoId)) {
			mediaHtmlStr = mediaHtmlStr & '&provider=' & arguments.provider & '&providerVideoId=' & arguments.providerVideoId;
		}
		if (len(arguments.posterUrl)) {
			mediaHtmlStr = mediaHtmlStr & '&posterUrl=' & arguments.posterUrl;
		}
		if (len(arguments.videoCaptionsUrl)) {
			mediaHtmlStr = mediaHtmlStr & '&videoCaptionsUrl=' & arguments.videoCaptionsUrl;
		}
		if (renderKCardMediaClass) {
			// Height is missing here and the k-card-media class is used.
			/* k-card-video-embed (2026-10-09): a YouTube/Vimeo player can't be cropped to the cards' 3:2 shape, so
			blogContentCss.cfm keeps these frames 16:9. An uploaded video fills and crops the 3:2 frame itself
			(galaxiePlayer.cfm's kcard styles), so it lines up with the picture cards. */
			mediaHtmlStr = mediaHtmlStr & '" width="' & width & '" allowfullscreen="allowfullscreen" class="' & kCardVideoClass & (len(arguments.provider) and len(arguments.providerVideoId) ? ' k-card-video-embed' : '') & '" frameBorder="0" scrolling="no"></iframe>';
		} else {
			mediaHtmlStr = mediaHtmlStr & '" width="' & width &'" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe>';
		}
		
		return mediaHtmlStr;
	
	}
			
	public string function renderImageGalleryFromDb(
		required string mediaGalleryId,
		boolean generateTinyMcePreview="false"
	) output="false" hint="Renders the HTML for an image gallery via the database. This is used to insert the code into the databasepreview the gallery in the tinymce editor." {
			
		generateTinyMcePreview = false;
		/* 
		Load the media gallery table for debugging purposes:
		&lt;cfset MediaGalleryDbObj = entityLoadByPK("MediaGallery", URL.mediaGalleryId)>
		&lt;cfdump var="#MediaGalleryDbObj#">
		*/

		// Get the media gallery items
		/* Items are saved in the order they were picked, so their ids are in that order. Without an ORDER BY, the
			database could return them in any order. */
		getGallery = ormExecuteQuery("
			SELECT new Map (
				MediaGallery.MediaGalleryId as MediaGalleryId,
				MediaGallery.MediaGalleryName as MediaGalleryName,
				MediaGallery.MediaGalleryTitle as MediaGalleryTitle,
				MediaGalleryItem.MediaGalleryItemId as MediaGalleryItemId,
				MediaGalleryItem.MediaGalleryItemTitle as MediaGalleryItemTitle,
				Media.MediaId as MediaId,
				Media.MediaUrl as MediaUrl,
				Media.MediaThumbnailUrl as MediaThumbnailUrl
			)
			FROM MediaGallery as MediaGallery
			JOIN MediaGallery.MediaGalleryItems as MediaGalleryItem
			JOIN MediaGalleryItem.MediaRef as Media
			WHERE MediaGallery.MediaGalleryId = :mediaGalleryId
			ORDER BY MediaGalleryItem.MediaGalleryItemId
		", {mediaGalleryId: arguments.mediaGalleryId});
			
		/* Create the final HTML. It should look something like this:
		<a class="glightbox" href="/blog/images/documentation/cfimage/tobyOrig.jpg" data-gallery="toby" title="Original Image"><img data-src="/blog/images/documentation/cfimage/tobyOrigThumb.jpg" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="/blog/images/documentation/cfimage/tobyOrigThumb.jpg"></a>
		*/	
		for (i = 1; i <= arrayLen(getGallery); i++) {
			galleryId = getGallery[i]["MediaGalleryId"];
			galleryName = getGallery[i]["MediaGalleryName"];
			galleryTitle = getGallery[i]["MediaGalleryTitle"];
			galleryItemId = getGallery[i]["MediaGalleryItemId"];
			galleryItemTitle = getGallery[i]["MediaGalleryItemTitle"];
			galleryItemThumbnailUrl = getGallery[i]["MediaThumbnailUrl"];
			if (generateTinyMcePreview) {
				galleryItemLink = "createAdminInterfaceWindow(14," & galleryId & ");";
			} else {
				galleryItemLink = getGallery[i]["MediaUrl"];
			}

			// Wrap the gallery with a '<figure>' tag
			if (i eq 1) {
				htmlStr = '<figure data-galleryid="#galleryId#" data-name="' & galleryName & '">';	
			}	
			// Construct our anchor tag.
			if (generateTinyMcePreview) {
				htmlStr = htmlStr & '<a aria-label="Image Link" class="glightbox" data-gallery="' & galleryName & '" title="' & galleryItemTitle & '" onDblClick="javascript:' & galleryItemLink & '">';
			} else {
				htmlStr = htmlStr & '<a aria-label="Image Link" class="glightbox" href="' & galleryItemLink & '" data-gallery="' & galleryName & '" title="' & galleryItemTitle & '">';
			}
			
			// And now construct the image
			htmlStr = htmlStr & '<img data-src="' & galleryItemThumbnailUrl & '" data-galleryid="' & galleryId & '" data-galleryitemid="' & galleryItemId & '"  alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="' & galleryItemThumbnailUrl & '"></a>';
			// Create the end gallery tag
			if (i eq arrayLen(getGallery)) {
				htmlStr = htmlStr & '</figure>';
			}

		} // &lt;cfloop from="1" to="#arrayLen(getGallery)#" index="i">
				
		// Return the HTML
		return htmlStr;
	
	}
				
	public string function renderCarousel(
		required string carouselId,
		boolean card="false",
		any width="100%",
		any height="",
		string itemIdList="" hint="Optional, comma-separated CarouselItemIds - passed straight through to blog.cfc's getCarousel(). Used by the hero image pool feature to show only a deterministic subset of the shared pool carousel; every existing caller passes nothing and renders every item, unchanged."
	) output="false" hint="Renders a carousel" {
			
		param name="debug" default="false";
		
		// Preset the return value
		param name="carouselHtml" default="";

		/* A carousel in a public card grid (card mode with no explicit height - popularPosts.cfm,
		renderKendoCardGrid.cfm, the collection cards). These get the .swiperCard sizing, no GL effect and title-only
		text below. The admin previews (preview/carousel.cfm) also use card mode but always pass their own width and
		height, and keep their original look. */
		isGridCard = arguments.card and not len(arguments.height);

		// Get the theme in order to get the font properties
		themeAlias = application.blog.themes.getSelectedThemeAlias();
			
		// Preset carousel height when not sent in
		if (not len(arguments.height)) {
			if (arguments.card eq true) {
				height = "150px";
			} else {
				height = "534px";
			}
		}
					
		// Set the width when using card layout
		if (not len(arguments.width) and arguments.card) {
			width = "295px";
		}
			
		// Get the theme related font
		getTheme = ormExecuteQuery("
			SELECT new Map (
				Theme.KendoThemeRef.KendoThemeName as KendoTheme,
				Theme.ThemeSettingRef.BlogNameFontRef as BlogNameFontRef,
				Theme.ThemeSettingRef.FontRef.FontName as Font
			)
			FROM 
				Theme as Theme
			WHERE Theme.ThemeAlias = :themeAlias
		", {themeAlias: javaCast("string", themeAlias)});
		// Get the theme related font info
		getBlogNameFont = application.blog.themes.getFont(fontId=getTheme[1]["BlogNameFontRef"]);

		if (arrayLen(getBlogNameFont)) {
			blogNameFont = getBlogNameFont[1]["Font"];
			blogNameFontType = getBlogNameFont[1]["FontType"];
		} else {
			blogNameFont = '';
			blogNameFontType = '';
		}
		
		// Set the Kendo Theme
		kendoTheme = getTheme[1]["KendoTheme"];
			
		alternateBgColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'alternateBgColor');
			
		// Get the data
		getCarousel = application.blog.media.getCarousel(arguments.carouselId, arguments.itemIdList);
			
		// Don't proceed if there is no data
		if (arrayLen(getCarousel)) {
			// Set the global vars
			carouselEffect = getCarousel[1]["CarouselEffect"];
			/* The effect it plays (11-06, owner: the transition picker). It was always GL whatever was saved. GL, or one of Swiper's own
			effects in the bundle Galaxie loads; anything else (panorama, carousel, shutters, slicer, tinder and material are paid
			add-ons that were never installed) plays as slide. */
			local.swiperEffect = lCase(trim(carouselEffect ?: ""));
			if (not len(local.swiperEffect) or local.swiperEffect eq "gl") {
				local.swiperEffect = "gl";
			} else if (not listFind("slide,fade,cube,flip,coverflow,cards,creative", local.swiperEffect)) {
				local.swiperEffect = "slide";
			}
			carouselShader = getCarousel[1]["CarouselShader"];
			// Font properties
			carouselFont = getCarousel[1]["Font"];
			carouselItemTitleFontColor = getCarousel[1]["CarouselItemTitleFontColor"];
			carouselItemTitleFontSize = getCarousel[1]["CarouselItemTitleFontSize"];
			carouselItemBodyFontColor = getCarousel[1]["CarouselItemBodyFontColor"];
			carouselItemBodyFontSize = getCarousel[1]["CarouselItemBodyFontSize"];

			// Create the HTML
			savecontent variable="carouselHtml" {
				writeOutput('
				');
				// &lt;cfdump var="#getCarousel#">
				writeOutput('
				');
				if (debug) {
					writeOutput('Debug card: ##card## width: ' & width & ' height: ' & height);
				}
				writeOutput('
				');
				/* A unique id per rendered carousel, so the init script below starts only this one. ".swiper" started
				every carousel on the page with whichever one's settings ran first (eg. a card carousel picking up a
				full-size one's GL effect, or the other way round). The same carousel can show twice on one page.
				Set here, before the style block, so the size rule below can be scoped to it too. */
				writeOutput('
				');
				swiperElementId = "swiper" & arguments.carouselId & "_" & left(replace(createUUID(), "-", "", "all"), 8);
				writeOutput('
				');
				/* The admin previews (card mode with a size, preview/carousel.cfm) show the slide text too, with the carousel's font, scaled
				to the preview's width like the hero text previews (11-05, owner: the preview didn't show the font or the text after saving). */
				writeOutput('
				');
				isAdminPreview = arguments.card and not isGridCard;
				writeOutput('
				');
				if (isAdminPreview and len(carouselFont)) {
					writeOutput(getOverlayFontFaceStyle(carouselFont));
				}
				writeOutput('
				');
				if (isAdminPreview) {
					writeOutput('<style>##' & swiperElementId & ' .swiper-slide-content { zoom: ' & max(0.5, min(1, val(arguments.width) / 1100)) & '; }</style>');
				}
				writeOutput('
				<style>
					/** Swiper styles **/
					:root {
						--swiper-pagination-color: ' & chr(35) & 'FFF;
						--swiper-pagination-bullet-inactive-color: ' & chr(35) & 'FFF;
						/* 8px dots, 24px apart center to center - Lighthouse''s accessibility check flags clickable
						targets closer than 24px (WCAG 2.5.8). Swiper''s default gap is 4px. 2026-10-09. */
						--swiper-pagination-bullet-horizontal-gap: 8px;
					}

					.swiper {
						user-select: none;
						box-sizing: border-box;
						overflow: hidden;
						padding: 0px 0px;
					}
					/* This carousel''s own size, scoped to its id (2026-10-09). As a page-wide .swiper rule, the last
					carousel on the page set the size of every carousel - a 150px card carousel lower down shrank a
					full-size one in the post to 150px tall. */
				');
				if (not isGridCard) {
					// Grid cards size themselves (.swiper.swiperCard below); an id rule would outrank that.
					writeOutput('
					' & chr(35) & swiperElementId & ' {
						width: ' & width & ';/*was 100%*/
						height: ' & height & ';/*height should always be set, was 534px*/
					}
				');
				}
				writeOutput('
				');
				if (isGridCard) {
					writeOutput('
					');
					/* Card carousels use the exact same box as the plain card images (.k-card-image in
					blogContentCss.cfm: full width, 3:2, at most 210px tall, 5px below) so they line up with the cards
					around them. Card mode also skips the GL effect (see the Swiper init below): GL draws each image
					stretched to the slide's exact size, while a plain slide lets object-fit crop it like the other card
					images. Scoped to .swiperCard since the .swiper rule above is page-wide and a full-size carousel on
					the same page would otherwise set this one's height too. */
					writeOutput('
					.swiper.swiperCard {
						width: 100%;
						height: auto;
						aspect-ratio: 3 / 2;
						max-height: 210px;
						margin-bottom: 5px;
					}
					.swiper.swiperCard .swiper-slide {
						height: 100%;
					}
					.swiper.swiperCard .swiper-slide-image {
						left: 0;
						top: 0;
						width: 100%;
						height: 100%;
						object-fit: cover;
						object-position: center;
					}
					');
					/* Card-sized slide title and body - the full-size padding (48px) and 32px title don't fit a small
					card. The bottom padding lifts the text clear of the pagination dots, and the title (2 lines) and body
					(5 lines) are cut off with an ellipsis so the text never runs off the top of the card. The stronger
					shadow keeps the text readable over any image. */
					writeOutput('
					');
					/* Absolutely positioned so it covers the slide without taking part in the normal flow - in the curated
					homepage's cards the whole media area sits inside the card's <a>, and in-flow text inherits the link
					underline (which can't be switched off from inside). White text: the carousel's own font color is
					usually a mid-gray picked for the full-size carousel, which disappears on a small photo. */
					writeOutput('
					.swiper.swiperCard .swiper-slide-content {
						position: absolute;
						top: 0;
						left: 0;
						');
					// 38px on both sides keeps the text clear of the prev/next arrows.
					writeOutput('
						padding: 8px 38px 30px 38px;
						overflow: hidden;
						color: ##ffffff;
					}
					.swiper.swiperCard .swiper-slide-title,
					.swiper.swiperCard .swiper-slide-text {
						color: ##ffffff;
					}
					.swiper.swiperCard .swiper-slide-title,
					.swiper.swiperCard .swiper-slide-text {
						display: -webkit-box;
						-webkit-box-orient: vertical;
						-webkit-line-clamp: 2;
						line-clamp: 2;
						overflow: hidden;
						padding-left: 0;
					}
					.swiper.swiperCard .swiper-slide-title {
						font-size: 16px;
						line-height: 1.2;
						text-shadow: 0px 1px 4px rgba(0, 0, 0, 0.8);
					}
					.swiper.swiperCard .swiper-slide-text {
						font-size: 12px;
						line-height: 1.3;
						-webkit-line-clamp: 5;
						line-clamp: 5;
						text-shadow: 0px 1px 3px rgba(0, 0, 0, 0.9);
					}
					.swiper.swiperCard .swiper-slide-title + .swiper-slide-text {
						margin-top: 3px;
					}
				');
				}
				writeOutput('

					.swiper-slide {
						display: flex;
						align-items: center;
						justify-content: center;
						width: 100%;
						height: height:' & height & ';/*height should always be set, was 534px*/
						position: relative;
						box-sizing: border-box;
						overflow: hidden;
						border-radius: 0px;
					}

					.swiper-slide-content {
						width: 100%;/* Container width */
						height: 100%;/* Container height */
						display: flex;
						flex-direction: column;
						position: relative;
						z-index: 1;
						box-sizing: border-box;
						padding: 48px 48px;
						align-items: flex-start;
						justify-content: flex-end;
						transform: translate3d(0, 0, 0);
					}

					.swiper-slide-title {
						/* The blog title at the top of the page */
						font-family: ''' & blogNameFont & ''', ' & BlogNameFontType & '; 
						font-size: ');
				if (session.isMobile) {
					writeOutput('18');
				} else {
					writeOutput('32');
				}
				writeOutput('px; 
						/* The container may need to have some padding as the menu underneath it is not going to left align with the text since the menu is going to start prior to the first text item. */
						padding-left: 13px; 
						text-shadow: 0px 4px 8px rgba(0, 0, 0, 0.19); /* The drop shadow should closely mimick the shadow on the main blog layer.*/
						color: ' & carouselItemTitleFontColor & ';
					}

					.swiper-slide-text {
						/* max-width: 640px; */
						font-size: ' & carouselItemBodyFontSize & 'px;
						line-height: 1.4;
						transform-origin: left bottom;
						color: ' & carouselItemTitleFontColor & ';');
				// &lt;cfoutput>#carouselItemBodyFontColor#&lt;/cfoutput>
				writeOutput('
					}

					.swiper-slide-title + .swiper-slide-text {
						margin-top: 8px;
					}

					.swiper-slide-image {
						border-radius: 0px;
						position: absolute;
						object-fit: cover;
						left: -10%;
						top: -10%;
						width: 120%;
						height: 120%;
						z-index: 0;
					}
					
					/* back button */
					.swiper-button-next:after,.swiper-button-next:after {
						color: azure
					}
					/* forward button */
					.swiper-button-next:after,.swiper-button-prev:after {
						color: azure
					}

					/* Swiper''s own layout rules (swiper-bundle.min.css and swiper-gl.min.css), here so the slides are in
					place before those files arrive: they no longer hold up the page (2026-12-27). */
					.swiper { position: relative; z-index: 1; margin-left: auto; margin-right: auto; }
					.swiper-wrapper { position: relative; width: 100%; height: 100%; z-index: 1; display: flex; box-sizing: content-box; }
					.swiper-slide { flex-shrink: 0; width: 100%; height: 100%; position: relative; display: block; }
					.swiper-button-next, .swiper-button-prev, .swiper-pagination { position: absolute; }
					.swiper-gl { position: relative; margin: 0 auto; max-width: 100%; overflow: hidden; }
					.swiper-gl .swiper-slide { position: relative; }
					.swiper-gl .swiper-gl-image { display: none; }
					.swiper-gl > canvas { position: absolute; left: 0; top: 0; width: 100%; height: 100%; }
					.swiper-gl-image { width: 100%; height: 100%; object-fit: cover; object-position: center; position: absolute; left: 0; top: 0; }
				</style>
				
				<div id="' & swiperElementId & '" class="swiper');
				if (isGridCard) {
					writeOutput(' swiperCard');
				}
				writeOutput('">
					<div class="swiper-wrapper">
						');
				for (i = 1; i <= arrayLen(getCarousel); i++) {
					writeOutput('
						');
					cfsilent() {
						// Set the variable values. I want to shorten the long variable names here.
						// In card mode, grab the small thumbnail image.
						if (arguments.card) {
							carouselItemMediaUrl = getCarousel[i]["MediaThumbnailUrl"];
						} else {
							carouselItemMediaUrl = getCarousel[i]["MediaUrl"];
						}
						carouselItemTitle = getCarousel[i]["CarouselItemTitle"];
						carouselItemBody = getCarousel[i]["CarouselItemBody"];
						/* Each slide's own title/body color, size and title font, as an inline style on that slide. The
						<style> block above is written once per carousel from the FIRST slide's settings only (and the body
						used the title color, the title used the blog-name font at a fixed size), so every slide looked like
						slide 1 whatever was picked for it. Grid cards keep their own fixed card look (white, card-sized - see
						.swiperCard), so this only applies to full-size carousels. */
						slideTitleStyle = "";
						slideBodyStyle = "";
						if (not isGridCard) {
							if (structKeyExists(getCarousel[i], "CarouselItemTitleFontColor") and len(getCarousel[i]["CarouselItemTitleFontColor"])) {
								slideTitleStyle = slideTitleStyle & "color:" & getCarousel[i]["CarouselItemTitleFontColor"] & ";";
							}
							if (structKeyExists(getCarousel[i], "Font") and len(getCarousel[i]["Font"])) {
								slideTitleStyle = slideTitleStyle & "font-family:'" & replace(getCarousel[i]["Font"], "'", "", "all") & "', '" & replace(blogNameFont, "'", "", "all") & "', sans-serif;";
							}
							if (structKeyExists(getCarousel[i], "CarouselItemTitleFontSize") and isNumeric(getCarousel[i]["CarouselItemTitleFontSize"]) and not session.isMobile) {
								slideTitleStyle = slideTitleStyle & "font-size:" & getCarousel[i]["CarouselItemTitleFontSize"] & "px;";
							}
							if (structKeyExists(getCarousel[i], "CarouselItemBodyFontColor") and len(getCarousel[i]["CarouselItemBodyFontColor"])) {
								slideBodyStyle = slideBodyStyle & "color:" & getCarousel[i]["CarouselItemBodyFontColor"] & ";";
							} else if (structKeyExists(getCarousel[i], "CarouselItemTitleFontColor") and len(getCarousel[i]["CarouselItemTitleFontColor"])) {
								slideBodyStyle = slideBodyStyle & "color:" & getCarousel[i]["CarouselItemTitleFontColor"] & ";";
							}
							if (structKeyExists(getCarousel[i], "CarouselItemBodyFontSize") and isNumeric(getCarousel[i]["CarouselItemBodyFontSize"]) and not session.isMobile) {
								slideBodyStyle = slideBodyStyle & "font-size:" & getCarousel[i]["CarouselItemBodyFontSize"] & "px;";
							}
							// The carousel's text shadow (5.0); none set keeps the usual faint one from the stylesheet.
							carouselShadowCss = getTextShadowCss(getCarousel[i]["CarouselTextShadow"] ?: "", getCarousel[i]["CarouselTextShadowColor"] ?: "");
							if (len(carouselShadowCss)) {
								slideTitleStyle = slideTitleStyle & "text-shadow:" & carouselShadowCss & ";";
								slideBodyStyle = slideBodyStyle & "text-shadow:" & carouselShadowCss & ";";
							}
						}
						}
					writeOutput('
						<div class="swiper-slide">
							
							<img id="cid' & carouselId & '" 
								class="swiper-slide-image');
					if (not isGridCard) {
						writeOutput(' swiper-gl-image');
					}
					writeOutput('"
	 							src="' & carouselItemMediaUrl & '"
								alt="' & encodeForHtmlAttribute(trim(reReplace(carouselItemTitle, "<[^>]*>", "", "all"))) & '"
								');
					/* Grid cards load their small thumbnails right away - without the GL effect nothing preloads the
								next slide, so a lazy one could still be blank when autoplay slides it in. */
					writeOutput('
								loading="');
					if (isGridCard) {
						writeOutput('eager');
					} else {
						writeOutput('lazy');
					}
					writeOutput('">
							');
					// <div class="swiper-lazy-preloader swiper-lazy-preloader-white"></div>
					writeOutput('
							<div class="swiper-slide-content">
								<div class="swiper-slide-title" data-swiper-parallax="-100"');
					if (len(slideTitleStyle)) {
						writeOutput(' style="' & encodeForHtmlAttribute(slideTitleStyle) & '"');
					}
					writeOutput('>
									' & carouselItemTitle & '
								</div>

								<div class="swiper-slide-text" data-swiper-parallax="-200"');
					if (len(slideBodyStyle)) {
						writeOutput(' style="' & encodeForHtmlAttribute(slideBodyStyle) & '"');
					}
					writeOutput('>
									' & carouselItemBody & '
								</div>
							</div>');
					// <div class="swiper-slide-content">
					writeOutput('
							<div class="swiper-button-next"></div>
    						<div class="swiper-button-prev"></div>
						</div>');
					// <div class="swiper-slide">
					writeOutput('
						');
				}
				writeOutput('
					</div>');
				// <div class="swiper-wrapper">
				writeOutput('

					<div class="swiper-pagination"></div>
				</div><!--<div class="swiper">-->

				');
				/* Include the Swiper scripts. Nothing here may stop the page from being read (2026-12-27): a plain script or
				stylesheet in the middle of a row of cards made the browser draw the first card alone, as wide as the row, and
				then shrink it when the other cards arrived (a layout shift of about 0.1 on the home page). So the scripts are
				deferred, the stylesheets load the way head.cfm loads its late ones, and the carousel starts when the scripts are
				in: at once when they already are (a preview added to an open page), otherwise when the page has been read. */
				writeOutput('
				<script src="https://cdn.jsdelivr.net/npm/swiper@10/swiper-bundle.min.js" defer></script>
				<script src="' & application.baseUrl & '/assets/libs/swiper/viper/swiper-gl.min.js" defer></script>

				<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/swiper@10/swiper-bundle.min.css" media="print" onload="this.media=''all''" />
				<link rel="stylesheet" href="' & application.baseUrl & '/assets/libs/swiper/viper/swiper-gl.min.css" media="print" onload="this.media=''all''" />

				<script>
					(function(start) {
						if ((window.Swiper && window.SwiperGL) || document.readyState !== "loading") { start(); }
						else { document.addEventListener("DOMContentLoaded", start); }
					})(function() {
					try {
						var swiper' & carouselId & ' = new Swiper("##' & swiperElementId & '", {
							');
				if (not isGridCard and local.swiperEffect eq "gl") {
					writeOutput('modules: [SwiperGL],');
				}
				writeOutput('
							threshold: 5,
							observer: true,
							observeParents: true,
							// Disable preloading of images
							preloadImages: false,
							watchSlidesProgress: true,
							autoplay: { enabled: true },
							grabCursor: true,
							');
				// Cards use Swiper's plain slide effect so their images are cropped, not stretched - see .swiperCard above.
				writeOutput('
							');
				if (not isGridCard and local.swiperEffect eq "gl") {
					writeOutput('
							effect: "gl",
							');
					/* The GL library names its transitions with hyphens (morph-x, page-curl); the Carousel window saved them with a space ("morph x"),
							so those nine never worked (11-06). Carousels already saved that way work too. */
					writeOutput('
							');
					if (len(carouselShader)) {
						writeOutput('gl: { shader: "' & reReplace(lCase(replace(trim(carouselShader), " ", "-", "all")), "[^a-z-]", "", "all") & '" },');
					}
					writeOutput('
							');
				} else if (not isGridCard) {
					writeOutput('
							effect: "' & local.swiperEffect & '",
							');
				}
				writeOutput('
							slidesPerGroupAuto: false,
							');
				// The same settings as the transition picker's preview (carouselTransitionPicker.cfm), so what was chosen is what plays.
				writeOutput('
							fadeEffect: { crossFade: true },
							coverflowEffect: { rotate: 50, depth: 120, slideShadows: true },
							creativeEffect: {
							  prev: { shadow: true, translate: [0, 0, -400] },
							  next: { translate: ["100%", 0, 0] },
							},
							navigation: {
							  nextEl: ''.swiper-button-next'',
							  prevEl: ''.swiper-button-prev'',
							},
							pagination: {
							  ');
				/* In a small grid card the dots are only a position indicator - the arrows navigate - and
							  dynamic bullets shrink the outer ones to 3px, far below Lighthouse's 24px touch-target size.
							  Not clickable there, so they aren't touch targets at all. 2026-10-09. */
				writeOutput('
							  clickable: ');
				if (isGridCard) {
					writeOutput('false');
				} else {
					writeOutput('true');
				}
				writeOutput(',
							  dynamicBullets: true,
							  el: ".swiper-pagination",
							},
							parallax: { enabled: true },
							speed: 600,
							keyboard: { enabled: true },
					  });
					} catch(e) {
						console.log(''Error initializing Swiper: '' + e);
					}
					});
				</script>
			');
			}
						
		} // &lt;cfif arrayLen(getCarousel)>
		
		// Return the HTML
		return carouselHtml;
	
	}
				
	public string function renderLoadMapScript(
		required string kendoTheme hint="Required to determine the polygon colors",
		required string enclosureMapIdList,
		numeric currentRow="1"
	) output="false" hint="Renders a script to load multiple maps on a page" {
			
		// Create the loadMaps script. This will load every map found in the getPost query.
		if (arguments.currentRow eq 1) {
			
			mapBodyScript = '';
			thisMapBodyScript = '';

			// Sort the mapIdList
			enclosureMapIdList = listSort(enclosureMapIdList,"numeric","asc",",");
			// Journeys (2026-12-25) are frames of their own: only the plain maps are drawn here.
			enclosureMapIdList = arrayToList(arrayFilter(listToArray(enclosureMapIdList), function (id) { return not application.blog.journeys.isJourney(id); }));

			// Create a loop counter. We need to perform certain logic depending upon this counter.
			enclosureMapIdLoopCounter = 1;

			// Loop through the map list
			for (thisMapId in listToArray(enclosureMapIdList)) {

				// Get the map data for the current map in the list
				getThisMap = application.blog.media.getMapByMapId(thisMapId);

				if (arrayLen(getThisMap)) {
					thisMapProvider = getThisMap[1]["MapProvider"];
					thisGeoCoordinates = getThisMap[1]["GeoCoordinates"];
					thisLatitude = getThisMap[1]["Latitude"];
					thisLongitude = getThisMap[1]["Longitude"];
					thisLocation = getThisMap[1]["Location"];
					thisZoom = getThisMap[1]["Zoom"];
					thisCustomMarkerUrl = getThisMap[1]["CustomMarkerUrl"];
					thisOutlineMap = getThisMap[1]["OutlineMap"];
					thisHasMapRoutes = getThisMap[1]["HasMapRoutes"];
				}

				// See if the map has routes and set the map type property
				if (thisHasMapRoutes) {
					thisMapType = "route";
				} else {
					thisMapType = "static";
				}

				if (thisMapType eq 'route') {	

					// Render the common part of our map route
					thisMapBodyScript = this.renderCommonMapScript(
						kendoTheme=arguments.kendoTheme,
						mapType="route",
						mapId=thisMapId,
						mapProvider=thisMapProvider,
						location=thisLocation,
						geoCoordinates=thisGeoCoordinates,
						latitude=thisLatitude,
						longitude=thisLongitude,
						zoom=thisZoom
					);

					savecontent variable="thisMapBodyScript" {
						writeOutput('
						');
						// Output the map routes
						writeOutput('
						' & thisMapBodyScript & '
					');
					}

				} else { // &lt;cfif mapType eq 'route'>

					// Determine which marker to use.
					if (isDefined("thisCustomMarkerUrl") and len(thisCustomMarkerUrl)) {
						mapLocationMarker = application.baseUrl & '/' & thisCustomMarkerUrl;
					} else {
						mapLocationMarker = application.defaultAzureMapsCursor; 
					}

					// Render the common part of our static map
					thisMapBodyScript = this.renderCommonMapScript(
						kendoTheme=arguments.kendoTheme,
						mapType="static",
						mapId=thisMapId,
						mapProvider=thisMapProvider,
						location=thisLocation,
						geoCoordinates=thisGeoCoordinates,
						latitude=thisLatitude,
						longitude=thisLongitude,
						zoom=thisZoom
					);

					savecontent variable="thisMapBodyScript" {
						writeOutput('
						');
						// Output the map routes
						writeOutput('
						' & thisMapBodyScript & '
					');
					}

				} // &lt;cfif mapType eq 'route'>

				// Append the script
				mapBodyScript = mapBodyScript & thisMapBodyScript;

				// At the very end of the loop, create the bing maps callback script.

				if (enclosureMapIdLoopCounter eq listLen(enclosureMapIdList)) {
					/* 
						Original Bing Maps SDK link
						<script type='text/javascript' src='&lt;cfoutput>#application.bingMapsUrl#&lt;/cfoutput>/api/maps/mapcontrol?key=&lt;cfoutput>#application.bingMapsApiKey#&lt;/cfoutput>&callback=loadMaps()' async defer></script>
					*/
					savecontent variable="bingMapsCallbackScript" {
						writeOutput('
						<link rel="stylesheet" href="' & application.azureMapsControllerCssUrl & '" type="text/css">
						<script src="' & application.azureMapsControllerUrl & '"></script>
					');
					}
				}

				// Increment our counter
				// Create a loop counter. We need to perform certain logic depending upon this counter.
				enclosureMapIdLoopCounter = enclosureMapIdLoopCounter + 1;

			}

			// Build the final html
			savecontent variable="loadMapScript" {
				writeOutput('
				<script>
					// This script will load multiple Bing maps on a single page.
					function loadMaps() {
						try {
							' & mapBodyScript & '
						} catch (error) {
							error = "Can''t load map";
						}
					}
				</script>
				<!-- The callback script should be underneath the loadMaps function and the map div''s. Note: as of September 2021 you must use Bings experimental branch to render multiple maps at one time. -->
				<script type=''text/javascript'' src=''' & application.bingMapsUrl & '/api/maps/mapcontrol?branch=experimental&callback=loadMaps&key=' & application.bingMapsApiKey & ''' async defer></script>
			');
			}

		} // &lt;cfif arguments.currentRow eq 1>

		return loadMapScript;
								
	}
				
	public string function renderMapNeedsKey() output="false" hint="The note shown where a map would be, on a blog with no Azure Maps key. Used by renderMap and preview/maps.cfm." {

		return '<div class="mapNeedsKey" role="note" style="box-sizing: border-box; width: 100%; padding: 24px; text-align: center; border: 1px dashed currentColor;">' & encodeForHtml(application.blog.t("media.mapNeedsKey")) & '</div>';

	}

	public string function renderMap(
		required string kendoTheme hint="Required to determine the polygon colors",
		required array getMap hint="Pass in the getMap query",
		required string enclosureMapIdList,
		string mapProvider="Azure Maps" hint="Currently Azure Maps. Bing Maps retired in June 2025.",
		numeric currentRow="1"
	) output="false" hint="Renders the enclosure map at the top of a post" {
			
		// A journey (2026-12-25) plays in its own page, preview/journey.cfm, and needs no Azure key.
		if (application.blog.journeys.isJourney(arguments.getMap[1]["MapId"])) {
			return '<iframe class="entryMap" title="' & encodeForHtmlAttribute(application.blog.t("journey.label")) & '" data-type="mapRoute" data-id="' & arguments.getMap[1]["MapId"] & '" src="' & application.baseUrl & '/preview/maps.cfm?mapId=' & arguments.getMap[1]["MapId"] & '&mapType=route" allowfullscreen="allowfullscreen" frameborder="0" scrolling="no"></iframe>';
		}

		// Without an Azure Maps key there is no map to draw. Say so, instead of leaving an empty box (2026-12-24).
		if (not len(application.azureMapsApiKey)) {
			return renderMapNeedsKey();
		}

		// Set the vars.
		mapId = getMap[1]["MapId"];
		mapProvider = getMap[1]["MapProvider"];
		geoCoordinates = getMap[1]["GeoCoordinates"];
		location = getMap[1]["Location"];
		// Azure Map Properties. I am extracting the individual geo coordinates for Bing as they switch the coordinate order back and forth
		latitude = getMap[1]["Latitude"];
		longitude = getMap[1]["Longitude"];
		// Azure Map Camera Positions. These are only present with static maps
		topLeftLatitude = getMap[1]["TopLeftLatitude"];
		topLeftLongitude = getMap[1]["TopLeftLongitude"];
		bottomRightLatitude = getMap[1]["BottomRightLatitude"];
		bottomRightLongitude = getMap[1]["BottomRightLongitude"];
		// Common properties
		customMarkerUrl = getMap[1]["CustomMarkerUrl"];
		// Determine which marker to use.
		if (isDefined("customMarkerUrl") and len(customMarkerUrl)) {
			mapLocationMarker = application.baseUrl & '/' & customMarkerUrl;
		} else {
			mapLocationMarker = application.defaultAzureMapsCursor; 
		}
		zoom = getMap[1]["Zoom"];
		outlineMap = getMap[1]["OutlineMap"];
		hasMapRoutes = getMap[1]["HasMapRoutes"];
		// See if the map has routes and set the map type property
		hasMapRoutes = getMap[1]["HasMapRoutes"];
		if (hasMapRoutes) {
			mapType = "route";
		} else {
			mapType = "static";
		}
			
		// Maps require some special handling as all of the maps needed for a given page need to be loaded using a single function. There is no way to load the maps using their own individual scripts, so we need to idenfity if there is more than one map to create the map loading script. We need to use a single callback script that loads the maps at the same time.
		
		/* //************************************************************************************************
			Render the div's used with the loadMapScript for multiple maps.
		//***************************************************************************************************/
		if (listLen(enclosureMapIdList) gt 1) {
				
			savecontent variable="enclosureHtml" {
				writeOutput('
				<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
				<link rel="stylesheet" href="' & application.azureMapsControllerCssUrl & '" type="text/css">
				<script src="' & application.azureMapsControllerUrl & '"></script>
				' & application.blog.mapRequests.scriptTag() & '
				<div id="printoutPanel"></div>
				<!-- Map container -->
				<div id="map' & mapId & '" class="entryMap"></div>
			');
			}
		
		/* //************************************************************************************************
			Render a single map
		//***************************************************************************************************/
		} else { // &lt;cfif listLen(enclosureMapIdList) gt 1>
			
			if (mapType eq 'route') {	
			
				// Render the common part of our map route. This is the content between the getMap function calls
				mapRouteScript = this.renderCommonMapScript(
					kendoTheme=arguments.kendoTheme,
					mapType="route",
					mapId=mapId,
					mapProvider=mapProvider,
					location=location,
					geoCoordinates=geoCoordinates,
					latitude=latitude,
					longitude=longitude,
					mapLocationMarkerUrl=mapLocationMarker,
					zoom=zoom
				);

				savecontent variable="enclosureHtml" {
					writeOutput('
					<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
					<link rel="stylesheet" href="' & application.azureMapsControllerCssUrl & '" type="text/css">
					<script src="' & application.azureMapsControllerUrl & '"></script>
					<!-- The blog asks for the map, so its key is not in the page. -->
					' & application.blog.mapRequests.scriptTag() & '
					<!-- Map container -->
					<div id="map' & mapId & '" class="entryMap"></div>
					');
					// Build the javascript
					writeOutput('
					<script type=''text/javascript''>
						function getMap' & mapId & '() {
							try {
								// Output map routes
								' & mapRouteScript & '
							} catch(e) {
								console.log(''Error loading map: '' + e);
							}
						}//function getMap...
						// Invoke the getMap function
						galaxieMaps.ready(getMap' & mapId & ');
					</script>
				');
				}

			} else { // &lt;cfif mapType eq 'route'>

				// Determine which marker to use.
				if (isDefined("customMarkerUrl") and len(customMarkerUrl)) {
					mapLocationMarker = application.baseUrl & '/' & customMarkerUrl;
				} else {
					mapLocationMarker = application.defaultAzureMapsCursor; 
				}

				// Render the common part of our static map
				staticMapScript = this.renderCommonMapScript(
					kendoTheme=arguments.kendoTheme,
					mapType="static",
					mapId=mapId,
					mapProvider=mapProvider,
					location=location,
					geoCoordinates=geoCoordinates,
					latitude=latitude,
					longitude=longitude,
					mapLocationMarkerUrl=mapLocationMarker,
					zoom=zoom
				);

				savecontent variable="enclosureHtml" {
					writeOutput('
					<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
					<link rel="stylesheet" href="' & application.azureMapsControllerCssUrl & '" type="text/css">
					<script src="' & application.azureMapsControllerUrl & '"></script>
					<!-- The blog asks for the map, so its key is not in the page. -->
					' & application.blog.mapRequests.scriptTag() & '
					<!-- Map container -->
					<div id="map' & mapId & '" class="entryMap"></div>
					');
					// Build the javascript
					writeOutput('
					<script type=''text/javascript''>
						function getMap' & mapId & '() {
							try {
								// Common map script
								' & staticMapScript & '
							} catch(e) {
								console.log(''Error loading map: '' + e);
							}
						}
						// Invoke the getMap function
						galaxieMaps.ready(getMap' & mapId & ');
					</script>
				');
				}

			} // &lt;cfif mapType eq 'route'>
		} // &lt;cfif listLen(enclosureMapIdList) gt 1>
				
		return enclosureHtml;
				
	}
					
	public string function renderCommonMapScript(
		required string kendoTheme hint="Required to determine the polygon colors",
		required string mapType hint="Either static or route",
		required string mapId,
		string mapProvider="Azure Maps",
		required string location,
		required string geoCoordinates,
		required string latitude,
		required string longitude,
		// Optional args
		boolean thumbnail="false",
		string entityType="PopulatedPlace",
		string mapLocationMarkerUrl="",
		boolean outlineMap="false",
		numeric zoom="12"
	) output="false" hint="Renders certain parts of a map. This is meant to be able to reuse code as there are multiple map related functions that share the common map elements." {
			
		
		/* Notes: 
		1) This function does not render the beginning or ending script tags. This is by design as the script tags will vary depending upon how many maps are in the query. The script tags will be rendered by the renderEnclosure function.
		2) The code that is generated is underneath the getMap function call.
		*/
		
		// Get the accent color of the selected theme. We will use this to color the map to match the theme.
		accentColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor');
			
		if (arguments.mapType eq 'static') {
			savecontent variable="staticMapHtml" {
				writeOutput('
				// ***********************************************************************
				// Script for static map ' & arguments.mapId & '
				// ***********************************************************************

				// Set the necessary values 
				var ' & 'location' & mapId & ' = ''' & location & ''';
				var lat = ' & latitude & ';
				var lon = ' & longitude & ';

				// Initialize a map instance.
				map' & mapId & ' = new atlas.Map(''map' & mapId & ''', galaxieMaps.options({
					center: [Number(lon),Number(lat)],// Use the number function to ensure that the coordinates are numeric!
					zoom: ' & arguments.zoom & '
				}));

				// Wait until the map resources are ready.
				map' & mapId & '.events.add(''ready'', function () {
					// Load the custom image icon into the map resources. This must be done immediately after the ready event
					map' & mapId & '.imageSprite.add(''map-marker'', ''' & arguments.mapLocationMarkerUrl & ''').then(function () {
						// Create a data source to store the data in.
						datasource = new atlas.source.DataSource();
						// Add the datasource
						map' & mapId & '.sources.add(datasource);
						// Add a layer for rendering point data.
						map' & mapId & '.layers.add(new atlas.layer.SymbolLayer(datasource));
						// Remove any previous added data from the map.
						datasource.clear();
						// Create a point feature to mark the selected location.
						datasource.add(new atlas.data.Feature(new atlas.data.Point([lon,lat])));
					');
				if (!session.isMobile or !thumbnail) {
					writeOutput('
						// Add the controls --------------------------------------------
						// Create a zoom control.
						map' & mapId & '.controls.add(new atlas.control.ZoomControl({
							zoomDelta: parseFloat(1),
							style: "light"
					   }), {
						  position: ''top-right''
						}); 

						// Create the style control
						map' & mapId & '.controls.add(new atlas.control.StyleControl({
						  mapStyles: [''road'', ''road_shaded_relief'', ''satellite'', ''satellite_road_labels''],
						  layout: ''icons''
						}), {
						  position: ''top-right''
						});  
					');
				}
				// &lt;cfif !session.isMobile or !thumbnail>
				writeOutput('
						// Add the custom marker and label.
						map' & mapId & '.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
							iconOptions: {
								// Pass in the id of the custom icon that was loaded into the map resources.
								image: ''map-marker'',
								// Scale the size of the icon.
								size: 0.5
							},
							textOptions: {
								// Get the label 
								textField: location' & mapId & ',
								// Offset the text so that it appears below the icon.
								offset: [0, 2],
								textColor: ''red'', // Set the text color to red
								// Other text styling options can be added here, e.g., textSize, textFont
							}
						}));//map' & mapId & '.layers...

					});//map' & mapId & '.imageSprite.add...

				})//map' & mapId & '.events
			');
			}

			returnValue = staticMapHtml;

		} else if (arguments.mapType eq 'route') {
			// Get route data
			Data = application.blog.media.getMapRoutesByMapId(arguments.mapId);
			/* &lt;cfdump var="#Data#"> */ 

			// Create a list of waypoints. We need this list to populate the datasource
			param name="wayPointList" default="";
			param name="geoCoordinatesList" default="";
			for (i = 1; i <= arrayLen(Data); i++) {
				wayPointList = listAppend(wayPointList, 'waypoint' & i);
				geoCoordinatesList = listAppend(geoCoordinatesList, 'geoCoordinates' & i);
			}	

			savecontent variable="MapRouteHtml" {
				writeOutput('
				// ***********************************************************************
				// Script for routing map ' & arguments.mapId & '
				// ***********************************************************************

				// Initialize a map instance.
				map = new atlas.Map(''map' & arguments.mapId & ''', galaxieMaps.options({
					// Azure Maps reverses the order of the geocoordinates used with Bing Maps and uses lon,lat instead of lat,long
					center: [' & listLast(Data[1]["GeoCoordinates"]) & ',' & listFirst(Data[1]["GeoCoordinates"]) & '],
					zoom: 12,
					style: ''road_shaded_relief'' // Note: satellite_with_roads does not work on it''s own when using directions
				}));

				// Wait until the map resources are ready.
				map.events.add(''ready'', function () {
					// Create a data source and add it to the map.
					datasource = new atlas.source.DataSource();
					map.sources.add(datasource);

					// Add a layer for rendering the route line and have it render under the map labels.
					map.layers.add(new atlas.layer.LineLayer(datasource, null, {
						strokeColor: ''##' & accentColor & ''',
						strokeWidth: 5,
						lineJoin: ''round'',
						lineCap: ''round''
					}), ''labels'');

					// Add a layer for rendering point data.
					map.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
						iconOptions: {
							image: [''get'', ''iconImage''],
							allowOverlap: true,
							ignorePlacement: true
						},
						textOptions: {
							textField: [''get'', ''title''],
							size: 18,
							offset: [0, 2],// This controls the offset of the title (i.e. ''Zion National Park'')
							color: ''##FFFFFF'',// Set the title text color to white
							haloColor: ''##' & accentColor & ''',// The halo color should be identical to the color of the stroke
							haloWidth: 2,// The halo must have a width in order to be displayed
							haloBlur: 3//This is similiar to a drop shadow with blur
							// See https://learn.microsoft.com/en-us/javascript/api/azure-maps-control/atlas.textoptions?view=azure-maps-typescript-latest
						},
						filter: [''any'', [''=='', [''geometry-type''], ''Point''], [''=='', [''geometry-type''], ''MultiPoint'']] //Only render Point or MultiPoints in this layer.
					}));

					// Create our waypoints
					// Note the GeoJSON objects have been switched from Bing Maps to Azure Maps. Now we are using longitude first then latitude instead of the other way around.
				');
				for (i = 1; i <= arrayLen(Data); i++) {
					writeOutput('
					// Set the vars using longitude, latitude
					var geoCoordinates' & i & ' = [' & Data[i]["Longitude"] & ',' & Data[i]["Latitude"] & '];
					var ' & 'location' & i & ' = ''' & encodeForJavaScript(Data[i]["Location"]) & ''';
					// Create our waypoints
					var waypoint' & i & ' = new atlas.data.Feature(new atlas.data.Point(geoCoordinates' & i & '), {
						title: location' & i & ',
						stop: ' & i & ',
						iconImage: ');
					if (i eq arrayLen(Data)) {
						writeOutput('''pin-red''');
					} else {
						writeOutput('''pin-blue''');
					}
					writeOutput('
					});
				');
				}
				writeOutput('

					// Add the waypoints to the data source.
					datasource.add([' & wayPointList & ']);

					// Fit the map window to the bounding box defined by the start and end positions.
					map.setCamera({
						bounds: atlas.data.BoundingBox.fromPositions([' & geoCoordinatesList & ']),
						// Padding will essentially zoom out a bit. The default is 50, I am using 100 as I want the destinations on the map to be clearly shown
						padding: 100
					});

					// Ask for the road between the stops. The blog knows them by the map''s id.
					galaxieMaps.route({ mapId: ' & val(arguments.mapId) & ' }).then(directions => {
						// Extract the first route from the directions.
						const route = directions.routes[0];
						// Combine all leg coordinates into a single array.
						const routeCoordinates = route.legs.flatMap(leg => leg.points.map(point => [point.longitude, point.latitude]));
						// Create a LineString from the route path points.
						const routeLine = new atlas.data.LineString(routeCoordinates);
						// Add it to the data source.
						datasource.add(routeLine);
					}).catch(function (error) { console.log(''Error loading the route: '' + error); });

					' & stopsScript(arguments.mapId, Data) & '
					// Add the controls
					// Create a zoom control.
					map.controls.add(new atlas.control.ZoomControl({
						zoomDelta: parseFloat(1),
						style: "light"
				   }), {
					  position: ''top-right''
					}); 

					// Create the style control
					map.controls.add(new atlas.control.StyleControl({
					  mapStyles: [''road'', ''road_shaded_relief'', ''satellite'', ''satellite_road_labels''],
					  layout: ''icons''
					}), {
					  position: ''top-right''
					});  

				});//map.events
			');
			}

			returnValue = mapRouteHtml;
		}
				
		return returnValue;
				
	}
			
	public string function stopsScript(required any mapId, required array routes) output="false" hint="For a route map's script, once its pins are in datasource: shows what its stops are (a point of interest, lodging, gas, food) and their place cards (2026-12-26). Empty when the map has none. Also used by preview/maps.cfm." {
		var stops = application.blog.journeys.getStops(arguments.mapId);
		var words = {};
		var word = "";
		var folder = application.baseUrl & "/assets/";
		var files = {};
		var file = "";
		var said = false;
		var i = 0;
		for (i = 1; i lte arrayLen(stops); i++) {
			said = said or stops[i].kind neq "stop" or not structIsEmpty(stops[i].card);
			structAppend(stops[i], { "name": toString(arguments.routes[i]["Location"]), "lat": val(arguments.routes[i]["Latitude"]), "lon": val(arguments.routes[i]["Longitude"]) });
		}
		if (not said) {
			return "";
		}
		for (word in ["poi", "photoStop", "lodging", "gas", "food", "from", "closeCard"]) {
			words[word] = application.blog.t("journey." & word);
		}
		for (file in ["js/galaxieStops.js", "css/galaxieStops.css"]) {
			files[listFirst(file, "/")] = folder & file & "?v=" & dateTimeFormat(getFileInfo(expandPath(folder & file)).lastModified, "yyyymmddHHnnss");
		}
		return "(function (map, pins, stops, words, files) {
						var go = function () { galaxieStops.onAzure(map, pins, stops, words); }, css = document.createElement('link'), js = document.createElement('script');
						css.rel = 'stylesheet'; css.href = files.css; document.head.appendChild(css);
						if (window.galaxieStops) { go(); return; }
						js.src = files.js; js.onload = go; document.head.appendChild(js);
					})(map, datasource, " & replace(serializeJSON(stops), "</", "<\/", "all") & ", " & replace(serializeJSON(words), "</", "<\/", "all") & ", " & serializeJSON(files) & ");";
	}

	public string function renderMapPreview(
		required string mapId,
		boolean renderThumbnail="false",
		boolean renderKCardMediaClass="false",
		boolean renderMediumCard="true",
		boolean showSidebar="false"
	) output="false" hint="Renders the map thumbnail at the top of a post. Note: there are two sizes of the card, one when used with the sidebar, and one without. When there is no sidebar, all of the posts are in a small card format and both the popular posts and regular posts are using the same class, however, with the sidebar, the posts are in a medium sized card format but the popular posts at the top of the page need a separate class to render correctly." {
			
		// There are two different types of maps- static and route.
		// Get the map data to determine if this is a static or route map
		getMap = application.blog.media.getMapByMapId(mapId);
		// See if the map has routes and set the map type property
		hasMapRoutes = getMap[1]["HasMapRoutes"];
		if (hasMapRoutes) {
			mapType = "route";
		} else {
			mapType = "static";
		}
			
		// Set the default iframe dimensions
		if (renderThumbnail) {
			if (renderMediumCard) {
				width = "100%";
				height = "640"; // Corresponds to the k-card-media css declaration
			} else {
				width = "246";
				height = "135";
			}
		// Rendering the iframe in a mobile client
		} else if (session.isMobile) {
			width="100%";
			height="390";
		} else {
			width = "750";
			height = "432";
		}
				
		// When the sidebar is shown, we want to use the k-card-scroll-image for the popular posts at the top of the page. Otherwise, use the k-card-media class since all of the card sizes will be the same for both popular and the main posts.
		if (arguments.renderMediumCard) {
			kCardMapClass = "k-card-media";
		} else {
			kCardMapClass = "k-card-scroll-image";
		}

		// Thumbnails (used on listing pages - home, category, tag, etc.) are shown many at a time and don't need to be interactive, so we render a cached static image instead of an iframe that would load the full Maps SDK and make a live routing/geocoding API call on every page view. The full interactive map (iframe, live SDK) is still used on the individual post page (renderThumbnail false).
		if (arguments.renderThumbnail) {
			if (arguments.renderMediumCard) {
				thumbnailPixelWidth = 800;
				thumbnailPixelHeight = 640;
			} else {
				thumbnailPixelWidth = 246;
				thumbnailPixelHeight = 135;
			}
			staticThumbnailUrl = getCachedMapThumbnail(mapId = arguments.mapId, mapType = mapType, width = thumbnailPixelWidth, height = thumbnailPixelHeight);
		} else {
			staticThumbnailUrl = "";
		}

		if (len(staticThumbnailUrl)) {
			// Static image thumbnail.
			if (renderKCardMediaClass) {
				mapHtmlStr = '<img title="map route" data-type="mapRoute" data-id="' & arguments.mapId & '" src="' & staticThumbnailUrl & '" width="' & width & '" height="' & height & '" class="' & kCardMapClass & '" alt="' & encodeForHtmlAttribute(application.blog.t("media.mapPreview")) & '">';
			} else {
				mapHtmlStr = '<img title="map route" data-type="mapRoute" data-id="' & arguments.mapId & '" src="' & staticThumbnailUrl & '" width="' & width & '" height="' & height & '" alt="' & encodeForHtmlAttribute(application.blog.t("media.mapPreview")) & '">';
			}
			return mapHtmlStr;
		}

		// Fall back to the live interactive map: either this isn't a thumbnail request, or the static thumbnail couldn't be generated (eg. first request racing the provider call, or the provider call failed).
		// Note: we will not have an extension that we can read on an external URL
		if (arguments.renderThumbnail) {
			mapHtmlStr = '<iframe title="map route" data-type="mapRoute" data-id="#arguments.mapId#" src="#application.baseUrl#/preview/maps.cfm?mapId=' & arguments.mapId & '&mapType=' & mapType & '&thumbnail=true';
		} else {
			mapHtmlStr = '<iframe title="map route" data-type="mapRoute" data-id="#arguments.mapId#" src="#application.baseUrl#/preview/maps.cfm?mapId=' & arguments.mapId & '&mapType=' & mapType & '&thumbnail=false';
		}
		if (renderKCardMediaClass) {
			// Render the map for a Kendo card
			mapHtmlStr = mapHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" class="' & kCardMapClass & '" frameBorder="0" scrolling="no"></iframe>';
		} else {
			mapHtmlStr = mapHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe>';
		}

		return mapHtmlStr;

	}

	public string function getCachedMapThumbnail(
		required string mapId,
		required string mapType hint="'static' or 'route'",
		numeric width="246",
		numeric height="135"
	) output="false" hint="Returns the URL to a cached static thumbnail image for a map preview card, generating it via the map provider's static-image REST API the first time it's needed. This is what lets renderMapPreview avoid loading the full interactive Azure/Bing Maps SDK and firing a live routing/geocoding API call just to show a small preview - that cost is now paid once per map (whenever the cache file doesn't exist yet) instead of on every listing-page view by every visitor. Returns an empty string if generation fails, so callers can fall back to the live iframe." {

		// A journey (2026-12-25) shows its cover picture: no map to draw, and no Azure key needed.
		local.journeyCover = application.blog.journeys.getCover(arguments.mapId);
		if (len(local.journeyCover)) {
			return local.journeyCover;
		}

		thumbnailFolder = expandPath("#application.baseUrl#/enclosures/thumbnails/maps");
		if (not directoryExists(thumbnailFolder)) {
			try {
				/* mode="755" so the web server can read it. On Linux, a folder created by the ColdFusion process could
				otherwise come out unreadable to Apache (galaxieblog.org answered 403 Forbidden for everything in
				thumbnails/maps, so every map preview showed as a broken image). Ignored on Windows. */
				cfdirectory(action="create", directory=thumbnailFolder, mode="755");
			} catch (any cfcatch) {}
		}

		thumbnailFileName = "map-" & arguments.mapId & "-r2.png";
		thumbnailFilePath = thumbnailFolder & "/" & thumbnailFileName;
		thumbnailUrl = application.baseUrl & "/enclosures/thumbnails/maps/" & thumbnailFileName;

		// Fast path: already generated. This is the case for every request except the very first one for a given map.
		if (fileExists(thumbnailFilePath)) {
			return thumbnailUrl;
		}

		try {
			if (arguments.mapType eq 'route') {
				mapData = application.blog.media.getMapRoutesByMapId(arguments.mapId);
			} else {
				mapData = application.blog.media.getMapByMapId(arguments.mapId);
			}

			if (not arrayLen(mapData)) {
				return "";
			}

			mapProvider = mapData[1]["MapProvider"];

			if (mapProvider eq 'Azure Maps') {
				routePoints = [];
			if (arguments.mapType eq 'route' and arrayLen(mapData) gt 1) {
				routePoints = getRouteLinePoints(mapData);
			}
			staticImageRequestUrl = buildAzureMapsStaticImageUrl(data = mapData, mapType = arguments.mapType, width = arguments.width, height = arguments.height, routePoints = routePoints);
			} else if (mapProvider eq 'Bing Maps') {
				staticImageRequestUrl = buildBingMapsStaticImageUrl(data = mapData, mapType = arguments.mapType, width = arguments.width, height = arguments.height);
			} else {
				return "";
			}

			cfhttp(method="get", url=staticImageRequestUrl, getAsBinary="yes", path=thumbnailFolder, file=thumbnailFileName, timeout="8", throwOnError="true");

			if (fileExists(thumbnailFilePath) and getFileInfo(thumbnailFilePath).size gt 0) {
				/* Same reason as the folder's mode="755" above: make sure the web server can read the new file on
				Linux. Not supported (and not needed) on Windows, hence the try/catch. */
				try {
					fileSetAccessMode(thumbnailFilePath, "644");
				} catch (any cfcatch) {}
				return thumbnailUrl;
			}

			return "";

		} catch (any cfcatch) {
			// Provider call failed (bad/expired key, quota, network hiccup, etc). Don't leave a partial/empty file behind for the fast path to wrongly trust next time.
			if (fileExists(thumbnailFilePath)) {
				try {
					cffile(action="delete", file=thumbnailFilePath);
				} catch (any deleteError) {}
			}
			return "";
		}

	}

	private array function getRouteLinePoints(
		required array data
	) output="false" hint="Asks Azure Maps Route Directions for the road path through a route's stops. Returns [longitude, latitude] pairs thinned to about 50 points so the static map URL stays short. Returns an empty array when the call fails, so the thumbnail falls back to straight lines between stops." {

	var routeQuery = "";
	var routeUrl = "";
	var routeResult = "";
	var routeBody = "";
	var routePoints = [];
	var thinnedPoints = [];
	var stopIndex = 0;
	var sampleIndex = 0;
	var stepSize = 0;
	var leg = "";
	var point = "";

	try {
		// Directions takes stops as longitude,latitude pairs separated by colons.
		for (stopIndex = 1; stopIndex <= arrayLen(arguments.data); stopIndex++) {
			routeQuery = listAppend(routeQuery, trim(listFirst(arguments.data[stopIndex]["GeoCoordinates"])) & "," & trim(listLast(arguments.data[stopIndex]["GeoCoordinates"])), ":");
		}

		routeUrl = application.azureMapsDirectionsApiUrl & "&subscription-key=" & application.azureMapsApiKey & "&query=" & routeQuery & "&routeRepresentation=polyline&travelMode=car&view=Auto";
		cfhttp(method="get", url=routeUrl, result="routeResult", timeout="10", throwOnError="false");

		if (left(routeResult.statusCode, 3) neq "200") {
			return [];
		}

		routeBody = deserializeJSON(routeResult.fileContent);
		for (leg in routeBody.routes[1].legs) {
			for (point in leg.points) {
				arrayAppend(routePoints, [point.longitude, point.latitude]);
			}
		}

		if (arrayLen(routePoints) gt 50) {
			stepSize = arrayLen(routePoints) / 49;
			for (sampleIndex = 0; sampleIndex <= 48; sampleIndex++) {
				arrayAppend(thinnedPoints, routePoints[int(sampleIndex * stepSize) + 1]);
			}
			arrayAppend(thinnedPoints, routePoints[arrayLen(routePoints)]);
			routePoints = thinnedPoints;
		}

		return routePoints;

	} catch (any cfcatch) {
		return [];
	}

}


	private string function buildAzureMapsStaticImageUrl(
		required array data,
		required string mapType,
		required numeric width,
		required numeric height,
		any routePoints=""
	) output="false" hint="Builds an Azure Maps 'Get Map Image' (static/png) request URL for a map thumbnail. For route maps, draws the Directions road path when routePoints is supplied, and falls back to straight lines between stops otherwise." {

		// Render v1 (api-version=1.0, the /map/static/png path with layer/style params) was retired by Microsoft on 9/17/2026 - it started returning blank/placeholder images instead of an error. Render v2 uses a different path (/map/static, no /png suffix), a dated api-version, and tilesetId instead of layer+style.
		requestUrl = "https://atlas.microsoft.com/map/static?api-version=2024-04-01&subscription-key=" & application.azureMapsApiKey & "&tilesetId=microsoft.base.road&width=" & arguments.width & "&height=" & arguments.height;

		if (arguments.mapType eq 'route' and arrayLen(arguments.data) gt 1) {
			pinCoords = "";
			pathCoords = "";
			lons = arrayNew(1);
			lats = arrayNew(1);
			for (i = 1; i <= arrayLen(arguments.data); i++) {
				thisLon = trim(listLast(arguments.data[i]["GeoCoordinates"]));
				thisLat = trim(listFirst(arguments.data[i]["GeoCoordinates"]));
				pinCoords = pinCoords & "|" & thisLon & " " & thisLat;
				pathCoords = pathCoords & "|" & thisLon & " " & thisLat;
				arrayAppend(lons, val(thisLon));
				arrayAppend(lats, val(thisLat));
			}
			// lc/lw = line color/width for the path; co = pin color. Using the site's accent-ish orange so it's not a jarring style mismatch from the interactive version. Azure Maps' own docs show these pipe/space-delimited parameter values unencoded for readability, but a real request needs them percent-encoded - a raw space in the URL is what was causing the 400 Bad Request.
			// bbox is documented as mutually exclusive with width/height/center, and its allowed lon/lat span is capped per zoom level - a long route like Zion-to-Arches exceeds that cap ("bbox is too large"). Rather than fight that, center on the waypoints' midpoint and reuse the same fixed zoom=7 the interactive map already uses for every preview regardless of route length (previewZoomLevel) - matching existing convention instead of trying to auto-fit bounds.
			// Pick the zoom so the whole route fits inside the picture, instead of a fixed zoom that cuts off long routes. Web Mercator: at zoom z the picture shows 360 * width / (512 * 2^z) degrees of longitude. Latitude is stretched by 1 / cos(lat) and gets the same treatment. A 30% margin keeps the route off the edges.
			routeCenterLat = (arrayMin(lats) + arrayMax(lats)) / 2;
			routeLonSpan = max(arrayMax(lons) - arrayMin(lons), 0.0001);
			routeLatSpan = max((arrayMax(lats) - arrayMin(lats)) / max(cos(routeCenterLat * pi() / 180), 0.2), 0.0001);
			zoomForLon = log(arguments.width * 360 / (512 * routeLonSpan * 1.3)) / log(2);
			zoomForLat = log(arguments.height * 360 / (512 * routeLatSpan * 1.3)) / log(2);
			routeZoom = max(1, min(15, floor(min(zoomForLon, zoomForLat))));
			requestUrl = requestUrl & "&center=" & ((arrayMin(lons) + arrayMax(lons)) / 2) & "," & ((arrayMin(lats) + arrayMax(lats)) / 2) & "&zoom=" & routeZoom;
			// style and locations need a "||" separator, not "|" - pathCoords/pinCoords already start with a leading "|" before each location, so one more "|" here produces the required "||" between the style block and the location list.
			// Prefer the real road path from Directions. Keep the straight line between stops only as a fallback.
			if (isArray(arguments.routePoints) and arrayLen(arguments.routePoints) gt 1) {
				pathCoords = "";
				for (routePoint in arguments.routePoints) {
					pathCoords = pathCoords & "|" & routePoint[1] & " " & routePoint[2];
				}
			}
			requestUrl = requestUrl & "&path=" & URLEncodedFormat("lcFF5800|lw3" & "|" & pathCoords) & "&pins=" & URLEncodedFormat("default|coFF5800" & "|" & pinCoords);
		} else {
			thisLon = arguments.data[1]["Longitude"];
			thisLat = arguments.data[1]["Latitude"];
			if (len(arguments.data[1]["Zoom"])) {
				thisZoom = arguments.data[1]["Zoom"];
			} else {
				thisZoom = 7;
			}
			requestUrl = requestUrl & "&center=" & thisLon & "," & thisLat & "&zoom=" & thisZoom & "&pins=" & URLEncodedFormat("default||" & thisLon & " " & thisLat);
		}

		return requestUrl;

	}

	private string function buildBingMapsStaticImageUrl(
		required array data,
		required string mapType,
		required numeric width,
		required numeric height
	) output="false" hint="Builds a Bing Maps Imagery REST API (static map) request URL for a map thumbnail." {

		// Semicolon-delimited pushpin values need to be percent-encoded the same way Azure's pipe-delimited ones do - see buildAzureMapsStaticImageUrl.
		pushpinParams = "";
		for (i = 1; i <= arrayLen(arguments.data); i++) {
			pushpinParams = pushpinParams & "&pushpin=" & URLEncodedFormat(trim(listFirst(arguments.data[i]["GeoCoordinates"])) & "," & trim(listLast(arguments.data[i]["GeoCoordinates"])) & ";66");
		}

		if (arguments.mapType eq 'route' and arrayLen(arguments.data) gt 1) {
			// Fit a bounding box around all the waypoints rather than picking a center/zoom by hand.
			lats = arrayNew(1);
			lons = arrayNew(1);
			for (i = 1; i <= arrayLen(arguments.data); i++) {
				arrayAppend(lats, val(listFirst(arguments.data[i]["GeoCoordinates"])));
				arrayAppend(lons, val(listLast(arguments.data[i]["GeoCoordinates"])));
			}
			mapArea = arrayMin(lats) & "," & arrayMin(lons) & "," & arrayMax(lats) & "," & arrayMax(lons);
			requestUrl = "https://dev.virtualearth.net/REST/v1/Imagery/Map/road?mapArea=" & mapArea & "&mapSize=" & arguments.width & "," & arguments.height & pushpinParams & "&key=" & application.bingMapsApiKey;
		} else {
			if (len(arguments.data[1]["Zoom"])) {
				thisZoom = arguments.data[1]["Zoom"];
			} else {
				thisZoom = 7;
			}
			requestUrl = "https://dev.virtualearth.net/REST/v1/Imagery/Map/road/" & arguments.data[1]["Latitude"] & "," & arguments.data[1]["Longitude"] & "/" & thisZoom & "?mapSize=" & arguments.width & "," & arguments.height & pushpinParams & "&key=" & application.bingMapsApiKey;
		}

		return requestUrl;

	}
			
	// Determine which letter to show in the optional rows when rendering map routes. I am using a loop from 3 to 12 and need to put its corresponding letter (c,d,e, etc.)
	public any function getLetterByLoopCount(
		required numeric loopCount
	) output="no" {

		switch (arguments.loopCount) {
			case "3":
				destinationLetter = "c";
			break;
			case "4":
				destinationLetter = "d";
			break;
			case "5":
				destinationLetter = "e";
			break;
			case "6":
				destinationLetter = "f";
			break;
			case "7":
				destinationLetter = "g";
			break;
			case "8":
				destinationLetter = "h";
			break;
			case "9":
				destinationLetter = "i";
			break;
			case "10":
				destinationLetter = "j";
			break;
			case "11":
				destinationLetter = "k";
			break;
			case "12":
				destinationLetter = "l";
			break;
			case "13":
				destinationLetter = "m";
			break;
			case "14":
				destinationLetter = "n";
			break;
			case "15":
				destinationLetter = "o";
			break;
			case "16":
				destinationLetter ="p";
			break;
		}

		return trim(destinationLetter);

	}
			
	// //************************************************************************************************
		// Carousel
	// //**************************************************************************************************
			
	public string function renderCarouselPreview(
		required string carouselId,
		string interfaceName="postEditor" hint="either an empty string, postEditor or enclosureEditor. When this is specified, none of the other arguments are required or sent in"
	) output="false" hint="Renders the carousel thumbnail at the top of a post on for the condensed cars and admin page. This is not used in the tinymce editor, only for the post and enclosure image editors" {	
			
		// Handle carousels for the editors. Note: the height and width logic is inside an iframe and needs to be a bit smaller than the iframes to remove scrollbars
		if (arguments.interfaceName eq 'postEditor' or arguments.interfaceName eq 'card') {
			thumbnail = true;
			// Smaller size
			if (session.isMobile) {
				width = "225";
				height = "105";
			} else {
				// This is used for both the popular cards and when in card layout
				width = "255";
				height = "150";
			}
		} else if (arguments.interfaceName eq 'heroBox') {
			// Sized by the box it sits in (heroCoverBlock.cfm); preview/carousel.cfm fills the iframe.
			thumbnail = true;
			width = "100%";
			height = "100%";
		} else if (arguments.interfaceName eq 'enclosureEditor') {
			thumbnail = false;
			// Medium size (not full size like on a post)
			if (session.isMobile) {
				width = "285";
				height = "147";
			} else {
				width = "825";
				height = "580";
			}
		} else if (arguments.interfaceName eq 'mediumCard') {
			// Handle previews for the main blog page
			thumbnail = false;
			if (session.isMobile) {
				width = "100%";
				height = "285";
			} else {
				width = "100%";
				height = "640";
			}
		}
			
		savecontent variable="carouselHtmlStr" {
			writeOutput('
			<iframe title="carousel" data-type="carousel" data-id="' & arguments.carouselId & '" src="' & application.baseUrl & '/preview/carousel.cfm?carouselId=' & arguments.carouselId & '&interface=' & arguments.interfaceName & '&thumbnail=' & thumbnail & '" width="' & width & '" height="' & height & '" frameBorder="0" scrolling="no"></iframe>
		');
		} 
		
		return carouselHtmlStr;
	
	}
			
	// //************************************************************************************************
		// Independent string escape functions
	// //**************************************************************************************************
			
	// Common HTML escape functions
	public string function simpleHtmlEscape(
		required string str hint="Pass in the string"
	) output="false" hint="Note: I often need to escape the HTML tag characters, and only the tags, when converting text to be used in the tinyMce editor and for Prism. ColdFusion does not have a simple escape/unescape function, and I don't  want to have to worry about escaping/unescaping everything- I just need the tags to be escaped. This function is used primarilly to remove the opening and closing tags in code blocks for prism." {
		
		// What are we going to replace?
		ltTag = '<';
		gtTag = '>';
		escapedLtTag = '&lt;';
		escapedGtTag = '&gt;';
			
		str = replaceNoCase(arguments.str, ltTag, escapedLtTag, 'all');
		str = replaceNoCase(str, gtTag, escapedGtTag, 'all');
				
		return str;
				
	}
				
	public string function simpleHtmlUnescape(
		required string str hint="Pass in the string",
		string action="escape" hint="Either escape or unescape"
	) output="false" hint="Note: I often need to escape the HTML tag characters, and only the tags, when converting text to be used in the tinyMce editor and for Prism. ColdFusion does not have a simple escape/unescape function, and I don't  want to have to worry about escaping/unescaping everything- I just need the tags to be escaped" {
		
		// What are we going to replace?
		ltTag = '<';
		gtTag = '>';
		escapedLtTag = '&lt;';
		escapedGtTag = '&gt;';

		newStr = replaceNoCase(str, escapedLtTag, ltTag, 'all');
		newStr = replaceNoCase(newStr, escapedGtTag, gtTag, 'all');
				
		return newStr;
				
	}
			
	// //************************************************************************************************
		// Render for TinyMce
	// //**************************************************************************************************
			
	public string function renderScriptsToTinyMce(
		required string str
	) output="false" hint="Hides scripts from TinyMce, which can't have them in setContent: each one goes in a comment of its own, and an on... attribute gets a data- name, as the editor takes those out. StringUtils sanitizeStrForDb puts them back when the post is saved (2026-12-16; until then they were saved as comments, so editing a post turned its scripts off). A comment stays as it is, so this can run twice." {

		var parts = [];
		var found = "";
		var piece = "";
		var start = 1;
		var pattern = "<!--[\s\S]*?-->|<script\b[\s\S]*?</script\s*>";

		while (true) {
			found = reFindNoCase(pattern, arguments.str, start, true);
			piece = found.pos[1] ? mid(arguments.str, start, found.pos[1] - start) : mid(arguments.str, start, len(arguments.str));
			arrayAppend(parts, hideHandlers(piece));
			if (not found.pos[1]) {
				break;
			}
			piece = mid(arguments.str, found.pos[1], found.len[1]);
			if (left(piece, 4) neq "<!--") {
				piece = "<!--galaxieScript " & replace(piece, "-->", "--galaxie>", "all") & "-->";
			}
			arrayAppend(parts, piece);
			start = found.pos[1] + found.len[1];
			if (start gt len(arguments.str)) {
				break;
			}
		}
		// We need to sanitize any literal template strings
		return replace(arrayToList(parts, ""), "`", """", "all");

	}

	private string function hideHandlers(required string html) output="false" hint="on... attributes as data-galaxie-on..., for renderScriptsToTinyMce. Buttons and the other tags the editor keeps whole are left alone." {
		var before = "";
		var now = arguments.html;
		while (compare(before, now) neq 0) {
			before = now;
			now = reReplaceNoCase(now, "(<(?!button|input|span|i\b)[a-z][^<>]*?\s)(on[a-z]+\s*=)", "\1data-galaxie-\2", "all");
		}
		return now;
	}

	public string function renderMoreTagFromTinyMce(
		required string str
	) output="false" hint="Renders the more tag when it is encountered. We can't use <more> in the tinymce editor as it will remove it, so we are surrounding the more tag with &lt; and &gt;. We also can surround it using an HTML comment" {
		
		// Depracated cases when there are &lt; + &gt; codes
		if (findNoCase(arguments.str, '&lt;more/&gt;')) {
			arguments.str = replaceNoCase(arguments.str, '&lt;more/&gt;', '<more/>', 'all');
		}
			
		// New more logic. TinyMce puts in a closing more tag
		if (findNoCase(arguments.str, '<more>') and findNoCase(arguments.str, '</more>')) {
			arguments.str = replaceNoCase(arguments.str, '<more></more>', '<more/>', 'all');
		}
			
		return arguments.str;
	}
			
	// TinyMce does not render our Galaxie Blog directives. In order to have them be seen, we need to replace the first opening tag with a &lt; symbol. We will replace the symbols again when we insert the record into the database (see function below)
	public string function renderGalaxieDirectiveToTinyMce(
		required string postContent hint="Pass in the post body."
	) output="false" hint="Render the Galaxie directive without the opening tag. Replace the opening tag with a &lt; symbol" {
			
		newBody = arguments.postContent;
			
		// Loop through the Galaxie Blog Directive list
		directiveList = application.blog.getGalaxieBlogDirectives();
			
		for (i in listToArray(directiveList)) {
			// Modify the body
			newBody = this.renderDirectiveTagsForTinyMce(postContent=newBody,directive=i);
		} 
			
		return newBody;
			
	}
			
	public string function renderGalaxieDirectiveFromTinyMceToDb(
		required string postContent hint="Pass in the post body."
	) output="false" hint="Render the Galaxie directive with the opening tag. Replace the &lt; &gt symbols with tags. This is not used but I am keeping it around in case this type of logic needs to be applied to a post in the future." {
			
		newBody = arguments.postContent;
			
		// Loop through the Galaxie Blog Directive list
		directiveList = application.blog.getGalaxieBlogDirectives();
			
		for (i in listToArray(directiveList)) {
			// Modify the body
			newBody = this.renderDirectiveTagsFromTinyMceToDb(postContent=newBody,directive=i);
			// &lt;cfoutput>i: #i# newBody: #newBody#<br/>&lt;/cfoutput>
		} 
			
		return newBody;
			
	}
				
	// Directive tag helpers.
	public string function renderDirectiveTagsForTinyMce(
		required string postContent hint="Pass in the post content.",
		required string directive hint="Pass in the directive."
	) output="false" hint="Removes the opening and closing tags to allow the directive to be previewed with tinymce" {
			
		newBody = arguments.postContent;
			
		// Set the opening tag vars
		openingTagToReplace = '<' & directive;
		openingTagStr = '&lt;' & directive;
		// And the closing vars. There are two symbols here, '&lt;&gt;' to handle the closing tag of the opening directive and opening tag of the closing directive.
		closingTagToReplace = '</' & directive & '>';
		closingTagStr = '&lt;/' & directive & '&gt;';
			
		if (findNoCase(openingTagToReplace,postContent) and findNoCase(closingTagToReplace,postContent)) {
			// Replace the tags in the body
			newBody = replaceNoCase(newBody, openingTagToReplace, openingTagStr, "all");
			newBody = replaceNoCase(newBody, closingTagToReplace, closingTagStr, "all");
		}
			
		return newBody;
			
	}
			
	public string function renderDirectiveTagsFromTinyMceToDb(
		required string postContent hint="Pass in the post content.",
		required string directive hint="Pass in the directive."
	) output="false" hint="Recreate the opening and closing tags to allow the directive to be saved to the database properly from tinymce. This is depracated in version 3" {
			
		newBody = arguments.postContent;
			
		// Set the opening tag vars
		openingTagToReplace = '<p>&lt;' & directive;
		openingTagStr = '<' & directive;
		// And the closing vars. There are two symbols here, '&lt;&gt;' to handle the closing tag of the opening directive and opening tag of the closing directive.
		closingTagToReplace = '&gt;&lt;/' & directive & '&gt;</p>';
		closingTagStr = '></' & directive & '>';
			
		if (findNoCase(openingTagToReplace,newBody) and findNoCase(closingTagToReplace,newBody)) {
			// Replace the tags in the body
			newBody = replaceNoCase(newBody, openingTagToReplace, openingTagStr, "all");
			newBody = replaceNoCase(newBody, closingTagToReplace, closingTagStr, "all");
		}
			
		return newBody;
			
	}
				
	// //************************************************************************************************
		// Render for Prism
	// //**************************************************************************************************
				
	public string function renderPreTagsForPrism(
		required string postContent hint="Pass in the string",
		boolean renderScriptTags="false" hint="Set to true if you want to put a script around the code. This should only be done if the content between the code tags is not escaped."
	) output="false" hint="For prism to work, we need to render all of the code tags with a pre tag" {
			
		// Wrap all of the code blocks with script and pre tags
		if (renderScriptTags) {
			newContent = replaceNoCase(arguments.postContent, '<code>', '<pre class="language-markup"><code><script type="prism-html-markup">', 'all');
			newContent = replaceNoCase(newContent, '</code>', '</script></code></pre>', 'all');
		} else {
			newContent = replaceNoCase(arguments.postContent, '<code>', '<pre class="language-markup"><code>', 'all');
			newContent = replaceNoCase(newContent, '</code>', '</code></pre>', 'all');
		}
		
		// Remove any extra paragraph tags
		newContent = replaceNoCase(newContent, '<p>', '', 'all');
		newContent = replaceNoCase(newContent, '</p>', '', 'all');

		return newContent;
				
	}
				
	public string function renderCodeForPrism(
		required string postContent hint="Pass in the string",
		string action="cleanForPrism" hint="Either 'renderPreTags' which will keep the opening and closing brackets and add a pre and script tag around the code blocks or 'cleanForPrism' which will clean the code for prism. 'cleanForPrism' will be the default setting."
	) output="false" hint="For prism to work, we need to render all of the code tags with a pre tag and remove the opening and closing tags between the code blocks." {
				
		// Instantiate the Jsoup.cfc. We need to get to the renderCodeBlocksForPrism function.
		JSoupObj = createObject("component", application.jsoupComponentPath);
		// Remove the opening and closing tags in the content between any code tags
		newContent = JSoupObj.renderCodeBlocksForPrism(arguments.postContent);
				
		return newContent;
				
	}
				
	// //************************************************************************************************
		// Email related functions
	// //**************************************************************************************************
		
	// //************************************************************************************************
		// Global email function. All emails and email related functions should eventually use this composite function
	// //**************************************************************************************************
	
	public string function renderEmail(
		required string email,
		required string emailTitle,
		string emailTitleLink="",
		string emailDesc="",
		string mediaUrl="",
		required string emailBody,
		string callToActionText="",
		string callToActionLink="",
		string unSubscribeLink="",
		string language="" hint="The reader's language (5.35): the email's lang and its footer's words (lang/<code>/email.json). Empty is the blog's main language."
	) output="false" hint="Renders an email with a title, description, and body." {
		var emailLanguage = len(arguments.language) ? arguments.language : application.blog.getMainLanguage();
			
		// Set display properties
		maxWidth = "720";

		// Get the theme in order to get the font properties
		themeAlias = application.blog.themes.getSelectedThemeAlias();

		getTheme = ormExecuteQuery("
			SELECT new Map (
				Theme.KendoThemeRef.KendoThemeName as KendoTheme,
				Theme.ThemeSettingRef.FontRef.FontName as Font,
				Theme.ThemeSettingRef.FontSize as FontSize,
				Theme.ThemeSettingRef.TopMenuAlign as TopMenuAlign,
				Theme.ThemeSettingRef.BlogNameFontRef as BlogNameFontId, 
				Theme.ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
				Theme.ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
				Theme.ThemeSettingRef.HeaderBackgroundColor as HeaderBackgroundColor,
				Theme.ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
				Theme.ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
				Theme.ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
				Theme.ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft
			)
			FROM 
				Theme as Theme
			WHERE Theme.ThemeAlias = :themeAlias
		", {themeAlias: javaCast("string", themeAlias)});
		// Set the Kendo Theme
		kendoTheme = getTheme[1]["KendoTheme"];

		/* Leaving here for future: Get the blog name font. This is not used yet but it is here for future use (when email clients finally start supporting fonts) 
		&lt;cfset getBlogNameFont = application.blog.themes.getFont(fontId=getTheme[1]["BlogNameFontId"])>
		&lt;cfif arrayLen(getBlogNameFont)>
			&lt;cfset blogNameFont = getBlogNameFont[1]["Font"]>
			&lt;cfset blogNameFontType = getBlogNameFont[1]["FontType"]>
		&lt;cfelse>
			&lt;cfset blogNameFont = ''>
			&lt;cfset blogNameFontType = ''>
		&lt;/cfif>
		*/

		// Get the logo for the selected theme
		logoPath = application.blog.themes.getLogoPathByTheme();
		// Left padding
		logoPaddingLeft = getTheme[1]["LogoPaddingLeft"];
		// Left, center or right
		topMenuAlign = getTheme[1]["TopMenuAlign"];
		// Blog title
		blogTitle = application.BlogDbObj.getBlogTitle();
		// Display oriented vars
		headerBgImage = getTheme[1]["HeaderBackgroundImage"];
		// Get the blog name font size
		blogNameFontSize = getTheme[1]["BlogNameFontSize"];
		// ... text color
		blogNameTextColor = getTheme[1]["BlogNameTextColor"];
		// ... the headerBackgroundColor
		headerBackgroundColor = getTheme[1]["HeaderBackgroundColor"];
		// ... the headerBackgroundImage (not used yet)
		headerBackgroundImage = getTheme[1]["HeaderBackgroundImage"];
		// ... and finally the primary button color
		primaryButtonColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor');
		// The headerBackgroundColor may not be set for several themes. When this is the case, use the primaryButtonColor instead
		if (!len(headerBackgroundColor)) {
			headerBackgroundColor = primaryButtonColor;
		}
			
		// Content
		savecontent variable="emailBody" {
			writeOutput('
			<!DOCTYPE html>
			<html xml:lang="' & encodeForHtmlAttribute(listFirst(emailLanguage, "-")) & '" lang="' & encodeForHtmlAttribute(listFirst(emailLanguage, "-")) & '" xmlns="http://www.w3.org/1999/xhtml" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
			<head>
			<!-- Help character display properly -->
			<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
			<!-- Set the initial scale of the email -->
			<meta name="viewport" content="width=device-width, initial-scale=1">
			<!-- Force Outlook clients to render with a better MS engine. -->
			<meta http-equiv="X-UA-Compatible" content="IE=Edge">
			<!-- Help prevent blue links and autolinking -->
			<meta name="format-detection" content="telephone=no, date=no, address=no, email=no">
			<!-- Prevent Apple from reformatting and zooming messages. -->
			<meta name="x-apple-disable-message-reformatting">

			<!-- Target dark mode -->
			<meta name="color-scheme" content="light dark">
			<meta name="supported-color-schemes" content="light dark only">

			<!-- Allow for better image rendering on Windows hi-DPI displays. --> 
			<!--[if mso]>
			<noscript>
			<xml>
			<o:OfficeDocumentSettings>
			<o:AllowPNG/>
			<o:PixelsPerInch>96</o:PixelsPerInch>
			</o:OfficeDocumentSettings>
			</xml>
			</noscript>
			<![endif]--> 

			<!-- Support dark mode meta tags -->
			<style type="text/css">
			:root {
				color-scheme: light dark;
				supported-color-schemes: light dark;
			}
			</style>

			<!--webfont code goes here--> 
			<!--[if (gte mso 9)|(IE)]><!--> 
			<!--webfont <link /> goes here-->
			<style></style>
			<!--<![endif]-->

			<style type="text/css">
			.body-fix {
				height: 100% !important;
				margin: 0 auto !important;
				padding: 0 !important;
				width: 100% !important;
				-webkit-text-size-adjust: 100%;
				-ms-text-size-adjust: 100%;
				-webkit-font-smoothing: antialiased;
				word-spacing: normal;
			}
			div[style*="margin:16px 0"] {
				margin: 0 !important;
			}
			table, td {
				border-collapse: collapse !important;
				mso-table-lspace: 0pt;
				mso-table-rspace: 0pt;
				-webkit-text-size-adjust: 100%;
				-ms-text-size-adjust: 100%;
			}
			img {
				border: 0;
				line-height: 100%;
				outline: none;
				text-decoration: none;
				display: block;
			}
			p, h1, h2, h3 {
				padding: 0;
				margin: 0;
			}
			a[x-apple-data-detectors] {
				color: inherit !important;
				text-decoration: none !important;
				font-size: inherit !important;
				font-family: inherit !important;
				font-weight: inherit !important;
				line-height: inherit !important;
			}
			u+##body a {
				color: inherit;
				text-decoration: none;
				font-size: inherit;
				font-family: inherit;
				font-weight: inherit;
				line-height: inherit;
			}
			.blogTitle {
				/* The blog title at the top of the email */
				padding-left: 15px; 
				font-size: 28px; 
				font-family: Arial, sans-serif; 
				font-weight:bold; 
				padding: 15px 20px; 
				color: ##' & BlogNameTextColor & ';
			}

			.messageTitle {
				font-family: Arial, sans-serif;
				line-height: 1.5;
				padding-bottom: 5px;
				padding-top: 5px;
			}
			##MessageViewBody a {
				color: inherit;
				text-decoration: none;
				font-size: inherit;
				font-family: inherit;
				font-weight: inherit;
				line-height: inherit;
			}
			.link:hover {
				text-decoration: none !important;
			}
			.fadeimg {
				transition: 0.3s !important;
				opacity: 1 !important;
			}
			.fadeimg:hover {
				transition: 0.3s !important;
				opacity: 0.5 !important;
			}

			/* start call to action (cta) hover effects (from litmus) */
			.cta { transition: 0.3s !important; }
			.cta span { transition: 0.3s !important; }
			.cta:hover {
				transition: 0.5s !important;
				background-color: ##' & primaryButtonColor & ' !important;
				transform: scale(1.05);
			}
			.cta:hover span { transition: 0.3s !important; }
			.cta-border:hover { border-bottom: 3px solid transparent !important; }

			.mobile {
				display: none;
			}
			</style>

			<style>
			@media only screen and (max-width: 414px) {
				.deviceWidth {
					width:280px!important;
					padding:0;
				}
				.center {
					text-align: center!important;
				}
			}
			</style>

			<!-- Mobile styles -->
			<style>
			@media screen and (max-width: ' & maxwidth & 'px) {

				.fullScreen {
					width: 100% !important;
				}
				.imgFull {
					width: 100% !important;
					height: auto !important;
				}
				.desktop {
					width: 0 !important;
					display: none !important;
				}
				.mobile {
					display: block !important;
				}
				h1 {
					font-size: 50px !important;
					line-height: 60px !important;
				}
				.bodyText {
					font-size: 18px !important;
					line-height: 28px !important;
				}
				.topPadding-0 {
					padding-top: 0 !important;
				}
			}
			</style>

			<!-- Dark mode styles -->
			<style>
			@media (prefers-color-scheme: dark) {
				/* Shows Dark Mode-Only Content, Like Images */
				.dark-img {
					display: block !important;
					width: auto !important;
					overflow: visible !important;
					float: none !important;
					max-height: inherit !important;
					max-width: inherit !important;
					line-height: auto !important;
					margin-top: 0px !important;
					visibility: inherit !important;
				}
				/* Hides Light Mode-Only Content, Like Images */
				.light-img {
					display: none;
					display: none !important;
				}
				/* Custom Dark Mode Background Color */
				.darkmode {
					background-color: ##100E11 !important;
				}
				.darkmode2 {
					background-color: ##020203 !important;
				}
				.darkmode3 {
					background-color: ##222023 !important;
				}
				/* Custom Dark Mode Font Colors */
				h1, h3, p, span, a {
					color: ##fdfdfd !important;
				}
				h2, h2 a {
					color: ##028383 !important;
				}
				.white {
					color: ##fdfdfd !important;
				}
				/* Custom Dark Mode Text Link Color */
				.link {
					color: ##028383 !important;
				}
				.footer a.link {
					color: ##fdfdfd !important;
				}
			}
			/* Copy dark mode styles for android support */
			/* Shows Dark Mode-Only Content, Like Images */
			/* data-ogsc is an outlook proprietary attribute */
			[data-ogsc] .dark-img {
				display: block !important;
				width: auto !important;
				overflow: visible !important;
				float: none !important;
				max-height: inherit !important;
				max-width: inherit !important;
				line-height: auto !important;
				margin-top: 0px !important;
				visibility: inherit !important;
			}
			/* Hides Light Mode-Only Content, Like Images */
			[data-ogsc] .light-img {
				display: none;
				display: none !important;
			}
			/* Custom Dark Mode Background Color */
			[data-ogsc] .darkmode {
				background-color: ##100E11 !important;
			}
			[data-ogsc] .darkmode2 {
				background-color: ##020203 !important;
			}
			[data-ogsc] .darkmode3 {
				background-color: ##222023 !important;
			}
			/* Custom Dark Mode Font Colors */
			[data-ogsc] h1, [data-ogsc] h3, [data-ogsc] p, [data-ogsc] span, [data-ogsc] a {
				color: ##fdfdfd !important;
			}
			[data-ogsc] h2, [data-ogsc] h2 a {
				color: ##028383 !important;
			}
			[data-ogsc] .white {
				color: ##fdfdfd !important;
			}
			/* Custom Dark Mode Text Link Color */
			[data-ogsc] .link {
				color: ##028383 !important;
			}
			[data-ogsc] .footer a.link {
				color: ##fdfdfd !important;
			}

			/* The headerContainer is a *child* flex container of the mainPanel below. This may be counter-intuitive, but the main content is stuffed into the blogContent and I want the header to play nicely and following along. This container will be resized if it does not match the parent mainPanel container using the setScreenProperties function at the top of the page. */
			##headerContainer {
				width: 100%; 
			}

			##blogNameContainer {
				/* The blog title at the top of the page */
				font-size: 28px; 
				color: ##' & BlogNameTextColor & ';
				vertical-align: center;
			}
			</style>

			<!--[if (gte mso 9)|(IE)]>
			<style>
				sup{font-size:100% !important;}
			</style>
			<![endif]-->
			<title>' & arguments.emailTitle & '</title>
			</head>

			<body id="body" class="darkmode body body-fix">
			<div role="article" aria-roledescription="email" aria-label="' & application.BlogDbObj.getBlogTitle() & '" xml:lang="' & encodeForHtmlAttribute(emailLanguage) & '" lang="' & encodeForHtmlAttribute(emailLanguage) & '"' & (application.blog.getLanguage().getDirection(emailLanguage) eq "rtl" ? ' dir="rtl"' : '') & '>
			  <table class="darkmode" cellpadding="0" cellspacing="0" border="0" align="center" role="presentation" style="width:100%; background: ##EEEEEE;">
				<tr>
				  <td class="topPadding-0" align="center" valign="top" style="padding-top: 10px;">
					  <table class="fullScreen darkmode2" cellpadding="0" cellspacing="0" border="0" role="presentation" style="width: ' & maxwidth & 'px; background-color: ##FFFFFF;">
						  <tr>
							<td align="center" valign="top" bgcolor="' & headerBackgroundColor & '">
								<table id="headerContainer" cellpadding="0" cellspacing="0" align="center" border="0" style="width: 100%;">
								  <tr>
									<td>
									<table cellpadding="0" cellspacing="0" border="0" align="' & topMenuAlign & '" bgcolor="' & headerBackgroundColor & '">
										<!-- If you want the blog title lower, increase the tr height below and decrease the tr height in the *next* row to keep everything aligned. -->
										<tr valign="bottom" height="80px">
											<!-- Give sufficient room for a logo. -->
											<td id="logo" name="logo" valign="middle" >									
												<!-- Light mode logo --> 
												<a href="' & application.blogHostUrl & '" target="_blank">
													<img class="light-img" src="' & application.blogHostUrl & logoPath & '" alt="' & application.BlogDbObj.getBlogTitle() & '"
												style="color:##4A4A4A; font-family: Arial, sans-serif; text-align:left; font-weight:bold; font-size:24px; text-decoration: none; padding: 0; padding-left: 15px"> 

												<!-- Dark mode logo --> 
												<!--[if !mso]><! -->
												<div class="dark-img" style="display:none; overflow:hidden; width:0px; max-height:0px; max-width:0px; line-height:0px; visibility:hidden;" align="center">
													<img src="' & application.blogHostUrl & logoPath & '" alt="' & application.BlogDbObj.getBlogTitle() & '" style="color: ##4A4A4A; font-family: Arial, sans-serif; text-align:center; font-weight:bold; font-size:24px; text-decoration: none; padding: 0;" border="0" />
												</div>
												<!--<![endif]--> 
											</td>
											<td id="blogNameContainer" valign="middle">
												<p class="blogTitle" style="padding-left: 15px; font-size: 28px; font-family: Arial, sans-serif; font-weight:bold; padding: 15px 20px; color: ' & BlogNameTextColor & ';">' & application.BlogDbObj.getBlogTitle() & '</p>
											</td>
										</tr>
									</table>
									</td>
								  </tr>
								</table>
							  </td>
						  </tr>
						');
			if (len(arguments.emailTitle)) {
				writeOutput('
						  <tr>
							<td align="center" valign="top" style="padding:15px;">
								<h2 style="font-family: Arial, sans-serif; margin: 0;font-size: 24px; text-align: left;"> 

								');
				if (len(arguments.emailTitleLink)) {
					writeOutput('<a href="' & arguments.emailTitleLink & '" target="_blank" style="font-family: Arial, sans-serif; line-height: 1.5; padding-bottom: 5px; padding-top: 5px; color: ##0a080b; text-decoration: none;" class="messageTitle">');
				}
				writeOutput(arguments.emailTitle);
				if (len(arguments.emailTitleLink)) {
					writeOutput('</a>');
				}
				writeOutput('
								</h2>

							  </td>
						  </tr>
						');
			}
			writeOutput('
						');
			if (len(arguments.mediaUrl)) {
				writeOutput('
						  <tr>
							<td align="center" valign="top" style="padding: 0 0 10px;"><a href="' & arguments.mediaUrl & '" target="_blank"><img src="' & arguments.mediaUrl & '" class="fadeimg" alt="' & arguments.emailTitle & '" style="width: 100%; max-width: ' & maxwidth & 'px; height: auto;" /></a></td>
						  </tr>
						');
			}
			writeOutput('
						');
			if (len(arguments.emailDesc)) {
				writeOutput('
						  <tr>
							<td align="center" valign="top" style="padding:0 0 10px;"><p class="bodyText" style="font-family: Arial, sans-serif; margin: 0 20px; font-size: 22px; font-weight: normal; color: ##0A080B; text-align: left;">' & arguments.emailDesc & '</p></td>
						  </tr>
						');
			}
			writeOutput('
						  <tr>
							<td align="center" valign="top"><hr style="border: 0; height: 1px; margin: 0; background: ##999;" /></td>
						  </tr>
						');
			if (len(arguments.callToActionText)) {
				writeOutput('
						  <tr>
							<td align="center" valign="center" style="padding:15px;">
								');
				// Call to action button
				writeOutput('
								<a href="' & arguments.callToActionLink & '" class="cta" style="background-color: ##' & primaryButtonColor & '; font-size: 18px; font-family: Arial, sans-serif; font-weight:bold; text-decoration: none; padding: 15px 20px; color: ' & BlogNameTextColor & '; display:inline-block; mso-padding-alt:0;  border-radius: 10px;"><!--[if mso]><i style="letter-spacing: 25px;mso-font-width:-100%;mso-text-raise:30pt">&nbsp;</i><![endif]--><span style="mso-text-raise:15pt;">' & arguments.callToActionText & '</span><!--[if mso]><i style="letter-spacing: 25px;mso-font-width:-100%">&nbsp;</i><![endif]--></a>
							</td>
						  </tr>
						');
			}
			writeOutput('
						');
			if (len(arguments.emailBody)) {
				writeOutput('
						  <tr>
							<td align="center" valign="top" style="padding:0 10px 20px;"><hr style="border: 0; height: 1px; margin: 0; background: ##999;" /></td>
						  </tr>
						  <tr>
							<td align="left" valign="top" style="padding: 0 10px 20px; font-family: Arial, sans-serif; margin: 0 20px; font-size: 16px; font-weight: normal;">
								 ' & arguments.emailBody & '
							</td>
						  </tr>
						  ');
			}
			writeOutput('
						  <tr>
							<td class="darkmode footer" align="center" valign="top" style="padding:50px 30px; background: ##EEEEEE;"><!--Footer-->

							  <p style="font-family: Arial, sans-serif;font-size:14px;line-height:24px;mso-line-height-rule:exactly;color:##0a080b;margin-bottom:20px;">' & application.BlogDbObj.getBlogTitle() & '<br>
								<br>
								<a href="' & application.blogHostUrl & '/?about" class="link" target="_blank" style="color: ##0A080B; text-decoration: underline;">' & encodeForHtml(application.blog.t("email.about", {}, emailLanguage)) & '</a> &nbsp;&nbsp;|&nbsp;&nbsp;<a href="' & application.blogHostUrl & '/?contact" class="link" target="_blank" style="color: ##0a080b; text-decoration: underline;">' & encodeForHtml(application.blog.t("email.contact", {}, emailLanguage)) & '</a>' & (len(arguments.unSubscribeLink) ? ' &nbsp;&nbsp;|&nbsp;&nbsp;<a href="' & arguments.unSubscribeLink & '" class="link" target="_blank" style="color: ##0a080b; text-decoration: underline;">' & encodeForHtml(application.blog.t("email.unsubscribe", {}, emailLanguage)) & '</a>' : '') & ' </p></td>
						  </tr>
						</table>
					</td>
				</tr>
			  </table>
			</div>

			</body>
			</html>
		');
		}
			
		// Return it
		return emailBody;
			
	}
			
	// //************************************************************************************************
		// Specific common email functions
	// //**************************************************************************************************
			
	public string function renderPostEmailToSubscribers(
		required string postId,
		required string email,
		required string token
	) output="false" hint="Renders and sends out an email to the subscriber when a new post is made. Pass in the postId." {
			
		// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		getPost = application.blog.posts.getPostByPostId(arguments.postId,false,false);
			
		// Get the suscriber info from the HQL result
		email = arguments.email;
		emailTitle = getPost[1]["Title"];
		emailTitleLink = application.blog.makeLink(arguments.postId);
		// The post's language (5.35): the email's words and footer are in it. Empty in the post is the blog's main language.
		var postEmailEntity = entityLoadByPK("Post", javaCast("int", arguments.postId));
		var postEmailLanguage = isNull(postEmailEntity) ? "" : trim(postEmailEntity.getLanguage() ?: "");
		if (not len(postEmailLanguage)) {
			postEmailLanguage = application.blog.getMainLanguage();
		}
		emailDesc = getPost[1]["Description"];
		/* 2026-10-04: a post whose main enclosure was swapped to WebP via enclosureImageEditor.cfm's
		"Swap in WebP Version" tool (replaceEnclosureWithWebp() in ProxyController.cfc) now has MediaUrl pointing
		straight at the .webp file - fine for the live web page (every modern browser renders it), broken for
		email, where older/desktop mail clients (older Outlook especially) don't render WebP at all and just show
		a broken-image icon. replaceEnclosureWithWebp() deletes the original jpg/gif/png outright, so there's no
		original left to fall back to directly - but it never touches the already-generated "classic" social-share
		crop (same base filename, original extension, see Image.cfc's getSocialMediaDestination()/
		createSocialMediaImages() and seoMetaTags.cfm's own webp-aware fallback chain for the same convention),
		so that crop is a reliable universal-format substitute for email specifically. Only probed when MediaUrl is
		actually .webp - zero extra file-exists calls for the common, non-swapped case. */
		emailMediaUrl = getPost[1]["MediaUrl"];
		if (len(emailMediaUrl) and right(emailMediaUrl, 5) eq ".webp") {
			emailMediaBaseName = reReplaceNoCase(getFileFromPath(emailMediaUrl), "\.webp$", "");
			for (emailMediaExt in listToArray("jpg,jpeg,png,gif")) {
				if (fileExists(expandPath(application.baseUrl & "/enclosures/classic/" & emailMediaBaseName & "." & emailMediaExt))) {
					emailMediaUrl = "enclosures/classic/" & emailMediaBaseName & "." & emailMediaExt;
					break;
				}
			}
		}
		mediaUrl = len(emailMediaUrl) ? 'https://' & application.blogDomain & '/' & emailMediaUrl : "";
		/* 2026-11-13: the email's picture is the post's share picture (Hero.cfc getHero, the same answer as the cards and
		seoMetaTags.cfm): the hero picture, else the cover, else a picture under a scene. MediaUrl alone was empty for an animated
		or moving hero, so the email showed a broken picture (https://domain/ with no file) and never the cover. The classic
		1200x900 crop is used when it's there: it keeps the uploaded format, so older mail clients that can't show WebP still
		get a picture. The MediaUrl result above stays as the fallback. An address starting with / gets the blog's scheme and host. */
		try {
			emailHero = application.blog.getHeroes().getHero(getPost[1]);
			emailPicture = emailHero.uploadedSharePicture;
			if (len(emailPicture)) {
				emailCrop = application.blog.getHeroes().getShareCrop(emailPicture, "classic");
				if (not structIsEmpty(emailCrop) and not (reFindNoCase("\.webp$", emailCrop.url) and not reFindNoCase("\.webp$", emailPicture))) {
					emailPicture = emailCrop.url;
				}
				if (left(emailPicture, 1) eq "/") {
					emailPicture = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1") & emailPicture;
				}
				if (reFindNoCase("^https?://", emailPicture)) {
					mediaUrl = emailPicture;
				}
			}
		} catch (any cfcatch) { /* Keep the MediaUrl picture. */ }
		/* "Show only to" blocks (step 6): as the people it goes to see them. A public post goes to everyone, so as someone signed out;
		a members-only post only to members (and a group's post to that group's members), so as one of them. */
		local.emailAccess = { all: false, members: false, groupIds: "" };
		if (len(trim(getPost[1]["ReadAccess"] ?: ""))) {
			local.emailAccess = { all: false, members: true, groupIds: structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(getPost[1]["ReadAccess"]) : "" };
		}
		emailBody = this.renderBody(filterShowTo(getPost[1]["body"], local.emailAccess), getPost[1]["mediaPath"]);
		// Leave the table of contents out of the email (2026-10-13). Its links jump to anchors on the web page, which do nothing in an email, and it only pushes the article down. Only parsed when the post has one.
		if (findNoCase("mce-toc", emailBody)) {
			emailBody = createObject("component", application.jsoupComponentPath).removeElementsFromFragment(
				html=emailBody,
				selector=".mce-toc"
			);
		}
		// A form placed in the post can't be filled in from an email: link to the post instead (2026-10-13, WebForms.cfc).
		if (structKeyExists(application, "webForms")) {
			emailBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(emailBody, emailTitleLink, postEmailLanguage), arguments.postId, emailTitleLink, postEmailLanguage);
		}
		// A post that is an event (2026-10-15): when, where and links to sign up or add it to a calendar, above the article.
		if (structKeyExists(application, "events")) {
			emailBody = application.events.renderEmailSummary(arguments.postId, emailTitle, emailTitleLink) & emailBody;
		}
		callToActionText = application.blog.t("email.viewOnWeb", {}, postEmailLanguage);
		callToActionLink = "#emailTitleLink#";
		unSubscribeLink = "#application.blogHostUrl#/?unsubscribe&email=#encodeForUrl(arguments.email)#&amp;token=#encodeForUrl(arguments.token)#";

		// Invoke the render email function
		emailBody = this.renderEmail(
			email=email,
			emailTitle=emailTitle,
			emailTitleLink=emailTitleLink,
			emailDesc=emailDesc,
			mediaUrl=mediaUrl,
			emailBody=emailBody,
			callToActionText=callToActionText,
			callToActionLink=callToActionLink,
			unSubscribeLink=unSubscribeLink,
			// The post's language, for the footer: it was in the main language.
			language=postEmailLanguage
		);

		// Return it
		return emailBody;
				
	}
			
	public string function renderCommentEmailToPostSubscribers(
		// Required args
		required any commentId hint="Pass in the commentId",
		required any emailTo hint="Who are you emailing this too?",
		// Optional args. Only use these to modify the default behavior
		any postId="" hint="Pass in the postId. This is needed to generate a link",
		any postTitle="" hint="What is the title of the post?",
		any commenterName="" hint="Pass in the commenter name",
		any commenterEmail="" hint="Pass in the commenter email",
		any commenterWebsite="" hint="Pass in the commenter website",
		any comments="" hint="Pass in the comments",
		any callToActionText="" hint="What is the text of the CTA button?",
		any callToActionLink="" hint="What is the link of the CTA link?",
		any unSubscribeLink="" hint="What is the link to unsubscribe?"
	) output="false" hint="Renders email that will be sent to the post subscribers when a comment is made or approved." {
			
		// Get the comment. The comment table will have the postId
		var getComment = application.blog.comments.getComment(commentId=commentId);
		// The subscriber this email goes to, for their own unsubscribe link (2026-11-22: it looked up the commenter instead, so the link
		// would have unsubscribed the commenter, and when the commenter wasn't subscribed the email stopped with an error).
		var getSubscriber = application.blog.comments.getSubscriber(subscriberEmail=arguments.emailTo, postId=getComment[1]["PostId"]);
			
		// Set the values
		if (not len(arguments.postId)) {
			postId = getComment[1]["PostId"];
		} else {
			postId = arguments.postId;	
		}
			
		if (not len(arguments.postTitle)) {
			postTitle = getComment[1]["PostTitle"];
		} else {
			postTitle = arguments.postTitle;
		}
			
		if (not len(arguments.commenterName)) {
			commenterName = getComment[1]["CommenterFullName"];
		} else {
			commenterName =arguments.commenterName;	
		}
			
		if (not len(arguments.commenterEmail)) {
			commenterEmail = getComment[1]["CommenterEmail"];
		} else {
			commenterEmail =arguments.commenterEmail;
		}
			
		if (not len(arguments.comments)) {
			comments = getComment[1]["Comment"]; // 2026-11-22: was the post title
		} else {
			comments =arguments.comments;	
		}
			
		if (not len(arguments.callToActionText)) {
			callToActionText = application.blog.t("email.viewOnWeb");
		} else {
			callToActionText =arguments.callToActionText;
		}
			
		if (not len(arguments.callToActionLink)) {
			callToActionLink = "#application.blog.makeLink(postId)###c#commentId#";
		} else {
			callToActionLink = arguments.callToActionLink;
		}
			
		if (not len(arguments.unsubscribeLink)) {
			// Was "email=& " + the address (2026-11-19), so the address never arrived and the link couldn't unsubscribe anyone. Encoded, as an address can hold a +.
			if (arrayLen(getSubscriber)) {
				unsubscribeLink = application.blogHostUrl & "/?unsubscribe&email=" & encodeForUrl(arguments.emailTo) & "&token=" & encodeForUrl(getSubscriber[1]["SubscriberToken"]);
			} else {
				unsubscribeLink = callToActionLink;
			}
		} else {
			unsubscribeLink = arguments.unsubscribeLink;
		}
			
		// Create the main email content
		savecontent variable="contentBody" {
			writeOutput('
		
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr>
					<td>
						<div id="avatar" style="text-align: center;margin:30px 0 0 0; padding:20px 0 20px 0; width: 100%; height: 100%;">
							');
			// The picture shown next to the comment on the site: a signed-in member's own, else their Gravatar (2026-11-15).
			writeOutput('
							<img src="' & encodeForHtmlAttribute(structKeyExists(application, 'members') ? application.members.getCommentEmailPicture(commentId, commenterEmail) : application.Udf.gravatarUrl(commenterEmail)) & '" id="avatar_image" border="0" title="' & encodeForHtmlAttribute(commenterName) & '" alt="" align="left" style="width:80px; height:80px; object-fit: cover; padding:5px; background:white; border:1px solid ##e4e8af; border-radius: 50%; -moz-border-radius: 50%; -webkit-border-radius: 50%;" />
							');
			if (len(commenterWebSite)) {
				writeOutput('<a href="' & commenterWebSite & '">');
			}
			writeOutput(commenterName);
			if (len(commenterWebSite)) {
				writeOutput('</a>');
			}
			writeOutput('
						</div>
					</td>
				</tr>
				<tr>
					<td colspan="2">
						' & application.Udf.formatComment(comments) & '
					</td>
				</tr>
			</table>
		
		');
		}

		// Now that we have the content body, pass it to the render component and render the rest of the email
		emailBody = this.renderEmail(
			email=application.BlogDbObj.getBlogEmail(),
			emailTitle=application.blog.t("email.commentAddedTitle", {post: postTitle}),
			emailTitleLink="#application.blog.makeLink(postId)###c#commentId#",
			emailDesc=application.blog.t("email.commentAddedDesc", {name: commenterName}),
			emailBody=contentBody,
			callToActionText=callToActionText,
			callToActionLink=callToActionLink,
			unSubscribeLink=unSubscribeLink
		);
				
		// Return it
		return emailBody;
			
	}
			
	// //************************************************************************************************
		// LD Json injection
	// //**************************************************************************************************
		
	public string function renderLdJson(
		required any getPost hint="getPost (an array of one post row).",
		boolean prettify="false" hint="Not used any more; kept for older callers."
	) output="false" hint="A post's structured data for Google (schema.org JSON-LD), written into the page head (head.cfm) unless the post has its own saved in the JSON-LD window. Rebuilt 2026-11-06 (the hero pipeline): the picture comes from Hero.cfc (the same picture sharing uses, with Google's 16:9, 4:3 and 1:1 crops when they were made), and it is built as a struct and serialized, so it is always valid JSON. The old one wrote two objects with a comma between them when there was a video, didn't escape titles with quotes in them, pointed mainEntityOfPage at google.com/article, gave the publisher the blog's internal name and a //images/... logo address, and only ever looked at the post's own picture." {
		var post = arguments.getPost[1];
		var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; };
		var hero = application.blog.getHeroes().getHero(post);
		var origin = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1");
		// A full address: a picture or file stored as /path gets the blog's scheme and host in front.
		var absolute = function (address) {
			if (!len(address) || reFindNoCase("^https?://", address)) return address;
			if (left(address, 2) == "//") return "https:" & address;
			if (left(address, 1) == "/") return origin & address;
			return origin & application.baseUrl & "/" & address;
		};
		var postUrl = application.blog.makeLink(isPage = post["IsPage"], postAlias = value("PostAlias"), datePosted = post["DatePosted"]);
		var isPage = isBoolean(post["IsPage"] ?: false) and (post["IsPage"] ?: false);
		var ld = structNew("ordered");
		var images = [];
		var crop = {};
		var folder = "";
		var logo = "";
		var video = {};
		var videoThumbnail = "";
		var json = "";

		// The same address as the canonical link (seoMetaTags.cfm).
		if (application.serverRewriteRuleInPlace) { postUrl = replaceNoCase(postUrl, "/index.cfm", ""); }

		ld["@context"] = "https://schema.org";
		ld["@type"] = isPage ? "Article" : "BlogPosting";
		ld["mainEntityOfPage"] = structNew("ordered");
		ld["mainEntityOfPage"]["@type"] = "WebPage";
		ld["mainEntityOfPage"]["@id"] = postUrl;
		ld["headline"] = value("Title");
		if (len(value("Description"))) { ld["description"] = value("Description"); }

		/* The picture: Google's crops of the uploaded share picture (16:9, 4:3, 1:1), else the share picture itself (a picture typed
		into the header wins, as on Facebook), else none. */
		if (len(hero.uploadedSharePicture) and hero.sharePictureSource neq "header") {
			for (folder in listToArray("google/16_9,google/4_3,google/1_1")) {
				crop = application.blog.getHeroes().getShareCrop(hero.uploadedSharePicture, folder);
				if (not structIsEmpty(crop)) { arrayAppend(images, absolute(crop.url)); }
			}
		}
		if (not arrayLen(images) and len(hero.sharePicture)) { arrayAppend(images, absolute(hero.sharePicture)); }
		if (arrayLen(images)) { ld["image"] = images; }

		if (len(value("FullName"))) {
			ld["author"] = structNew("ordered");
			ld["author"]["@type"] = "Person";
			ld["author"]["name"] = value("FullName");
		}
		ld["publisher"] = structNew("ordered");
		ld["publisher"]["@type"] = "Organization";
		ld["publisher"]["name"] = application.BlogDbObj.getBlogTitle();
		logo = application.blog.themes.getLogoPathByTheme(kendoTheme = trim(application.blog.themes.getSelectedKendoTheme()));
		if (len(logo)) {
			ld["publisher"]["logo"] = structNew("ordered");
			ld["publisher"]["logo"]["@type"] = "ImageObject";
			ld["publisher"]["logo"]["url"] = absolute(logo);
		}
		ld["url"] = postUrl;
		if (isDate(post["DatePosted"] ?: "")) { ld["datePublished"] = application.Udf.getIsoTimeString(post["DatePosted"]); }
		if (isDate(post["Date"] ?: "")) { ld["dateModified"] = application.Udf.getIsoTimeString(post["Date"]); }

		// The post's own video file (MP4 or WebM), inside the post's object. Google needs a picture for a video, so none without one.
		if (hero.mediaKind eq "video" and not hero.headerVideo and (value("MimeType") eq "video/mp4" or reFindNoCase("\.(mp4|webm)(\?|$)", hero.mediaUrl))) {
			videoThumbnail = len(hero.videoCoverUrl) ? hero.videoCoverUrl : hero.sharePicture;
			if (len(videoThumbnail)) {
				video = structNew("ordered");
				video["@type"] = "VideoObject";
				video["name"] = value("Title");
				video["description"] = len(value("Description")) ? value("Description") : value("Title");
				video["thumbnailUrl"] = absolute(videoThumbnail);
				video["contentUrl"] = absolute(hero.mediaUrl);
				if (structKeyExists(ld, "datePublished")) { video["uploadDate"] = ld["datePublished"]; }
				ld["video"] = video;
			}
		}

		// "</" can't appear inside a script tag: a title with "</script>" in it would end it.
		json = replace(serializeJSON(ld), "</", "<\/", "all");
		return json;
	}
		
}			
